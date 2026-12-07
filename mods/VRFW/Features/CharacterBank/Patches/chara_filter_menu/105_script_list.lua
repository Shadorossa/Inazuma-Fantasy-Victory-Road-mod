-- chara_filter_window (VRFW base feature): the filter window a script's player list opens (VRFW.chara_filter_window):
-- the album's tabs, every row of the declared tab, and the result number from the opener's count command.
do
  local CFT = VRFW.chara_filter_tab
  local W = VRFW.chara_filter_window
  local OWNER = "VRFW.chara_filter_window"
  local LIST = VRFW.name_ids.win07_01_chara_filter_list
  local count_command = nil      -- the opener's count command; nil = a window the game opened
  local count_total = false      -- the next count is the whole list's (the window's «of» number)

  -- the opener's answer for `spec`, 0 when it gives no number
  local function count(spec)
    local n = VRFW.host.command(count_command, spec)
    return type(n) == "number" and n or 0
  end

  VRFW.host.wrap_once("OnInit", OWNER, function(previous, ...)
    local command = VRFW.param.take(W.COUNT_KEY)
    count_command = type(command) == "number" and command ~= 0 and command or nil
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
    if count_command ~= nil then
      count_command = nil
      VRFW.menu_event.emit(W.CLOSED)
    end
    return previous(...)
  end, { create = true })
end
