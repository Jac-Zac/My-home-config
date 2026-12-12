local colors = require("colors")
local settings = require("settings")
local P = require("helpers.popup")
local json = require("helpers.json")

local home = os.getenv("HOME")
local directory = (os.getenv("T3CODE_HOME") or home .. "/.config/t3") .. "/userdata"
local cache = home .. "/.cache/sketchybar"
local seen_path = cache .. "/t3-activity-seen"
local seen = os.date("!%Y-%m-%dT%H:%M:%S.000Z")
local file = io.open(seen_path)
if file then
	local saved = file:read("l")
	file:close()
	if saved and saved:match("^%d%d%d%d%-%d%d%-%d%dT") then seen = saved end
end

local function save_seen(timestamp)
	local temp = seen_path .. ".tmp"
	local out = io.open(temp, "w")
	if not out then return end
	local written = out:write(timestamp, "\n")
	if out:close() and written then return os.rename(temp, seen_path) end
end

local function quote(value)
	return "'" .. value:gsub("'", "'\\''") .. "'"
end

local function url_part(value)
	return (value:gsub("[^%w%-._~]", function(char) return string.format("%%%02X", char:byte()) end))
end

local specs = {
	{ "finished", 0xf42e, colors.catppuccin.green },
	{ "attention", 0xf41f, colors.catppuccin.yellow },
	{ "running", 0xf469, colors.catppuccin.blue },
}
local items, names = {}, {}
for _, spec in ipairs(specs) do
	local name, glyph, color = table.unpack(spec)
	local item = sbar.add("item", "widgets.t3_activity." .. name, {
		position = "right", drawing = false,
		icon = { string = utf8.char(glyph), color = color, font = P.nerd(14), padding_left = 0, padding_right = 4 },
		label = { color = colors.white, font = P.mono(settings.font.sizes.numbers), padding_left = 0, padding_right = 0 },
	})
	items[#items + 1] = item
	names[#names + 1] = item.name
end
local bracket = sbar.add("bracket", "widgets.t3_activity", names, { drawing = false, background = { drawing = false } })
local watcher = sbar.add("item", { drawing = false, updates = true })

local states = { "attention", "running", "queued", "finished" }
local groups = { attention = {}, running = {}, queued = {}, finished = {} }
local environment, last_paint = "", ""

local function outstanding_finished()
	local count, newest = 0, nil
	for _, row in ipairs(groups.finished) do
		if row.unreviewed and row.time > seen then
			count = count + 1
			newest = newest or row
		end
	end
	return count, newest
end

local function paint_bar()
	local counts = { outstanding_finished(), #groups.attention, #groups.running }
	local queued_only = counts[3] == 0 and #groups.queued > 0
	local visible = { counts[1] > 0, counts[2] > 0, counts[3] > 0 or queued_only }
	local key = table.concat(counts, ":") .. (queued_only and ":queued" or "")
	if key == last_paint then return end
	last_paint = key

	local right, left
	for i, show in ipairs(visible) do
		if show then right, left = right or i, i end
	end
	for i, item in ipairs(items) do
		item:set({
			drawing = visible[i],
			padding_left = i == left and settings.item_padding or 3,
			padding_right = i == right and 4 or 3,
			icon = i == 3 and { color = queued_only and P.H.dim or colors.catppuccin.blue } or nil,
			label = { string = counts[i] > 0 and tostring(counts[i]) or "" },
		})
	end
	bracket:set({ drawing = right ~= nil })
end

local popup = P.new("t3_activity", bracket)
local titles = { attention = "Needs you", running = "Running", queued = "Queued or waiting", finished = "Recently finished" }
local providers = {
	codex = { utf8.char(0xec81), colors.white },
	claudeAgent = { utf8.char(0xec82), colors.catppuccin.peach },
}
local headers, popup_rows = {}, {}
for _, state in ipairs(states) do
	headers[state] = popup:header(titles[state])
	popup_rows[state] = {}
	for i = 1, 3 do
		local item = popup:row({
			drawing = false,
			icon = { font = P.nerd(14), padding_left = P.PAD, padding_right = 6 },
			label = { font = P.mono(), color = P.H.text, padding_left = 0, padding_right = 0 },
		})
		popup_rows[state][i] = item
		item:subscribe("mouse.clicked", function()
			local row = groups[state][i]
			if row and environment ~= "" then
				local url = "t3code://threads/" .. url_part(environment) .. "/" .. url_part(row.id)
				popup:close()
				sbar.exec("/usr/bin/open " .. quote(url))
			end
		end)
	end
end
local clear_finished = popup:text("Clear finished badge")
clear_finished:set({ drawing = false })
clear_finished:subscribe("mouse.clicked", function()
	local _, newest = outstanding_finished()
	if not newest or not save_seen(newest.time) then return end
	seen = newest.time
	popup:close()
	P.batch(paint_bar)
end)
popup:done()

local function paint_popup()
	for _, state in ipairs(states) do
		local rows = groups[state]
		local title = #rows > 3 and titles[state] .. " · " .. #rows or titles[state]
		local color = state == "attention" and colors.catppuccin.yellow
			or state == "finished" and colors.catppuccin.green or P.H.dim
		headers[state]:set({ drawing = #rows > 0, label = { string = title, color = color } })
		for i, item in ipairs(popup_rows[state]) do
			local row = rows[i]
			if row then
				local glyph = providers[row.provider]
				local project = P.fit(row.project:gsub("%c", " "), 14)
				local title_width = P.FULL - 3 - (utf8.len(project) or 0) - 2
				local label = P.spread(P.fit(row.title:gsub("%c", " "), title_width), project, P.FULL - 3)
				item:set({ drawing = true, icon = { string = glyph[1], color = glyph[2] }, label = { string = label } })
			else
				item:set({ drawing = false })
			end
		end
	end
	clear_finished:set({ drawing = outstanding_finished() > 0 })
end

popup:bind(items, function() P.batch(paint_popup) end)

watcher:subscribe("t3_activity_changed", function(event)
	local snapshot = event.SNAPSHOT
	if type(snapshot) == "string" then
		local ok, decoded = pcall(json.decode, snapshot)
		if not ok then return end
		snapshot = decoded
	end
	if type(snapshot) ~= "table" or type(snapshot.rows) ~= "table" then return end
	environment = snapshot.environment or ""
	local next_groups = { attention = {}, running = {}, queued = {}, finished = {} }
	local needs, inserted = {}, {}
	for _, row in ipairs(snapshot.rows) do
		if row.state == "attention" then needs[row.id] = true end
	end
	for _, row in ipairs(snapshot.rows) do
		local state = row.state == "waiting" and "queued" or row.state
		local key = state .. row.id
		if next_groups[state] and providers[row.provider] and not inserted[key]
			and (not needs[row.id] or state == "attention" or state == "finished") then
			inserted[key] = true
			table.insert(next_groups[state], row)
		end
	end
	groups = next_groups
	P.batch(function()
		paint_bar()
		if popup:is_open() then paint_popup() end
	end)
end)

sbar.delay(0, function()
	local helper = home .. "/.config/sketchybar/helpers/t3_activity"
	sbar.exec("mkdir -p " .. quote(cache) .. "; if [ ! -e " .. quote(seen_path) .. " ]; then printf '%s\\n' "
		.. quote(seen) .. " > " .. quote(seen_path) .. "; fi; if [ -d " .. quote(directory)
		.. " ] && [ -x " .. quote(helper) .. " ]; then exec " .. quote(helper) .. " " .. quote(directory)
		.. ' "$PPID" "$(command -v sketchybar)"; fi')
end)
