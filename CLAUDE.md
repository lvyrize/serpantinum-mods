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
- Install on a new machine (one line, see README): `install.sh` clones/pulls, links `hypr/`, runs
  `autoapply/install.sh`, `apply.sh`, `hypr-guard.sh`, restarts the shell. Test: `HOME=<tmp> NO_SERVICE=1 NO_RESTART=1`. Logs: `journalctl --user -u serpantinum-mods`.

## Hyprland-side mods (user-owned files, not touched by serpantinum updates)
- Kept in this repo under `hypr/`: `config/rules.lua` and `config/startup.lua` are **symlinked** from
  `~/.config/hypr/config/` (edit either path, commit here). `hypr/hyprland-gui.lua` (HyprMod monitor layout) is a copy,
  installed only when missing.
- Game profile in `~/.config/hypr/config/rules.lua`: `allow_tearing = true` + `immediate = true` rule for
  `steam_app_N`, `org.vinegarhq.Sober`, `gamescope` (tearing = lower input lag; VRR is off, 240 Hz). No daemon.
  Power profile is already `performance` permanently, so no switching. Sober autostarts at login (always open).
- Startup apps in `~/.config/hypr/config/startup.lua` (required from hyprland.lua; the guard re-adds that line):
  Zen -> ws1, Vesktop -> ws2, Sober -> ws3 via temporary class rules (`hl.window_rule(...)`, switched off with
  `r:set_enabled(false)` after 180 s), Steam `-silent` and its main window closed to tray if it pops up during
  startup. Also runs `powerprofilesctl set performance` and `scripts/monitor-watch.sh`.
  `config/autostart.lua` is kept identical to upstream (updates overwrite it).
- Hyprland 0.57 Lua API notes: dispatch = `hl.dispatch(hl.dsp.window.move({ workspace = "9", follow = false,
  window = "address:0x..." }))`; `hl.timer(fn, { timeout = ms, type = "oneshot" })`; events via `hl.on("window.open", fn)`
  (w.class, w.title, w.address, w.size.x); list APIs with `hyprctl repl '<lua>'`.

## Tools
- `tools/gpu-log.sh [minutes]`: logs Sonora state, GPU busy/clock, VRAM, GTT spill and top GPU users every 2 s to
  `~/.local/state/serpantinum-mods/gpu-log.txt`. Used to chase the Sonora/Cyberpunk FPS drop (Sonora uses 0% GPU
  when hidden or covered, ~7% when visible; 150 MB VRAM; PipeWire quantum unaffected; no raised GPU queue priority).
- `tools/lower-priority.sh PID [NICE]`: renices every thread of a process and its children (default nice 10).
  `~/.config/hypr/config/rules.lua` runs it for Sonora on `window.open`. Cause of the Sonora FPS drop (2026-11-27):
  apps launched from Hyprland/quickshell inherit nice -12, the game runs at -5 (ananicy), and Cyberpunk uses FSR 3
  frame generation, whose pacing thread drops generated frames when it is preempted, so FPS fell to the raw rate.
- In-game FPS can be read from the Steam overlay counter: `grim -g "0,0 40x20"`, mask green pixels with
  `magick -fx "(g-r>0.25)?0:1" -scale 600%`, then `tesseract --psm 7` (first token).
- Tearing check: `hyprctl monitors -j` → `solitary`, `activelyTearing`. Any overlay-layer surface blocks both.

## Mods
1. Wallpaper online search (`scripts/wallpaper/get_ddg_links.py`): DuckDuckGo retries, falls back to the Wallhaven API.
2. Dock icons tinted with the theme primary colour (`quickshell/dock/DockAppButton.qml`, `DockRunningButton.qml`,
   MultiEffect) — `patches/20-dock-icon-tint.patch`.
2b. Dock liquid-glass rim off (`reusables/display/AttachedSurface.qml` gets a `rim` property, `dock/DockContainer.qml`
   sets `rim: 0`) — `patches/25-dock-glass-rim.patch`. Since 2.5.4 the shader lights edges from the upper left and drew
   a white streaky line on the dock's left fillet.
2c. Floating quick-actions edge strips hidden while a fullscreen window is focused (`quickactions/FloatingEdgeTrigger.qml`
   gets `fullscreenHere`, `quickactions/Floating.qml` uses it in the four triggers' `visible`) —
   `patches/40-fullscreen-tearing.patch`. The strips are 3 px overlay-layer surfaces; while any overlay surface is mapped,
   Hyprland never makes the fullscreen game solitary, so the game profile's tearing never engaged.
2d. Media widget follows only Sonora: `singletons/audio/MprisController.qml` gets `allowedPlayers` + `isAllowedPlayer()`
   (filters `activePlayer`, so bar, lock screen, popout and desktop widgets all ignore Zen/TikTok/YouTube) and
   `bar/faces/media/MediaFace.qml` filters its player list — `patches/30-media-sonora-only.patch`.
3. ~~Wallpaper picker favorites~~ — retired 2026-11-27: serpantinum 2.5.4 ships its own Favorites tab + star
   (stored in `~/.cache/serpantinum/wallpaper/favorites.txt`; the old mod's list was merged into it).
   Old patch kept in `patches/retired/` for reference; apply.sh ignores it.

## Terminal (`terminal/`)
- Every file is **symlinked** into place by `terminal/install.sh` (edit either path, commit here): kitty.conf, fish
  config + `fish_prompt`/`fish_right_prompt`, `~/.config/fastfetch/archfetch.py` (+ ring/logo data, `panel.jsonc`),
  `~/.config/matugen/` (config, apply.sh, templates), `matugen-terminal.{path,service}`, `~/.local/share/arch-rebrand/`.
- `archfetch.py`: replays the clip's ring (150 frames) with a braille Arch logo spinning like a coin; a forked spinner
  keeps animating at the idle prompt and is stopped by fish (`__archfetch_stop` on preexec/exit and on Enter, Ctrl+C,
  Ctrl+L, Tab). Info card data comes from `fastfetch -c panel.jsonc --pipe`. Layout needs 101 columns (half-tile);
  `PROMPT_LINES = 2` must match the prompt (blank line + 2 lines). `--static` prints without the spinner.
- Colors: `matugen/apply.sh` (run by `matugen-terminal.path` when the wallpaper changes) writes generated files that
  are NOT in git: `kitty/themes/matugen.conf`, `fastfetch/colors.json` + `config.jsonc`, `fish/prompt-colors.fish`,
  `hypr/config/kitty-border.lua` (required with pcall from `hypr/config/rules.lua`; border tweaks go in
  `matugen/templates/hypr-kitty-border.lua`, applied live by its post_hook via `hyprctl eval`).
