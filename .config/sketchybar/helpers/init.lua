-- Load the SbarLua build that matches sketchybarrc's interpreter.
local lua_version = assert(_VERSION:match("^Lua (%d+%.%d+)$"))
package.cpath = os.getenv("HOME") .. "/.local/share/sketchybar_lua/" .. lua_version .. "/?.so;" .. package.cpath

-- Run Make after first paint. Recipes signal when a helper was rebuilt so
-- watchers that started before the binary was available can be restarted.
return function()
	local dir = os.getenv("HOME") .. "/.config/sketchybar/helpers"
	local targets = require("settings").t3_activity and "all t3_activity" or "all"
	local cmd = "cd '" .. dir:gsub("'", "'\\''") .. "' && make -s " .. targets
	sbar.exec(cmd, function(out, code)
		if code ~= 0 then
			print("Helper build failed. See the SketchyBar log.")
		elseif out and out:find("rebuilt", 1, true) then
			sbar.exec("sketchybar --reload")
		end
	end)
end
