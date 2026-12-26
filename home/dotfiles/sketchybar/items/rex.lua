local alerts = require("alerts")
local cjson = require("cjson")
local colors = require("colors")
local popup = require("popup")

-- Agents waiting for you, on this Mac and on the Rex hosts: blocked or failed,
-- and finished but not looked at yet. Hidden while there is none.
--
-- `rex-sketchybar`, a launchd agent, triggers `rex_agents` with the counts.
-- Nothing here polls. The rows come from a file that agent writes, read only
-- when the popup opens.
--
-- Both counts stay visible at once: blocked and done are different urgencies,
-- and with several agents pending the colour alone cannot say which is which.
local DETAIL = (os.getenv("HOME") or "") .. "/.cache/sketchybar/rex-agents.json"

local DOT = "●"
local STATE_COLOR = {
	blocked = colors.red,
	failed = colors.red,
	done = colors.turquoise,
	unreachable = colors.grey70,
}

-- Rows are created once and shown or hidden. Adding and removing them per event
-- would need the ordering kept in sync, and a failure halfway leaves ghosts.
local MAX_ROWS = 10

sbar.add("event", "rex_agents")

local item = sbar.add("item", "rex.agents", {
	position = "left",
	drawing = false,
	updates = "on",
	icon = { font = { style = "Bold" }, color = STATE_COLOR.blocked },
	label = { font = { style = "Bold" }, color = STATE_COLOR.done },
})

local rows = {}
for index = 1, MAX_ROWS do
	rows[index] = sbar.add("item", "rex.agents.row." .. index, {
		position = "popup.rex.agents",
		drawing = false,
		icon = { string = DOT, padding_right = 6 },
		label = { max_chars = 40 },
	})
end

local function read_pending()
	local handle = io.open(DETAIL, "r")
	if not handle then
		return {}
	end
	local contents = handle:read("a")
	handle:close()
	local ok, decoded = pcall(cjson.decode, contents)
	if not ok or type(decoded) ~= "table" or type(decoded.agents) ~= "table" then
		return {}
	end
	return decoded.agents
end

local function row_label(entry)
	if entry.status == "unreachable" then
		return ("%s · unreachable"):format(entry.host)
	end
	local label = ("%s · %s"):format(entry.project, entry.status)
	return entry.host == "local" and label or ("%s · %s"):format(entry.host, label)
end

local function row_click(entry)
	local close = ("sketchybar --set %s popup.drawing=off"):format(item.name)
	if entry.status == "unreachable" then
		return close
	end
	-- REX_SKETCHYBAR_BIN is set in sketchybarrc: a click_script runs through a
	-- shell that does not have the nix profile on PATH.
	return ("%s; %s focus %q %q %q %q"):format(
		close,
		REX_SKETCHYBAR_BIN,
		entry.host,
		entry.session,
		entry.window,
		entry.block
	)
end

local function fill_popup()
	local pending = read_pending()
	for index = 1, MAX_ROWS do
		local entry = pending[index]
		if entry then
			rows[index]:set({
				drawing = true,
				icon = { color = STATE_COLOR[entry.status] or colors.grey70 },
				label = { string = row_label(entry) },
				click_script = row_click(entry),
			})
		else
			rows[index]:set({ drawing = false })
		end
	end
	-- More pending than rows: say so rather than silently dropping them.
	if #pending > MAX_ROWS then
		rows[MAX_ROWS]:set({
			label = { string = ("+%d more"):format(#pending - MAX_ROWS + 1) },
			click_script = "",
		})
	end
end

item:subscribe("rex_agents", function(env)
	local blocked = tonumber(env.blocked) or 0
	local done = tonumber(env.done) or 0
	local unreachable = tonumber(env.unreachable) or 0

	alerts.show("rex", blocked + done + unreachable > 0)
	if blocked + done + unreachable == 0 then
		item:set({ drawing = false, popup = { drawing = false } })
		return
	end

	-- A grey dot alone means that a host with agents on it does not answer.
	local only_unreachable = blocked + done == 0
	item:set({
		drawing = true,
		icon = {
			string = blocked > 0 and (DOT .. " " .. blocked) or only_unreachable and DOT or "",
			color = only_unreachable and STATE_COLOR.unreachable or STATE_COLOR.blocked,
		},
		label = { string = done > 0 and (DOT .. " " .. done) or "" },
	})

	-- Keep an open popup honest instead of showing the previous state.
	local popup = item:query()
	if popup and popup.popup and popup.popup.drawing == "on" then
		fill_popup()
	end
end)

popup.setup(item, fill_popup, "left")
