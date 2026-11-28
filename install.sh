#!/usr/bin/env bash
# One-shot install of every serpantinum mod (needs serpantinum installed and `gh auth login` done):
#   gh api repos/lvyrize/serpantinum-mods/contents/install.sh -H 'Accept: application/vnd.github.raw' | bash
# Safe to rerun: it updates the clone, re-links the Hyprland files and re-applies the patches.
set -e

REPO="lvyrize/serpantinum-mods"
MODS="${XDG_CONFIG_HOME:-$HOME/.config}/serpantinum-mods"
HYPR="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
BACKUPS="${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum-mods/backups"

command -v gh >/dev/null || { echo "Install the GitHub CLI first: sudo pacman -S github-cli"; exit 1; }
[ -d "$HOME/.local/share/serpantinum/src" ] || { echo "Install serpantinum first."; exit 1; }

# 1. Get or update the repo
if [ -d "$MODS/.git" ]; then
    echo ":: Updating $MODS"
    git -C "$MODS" pull --ff-only || echo "   (could not fast-forward; keeping your local copy)"
else
    echo ":: Cloning $REPO"
    gh repo clone "$REPO" "$MODS"
fi
chmod +x "$MODS"/*.sh "$MODS"/autoapply/*.sh "$MODS"/scripts/*.sh "$MODS"/tools/*.sh "$MODS"/terminal/*.sh "$MODS"/terminal/*/*.sh

# 2. Hyprland-side mods (files serpantinum never ships, so updates leave them alone)
#    rules.lua and startup.lua are linked to the repo, so edits to them show up in git.
mkdir -p "$HYPR/config" "$BACKUPS"
for f in config/rules.lua config/startup.lua; do
    src="$MODS/hypr/$f" dst="$HYPR/$f"
    [ "$(readlink -f "$dst" 2>/dev/null)" = "$src" ] && { echo "  ok    hypr/$f (linked)"; continue; }
    if [ -e "$dst" ] && ! cmp -s "$src" "$dst"; then
        cp -a "$dst" "$BACKUPS/$(basename "$f").$(date +%F_%H%M%S)"
        echo "  note  hypr/$f differed; old copy saved in $BACKUPS"
    fi
    ln -sfn "$src" "$dst" && echo "  done  hypr/$f (linked)"
done
# Monitor layout is machine-specific: only put it in place if there is none yet.
if [ ! -e "$HYPR/hyprland-gui.lua" ]; then
    cp "$MODS/hypr/hyprland-gui.lua" "$HYPR/" && echo "  done  hypr/hyprland-gui.lua (monitor layout)"
fi

# 2b. Terminal: spinning Arch logo, framed prompt, matugen colors and kitty border (terminal/)
echo ":: Terminal"
"$MODS/terminal/install.sh"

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
if grep -q '^  FAIL' <<<"$out"; then
    echo ":: Some mods did not apply (listed above). Open Claude in $MODS and ask it to re-port them."
    exit 1
fi
echo ":: All mods installed."
