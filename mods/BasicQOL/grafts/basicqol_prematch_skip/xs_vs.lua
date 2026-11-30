@STATE@
-- The VS screen hands over to the lineups: the pre-match events that follow can be skipped.
VRFW.host.wrap_once("GoToFormationScreen", "BasicQOL.prematch_skip", function(prev_go, ...)
  BasicQOL.prematch_skip.arm("vs screen")
  return prev_go(...)
end)
