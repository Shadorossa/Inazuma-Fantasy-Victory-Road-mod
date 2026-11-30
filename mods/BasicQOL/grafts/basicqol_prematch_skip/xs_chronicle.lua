@STATE@
-- The Chronicle VS screen closes: the pre-match events that follow can be skipped.
VRFW.host.wrap_once("CloseChronicleModeSoccerVsMenu", "BasicQOL.prematch_skip", function(prev_close, ...)
  BasicQOL.prematch_skip.arm("chronicle vs screen")
  return prev_close(...)
end)
