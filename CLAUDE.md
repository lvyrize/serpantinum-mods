# Serpantinum mods (wallpaper + dock)

The user runs the **serpantinum** dotfiles (github.com/ilyamiro/serpantinum: Quickshell + Hyprland, CachyOS/Arch).
This folder holds their local wallpaper/dock changes so they survive serpantinum updates. **Keep token use low**
(limited Claude plan): read only the files a task needs, keep replies short, prefer small targeted edits.
**Niko (the desktop pet) moved to its own repo/folder: `~/.config/niko-pet`** (github.com/lvyrize/niko).

## Where things live
- Serpantinum install (edited in place): `~/.local/share/serpantinum/src`. Restart the shell: `serpantinumd stop && serpantinumd start`
- Edited originals are kept next to each file as `*.bak`
- This folder: `patches/NN-name.patch` (one patch per mod, paths relative to `src/`), `apply.sh` (applies each
  patch on its own after an update; a mod that no longer fits is reported as FAIL and the others still apply).
  Git repo (private): github.com/lvyrize/serpantinum-mods.
- **After changing a modded file, regenerate that mod's patch** (`diff -u --label a/F --label b/F F.bak F`)
  and check with `./apply.sh` ("already applied"). Test on a copy with `SERPANTINUM_DIR=<copy> ./apply.sh`.
- Previous install versions: `~/.cache/serpantinum-installer` is a git checkout; `git reflog` lists past installs.
- Backups of edits made by Claude: `~/.local/state/serpantinum-mods/backups/`.

## Auto-reapply after updates (`autoapply/`)
- systemd user units `serpantinum-mods.path` (watches `~/.local/state/serpantinum/version`, written last by the
  installer) and `serpantinum-mods.service` (also runs at login) run `autoapply/reapply.sh`: apply.sh, restart the
  shell via `hyprctl dispatch exec` if anything changed, check the shell is up with no QML errors in modded files.
- On failure: critical notification with "Fix with Claude" (opens kitty + claude here with
  `~/.local/state/serpantinum-mods/fix-prompt.txt`) and "Show log" (`last-apply.log`).
- `autoapply/hypr-guard.sh` (run by reapply.sh): the installer copies upstream `~/.config/hypr/hyprland.lua` over the
  user's when upstream changes it, dropping `require("config/rules")`, `require("hyprland-gui")` and the env hook.
  The guard re-appends `autoapply/hyprland-additions.lua` if all three are missing (FAIL if only some are).
- Hyprland 0.57 uses a **Lua config**: `hyprctl dispatch exec ...` does NOT work; launch with
  `hyprctl eval 'hl.exec_cmd([[cmd args]])'`. Runtime options: `hyprctl eval 'hl.config({ general = { ... } })'` (merges).
- Install on a new machine: `autoapply/install.sh`. Logs: `journalctl --user -u serpantinum-mods`.

## Hyprland-side mods (user-owned files, not touched by serpantinum updates)
- Game profile in `~/.config/hypr/config/rules.lua`: `allow_tearing = true` + `immediate = true` rule for
  `steam_app_N`, `org.vinegarhq.Sober`, `gamescope` (tearing = lower input lag; VRR is off, 240 Hz). No daemon.
  Power profile is already `performance` permanently, so no switching. Sober autostarts at login (always open).

## Mods
1. Wallpaper online search (`scripts/wallpaper/get_ddg_links.py`): DuckDuckGo retries, falls back to the Wallhaven API.
2. Dock icons tinted with the theme primary colour (`quickshell/dock/DockAppButton.qml`, `DockRunningButton.qml`,
   MultiEffect) — `patches/20-dock-icon-tint.patch`.
2b. Dock liquid-glass rim off (`reusables/display/AttachedSurface.qml` gets a `rim` property, `dock/DockContainer.qml`
   sets `rim: 0`) — `patches/25-dock-glass-rim.patch`. Since 2.5.4 the shader lights edges from the upper left and drew
   a white streaky line on the dock's left fillet.
3. ~~Wallpaper picker favorites~~ — retired 2026-11-27: serpantinum 2.5.4 ships its own Favorites tab + star
   (stored in `~/.cache/serpantinum/wallpaper/favorites.txt`; the old mod's list was merged into it).
   Old patch kept in `patches/retired/` for reference; apply.sh ignores it.
