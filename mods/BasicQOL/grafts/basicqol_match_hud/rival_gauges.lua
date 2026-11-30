-- BasicQOL match HUD, rival gauges (soccer_menu): the game blinds the rival's tension, kizuna and spirit gauges in an
-- offline match; they stay shown. An online or observed match keeps the game's rule.
VRFW.host.wrap_once("IsBlind", "BasicQOL.rival_gauges", function(orig, ...)
  if VRFW.online_play() then
    return orig(...)
  end
  return false
end)
