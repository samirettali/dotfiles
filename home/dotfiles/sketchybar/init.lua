sbar = require("sketchybar")

-- No `begin_config` and `end_config`: they draw every item in one batch, and with
-- two displays the second one's first items then stay blank until a restart.
require("bar")
require("items")

sbar.hotload(false)

sbar.event_loop()
