-- BasicQOL shop shortcuts, shop side: in a shop opened from the Mercado, L2 / R2 (Q / E) open the previous / next entry.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
-- menu parameters: the direction asked (1 = next shop, 2 = previous; read by the host menu) and the host (1 = Mercado)
BasicQOL.shop_cycle_key = @crc:basicqol_shop_cycle_dir@
BasicQOL.shop_host_key = @crc:basicqol_shop_cycle_host@
BasicQOL.shop_hosts = {@crc:market_menu@}
-- the shop's OnFunction ids of the L2 / R2 keys
BasicQOL.shop_previous_function = 3762100098
BasicQOL.shop_next_function = 1492160491
-- the text id of the guide word (a mod text key's id is its crc32)
BasicQOL.shop_text_crc = @crc:BasicQOL.shop_switch@
-- the menu object of this script (shop_menu_buy) and of the Basara shops, which are not the Mercado's
BasicQOL.shop_menu = @crc:shop_menu@
BasicQOL.shop_basara_menu = @crc:shop_menu_basara_top@
BasicQOL.shop_leaving = nil
BasicQOL.shop_buy = {guide = false}

function BasicQOL.shop_log(...)
  BasicQOL.shop_logger = BasicQOL.shop_logger or VRFW.logger.new("BasicQOL shop_shortcuts")
  BasicQOL.shop_logger(...)
end

function BasicQOL.shop_exists(m)
  return funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, m) == true
end

-- A menu parameter, nil when missing (VRFW.param.get).
function BasicQOL.shop_param(k)
  return VRFW.param.get(k)
end

-- a host waits for this shop (its menu exists) and the shop is not one of shop_menu_basara_top
function BasicQOL.shop_can()
  if BasicQOL.shop_leaving ~= nil then
    return false
  end
  local h = BasicQOL.shop_param(BasicQOL.shop_host_key)
  local host = type(h) == "number" and BasicQOL.shop_hosts[h] or nil
  return host ~= nil and BasicQOL.shop_exists(host) and not BasicQOL.shop_exists(BasicQOL.shop_basara_menu)
end

function BasicQOL.shop_set_key(v)
  if VRFW.param.has(BasicQOL.shop_cycle_key) then
    VRFW.param.clear(BasicQOL.shop_cycle_key)
  end
  if v ~= nil then
    VRFW.param.set(BasicQOL.shop_cycle_key, v)
  end
end

function BasicQOL.shop_leave(dir)
  BasicQOL.shop_set_key(dir)
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0005@)
  funcLuaMenuCommand(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, BasicQOL.shop_menu, false)
  BasicQOL.shop_log("leave", dir)
  funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, BasicQOL.shop_menu)
  -- the shop closes and this coroutine goes with it; still running after [config.shop_shortcuts] leave_seconds, the
  -- close was not taken
  local seconds = VRFW.host.config("BasicQOL", "shop_shortcuts.leave_seconds", "number")
  local wait = VRFW.key_repeat.wait_seconds(seconds)
  wait:start()
  while not wait:over() do
    coroutine.yield()
  end
  if VRFW.param.has(BasicQOL.shop_cycle_key) then
    BasicQOL.shop_set_key(nil)
    BasicQOL.shop_log("watchdog: the shop is still open after", seconds, "s; key cleared, shop active again")
    funcLuaMenuCommand(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, BasicQOL.shop_menu, true)
  end
end

function BasicQOL.shop_resume()
  local ok, err = coroutine.resume(BasicQOL.shop_leaving)
  if not ok then
    BasicQOL.shop_log("error", tostring(err))
    BasicQOL.shop_set_key(nil)
    funcLuaMenuCommand(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, BasicQOL.shop_menu, true)
  end
  if not ok or coroutine.status(BasicQOL.shop_leaving) == "dead" then
    BasicQOL.shop_leaving = nil
  end
end


local OWNER = "BasicQOL.shop_shortcuts"

-- while the guide of a shop that can switch is drawn, its entries and key glyphs get L2 / R2
VRFW.host.hook_command({VRFW.commands.GUIDE_TEXTS, VRFW.commands.GUIDE_KEYS}, function(nxt, c, ...)
  if not BasicQOL.shop_buy.guide then
    return nxt(c, ...)
  end
  local args = table.pack(c, ...)
  if (args[3] ~= @crc:mainmenu01_06_base_button_guide@ and args[3] ~= @crc:shopmenu01_06_base_button_guide@)
      or type(args[4]) ~= "table" then
    return nxt(c, ...)
  end
  if c == VRFW.commands.GUIDE_TEXTS then
    local add = {{0, VRFW.menu_keys.GLYPH_FUNCL2}, {BasicQOL.shop_text_crc, VRFW.menu_keys.GLYPH_FUNCR2}}
    for _, e in ipairs(add) do
      args[4][#args[4] + 1] = e[1]
      if type(args[5]) == "table" then args[5][#args[5] + 1] = e[2] end
      if type(args[6]) == "table" then args[6][#args[6] + 1] = 18 end
      if type(args[7]) == "table" then args[7][#args[7] + 1] = 0 end
      if type(args[8]) == "table" then args[8][#args[8] + 1] = 0 end
    end
  else
    args[4][#args[4] + 1] = @crc:CMD_FUNCL2@
    args[4][#args[4] + 1] = @crc:CMD_FUNCR2@
    BasicQOL.shop_buy.guide = false
  end
  return nxt(table.unpack(args, 1, args.n))
end, OWNER, {menu = true})

VRFW.host.wrap_once("OnFunction", OWNER, function(prev, a1, a2, ...)
  if a1 == BasicQOL.shop_previous_function or a1 == BasicQOL.shop_next_function then
    local okc, can = pcall(BasicQOL.shop_can)
    if okc and can then
      BasicQOL.shop_leaving = coroutine.create(BasicQOL.shop_leave)
      local ok, err = coroutine.resume(BasicQOL.shop_leaving, a1 == BasicQOL.shop_next_function and 1 or 2)
      if not ok then
        BasicQOL.shop_log("error", tostring(err))
        BasicQOL.shop_leaving = nil
      elseif coroutine.status(BasicQOL.shop_leaving) == "dead" then
        BasicQOL.shop_leaving = nil
      end
      return
    end
  end
  return prev(a1, a2, ...)
end)

-- frame-calls: resumes only a running shop switch (shop_leaving), which waits [config.shop_shortcuts] leave_seconds and checks its
-- key once; idle Steps call nothing.
VRFW.host.wrap_once("Step", OWNER, function(prev, ...)
  local r = table.pack(prev(...))
  if BasicQOL.shop_leaving ~= nil then
    BasicQOL.shop_resume()
  end
  return table.unpack(r, 1, r.n)
end)

-- Handles list mode (a1) of a shop that can switch.
VRFW.host.wrap_once("UpdateButtonGuide", OWNER, function(prev, a1, ...)
  local ok, can = pcall(BasicQOL.shop_can)
  BasicQOL.shop_buy.guide = a1 and ok and can or false
  local r = table.pack(prev(a1, ...))
  BasicQOL.shop_buy.guide = false
  return table.unpack(r, 1, r.n)
end)
