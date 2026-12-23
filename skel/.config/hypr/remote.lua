-- Nested Hyprland for Moonshine's "Hyprland Desktop" stream (see the Remote Access docs).
-- Loads hyprland.lua without its host-only startup hooks (hypridle, udiskie, lid, tinty).

local on = hl.on
local skipped = { ["hyprland.start"] = true, ["monitor.added"] = true, ["monitor.removed"] = true }
hl.on = function(event, fn)
	if skipped[event] then
		return
	end
	return on(event, fn)
end

dofile(os.getenv("HOME") .. "/.config/hypr/hyprland.lua")
hl.on = on

-- Moonshine preloads aq-clamp.so for this Hyprland only; apps started in the session must not inherit it.
hl.env("LD_PRELOAD", "")

-- Render every frame: the stream shows black once a nested Hyprland stops sending new frames.
hl.config({ debug = { vfr = false } })

hl.on("hyprland.start", function()
	hl.exec_cmd("waybar & mako & hyprpaper")
	hl.exec_cmd("$HOME/.config/hypr/scripts/apply-wallpaper.sh")
end)
