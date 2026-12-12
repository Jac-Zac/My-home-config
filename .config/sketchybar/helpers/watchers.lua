-- Match only this user's helper and its exact arguments across bar reloads.
local M = {}
local dir = os.getenv("HOME") .. "/.config/sketchybar/helpers/"

local function quote(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- Commands here are fixed by the widgets. Escape paths for pkill's regex.
local function stop(cmd)
	local pattern = (dir .. cmd):gsub("([^%w /_%-])", "\\%1")
	return "pkill -u $(id -u) -fx " .. quote(pattern)
end

function M.stop(cmd)
	sbar.exec(stop(cmd))
end

function M.start(helper, event)
	local trigger = "sketchybar --trigger " .. event
	local cmd = helper .. " " .. trigger
	sbar.exec(stop(cmd) .. "; nohup " .. quote(dir) .. helper .. " " .. quote(trigger) .. " >/dev/null 2>&1 &")
end

return M
