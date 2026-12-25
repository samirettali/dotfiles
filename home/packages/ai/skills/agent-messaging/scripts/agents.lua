-- List the agents of a Rex server, one per line, tab-separated:
-- block, session, agent, state, working directory, title.
-- Usage: rex [-S HOST] do agents.lua
local terminal = "com.superlogical.terminal"

local list, err = rex.call("session.list")
if list == nil then error(err, 0) end

for _, session in ipairs(list.sessions or {}) do
  local id = session.session_id
  assert(rex.session.attach{ session_id = id })
  for _, block in ipairs(assert(rex.session.list_blocks{ session_id = id }).blocks or {}) do
    if block.creator_name == terminal then
      local function call(method)
        return rex.block.call(terminal, method, { session_id = id, block_id = block.block_id }) or {}
      end
      for _, record in ipairs(call("program_status").records or {}) do
        -- Records with an id are an agent's own subagents and tasks.
        if record.id == nil or record.id == "" then
          local process = call("process").foreground or {}
          print(table.concat({
            block.block_id,
            id,
            record.effective_app or record.app or process.name or "?",
            record.state or "?",
            process.cwd or "?",
            call("title").title or "",
          }, "\t"))
        end
      end
    end
  end
end
