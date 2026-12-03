#!/usr/bin/env bash
# Copy the live serpantinum settings and default apps back into dots/, so `git diff` shows what changed.
# (Everything else in dots/ is linked, so it is already up to date.)
# The weather location is left out: this repo is public.
set -e
D="$(cd "$(dirname "$0")" && pwd)"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
sed -e "s|$HOME/.local/share/serpantinum/current/src/|__HOME__/.local/share/serpantinum/src/|g" \
    -e "s|$HOME|__HOME__|g" "$CFG/serpantinum/settings.json" | python3 -c '
import json, sys
d = json.load(sys.stdin)
d.get("general", {}).pop("location", None)
json.dump(d, sys.stdout, indent=4)
sys.stdout.write("\n")' > "$D/serpantinum/settings.json" && echo "  saved serpantinum/settings.json (without location)"
sed "s|$HOME|__HOME__|g" "$CFG/mimeapps.list" > "$D/mimeapps.list" && echo "  saved mimeapps.list"
git -C "$D" status --short -- .
