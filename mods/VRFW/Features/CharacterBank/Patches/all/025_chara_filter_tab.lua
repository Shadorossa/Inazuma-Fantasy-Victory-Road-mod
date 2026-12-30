-- lua_patch.scope: lazy

-- chara_filter_tab (VRFW base feature): the player filter window's season slot as the tabs mods declare
-- (VRFW.Menu.CharaFilterTab, Scripts/chara_filter_tab.lua). Definitions only: the screens attach it.
--
-- Every declared tab shares the one native tab (the season slot): a change to one of them writes its row count and lets
-- the game build that native tab again, so its list items are the tab's own rows 0 .. n-1. The window's param array
-- holds the ticks of the last shown tab in that same form, exactly as the game's season tab would, and the other tabs'
-- ticks wait in CFT.kept; every filter that leaves the window carries them all (CFT.packed), and one that arrives is
-- taken apart again (CFT.unpack).
if VRFW.chara_filter_tab == nil then
  local CFT = {
    CMD_TAB = VRFW.commands.VRFW_CHARA_FILTER_TAB,
    TEXT_ID = VRFW.commands.VRFW_TEXT_ID,        -- CMND_VRFW_TEXT_ID(text key) -> text id
    TEXT_GET = VRFW.commands.TEXT_GET,           -- CMND_TEXT_GET(text id) -> string
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,
    SET_SPRITE = 558735651,
    SAVE_FILTER = 1495564355,    -- the bank's own filter save (count, flat params)
    LIST_TAB = VRFW.commands.LIST_TAB_SET,       -- funcLuaMenuCommand(command, index, list): the list shows a tab of the game's tab list
    ATTACH_CLEAR = VRFW.commands.ATTACH_CLEAR,
    ATTACH_ROW = VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE,
    BAR = VRFW.name_ids.win07_02_chara_filter_list_tab_attach,
    BAR_RETAIL = 9,              -- the most tabs the retail bar places
    BAR_OWN = 10,                -- the tabs of the framework's own bar layout (Menus/chara_filter_tabs.toml)
    BAR_ROW = "vrfw_filter_tab10_%02d",
    TAB_ICONS = VRFW.menu_keys.TAB_ICON_ATLAS,
    TAB_DUMMY_ON = VRFW.name_ids.icon_list_tab_dmy01_on,   -- The on-state texture of the dummy tab, `icon_list_tab_dmy01_on`.
    TAB_DUMMY_OFF = VRFW.name_ids.icon_list_tab_dmy01_off,
    ROW_NAME = VRFW.name_ids._text_name01,       -- _text_name01 (the row's label)
    ICON_TYPE = 1000,            -- tabIconType of declared tab 1 is one more, and so on (above the game's 0..8)
    ROWS_TYPE = 12,              -- list item type of the season slot
    ALL_TYPE = 9,                -- list item type of the "all of a category" params
    -- row values of a packed filter past every real row: the game's store takes values 0..31 alone, so it skips these
    HELD = 1000,                 -- row + HELD: a ticked row while another tab has nothing ticked (then nobody passes)
    WHOLE = 2000,                -- WHOLE + tab: that tab is on its «all»
    RARITY_TYPE = 5,             -- list item type of a rarity row
    RARITY_MIN_ROWS = 2,         -- fewer rarity rows than this leave nothing to choose between
    cache = nil,                 -- the served tabs, false = none (asked once per menu VM)
    rarity_state = nil,          -- the rarity tab as the effective rarity leaves it (asked once per menu VM), false = the game's
    entry_cache = {},            -- how many tabs the window lists -> their tab table entries
    current = 1,                 -- the declared tab whose ticks the window's param array holds
    kept = {},                   -- declared tab -> its ticks { all, rows = { [row, 0-based] = true } } while another is current (nil: «all»)
    bar_attached = false,        -- the window's bar places BAR_OWN tabs (wrapped once per menu VM)
    script_list = false,         -- the open window was opened by a script's player list (VRFW.chara_filter_window)
  }
  --- Internal: Namespace of the character filter tab helpers.
  VRFW.chara_filter_tab = CFT

  -- a text key in the game's language: string, text id (nil, nil when the key has no text)
  local function text_of(key)
    if type(key) ~= "string" or key == "" then return nil, nil end
    local id = VRFW.host.command(CFT.TEXT_ID, key)
    if type(id) ~= "number" or id == 0 then return nil, nil end
    local s = VRFW.host.command(CFT.TEXT_GET, id)
    if type(s) ~= "string" or s == "" then return nil, nil end
    return s, id
  end

  -- the texts of the rows `first` .. `last` of a TAB answer `r`
  local function row_labels(r, first, last)
    local labels = {}
    for i = first, last do
      -- a row's text: a text key, or a game text id (a number)
      local text = r[1 + 2 * i]
      if type(text) == "number" then
        local s = VRFW.host.command(CFT.TEXT_GET, text)
        text = type(s) == "string" and s ~= "" and s or nil
      else
        text = text_of(text)
      end
      labels[#labels + 1] = text or tostring(r[2 + 2 * i])
    end
    return labels
  end

  --- Internal: The declared tabs: { album = the album lists them, { index, kind, first (its first row over every tab, 1-based), list = shown only in a window a script's player list opens, text id, icon, icon_off, symbol, rows = { label } } }; nil when none.
  function CFT.served()
    if CFT.cache == nil then
      CFT.cache = false
      local r = table.pack(VRFW.host.command(CFT.CMD_TAB))
      if type(r[1]) == "number" and r[1] > 0 then
        local tabs = { album = r[2] == 1 }
        local g = table.pack(VRFW.host.command(VRFW.commands.VRFW_CHARA_FILTER_TAB_GROUPS))
        for i = 1, g.n - 7, 8 do
          local kind, first, last = g[i], g[i + 1], g[i + 2]
          local _, id = text_of(g[i + 4])
          if id == nil then
            VRFW.logger.new("chara_filter_tab")("the text key " .. tostring(g[i + 4]) .. " of the tab " .. tostring(kind)
              .. " has no text: the tab is left out")
          elseif last >= first then
            tabs[#tabs + 1] = { index = (i + 7) / 8, kind = kind, first = first, list = g[i + 3] == 1, text = id,
              icon = g[i + 5], icon_off = g[i + 6], symbol = g[i + 7], rows = row_labels(r, first, last) }
          end
        end
        if #tabs > 0 then CFT.cache = tabs end
      end
    end
    return CFT.cache or nil
  end

  --- Internal: How many of the declared tabs the open window lists: every one in a window a script's player list opened, else the ones before the first script-list tab (they come last).
  function CFT.listed()
    local n = 0
    for _, tab in ipairs(CFT.served() or {}) do
      if tab.list and not CFT.script_list then break end
      n = n + 1
    end
    return n
  end

  --- Internal: The tab table entries of the tabs this window lists, in order ({} when none); `added` = for a tab list without the season slot (the album's).
  function CFT.entries(added)
    local tabs, n = CFT.served(), CFT.listed()
    if n == 0 or (added and not tabs.album) then return {} end
    if CFT.entry_cache[n] == nil then
      local entries = {}
      for i = 1, n do
        entries[i] = { tabIconType = CFT.ICON_TYPE + i, tabTextName = tabs[i].text, bgIconTextureName = tabs[i].symbol }
      end
      CFT.entry_cache[n] = entries
    end
    return CFT.entry_cache[n]
  end

  -- the declared tab of a tab icon type, and its place among them; nil when the type is one of the game's
  local function tab_of(icon_type)
    local place = type(icon_type) == "number" and icon_type - CFT.ICON_TYPE or 0
    local tab = place > 0 and CFT.served() and CFT.served()[place] or nil
    return tab, tab and place
  end

  --- Internal: Draws the tab icon on tab slot `slot` of menu `menu`; false when `icon_type` is not a declared tab's.
  function CFT.draw_icon(menu, slot, icon_type)
    local tab = tab_of(icon_type)
    if tab == nil then return false end
    VRFW.host.menu_command(CFT.SET_SPRITE, menu, CFT.TAB_ICONS, tab.icon, CFT.TAB_DUMMY_ON, 0, slot)
    VRFW.host.menu_command(CFT.SET_SPRITE, menu, CFT.TAB_ICONS, tab.icon_off, CFT.TAB_DUMMY_OFF, 0, slot)
    return true
  end

  --- Internal: Writes the label of row `value` of the shown declared tab on item `item` of menu `menu`; false when the row is not a declared tab's.
  function CFT.draw_row(menu, item, item_type, value)
    local tab = item_type == CFT.ROWS_TYPE and CFT.served() and CFT.served()[CFT.current] or nil
    local s = tab ~= nil and type(value) == "number" and tab.rows[value + 1] or nil
    if s == nil then return false end
    VRFW.host.menu_command(CFT.SET_TEXT, menu, CFT.ROW_NAME, s, item)
    return true
  end

  local function is_all(p) return p.listItemType == CFT.ALL_TYPE and p.value == CFT.ROWS_TYPE end

  -- takes the current tab's ticks out of `params` -> { all, rows }
  local function take(params)
    local ticks = { all = false, rows = {} }
    for i = #params, 1, -1 do
      local p = params[i]
      if is_all(p) then
        ticks.all = true
        table.remove(params, i)
      elseif p.listItemType == CFT.ROWS_TYPE then
        ticks.rows[p.value] = true
        table.remove(params, i)
      end
    end
    return ticks
  end

  local function add(params, item_type, value)
    params[#params + 1] = { listItemType = item_type, value = value, option = 0 }
  end

  -- puts `ticks` (nil: «all») into `params` as the current tab's
  local function put(params, ticks)
    if ticks == nil or ticks.all then return add(params, CFT.ALL_TYPE, CFT.ROWS_TYPE) end
    for row in pairs(ticks.rows) do add(params, CFT.ROWS_TYPE, row) end
  end

  --- Internal: The ticks each declared tab has in the packed filter `params`: one { all, rows = { [row, 0-based] = true } } per tab.
  function CFT.ticks(params)
    local tabs, out = CFT.served() or {}, {}
    local every, plain, any_row = false, false, {}
    local whole = {}
    for _, p in ipairs(params) do
      if is_all(p) then
        every = true
      elseif p.listItemType == CFT.ROWS_TYPE then
        if p.value >= CFT.WHOLE then
          whole[p.value - CFT.WHOLE] = true
        else
          plain = plain or p.value < CFT.HELD
          any_row[p.value % CFT.HELD] = true
        end
      end
    end
    for i, tab in ipairs(tabs) do
      local ticks = { all = every or whole[tab.index] == true, rows = {} }
      if not ticks.all then
        for row = 0, #tab.rows - 1 do ticks.rows[row] = any_row[tab.first - 1 + row] end
        -- rows that filter by themselves mean no tab is empty: a tab the filter does not name is on its «all»
        if plain and next(ticks.rows) == nil then ticks.all = true end
      end
      out[i] = ticks
    end
    return out
  end

  --- Internal: The window's `params` as they leave it, every declared tab's ticks in: «all» alone when every tab is on its «all», else each tab's rows (numbered over every tab) or its WHOLE mark; while a tab has nothing ticked the rows are HELD, so the game finds none ticked and nobody passes, as with its own tabs.
  function CFT.packed(params)
    if CFT.listed() == 0 then return params end
    local out, own = {}, {}
    for _, p in ipairs(params) do
      local tabs_own = is_all(p) or p.listItemType == CFT.ROWS_TYPE
      local list = tabs_own and own or out
      list[#list + 1] = p
    end
    local tabs, states, every, empty = CFT.served(), {}, true, false
    for i = 1, CFT.listed() do
      local ticks = CFT.kept[i]
      if i == CFT.current then ticks = take(own) end
      ticks = ticks or { all = true }
      states[i] = ticks
      if not ticks.all then
        every = false
        empty = empty or next(ticks.rows) == nil
      end
    end
    if every then
      add(out, CFT.ALL_TYPE, CFT.ROWS_TYPE)
      return out
    end
    for i, ticks in ipairs(states) do
      if ticks.all then
        add(out, CFT.ROWS_TYPE, CFT.WHOLE + tabs[i].index)
      else
        for row in pairs(ticks.rows) do
          add(out, CFT.ROWS_TYPE, tabs[i].first - 1 + row + (empty and CFT.HELD or 0))
        end
      end
    end
    return out
  end

  --- Internal: Takes a packed filter that arrived in the window's param array `params` apart: the array keeps the current tab's ticks, CFT.kept gets the others'.
  function CFT.unpack(params)
    if CFT.listed() == 0 then return end
    CFT.kept = CFT.ticks(params)
    take(params)
    put(params, CFT.kept[CFT.current])
  end

  --- Internal: The window's list is about to show declared tab `place`: its ticks go into the window's param array and its row count into the game's list builder.
  function CFT.select(place)
    if place ~= CFT.current then
      local params = CHARA_FILTER_MENU.GetFilterParamArray()
      CFT.kept[CFT.current] = take(params)
      CFT.current = place
      put(params, CFT.kept[place])
    end
    -- also for the same tab again: another window may have written its own count meanwhile
    VRFW.host.command(VRFW.commands.VRFW_CHARA_FILTER_TAB_ROWS, CFT.served()[place].index)
  end

  --- Internal: `params` without the declared tabs' rows and with their «all»: the save's filter set has no place for them.
  function CFT.saved(params)
    local copy, all = {}, false
    for _, p in ipairs(params) do
      if type(p) ~= "table" or p.listItemType ~= CFT.ROWS_TYPE then
        if type(p) == "table" and p.listItemType == CFT.ALL_TYPE and p.value == CFT.ROWS_TYPE then all = true end
        copy[#copy + 1] = p
      end
    end
    if not all then copy[#copy + 1] = { listItemType = CFT.ALL_TYPE, value = CFT.ROWS_TYPE, option = 0 } end
    return copy
  end

  --- Internal: The rarity tab as the effective rarity leaves it (docs/framework/effective-rarity.md): { listed = { [rarity] = true }, rows = how many, whole = the tab is left out }; nil while no rarity is used as another one.
  function CFT.rarity_tab()
    if CFT.rarity_state == nil then
      CFT.rarity_state = false
      local answer = table.pack(VRFW.host.command(VRFW.commands.VRFW_CARD_TYPE_PLAYER_TAB))
      local listed, left_out = answer[1], answer[2]
      if type(listed) == "number" and type(left_out) == "number" and left_out > 0 then
        local state = { listed = {}, rows = listed, whole = listed < CFT.RARITY_MIN_ROWS }
        for i = 1, listed do state.listed[answer[2 + i]] = true end
        CFT.rarity_state = state
      end
    end
    return CFT.rarity_state or nil
  end

  -- Removes every rarity row param of `params`.
  local function remove_rarity_rows(params)
    for i = #params, 1, -1 do
      if type(params[i]) == "table" and params[i].listItemType == CFT.RARITY_TYPE then
        table.remove(params, i)
      end
    end
  end

  --- Internal: Leaves in `params` only the rarity rows the tab can show (no row of a rarity used as another one), and «all» when no row stays ticked or every row the tab shows is ticked. Every listed rarity ticked is no rarity filter: a card saved at a rarity the game now uses as another one stays listed, and the bank's «Filtro» shows only what the player chose (owner 2026-11-23).
  function CFT.listed_rarity_params(params)
    local now = CFT.rarity_tab()
    if type(params) ~= "table" or now == nil then
      return
    end
    local has_all, ticked, ticked_rows = false, {}, 0
    for i = #params, 1, -1 do
      local param = params[i]
      if type(param) == "table" then
        if param.listItemType == CFT.RARITY_TYPE then
          if now.whole or not now.listed[param.value] then
            table.remove(params, i)
          elseif not ticked[param.value] then
            ticked[param.value] = true
            ticked_rows = ticked_rows + 1
          end
        elseif param.listItemType == CFT.ALL_TYPE and param.value == CFT.RARITY_TYPE and param.option == 0 then
          has_all = true
        end
      end
    end
    if ticked_rows > 0 and ticked_rows == now.rows then
      remove_rarity_rows(params)
      ticked_rows = 0
    end
    if ticked_rows == 0 and not has_all then
      table.insert(params, { listItemType = CFT.ALL_TYPE, value = CFT.RARITY_TYPE, option = 0 })
    end
  end

  --- Internal: Bank screen `stem` saves its filter without the declared tabs' rows (they last while the screen is open), and lists with the rarity params the rarity tab can show (the filter it received was saved before a rarity setting changed).
  function CFT.attach_bank(stem)
    VRFW.host.wrap("SaveFilterData", function(game_save)
      return function(...)
        if CFT.served() == nil then return game_save(...) end
        local send = CHARA_FILTER_MENU.CreateSendFilterParamArray(CFT.saved(CHARA_FILTER_MENU.GetFilterParamArray()))
        VRFW.host.menu_command(CFT.SAVE_FILTER, #send, send)
      end
    end, { stem = stem, id = "VRFW.chara_filter_tab_save" })
    VRFW.host.wrap("OnAfterReceiveFilterParam", function(game_after)
      return function(...)
        if type(CHARA_FILTER_MENU) == "table" and type(CHARA_FILTER_MENU.GetFilterParamArray) == "function" then
          CFT.listed_rarity_params(CHARA_FILTER_MENU.GetFilterParamArray())
        end
        return game_after(...)
      end
    end, { stem = stem, id = "VRFW.chara_filter_tab_rarity" })
  end

  -- the window's tab bar places BAR_OWN tabs (the bank's: 8 of the game's and 2 declared) with the framework's own rows
  local function attach_bar()
    if type(LISTVIEW) ~= "table" or type(LISTVIEW.UpdateAttachTabNum) ~= "function" then
      VRFW.logger.new("chara_filter_tab")("LISTVIEW.UpdateAttachTabNum is not in this script: the bar places "
        .. CFT.BAR_RETAIL .. " tabs at most")
      return
    end
    local game_num = LISTVIEW.UpdateAttachTabNum
    LISTVIEW.UpdateAttachTabNum = function(n, layer, ...)
      if layer ~= CFT.BAR or type(n) ~= "number" or n <= CFT.BAR_RETAIL then return game_num(n, layer, ...) end
      if n > CFT.BAR_OWN then
        VRFW.logger.new("chara_filter_tab")(n .. " tabs: the bar places " .. CFT.BAR_OWN .. ", the others are not seen")
      end
      VRFW.host.menu_command(CFT.ATTACH_CLEAR, layer, 0, false)
      for i = 1, CFT.BAR_OWN do
        VRFW.host.menu_command(CFT.ATTACH_ROW, layer, 0, VRFW.crc32(string.format(CFT.BAR_ROW, i)), true)
      end
    end
  end

  --- Internal: The filter window with the declared tabs: their icons and row labels, each tab's own rows and ticks, and the filter it sends and receives with every tab's ticks.
  function CFT.attach_window()
    local spec = function(name) return { stem = "chara_filter_menu", id = "VRFW.chara_filter_tab_" .. name } end
    VRFW.host.wrap("SetTabIcon", function(game_icon)
      return function(menu, slot, icon_type, ...)
        if CFT.draw_icon(menu, slot, icon_type) then return end
        return game_icon(menu, slot, icon_type, ...)
      end
    end, spec("icon"))
    VRFW.host.wrap("UpdateItem", function(game_item)
      return function(menu, item, item_type, value, option, ...)
        if CFT.draw_row(menu, item, item_type, value) then
          return UpdateCheckBox(menu, item, item_type, value, option)
        end
        return game_item(menu, item, item_type, value, option, ...)
      end
    end, spec("rows"))
    VRFW.host.wrap("OnInit", function(game_init)
      return function(...)
        CFT.current, CFT.kept = 1, {}
        if not CFT.bar_attached then
          CFT.bar_attached = true
          attach_bar()
        end
        return game_init(...)
      end
    end, spec("init"))
    VRFW.host.wrap("OnAfterReceiveFilterParam", function(game_after)
      return function(...)
        CFT.unpack(CHARA_FILTER_MENU.GetFilterParamArray())
        return game_after(...)
      end
    end, spec("receive"))
    -- «Reset» is for every tab: the game's own resets the current one with its season tab
    VRFW.host.wrap("SetAllDefaultFilterParams", function(game_reset)
      return function(...)
        CFT.kept = {}
        return game_reset(...)
      end
    end, spec("reset"))
    -- the one maker of every param list that leaves the window (its result number, the filter it sends)
    local make_send = CHARA_FILTER_MENU.CreateSendFilterParamArray
    CHARA_FILTER_MENU.CreateSendFilterParamArray = function(params, ...)
      return make_send(type(params) == "table" and CFT.packed(params) or params, ...)
    end
    -- The list builds a tab by its place in the game's tab list, where the declared tabs are one: the first one's place.
    -- Outside the hooks of 105_script_list.lua and 115_rarity_tab.lua: this one reads the place in the window's bar.
    VRFW.host.hook_command(CFT.LIST_TAB, function(nxt, command, index, ...)
      local entry = type(index) == "number" and GetFilterGroupInfoArray()[index + 1] or nil
      local tab, place = tab_of(entry and entry.tabIconType)
      if tab == nil then return nxt(command, index, ...) end
      CFT.select(place)
      return nxt(command, index - (place - 1), ...)
    end, "VRFW.chara_filter_tab", { menu = true, priority = VRFW.host.OUTER - 1 })
  end
end
