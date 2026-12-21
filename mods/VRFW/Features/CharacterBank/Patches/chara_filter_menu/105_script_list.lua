-- chara_filter_window (VRFW base feature): the filter window a script's player list opens (VRFW.chara_filter_window):
-- the album's tabs but those the opener leaves out (`hide_tabs`), every row of the declared tab, and the result number
-- from the opener's count command.
do
  local CFT = VRFW.chara_filter_tab
  local W = VRFW.chara_filter_window
  local OWNER = "VRFW.chara_filter_window"
  local LIST = VRFW.name_ids.win07_01_chara_filter_list
  local count_command = nil      -- the opener's count command; nil = a window the game opened
  local count_total = false      -- the next count is the whole list's (the window's «of» number)
  local hide_mask = 0            -- the opener's left-out tab icon types (bit t = type t); 0 = every tab
  local SET_LIST_TAB = VRFW.commands.LIST_TAB_SET   -- funcLuaMenuCommand(command, index, list): the list shows the tab at an index of the game's tab list
  local shown_of = setmetatable({}, { __mode = "k" })   -- game tab table -> { mask, tabs, native } for that mask
  local native_of = nil          -- the game list's index (0-based) of each tab the window shows; nil = none left out
  local left_out = 0             -- how many tabs of the game's list are left out

  local function hidden(tab)
    local t = type(tab) == "table" and tab.tabIconType or nil
    return type(t) == "number" and t >= 0 and math.floor(hide_mask / 2 ^ t) % 2 == 1
  end

  -- the game's tab list without the opener's left-out tabs (kept per list and mask: the tab bar asks it often)
  local function without_hidden(tabs)
    native_of, left_out = nil, 0
    if hide_mask == 0 or type(tabs) ~= "table" then return tabs end
    local kept = shown_of[tabs]
    if kept == nil or kept.mask ~= hide_mask then
      kept = { mask = hide_mask, tabs = {}, native = {} }
      for i = 1, #tabs do
        if not hidden(tabs[i]) then
          kept.tabs[#kept.tabs + 1] = tabs[i]
          kept.native[#kept.tabs - 1] = i - 1
        end
      end
      shown_of[tabs] = kept
      VRFW.host.command(VRFW.commands.VRFW_LOG, "chara_filter_window", "chara_filter_menu",
        string.format("%d of %d tabs shown (the opener leaves the others out)", #kept.tabs, #tabs))
    end
    if #kept.tabs == #tabs then return tabs end
    native_of, left_out = kept.native, #tabs - #kept.tabs
    return kept.tabs
  end

  local get_tabs = _G.GetFilterGroupInfoArray
  if type(get_tabs) == "function" then
    _G.GetFilterGroupInfoArray = function(...)
      return without_hidden(get_tabs(...))
    end
  end

  -- The list builds a tab by its place in the game's tab list: a shown tab's place is its place there; a tab added after
  -- the game's list (the declared tab) is as many places further as tabs are left out.
  local menu_command = _G.funcLuaMenuCommand
  if type(menu_command) == "function" then
    _G.funcLuaMenuCommand = function(command, ...)
      local index = ...
      if command == SET_LIST_TAB and native_of ~= nil and type(index) == "number" then
        local native = native_of[index] or (index + left_out)
        -- one line per tab change (an event, never per frame): which game tab the list is asked to show
        VRFW.host.command(VRFW.commands.VRFW_LOG, "chara_filter_window", "chara_filter_menu",
          string.format("list tab %d -> game tab %d (%d left out)", index, native, left_out))
        return VRFW.host.call_with_arg(menu_command, 2, native, command, ...)
      end
      return menu_command(command, ...)
    end
  end

  -- the opener's answer for `spec`, 0 when it gives no number
  local function count(spec)
    local n = VRFW.host.command(count_command, spec)
    return type(n) == "number" and n or 0
  end

  VRFW.host.wrap_once("OnInit", OWNER, function(previous, ...)
    local command = VRFW.param.take(W.COUNT_KEY)
    count_command = type(command) == "number" and command ~= 0 and command or nil
    local mask = VRFW.param.take(W.HIDE_KEY)
    hide_mask = (count_command ~= nil and type(mask) == "number" and mask > 0) and math.floor(mask) or 0
    if CFT ~= nil then
      CFT.script_list = count_command ~= nil
      VRFW.host.command(VRFW.commands.VRFW_CHARA_FILTER_TAB_ROWS, count_command ~= nil and 1 or 0)
    end
    local results = table.pack(previous(...))
    if count_command ~= nil and type(CHARA_FILTER_MENU) == "table" then
      CHARA_FILTER_MENU.ClearFilterParam(true)
    end
    return table.unpack(results, 1, results.n)
  end)

  VRFW.host.wrap_once("IsPlayersUniverseCharaFilter", OWNER, function(previous, ...)
    if count_command ~= nil then return true end
    return previous(...)
  end)

  VRFW.host.wrap_once("GetCharaCount", OWNER, function(previous, ...)
    if count_command == nil then return previous(...) end
    if count_total then
      count_total = false
      return count("")
    end
    return count(W.spec(CHARA_FILTER_MENU.GetFilterParamArray()))
  end)

  VRFW.host.wrap_once("OnOpenLayer", OWNER, function(previous, layer, ...)
    if count_command ~= nil and layer == LIST then count_total = true end
    local results = table.pack(previous(layer, ...))
    if count_command ~= nil and layer == LIST then VRFW.menu_event.emit(W.READY) end
    return table.unpack(results, 1, results.n)
  end)

  VRFW.host.wrap_once("FinalizeMenu", OWNER, function(previous, ...)
    hide_mask, native_of, left_out = 0, nil, 0
    if count_command ~= nil then
      count_command = nil
      VRFW.menu_event.emit(W.CLOSED)
    end
    return previous(...)
  end, { create = true })
end
