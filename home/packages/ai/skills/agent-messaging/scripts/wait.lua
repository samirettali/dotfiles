-- Wait until an agent has stopped working, then print its state, or "timeout".
-- With `since`, printed by send.lua, the state from before the message does not
-- count.
-- Usage: rex [-S HOST] do -s SESSION wait.lua block=BLOCK [since=TIME] [seconds=600]
local block = rex.args.block
if not block then error("block= is required", 0) end

for _ = 1, rex.args.seconds or 600 do
  local status, err = rex.block.call("com.superlogical.terminal", "program_status", { block_id = block })
  if status == nil then error(err, 0) end
  for _, record in ipairs(status.records or {}) do
    local root = record.id == nil or record.id == ""
    if root and record.state ~= "working" and record.updated_at ~= rex.args.since then
      print(record.state)
      return
    end
  end
  rex.sleep(1)
end
print("timeout")
