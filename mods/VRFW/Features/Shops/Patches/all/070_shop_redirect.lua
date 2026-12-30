-- lua_patch.scope: every (replaces funcLuaCommand at load)

-- VRFW › shop redirect, menu side (every script VM).
if VRFW.shop_redirect == nil then
  local R = {
    SET_PARAM = VRFW.commands.PARAM_SET,
    CLEAR_PARAM = VRFW.commands.PARAM_DELETE,
    SHOP_PARAM = 3460970878,    -- the param store key of the shop shop_menu opens
    SHOP_MODE_PARAM = 3306964754,   -- the param store key of the shop screen's mode (market_menu SetupOpenShopId)
    MARKET_MODE = 0,            -- the Market's own shop mode
    SHOP_SCREEN = "shop_menu",  -- the shop screen the Market opens
    SHOP_REGISTRY = "shop",     -- the registry of the mods' shop keys (CMND_VRFW_REG_FIND)
    LIST = VRFW.commands.VRFW_SHOP_REDIRECTS,          -- CMND_VRFW_SHOP_REDIRECTS() -> n, from 1, to 1, …
    SCREENS = VRFW.commands.VRFW_SHOP_SCREENS,       -- CMND_VRFW_SHOP_SCREENS() -> n, from 1, set 1, …
    REG_FIND = VRFW.commands.VRFW_REG_FIND,
    LOG = VRFW.commands.VRFW_LOG,           -- CMND_VRFW_LOG
    OPEN_MENU = VRFW.commands.OPEN_MENU_OBJECT,
    MENU_READY = VRFW.commands.IS_CLOSING_MENU_OBJECT,
    IS_MENU = VRFW.commands.IS_EXIST_MENU_OBJECT,
    SHOP_MENUS = {[VRFW.name_ids.shop_menu] = true --[[shop_menu]], [VRFW.name_ids.shop_menu_basara_top] = true --[[shop_menu_basara_top]]},
    SCREEN = VRFW.name_ids.vrfw_contact_map_menu,
    KEY_SET = VRFW.name_ids.vrfw_contact_set,       -- crc32("vrfw_contact_set"): the screen's parameter
    KEY_HUB = VRFW.name_ids.vrfw_contact_hub,
    HUB = VRFW.commands.VRFW_CONTACT_HUB,           -- CMND_VRFW_CONTACT_HUB (set) -> { menu, title }
    map = nil,                  -- shop id -> target shop id (this VM)
    screens = nil,              -- shop id -> contact set crc (this VM)
    pending = nil,              -- the contact set of the shop id just written
    alias = nil,
    hooked = {},
  }
  --- Internal: State of the shop redirect that opens the shop as the contact map.
  VRFW.shop_redirect = R

  local function unsigned(v) return VRFW.ids.unsigned_or(v, nil) end

  local function shop_id(real, v)
    if type(v) == "number" then return unsigned(v) end
    if type(v) ~= "string" then return nil end
    local ok, id = pcall(real, R.REG_FIND, "shop", v)
    if ok and type(id) == "number" and id ~= -1 and id ~= 0 then return unsigned(id) end
    return nil
  end

  local function load(real)
    R.map, R.screens = {}, {}
    local r = table.pack(pcall(real, R.LIST))
    if r[1] and type(r[2]) == "number" then
      for i = 1, r[2] do
        local from, to = shop_id(real, r[1 + 2 * i]), shop_id(real, r[2 + 2 * i])
        if from and to and from ~= to then R.map[from] = to end
      end
    end
    local s = table.pack(pcall(real, R.SCREENS))
    if s[1] and type(s[2]) == "number" then
      for i = 1, s[2] do
        local from, set = shop_id(real, s[1 + 2 * i]), unsigned(s[2 + 2 * i])
        if from and set then R.screens[from] = set end
      end
    end
  end

  --- The redirected shops of this VM: shop id -> the id of the shop its menu entries open (`command` answers the VRFW commands).
  function R.targets(command)
    if R.map == nil then load(command) end
    return R.map
  end

  --- The SHOP_INFO id of `shop`: a 0x… id as it is, a mod's shop key through the registry; nil when none. Safe at load.
  function R.shop_id(shop)
    if shop == nil then return nil end
    local id = unsigned(shop)
    if id ~= nil then return id end
    id = VRFW.host.command(R.REG_FIND, R.SHOP_REGISTRY, tostring(shop))
    if type(id) ~= "number" or VRFW.ids.is_none(id) or id == 0 then return nil end
    return VRFW.ids.unsigned(id)
  end

  --- Opens shop `shop` (a key or an id) over the screen `screen` (its menu crc32) the way the Market opens it
  --- (market_menu SetupOpenShopId: the shop id and the Market's shop mode in the parameters the shop screen reads), so
  --- the redirects, tabs and locks apply, and waits until it closes (VRFW.menu_over.run). Call it from a coroutine;
  --- answers true when the shop came up, or false, why. `keep_running` = true: the screen is veiled and not suspended
  --- (VRFW.menu_over.run), for a coroutine its own Step drives.
  function R.open_over(shop, screen, keep_running)
    local id = R.shop_id(shop)
    if id == nil then return false, "the shop " .. tostring(shop) .. " does not resolve" end
    local up = VRFW.menu_over.run({ menu = R.SHOP_SCREEN, screen = screen, keep_running = keep_running, veil = keep_running,
      params = { { R.SHOP_PARAM, id }, { R.SHOP_MODE_PARAM, R.MARKET_MODE } } })
    if not up then return false, "the shop screen did not come up" end
    return true
  end

  local function open_screen(real, shop_menu)
    local set = R.pending
    --- Internal: parameter set waiting to be opened.
    R.pending = nil
    local okh, hub = pcall(real, R.HUB, set)
    local menu = okh and type(hub) == "table" and unsigned(hub.menu) or 0
    if menu ~= nil and menu ~= 0 then
      -- the set's team hub (the free-match list in its office mode, soccer_vs_cpu_list_menu\120_contact_hub.lua)
      pcall(real, R.CLEAR_PARAM, R.KEY_HUB)
      pcall(real, R.SET_PARAM, R.KEY_HUB, 0, set, 1)
      R.alias = {from = shop_menu, to = menu}
      pcall(real, R.LOG, string.format("VRFW.ShopRedirect shop screen 0x%08X opened as the hub 0x%08X of set 0x%08X",
        shop_menu, menu, set))
      return real(R.OPEN_MENU, menu)
    end
    pcall(real, R.CLEAR_PARAM, R.KEY_SET)
    pcall(real, R.SET_PARAM, R.KEY_SET, 0, set, 1)
    --- Internal: Alias from the shop menu to the screen that replaces it.
    R.alias = {from = shop_menu, to = R.SCREEN}
    pcall(real, R.LOG, string.format("VRFW.ShopRedirect shop screen 0x%08X opened as the contact map (set 0x%08X)",
      shop_menu, set))
    return real(R.OPEN_MENU, R.SCREEN)
  end

  local function make_command(real)
    return function(...)
      local cmd, key, _, value = ...
      if cmd == R.SET_PARAM and key == R.SHOP_PARAM and type(value) == "number" then
        if R.map == nil then load(real) end
        R.pending = R.screens[unsigned(value)]
        local to = R.map[unsigned(value)]
        if to ~= nil then
          local args = table.pack(...)
          args[4] = to
          pcall(real, R.LOG, string.format("VRFW.ShopRedirect shop 0x%08X opened as 0x%08X", unsigned(value), to))
          return real(table.unpack(args, 1, args.n))
        end
      elseif cmd == R.OPEN_MENU and R.pending ~= nil and R.SHOP_MENUS[unsigned(key)] then
        return open_screen(real, unsigned(key))
      elseif cmd == R.MENU_READY and R.alias ~= nil and unsigned(key) == R.alias.from then
        return real(cmd, R.alias.to)
      end
      return real(...)
    end
  end

  local function make_menu_command(real)
    return function(...)
      local cmd, menu = ...
      if cmd == R.IS_MENU and R.alias ~= nil and unsigned(menu) == R.alias.from then
        local up = real(cmd, R.alias.to)
        if up ~= true then
          R.alias = nil            -- the screen closed: the shop screen's own answers again
          pcall(funcLuaCommand, VRFW.commands.VRFW_CONTACT_HUB_FILTER, 0)   -- a hub's list filter off
        end
        return up
      end
      return real(...)
    end
  end

  local MAKERS = {funcLuaCommand = make_command, funcLuaMenuCommand = make_menu_command}

  local pending_names = {}
  for name, maker in pairs(MAKERS) do
    local current = rawget(_ENV, name)
    if type(current) == "function" then
      R.hooked[name] = true
      rawset(_ENV, name, maker(current))
    else
      pending_names[#pending_names + 1] = name
    end
  end
  if #pending_names > 0 then
    local okm, meta = pcall(getmetatable, _ENV)
    if okm and (meta == nil or type(meta) == "table") then
      if meta == nil then
        meta = {}
        if not pcall(setmetatable, _ENV, meta) then meta = nil end
      end
      if meta ~= nil then
        local previous = meta.__newindex
        meta.__newindex = function(globals, k, v)
          if previous == nil then
            rawset(globals, k, v)
          elseif type(previous) == "function" then
            previous(globals, k, v)
          else
            previous[k] = v
          end
          local maker = MAKERS[k]
          if maker ~= nil and type(v) == "function" and not R.hooked[k] then
            local stored = rawget(globals, k)
            if type(stored) == "function" then
              R.hooked[k] = true
              rawset(globals, k, maker(stored))
            end
          end
        end
      end
    end
  end
end
