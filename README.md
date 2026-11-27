# serpantinum-mods

Small personal mods for [serpantinum](https://github.com/ilyamiro/serpantinum) (Quickshell + Hyprland):
- Wallpaper online search: DuckDuckGo retries, falls back to the Wallhaven API
- Dock icons tinted with the theme colour
- Dock liquid glass without the white rim streak on the left fillet
- Game profile: games (Steam, Roblox/Sober) tear for lower input lag (rule in `~/.config/hypr/config/rules.lua`)
- Auto re-apply after every update, incl. restoring your `hyprland.lua` additions (`autoapply/`)

## Install on another machine
```bash
gh auth login
gh repo clone lvyrize/serpantinum-mods ~/.config/serpantinum-mods
~/.config/serpantinum-mods/apply.sh
~/.config/serpantinum-mods/autoapply/install.sh   # re-apply automatically after every update
```
Rerun `apply.sh` after a serpantinum update (it applies each mod in `patches/` separately and lists any that need re-porting), then `serpantinumd stop && serpantinumd start`.
Niko, the desktop pet, lives in its own repo (`niko`).
