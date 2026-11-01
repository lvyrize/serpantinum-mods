# Serpantinum mods + Niko desktop pet

The user runs the **serpantinum** dotfiles (github.com/ilyamiro/serpantinum: Quickshell + Hyprland, CachyOS/Arch).
This folder holds their local changes so they survive serpantinum updates. **Keep token use low** (the user's
Claude plan is limited): read only the files a task needs, keep replies short, and prefer small targeted edits.

## Where things live
- Serpantinum install (edited in place): `~/.local/share/serpantinum/src` (`quickshell/`, `scripts/`, `assets/`)
- Restart the shell: `serpantinumd stop && serpantinumd start`. Logs: `/run/user/1000/quickshell/by-id/*/log.log`
- Edited originals are kept next to each file as `*.bak`
- This folder: `serpantinum-mods.patch` (all text changes), `files/` (binary assets: Niko's 3D model),
  `apply.sh` (re-applies everything after an update and links `~/.local/bin/niko`), `install.sh` (full installer: packages, Claude sign-in, apply, settings, start),
  `README.md`, `tools/` (model conversion scripts). This folder is a git repo (branch main) meant for a private GitHub repo
- **After changing any modded file, regenerate the patch** (diff `.bak` vs current for edited files, `/dev/null` vs current
  for new files; list below) and re-copy `quickshell/dock/niko/` into `files/`. Check with `./apply.sh`
  ("already applied") and against a fresh copy of the `.bak` originals.

## Mods
1. Wallpaper online search (`scripts/wallpaper/get_ddg_links.py`): DuckDuckGo retries, falls back to the Wallhaven API.
2. Dock icons tinted with matugen (`quickshell/dock/DockAppButton.qml`, `DockRunningButton.qml`, MultiEffect).
3. Wallpaper picker favorites (`quickshell/wallpaper/WallpaperPicker.qml`): Favorites tab + glass star on cards,
   stored in `~/.local/state/serpantinum/wallpaper/favorites.txt`.
4. **Niko** (OneShot character), a 3D desktop pet with a Claude brain. See below.

Patched files: `scripts/wallpaper/get_ddg_links.py`, `quickshell/dock/{DockAppButton,DockRunningButton,DockWindow,Dock}.qml`,
`quickshell/dock/qmldir`, `quickshell/wallpaper/WallpaperPicker.qml`.
New files: `scripts/niko/{nullscape.txt,niko_rpc.py,niko_brain.py,steamlib.py,musiclib.py,niko_play.sh,niko}`, `quickshell/dock/{NikoPet,NikoWindow}.qml`,
`quickshell/NikoShell.qml`, `quickshell/dock/niko/` (model: `Niko3D.qml`, `meshes/`, `maps/face_*.png`).

## Niko architecture
- Own Quickshell process: `quickshell -p .../quickshell/NikoShell.qml`, controlled by the `niko` CLI
  (`niko run | kill | status`; status shows CPU/RAM/GPU via /proc + amdgpu fdinfo, and token stats).
  `niko run` sources `scripts/caching.sh` so serpantinum env vars exist (without them paths break).
- `Dock.qml` runs `niko run --auto` at startup (skipped after `niko kill`, which leaves a `disabled` flag).
  `DockWindow.qml` writes dock/bar geometry to `$XDG_RUNTIME_DIR/serpantinum/niko/dock.json` for Niko.
- `NikoWindow.qml`: full-screen transparent overlay, input mask only on Niko and the bubble (whole screen while carried).
- `NikoPet.qml`: everything else: placement (floor/dock/bar/carried), expressions (face textures), idle behaviors,
  local commands (`localCommand()`, no tokens), `perform()` for actions, reminders, music control (MPRIS),
  app/site/video awareness (Hyprland rawEvent activewindow/activewindowv2/windowtitlev2), cursor follow (Hyprland socket).
  Avoids main-shell singletons that poll (SysData/Weather/NotificationManager): reads files instead.
  Ambient motion is stepped at 15 fps (60 fps animations cost ~25% CPU; now ~2%).
- `niko_brain.py`: one long-running `claude -p` stream-json session (Haiku), replies stream in.
  Reply format `[mood] text {remember: fact} <do: action>`. Token-optimized: ~230-token persona, fresh session every
  5 turns and after any library-list turn, thinking off (`--effort low` + `--settings {"alwaysThinkingEnabled": false}`),
  side-effect actions only when the user's wording asks for them. Claude Code adds a ~1.5k-token floor per session.
- `steamlib.py`: Steam library from local `appinfo.vdf` (v29) + `localconfig.vdf`. `musiclib.py`: Sonora's read-only
  cache (Apple Music + Spotify songs/playlists, recent plays). The user plays Apple Music in Sonora; "Spotify" means
  the separate Spotify desktop app (not installed yet). `niko_play.sh`: Apple links -> `sonora play` (Sonora 0.46+),
  spotify: links -> Spotify app.
- Config: `~/.config/serpantinum/niko.json` (model, limits, proactive, autoTalk, followCursor, shareVideoTitles...).
  State: `~/.local/state/serpantinum/niko/` (memory.json, stats.json, todo.json, reminders.json, place.json).
- Testing without disturbing the real shell: put a test `ShellRoot` file in `quickshell/` (Quickshell refuses modules
  outside the config folder), run `quickshell -p` on it, grab images with `grabToImage`; delete the test file after.
  3D previews render with `QT_QPA_PLATFORM=wayland qml6` (offscreen renders blank). Locale is Turkish: use `LC_ALL=C`
  in scripts that print decimals.

## Possible next project
Porting Niko to other Linux desktops and Windows, with installers: make Niko standalone (own bubble/theme instead of
serpantinum's, optional Hyprland features); Windows needs a PySide6 host since Quickshell is Linux-only.
The 3D model is a third-party download: check its license and credit the modeler before sharing.

## Notes
- Water reminder: `NikoPet.qml` Timer, every `waterMinutes` (niko.json, default 90, 0 = off), skipped while idle.
- Nov 2026: Niko's Quickshell process crashed repeatedly (Qt 6.12 Quick3D `reindex()` assertion on first scene sync).
  Mitigation: the View3D is hidden for the first 1.2 s (`modelHolder.viewReady`). If it still crashes, report upstream (Qt/quickshell).
- `niko restart` = kill + run. `niko run` starts a watcher (`niko _watch`) that respawns Niko after Quick3D aborts
  (crash dialog off via QS_DISABLE_CRASH_HANDLER) and also starts `niko_rpc.py`.
- Level cheers: `niko_rpc.py` proxies Discord's IPC socket (renames Vesktop's `discord-ipc-0` to `.niko-real`, binds its own,
  forwards everything, writes the latest SET_ACTIVITY to `$XDG_RUNTIME_DIR/serpantinum/niko/presence.json`; log in
  `~/.local/state/serpantinum/niko/rpc.log`). `NikoPet.qml` FileView parses "level|stage|floor|wave|round N" and cheers when it rises.
  Nullscape's actual presence text is unverified: check rpc.log after playing and adjust the regex.
- Typing an app's name, or "open X", opens the best desktop-entry match locally (`openBestApp`); Steam apps count as games.
- `niko_rpc.py` runs detached and survives `niko restart` (restarting it drops Sober's Discord connection and presence vanishes
  until the game restarts); only `niko kill` stops it and restores Discord's socket.
- `nullscape.txt` = Nullscape fact sheet (from nullscape.wiki), sent to the brain only when the message names the game or the
  presence says Nullscape. Thin on enemy stats/spawn levels (wiki per-enemy pages not fetched): extend it if the user wants more.
- `scripts/niko/nullscape/*.txt` (38 per-topic pages, copied from `files/`): line 1 keywords, line 2 facts; `nullscape_pages()` in
  `niko_brain.py` sends only pages whose keyword is in the message (max ~1400 chars). Gaps: ??? enemy, Chaos/Party modes, individual
  upgrade/curse/Delusion effects.
- Fullscreen: `NikoWindow.qml` keeps its window mapped (transparent) and only hides Niko (`info.hidden = fsNow && !cheering`); `fsNow` comes from
  Hyprland events + `hyprctl -j activeworkspace` (instant). Hiding/recreating the window took ~7 s (3D scene rebuild). A level-up cheer
  shows Niko over fullscreen for 9 s. Hyprland uses Lua dispatch: `hyprctl dispatch 'hl.dsp.window.fullscreen()'` to test.
