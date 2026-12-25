-- Paste a message into an agent's prompt and press Enter. Prints the time of the
-- agent's last status, which wait.lua takes as `since`.
-- Usage: rex [-S HOST] do -s SESSION send.lua block=BLOCK text='...'
local terminal = "com.superlogical.terminal"
local block, text = rex.args.block, rex.args.text
if not block or not text then error("block= and text= are required", 0) end

local status, err = rex.block.call(terminal, "program_status", { block_id = block })
if status == nil then error(err, 0) end
local since = "none"
for _, record in ipairs(status.records or {}) do
  if record.id == nil or record.id == "" then since = record.updated_at end
end

-- A paste keeps the line breaks: typed ones would submit the first line alone.
local ok
ok, err = rex.call("block.event", {
  session_id = rex.session_id,
  block_id = block,
  event = { type = "paste", payload = { text = tostring(text) } },
})
if ok == nil then error(err, 0) end
rex.sleep(0.3)
ok, err = rex.block.call(terminal, "write", { block_id = block, data = "\r" })
if ok == nil then error(err, 0) end
print(since)
