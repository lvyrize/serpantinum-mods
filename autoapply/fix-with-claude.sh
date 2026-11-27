#!/usr/bin/env bash
# Opens Claude Code in a terminal in the mods folder with the prompt reapply.sh wrote.
MODS="$(dirname "$(dirname "$(realpath "$0")")")"
PROMPT_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum-mods/fix-prompt.txt"
CLAUDE="$(command -v claude || echo "$HOME/.local/bin/claude")"
exec kitty --title "Fix serpantinum mods" --directory "$MODS" "$CLAUDE" "$(cat "$PROMPT_FILE")"
