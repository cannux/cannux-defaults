#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Tests the DNS watchdog with stand-ins: a local port plays Canadian Shield, route files play the
# kernel's routing tables, and resolvectl and the reload command only record how they were called.
# Run with: sh tests/test-dns-watchdog.sh   (needs python3 for the stand-in server)
set -u

watchdog=$(cd "$(dirname "$0")/.." && pwd)/settings/libexec/dns-watchdog
work=$(mktemp -d)
trap 'kill "$server" 2>/dev/null; rm -rf "$work"' EXIT

# A listening port stands in for a reachable Shield.
python3 -c '
import socket, sys
s = socket.socket(); s.bind(("127.0.0.1", 0)); s.listen(16)
open(sys.argv[1], "w").write(str(s.getsockname()[1]))
while True: s.accept()[0].close()
' "$work/port" &
server=$!
while [ ! -s "$work/port" ]; do sleep 0.1; done
open_port=$(cat "$work/port")
# A port nothing listens on stands in for a blocked Shield.
closed_port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')

mkdir "$work/bin"
cat > "$work/bin/resolvectl" <<'STUB'
#!/bin/sh
if [ "$1" = dns ]; then printf 'Global: 149.112.121.20\nLink 2 (enp1s0): 192.168.1.1\nLink 3 (wlp2s0):\n'; exit 0; fi
echo "resolvectl $*" >> "$CALLS"
STUB
# shellcheck disable=SC2016 # $CALLS is expanded when the stand-in runs
printf '#!/bin/sh\necho "reload" >> "$CALLS"\n' > "$work/bin/reload"
chmod +x "$work/bin/resolvectl" "$work/bin/reload"

printf 'Iface\tDestination\tGateway\tFlags\tRefCnt\tUse\tMetric\tMask\tMTU\tWindow\tIRTT\neth0\t00000000\t0101A8C0\t0003\t0\t0\t0\t00000000\t0\t0\t0\n' > "$work/route-default"
printf 'Iface\tDestination\tGateway\tFlags\tRefCnt\tUse\tMetric\tMask\tMTU\tWindow\tIRTT\neth0\t0001A8C0\t00000000\t0001\t0\t0\t0\t00FFFFFF\t0\t0\t0\n' > "$work/route-none"
printf '00000000000000000000000000000000 00 00000000000000000000000000000000 00 00000000000000000000000000000000 ffffffff 00000001 00000000 00200200       lo\n' > "$work/route6-none"
printf '00000000000000000000000000000000 00 00000000000000000000000000000000 00 fe800000000000000000000000000001 00000400 00000001 00000000 00450003   enp1s0\n' > "$work/route6-default"

CALLS=$work/calls
export CALLS
failures=0
# run <shield port> <IPv4 routes> <IPv6 routes>
run() {
    : > "$CALLS"
    CANNUX_DNS_SERVERS=127.0.0.1 CANNUX_DNS_PORTS=$1 CANNUX_DNS_TIMEOUT=1 \
    CANNUX_DNS_OVERRIDE=$work/override.conf CANNUX_DNS_RELOAD=$work/bin/reload \
    CANNUX_DNS_RESOLVECTL=$work/bin/resolvectl \
    CANNUX_DNS_ROUTES_V4=$work/$2 CANNUX_DNS_ROUTES_V6=$work/$3 \
        bash "$watchdog" > "$work/out" 2>&1 || { echo "FAIL: the watchdog exited with an error"; cat "$work/out"; failures=$((failures + 1)); }
}
check() {  # check <description> <condition...>
    description=$1; shift
    if "$@"; then echo "ok: $description"; else echo "FAIL: $description"; cat "$CALLS"; failures=$((failures + 1)); fi
}
reloads() { grep -c '^reload$' "$CALLS"; }
links() { grep -c "^resolvectl default-route enp1s0 $1\$" "$CALLS"; }

rm -f "$work/override.conf"
run "$open_port" route-default route6-none
check "Shield reachable: no override" test ! -e "$work/override.conf"
check "Shield reachable: no reload" test "$(reloads)" = 0
check "Shield reachable: the link is not a default route" test "$(links no)" = 1
check "a link without DNS servers is left alone" test "$(grep -c wlp2s0 "$CALLS")" = 0

run "$closed_port" route-default route6-none
check "Shield blocked: override written" grep -q '^DNS=$' "$work/override.conf"
check "Shield blocked: one reload" test "$(reloads)" = 1
check "Shield blocked: the link is a default route" test "$(links yes)" = 1

run "$closed_port" route-default route6-none
check "still blocked: no second reload" test "$(reloads)" = 0

run "$closed_port" route-none route6-none
check "offline: the fallback is kept" test -e "$work/override.conf"
check "offline: no reload" test "$(reloads)" = 0

run "$open_port" route-default route6-none
check "Shield back: override removed" test ! -e "$work/override.conf"
check "Shield back: one reload" test "$(reloads)" = 1
check "Shield back: the link is not a default route" test "$(links no)" = 1

run "$closed_port" route-none route6-none
check "offline at start-up: Shield mode is kept" test ! -e "$work/override.conf"
check "offline at start-up: no reload" test "$(reloads)" = 0
check "offline at start-up: the link is still not a default route" test "$(links no)" = 1

run "$closed_port" route-none route6-default
check "IPv6-only network blocking Shield: override written" test -e "$work/override.conf"

if [ "$failures" -ne 0 ]; then echo "$failures failed."; exit 1; fi
echo "All tests passed."
