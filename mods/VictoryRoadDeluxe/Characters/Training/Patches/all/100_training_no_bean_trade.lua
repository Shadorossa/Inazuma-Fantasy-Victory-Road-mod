-- lua_patch.scope: every (removes the bean trade menu and its footer prompt at load)
-- The bean trade menu and its footer prompt are gone: the beans have no effect while the training runs.
local BEANS_TRADE_TEXT = 193274065  -- the retail footer prompt of the bean trade

local function nothing()
  return nil
end

if type(MENU_DEF) == "table" and type(MENU_DEF.OpenBeansTradeMenuCore) == "function" then
  MENU_DEF.OpenBeansTradeMenuCore = nothing
end
-- A screen without one of these functions keeps it undefined (VRFW.host.wrap answers false).
for _, name in ipairs({"OpenBeansTradeMenu", "OpenBeansTradeMenu_Coroutine"}) do
  VRFW.host.wrap(name, function()
    return nothing
  end, {id = "VictoryRoadDeluxe.no_bean_trade_" .. name})
end

if VRFW.footer_prompts ~= nil and VRFW.footer_prompts.hide ~= nil then
  VRFW.footer_prompts.hide({name = "VictoryRoadDeluxe.NoBeanTrade", text = BEANS_TRADE_TEXT})
end
