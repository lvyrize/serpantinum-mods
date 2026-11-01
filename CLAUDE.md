# Serpantinum mods (wallpaper + dock)

The user runs the **serpantinum** dotfiles (github.com/ilyamiro/serpantinum: Quickshell + Hyprland, CachyOS/Arch).
This folder holds their local wallpaper/dock changes so they survive serpantinum updates. **Keep token use low**
(limited Claude plan): read only the files a task needs, keep replies short, prefer small targeted edits.
**Niko (the desktop pet) moved to its own repo/folder: `~/.config/niko-pet`** (github.com/lvyrize/niko).

## Where things live
- Serpantinum install (edited in place): `~/.local/share/serpantinum/src`. Restart the shell: `serpantinumd stop && serpantinumd start`
- Edited originals are kept next to each file as `*.bak`
- This folder: `serpantinum-mods.patch` (all text changes), `apply.sh` (re-applies after an update).
  Git repo (private): github.com/lvyrize/serpantinum-mods.
- **After changing a modded file, regenerate the patch** (diff `.bak` vs current) and check with `./apply.sh` ("already applied").

## Mods
1. Wallpaper online search (`scripts/wallpaper/get_ddg_links.py`): DuckDuckGo retries, falls back to the Wallhaven API.
2. Dock icons tinted with matugen (`quickshell/dock/DockAppButton.qml`, `DockRunningButton.qml`, MultiEffect).
3. Wallpaper picker favorites (`quickshell/wallpaper/WallpaperPicker.qml`): Favorites tab + glass star on cards,
   stored in `~/.local/state/serpantinum/wallpaper/favorites.txt`.
