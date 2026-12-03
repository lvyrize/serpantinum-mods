#!/usr/bin/env bash
# Runs automatically after every serpantinum install/update (systemd path unit watching the
# installer's version file) and once at login. Re-applies the mods, restarts the shell if
# anything changed, checks the shell came back without QML errors in modded files, and if a
# mod failed or broke, shows a notification with a "Fix with Claude" button.
#
# Manual run:  ~/.config/serpantinum-mods/autoapply/reapply.sh
# Test run:    SERPANTINUM_DIR=<copy of src> NO_RESTART=1 TEST_RUN=1 ./reapply.sh

MODS="$(dirname "$(dirname "$(realpath "$0")")")"
STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
STATE="$STATE_HOME/serpantinum-mods"
LOG="$STATE/last-apply.log"
VERSION_FILE="$STATE_HOME/serpantinum/version"
. "$MODS/place.sh"
SRC="${SERPANTINUM_DIR:-$(serpantinum_src)}"
export PATH="$HOME/.local/bin:$PATH"
mkdir -p "$STATE"

exec 9>"$STATE/lock"
flock -n 9 || exit 0

# Let a running installer finish first (it writes the version file last, but be safe)
for _ in $(seq 120); do
    pgrep -f 'serpantinum-installer/install/' >/dev/null || break
    sleep 5
done

version="$(. "$VERSION_FILE" 2>/dev/null; echo "${SERPANTINUM_VERSION:-unknown}")"
tag="${TEST_RUN:+[test] }"

out="$("$MODS/apply.sh" 2>&1)"; rc=$?
applied="$(grep -c '^  done' <<<"$out")"
# Hyprland config: the installer can overwrite hyprland.lua and drop the user's require lines
hyprout="$("$MODS/autoapply/hypr-guard.sh" 2>&1)"
hypr_restored="$(grep -c '^  done' <<<"$hyprout")"
out="$out"$'\n'"$hyprout"
failed="$(grep '^  FAIL' <<<"$out" | awk '{print $2}' | xargs)"
[ $rc -ne 0 ] && [ -z "$failed" ] && failed="apply.sh (exit $rc)"
{ date '+%F %T'; echo "serpantinum $version, src: $SRC"; echo "$out"; } > "$LOG"

# The running shell's Shell.qml (2.7+ may start it through the `current` link or the resolved version path)
shell_qml() { pgrep -ax quickshell | grep -o -- '-p [^ ]*serpantinum[^ ]*/quickshell/Shell\.qml' | head -1 | cut -c4-; }
shell_running() { [ -n "$(shell_qml)" ]; }
# Launch through Hyprland (Lua config: `hyprctl dispatch exec` no longer works) so the
# program is not killed when this systemd service exits
hypr_exec() { hyprctl eval "hl.exec_cmd([[$*]])" >/dev/null 2>&1; }

broken=""
if [ "$applied" -gt 0 ] && [ -z "$NO_RESTART" ] && shell_running; then
    serpantinumd stop >/dev/null 2>&1
    sleep 1
    hypr_exec "$(command -v serpantinumd) start"
    sleep 10
    if ! shell_running; then
        broken="the shell did not come back after restart"
    else
        files="$(grep -h '^+++ b/' "$MODS"/patches/*.patch | sed 's|^+++ b/||; s|\t.*||' | xargs -n1 basename | sort -u | paste -sd'|')"
        errs="$(quickshell log -p "$(shell_qml)" 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | grep -iE 'error|is not a type|is not defined|cannot assign' | grep -E "$files" | tail -20)"
        [ -n "$errs" ] && broken="QML errors in modded files" && { echo; echo "== QML errors after restart"; echo "$errs"; } >> "$LOG"
    fi
fi

notify() { notify-send -a "Serpantinum mods" "$@"; }

if [ -z "$failed" ] && [ -z "$broken" ]; then
    [ "$applied" -gt 0 ] && notify -u low "${tag}Mods re-applied" "Serpantinum $version: $applied mod(s) applied and the shell restarted."
    [ "$hypr_restored" -gt 0 ] && notify -u normal "${tag}Hyprland config restored" "The update replaced hyprland.lua; your rules, HyprMod settings and env hook were added back. Log out and in once so the env hook runs."
    exit 0
fi

problem="${failed:+these mods no longer apply: $failed}${failed:+${broken:+; }}${broken}"
cat > "$STATE/fix-prompt.txt" <<EOF
${tag}Serpantinum was updated to $version and my mods need attention: $problem.
The apply log is at $LOG. Follow CLAUDE.md in this folder: back up every file before you change it,
re-port the broken mod(s) to the new version (check first whether upstream now does the same thing natively),
regenerate the patch(es) in patches/, run ./apply.sh until everything reports ok, then restart the shell
and check it works.
EOF

choice="$(timeout 12h notify-send -a "Serpantinum mods" -u critical -A fix="Fix with Claude" -A log="Show log" \
    "${tag}Serpantinum mods need fixing" "Update to $version: $problem.")"
case "$choice" in
    fix) hypr_exec "$MODS/autoapply/fix-with-claude.sh" ;;
    log) hypr_exec "kitty --title serpantinum-mods-log less $LOG" ;;
esac
exit 0
