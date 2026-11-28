-- Your startup apps and commands (serpantinum-mods). Kept out of autostart.lua, because
-- serpantinum updates overwrite that file.
--
-- Zen -> workspace 1, Vesktop -> 2, Sober (Roblox) -> 3, Steam -> tray, all without switching
-- your view. Windows are placed by class through temporary rules instead of by process ID:
-- zen-browser is a wrapper script and Sober runs through Flatpak, so the old
-- exec_cmd(..., { workspace = "N silent" }) often missed them. The rules switch off once
-- startup is over, so windows you open later appear where you are.

local STARTUP_SECONDS = 180 -- Sober can take a while to open

hl.on("hyprland.start", function()
  hl.exec_cmd("powerprofilesctl set performance")
  hl.exec_cmd("~/.config/serpantinum-mods/scripts/monitor-watch.sh")

  local rules = {
    hl.window_rule({ match = { class = "^(zen)$" }, workspace = "1 silent" }),
    hl.window_rule({ match = { class = "^(vesktop)$" }, workspace = "2 silent" }),
    hl.window_rule({ match = { class = "^(org\\.vinegarhq\\.Sober)$" }, workspace = "3 silent" }),
  }
  local starting = true

  -- Steam stays in the tray. If its main window pops up during startup anyway, close it
  -- (Steam keeps running in the tray). Small Steam windows, such as the updater, are left alone.
  hl.on("window.open", function(w)
    if not starting or w.class ~= "steam" then return end
    hl.timer(function()
      if w.title == "Steam" and w.size and w.size.x >= 800 then
        hl.dispatch(hl.dsp.window.close({ window = "address:" .. w.address }))
      end
    end, { timeout = 2000, type = "oneshot" })
  end)

  hl.exec_cmd("zen-browser")
  hl.exec_cmd("vesktop")
  hl.exec_cmd("org.vinegarhq.Sober")
  hl.exec_cmd("steam -silent")

  hl.timer(function()
    starting = false
    for _, r in ipairs(rules) do r:set_enabled(false) end
  end, { timeout = STARTUP_SECONDS * 1000, type = "oneshot" })
end)
