-- BasicQOL shop shortcuts, Mercado side: opens the entry a shop asked for with L2 / R2 and keeps the Mercado hidden meanwhile.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
-- menu parameters: the direction asked (1 = next, 2 = previous) and the host (1 = this Mercado waits for its entry)
BasicQOL.shop_cycle_key = @crc:basicqol_shop_cycle_dir@
BasicQOL.shop_host_key = @crc:basicqol_shop_cycle_host@
-- the game's text of the Mercado title
BasicQOL.shop_market_title = 605995789
BasicQOL.shop_market_list = @crc:shop01_21_market_list_item@
BasicQOL.shop_market_menu = @crc:market_menu@
BasicQOL.shop_header = @crc:mainmenu90_01_header@
BasicQOL.shop_guide = @crc:mainmenu01_07_button_guide@
BasicQOL.shop_gone = {@crc:shop_menu@, @crc:shop_menu_basara_top@}
BasicQOL.shop_market = {depth = 0, muted = 0}

function BasicQOL.shop_market_log(...)
  BasicQOL.shop_market_logger = BasicQOL.shop_market_logger or VRFW.logger.new("BasicQOL shop_shortcuts market")
  BasicQOL.shop_market_logger(...)
end

function BasicQOL.shop_market_has(k)
  return VRFW.param.has(k)
end

-- A menu parameter, deleted as it is read (VRFW.param.take; nil when missing).
function BasicQOL.shop_market_take(k)
  return VRFW.param.take(k)
end

-- A menu parameter written anew (VRFW.param.replace), or deleted when `v` is nil.
function BasicQOL.shop_market_set(k, v)
  if v == nil then
    VRFW.param.clear(k)
  else
    VRFW.param.replace(k, v)
  end
end

-- the retail OnDecideFocus is coming back from an entry left with L2 / R2
function BasicQOL.shop_market_hold()
  return BasicQOL.shop_market.depth > 0 and BasicQOL.shop_market_has(BasicQOL.shop_cycle_key)
end

-- the retail lines that bring the Mercado back after an entry (market_menu OnDecideFocus, after its waitFalse)
function BasicQOL.shop_market_muted(c, a, b)
  if a == BasicQOL.shop_market_menu then
    -- CMND_MAKE_ACHIEVE_MESSAGE is the retail name of the command that sets a menu active
    return c == VRFW.commands.MENU_RESUME or (c == @crc:CMND_MAKE_ACHIEVE_MESSAGE@ and b == true)
      or c == VRFW.commands.GUIDE_TEXTS or c == VRFW.commands.GUIDE_KEYS
  end
  if a == BasicQOL.shop_header then
    return c == @crc:CMND_SET_MENU_TEXT_STRING@ --[[title text «Mercado»]] or c == @crc:CMND_SET_MESH_VISIBLE@ --[[hide the header icon]]
  end
  return c == VRFW.commands.LAYER_VISIBLE_ALL and a == BasicQOL.shop_guide and b == true
end

local OWNER = "BasicQOL.shop_shortcuts_market"

-- while an entry left with L2 / R2 comes back, the retail lines that bring the Mercado back are muted
VRFW.host.hook_command({VRFW.commands.MENU_RESUME, @crc:CMND_MAKE_ACHIEVE_MESSAGE@, VRFW.commands.GUIDE_TEXTS,
    VRFW.commands.GUIDE_KEYS, @crc:CMND_SET_MENU_TEXT_STRING@, @crc:CMND_SET_MESH_VISIBLE@, VRFW.commands.LAYER_VISIBLE_ALL},
    function(nxt, c, a, b, ...)
  if BasicQOL.shop_market.depth > 0 and BasicQOL.shop_market_muted(c, a, b) and BasicQOL.shop_market_hold() then
    BasicQOL.shop_market.muted = BasicQOL.shop_market.muted + 1
    return nil
  end
  return nxt(c, a, b, ...)
end, OWNER, {menu = true})

-- list index of the next / previous entry whose shop may open (wrapping; a locked shop is skipped, VRFW.shop_lock), nil
-- when there is no other one
function BasicQOL.shop_market_next(idx, v)
  local n = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, BasicQOL.shop_market_list)
  if type(n) ~= "number" or n < 2 or type(idx) ~= "number" then
    BasicQOL.shop_market_log("no other entry", tostring(n), tostring(idx))
    return nil
  end
  local shops = VRFW.host.local_value("market_menu", "t")
  local step = v == 1 and 1 or -1
  for k = 1, n - 1 do
    local nxt = (idx + k * step) % n
    if not VRFW.shop_lock.locked(shops[nxt + 1]) then return nxt end
    BasicQOL.shop_market_log("skips locked entry", nxt)
  end
  BasicQOL.shop_market_log("no other entry may open", tostring(n), tostring(idx))
  return nil
end

-- The shop is gone (asked again only after a menu opened or closed: VRFW.menu.presence), then no fade and no PEAV
-- registration runs (asked only once the shop is gone).
function BasicQOL.shop_market_ready()
  for _, m in ipairs(BasicQOL.shop_gone) do
    if VRFW.menu.presence.ask(VRFW.commands.IS_EXIST_MENU, m) then
      return false
    end
  end
  return funcLuaCommand(@crc:CMND_BRIGHT_IS_FADE@) ~= true and funcLuaCommand(@crc:CMND_REGIST_FINISH_PEAV@) ~= true
end

function BasicQOL.shop_market_restore()
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, BasicQOL.shop_header, @crc:_text_sub_title02@, VRFW.host.text(BasicQOL.shop_market_title), 0)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, BasicQOL.shop_header, @crc:_icon_header_main_dmy01@, false, 0)
  funcLuaMenuCommand(VRFW.commands.LAYER_VISIBLE_ALL, BasicQOL.shop_guide, true)
  funcLuaMenuCommand(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, BasicQOL.shop_market_menu, true)
  funcLuaMenuCommand(VRFW.commands.MENU_RESUME, BasicQOL.shop_market_menu)
  if type(UpdateButtonGuide) == "function" then
    pcall(UpdateButtonGuide)
  end
end

VRFW.host.wrap_once("OnInit", OWNER, function(prev, ...)
  local ok, err = pcall(function()
    -- keys left by a Mercado that closed while it waited mean nothing to this one
    BasicQOL.shop_market_take(BasicQOL.shop_cycle_key)
    BasicQOL.shop_market_take(BasicQOL.shop_host_key)
  end)
  if not ok then
    BasicQOL.shop_market_log("error", tostring(err))
  end
  BasicQOL.shop_market.depth = 0
  return prev(...)
end)

VRFW.host.wrap_once("OnDecideFocus", OWNER, function(prev, a1, a2, ...)
  if a1 ~= BasicQOL.shop_market_list or BasicQOL.shop_market.depth > 0 then
    return prev(a1, a2, ...)
  end
  BasicQOL.shop_market.depth = 1
  pcall(BasicQOL.shop_market_set, BasicQOL.shop_host_key, 1)
  local idx = a2
  local r = table.pack(pcall(prev, a1, a2, ...))
  while r[1] do
    local okv, v = pcall(BasicQOL.shop_market_has, BasicQOL.shop_cycle_key)
    if okv and v then
      v = VRFW.param.get(BasicQOL.shop_cycle_key)
    else
      v = nil
    end
    if v ~= 1 and v ~= 2 then
      break -- left with B: the retail lines already ran
    end
    local nxt = BasicQOL.shop_market_next(idx, v)
    local seconds = VRFW.host.config("BasicQOL", "shop_shortcuts.switch_seconds", "number")
    local wait = VRFW.key_repeat.wait_seconds(seconds)
    wait:start()
    local ready = BasicQOL.shop_market_ready()
    while not ready and not wait:over() do
      coroutine.yield()
      ready = BasicQOL.shop_market_ready()
    end
    BasicQOL.shop_market_take(BasicQOL.shop_cycle_key)
    if nxt == nil or not ready then
      BasicQOL.shop_market_log("switch cancelled", tostring(idx), tostring(nxt),
        ready and "" or ("the shop was not gone within " .. seconds .. " s"))
      BasicQOL.shop_market_restore()
      break
    end
    BasicQOL.shop_market_log("switch", idx, "->", nxt, "muted", BasicQOL.shop_market.muted)
    BasicQOL.shop_market.muted = 0
    idx = nxt
    r = table.pack(pcall(OnDecideFocus, a1, nxt))
  end
  BasicQOL.shop_market.depth = 0
  pcall(BasicQOL.shop_market_set, BasicQOL.shop_host_key, nil)
  if not r[1] then
    error(r[2], 0)
  end
  return table.unpack(r, 2, r.n)
end)
