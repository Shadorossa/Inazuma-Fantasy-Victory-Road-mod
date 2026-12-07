-- lua_patch.scope: lazy

-- chara_filter_tab (VRFW base feature): the player filter window's season slot as the tab a mod declares
-- ([[VRFW.CharaFilterTab]], scripts/chara_filter_tab.lua). Definitions only: the screens attach it.
if VRFW.chara_filter_tab == nil then
  local CFT = {
    CMD_TAB = VRFW.commands.VRFW_CHARA_FILTER_TAB,
    TEXT_ID = VRFW.commands.VRFW_TEXT_ID,        -- CMND_VRFW_TEXT_ID(text key) -> text id
    TEXT_GET = VRFW.commands.TEXT_GET,           -- CMND_TEXT_GET(text id) -> string
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,
    SET_SPRITE = 558735651,
    SAVE_FILTER = 1495564355,    -- the bank's own filter save (count, flat params)
    TAB_ICONS = VRFW.menu_keys.TAB_ICON_ATLAS,
    TAB_DUMMY_ON = VRFW.name_ids.icon_list_tab_dmy01_on,   -- The on-state texture of the dummy tab, `icon_list_tab_dmy01_on`.
    TAB_DUMMY_OFF = VRFW.name_ids.icon_list_tab_dmy01_off,
    ROW_NAME = VRFW.name_ids._text_name01,       -- _text_name01 (the row's label)
    ICON_TYPE = 1000,            -- tabIconType of the tab (above the game's 0..8)
    ROWS_TYPE = 12,              -- list item type of the season slot
    ALL_TYPE = 9,                -- list item type of the "all of a category" params
    RARITY_TYPE = 5,             -- list item type of a rarity row
    RARITY_MIN_ROWS = 2,         -- fewer rarity rows than this leave nothing to choose between
    cache = nil,                 -- the served tab, false = none (asked once per menu VM)
    rarity_state = nil,          -- the rarity tab as the effective rarity leaves it (asked once per menu VM), false = the game's
    group_cache = nil,           -- the tab's groups (asked once per menu VM), false = none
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

  --- Internal: The tab the framework serves: { text id, icon, icon_off, symbol, album, rows = { label } }; nil when none.
  function CFT.served()
    if CFT.cache == nil then
      CFT.cache = false
      local r = table.pack(VRFW.host.command(CFT.CMD_TAB))
      if type(r[1]) == "number" and r[1] > 0 then
        local _, id = text_of(r[2])
        if id == nil then
          VRFW.logger.new("chara_filter_tab")("the tab's text key " .. tostring(r[2]) .. " has no text: no tab")
        else
          local tab = { text = id, icon = r[3], icon_off = r[4], symbol = r[5], album = r[6] == 1, rows = {} }
          for i = 1, r[1] do
            -- a row's text: a text key, or a game text id (a number)
            local text = r[5 + 2 * i]
            if type(text) == "number" then
              local s = VRFW.host.command(CFT.TEXT_GET, text)
              text = type(s) == "string" and s ~= "" and s or nil
            else
              text = text_of(text)
            end
            tab.rows[i] = text or tostring(r[6 + 2 * i])
          end
          CFT.cache = tab
        end
      end
    end
    return CFT.cache or nil
  end

  --- Internal: The tab's groups in row order: { kind, first, last (1-based rows), list = shown only in a window a script's player list opens }; {} when none.
  function CFT.groups()
    if CFT.group_cache == nil then
      CFT.group_cache = false
      local r = table.pack(VRFW.host.command(VRFW.commands.VRFW_CHARA_FILTER_TAB_GROUPS))
      local groups = {}
      for i = 1, r.n - 3, 4 do
        if type(r[i]) == "string" and type(r[i + 1]) == "number" and type(r[i + 2]) == "number" then
          groups[#groups + 1] = { kind = r[i], first = r[i + 1], last = r[i + 2], list = r[i + 3] == 1 }
        end
      end
      CFT.group_cache = groups
    end
    return CFT.group_cache or {}
  end

  --- Internal: The rows the open window lists: every row in a window a script's player list opened, else the rows before the first script-list group.
  function CFT.rows_listed()
    local n = 0
    for _, group in ipairs(CFT.groups()) do
      if group.list and not CFT.script_list then break end
      n = group.last
    end
    return n
  end

  --- Internal: The tab table entry of the served tab, or nil (no tab, or no row in this window); `added` = for a tab list without the season slot (the album's).
  function CFT.entry(added)
    local tab = CFT.served()
    if tab == nil or (added and not tab.album) or CFT.rows_listed() == 0 then return nil end
    return { tabIconType = CFT.ICON_TYPE, tabTextName = tab.text, bgIconTextureName = tab.symbol }
  end

  --- Internal: Draws the tab icon on tab slot `slot` of menu `menu`; false when `icon_type` is not the tab's.
  function CFT.draw_icon(menu, slot, icon_type)
    local tab = CFT.served()
    if icon_type ~= CFT.ICON_TYPE or tab == nil then return false end
    VRFW.host.menu_command(CFT.SET_SPRITE, menu, CFT.TAB_ICONS, tab.icon, CFT.TAB_DUMMY_ON, 0, slot)
    VRFW.host.menu_command(CFT.SET_SPRITE, menu, CFT.TAB_ICONS, tab.icon_off, CFT.TAB_DUMMY_OFF, 0, slot)
    return true
  end

  --- Internal: Writes the label of row `value` on item `item` of menu `menu`; false when the row is not the tab's.
  function CFT.draw_row(menu, item, item_type, value)
    local tab = CFT.served()
    if item_type ~= CFT.ROWS_TYPE or tab == nil or type(value) ~= "number" then return false end
    local s = tab.rows[value + 1]
    if s == nil then return false end
    VRFW.host.menu_command(CFT.SET_TEXT, menu, CFT.ROW_NAME, s, item)
    return true
  end

  --- Internal: `params` without the tab's rows and with its «all»: the save's filter set has no place for them.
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

  --- Internal: Leaves in `params` only the rarity rows the tab can show (no row of a rarity used as another one), and «all» when no row stays ticked or every row the tab shows is ticked. Every listed rarity ticked is no rarity filter: a card saved at a rarity the game now uses as another one (a boxed card of the hidden bank) stays listed, and the bank's «Filtro» shows only what the player chose (owner 2026-11-23).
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

  --- Internal: Bank screen `stem` saves its filter without the tab's rows (they last while the screen is open), and lists with the rarity params the rarity tab can show (the filter it received was saved before a rarity setting changed).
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

  --- Internal: The filter window draws the tab's icon and row labels.
  function CFT.attach_window()
    VRFW.host.wrap("SetTabIcon", function(game_icon)
      return function(menu, slot, icon_type, ...)
        if CFT.draw_icon(menu, slot, icon_type) then return end
        return game_icon(menu, slot, icon_type, ...)
      end
    end, { stem = "chara_filter_menu", id = "VRFW.chara_filter_tab_icon" })
    VRFW.host.wrap("UpdateItem", function(game_item)
      return function(menu, item, item_type, value, option, ...)
        if CFT.draw_row(menu, item, item_type, value) then
          return UpdateCheckBox(menu, item, item_type, value, option)
        end
        return game_item(menu, item, item_type, value, option, ...)
      end
    end, { stem = "chara_filter_menu", id = "VRFW.chara_filter_tab_rows" })
  end
end
