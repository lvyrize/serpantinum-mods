# Sourced by install.sh, terminal/install.sh and dots/install.sh.
# place <source> <destination> <label>
#   personal profile: symlink destination -> source, so edits on either side show up in git
#   shared profile:   copy once; later runs keep the file as it is, so the owner's later changes never reach
#                     this machine and its own edits are never overwritten
place() {
    local src="$1" dst="$2" label="$3"
    local state="${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum-mods"
    local backups="$state/backups"
    local profile="${PROFILE:-$(cat "$state/profile" 2>/dev/null || echo personal)}"
    mkdir -p "$backups" "$(dirname "$dst")"
    if [ "$profile" = shared ]; then
        local mark="$state/placed/${dst#"$HOME"/}"
        if [ -e "$mark" ] && [ -e "$dst" ]; then echo "  ok    $label (yours, kept)"; return; fi
        if [ -e "$dst" ] && ! cmp -s "$src" "$dst"; then
            cp -a "$dst" "$backups/$(basename "$dst").$(date +%F_%H%M%S)"
            echo "  note  $label differed; old copy saved in $backups"
        fi
        rm -f "$dst"
        cp "$src" "$dst" && mkdir -p "$(dirname "$mark")" && touch "$mark" && echo "  done  $label (copied)"
        return
    fi
    [ "$(readlink -f "$dst" 2>/dev/null)" = "$src" ] && { echo "  ok    $label (linked)"; return; }
    if [ -e "$dst" ] && ! cmp -s "$src" "$dst"; then
        cp -a "$dst" "$backups/$(basename "$dst").$(date +%F_%H%M%S)"
        echo "  note  $label differed; old copy saved in $backups"
    fi
    ln -sfn "$src" "$dst" && echo "  done  $label (linked)"
}
