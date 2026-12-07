-- The event the game plays now (a pre-match scene, a technique cut-in): read it, name it, run it to its end.
-- Structs in Features/Prematch/Patches/prematch.toml; used by prematch_skip.lua and cutin_skip.lua.
local running_event = {}

-- The event manager holds its slots from its own address, one every SLOT_SIZE bytes (BasicQOL.EventSlot size).
local SLOT_SIZE = 0x7E0
local SLOT_COUNT = 20
-- An event name is read up to its first zero byte, this many bytes at most.
local NAME_MAX = 32
-- The timeline state of an event that reached its end.
running_event.TIMELINE_ENDED = 4

-- The bytes at `at` up to the first zero, "" when not readable.
local function read_text(at)
  local bytes = VRFW.memory.read_array("u8", at, NAME_MAX)
  if type(bytes) ~= "table" then
    return ""
  end
  local out = {}
  for i = 1, #bytes do
    if bytes[i] == 0 then
      break
    end
    out[#out + 1] = string.char(bytes[i])
  end
  return table.concat(out)
end

-- The event's name from its event_env_config row, "" when it cannot be read.
local function name_of(slot)
  local row = slot.name_row ~= 0 and VRFW.memory.struct("BasicQOL.EventNameRow", slot.name_row)
  if not row or row.name == 0 then
    return ""
  end
  return read_text(row.name)
end

-- The event's name for a log line, or its row id when the name cannot be read.
local function label_of(slot, name)
  if name ~= "" then
    return name
  end
  local row = slot.name_row ~= 0 and VRFW.memory.struct("BasicQOL.EventNameRow", slot.name_row)
  return row and string.format("unnamed (row id 0x%08X)", row.id) or "unnamed (no row)"
end

-- The running event: { slot, timeline, address, index, name, label }, or { why } when there is none.
function running_event.current()
  local manager = VRFW.game["Event.Manager"]()
  if type(manager) ~= "number" or manager == 0 then
    return { why = "no event manager" }
  end
  local index = VRFW.memory.struct("BasicQOL.EventManager", manager).current
  if index >= SLOT_COUNT then
    return { why = "current slot " .. index .. " out of range" }
  end
  local address = manager + index * SLOT_SIZE
  local slot = VRFW.memory.struct("BasicQOL.EventSlot", address)
  if not slot then
    return { why = "slot " .. index .. " not readable" }
  end
  local timeline = slot.timeline ~= 0 and VRFW.memory.struct("BasicQOL.EventTimeline", slot.timeline)
  if not timeline then
    return { why = "slot " .. index .. " has no timeline" }
  end
  local name = name_of(slot)
  return { slot = slot, timeline = timeline, address = address, index = index, name = name, label = label_of(slot, name) }
end

-- Stops the event's sounds and seeks it to its end the way the game's own skip does (through its cut table when it has one).
-- Returns true when its timeline reached the end in this frame (false: a blocking command stops it; ask again later).
function running_event.run_to_end(event)
  local slot, timeline = event.slot, event.timeline
  VRFW.call("Audio.StopEventSounds", event.address, 0.0, 1)
  if (slot.cuts ~= 0 and slot.cut_count ~= 0) or slot.free_seek ~= 0 then
    VRFW.call("Event.Seek", event.address, -1.0)
  else
    VRFW.call("Event.TimelineSeek", slot.timeline, -1.0, 1)
  end
  slot.skip_to = -1.0
  return timeline.state == running_event.TIMELINE_ENDED
end

return running_event
