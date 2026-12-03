#!/usr/bin/env bash
# Personal dotfiles that live outside serpantinum. Run by ../install.sh (which sets PROFILE). Safe to rerun.
#   both profiles: Hyprland keybinds and env, serpantinum shell settings
#   personal only: btop, cava, mpv, micro, fish `kill`, default apps (mimeapps.list)
#   shared profile: the settings lose the monitor list and dock pins, and the dock is switched on
#
# Linked files (personal): edits on either side show up in git. On the shared profile they are copied once
# instead, so the owner's later changes never reach that machine (see ../place.sh).
# Copied files (apps rewrite these by replacing the file, which would break a link):
#   serpantinum/settings.json and mimeapps.list. They are copied the first time only, so settings you change in
#   the UI later are not overwritten. FORCE_SETTINGS=1 copies them again. ./save.sh copies the live ones back here.
#   The weather location is never stored here (the repo is public); set it in serpantinum's settings.
set -e

D="$(cd "$(dirname "$0")" && pwd)"
. "$D/../place.sh"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum-mods"
BACKUPS="$STATE/backups"
PROFILE="${PROFILE:-$(cat "$STATE/profile" 2>/dev/null || echo shared)}"
mkdir -p "$BACKUPS"

backup() {   # backup <file> <label>
    cp -a "$1" "$BACKUPS/$(basename "$1").$(date +%F_%H%M%S)"
    echo "  note  $2 differed; old copy saved in $BACKUPS"
}

link() {   # link <path under dots/> [destination]
    place "$D/$1" "${2:-$CFG/$1}" "dots/$1"
}

copy_once() {   # copy_once <path under dots/> [filter command]; replaces __HOME__ with this machine's $HOME
    local src="$D/$1" dst="$CFG/$1" mark="$STATE/copied-$(echo "$1" | tr '/' '_')"
    if [ -e "$mark" ] && [ -z "$FORCE_SETTINGS" ]; then
        echo "  ok    dots/$1 (copied before; FORCE_SETTINGS=1 to copy again)"
        return
    fi
    local tmp; tmp="$(mktemp)"
    # paths into serpantinum (e.g. the notification sound) point at this machine's install layout
    sed -e "s|__HOME__/.local/share/serpantinum/src/|$(serpantinum_src)/|g" -e "s|__HOME__|$HOME|g" "$src" | if [ -n "$2" ]; then "$2"; else cat; fi > "$tmp"
    mkdir -p "$(dirname "$dst")"
    if [ -e "$dst" ] && ! cmp -s "$tmp" "$dst"; then backup "$dst" "dots/$1"; fi
    cp "$tmp" "$dst" && rm -f "$tmp" && touch "$mark" && echo "  done  dots/$1 (copied)"
}

shared_settings() {   # stdin -> stdout: drop machine-specific parts of serpantinum settings
    python3 -c '
import json, sys
d = json.load(sys.stdin)
d.pop("display", None)
d.get("general", {}).pop("location", None)
dock = d.setdefault("dock", {})
dock.pop("apps", None)
dock["enabled"] = True
json.dump(d, sys.stdout, indent=4)
sys.stdout.write("\n")'
}

# Hyprland: keybinds and env (serpantinum ships its own; these replace them)
link hypr/config/keybinds.lua
link hypr/config/env.lua

if [ "$PROFILE" = personal ]; then
    link btop/btop.conf
    link btop/themes/noctalia.theme
    link cava/config
    link mpv/mpv.conf
    link micro/settings.json
    link fish/functions/kill.fish
    copy_once serpantinum/settings.json
    copy_once mimeapps.list
else
    copy_once serpantinum/settings.json shared_settings
fi
