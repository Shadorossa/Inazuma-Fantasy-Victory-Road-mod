-- wrappers.
BasicQOL = BasicQOL or {}
BasicQOL.shop_filter = BasicQOL.shop_filter or {}
BasicQOL.shop_filter.SHOP = @crc:shop_menu@
BasicQOL.shop_filter.MENU = @crc:item_filter_menu@
BasicQOL.shop_filter.WIN = @crc:win07_01_item_filter_list@
BasicQOL.shop_filter.ATTACH = @crc:cmn06_01_list_tab_attach@
-- menu parameters the item filter window reads: the menu that opened it and the inventory type it filters
BasicQOL.shop_filter.KEY_MENU = 2640949932
BasicQOL.shop_filter.KEY_INV = 2870353710
BasicQOL.shop_filter.BUTTON = @crc:CMD_FUNC2@ -- keyboard Tab, the bank's filter key (free on the shop list layer)
-- the game's text of the filter key prompt beside the tabs
BasicQOL.shop_filter.BTN_TEXT = 2352215829
BasicQOL.shop_filter.CMD_SET = @crc:CMND_BASICQOL_SHOP_FILTER_SET@
BasicQOL.shop_filter.CMD_RESET = @crc:CMND_BASICQOL_SHOP_FILTER_RESET@
-- shop slot type (tab, 0x118BCA0) -> inventory type of the item filter window
BasicQOL.shop_filter.INV = {[4] = 0, [5] = 1, [6] = 2, [7] = 3, [2] = 4, [3] = 5, [16] = 6, [17] = 11}
BasicQOL.shop_filter.DEFAULT = {[0] = {2}, [1] = {2}, [2] = {2}, [3] = {2}, [4] = {1}, [5] = {1}, [6] = {3, 4, 5}, [11] = {4, 6}}
BasicQOL.shop_filter.PARAMS = {}
BasicQOL.shop_filter.RECV = nil
BasicQOL.shop_filter.CO = nil
BasicQOL.shop_filter.LIVE = false
BasicQOL.shop_filter.UP_EVENT = "BasicQOL.shop_filter.window_up"

function BasicQOL.shop_filter.log(...)
  BasicQOL.shop_filter.logger = BasicQOL.shop_filter.logger or VRFW.logger.new("BasicQOL shop_filter")
  BasicQOL.shop_filter.logger(...)
end

-- A started real-time wait of options.toml [config.shop_filter] `key` seconds (an error names a missing key).
function BasicQOL.shop_filter.wait(key)
  local w = VRFW.key_repeat.wait_seconds(VRFW.host.config("BasicQOL", "shop_filter." .. key, "number"))
  w:start()
  return w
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
    funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, BasicQOL.shop_filter.ATTACH, @crc:_text_btn01@, VRFW.host.text(BasicQOL.shop_filter.BTN_TEXT), 0)
  end
end

function BasicQOL.shop_filter.can_open()
  if not BasicQOL.shop_filter.LIVE or BasicQOL.shop_filter.CO ~= nil or (type(BasicQOL) == "table" and BasicQOL.shop_leaving ~= nil) then
    return nil
  end
  -- the key first: asked of the game only on input news, so a quiet frame asks nothing (the tab only with the key down)
  if not VRFW.input_news.down(BasicQOL.shop_filter.BUTTON) then
    return nil
  end
  local slot = BasicQOL.shop_filter.slot()
  local inv = BasicQOL.shop_filter.INV[slot]
  if inv == nil then
    return nil
  end
  -- the buy list's busy answer (Patches/shop_menu_buy/890_shop_list.lua)
  local busy, why = VRFW.menu.busy()
  if busy then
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
  -- the window tells when its list ended opening (basicqol_sf_window.lua, menu event): no game call a frame meanwhile
  local up = false
  if not VRFW.menu_event.on(BasicQOL.shop_filter.UP_EVENT, BasicQOL.shop_filter.SHOP, "BasicQOL.shop_filter.open",
    function() up = true end) then
    BasicQOL.shop_filter.log("the window-up event could not be subscribed: the saved filter waits its time out")
  end
  funcLuaCommand(@crc:CMND_OPEN_MENU_OBJECT@, BasicQOL.shop_filter.MENU)
  local wait = BasicQOL.shop_filter.wait("window_open_seconds")
  while not up do
    if wait:over() then
      BasicQOL.shop_filter.log("the filter window's list did not end opening within", wait.seconds, "s: no saved filter sent")
      break
    end
    coroutine.yield()
  end
  local p = BasicQOL.shop_filter.PARAMS[slot]
  if p == nil or #p == 0 then
    p = {}
    for _, c in ipairs(BasicQOL.shop_filter.DEFAULT[inv] or {}) do
      p[#p + 1] = {listItemType = 8, value = c, option = 0}
    end
  end
  if up and #p > 0 then
    local flat = BasicQOL.shop_filter.flat(p)
    funcLuaMenuCommand(@crc:CMND_SEND_ITEM_FILTER_PARAM@, BasicQOL.shop_filter.MENU, #flat, flat)
  end
  -- kept until a menu opens or closes (VRFW.menu.presence): the game is asked only around the window's close
  while VRFW.menu.presence.ask(VRFW.commands.IS_EXIST_MENU, BasicQOL.shop_filter.MENU) do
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
  BasicQOL.shop_list.rebuild()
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
      BasicQOL.shop_list.rebuild()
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

-- frame-calls: the filter key is asked of the game only on input news (VRFW.input_news) and the filter window's
-- coroutine runs only while it is open; the staff banner is kept hidden by its own hooks (basicqol_sf_banner.lua)
BasicQOL.shop_filter.wrap("Step", function(orig)
  return function(...)
    local r = table.pack(orig(...))
    BasicQOL.shop_filter.tick()
    return table.unpack(r, 1, r.n)
  end
end)

@BANNER@
