-- BasicQOL shop shortcuts, Mercado side: opens the entry a shop asked for with L2 / R2 and keeps the Mercado hidden meanwhile.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
-- menu parameters: the direction asked (1 = next, 2 = previous) and the host (1 = this Mercado waits for its entry)
BasicQOL.shop_cycle_key = @crc:basicqol_shop_cycle_dir@
BasicQOL.shop_host_key = @crc:basicqol_shop_cycle_host@
-- unnamed menu commands: show a menu again, set an object's visibility, set the button guide entries / key glyphs
BasicQOL.shop_menu_show = 66378409
BasicQOL.shop_object_visible = 2171393651
BasicQOL.shop_guide_set, BasicQOL.shop_guide_keys = 2209673388, 452337289
-- the game's text of the Mercado title
BasicQOL.shop_market_title = 605995789
BasicQOL.shop_market_list = @crc:shop01_21_market_list_item@
BasicQOL.shop_market_menu = @crc:market_menu@
BasicQOL.shop_header = @crc:mainmenu90_01_header@
BasicQOL.shop_guide = @crc:mainmenu01_07_button_guide@
BasicQOL.shop_gone = {@crc:shop_menu@, @crc:shop_menu_basara_top@}
BasicQOL.shop_market_wait = 900
BasicQOL.shop_market = {depth = 0, muted = 0}

function BasicQOL.shop_market_log(...)
  BasicQOL.shop_market_logger = BasicQOL.shop_market_logger or VRFW.logger.new("BasicQOL shop_shortcuts market")
  BasicQOL.shop_market_logger(...)
end

function BasicQOL.shop_market_has(k)
  return VRFW.param.has(k)
end

function BasicQOL.shop_market_take(k)
  if not BasicQOL.shop_market_has(k) then
    return nil
  end
  local v = VRFW.param.get(k)
  VRFW.param.clear(k)
  return v
end

function BasicQOL.shop_market_set(k, v)
  if BasicQOL.shop_market_has(k) then
    VRFW.param.clear(k)
  end
  if v ~= nil then
    VRFW.param.set(k, v)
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
    return c == BasicQOL.shop_menu_show or (c == @crc:CMND_MAKE_ACHIEVE_MESSAGE@ and b == true)
      or c == BasicQOL.shop_guide_set or c == BasicQOL.shop_guide_keys
  end
  if a == BasicQOL.shop_header then
    return c == @crc:CMND_SET_MENU_TEXT_STRING@ --[[title text «Mercado»]] or c == @crc:CMND_SET_MESH_VISIBLE@ --[[hide the header icon]]
  end
  return c == BasicQOL.shop_object_visible and a == BasicQOL.shop_guide and b == true
end

local OWNER = "BasicQOL.shop_shortcuts_market"

-- while an entry left with L2 / R2 comes back, the retail lines that bring the Mercado back are muted
VRFW.host.hook_command({BasicQOL.shop_menu_show, @crc:CMND_MAKE_ACHIEVE_MESSAGE@, BasicQOL.shop_guide_set,
    BasicQOL.shop_guide_keys, @crc:CMND_SET_MENU_TEXT_STRING@, @crc:CMND_SET_MESH_VISIBLE@, BasicQOL.shop_object_visible},
    function(nxt, c, a, b, ...)
  if BasicQOL.shop_market.depth > 0 and BasicQOL.shop_market_muted(c, a, b) and BasicQOL.shop_market_hold() then
    BasicQOL.shop_market.muted = BasicQOL.shop_market.muted + 1
    return nil
  end
  return nxt(c, a, b, ...)
end, OWNER, {menu = true})

-- list index of the next / previous entry (wrapping), nil when there is no other one
function BasicQOL.shop_market_next(idx, v)
  local n = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, BasicQOL.shop_market_list)
  if type(n) ~= "number" or n < 2 or type(idx) ~= "number" then
    BasicQOL.shop_market_log("no other entry", tostring(n), tostring(idx))
    return nil
  end
  return (idx + (v == 1 and 1 or -1)) % n
end

function BasicQOL.shop_market_ready()
  for _, m in ipairs(BasicQOL.shop_gone) do
    if funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, m) == true then
      return false
    end
  end
  return funcLuaCommand(@crc:CMND_BRIGHT_IS_FADE@) ~= true and funcLuaCommand(@crc:CMND_REGIST_FINISH_PEAV@) ~= true
end

function BasicQOL.shop_market_restore()
  local text_get = funcLuaCommand(@crc:CMND_TEXT_GET@, BasicQOL.shop_market_title)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, BasicQOL.shop_header, @crc:_text_sub_title02@, text_get, 0)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, BasicQOL.shop_header, @crc:_icon_header_main_dmy01@, false, 0)
  funcLuaMenuCommand(BasicQOL.shop_object_visible, BasicQOL.shop_guide, true)
  funcLuaMenuCommand(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, BasicQOL.shop_market_menu, true)
  funcLuaMenuCommand(BasicQOL.shop_menu_show, BasicQOL.shop_market_menu)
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
    local f = 0
    while f < BasicQOL.shop_market_wait and not BasicQOL.shop_market_ready() do
      f = f + 1
      coroutine.yield()
    end
    BasicQOL.shop_market_take(BasicQOL.shop_cycle_key)
    if nxt == nil or f >= BasicQOL.shop_market_wait then
      BasicQOL.shop_market_log("switch cancelled", tostring(idx), tostring(nxt), f)
      BasicQOL.shop_market_restore()
      break
    end
    BasicQOL.shop_market_log("switch", idx, "->", nxt, "muted", BasicQOL.shop_market.muted, "waited", f)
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
