local cjson = require("cjson")
local colors = require("colors")
local icons = require("icons")
local popup = require("popup")

-- Percentages used.
local WARN = 75
local CRITICAL = 90
local BAR_WIDTH = 90
-- Accounts per agent in the bar. The popup has all of them.
local SLOTS = 4
-- A popup cell is as tall as its item's background. Rows take the height of the
-- bar, 32 to 40 points, so a taller, invisible background opens space above
-- every account but the first; the title drops to its foot.
local HEADING_HEIGHT = 64
local HEADING_DROP = -13
-- `ai-usage watch` polls every 5 minutes; a login it cannot read turns grey.
local STALE_SECONDS = 900
local USAGE_FILE = (os.getenv("HOME") or "") .. "/.cache/sketchybar/ai-usage.json"
local AGENTS = {
	{ key = "claude", name = "Claude", icon = icons.claude, color = colors.claude },
	{ key = "codex", name = "Codex", icon = icons.codex, color = colors.white },
	{ key = "agy", name = "Antigravity", icon = icons.antigravity, color = colors.white },
}

-- One percentage per account, its most used window. The popup has every window
-- of every account, and the resets left. USAGE_FILE lists each agent's accounts
-- from the most expensive plan, and the first one gets the coloured icon.
--
-- `ai-usage watch`, a launchd agent, writes USAGE_FILE and triggers `ai_usage`.
-- The minute timer only re-reads the file, to zero a window once it resets.

-- The popup hangs from an item of its own at the right edge of the group:
-- Sketchybar draws no popup for an item it does not draw, and any agent's can hide.
local anchor = sbar.add("item", "usage", {
	position = "right",
	drawing = false,
	updates = "on",
	update_freq = 60,
	icon = { drawing = false },
	label = { drawing = false },
	padding_left = 0,
	padding_right = 0,
})

local agent_names = {}
local bar_items = {}

-- Right-side items render rightmost first, so the last agent comes first, and so
-- does its last account. An item added later would land left of the whole group,
-- so every slot exists from the start.
for index = #AGENTS, 1, -1 do
	local agent = AGENTS[index]
	agent_names[agent.key] = agent.name
	bar_items[agent.key] = {}
	for slot = SLOTS, 1, -1 do
		bar_items[agent.key][slot] = sbar.add("item", ("usage.%s.%d"):format(agent.key, slot), {
			position = "right",
			drawing = false,
			updates = "on",
			icon = {
				string = agent.icon,
				font = icons.app_font,
				color = slot == 1 and agent.color or colors.grey70,
			},
		})
	end
end

local function color_for(percent)
	if percent >= CRITICAL then
		return colors.red
	end
	if percent >= WARN then
		return colors.yellow
	end
	return colors.white
end

local function window_name(seconds)
	return seconds < 86400 and ("%dh"):format(seconds // 3600) or ("%dd"):format(seconds // 86400)
end

local function instant(at)
	local left = at - os.time()
	if left < 20 * 3600 then
		return os.date("%H:%M", at)
	end
	return os.date(left < 7 * 86400 and "%a %H:%M" or "%d %b", at)
end

-- cjson decodes null as a userdata, which `tonumber` refuses.
local function number(value)
	return type(value) == "number" and value or nil
end

local function read_sections()
	local handle = io.open(USAGE_FILE, "r")
	if not handle then
		return {}
	end
	local contents = handle:read("a")
	handle:close()
	local ok, document = pcall(cjson.decode, contents)
	if not ok or type(document) ~= "table" or type(document.sections) ~= "table" then
		return {}
	end

	local now = os.time()
	local sections = {}
	for _, raw in ipairs(document.sections) do
		local section = {
			agent = raw.agent,
			account = raw.account,
			email = type(raw.email) == "string" and raw.email or "",
			group = raw.group,
			url = raw.url,
			stale = raw.polled == true and now - raw.at > STALE_SECONDS,
			worst = 0,
			windows = {},
			resets = {},
		}
		local previous = sections[#sections]
		section.first = not previous or previous.agent ~= section.agent or previous.account ~= section.account
		for _, window in ipairs(raw.windows) do
			local at = number(window.resets_at)
			local percent = math.ceil(window.percent)
			-- The numbers change only when an agent runs, so a window that reset
			-- since then still carries its old percentage.
			if at and at <= now then
				percent, at = 0, nil
			end
			section.worst = math.max(section.worst, percent)
			section.windows[#section.windows + 1] =
				{ name = window_name(window.seconds), percent = percent, resets_at = at }
		end
		for _, reset in ipairs(raw.resets) do
			local at = number(reset.expires_at)
			if not at or at > now then
				section.resets[#section.resets + 1] = { name = reset.name, left = reset.left, expires_at = at }
			end
		end
		sections[#sections + 1] = section
	end
	return sections
end

local rows = {}
local signature

-- Popup rows cannot be inserted between others, so a change in which rows there
-- are builds all of them again.
local function build_popup(sections)
	local parts = {}
	for _, section in ipairs(sections) do
		parts[#parts + 1] = ("%s:%s:%s:%d:%d"):format(section.agent, section.account, section.group or "", #section.windows, #section.resets)
	end
	local wanted = table.concat(parts, "|")
	if wanted == signature then
		return
	end
	signature = wanted
	for _, row in ipairs(rows) do
		sbar.remove(row.item)
	end
	rows = {}

	local function add(kind, update, ...)
		local item = sbar.add(kind, "usage.row." .. #rows + 1, ...)
		rows[#rows + 1] = { item = item, update = update }
	end
	for position, section in ipairs(sections) do
		local click = ("/usr/bin/open %q; %s --set %s popup.drawing=off"):format(section.url, SKETCHYBAR_BIN, anchor.name)
		if section.first then
			local gap = position > 1
			add("item", function(item, current)
				local account = current[position]
				item:set({ label = { string = account.email .. (account.stale and " (cached)" or "") } })
			end, {
				position = "popup." .. anchor.name,
				-- The height counts even with `drawing` off.
				background = gap and { drawing = true, color = 0x00000000, height = HEADING_HEIGHT } or {},
				icon = { string = agent_names[section.agent], padding_right = 2, y_offset = gap and HEADING_DROP or 0 },
				label = { color = colors.grey70, y_offset = gap and HEADING_DROP or 0 },
				click_script = click,
			})
		end
		if section.group then
			add("item", function() end, {
				position = "popup." .. anchor.name,
				icon = { string = section.group, color = colors.grey70 },
				label = { drawing = false },
				click_script = click,
			})
		end
		for index in ipairs(section.windows) do
			add("slider", function(item, current)
				local window = current[position].windows[index]
				local color = color_for(window.percent)
				-- Monospace plus fixed fields: the reset times stack in one column.
				local at = window.resets_at and instant(window.resets_at) or ""
				item:set({
					icon = { string = ("%-3s %10s"):format(window.name, at) },
					slider = { percentage = window.percent, highlight_color = color },
					label = { string = ("%d%%"):format(window.percent), color = color },
				})
			end, BAR_WIDTH, {
				position = "popup." .. anchor.name,
				icon = { color = colors.grey70, width = 142, align = "left" },
				label = { align = "right", width = 44, padding_left = 6 },
				slider = popup.slider,
				click_script = click,
			})
		end
		for index in ipairs(section.resets) do
			add("item", function(item, current)
				local reset = current[position].resets[index]
				local text = ("%d %s %s"):format(reset.left, reset.name, reset.left == 1 and "reset" or "resets")
				if reset.expires_at then
					text = text .. ", expires " .. instant(reset.expires_at)
				end
				item:set({ icon = { string = text } })
			end, {
				position = "popup." .. anchor.name,
				icon = { color = colors.turquoise },
				label = { drawing = false },
				click_script = click,
			})
		end
	end
end

local function render()
	local sections = read_sections()
	local accounts = {}
	for _, agent in ipairs(AGENTS) do
		accounts[agent.key] = {}
	end
	for _, section in ipairs(sections) do
		local worst = accounts[section.agent]
		if section.first then
			worst[#worst + 1] = 0
		end
		worst[#worst] = math.max(worst[#worst], section.worst)
	end
	for key, items in pairs(bar_items) do
		for slot, item in ipairs(items) do
			local percent = accounts[key][slot]
			item:set({
				drawing = percent ~= nil,
				label = { string = ("%d%%"):format(percent or 0), color = color_for(percent or 0) },
			})
		end
	end
	anchor:set({ drawing = #sections > 0 })

	build_popup(sections)
	for _, row in ipairs(rows) do
		row.update(row.item, sections)
	end
end

sbar.add("event", "ai_usage")
anchor:subscribe({ "forced", "routine", "system_woke", "ai_usage" }, render)

local toggle = popup.setup(anchor, render)
for _, items in pairs(bar_items) do
	for _, item in pairs(items) do
		item:subscribe("mouse.clicked", toggle)
	end
end

render()
