#!/usr/bin/env bash
# Serpantinum updates copy their own hyprland.lua over yours when upstream changes it, which
# drops your require("config/rules") (game profile, Sober fix), require("hyprland-gui") and the
# env hook. This puts them back. Prints apply.sh-style status lines.
DIR="$(dirname "$(realpath "$0")")"
HL="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hyprland.lua"
ADD="$DIR/hyprland-additions.lua"
BACKUPS="${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum-mods/backups"

[ -f "$HL" ] || { echo "  FAIL  hypr-config (hyprland.lua not found)"; exit 0; }

markers=('require("config/rules")' 'require("config/startup")' 'require("hyprland-gui")' 'import-environment')
missing=0
for m in "${markers[@]}"; do grep -qF "$m" "$HL" || missing=$((missing + 1)); done

if [ $missing -eq 0 ]; then
    echo "  ok    hypr-config (your hyprland.lua additions are present)"
elif [ $missing -eq ${#markers[@]} ]; then
    mkdir -p "$BACKUPS" && cp -a "$HL" "$BACKUPS/hyprland.lua.$(date +%F_%H%M%S)"
    cat "$ADD" >> "$HL" && echo "  done  hypr-config (re-added your require lines and env hook to hyprland.lua)"
else
    echo "  FAIL  hypr-config (hyprland.lua has only some of your additions; check it by hand)"
fi
