#!/usr/bin/env bash
# Regenerate terminal colors from the current wallpaper (or the image given as $1).
set -euo pipefail
wp="${1:-$HOME/.cache/serpantinum/wallpaper/current_wallpaper.png}"
[[ -f $wp ]] || { echo "wallpaper not found: $wp" >&2; exit 1; }
exec matugen -c "$HOME/.config/matugen/config.toml" image "$wp" -m dark --prefer saturation
