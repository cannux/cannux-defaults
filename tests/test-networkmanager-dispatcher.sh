#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Tests the NetworkManager dispatcher script with stand-ins for systemctl and systemd-run, which
# record how they were called. Run with: sh tests/test-networkmanager-dispatcher.sh
set -u

script=$(cd "$(dirname "$0")/.." && pwd)/settings/networkmanager/90-cannux-dns
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"
for cmd in systemctl systemd-run; do
    printf '#!/bin/sh\necho "%s $*" >> "%s/calls"\n' "$cmd" "$work" > "$work/bin/$cmd"
    chmod +x "$work/bin/$cmd"
done

failures=0
check() {  # check <description> <action> <expected number of calls>
    rm -f "$work/calls"
    PATH="$work/bin:$PATH" sh "$script" enp1s0 "$2"
    status=$?
    calls=0
    [ -f "$work/calls" ] && calls=$(wc -l < "$work/calls")
    if [ "$status" -eq 0 ] && [ "$calls" -eq "$3" ]; then
        echo "ok: $1"
    else
        echo "FAIL: $1 (exit $status, $calls calls, expected $3)"
        cat "$work/calls" 2>/dev/null
        failures=$((failures + 1))
    fi
}

# A stand-in for the installed watchdog: the script does nothing without one.
touch "$work/dns-watchdog"
chmod +x "$work/dns-watchdog"
CANNUX_DNS_WATCHDOG="$work/dns-watchdog"
export CANNUX_DNS_WATCHDOG

for action in up vpn-up reapply dhcp4-change dhcp6-change connectivity-change dns-change; do
    check "$action runs the watchdog now and again shortly" "$action" 2
done

rm -f "$work/calls"
PATH="$work/bin:$PATH" sh "$script" enp1s0 up
if grep -q '^systemctl start --no-block cannux-dns-watchdog.service$' "$work/calls"; then
    echo "ok: starts the watchdog service without waiting"
else
    echo "FAIL: watchdog start call"; failures=$((failures + 1))
fi
if grep -q '^systemd-run .*--on-active=5s .*systemctl start --no-block cannux-dns-watchdog.service$' "$work/calls"; then
    echo "ok: schedules the second run"
else
    echo "FAIL: second run"; cat "$work/calls"; failures=$((failures + 1))
fi

for action in down pre-up pre-down vpn-down hostname device-add ""; do
    check "'$action' does nothing" "$action" 0
done

# Without the watchdog installed, nothing happens.
CANNUX_DNS_WATCHDOG="$work/missing"
check "up does nothing when the watchdog isn't installed" up 0
CANNUX_DNS_WATCHDOG="$work/dns-watchdog"

# A failing systemctl or systemd-run must never make NetworkManager report an error.
printf '#!/bin/sh\nexit 1\n' > "$work/bin/systemctl"
printf '#!/bin/sh\nexit 1\n' > "$work/bin/systemd-run"
if PATH="$work/bin:$PATH" sh "$script" enp1s0 up; then
    echo "ok: exits 0 when systemctl and systemd-run fail"
else
    echo "FAIL: exit status when systemctl fails"; failures=$((failures + 1))
fi

if [ "$failures" -ne 0 ]; then
    echo "$failures failed."
    exit 1
fi
echo "All tests passed."
