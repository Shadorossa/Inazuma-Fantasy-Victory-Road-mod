@STATE@
-- The kick-off guide: the skip is over, the cover is lifted (again on each Step until it is).
local S = BasicQOL.prematch_skip
VRFW.host.wrap_once("InitializeKickoffButton_Callback", "BasicQOL.prematch_skip", function(prev_kickoff, ...)
  S.trail("kick-off button set up")
  S.disarm("kick-off")
  return prev_kickoff(...)
end)
VRFW.host.wrap_once("InitializeRestartButton_Callback", "BasicQOL.prematch_skip", function(prev_restart, ...)
  S.disarm("restart")
  return prev_restart(...)
end)
-- Called by the engine when the button shows.
VRFW.host.wrap_once("DecideRestartButton", "BasicQOL.prematch_skip", function(prev_decide, ...)
  S.uncover(S.config("cover_in_seconds") or 0, "kick-off button")
  return prev_decide(...)
end)
VRFW.host.wrap_once("Step", "BasicQOL.prematch_skip", function(prev_step, ...)
  if S.get(S.GO) ~= 1 then
    if S.get(S.COVER) == 1 then
      S.uncover(S.config("cover_in_seconds") or 0, "kick-off (retry)")
    end
    S.trail_end("kick-off guide Step")
  end
  return prev_step(...)
end)
