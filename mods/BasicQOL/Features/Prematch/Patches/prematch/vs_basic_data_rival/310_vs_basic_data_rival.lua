-- BasicQOL «Basic data», rival screen: its nickname pill names the other view; a switch draws this half again.
local V = BasicQOL.vs_basic_data
VRFW.host.wrap_once("OnInit", "BasicQOL.vs_basic_data", function(orig, ...)
  V.last = nil
  return orig(...)
end)
VRFW.host.wrap_once("SetFormation", "BasicQOL.vs_basic_data", V.draw)
VRFW.host.wrap_once("UpdateNicknameButtonText", "BasicQOL.vs_basic_data", function()
  V.update_pill()
end)
VRFW.host.wrap_once("SwitchNickname", "BasicQOL.vs_basic_data", function()
  V.update_pill()
  V.redraw()
end)
