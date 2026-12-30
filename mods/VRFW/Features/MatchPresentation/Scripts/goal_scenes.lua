-- vrfw: order = 310
-- VRFW's scripts of Match Presentation: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
-- Skips goal scenes while the active ruleset has `[play] goal_scenes = false` (state key match.goal_scenes = 0).

local Live = VRFW.match.live
local running_event = VRFW.match.running_event
local ARM_MS = 20000               -- the skip ends this long after the goal at the latest
local NO_GOAL_MS = 6000

local armed_at = nil
local seen_goal_state = false
local skips = 0                    -- events ended in this match (log)
local failed = false               -- a declaration is off: logged once, nothing more tried

local function off()
  return VRFW.state("match.goal_scenes") == 0
end

local function arm(why)
  if not off() then return end
  if armed_at == nil then
    VRFW.log("goal scenes off: " .. why .. ": the goal events are run to their end until the kick-off")
  end
  armed_at = VRFW.now_ms()
end

local function disarm(why)
  if armed_at ~= nil then
    VRFW.log(string.format("goal scenes off: skip over (%s), %d event(s) ended in this match", why, skips))
  end
  armed_at = nil
  seen_goal_state = false
end

local function fail(why)
  if not failed then
    failed = true
    VRFW.log("goal scenes off: " .. why .. ": the goal events play as the game's")
  end
end

local function end_current()
  local read, event = pcall(running_event.current)
  if not read then
    fail("the running event cannot be read (" .. tostring(event) .. ")")
    return
  end
  if event.why or event.slot.State ~= running_event.PLAYING or event.timeline.State == running_event.TIMELINE_ENDED then
    return
  end
  local ok, err = pcall(running_event.run_to_end, event)
  if not ok then
    fail("the seek failed (" .. tostring(err) .. ")")
    return
  end
  skips = skips + 1
  if skips <= 8 then VRFW.log("goal scenes off: event " .. event.label .. " ended") end
end

VRFW.on("match:start", function(ev)
  disarm("match start")
  skips = 0
  return nil
end)

VRFW.on("match:goal", function(ev)
  arm("goal")
  return nil
end)

VRFW.on("match:keeper_scene:beaten", function(ev)
  arm("keeper beaten")
  return nil
end)

VRFW.on("frame:tick", function(ev)
  if armed_at == nil or failed then return nil end
  if not off() or VRFW.now_ms() - armed_at > ARM_MS then
    disarm("time out")
    return nil
  end
  local states = Live.states()
  local st = ev.match and ev.match.soccer_state
  if st == states.goal then
    seen_goal_state = true
  elseif st == states.restart and seen_goal_state then
    disarm("kick-off")
    return nil
  elseif Live.is_live(ev.match) and seen_goal_state then
    disarm("play")
    return nil
  elseif Live.is_live(ev.match) and VRFW.now_ms() - armed_at > NO_GOAL_MS then
    disarm("no goal")
    return nil
  end
  end_current()
  return nil
end)

VRFW.on("match:end", function(ev)
  disarm("match end")
  return nil
end)
