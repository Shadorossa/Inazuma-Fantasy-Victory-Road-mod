-- Technique cut-in skip (option row `cutin_skip`): a fresh A / Enter press in a match ends the running technique,
-- Keshin, Armed, Miximax or transformation cut-in; the match goes on with the same result.
-- The graft basicqol_cutin_skip asks CMND_BASICQOL_CUTIN_SKIP from event_menu's Step (docs/mods/basicqol.md, B14), and
-- sends CMND_BASICQOL_CUTIN_SKIP_NOTE in the frames the input changed: the press check logs a cut-in the press did not end.
local running_event = require("lib/running_event")
local input_controllers = require("lib/input_controllers")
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
-- The press check of the running cut-in (B14 «Press check»): what event_menu's input notes saw, logged at its end.
local check = {}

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
  check.skipped = true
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

-- The input controllers now as one log text, and the event controllers' state: "blocked" (one on hears no key), "heard"
-- (one on hears keys) or "off" (none on).
local function controllers_now()
  local list, why = input_controllers.list()
  if not list then
    return "not read (" .. why .. ")", "not read"
  end
  local by_crc = input_controllers.names(VRFW.config("cutin_skip.controllers") or {})
  local events = input_controllers.names(VRFW.config("cutin_skip.event_controllers") or {})
  local parts, blocked, heard = {}, false, false
  for _, controller in ipairs(list) do
    parts[#parts + 1] = input_controllers.describe(controller, by_crc)
    if events[controller.name] ~= nil and controller.on then
      blocked = blocked or not controller.heard
      heard = heard or controller.heard
    end
  end
  return table.concat(parts, " > "), blocked and "blocked" or (heard and "heard" or "off")
end

-- Which skip device is down now: "pad A", "Enter" or nil.
local function device_down()
  local pad = VRFW.input.pad()
  local bit = VRFW.config("cutin_skip.press_pad")
  if type(pad) == "number" and type(bit) == "number" and math.floor(pad / bit) % 2 == 1 then
    return "pad A"
  end
  local keys = VRFW.config("cutin_skip.press_keys")
  if type(keys) == "table" and #keys > 0 and VRFW.input.key(table.unpack(keys)) then
    return "Enter"
  end
  return nil
end

local function note(controller)
  if not playing or tonumber(VRFW.option(OPTION)) ~= 1 then
    return
  end
  if check.event == nil then
    local event = running_event.current()
    check.event = event.slot and event.name or ""
    check.label = event.slot and event.label or ("not read (" .. event.why .. ")")
    check.at_start, check.events = controllers_now()
  end
  local down = device_down()
  if down and not check.down then
    check.presses = check.presses + 1
    check.heard = check.heard + (controller ~= 0 and 1 or 0)
    check.at_press = check.at_press or (controllers_now())
  end
  check.down = down ~= nil
end

-- (controller) -> 0. event_menu's Step sends it in the frames the input changed, with the index of the event controller
-- that answers CMD_BASICQOL_CUTIN_SKIP (0 = none): the press check of the running cut-in.
function BasicQOL.CutinSkipNote(controller)
  local ok, err = pcall(note, tonumber(controller) or 0)
  if not ok then
    warn("press check failed: " .. tostring(err))
  end
  return 0
end

-- The press check's line when a listed cut-in ended with a press it did not skip, or with no event controller hearing keys.
local function report()
  if check.event == nil or check.skipped or not listed("events", check.event) or listed("not_events", check.event) then
    return
  end
  if check.presses == 0 and check.events == "heard" then
    return
  end
  log(string.format("press check: %s played to its end: %d press(es) of pad A / Enter, %d heard by CMD_BASICQOL_CUTIN_SKIP, event controllers %s; controllers at its start: %s; at the first press: %s",
    check.label, check.presses, check.heard, check.events, check.at_start, check.at_press or "no press"))
end

VRFW.on("match:cutin_start", function()
  playing = true
  pending_slot = nil
  check = { presses = 0, heard = 0 }
end)

VRFW.on("match:cutin_end", function()
  playing = false
  pending_slot = nil
  local ok, err = pcall(report)
  if not ok then
    warn("press check failed: " .. tostring(err))
  end
  check = {}
end)
