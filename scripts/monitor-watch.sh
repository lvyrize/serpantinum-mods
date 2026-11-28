#!/usr/bin/env bash
# Restarts serpantinum after the monitor comes back.
# Turning a DisplayPort monitor off removes the output; Quickshell moves its windows to a
# placeholder screen and never recovers when the monitor returns, so restart it then.

SOCK="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"
lost=false

socat -U - "UNIX-CONNECT:$SOCK" | while IFS= read -r line; do
    case "$line" in
        monitorremoved\>\>FALLBACK*|monitoradded\>\>FALLBACK*) ;;
        monitorremoved\>\>*) lost=true ;;
        monitoradded\>\>*)
            if $lost; then
                lost=false
                sleep 2
                setsid -f bash -c 'serpantinumd stop; serpantinumd start' >/dev/null 2>&1
            fi
            ;;
    esac
done
