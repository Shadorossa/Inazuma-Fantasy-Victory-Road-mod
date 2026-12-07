-- BasicQOL «Basic data», own team screen: X switches the view, draws this half again and tells the rival screen.
local V = BasicQOL.vs_basic_data
VRFW.host.wrap_once("OnInit", "BasicQOL.vs_basic_data", function(orig, ...)
  V.last = nil
  V.set_basic(false)
  return orig(...)
end)
VRFW.host.wrap_once("SetFormation", "BasicQOL.vs_basic_data", V.draw)
VRFW.host.wrap_once("OnFunction", "BasicQOL.vs_basic_data", function(orig, id, ...)
  if id ~= V.SWITCH_FUNCTION then
    return orig(id, ...)
  end
  V.set_basic(not V.is_basic())
  V.redraw()
  VRFW.host.menu_command(V.TELL_RIVAL)
end)
