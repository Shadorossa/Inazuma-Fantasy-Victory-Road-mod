-- The school hub's market stalls, the menu side's shared piece (setting_top_menu asks who sells, the field HUD runs the
-- talk to a seller): the namespace and its log (a stall's shop id: VRFW.shop_redirect.shop_id). The stalls come from Modes/SouthCirrus/Scripts/school_stalls.lua
-- (CMND_VICTORYROADDELUXE_SCHOOL_STALLS): the stalls of stalls.toml that a mod puts a shop in.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VRFW.host ~= nil and VictoryRoadDeluxe.SchoolStalls == nil then
  local S = {
    STALLS = VRFW.commands.VICTORYROADDELUXE_SCHOOL_STALLS,   -- () -> { { id, map, x, z, shop, screen, seller } … }
  }
  --- Namespace: the market stalls of the school hub (Modes/SouthCirrus).
  VictoryRoadDeluxe.SchoolStalls = S

  function S.log(...)
    VRFW.host.command(VRFW.commands.VRFW_LOG, "VictoryRoadDeluxe school stalls", ...)
  end
end
