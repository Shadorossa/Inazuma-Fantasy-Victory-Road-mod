-- Player filter window: the rarity tab follows the rarities the game uses (docs/framework/effective-rarity.md).
-- A rarity used as another one has no row (the native loop leaves it out, scripts/card_types.lua). With fewer than
-- two rows there is nothing to filter by: the whole tab is left out and the rarity params stay «all». The params are
-- trimmed by VRFW.chara_filter_tab.listed_rarity_params (the bank screens trim what they receive the same way).
if VRFW.chara_filter_tab ~= nil then
  local CFT = VRFW.chara_filter_tab
  local RARITY_TAB_ICON = 3          -- tabIconType of the rarity tab
  local SET_LIST_TAB = VRFW.commands.LIST_TAB_SET   -- funcLuaMenuCommand(command, index, list): the list shows the tab at an index of the game's tab list

  local hidden_place = nil           -- the rarity tab's place in the game's tab list while it is left out
  local shortened = setmetatable({}, { __mode = "k" })   -- game tab table -> the table without the rarity tab

  local function without_rarity_tab(tabs)
    hidden_place = nil
    local now = CFT.rarity_tab()
    if type(tabs) ~= "table" or now == nil or not now.whole then
      return tabs
    end
    local place = nil
    for i = 1, #tabs do
      if type(tabs[i]) == "table" and tabs[i].tabIconType == RARITY_TAB_ICON then
        place = i
        break
      end
    end
    if place == nil then
      return tabs
    end
    local copy = shortened[tabs]
    if copy == nil then
      copy = {}
      for i = 1, #tabs do
        if i ~= place then copy[#copy + 1] = tabs[i] end
      end
      shortened[tabs] = copy
      VRFW.host.command(VRFW.commands.VRFW_LOG, "card_types", "chara_filter_menu", "rarity tab left out: one rarity in use (" .. #copy .. " tabs)")
    end
    hidden_place = place
    return copy
  end

  local get_tabs = _G.GetFilterGroupInfoArray
  if type(get_tabs) == "function" then
    _G.GetFilterGroupInfoArray = function(...)
      return without_rarity_tab(get_tabs(...))
    end
  end

  -- The list builds a tab by its place in the game's tab list: the places after the left-out tab are one further.
  -- Outside the hook of 105_script_list.lua: this file trims the tab list last, so its places are mapped back first.
  VRFW.host.hook_command(SET_LIST_TAB, function(nxt, command, index, ...)
    if hidden_place ~= nil and type(index) == "number" and index >= hidden_place - 1 then
      return nxt(command, index + 1, ...)
    end
    return nxt(command, index, ...)
  end, "VRFW.rarity_tab", { menu = true, priority = VRFW.host.OUTER })

  local after_receive = _G.OnAfterReceiveFilterParam
  if type(after_receive) == "function" then
    _G.OnAfterReceiveFilterParam = function(...)
      if type(CHARA_FILTER_MENU) == "table" and type(CHARA_FILTER_MENU.GetFilterParamArray) == "function" then
        CFT.listed_rarity_params(CHARA_FILTER_MENU.GetFilterParamArray())
      end
      return after_receive(...)
    end
  end

  if type(CHARA_FILTER_MENU) == "table" and type(CHARA_FILTER_MENU.SendFilterParam) == "function" then
    local send = CHARA_FILTER_MENU.SendFilterParam
    CHARA_FILTER_MENU.SendFilterParam = function(menu, params, ...)
      CFT.listed_rarity_params(params)
      return send(menu, params, ...)
    end
  end
end
