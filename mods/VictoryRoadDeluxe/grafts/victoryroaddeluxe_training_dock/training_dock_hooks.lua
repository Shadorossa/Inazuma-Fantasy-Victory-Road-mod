-- soccer_team_dock_menu: the «Training» row of the team command list opens the skill board in its training mode
-- (graft victoryroaddeluxe_skill_board, parts/training_mode.lua) on the selected dock.
local ROW = 6                          -- row index of "Entrenamiento" (after the 6 retail rows 0..5)
local TEXT = @crc:VictoryRoadDeluxe.TrainingTitleNoName@
local MENU = @crc:victoryroaddeluxe_skill_board_menu@
local LOADER_VERSION = @crc:CMND_VRFW_LOADER_VERSION@
local TEAM_DOCK = 0                    -- the board's dock type of a team dock
-- the text ids of the six retail rows of the team command list
local IDS = {3845375161, 150149707, 4260689898, 22372728, 2344649719, 3924033091}
-- Game commands whose names are not known, on the open sub window: (locator) -> true once it is placed; (row, locator):
-- its focused row.
local LIST_READY, LIST_FOCUS = 3444627471, 3647847018
-- Rows shown for "Entrenamiento".
local SHOW = {0, 1, 4}

local host = VRFW.host
local STEM = host.stem()   -- soccer_team_dock_menu: the stem folder of this hooks file

local function locals()
  return type(host) == "table" and host.locals(STEM) or nil
end

-- Maps a visible row (0-based) to the retail row.
local function retail_row(v)
  if type(v) ~= "number" or v < 0 then
    return v
  end
  if v < #SHOW then
    return SHOW[v + 1]
  end
  return ROW
end

-- retail row -> visible row (0 when the retail row is hidden)
local function visible_row(r)
  if r == ROW then
    return #SHOW
  end
  for i = 1, #SHOW do
    if SHOW[i] == r then
      return i - 1
    end
  end
  return 0
end

local function available()
  local api = VRFW.host.command(LOADER_VERSION)
  return type(api) == "number"            -- the loader's Lua bridge answers
end


-- Opens soccer_formation_menu_inc OpenSelectTeamMemberControlSubWindowCore with a 7th row.
local function open_core(a1, a2)
  local n5 = locals().n5
  local focus = a2 or 0
  local ok, count = funcLuaCommand(@crc:CMND_GET_TEAM_SET_INFO@, n5, 0, 0)
  local on = (ok ~= false and count ~= 0) and 1 or 0
  local enable = {on, on, on, on, on, on}
  local ret2 = funcLuaCommand(589837020, 1)
  ok, count = funcLuaCommand(@crc:CMND_GET_TEAM_SET_INFO@, n5, 0, 0, false, false, false, true)
  if ok == false or count == 0 or ret2 <= 0 then
    enable[5] = 0
  end
  local ids, shown, check = {}, {}, {}
  for i = 1, #SHOW do
    ids[i] = IDS[SHOW[i] + 1]
    shown[i] = enable[SHOW[i] + 1]
    check[i] = 0
  end
  if available() then
    ids[#ids + 1] = TEXT
    shown[#shown + 1] = on
    check[#check + 1] = 0
  end
  focus = visible_row(focus)
  if focus >= #ids then
    focus = 0
  end
  funcLuaCommand(2040257363, false)
  MENU_DEF.OpenSubWindow(a1, "", #ids, ids, (VRFW.list_rows.size_code(#ids, VRFW.list_rows.WINDOW_KIND.LIST_VIEW)), @crc:gtxt_command01@, shown, focus, false, false, VRFW.list_rows.WINDOW_KIND.LIST_VIEW, 0, {}, -1, {}, {}, 0, check)
  waitFalse(function()
    return funcLuaCommand(VRFW.commands.IS_OPENING_MENU_OBJECT, @crc:sub_window@)
  end)
  funcLuaCommand(VRFW.commands.SET_SUB_WINDOW_POSITION, 960, -267)
  waitTrue(function()
    return funcLuaCommand(LIST_READY, @crc:win05_11_sub_list_locator_15@)
  end)
  funcLuaCommand(LIST_FOCUS, focus, @crc:win05_11_sub_list_locator_15@)
end

-- Runs as l7 (resumed by Step) after the list closed.
local function training_coroutine()
  local L = locals()
  funcLuaMenuCommand(@crc:CMND_SET_INPUT_ENABLE_MENU_OBJECT@, @crc:soccer_team_dock_menu@, false)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, @crc:cmn05_01_cursor@, 0, false, @crc:soccer_team_dock_menu@)
  local K = VictoryRoadDeluxe.training_keys
  VRFW.param.replace(K.CHARA, 0)
  VRFW.param.replace(K.DOCK_NUMBER, L.n5)
  VRFW.param.replace(K.DOCK_TYPE, TEAM_DOCK)
  VRFW.param.replace(K.TRAINING, true)
  VRFW.logger.new("VictoryRoadDeluxe")("training: team dock -> skill board training mode", "dock", L.n5)
  funcLuaCommand(@crc:CMND_OPEN_MENU_OBJECT@, MENU)
  local opened = VRFW.menu_over.wait(MENU)
  if not opened then
    VRFW.logger.new("VictoryRoadDeluxe").warn("training: the skill board never came up over the team dock")
  end
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, @crc:cmn05_01_cursor@, 0, true, @crc:soccer_team_dock_menu@)
  funcLuaMenuCommand(@crc:CMND_SET_INPUT_ENABLE_MENU_OBJECT@, @crc:soccer_team_dock_menu@, true)
  UpdateFormationInfo()
  L.l7 = nil
  L.n12 = ROW
  L.l6 = coroutine.create(OpenSelectTeamMemberControlSubWindowSoccerTeamDock)
end

if type(host) == "table" and type(host.on) == "function" then
  -- the menu's own OpenSelectTeamMemberControlSubWindowSoccerTeamDock with the mod's core (the retail one is not called)
  host.on(STEM, "OpenSelectTeamMemberControlSubWindowSoccerTeamDock", {id = "VictoryRoadDeluxe.training_dock.open_list",
    phase = "around", fn = function(_, a1, a2)
      funcLuaMenuCommand(@crc:CMND_SET_INPUT_ENABLE_MENU_OBJECT@, @crc:soccer_team_dock_menu@, false)
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, @crc:cmn05_01_cursor@, 0, false, @crc:soccer_team_dock_menu@)
      open_core(a1, a2)
      waitTrue(function()
        return funcLuaCommand(@crc:CMND_IS_CLOSE_MENU_OBJECT@, @crc:sub_window@)
      end)
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, @crc:cmn05_01_cursor@, 0, true, @crc:soccer_team_dock_menu@)
      funcLuaMenuCommand(@crc:CMND_SET_INPUT_ENABLE_MENU_OBJECT@, @crc:soccer_team_dock_menu@, true)
      locals().l6 = nil
    end})
  -- The visible row is mapped back to the retail one.
  host.on(STEM, "CallbackCloseCondTeamCommandSubWinSoccerTeamDock", {id = "VictoryRoadDeluxe.training_dock.choose_row",
    phase = "around", fn = function(nxt, a1, ...)
      a1 = retail_row(a1)
      if a1 == ROW then
        local L = locals()
        L.l6 = nil
        L.n12 = ROW
        L.l7 = coroutine.create(training_coroutine)
        funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, @crc:sub_window@)
        return
      end
      return nxt(a1, ...)
    end})
end
