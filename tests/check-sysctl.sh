#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Checks that every setting in the Cannux sysctl file exists in the running kernel, without
# changing anything. A misspelt key would otherwise be skipped with only a warning at boot.
# Run with: sh tests/check-sysctl.sh [file]
set -u
file=${1:-$(cd "$(dirname "$0")/.." && pwd)/settings/sysctl/60-cannux-hardening.conf}
failures=0
count=0
while IFS= read -r line; do
    case "$line" in ''|'#'*|';'*) continue ;; esac
    key=$(printf '%s' "${line%%=*}" | tr -d ' ')
    value=$(printf '%s' "${line#*=}" | tr -d ' ')
    case "$value" in *[!0-9]*|'') echo "FAIL: $key: value '$value' is not a number"; failures=$((failures + 1)); continue ;; esac
    path=/proc/sys/$(printf '%s' "$key" | tr . /)
    # shellcheck disable=SC2086 # the path may contain a * to expand
    set -- $path
    if [ -e "$1" ]; then
        echo "ok: $key"
    else
        echo "FAIL: $key does not exist in this kernel"
        failures=$((failures + 1))
    fi
    count=$((count + 1))
done < "$file"
[ "$count" -gt 0 ] || { echo "FAIL: no settings found in $file"; exit 1; }
if [ "$failures" -ne 0 ]; then echo "$failures failed."; exit 1; fi
echo "All $count settings exist."
