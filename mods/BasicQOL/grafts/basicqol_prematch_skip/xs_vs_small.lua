@STATE@
-- The 5 v 5 VS screen closes: the pre-match events that follow can be skipped.
VRFW.host.wrap_once("CloseSoccerBattleVsMenu", "BasicQOL.prematch_skip", function(prev_close, ...)
  BasicQOL.prematch_skip.arm("small match vs screen")
  return prev_close(...)
end)
