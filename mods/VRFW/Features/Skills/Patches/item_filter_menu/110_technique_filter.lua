if VRFW.host ~= nil then
  local TF = {
    CMD_VALUES = VRFW.commands.VRFW_TECHNIQUE_FILTER_VALUES,
    CMD_TABS = VRFW.commands.VRFW_TECHNIQUE_FILTER_TABS,
    TEXT_ID = VRFW.commands.VRFW_TEXT_ID,        -- CMND_VRFW_TEXT_ID(text key) -> text id
    TEXT_GET = VRFW.commands.TEXT_GET,       -- CMND_TEXT_GET(text id) -> string
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,
    SERIES_INFO = VRFW.commands.GET_CHARA_SERIES_INFO,  -- CMND_GET_CHARA_SERIES_INFO(1, id) -> ok, name
    SET_SPRITE = 558735651,
    TAB_ICONS = VRFW.menu_keys.TAB_ICON_ATLAS,
    TAB_DUMMY_ON = VRFW.name_ids.icon_list_tab_dmy01_on,
    TAB_DUMMY_OFF = VRFW.name_ids.icon_list_tab_dmy01_off,
    TAB_ICON_TYPE = 1000,        -- tabIconType of the first added tab (above the game's 0..5), +1 per further tab
    ROW_NAME = VRFW.name_ids._text_name01,       -- _text_name01 (the row's label)
    TENSION = 3,                 -- list item type of the tension tab
    LIST = 758265787,            -- the window's list
    first = nil,                 -- row index of the first added row (nil = no added rows)
    labels = {},                 -- added row labels, by row index
    tabs = {},                   -- the added tabs: { index, text, icon, icon_off, symbol }
  }

  -- a text key in the game's language, else `fallback`
  local function text_of(key, fallback)
    if type(key) == "string" and key ~= "" then
      local id = VRFW.host.command(TF.TEXT_ID, key)
      if type(id) == "number" and id ~= 0 then
        local s = VRFW.host.command(TF.TEXT_GET, id)
        if type(s) == "string" and s ~= "" then
          return s, id
        end
      end
    end
    return tostring(fallback or ""), nil
  end

  -- a row label: a text key, or a series id named by the game's series name (as the game's own series rows)
  local function label_of(text, fallback)
    if type(text) == "number" then
      local ok, name = VRFW.host.menu_command(TF.SERIES_INFO, 1, text)
      if ok and type(name) == "string" and name ~= "" then
        return name
      end
      return tostring(fallback or "")
    end
    return (text_of(text, fallback))
  end

  local function refresh()
    local rows = VRFW.host.local_value("item_filter_menu", "t4")
    local r = table.pack(VRFW.host.command(TF.CMD_VALUES, TF.TENSION))
    if type(rows) ~= "table" or type(r[1]) ~= "number" or r[1] <= 0 then
      return
    end
    for i = #rows, 1, -1 do
      rows[i] = nil
    end
    for i = 1, r[1] do
      rows[i] = { value = r[1 + i] }
    end
    TF.first, TF.labels, TF.tabs = nil, {}, {}
    local f = table.pack(VRFW.host.command(TF.CMD_TABS))
    if type(f[1]) ~= "number" or type(f[2]) ~= "number" or f[2] <= 0 then
      return
    end
    TF.first = f[1]
    local at, row = 3, f[1]
    for k = 1, f[2] do
      local _, text_id = text_of(f[at + 1], "")
      TF.tabs[k] = { index = f[at], text = text_id, icon = f[at + 2], icon_off = f[at + 3], symbol = f[at + 4] }
      local n = type(f[at + 5]) == "number" and f[at + 5] or 0
      at = at + 6
      for _ = 1, n do
        TF.labels[row] = label_of(f[at], f[at + 1])
        rows[row + 1] = { value = 0 }
        row, at = row + 1, at + 2
      end
    end
  end

  local function tab_entries()
    local entries = VRFW.host.local_value("item_filter_menu", "t10")
    if type(entries) ~= "table" then
      return
    end
    for k, tab in ipairs(TF.tabs) do
      local entry = entries[tab.index + 1]
      if type(entry) == "table" then
        entry.tabIconType = TF.TAB_ICON_TYPE + k - 1
        if tab.text ~= nil then
          entry.tabTextName = tab.text
        end
        if type(tab.symbol) == "number" then
          entry.bgIconTextureName = tab.symbol
        end
      end
    end
  end

  -- The option rows (`option = true`): settings of the list, so ticking or clearing the other rows leaves them as they
  -- were. The game drops them with the tab's «all» row, which holds every row of every tab.
  local ALL = 8                  -- list item type "all rows of a tab" (value = the tab's type)

  -- The option rows on in the window (their own tick, or «all»), by row index.
  local function options_on()
    local on = {}
    local r = table.pack(VRFW.host.command(VRFW.commands.VRFW_TECHNIQUE_FILTER_OPTIONS))
    local all = GetFilterParamArrayIdx(ALL, TF.TENSION, 0) ~= 0
    for i = 1, tonumber(r[1]) or 0 do
      local row = r[4 * i - 2]
      if all or GetFilterParamArrayIdx(TF.TENSION, row, 0) ~= 0 then
        on[row] = true
      end
    end
    return on
  end

  -- Ticks again the rows of `on` the game dropped; answers whether there was one.
  local function restore(on)
    local lost = false
    if GetFilterParamArrayIdx(ALL, TF.TENSION, 0) == 0 then
      for row in pairs(on) do
        if GetFilterParamArrayIdx(TF.TENSION, row, 0) == 0 then
          AddFilterParam(TF.TENSION, row, 0)
          lost = true
        end
      end
    end
    return lost
  end

  VRFW.host.on("item_filter_menu", "OnDecideFocus", { id = "VRFW.technique_filter_options", phase = "around",
    fn = function(nxt, layer, ...)
      if layer ~= TF.LIST or TF.first == nil then
        return nxt(layer, ...)
      end
      local on = options_on()
      local kind, row = GetSelectedFilterInfoInList()
      if kind == TF.TENSION then
        on[row] = nil
      end
      local r = table.pack(nxt(layer, ...))
      if restore(on) then
        VRFW.host.menu_command(VRFW.commands.LIST_REFRESH, TF.LIST, false)
        UpdateItemCount()
      end
      return table.unpack(r, 1, r.n)
    end })

  -- the «clear all» key: the game redraws the list after this
  VRFW.host.on("item_filter_menu", "ResetAllFilterParams", { id = "VRFW.technique_filter_options_clear", phase = "around",
    fn = function(nxt, kind, ...)
      if kind ~= TF.TENSION or TF.first == nil then
        return nxt(kind, ...)
      end
      local on = options_on()
      local r = table.pack(nxt(kind, ...))
      restore(on)
      return table.unpack(r, 1, r.n)
    end })

  VRFW.host.on("item_filter_menu", "OnInit", { id = "VRFW.technique_filter_values", phase = "before", fn = refresh })
  -- the tab list is copied from the tab table here (the window's layer setup)
  VRFW.host.on("item_filter_menu", "SetupFilterGroupInfoArray", { id = "VRFW.technique_filter_tab", phase = "before",
    fn = refresh })
  VRFW.host.on("item_filter_menu", "SetupFilterGroupInfoArray", { id = "VRFW.technique_filter_tab_entry",
    phase = "after", fn = tab_entries })

  VRFW.host.on("item_filter_menu", "SetTabIcon", { id = "VRFW.technique_filter_tab_icon", phase = "after", fn = function(r, a1, a2, a3)
    local tab = type(a3) == "number" and TF.tabs[a3 - TF.TAB_ICON_TYPE + 1] or nil
    if tab == nil or type(tab.icon) ~= "number" or type(tab.icon_off) ~= "number" then
      return
    end
    funcLuaMenuCommand(TF.SET_SPRITE, a1, TF.TAB_ICONS, tab.icon, TF.TAB_DUMMY_ON, 0, a2)
    funcLuaMenuCommand(TF.SET_SPRITE, a1, TF.TAB_ICONS, tab.icon_off, TF.TAB_DUMMY_OFF, 0, a2)
  end })

  VRFW.host.on("item_filter_menu", "UpdateItem", { id = "VRFW.technique_filter_rows", phase = "after", fn = function(r, a1, a2, a3, a4)
    if a3 ~= TF.TENSION or TF.first == nil or type(a4) ~= "number" or a4 < TF.first then
      return
    end
    local s = TF.labels[a4]
    if s ~= nil then
      funcLuaMenuCommand(TF.SET_TEXT, a1, TF.ROW_NAME, s, a2)
    end
  end })
end
