-- The school hub's market stalls, the menu side's shared piece (setting_top_menu asks who sells, the field HUD runs the
-- talk to a seller): the namespace, its log and a stall's shop id. The stalls come from Interface/MainMenu/SchoolHub/Scripts/school_stalls.lua
-- (CMND_BASICQOL_SCHOOL_STALLS): the stalls of Stalls/school_stalls.toml that a mod puts a shop in.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}

if VRFW.host ~= nil and BasicQOL.SchoolStalls == nil then
  local S = {
    STALLS = VRFW.commands.BASICQOL_SCHOOL_STALLS,   -- () -> { { id, map, x, z, shop, screen, seller } … }
    REG_FIND = VRFW.commands.VRFW_REG_FIND,           -- ("shop", key) -> the shop's id (-1 / 0 = none)
    SHOP_REGISTRY = "shop",
  }
  --- Namespace: the market stalls of the school hub (the SchoolHub folders (`<kind>/SchoolHub/`)).
  BasicQOL.SchoolStalls = S

  function S.log(...)
    VRFW.host.command(VRFW.commands.VRFW_LOG, "BasicQOL school stalls", ...)
  end

  --- The SHOP_INFO id of a stall's shop: a 0x… id as it is, a mod's shop key through the registry; nil when none.
  function S.shop_id(shop)
    if shop == nil then return nil end
    local id = VRFW.ids.unsigned_or(shop, nil)
    if id ~= nil then return id end
    id = VRFW.host.command(S.REG_FIND, S.SHOP_REGISTRY, tostring(shop))
    if type(id) ~= "number" or VRFW.ids.is_none(id) or id == 0 then return nil end
    return VRFW.ids.unsigned(id)
  end
end
