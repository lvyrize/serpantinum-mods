
-- serpantinum-mods: your additions (re-added automatically if an update replaces this file)
require("config/rules")
require("config/startup")

-- HyprMod managed settings
require("hyprland-gui")
hl.on("hyprland.start", function ()
  hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
  hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
end)
