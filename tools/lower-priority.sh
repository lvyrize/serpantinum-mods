#!/usr/bin/env bash
# Lowers a running app's CPU priority (every thread, plus the helper processes it started), so
# it can't push game threads aside. Apps launched from Hyprland or the shell inherit Hyprland's
# raised priority (nice -12), which is above games (nice -5 from ananicy).
# Usage: lower-priority.sh PID [NICE]      (default nice 10)
# rules.lua runs this for Sonora when its window opens.
PID="$1"; NICE="${2:-10}"
[ -n "$PID" ] && [ -d "/proc/$PID" ] || exit 0

tree() { echo "$1"; local c; for c in $(cat /proc/"$1"/task/*/children 2>/dev/null); do tree "$c"; done; }
lower() {
    local p t
    for p in $(tree "$PID"); do
        for t in /proc/"$p"/task/*; do renice -n "$NICE" -p "${t##*/}" >/dev/null 2>&1; done
    done
}

lower
# Threads and helpers started later copy the priority of the thread that starts them, so they
# come out lowered too. One more pass catches anything that was starting up during the first.
sleep 5
lower
