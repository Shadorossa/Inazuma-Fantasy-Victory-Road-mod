do
  local SEASON_TAB_ICON = 7
  local SEASON_TYPE = 12      -- list item type of the season category
  local ALL_TYPE = 9          -- list item type of the "all of a category" params

  local trimmed = setmetatable({}, { __mode = "k" })   -- game tab table -> the table the window gets
  local trimmed_tabs = setmetatable({}, { __mode = "k" })   -- game tab table -> how many declared tabs its table has (a window lists more or fewer)

  -- the tabs mods declare in the season slot (VRFW.chara_filter_tab), {} = none; `added` = for a list without that slot
  local function mod_tabs(added)
    return VRFW.chara_filter_tab ~= nil and VRFW.chara_filter_tab.entries(added) or {}
  end

  local function without_season(tabs)
    if type(tabs) ~= "table" then
      return tabs
    end
    local last = tabs[#tabs]
    if type(last) ~= "table" then
      return tabs
    end
    local season = last.tabIconType == SEASON_TAB_ICON
    -- a list without the season slot (the album's) gets the tabs after its last one when the framework extended it
    local entries = mod_tabs(not season)
    if not season and #entries == 0 then
      return tabs
    end
    local copy = trimmed[tabs]
    if copy == nil or trimmed_tabs[tabs] ~= #entries then
      copy = {}
      for i = 1, #tabs do
        copy[i] = tabs[i]
      end
      if season then
        copy[#tabs] = nil
      end
      if #entries > 0 then
        for _, entry in ipairs(entries) do copy[#copy + 1] = entry end
        VRFW.host.command(VRFW.commands.VRFW_LOG, "no_season", "chara_filter_menu", #entries .. " declared tab(s) in the season slot (" .. #copy .. " tabs)")
      else
        VRFW.host.command(VRFW.commands.VRFW_LOG, "no_season", "chara_filter_menu", "season tab left out (" .. #copy .. " tabs)")
      end
      trimmed[tabs] = copy
      trimmed_tabs[tabs] = #entries
    end
    return copy
  end

  local function season_all(params)
    if type(params) ~= "table" or #mod_tabs() > 0 then
      return
    end
    local has_all = false
    for i = #params, 1, -1 do
      local p = params[i]
      if type(p) == "table" then
        if p.listItemType == SEASON_TYPE then
          table.remove(params, i)
        elseif p.listItemType == ALL_TYPE and p.value == SEASON_TYPE and p.option == 0 then
          has_all = true
        end
      end
    end
    if not has_all then
      table.insert(params, { listItemType = ALL_TYPE, value = SEASON_TYPE, option = 0 })
    end
  end

  local get_tabs = _G.GetFilterGroupInfoArray
  if type(get_tabs) == "function" then
    _G.GetFilterGroupInfoArray = function(...)
      return without_season(get_tabs(...))
    end
  end

  local after_receive = _G.OnAfterReceiveFilterParam
  if type(after_receive) == "function" then
    _G.OnAfterReceiveFilterParam = function(...)
      if type(CHARA_FILTER_MENU) == "table" and type(CHARA_FILTER_MENU.GetFilterParamArray) == "function" then
        season_all(CHARA_FILTER_MENU.GetFilterParamArray())
      end
      return after_receive(...)
    end
  end

  if type(CHARA_FILTER_MENU) == "table" and type(CHARA_FILTER_MENU.SendFilterParam) == "function" then
    local send = CHARA_FILTER_MENU.SendFilterParam
    CHARA_FILTER_MENU.SendFilterParam = function(menu, params, ...)
      season_all(params)
      return send(menu, params, ...)
    end
  end
end
