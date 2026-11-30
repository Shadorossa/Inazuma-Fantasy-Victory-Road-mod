@STATE@
-- Half time: nothing pre-match is left.
VRFW.host.wrap_once("OnInit", "BasicQOL.prematch_skip", function(prev_init, ...)
  BasicQOL.prematch_skip.disarm("half time")
  return prev_init(...)
end)
