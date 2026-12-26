-- Print, one JSON object per line, the agents of one Rex server: the first line
-- after connecting, then a line whenever an agent changes state, and a line every
-- 30 seconds so that the reader can tell a quiet server from a dead connection.
--
-- Run by rex-sketchybar.py as `rex -S HOST do rex-agents.lua --all`.
local terminal = "com.superlogical.terminal"

local states = {}
local scheduled = false

local function fail(err)
  io.stderr:write(tostring(err), "\n")
  rex.stop(1)
end

-- An agent's own record has no id, or an empty one in an event. Records with one
-- are its subagents and tasks.
local function is_root(id)
  return id == nil or id == ""
end

local function root_record(session_id, block_id)
  local status, err = rex.block.call(terminal, "program_status", { session_id = session_id, block_id = block_id })
  if status == nil then
    -- The block can close between the listing and this call.
    io.stderr:write(block_id, ": ", tostring(err), "\n")
    return nil
  end
  for _, record in ipairs(status.records or {}) do
    if is_root(record.id) then return record end
  end
end

local function directory(session_id, block_id)
  local process = rex.block.call(terminal, "process", { session_id = session_id, block_id = block_id })
  local program = process and (process.foreground or process.child)
  return program and program.cwd or ""
end

local function terminals(view)
  local found = {}
  for _, window in ipairs(view.windows or {}) do
    for _, layer in ipairs(window.layers or {}) do
      for _, block in ipairs(layer.blocks or {}) do
        if block.creator_name == terminal then
          found[#found + 1] = { block = block.block_id, window = window.window_id }
        end
      end
    end
  end
  return found
end

-- Everything is read again on every change. An event describes one block, so
-- totals built from events would stay wrong after a missed one.
local function report()
  scheduled = false
  local list, err = rex.call("session.list")
  if list == nil then return fail(err) end
  local agents = {}
  states = {}
  for _, session in ipairs(list.sessions or {}) do
    -- A session can end between the two calls: skip it.
    local view = rex.session.view{ session_id = session.session_id }
    for _, found in ipairs(view and terminals(view) or {}) do
      local block_id = found.block
      local record = root_record(session.session_id, block_id)
      if record then
        states[block_id] = record.state
        agents[#agents + 1] = {
          session = session.session_id,
          window = found.window,
          block = block_id,
          state = record.state,
          updated_at = record.updated_at,
          cwd = directory(session.session_id, block_id),
        }
      end
    end
  end
  print(rex.json.encode({ count = #agents, agents = agents }))
end

local function schedule()
  if scheduled then return end
  scheduled = true
  rex.after(0.2, report)
end

rex.on("terminal.program_status_changed", function(ctx, ev)
  local record = ev.record
  if not is_root(ev.id) or not record then return end
  -- A working agent rewrites its message all the time. `done` twice in a row is
  -- two turns, with two different times.
  if record.state ~= states[ctx.block_id] or record.state ~= "working" then schedule() end
end)
rex.on("terminal.program_status_removed", schedule)
rex.on("block_closed", schedule)
rex.on("session_destroyed", schedule)

rex.every(30, function()
  local list, err = rex.call("session.list")
  if list == nil then return fail(err) end
  print("{}")
end)

schedule()
