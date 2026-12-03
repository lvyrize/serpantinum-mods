#!/usr/bin/env bash
# Reapply local serpantinum mods after updating/reinstalling serpantinum.
# Each file in patches/ is one mod and is applied on its own, so one mod that
# no longer fits the new version does not block the others.
# Then restart: serpantinumd stop && serpantinumd start

MODS_DIR="$(dirname "$(realpath "$0")")"
. "$MODS_DIR/place.sh"
TARGET="${SERPANTINUM_DIR:-$(serpantinum_src)}"

if [ ! -d "$TARGET" ]; then
    echo "serpantinum not found at $TARGET"
    exit 1
fi

applied=0
failed=()
for p in "$MODS_DIR"/patches/*.patch; do
    name="$(basename "$p" .patch)"
    # Patches listed in skip-patches (one name per line; the installer writes it for the shared profile)
    if grep -qxF "$name" "${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum-mods/skip-patches" 2>/dev/null; then
        echo "  skip  $name"
        continue
    fi
    if patch -p1 -R --dry-run -s -f -d "$TARGET" < "$p" >/dev/null 2>&1; then
        echo "  ok    $name (already applied)"
        continue
    fi
    if ! patch -p1 --dry-run -s -f -d "$TARGET" < "$p" >/dev/null 2>&1; then
        echo "  FAIL  $name (update changed these files too much; nothing changed)"
        failed+=("$name")
        continue
    fi
    # keep the pristine upstream file as *.bak (used to regenerate the patch). Then give the file its own
    # writable copy: since 2.7 installed files are read-only hardlinks into serpantinum's object store,
    # shared with other installed versions, so they must never be edited in place.
    grep '^+++ b/' "$p" | sed 's|^+++ b/||; s|\t.*||' | while read -r f; do
        cp -f "$TARGET/$f" "$TARGET/$f.bak"
        cat "$TARGET/$f.bak" > "$TARGET/$f.new" && mv -f "$TARGET/$f.new" "$TARGET/$f"
    done
    patch -p1 -s -f -d "$TARGET" < "$p" && echo "  done  $name" && applied=$((applied + 1))
done

[ ${#failed[@]} -gt 0 ] && echo && echo "Ask for help re-porting: ${failed[*]}"
[ $applied -gt 0 ] && echo && echo "Restart the shell: serpantinumd stop && serpantinumd start"
exit 0
