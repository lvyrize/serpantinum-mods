# serpantinum-mods

Small personal mods for [serpantinum](https://github.com/ilyamiro/serpantinum) (Quickshell + Hyprland):
- Wallpaper online search: DuckDuckGo retries, falls back to the Wallhaven API
- Dock icons tinted with the matugen palette
- Wallpaper picker favorites (Favorites tab + star on cards)

## Install on another machine
```bash
gh auth login
gh repo clone lvyrize/serpantinum-mods ~/.config/serpantinum-mods
~/.config/serpantinum-mods/apply.sh
```
Rerun `apply.sh` after a serpantinum update, then `serpantinumd stop && serpantinumd start`.
Niko, the desktop pet, lives in its own repo (`niko`).
