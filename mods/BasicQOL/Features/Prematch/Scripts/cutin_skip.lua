-- vrfw: after = "prematch_skip.lua"
-- Technique cut-in skip (option row `cutin_skip`): a fresh A / Enter press in a match ends the running technique,
-- Special Tactics, Keshin, Armed, Miximax or transformation cut-in; the match goes on with the same result.
-- The graft basicqol_cutin_skip asks CMND_BASICQOL_CUTIN_SKIP from event_menu's Step (docs/mods/basicqol.md, B14): on a
-- press it asks whether the cut-in can end (CHECK), fades the screen to black with the game's own fade, ends the cut-in
-- under the black (END), waits until the match camera is the one drawn (BACK) and fades back in. It sends
-- CMND_BASICQOL_CUTIN_SKIP_NOTE in the frames the input changed: the press check logs a cut-in the press did not end.
local running_event = require("lib/running_event")
local input_controllers = require("lib/input_controllers")
local log, warn = VRFW.logger("cut-in skip")

BasicQOL = BasicQOL or {}

local OPTION = "cutin_skip"
-- The event slot state of a playing event, and the timeline state of a playing timeline.
local EVENT_SLOT_PLAYING = 8
local TIMELINE_PLAYING = 2
-- The questions of CMND_BASICQOL_CUTIN_SKIP and its answers to END.
local CHECK, END, BACK = 0, 1, 2
local NOTHING, ENDED, ASK_AGAIN = 0, 1, 2

local playing = false
local skips = 0
-- The cut-in a CHECK said can end ({ address, timeline, label }), kept until the fade in.
local chosen = nil
-- VRFW.now_ms() when the cut-in was ended under the black (the BACK wait's start).
local black_since = nil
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

-- CHECK: the fade-out seconds when the running cut-in can be ended now (a listed cut-in playing for min_seconds), else 0.
local function can_end()
  if not playing or tonumber(VRFW.option(OPTION)) ~= 1 then
    return 0
  end
  local event = running_event.current()
  if event.slot == nil then
    log("not skipped: " .. event.why)
    return 0
  end
  if not listed("events", event.name) or listed("not_events", event.name) then
    return 0
  end
  local timeline = event.timeline
  if event.slot.State ~= EVENT_SLOT_PLAYING or timeline.State ~= TIMELINE_PLAYING or timeline.Clock < VRFW.config("cutin_skip.min_seconds") then
    return 0
  end
  chosen = { address = event.address, timeline = event.slot.Timeline, label = event.label, clock = timeline.Clock }
  pending_slot, pending_asks, black_since = nil, 0, nil
  check.skipped = true
  return VRFW.config("cutin_skip.fade_out_seconds")
end

-- END, the screen black: ends the cut-in CHECK chose (1 ended, 2 ask again next Step, 0 nothing done: it is over or
-- another event plays).
local function finish()
  if chosen == nil then
    return NOTHING
  end
  black_since = black_since or VRFW.now_ms()
  local event = running_event.current()
  if event.slot == nil or event.address ~= chosen.address or event.slot.Timeline ~= chosen.timeline
      or event.slot.State ~= EVENT_SLOT_PLAYING then
    log(string.format("%s was over before the screen was black: nothing to end", chosen.label))
    return NOTHING
  end
  if pending_slot == event.address then
    pending_asks = pending_asks + 1
    if pending_asks > VRFW.config("cutin_skip.ask_limit") then
      log(string.format("%s still blocked after %d tries: it plays on under the black until it ends", chosen.label, pending_asks - 1))
      pending_slot = nil
      return NOTHING
    end
    return end_event(event)
  end
  skips = skips + 1
  log(string.format("[%d] %s ended at %.2f s (pressed at %.2f s), the screen black", skips, event.label, event.timeline.Clock, chosen.clock))
  return end_event(event)
end

-- The name crc of the camera drawn now (slot 0 of the camera manager), nil when it cannot be read.
local function drawn_camera()
  local manager = VRFW.game["Camera.Manager"]()
  if type(manager) ~= "number" or manager == 0 then
    return nil
  end
  local cameras = VRFW.memory.struct("CameraManager", manager)
  if not cameras or cameras.Count == 0 or cameras.List == 0 then
    return nil
  end
  local first = VRFW.memory.struct("CameraSlot", cameras.List)
  local camera = first and first.Camera ~= 0 and VRFW.memory.struct("Camera", first.Camera)
  return camera and camera.Name or nil
end

-- BACK, the cut-in ended under the black: the fade-in seconds once the match has its camera back (the drawn camera is
-- not the event camera, or another event plays: its own scene follows), else 0. After black_max_seconds it answers the
-- fade-in anyway and logs what it saw.
local function back()
  if chosen == nil then
    return VRFW.config("cutin_skip.fade_in_seconds")
  end
  black_since = black_since or VRFW.now_ms()
  local camera = drawn_camera()
  local event = running_event.current()
  local other = event.slot ~= nil and event.slot.State == EVENT_SLOT_PLAYING and event.slot.Timeline ~= chosen.timeline
  local waited = VRFW.now_ms() - black_since
  local why
  if camera ~= nil and camera ~= VRFW.config("cutin_skip.event_camera") then
    why = string.format("camera 0x%08X drawn", camera)
  elseif other then
    why = "the next event " .. event.label .. " plays"
  elseif waited >= VRFW.config("cutin_skip.black_max_seconds") * 1000 then
    warn(string.format("%s: the match did not take its camera back within %d ms (drawn %s): fade in anyway", chosen.label,
      waited, camera and string.format("0x%08X", camera) or "not read"))
    why = "black wait over"
  else
    return 0
  end
  log(string.format("%s: fade in after %d ms of black (%s)", chosen.label, waited, why))
  chosen, black_since = nil, nil
  return VRFW.config("cutin_skip.fade_in_seconds")
end

local QUESTIONS = { [CHECK] = can_end, [END] = finish, [BACK] = back }

-- (question) -> CHECK: fade-out seconds or 0; END: 1 ended, 2 ask again next Step, 0 nothing done; BACK: fade-in seconds
-- or 0 (not yet). A failure answers 0 for CHECK and END (the cut-in plays on) and the fade-in for BACK (never a screen
-- left black), instead of switching the script off.
function BasicQOL.CutinSkip(question)
  local ask = QUESTIONS[tonumber(question) or -1]
  if ask == nil then
    warn("unknown question " .. tostring(question))
    return 0
  end
  local ok, answer = pcall(ask)
  if ok then
    return answer
  end
  warn("failed: " .. tostring(answer))
  pending_slot = nil
  if ask == back then
    chosen, black_since = nil, nil
    return VRFW.config("cutin_skip.fade_in_seconds") or 0.2
  end
  return 0
end

-- The input controllers now as one log text, and the state of the controllers the skip key is bound on: "blocked" (one
-- on hears no key), "heard" (one on hears keys) or "off" (none on).
local function controllers_now()
  local list, why = input_controllers.list()
  if not list then
    return "not read (" .. why .. ")", "not read"
  end
  local by_crc = input_controllers.names(VRFW.config("cutin_skip.controllers") or {})
  local skip_controls = input_controllers.names(VRFW.config("cutin_skip.skip_controllers") or {})
  local parts, blocked, heard = {}, false, false
  for _, controller in ipairs(list) do
    parts[#parts + 1] = input_controllers.describe(controller, by_crc)
    if skip_controls[controller.name] ~= nil and controller.on then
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

-- (controller) -> 0. event_menu's Step sends it in the frames the input changed, with the index of the controller that
-- answers CMD_BASICQOL_CUTIN_SKIP (0 = none): the press check of the running cut-in.
function BasicQOL.CutinSkipNote(controller)
  local ok, err = pcall(note, tonumber(controller) or 0)
  if not ok then
    warn("press check failed: " .. tostring(err))
  end
  return 0
end

-- The press check's line when a listed cut-in ended with a press it did not skip, or with no skip controller hearing keys.
local function report()
  if check.event == nil or check.skipped or not listed("events", check.event) or listed("not_events", check.event) then
    return
  end
  if check.presses == 0 and check.events == "heard" then
    return
  end
  log(string.format("press check: %s played to its end: %d press(es) of pad A / Enter, %d heard by CMD_BASICQOL_CUTIN_SKIP, skip controllers %s; controllers at its start: %s; at the first press: %s",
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
