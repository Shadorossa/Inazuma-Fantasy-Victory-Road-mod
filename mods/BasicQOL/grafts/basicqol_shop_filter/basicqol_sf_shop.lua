-- wrappers.
BasicQOL = BasicQOL or {}
BasicQOL.shop_filter = BasicQOL.shop_filter or {}
BasicQOL.shop_filter_banner = BasicQOL.shop_filter_banner or {}
BasicQOL.shop_filter.SHOP = @crc:shop_menu@
BasicQOL.shop_filter.MENU = @crc:item_filter_menu@
BasicQOL.shop_filter.WIN = @crc:win07_01_item_filter_list@
BasicQOL.shop_filter.LIST = @crc:shop01_01_list_base@
BasicQOL.shop_filter.TABS = @crc:cmn06_20_list_tab_item@
BasicQOL.shop_filter.ATTACH = @crc:cmn06_01_list_tab_attach@
-- menu parameters the item filter window reads: the menu that opened it and the inventory type it filters
BasicQOL.shop_filter.KEY_MENU = 2640949932
BasicQOL.shop_filter.KEY_INV = 2870353710
BasicQOL.shop_filter.BUTTON = @crc:CMD_FUNC2@ -- keyboard Tab, the bank's filter key (free on the shop list layer)
-- the game's text of the filter key prompt beside the tabs
BasicQOL.shop_filter.BTN_TEXT = 2352215829
-- unnamed menu commands of the retail list rebuild (CallBackSort): bind the tab bar to the list, focus a row, mark a row
BasicQOL.shop_filter.LIST_BIND_TABS = 1262569306
BasicQOL.shop_filter.LIST_FOCUS_ROW = 306610847
BasicQOL.shop_filter.FOCUS_MARK = 1778826357
BasicQOL.shop_filter.CMD_SET = @crc:CMND_BASICQOL_SHOP_FILTER_SET@
BasicQOL.shop_filter.CMD_RESET = @crc:CMND_BASICQOL_SHOP_FILTER_RESET@
-- shop slot type (tab, 0x118BCA0) -> inventory type of the item filter window
BasicQOL.shop_filter.INV = {[4] = 0, [5] = 1, [6] = 2, [7] = 3, [2] = 4, [3] = 5, [16] = 6, [17] = 11}
BasicQOL.shop_filter.DEFAULT = {[0] = {2}, [1] = {2}, [2] = {2}, [3] = {2}, [4] = {1}, [5] = {1}, [6] = {3, 4, 5}, [11] = {4, 6}}
BasicQOL.shop_filter.PARAMS = {}
BasicQOL.shop_filter.RECV = nil
BasicQOL.shop_filter.CO = nil
BasicQOL.shop_filter.LIVE = false
BasicQOL.shop_filter.WAIT = 900
BasicQOL.shop_filter_banner.LAYER = @crc:shop01_11_view_staff@
BasicQOL.shop_filter_banner.TICK = 0

function BasicQOL.shop_filter.log(...)
  BasicQOL.shop_filter.logger = BasicQOL.shop_filter.logger or VRFW.logger.new("BasicQOL shop_filter")
  BasicQOL.shop_filter.logger(...)
end

function BasicQOL.shop_filter.exists(m)
  return funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, m) == true
end

function BasicQOL.shop_filter.slot()
  local ok, s = pcall(GetCurrentSlotType)
  if ok and s ~= nil then
    return s
  end
  return -1
end

function BasicQOL.shop_filter.flat(params)
  local t = {}
  for i = 1, #params do
    local p = params[i]
    t[#t + 1] = p.listItemType
    t[#t + 1] = p.value
    t[#t + 1] = p.option
  end
  return t
end

function BasicQOL.shop_filter.param(key, v)
  if VRFW.param.has(key) then
    VRFW.param.clear(key)
  end
  VRFW.param.set(key, v)
end

function BasicQOL.shop_filter.icon(slot)
  local on = BasicQOL.shop_filter.LIVE and BasicQOL.shop_filter.INV[slot] ~= nil
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, BasicQOL.shop_filter.ATTACH, @crc:_icon_sort01@, on, 0)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_VISIBLE@, BasicQOL.shop_filter.ATTACH, @crc:_text_btn01@, on, 0)
  if on then
    local s = funcLuaCommand(@crc:CMND_TEXT_GET@, BasicQOL.shop_filter.BTN_TEXT)
    funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, BasicQOL.shop_filter.ATTACH, @crc:_text_btn01@, s, 0)
  end
end

function BasicQOL.shop_filter.refresh()
  funcLuaMenuCommand(BasicQOL.shop_filter.LIST_BIND_TABS, BasicQOL.shop_filter.TABS, BasicQOL.shop_filter.LIST)
  funcLuaMenuCommand(BasicQOL.shop_filter.LIST_FOCUS_ROW, BasicQOL.shop_filter.LIST, 0)
  funcLuaMenuCommand(BasicQOL.shop_filter.FOCUS_MARK, @crc:shop01_02_list_item@, 0, true)
end

function BasicQOL.shop_filter.can_open()
  if not BasicQOL.shop_filter.LIVE or BasicQOL.shop_filter.CO ~= nil or (type(BasicQOL) == "table" and BasicQOL.shop_leaving ~= nil) then
    return nil
  end
  local slot = BasicQOL.shop_filter.slot()
  local inv = BasicQOL.shop_filter.INV[slot]
  if inv == nil then
    return nil
  end
  -- both menu control schemes (a list screen runs MENU_CTRL_WITH_ANALOG_MOVE_FOCUS)
  if funcLuaCommand(@crc:CMND_CHECK_INPUT_CMD@, @crc:MENU_CTRL@, BasicQOL.shop_filter.BUTTON) ~= true
    and funcLuaCommand(@crc:CMND_CHECK_INPUT_CMD@, @crc:MENU_CTRL_WITH_ANALOG_MOVE_FOCUS@, BasicQOL.shop_filter.BUTTON) ~= true then
    return nil
  end
  local why = nil
  if funcLuaCommand(@crc:CMND_BRIGHT_IS_FADE@) == true then
    why = "fade"
  elseif BasicQOL.shop_filter.exists(@crc:sub_window@) then
    why = "sub_window"
  elseif BasicQOL.shop_filter.exists(@crc:general_window@) then
    why = "general_window"
  elseif BasicQOL.shop_filter.exists(BasicQOL.shop_filter.MENU) then
    why = "filter open"
  elseif BasicQOL.shop_filter.exists(@crc:personal_plate_menu@) then
    why = "personal plate"
  end
  if why ~= nil then
    BasicQOL.shop_filter.log("key ignored", slot, why)
    return nil
  end
  return slot, inv
end

-- Opens the retail OpenFilter (item_filter_menu_inc) for the shop.
function BasicQOL.shop_filter.open(slot, inv)
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
  funcLuaMenuCommand(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, BasicQOL.shop_filter.SHOP, false)
  BasicQOL.shop_filter.RECV = nil
  BasicQOL.shop_filter.param(BasicQOL.shop_filter.KEY_MENU, BasicQOL.shop_filter.SHOP)
  BasicQOL.shop_filter.param(BasicQOL.shop_filter.KEY_INV, inv)
  BasicQOL.shop_filter.log("open", slot, inv)
  -- the mods' filter sections learn this tab's inventory type and that the shop's list has no player
  VRFW.host.command(@crc:CMND_BASICQOL_SHOP_FILTER_COUNT@, inv)
  if VRFW ~= nil and VRFW.item_filter_sections ~= nil then
    VRFW.item_filter_sections.tell(BasicQOL.shop_filter.SHOP, "context", 0)
  end
  funcLuaCommand(@crc:CMND_OPEN_MENU_OBJECT@, BasicQOL.shop_filter.MENU)
  local n = 0
  while n < BasicQOL.shop_filter.WAIT and funcLuaCommand(@crc:CMND_IS_OPEN_MENU_OBJECT@, BasicQOL.shop_filter.MENU, BasicQOL.shop_filter.WIN) ~= true do
    n = n + 1
    coroutine.yield()
  end
  local p = BasicQOL.shop_filter.PARAMS[slot]
  if p == nil or #p == 0 then
    p = {}
    for _, c in ipairs(BasicQOL.shop_filter.DEFAULT[inv] or {}) do
      p[#p + 1] = {listItemType = 8, value = c, option = 0}
    end
  end
  if #p > 0 then
    local flat = BasicQOL.shop_filter.flat(p)
    funcLuaMenuCommand(@crc:CMND_SEND_ITEM_FILTER_PARAM@, BasicQOL.shop_filter.MENU, #flat, flat)
  end
  while BasicQOL.shop_filter.exists(BasicQOL.shop_filter.MENU) do
    coroutine.yield()
  end
  if BasicQOL.shop_filter.RECV ~= nil then
    BasicQOL.shop_filter.apply(slot, inv, BasicQOL.shop_filter.RECV)
    BasicQOL.shop_filter.RECV = nil
  end
  funcLuaMenuCommand(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, BasicQOL.shop_filter.SHOP, true)
end

function BasicQOL.shop_filter.apply(slot, inv, params)
  -- the game's test takes the game's rows; the mods' filter sections get theirs for this tab's inventory type
  local sections = VRFW ~= nil and VRFW.item_filter_sections or nil
  local flat = BasicQOL.shop_filter.flat(sections ~= nil and sections.saved(params) or params)
  if sections ~= nil then
    sections.send("list", BasicQOL.shop_filter.SHOP, params, inv)
  end
  local live = VRFW.host.command(BasicQOL.shop_filter.CMD_SET, slot, inv, table.unpack(flat))
  BasicQOL.shop_filter.log("apply", slot, inv, #params, live)
  if live == nil or live ~= true then
    return
  end
  BasicQOL.shop_filter.PARAMS[slot] = params
  BasicQOL.shop_filter.refresh()
end

function BasicQOL.shop_filter.resume(...)
  local ok, err = coroutine.resume(BasicQOL.shop_filter.CO, ...)
  if not ok then
    BasicQOL.shop_filter.log("error", tostring(err))
    funcLuaMenuCommand(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, BasicQOL.shop_filter.SHOP, true)
  end
  if not ok or coroutine.status(BasicQOL.shop_filter.CO) == "dead" then
    BasicQOL.shop_filter.CO = nil
  end
end

function BasicQOL.shop_filter.reset()
  if VRFW ~= nil and VRFW.item_filter_sections ~= nil then
    VRFW.item_filter_sections.send("list", BasicQOL.shop_filter.SHOP, {})
  end
  local live, n = VRFW.host.command(BasicQOL.shop_filter.CMD_RESET)
  BasicQOL.shop_filter.LIVE = live == true
  return n or 0
end

function BasicQOL.shop_filter.tick()
  if BasicQOL.shop_filter.CO ~= nil then
    BasicQOL.shop_filter.resume()
    return
  end
  local slot, inv = BasicQOL.shop_filter.can_open()
  if slot ~= nil then
    BasicQOL.shop_filter.CO = coroutine.create(BasicQOL.shop_filter.open)
    BasicQOL.shop_filter.resume(slot, inv)
  end
end

function BasicQOL.shop_filter_banner.hide(inst)
  local i = inst or 0
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, BasicQOL.shop_filter_banner.LAYER, @crc:_shop_cut_chr_dmy01@, false, i)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, BasicQOL.shop_filter_banner.LAYER, @crc:_shop_cut_parts01@, false, i)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, BasicQOL.shop_filter_banner.LAYER, i, false)
end

function BasicQOL.shop_filter_banner.tick()
  BasicQOL.shop_filter_banner.TICK = BasicQOL.shop_filter_banner.TICK + 1
  if BasicQOL.shop_filter_banner.TICK >= 20 then
    BasicQOL.shop_filter_banner.TICK = 0
    if funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, BasicQOL.shop_filter_banner.LAYER) == true
      and funcLuaMenuCommand(@crc:CMND_IS_LAYER_VISIBLE@, BasicQOL.shop_filter_banner.LAYER, 0) == true then
      BasicQOL.shop_filter_banner.hide(0)
    end
  end
end

-- Wraps callback `name` with make(orig).
function BasicQOL.shop_filter.wrap(name, make, create)
  local H = VRFW.host
  H.on("shop_menu_buy", name, {id = "BasicQOL.shop_filter." .. name, phase = "around", create = create == true, fn = function(nxt, ...)
    return make(nxt)(...)
  end})
end

-- the window's params come back to the menu named in the param store (shop_menu) through these engine callbacks,
-- which shop_menu_buy does not define
BasicQOL.shop_filter.wrap("OnBeforeReceiveFilterParam", function()
  return function()
    BasicQOL.shop_filter.RECV = {}
  end
end, true)

BasicQOL.shop_filter.wrap("OnReceiveFilterParam", function()
  return function(a1, a2, a3)
    if BasicQOL.shop_filter.RECV == nil then
      BasicQOL.shop_filter.RECV = {}
    end
    table.insert(BasicQOL.shop_filter.RECV, {listItemType = a1, value = a2, option = a3})
  end
end, true)

BasicQOL.shop_filter.wrap("OnAfterReceiveFilterParam", function()
  return function()
  end
end, true)

BasicQOL.shop_filter.wrap("OnShopInit", function(orig)
  return function(...)
    local r = table.pack(orig(...))
    BasicQOL.shop_filter.PARAMS = {}
    -- a filter left by a shop that never closed (title reset) would already have trimmed the first build
    if BasicQOL.shop_filter.reset() > 0 then
      BasicQOL.shop_filter.refresh()
    end
    BasicQOL.shop_filter.icon(BasicQOL.shop_filter.slot())
    return table.unpack(r, 1, r.n)
  end
end)

BasicQOL.shop_filter.wrap("FinalizeMenu", function(orig)
  return function(...)
    VRFW.host.command(BasicQOL.shop_filter.CMD_RESET)
    if orig ~= nil then
      return orig(...)
    end
  end
end, true)

BasicQOL.shop_filter.wrap("UpdateTabNameByShopSlotType", function(orig)
  return function(a1, ...)
    local r = table.pack(orig(a1, ...))
    BasicQOL.shop_filter.icon(a1)
    return table.unpack(r, 1, r.n)
  end
end)

-- frame-calls: polls the filter key on both menu controllers each Step (no engine input event yet); loop left: the
-- staff banner is checked every 20 Steps and hidden again (the show after its open is not identified).
BasicQOL.shop_filter.wrap("Step", function(orig)
  return function(...)
    local r = table.pack(orig(...))
    BasicQOL.shop_filter.tick()
    BasicQOL.shop_filter_banner.tick()
    return table.unpack(r, 1, r.n)
  end
end)

local function BannerLayerHook(orig)
  return function(a1, a2, ...)
    local r = table.pack(orig(a1, a2, ...))
    if a1 == BasicQOL.shop_filter_banner.LAYER then
      BasicQOL.shop_filter_banner.hide(a2)
    end
    return table.unpack(r, 1, r.n)
  end
end

BasicQOL.shop_filter.wrap("OnSetupLayer", BannerLayerHook)
BasicQOL.shop_filter.wrap("OnOpenLayer", BannerLayerHook)
