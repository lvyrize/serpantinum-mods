#!/usr/bin/env bash
# Terminal setup: kitty + fish + fastfetch with the spinning Arch logo, a framed prompt,
# matugen colors from the wallpaper and a matugen-colored kitty border (Hyprland).
# Links every file from this folder into place (copies once on the shared profile; see ../place.sh).
# Generated files (colors.json, kitty/themes/matugen.conf, hypr/config/kitty-border.lua, ...)
# are not in git; matugen writes them. Safe to rerun. Run by ../install.sh.
# Needs: kitty, fish, fastfetch, matugen, python3, a Nerd Font (JetBrains Mono).
set -e

T="$(cd "$(dirname "$0")" && pwd)"
. "$T/../place.sh"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUPS="${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum-mods/backups"
mkdir -p "$BACKUPS"

link() {   # link <path under terminal/> <destination>
    place "$T/$1" "$2" "terminal/$1"
}

link kitty/kitty.conf                       "$CFG/kitty/kitty.conf"
link fish/config.fish                       "$CFG/fish/config.fish"
link fish/functions/fish_prompt.fish        "$CFG/fish/functions/fish_prompt.fish"
link fish/functions/fish_right_prompt.fish  "$CFG/fish/functions/fish_right_prompt.fish"
for f in archfetch.py archfetch-ring.txt archfetch-logo.txt panel.jsonc; do
    link "fastfetch/$f" "$CFG/fastfetch/$f"
done
link matugen/config.toml "$CFG/matugen/config.toml"
link matugen/apply.sh    "$CFG/matugen/apply.sh"
for f in "$T"/matugen/templates/*; do
    link "matugen/templates/${f##*/}" "$CFG/matugen/templates/${f##*/}"
done
link systemd/matugen-terminal.service "$CFG/systemd/user/matugen-terminal.service"
link systemd/matugen-terminal.path    "$CFG/systemd/user/matugen-terminal.path"
# "cachyos" -> "arch" rebrand; run by hand: sudo ~/.local/share/arch-rebrand/arch-rebrand.sh
if [ "${PROFILE:-personal}" = personal ]; then
    link arch-rebrand/arch-rebrand.sh "$HOME/.local/share/arch-rebrand/arch-rebrand.sh"
    link arch-rebrand/watermark.png   "$HOME/.local/share/arch-rebrand/watermark.png"
fi

# Recolor whenever serpantinum changes the wallpaper, and once now.
if [ -z "$NO_SERVICE" ]; then
    systemctl --user daemon-reload
    systemctl --user enable --now matugen-terminal.path >/dev/null 2>&1 \
        && echo "  ok    matugen-terminal.path (recolors on wallpaper change)"
fi
if command -v matugen >/dev/null && "$CFG/matugen/apply.sh" >/dev/null 2>&1; then
    echo "  done  terminal colors generated from the wallpaper"
else
    echo "  note  matugen missing or no wallpaper yet; run ~/.config/matugen/apply.sh later"
fi
