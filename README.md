# Niko + serpantinum mods

Personal mods for [serpantinum](https://github.com/ilyamiro/serpantinum) (Quickshell + Hyprland), including
**Niko**, a 3D OneShot desktop pet with a Claude brain.

## Install
```bash
git clone <this repo> ~/.config/serpantinum-mods
cd ~/.config/serpantinum-mods
./install.sh
```
The installer checks/installs packages, signs in to Claude, applies the mods, asks what Niko should call you and starts him.
After a serpantinum update, run `./apply.sh` again to re-apply the patch.

## Commands
`niko run | kill | restart | status` · `niko skins` (use your own picture, the name follows the file name) ·
`niko personality` (default, tsundere, dumb, sarcastic, chaotic, cheerleader, custom)

## Other mods
Wallpaper online search (Wallhaven fallback), matugen-tinted dock icons, wallpaper favorites.

## Notes
- `serpantinum-mods.patch` holds all text changes; `files/` holds binary assets (Niko's model); `tools/` has the model conversion scripts.
- Niko's 3D model is a third-party download: check its license and credit the modeler before making this repo public.
- See `CLAUDE.md` for architecture notes.
