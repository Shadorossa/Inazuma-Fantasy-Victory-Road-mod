-- lua_patch.scope: lazy

-- chara_filter_window (VRFW base feature): the game's player filter window (chara_filter_menu, the bank's art) opened
-- by a script's player list, with the album's tabs (teams, position, element, look) and the declared tabs
-- (docs/framework/chara-filter-tab.md). The window only chooses the filter: the opener tests its players itself, and
-- the window's result number comes from the opener's count command.
if VRFW.chara_filter_window == nil then
  local W = {
    MENU = VRFW.name_ids.chara_filter_menu,
    RECEIVE = 3176042368,          -- funcLuaMenuCommand(command, menu, n, flat params): the menu's OnReceiveFilterParam per param
    OPENER = 2640949932,           -- prop: the menu the window sends its filter to
    UNIVERSE = 1080559887,         -- prop (not 0): the list builds the album's tabs (the native list reads and deletes it)
    UNIVERSE_A = 362476005,        -- props the game's own album opener writes as 0
    UNIVERSE_B = 4015164829,
    COUNT_KEY = "VRFW.chara_filter_window.count",   -- param: the opener's count command (the window takes it)
    HIDE_KEY = "VRFW.chara_filter_window.hide_tabs", -- param: bit mask of the tab icon types the window leaves out
    READY = "VRFW.chara_filter_window.ready",       -- menu event: the window's list is open
    CLOSED = "VRFW.chara_filter_window.closed",     -- menu event: the window closed
    ROWS_TYPE = 12,                -- list item type of the declared tabs' rows
    ALL_TYPE = 9,                  -- list item type of the "all of a category" params
    open_state = nil,              -- the window this menu opened: { menu, params, owner, ready, closed, sent }
    got = nil,                     -- the params arriving from the window
    received = nil,                -- the last filter the window sent (a list of { listItemType, value, option })
  }
  --- Internal: Namespace of the player filter window a script's player list opens.
  VRFW.chara_filter_window = W

  local function flat(params)
    local out = {}
    for _, p in ipairs(params or {}) do
      if type(p) == "table" then
        out[#out + 1] = p.listItemType
        out[#out + 1] = p.value
        out[#out + 1] = p.option
      end
    end
    return out
  end

  --- VRFW.chara_filter_window.open(spec): opens the filter window over script menu `spec.menu` (its CRC-32); `spec.count` = the command (CRC-32) that answers how many players pass a filter spec (VRFW.chara_filter_window.spec), `spec.params` = the filter to show (nil: every row ticked), `spec.owner` = a unique name for the menu events, `spec.hide_tabs` = tab icon types (0 = team, 1 = position, 2 = element, 4 = look, 6 = gender) the window leaves out (nil: none). The window's filter arrives in the menu's OnReceiveFilterParam (VRFW.chara_filter_window.receive). Returns true, or false and why. Call: in a callback (never every frame).
  function W.open(spec)
    if type(spec) ~= "table" or type(spec.menu) ~= "number" or type(spec.count) ~= "number" or type(spec.owner) ~= "string" then
      return false, "open needs { menu, count, owner }"
    end
    if W.open_state ~= nil and not W.open_state.closed then return false, "the window is open" end
    local state = { menu = spec.menu, params = spec.params, owner = spec.owner, ready = false, closed = false, sent = false }
    local function heard_ready() state.ready = true end
    local function heard_closed() state.closed = true end
    local ok_ready, why_ready = VRFW.menu_event.on(W.READY, spec.menu, spec.owner .. ".ready", heard_ready)
    local ok_closed, why_closed = VRFW.menu_event.on(W.CLOSED, spec.menu, spec.owner .. ".closed", heard_closed)
    if not (ok_ready and ok_closed) then
      return false, "the menu events do not answer (" .. tostring(why_ready or why_closed) .. ")"
    end
    VRFW.param.replace(W.OPENER, spec.menu)
    VRFW.param.replace(W.UNIVERSE_A, 0)
    VRFW.param.replace(W.UNIVERSE_B, 0)
    VRFW.param.replace(W.UNIVERSE, 1)
    VRFW.param.replace(W.COUNT_KEY, spec.count)
    local mask, seen = 0, {}
    for _, t in ipairs(type(spec.hide_tabs) == "table" and spec.hide_tabs or {}) do
      if type(t) == "number" and t >= 0 and t < 31 and math.floor(t) == t and not seen[t] then
        seen[t] = true
        mask = mask + 2 ^ t
      end
    end
    VRFW.param.replace(W.HIDE_KEY, mask)
    W.open_state, W.got, W.received = state, nil, nil
    VRFW.host.command(VRFW.commands.OPEN_MENU_OBJECT, W.MENU)
    return true
  end

  --- VRFW.chara_filter_window.step(): call from the opener's Step while the window is open (Lua only, no game call but the one that hands the window its filter once). Returns "open" while it is open, "closed" once (then the filter it sent, or nil when the player backed out), nil when no window is open.
  function W.step()
    local state = W.open_state
    if state == nil then return nil end
    if state.ready and not state.sent and not state.closed then
      state.sent = true
      local send = flat(state.params)
      if #send > 0 then VRFW.host.menu_command(W.RECEIVE, W.MENU, #send, send) end
    end
    if not state.closed then return "open" end
    W.open_state = nil
    VRFW.param.clear(W.OPENER)
    VRFW.param.clear(W.UNIVERSE_A)
    VRFW.param.clear(W.UNIVERSE_B)
    VRFW.param.clear(W.UNIVERSE)
    VRFW.param.clear(W.COUNT_KEY)
    VRFW.param.clear(W.HIDE_KEY)
    local received = W.received
    W.received = nil
    return "closed", received
  end

  --- VRFW.chara_filter_window.receive(owner): the menu takes the filter the window sends (its OnBeforeReceiveFilterParam, OnReceiveFilterParam, OnAfterReceiveFilterParam). Safe at load.
  function W.receive(owner)
    VRFW.host.wrap_once("OnBeforeReceiveFilterParam", owner, function(previous, ...)
      W.got = {}
      return previous(...)
    end, { create = true })
    VRFW.host.wrap_once("OnReceiveFilterParam", owner, function(previous, item_type, value, option, ...)
      if W.got ~= nil then W.got[#W.got + 1] = { listItemType = item_type, value = value, option = option } end
      return previous(item_type, value, option, ...)
    end, { create = true })
    VRFW.host.wrap_once("OnAfterReceiveFilterParam", owner, function(previous, ...)
      W.received, W.got = W.got, nil
      return previous(...)
    end, { create = true })
  end

  --- VRFW.chara_filter_window.spec(params): the filter the window sent as text for a count command: "type,value,option" per param, space-separated; a ticked row of a declared tab is "fact,<kind>,<row of its kind>" (1-based), a tab with nothing ticked "fact,<kind>,0" (no player holds row 0), a tab on its «all» nothing, and every tab on its «all» "9,12,0".
  function W.spec(params)
    params = params or {}
    local out = {}
    for _, p in ipairs(params) do
      local tabs_own = p.listItemType == W.ROWS_TYPE or (p.listItemType == W.ALL_TYPE and p.value == W.ROWS_TYPE)
      if not tabs_own then
        out[#out + 1] = string.format("%.0f,%.0f,%.0f", p.listItemType, tonumber(p.value) or 0, tonumber(p.option) or 0)
      end
    end
    local CFT = VRFW.chara_filter_tab
    local tabs, every = CFT.served() or {}, true
    for i, ticks in ipairs(CFT.ticks(params)) do
      if not ticks.all then
        every = false
        if next(ticks.rows) == nil then out[#out + 1] = "fact," .. tabs[i].kind .. ",0" end
        for row in pairs(ticks.rows) do out[#out + 1] = "fact," .. tabs[i].kind .. "," .. string.format("%.0f", row + 1) end
      end
    end
    if every then out[#out + 1] = "9,12,0" end
    return table.concat(out, " ")
  end
end
