-- The talk to a seller of the school hub's market stalls ([[VRFW.Menu.ScenePeopleSource]] talk of
-- Menus/school_stalls.toml), run by the field HUD in a coroutine: his stall's shop opens the way the Market
-- opens it (market_menu SetupOpenShopId: the shop id and the Market's shop mode in the parameters the shop screen
-- reads, then the stall's screen), so the shop redirects, tabs and locks apply; the walker walks on once it closes.
local S = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe.SchoolStalls or nil   -- common/100_school_stalls.lua

if S ~= nil and S.talk == nil then
  S.OPEN_MENU = VRFW.commands.OPEN_MENU_OBJECT
  S.IS_MENU = VRFW.commands.IS_EXIST_MENU_OBJECT        -- (menu) -> whether it is up (a menu command)

  local function stall_of(id)
    local stalls = VRFW.host.command(S.STALLS)
    for _, stall in ipairs(type(stalls) == "table" and stalls or {}) do
      if stall.id == id then return stall end
    end
    return nil
  end

  local function screen_up(screen)
    local ok, up = VRFW.host.try_menu_command(S.IS_MENU, screen)
    return ok and up == true
  end

  --- The talk to a seller (the people source's talk, with his stall's id): his stall's shop, until its screen closes.
  --- Call: in a coroutine of the field HUD's frames.
  function S.talk(id)
    id = tostring(id)
    local stall = stall_of(id)
    if stall == nil then
      S.log("talk", id, "is no stall")
      return
    end
    local shop = VRFW.shop_redirect.shop_id(stall.shop)
    if shop == nil then
      S.log("talk", id, "its shop", tostring(stall.shop), "does not resolve")
      return
    end
    local name = type(stall.screen) == "string" and stall.screen ~= "" and stall.screen or VRFW.shop_redirect.SHOP_SCREEN
    local screen = VRFW.crc32(name)
    VRFW.param.replace(VRFW.shop_redirect.SHOP_PARAM, shop)
    VRFW.param.replace(VRFW.shop_redirect.SHOP_MODE_PARAM, VRFW.shop_redirect.MARKET_MODE)
    VRFW.host.command(S.OPEN_MENU, screen)
    S.log("stall", id, "opened shop", VRFW.ids.hex_text(shop), "(" .. tostring(stall.shop) .. ") on", name)
    local frames = 0
    while not screen_up(screen) do
      frames = frames + 1
      if frames > VRFW.menu_over.OPEN_WAIT_FRAMES then
        S.log("stall", id, "the screen", name, "did not come up")
        return
      end
      coroutine.yield()
    end
    while screen_up(screen) do coroutine.yield() end
    S.log("stall", id, "the shop closed: walking on")
  end
end
