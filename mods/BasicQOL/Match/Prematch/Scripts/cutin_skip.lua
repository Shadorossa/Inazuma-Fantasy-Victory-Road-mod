-- Technique cut-in skip (option row `cutin_skip`): a fresh A / Enter press in a match ends the running technique,
-- Keshin, Armed, Miximax or transformation cut-in; the match goes on with the same result.
-- The graft basicqol_cutin_skip asks CMND_BASICQOL_CUTIN_SKIP from event_menu's Step (docs/mods/basicqol.md, B14).
local running_event = require("lib/running_event")
local log, warn = VRFW.logger("cut-in skip")

BasicQOL = BasicQOL or {}

local OPTION = "cutin_skip"
-- The event slot state of a playing event, and the timeline state of a playing timeline.
local EVENT_SLOT_PLAYING = 8
local TIMELINE_PLAYING = 2
-- Answers of CMND_BASICQOL_CUTIN_SKIP.
local NOTHING, ENDED, ASK_AGAIN = 0, 1, 2

local playing = false
local skips = 0
-- The slot whose timeline stopped at a blocking command, and how often it was asked again.
local pending_slot = nil
local pending_asks = 0

-- Whether `name` starts with one of the prefixes of the list `key` of options.toml [config.cutin_skip].
local function listed(key, name)
  local prefixes = VRFW.config("cutin_skip." .. key)
  if type(prefixes) ~= "table" then
    warn("options.toml [config.cutin_skip] " .. key .. " missing: no cut-in is skipped")
    return false
  end
  for _, prefix in ipairs(prefixes) do
    if type(prefix) == "string" and prefix ~= "" and name:sub(1, #prefix) == prefix then
      return true
    end
  end
  return false
end

local function end_event(event)
  if running_event.run_to_end(event) then
    pending_slot = nil
    return ENDED
  end
  pending_slot = event.address
  return ASK_AGAIN
end

local function skip()
  if not playing or tonumber(VRFW.option(OPTION)) ~= 1 then
    return NOTHING
  end
  local event = running_event.current()
  if event.slot == nil then
    log("not skipped: " .. event.why)
    return NOTHING
  end
  if pending_slot == event.address then
    pending_asks = pending_asks + 1
    if pending_asks > VRFW.config("cutin_skip.ask_limit") then
      log(string.format("%s still blocked after %d tries: it plays on", event.label, pending_asks - 1))
      pending_slot = nil
      return NOTHING
    end
    return end_event(event)
  end
  if not listed("events", event.name) or listed("not_events", event.name) then
    return NOTHING
  end
  local timeline = event.timeline
  if event.slot.state ~= EVENT_SLOT_PLAYING or timeline.state ~= TIMELINE_PLAYING or timeline.clock < VRFW.config("cutin_skip.min_seconds") then
    return NOTHING
  end
  skips = skips + 1
  pending_asks = 0
  log(string.format("[%d] %s ended at %.2f s", skips, event.label, timeline.clock))
  return end_event(event)
end

-- () -> 1 ended, 2 ask again next Step, 0 nothing done. A failure answers 0 (the event plays on) instead of switching
-- the script off.
function BasicQOL.CutinSkip()
  local ok, answer = pcall(skip)
  if ok then
    return answer
  end
  warn("failed: " .. tostring(answer))
  pending_slot = nil
  return NOTHING
end

VRFW.on("match:cutin_start", function()
  playing = true
  pending_slot = nil
end)

VRFW.on("match:cutin_end", function()
  playing = false
  pending_slot = nil
end)
