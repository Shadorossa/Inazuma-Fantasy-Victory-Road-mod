-- BasicQOL's scripts of the pre-match and cut-in skips (docs/mods/basicqol.md).
-- Pre-match X skip, script side: the black cover of the bright fade's layer 1, the direct jump that ends the running
-- pre-match event, and the hold time. The menu side is the graft basicqol_prematch_skip (docs/mods/basicqol.md, B14).
local running_event = require("lib/running_event")
local log, warn = VRFW.logger("prematch skip")

BasicQOL = BasicQOL or {}

-- The native table the hook BasicQOL.CoverLayer reads: the bright fade object held black.
local COVER_TABLE = "BasicQOL.XSkipCover"
-- The bright fade layer the cover uses (layer 0 is the game's own fade).
local COVER_LAYER = 1
-- True from the direct jump until the kick-off: the flow's second entrance event is not started.
local jumped = false
local jumps = 0

-- () -> the seconds X must be held, within [0, hold_max]; 0 = no prompt (options.toml [config.prematch_skip]). A missing
-- or wrong hold / hold_max is a Lua error naming it (VRFW.settings), never a skip that acts at once.
function BasicQOL.XSkipHold()
  local hold_max = VRFW.settings.get("prematch_skip.hold_max", 0)
  local hold = VRFW.settings.get("prematch_skip.hold", 0)
  return math.min(hold, hold_max)
end

-- (on) -> 1 done, 0 when the cover hook is off or the bright fade does not exist yet.
function BasicQOL.XSkipCover(on)
  VRFW.native.table_clear(COVER_TABLE)
  if on ~= 1 then
    return 1
  end
  if not VRFW.is_on("BasicQOL.CoverLayer") then
    return 0
  end
  local fade = VRFW.game["Render.BrightFade"]()
  if type(fade) ~= "number" or fade == 0 then
    return 0
  end
  VRFW.native.table_set(COVER_TABLE, fade, COVER_LAYER)
  log(string.format("black cover held (bright fade 0x%X, layer %d)", fade, COVER_LAYER))
  return 1
end

local function jump(on)
  if on ~= 1 then
    if jumped then
      log("direct jump over (kick-off reached or disarmed)")
    end
    jumped = false
    return 1
  end
  local event = running_event.current()
  if event.slot == nil then
    log("direct jump not possible (" .. event.why .. "): the graft uses the cover path")
    return 0
  end
  jumped = true
  if event.timeline.State == running_event.TIMELINE_ENDED then
    log(string.format("event %s (slot %d) already at its end", event.label, event.index))
    return 1
  end
  jumps = jumps + 1
  local ended = running_event.run_to_end(event)
  log(string.format("direct jump [%d]: event %s (slot %d) run to its end (timeline state %d): the flow goes on to the kick-off",
    jumps, event.label, event.index, event.timeline.State))
  if not ended then
    log("the event's timeline stopped at a blocking command: the flow ends it")
  end
  return 1
end

-- (on) -> 1 done, 0 = the graft uses the cover path. A failure answers 0 instead of switching the script off.
function BasicQOL.XSkipJump(on)
  local ok, answer = pcall(jump, on)
  if ok then
    return answer
  end
  warn("direct jump failed (" .. tostring(answer) .. "): the graft uses the cover path")
  return 0
end

VRFW.on("hook:BasicQOL.PrematchSecondEntrance", function()
  if not jumped then
    return nil
  end
  log("second entrance event not started (the direct jump ended the first one)")
  return { skip = true }
end)

VRFW.on("game:reset", function()
  VRFW.native.table_clear(COVER_TABLE)
  jumped = false
end)
