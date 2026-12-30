-- The event the game plays now (a pre-match scene, a technique cut-in): read it, name it, move it forward, run it to
-- its end. Call: in a handler (not while the script loads).
--- Library: the event the game plays now, and jumps along it.
local running_event = {}

-- The event manager holds its slots from its own address, one every EventSlot (the profile's EventSlot size).
local SLOT_COUNT = 20
-- The slot states: playing.
running_event.PLAYING = 8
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
  local row = slot.NameRow ~= 0 and VRFW.memory.struct("EventNameRow", slot.NameRow)
  if not row or row.Name == 0 then
    return ""
  end
  return read_text(row.Name)
end

-- The event's name for a log line, or its row id when the name cannot be read.
local function label_of(slot, name)
  if name ~= "" then
    return name
  end
  local row = slot.NameRow ~= 0 and VRFW.memory.struct("EventNameRow", slot.NameRow)
  return row and string.format("unnamed (row id 0x%08X)", row.Id) or "unnamed (no row)"
end

--- VRFW.match.running_event.current(): the running event: { slot, timeline, address, index, name, label }, or { why } when there is none.
function running_event.current()
  local manager = VRFW.game["Event.Manager"]()
  if type(manager) ~= "number" or manager == 0 then
    return { why = "no event manager" }
  end
  local size = VRFW.memory.size_of("EventSlot")
  if not size then
    return { why = "the game profile has no EventSlot size" }
  end
  local index = VRFW.memory.struct("EventManager", manager).Current
  if index >= SLOT_COUNT then
    return { why = "current slot " .. index .. " out of range" }
  end
  local address = manager + index * size
  local slot = VRFW.memory.struct("EventSlot", address)
  if not slot then
    return { why = "slot " .. index .. " not readable" }
  end
  local timeline = slot.Timeline ~= 0 and VRFW.memory.struct("EventTimeline", slot.Timeline)
  if not timeline then
    return { why = "slot " .. index .. " has no timeline" }
  end
  local name = name_of(slot)
  return { slot = slot, timeline = timeline, address = address, index = index, name = name, label = label_of(slot, name) }
end

--- VRFW.match.running_event.seek(event, seconds): moves the event forward to `seconds` (the start of a cut), through its cut table when it has one; negative = its end.
function running_event.seek(event, seconds)
  local slot = event.slot
  if (slot.Cuts ~= 0 and slot.CutCount ~= 0) or slot.FreeSeek ~= 0 then
    VRFW.call("Event.Seek", event.address, seconds)
  else
    VRFW.call("Event.TimelineSeek", slot.Timeline, seconds, 1)
  end
  slot.SkipTo = -1.0
end

--- VRFW.match.running_event.run_to_end(event): stops the event's sounds and seeks it to its end the way the game's own skip does. True when its timeline reached the end in this frame (false: a blocking command stops it; ask again later).
function running_event.run_to_end(event)
  VRFW.call("Audio.StopEventSounds", event.address, 0.0, 1)
  running_event.seek(event, -1.0)
  return event.timeline.State == running_event.TIMELINE_ENDED
end

return running_event
