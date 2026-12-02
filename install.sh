#!/usr/bin/env bash
# Installs the whole desktop on CachyOS/Arch: Hyprland, serpantinum, these mods, the terminal look, keybinds,
# settings and Sonora. Run it from any terminal, e.g. Konsole in KDE Plasma (bash or fish):
#   curl -fsSL https://raw.githubusercontent.com/lvyrize/serpantinum-mods/main/install.sh | bash
# Then log out and pick "Hyprland" on the login screen. Keybinds: KEYBINDS.md.
#
# Profiles (remembered in ~/.local/state/serpantinum-mods/profile):
#   shared (default)       the look, keybinds, dock, bar, terminal and Sonora; no game profile, startup apps,
#                          monitor layout, weather location, dock pins or personal app configs
#   personal (PERSONAL=1)  everything, exactly as on lvyrize's PC
# Safe to rerun. NO_PACKAGES=1, NO_SERVICE=1, NO_RESTART=1, NO_SONORA=1, NO_CHSH=1 skip those steps.
set -e

# Everything runs inside main(), so bash reads the whole script before running any of it
# (with `curl | bash`, a command that reads stdin could otherwise swallow the rest of the script).
main() {
REPO_URL="https://github.com/lvyrize/serpantinum-mods.git"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
MODS="$CFG/serpantinum-mods"
HYPR="$CFG/hypr"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum-mods"
BACKUPS="$STATE/backups"
SERPANTINUM_INSTALLER="https://raw.githubusercontent.com/ilyamiro/serpantinum/master/install/install.sh"
SONORA_INSTALLER="https://raw.githubusercontent.com/lvyrize/sonora-soundcloud-support/feat/soundcloud/scripts/install-soundcloud.sh"
mkdir -p "$STATE" "$BACKUPS"

# Questions (sudo password, serpantinum's installer) must read the keyboard even when this script is piped in.
tty_run() { if [ -r /dev/tty ]; then "$@" </dev/tty; else "$@"; fi; }

# Profile. A machine already set up the personal way (startup.lua linked to this repo) stays personal.
if [ -n "$PERSONAL" ]; then
    echo personal > "$STATE/profile"
elif [ ! -s "$STATE/profile" ]; then
    if [ "$(readlink -f "$HYPR/config/startup.lua" 2>/dev/null)" = "$MODS/hypr/config/startup.lua" ]; then
        echo personal > "$STATE/profile"
    else
        echo shared > "$STATE/profile"
    fi
fi
PROFILE="$(cat "$STATE/profile")"
export PROFILE
echo ":: Profile: $PROFILE"
if [ "$PROFILE" = shared ]; then
    echo "40-fullscreen-tearing" > "$STATE/skip-patches"   # game profile
else
    rm -f "$STATE/skip-patches"
fi

# 0. Packages (only the missing ones). Hyprland goes in first so serpantinum's installer picks it from KDE too.
PKGS=(git curl patch python jq hyprland kitty fish fastfetch matugen playerctl)
[ "$PROFILE" = personal ] && PKGS+=(btop cava mpv micro)
if [ -z "$NO_PACKAGES" ] && command -v pacman >/dev/null; then
    missing=()
    for p in "${PKGS[@]}"; do pacman -Q "$p" >/dev/null 2>&1 || missing+=("$p"); done
    if [ ${#missing[@]} -gt 0 ]; then
        echo ":: Installing packages: ${missing[*]} (asks for your password)"
        tty_run sudo pacman -S --needed --noconfirm "${missing[@]}"
    fi
fi

# 0b. Serpantinum. Must run before the steps below: a fresh install replaces ~/.config/hypr with its stock files.
if [ ! -d "$HOME/.local/share/serpantinum/src" ]; then
    echo ":: Installing serpantinum. Its installer asks a few questions: the defaults are fine, and pick Hyprland"
    echo "   if it asks for a compositor."
    tty_run bash -c "$(curl -fsSL "$SERPANTINUM_INSTALLER")"
    [ -d "$HOME/.local/share/serpantinum/src" ] || { echo "serpantinum did not install; fix that and rerun."; exit 1; }
fi

# 1. Get or update this repo
if [ -d "$MODS/.git" ]; then
    echo ":: Updating $MODS"
    git -C "$MODS" pull --ff-only || echo "   (could not fast-forward; keeping your local copy)"
else
    echo ":: Downloading the mods to $MODS"
    git clone "$REPO_URL" "$MODS"
fi
chmod +x "$MODS"/*.sh "$MODS"/autoapply/*.sh "$MODS"/scripts/*.sh "$MODS"/tools/*.sh "$MODS"/terminal/*.sh \
    "$MODS"/terminal/*/*.sh "$MODS"/dots/*.sh

link() {   # link <path in repo> <destination>
    local src="$MODS/$1" dst="$2"
    [ "$(readlink -f "$dst" 2>/dev/null)" = "$src" ] && { echo "  ok    $1 (linked)"; return; }
    mkdir -p "$(dirname "$dst")"
    if [ -e "$dst" ] && ! cmp -s "$src" "$dst"; then
        cp -a "$dst" "$BACKUPS/$(basename "$dst").$(date +%F_%H%M%S)"
        echo "  note  $1 differed; old copy saved in $BACKUPS"
    fi
    ln -sfn "$src" "$dst" && echo "  done  $1 (linked)"
}
copy_if_missing() {   # copy_if_missing <path in repo> <destination>
    [ -e "$2" ] && return
    mkdir -p "$(dirname "$2")"
    cp "$MODS/$1" "$2" && echo "  done  $1 (copied)"
}

# 2. Hyprland-side mods (files serpantinum never ships, so updates leave them alone)
echo ":: Hyprland"
if [ "$PROFILE" = personal ]; then
    link hypr/config/rules.lua   "$HYPR/config/rules.lua"
    link hypr/config/startup.lua "$HYPR/config/startup.lua"
    copy_if_missing hypr/hyprland-gui.lua "$HYPR/hyprland-gui.lua"   # monitor layout
else
    link hypr/shared/config/rules.lua "$HYPR/config/rules.lua"
    copy_if_missing hypr/shared/config/startup.lua "$HYPR/config/startup.lua"
    copy_if_missing hypr/shared/hyprland-gui.lua "$HYPR/hyprland-gui.lua"
fi

# 2b. Terminal: spinning Arch logo, framed prompt, matugen colors and kitty border (terminal/)
echo ":: Terminal"
"$MODS/terminal/install.sh"
if [ -z "$NO_CHSH" ] && command -v fish >/dev/null && [ "$(basename "$(getent passwd "$USER" | cut -d: -f7)")" != fish ]; then
    echo ":: Making fish your shell (asks for your password)"
    tty_run chsh -s "$(command -v fish)" || echo "  note  could not change the shell; run: chsh -s $(command -v fish)"
fi

# 2c. Keybinds, env, serpantinum settings, app configs (dots/)
echo ":: Dotfiles"
"$MODS/dots/install.sh"

# 2d. Sonora (music player the media widget follows)
if [ -z "$NO_SONORA" ] && ! command -v sonora >/dev/null && [ ! -x "$HOME/.local/bin/sonora" ]; then
    echo ":: Installing Sonora"
    curl -fsSL "$SONORA_INSTALLER" | sh || echo "  note  Sonora did not install; rerun this script later"
fi

# 3. Auto re-apply after every serpantinum update
[ -n "$NO_SERVICE" ] || "$MODS/autoapply/install.sh"

# 4. Apply the patches and restore the hyprland.lua additions
echo ":: Applying mods"
out="$("$MODS/apply.sh"; "$MODS/autoapply/hypr-guard.sh")"
echo "$out"

# 5. Restart the shell if it is running and something changed
if grep -q '^  done' <<<"$out" && [ -z "$NO_RESTART" ] && pgrep -x quickshell >/dev/null; then
    echo ":: Restarting serpantinum"
    serpantinumd stop >/dev/null 2>&1 || true
    sleep 1
    setsid -f serpantinumd start >/dev/null 2>&1
fi

echo
cat "$MODS/KEYBINDS.md"
echo
if [ -z "$HYPRLAND_INSTANCE_SIGNATURE" ]; then
    echo ":: Done. Log out, choose \"Hyprland\" in the session menu on the login screen, and log in."
fi
if grep -q '^  FAIL' <<<"$out"; then
    echo ":: Some mods did not apply (listed above). Open Claude in $MODS and ask it to re-port them."
    exit 1
fi
echo ":: All mods installed."
}
main "$@"
