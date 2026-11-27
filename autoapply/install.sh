#!/usr/bin/env bash
# Installs the auto-reapply watcher (systemd user units). Run once per machine.
set -e
DIR="$(dirname "$(realpath "$0")")"
UNITS="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
mkdir -p "$UNITS"
chmod +x "$DIR/reapply.sh" "$DIR/fix-with-claude.sh"
cp "$DIR/serpantinum-mods.path" "$DIR/serpantinum-mods.service" "$UNITS/"
systemctl --user daemon-reload
systemctl --user enable --now serpantinum-mods.path
systemctl --user enable serpantinum-mods.service
echo "Watcher installed: mods are re-applied automatically after every serpantinum update."
