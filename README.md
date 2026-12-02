# serpantinum-mods

Small personal mods for [serpantinum](https://github.com/ilyamiro/serpantinum) (Quickshell + Hyprland):
- Dock icons tinted with the theme colour
- Dock liquid glass without the white rim streak on the left fillet
- Media widget only follows Sonora (browser tabs like TikTok/YouTube in Zen are ignored; edit `allowedPlayers` in `patches/30-media-sonora-only.patch` to add players)
- Game profile: games (Steam, Roblox/Sober) tear for lower input lag (rule in `~/.config/hypr/config/rules.lua`)
- Terminal (`terminal/`): kitty + fish + fastfetch with a spinning Arch logo, an info card and a framed prompt,
  colors from the wallpaper via matugen, and a thin matugen-colored border on kitty windows
- Auto re-apply after every update, incl. restoring your `hyprland.lua` additions (`autoapply/`)
- Personal dotfiles (`dots/`): Hyprland keybinds and env, btop, cava, mpv, micro, fish `kill`, default apps
  (`mimeapps.list`) and the serpantinum shell settings

## Install on a fresh CachyOS (KDE Plasma is fine)
Open a terminal (Konsole in KDE) and paste:
```bash
curl -fsSL https://raw.githubusercontent.com/lvyrize/serpantinum-mods/main/install.sh | bash
```
It asks for your password, installs Hyprland and the packages it needs, runs serpantinum's own installer (answer
its questions; the defaults are fine, pick Hyprland if asked), then puts the mods, terminal look, keybinds and
settings in place and installs Sonora. When it is done, log out, choose **Hyprland** in the session menu on the
login screen and log in. The keybinds are in [KEYBINDS.md](KEYBINDS.md) (SUPER + Q opens a terminal).

Two profiles, remembered per machine:
- **shared** (default): the look, keybinds, dock, top bar, terminal and Sonora. Leaves out the game profile
  (tearing), startup apps, monitor layout, weather location, dock pins, the Arch rebrand and personal app configs.
- **personal**: everything as on my PC. Put `PERSONAL=1` before `bash`: `... | PERSONAL=1 bash`.

Safe to rerun; anything it replaces is backed up to `~/.local/state/serpantinum-mods/backups`. Skip steps with
`NO_PACKAGES=1`, `NO_SERVICE=1`, `NO_RESTART=1`, `NO_SONORA=1` or `NO_CHSH=1`.

`serpantinum/settings.json` and `mimeapps.list` are copied once, not linked (the apps rewrite them), so later UI
changes are kept. After changing settings, run `dots/save.sh` to copy them back into the repo (without the weather
location), then commit. `FORCE_SETTINGS=1` makes the installer copy them again.

Niko, the desktop pet, lives in its own repo (`niko`).
