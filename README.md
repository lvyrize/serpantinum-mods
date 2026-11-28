# serpantinum-mods

Small personal mods for [serpantinum](https://github.com/ilyamiro/serpantinum) (Quickshell + Hyprland):
- Wallpaper online search: DuckDuckGo retries, falls back to the Wallhaven API
- Dock icons tinted with the theme colour
- Dock liquid glass without the white rim streak on the left fillet
- Media widget only follows Sonora (browser tabs like TikTok/YouTube in Zen are ignored; edit `allowedPlayers` in `patches/30-media-sonora-only.patch` to add players)
- Game profile: games (Steam, Roblox/Sober) tear for lower input lag (rule in `~/.config/hypr/config/rules.lua`)
- Terminal (`terminal/`): kitty + fish + fastfetch with a spinning Arch logo, an info card and a framed prompt,
  colors from the wallpaper via matugen, and a thin matugen-colored border on kitty windows
- Auto re-apply after every update, incl. restoring your `hyprland.lua` additions (`autoapply/`)

## Install (one line)
Needs serpantinum installed and the GitHub CLI logged in (`gh auth login`):
```bash
gh api repos/lvyrize/serpantinum-mods/contents/install.sh -H 'Accept: application/vnd.github.raw' | bash
```
It clones (or updates) this repo to `~/.config/serpantinum-mods`, links the Hyprland files (`hypr/`), installs the
auto re-apply watcher, applies every patch and restarts the shell. Safe to rerun.
Niko, the desktop pet, lives in its own repo (`niko`).
