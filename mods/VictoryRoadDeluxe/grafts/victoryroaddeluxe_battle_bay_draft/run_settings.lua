-- The Campaign grid's settings (Ajustes): the 1 vs 1 settings window with three rows («Dificultad», «Música»,
-- «Comentarista»), opened by Y / V (the grid's CMD_FUNC3 function) or the top bar button. A team decided on the grid
-- (Campaign, Draft, Tournament, League) starts the run at once, without the game's difficulty window: the settings text of
-- the run is taken (Scripts/battle_bay_run_settings.lua) and its level, music and commentator play every match of the run
-- (run_match.lua). Appended right after common.lua: the innermost wrapper of the grid's decide.
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_run_settings = {
  MENU = @crc:enjoy_team_select_menu@,
  GRID = @crc:vs01_43_enjoy_team_select_emblem_icon@,
  WINDOW = @crc:victoryroaddeluxe_battle_bay_run_settings@ --[[the 3-row copy of win05_43 (Menus/battle_bay_run_settings.toml)]],
  ROWS = @crc:vs01_21_room_setting_button@,
  BUTTON = @crc:vs01_49_soccer_game_option_list_button@,
  BLACKBG = @crc:cmn02_01_blackbg@,
  HIDDEN_UNDER_LISTS = 2296367164 --[[the layer the retail settings hide while one of their lists is open]],
  SUB_WINDOW = @crc:sub_window@,
  GUIDE = @crc:mainmenu01_06_base_button_guide_right@,
  -- functions of the menu's input rows (enjoy_team_select_menu_setting)
  FN_OPEN = 756653130 --[[the grid's CMD_FUNC3]],
  FN_CLOSE = 147259571 --[[the settings rows' Back]],
  -- the rows: 0 difficulty, 1 music, 2 commentator (the window copy holds three; the layer's fourth instance stays hidden)
  ROW_DIFFICULTY = 0, ROW_MUSIC = 1, ROW_COMMENTATOR = 2, ROW_COUNT = 3,
  ROW_TRACES = { 3035072717, 770627959, 1525279201 } --[[the window's attach rows of rows 0-2 (win05_43)]],
  ROW_ATLAS = 4231227197, ICON_MESH = 162950643, TITLE_MESH = 1065353421, HIDDEN_ICON_MESH = 4171977300,
  ROW_SPRITES = { [0] = { title = 895231887 }, [1] = { icon = 261636109, title = 1814078644 }, [2] = { icon = 3650338596, title = 3486411817 } },
  TEXT_ON = @crc:_text_list01_on@, TEXT_OFF = @crc:_text_list01_off@,
  TEXT_SHOWN = 4203144987 --[[the rows' text param the retail settings set off at setup]],
  CURSOR = @crc:cursor@, FOCUS_ANIME = @crc:Focus@, FOCUS_STYLE = @crc:button@,
  BUTTON_TEXTS = { [931545948] = 2194252467, [3705682548] = 2194252467, [35543929] = 838342969, [2547086891] = 1467851134 } --[[node -> text id of the top bar button (retail «Ajustes» and its key)]],
  -- draw priorities of the retail settings
  PRIORITY_ROWS = 841, PRIORITY_BUTTON = 845, PRIORITY_DIM = 839, PRIORITY_DIM_LIST = 842,
  ROW_PRIORITY = 2628464193 --[[(layer, instance, priority): a row's draw priority]],
  -- the window and its lists: the retail places, 52 px lower (the window is 104 px shorter, centred)
  WINDOW_X = 960, WINDOW_Y = -194,
  LIST_PLACE = 63483614 --[[(x, y): the open sub window's place]], LIST_READY = 3444627471 --[[(locator) -> true once placed]],
  LIST_FOCUS = 3647847018 --[[(row, locator): the open sub window's focused row]],
  LIST_ROW_TEXT = 2315959435 --[[(row, text): a sub window row's text]], LIST_CHECK = 628044124 --[[(row, on): a row's check mark]],
  LIST_CHECK_ROW = 3497892782 --[[(locator, row, sub window) -> the row's check index]],
  WINDOWS = {
    difficulty = { size = nil, kind = 12, title = 895231887, x = 1282, y = -373, locator = 118161610, checks = 224873246 },
    list = { size = 9, kind = 15, x = 1189, y = -217, locator = 3620912440, checks = 3307470771 },
  },
  -- the game's option lists (GetSoccerGameOptionBgmList / ...CommentatorList of the 1 vs 1 settings)
  OPTION_LIST = 1728212244, OPTION_LIST_LAYER = @crc:vs01_41_enjoy_team_select_background@, LIST_MUSIC = 0, LIST_COMMENTATOR = 2,
  BGM_PARAM = 3719107796 --[[(0, BGM id) -> ok, its name param]], BGM_NAME = 3936989877 --[[(name param) -> the BGM's name]],
  BGM_DEFAULT_NAME = 240662384 --[[the name param of «the stadium's music»]],
  COMMENTATOR_PARTS = 4140810648 --[[(0 / 1 / 2, id) -> the commentator's people]], PERSON_NAME = 523676951,
  COMMENTATOR_RANDOM_TEXT = 1901043752,
  MUSIC_RANDOM_TEXT = "VictoryRoadDeluxe.battle_bay_run_music_random",
  CLOSE_SOUND = 202039849, SE_REFUSED = @crc:sy0003@,
  SETTINGS = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_RUN_SETTINGS@,
  SETTINGS_SET = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_RUN_SETTINGS_SET@,
  TAKE = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_RUN_SETTINGS_TAKE@,
  BIND = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_RUN_SETTINGS_CAMPAIGN_BIND@,
  START = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_CAMPAIGN_START@,
  START_RETRY_FRAMES = 30, -- frames the start is asked again while the scripts are busy
  DECIDE_HOLD_FRAMES = 120, -- frames at 60 fps a started run ignores decides
  open = false,
  lists = nil, -- the option lists, read once per menu
  co = nil, -- the open list's coroutine
  pending = nil, hold = nil,
  text = nil, -- the settings text of the run started last (the Tournament / League start keeps it)
}

function VictoryRoadDeluxe.battle_bay_run_settings_log(...)
  VictoryRoadDeluxe.battle_bay_logger(VictoryRoadDeluxe.battle_bay_run_settings, "VictoryRoadDeluxe.battle_bay_run_settings")(...)
end

-- The game's option lists: { music = BGM ids, commentator = commentator ids }.
function VictoryRoadDeluxe.battle_bay_run_settings_lists()
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  if S.lists == nil then
    local function list(kind)
      local ok, ids = funcLuaCommand(S.OPTION_LIST, S.MENU, S.OPTION_LIST_LAYER, kind, 0, true)
      return (ok == true and type(ids) == "table") and ids or {}
    end
    S.lists = { music = list(S.LIST_MUSIC), commentator = list(S.LIST_COMMENTATOR) }
  end
  return S.lists
end

-- The picks of the save slot: { music = { kind, id }, commentator = { kind, id } }.
function VictoryRoadDeluxe.battle_bay_run_settings_picks()
  local ok, music_kind, music_id, commentator_kind, commentator_id = VRFW.host.try_command(VictoryRoadDeluxe.battle_bay_run_settings.SETTINGS)
  if not ok or type(music_kind) ~= "string" then
    error("the picks were not answered (" .. tostring(music_kind) .. ")")
  end
  return { music = { kind = music_kind, id = music_id }, commentator = { kind = commentator_kind, id = commentator_id } }
end

-- The name of BGM `id`.
function VictoryRoadDeluxe.battle_bay_run_settings_bgm_name(id)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  local ok, param = funcLuaCommand(S.BGM_PARAM, 0, id)
  return funcLuaCommand(S.BGM_NAME, (ok == true and param ~= 0) and param or S.BGM_DEFAULT_NAME)
end

-- The name of commentator `id` (one person or a pair), as the 1 vs 1 settings write it.
function VictoryRoadDeluxe.battle_bay_run_settings_commentator_name(id)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  local ok, first, second = funcLuaCommand(S.COMMENTATOR_PARTS, 0, id)
  if not ok then
    return ""
  end
  if first ~= 0 and second ~= 0 then
    local okp, p1, p2 = funcLuaCommand(S.COMMENTATOR_PARTS, 2, id)
    local n1, n2 = 0, 0
    if okp == true then
      local ok1, v1 = funcLuaCommand(S.COMMENTATOR_PARTS, 1, p1)
      local ok2, v2 = funcLuaCommand(S.COMMENTATOR_PARTS, 1, p2)
      n1, n2 = ok1 == true and v1 or 0, ok2 == true and v2 or 0
    end
    return funcLuaCommand(S.PERSON_NAME, first, n1) .. " & " .. funcLuaCommand(S.PERSON_NAME, second, n2)
  end
  return funcLuaCommand(S.PERSON_NAME, first ~= 0 and first or second)
end

-- The text of row `row`.
function VictoryRoadDeluxe.battle_bay_run_settings_row_text(row)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  if row == S.ROW_DIFFICULTY then
    return VictoryRoadDeluxe.battle_bay_difficulty_text("run")
  end
  local picks = VictoryRoadDeluxe.battle_bay_run_settings_picks()
  if row == S.ROW_MUSIC then
    if picks.music.kind == "random" then
      return VRFW.host.text(S.MUSIC_RANDOM_TEXT)
    end
    return VictoryRoadDeluxe.battle_bay_run_settings_bgm_name(picks.music.kind == "track" and picks.music.id or 0)
  end
  if picks.commentator.kind == "person" then
    return VictoryRoadDeluxe.battle_bay_run_settings_commentator_name(picks.commentator.id)
  end
  return VRFW.host.text(S.COMMENTATOR_RANDOM_TEXT)
end

-- Writes row `row`'s text on both text layers.
function VictoryRoadDeluxe.battle_bay_run_settings_draw_text(row)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  local text = VictoryRoadDeluxe.battle_bay_run_settings_row_text(row)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, S.ROWS, S.TEXT_ON, text, row)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, S.ROWS, S.TEXT_OFF, text, row)
end

-- Dresses row instance `row` (title, icon, text, priority); the instance past the three rows is hidden.
function VictoryRoadDeluxe.battle_bay_run_settings_draw_row(row)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  if row >= S.ROW_COUNT then
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, S.ROWS, row, false)
    funcLuaMenuCommand(@crc:CMND_END_BLY_DETAIL_TITLE@ --[[click zone]], S.ROWS, row, false)
    return
  end
  local sprites = S.ROW_SPRITES[row]
  if sprites.icon ~= nil then
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, S.ROWS, S.ROW_ATLAS, sprites.icon, S.ICON_MESH, 0, row)
  else
    funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, S.ROWS, S.HIDDEN_ICON_MESH, false, row)
  end
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, S.ROWS, S.ROW_ATLAS, sprites.title, S.TITLE_MESH, 0, row)
  funcLuaMenuCommand(S.ROW_PRIORITY, S.ROWS, row, S.PRIORITY_ROWS)
  funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, S.ROWS, row, S.FOCUS_ANIME, row == 0 and 0 or 2, S.FOCUS_STYLE)
  VictoryRoadDeluxe.battle_bay_run_settings_draw_text(row)
end

-- The cursor traces of `from` off and of `to` on, the control focus moved with them (retail MoveFocusToNextLayer).
function VictoryRoadDeluxe.battle_bay_run_settings_move_focus(from, to)
  funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, from, false)
  funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, to, true)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  for _, e in ipairs({ { from, false }, { to, true } }) do
    for i = 0, (funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, e[1]) or 0) - 1 do
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, e[1], i, S.CURSOR, e[2])
    end
  end
end

-- The grid's tiles and the top bar button take clicks or not.
function VictoryRoadDeluxe.battle_bay_run_settings_clicks(on)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  for i = 0, (funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, S.GRID) or 0) - 1 do
    funcLuaMenuCommand(@crc:CMND_END_BLY_DETAIL_TITLE@ --[[click zone]], S.GRID, i, on)
  end
  funcLuaMenuCommand(@crc:CMND_END_BLY_DETAIL_TITLE@ --[[click zone]], S.BUTTON, 0, on)
end

-- Whether the window may open now: no Draft, squad viewer, run start or open window.
function VictoryRoadDeluxe.battle_bay_run_settings_free()
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  local roster = VictoryRoadDeluxe.battle_bay_roster
  return not S.open and S.pending == nil and VictoryRoadDeluxe.battle_bay_draft.mode == nil and (roster == nil or roster.state == nil)
end

-- Opens the window over the grid.
function VictoryRoadDeluxe.battle_bay_run_settings_open()
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  if not VictoryRoadDeluxe.battle_bay_run_settings_free() then
    return false
  end
  S.open = true
  funcLuaMenuCommand(@crc:CMND_OPEN_LAYER@, S.WINDOW)
  funcLuaMenuCommand(@crc:CMND_OPEN_LAYER_ARRAY@, S.ROWS)
  funcLuaMenuCommand(@crc:CMND_OPEN_LAYER@, S.BLACKBG)
  VictoryRoadDeluxe.battle_bay_run_settings_move_focus(S.GRID, S.ROWS)
  VictoryRoadDeluxe.battle_bay_run_settings_clicks(false)
  pcall(UpdateButtonGuide, S.MENU, S.GUIDE, false)
  VictoryRoadDeluxe.battle_bay_run_settings_log("settings window opened")
  return true
end

-- Closes the window; the focus goes back to the grid.
function VictoryRoadDeluxe.battle_bay_run_settings_close()
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  if not S.open or S.co ~= nil then
    return
  end
  S.open = false
  VictoryRoadDeluxe.battle_bay_run_settings_move_focus(S.ROWS, S.GRID)
  funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER@, S.WINDOW)
  funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER_ARRAY@, S.ROWS)
  funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER@, S.BLACKBG)
  local cur = VRFW.focus.get(S.GRID) or 0
  funcLuaMenuCommand(@crc:CMND_LAYER_SET_FOCUS@, S.GRID, cur, true)
  funcLuaMenuCommand(@crc:CMND_SET_CURSOR_LOCATOR@, S.GRID, S.CURSOR, cur, funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, S.GRID) or 0)
  VictoryRoadDeluxe.battle_bay_run_settings_clicks(true)
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, S.CLOSE_SOUND)
  pcall(UpdateButtonGuide, S.MENU, S.GUIDE, false)
  VictoryRoadDeluxe.battle_bay_run_settings_log("settings window closed")
end

-- The rows give way to an open list (or take the focus back from it).
function VictoryRoadDeluxe.battle_bay_run_settings_list_shown(shown)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, S.ROWS, not shown)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, S.HIDDEN_UNDER_LISTS, 0, not shown)
  funcLuaMenuCommand(@crc:CMND_SET_DRAW_PRIORITY@, S.BLACKBG, 0, shown and S.PRIORITY_DIM_LIST or S.PRIORITY_DIM, false)
end

-- The open list's check mark on row `index` (of the window's checks layer).
function VictoryRoadDeluxe.battle_bay_run_settings_check(checks, index)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  for i = 0, (funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, checks, S.SUB_WINDOW) or 0) - 1 do
    funcLuaCommand(S.LIST_CHECK, i, false)
  end
  funcLuaCommand(S.LIST_CHECK, index, true)
end

-- The list window of row `row`: { rows = values (1-based), texts = row texts or nil, ids = the window's text ids,
-- focus = the picked row (0-based), window = its kind in WINDOWS, title }.
function VictoryRoadDeluxe.battle_bay_run_settings_list_of(row)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  if row == S.ROW_DIFFICULTY then
    local count, ids, size, focus = VictoryRoadDeluxe.battle_bay_difficulty_window("run")
    return { count = count, ids = ids, size = size, focus = focus, window = S.WINDOWS.difficulty, title = S.WINDOWS.difficulty.title }
  end
  local picks = VictoryRoadDeluxe.battle_bay_run_settings_picks()
  local lists = VictoryRoadDeluxe.battle_bay_run_settings_lists()
  local rows, texts, focus = {}, {}, 0
  if row == S.ROW_MUSIC then
    rows[1] = { kind = "default", id = 0 }
    texts[1] = VictoryRoadDeluxe.battle_bay_run_settings_bgm_name(0)
    rows[2] = { kind = "random", id = 0 }
    texts[2] = VRFW.host.text(S.MUSIC_RANDOM_TEXT)
    for _, id in ipairs(lists.music) do
      rows[#rows + 1] = { kind = "track", id = id }
      texts[#texts + 1] = VictoryRoadDeluxe.battle_bay_run_settings_bgm_name(id)
    end
  else
    rows[1] = { kind = "random", id = 0 }
    texts[1] = VRFW.host.text(S.COMMENTATOR_RANDOM_TEXT)
    for _, id in ipairs(lists.commentator) do
      rows[#rows + 1] = { kind = "person", id = id }
      texts[#texts + 1] = VictoryRoadDeluxe.battle_bay_run_settings_commentator_name(id)
    end
  end
  local pick = row == S.ROW_MUSIC and picks.music or picks.commentator
  for i, value in ipairs(rows) do
    if value.kind == pick.kind and (value.id == pick.id or value.kind ~= "track" and value.kind ~= "person") then
      focus = i - 1
    end
  end
  local ids = {}
  for i, value in ipairs(rows) do
    ids[i] = value.id ~= 0 and value.id or S.COMMENTATOR_RANDOM_TEXT
  end
  return { count = #rows, ids = ids, size = S.WINDOWS.list.size, focus = focus, rows = rows, texts = texts,
    window = S.WINDOWS.list, title = S.ROW_SPRITES[row].title }
end

-- The list callback of the open window (MENU_DEF.OpenSubWindow): index -1 when it closed, else the row picked.
function VictoryRoadDeluxe.battle_bay_run_settings_list_done(index)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  local list = S.list
  if list == nil then
    return
  end
  if index == -1 then
    S.list = nil
    VictoryRoadDeluxe.battle_bay_run_settings_list_shown(false)
    funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, S.SUB_WINDOW)
    VictoryRoadDeluxe.battle_bay_run_settings_draw_text(list.row)
    return
  end
  if list.row == S.ROW_DIFFICULTY then
    VictoryRoadDeluxe.battle_bay_run_settings_check(list.window.checks, index)
    VictoryRoadDeluxe.battle_bay_difficulty_keep(index, "run")
    return
  end
  local value = list.rows[index + 1]
  if value == nil then
    return
  end
  VictoryRoadDeluxe.battle_bay_run_settings_check(list.window.checks, funcLuaMenuCommand(S.LIST_CHECK_ROW, list.window.locator, index, S.SUB_WINDOW))
  local ok, kept = VRFW.host.try_command(S.SETTINGS_SET, list.row == S.ROW_MUSIC and "music" or "commentator", value.kind, value.id)
  if not ok or kept ~= true then
    VictoryRoadDeluxe.battle_bay_run_settings_log("pick not kept (" .. tostring(kept) .. ")")
  end
end

-- Opens the list window of row `row` (a coroutine: the window is placed once the game opened it).
function VictoryRoadDeluxe.battle_bay_run_settings_list(row)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  local list = VictoryRoadDeluxe.battle_bay_run_settings_list_of(row)
  list.row = row
  S.list = list
  VictoryRoadDeluxe.battle_bay_run_settings_list_shown(true)
  local W = list.window
  MENU_DEF.OpenSubWindow(VRFW.host.callback_name("VictoryRoadDeluxe.battle_bay_run_settings_list_done"), "", list.count, list.ids,
    list.size, list.title, {}, list.focus, false, false, W.kind, 0, {}, list.focus)
  if list.texts ~= nil then
    for i, text in ipairs(list.texts) do
      funcLuaCommand(S.LIST_ROW_TEXT, i - 1, text)
    end
  end
  while funcLuaMenuCommand(@crc:CMND_IS_OPEN_LAYER@, W.locator, 0, S.SUB_WINDOW) ~= true do
    coroutine.yield()
  end
  funcLuaCommand(S.LIST_PLACE, W.x, W.y)
  while funcLuaCommand(S.LIST_READY, W.locator) ~= true do
    coroutine.yield()
  end
  funcLuaCommand(S.LIST_FOCUS, list.focus, W.locator)
end

-- A row decided: its list window opens.
function VictoryRoadDeluxe.battle_bay_run_settings_decide(row)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  if S.co ~= nil or S.list ~= nil or row >= S.ROW_COUNT then
    return
  end
  S.co = coroutine.create(VictoryRoadDeluxe.battle_bay_run_settings_list)
  VictoryRoadDeluxe.battle_bay_run_settings_resume(row)
end

-- Runs the open list's coroutine one step.
function VictoryRoadDeluxe.battle_bay_run_settings_resume(...)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  local ok, err = coroutine.resume(S.co, ...)
  if not ok then
    VictoryRoadDeluxe.battle_bay_run_settings_log("list error", tostring(err))
  end
  if not ok or coroutine.status(S.co) == "dead" then
    S.co = nil
  end
end

-- The run's settings text, taken when its start is asked.
function VictoryRoadDeluxe.battle_bay_run_settings_take()
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  local L = VictoryRoadDeluxe.battle_bay_difficulty_levels("run")
  local lists = VictoryRoadDeluxe.battle_bay_run_settings_lists()
  local ok, text = VRFW.host.try_command(S.TAKE, L.names[L.index + 1], table.concat(lists.music, ","), table.concat(lists.commentator, ","))
  if not ok or type(text) ~= "string" then
    error("the settings text was not taken (" .. tostring(text) .. ")")
  end
  return text
end

-- The start asked once more (the scripts may be busy); a start that cannot happen is refused with its sound.
function VictoryRoadDeluxe.battle_bay_run_settings_start_step()
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  local p = S.pending
  local ok, done = VRFW.host.try_command(S.START)
  if ok and done == true then
    S.pending = nil
    S.hold = VRFW.key_repeat.wait(S.DECIDE_HOLD_FRAMES)
    S.hold:start()
    VictoryRoadDeluxe.battle_bay_run_match_campaign()
    VictoryRoadDeluxe.battle_bay_run_settings_log("run started with the grid's settings")
  elseif ok and done == nil and p.tries > 0 then
    p.tries = p.tries - 1
  else
    S.pending = nil
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, S.SE_REFUSED)
    VictoryRoadDeluxe.battle_bay_run_settings_log("the run did not start (" .. tostring(done) .. ")")
  end
end

-- A team decided on the grid: the run's settings are taken (and bound to the Campaign it makes) and the start follows.
function VictoryRoadDeluxe.battle_bay_run_settings_decided(tile)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  S.text = VictoryRoadDeluxe.battle_bay_run_settings_take()
  local tournament = VictoryRoadDeluxe.battle_bay_tournament_last_info
  if not (type(tournament) == "table" and tournament.armed) then
    local ok, bound = VRFW.host.try_command(S.BIND, S.text)
    if not ok or bound ~= true then
      VictoryRoadDeluxe.battle_bay_run_settings_log("settings not bound to the Campaign (" .. tostring(bound) .. ")")
    end
  end
  S.pending = { tries = S.START_RETRY_FRAMES }
  VictoryRoadDeluxe.battle_bay_run_settings_log("team decided (tile " .. tostring(tile) .. "): the run starts with " .. S.text)
end

-- The top bar button's texts and priority.
function VictoryRoadDeluxe.battle_bay_run_settings_draw_button(i)
  local S = VictoryRoadDeluxe.battle_bay_run_settings
  funcLuaMenuCommand(@crc:CMND_SET_DRAW_PRIORITY@, S.BUTTON, i, S.PRIORITY_BUTTON, true)
  for node, text_id in pairs(S.BUTTON_TEXTS) do
    funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, S.BUTTON, node, VRFW.host.text(text_id), i)
  end
  funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, S.BUTTON, i, S.FOCUS_ANIME, 2, S.FOCUS_STYLE)
  -- The layer opens with its cursor trace on and never takes the pad focus (FUNC3 or a click opens it), so the
  -- trace goes off here: else the menu cursor parks on the button whatever holds the focus.
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, S.BUTTON, i, S.CURSOR, false)
end

-- Shows or hides the top bar button (hidden while the Draft or the squad viewer is up).
function VictoryRoadDeluxe.battle_bay_run_settings_button(on)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, VictoryRoadDeluxe.battle_bay_run_settings.BUTTON, 0, on)
end

if VRFW.footer_prompts ~= nil then
  VRFW.footer_prompts.add({
    name = "VictoryRoadDeluxe.battle_bay_run_settings",
    menu = "enjoy_team_select_menu_campaign",
    text = VictoryRoadDeluxe.battle_bay_run_settings.BUTTON_TEXTS[931545948],
    icon = VRFW.menu_keys.GLYPH_FUNC3,
    command = @crc:CMD_FUNC3@,
    order = 90,
    mouse = false,   -- the mouse clicks the button on the top bar itself
    when = function()
      local roster = VictoryRoadDeluxe.battle_bay_roster
      return VictoryRoadDeluxe.battle_bay_run_settings_free() and (roster == nil or roster.guide_on == true)
    end,
  })
  -- The mouse row of the team pick drops the game's Accept too: a click on a crest picks it. In mouse mode the row's
  -- buttons are wider and the right-aligned row grew over the screen's own line (docs/framework/footer-prompts.md §6.5).
  VRFW.footer_prompts.mouse_skip({
    name = "VictoryRoadDeluxe.battle_bay_team_pick_accept",
    menu = "enjoy_team_select_menu_campaign",
    icon = VRFW.menu_keys.GLYPH_ENTER,
  })
end

do
  -- The game reads the difficulty of the run it starts: the AI index of the grid's level.
  Wrap("VictoryRoadDeluxe.battle_bay_draft_run_settings", "GetSelectDifficultyIdx", { around = function(getter, ...)
    local ok, L = pcall(VictoryRoadDeluxe.battle_bay_difficulty_levels, "run")
    if not ok or L.game < 0 then
      VictoryRoadDeluxe.battle_bay_run_settings_log("run difficulty: the game's (" .. tostring(ok and "no game index" or L) .. ")")
      return getter(...)
    end
    return L.game
  end })

  -- A team decided on the grid starts the run (no difficulty window); the settings rows open their lists; the top bar
  -- button opens the window.
  Wrap("VictoryRoadDeluxe.battle_bay_draft_run_settings", "OnDecideFocus", { around = function(decide, a1, a2, ...)
    local S = VictoryRoadDeluxe.battle_bay_run_settings
    if a1 == S.GRID then
      if S.pending ~= nil or S.open or (S.hold ~= nil and not S.hold:over()) then
        return
      end
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_run_settings_decided, a2)
      if not ok then
        S.pending = nil
        funcLuaCommand(@crc:CMND_SND_PLAY_SE@, S.SE_REFUSED)
        VictoryRoadDeluxe.battle_bay_run_settings_log("the run did not start: " .. tostring(err))
      end
      return
    end
    if a1 == S.ROWS then
      if S.open and type(a2) == "number" then
        local ok, err = pcall(VictoryRoadDeluxe.battle_bay_run_settings_decide, a2)
        if not ok then
          VictoryRoadDeluxe.battle_bay_run_settings_log("row error", tostring(err))
        end
      end
      return
    end
    if a1 == S.BUTTON then
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_run_settings_open)
      if not ok then
        VictoryRoadDeluxe.battle_bay_run_settings_log("open error", tostring(err))
      end
      return
    end
    return decide(a1, a2, ...)
  end })

  -- Y / V opens the window, Back on its rows closes it.
  Wrap("VictoryRoadDeluxe.battle_bay_draft_run_settings", "OnFunction", { around = function(fn, a1, a2, ...)
    local S = VictoryRoadDeluxe.battle_bay_run_settings
    if a1 == S.FN_OPEN or a1 == S.FN_CLOSE then
      local ok, err = pcall(a1 == S.FN_OPEN and VictoryRoadDeluxe.battle_bay_run_settings_open or VictoryRoadDeluxe.battle_bay_run_settings_close)
      if not ok then
        VictoryRoadDeluxe.battle_bay_run_settings_log("window error", tostring(err))
      end
      return 1
    end
    return fn(a1, a2, ...)
  end })

  -- The window copy, its rows and the top bar button are dressed as they open.
  Wrap("VictoryRoadDeluxe.battle_bay_draft_run_settings", "OnOpenLayer", { around = function(open, a1, a2, ...)
    local r = table.pack(open(a1, a2, ...))
    local S = VictoryRoadDeluxe.battle_bay_run_settings
    if type(a2) == "number" and (a1 == S.WINDOW or a1 == S.ROWS or a1 == S.BUTTON) then
      local ok, err = pcall(function()
        if a1 == S.WINDOW then
          funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, S.WINDOW, S.WINDOW_X, S.WINDOW_Y, 0, a2)
          funcLuaMenuCommand(VRFW.commands.ATTACH_CLEAR, S.WINDOW, a2, false)
          for _, trace in ipairs(S.ROW_TRACES) do
            funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, S.WINDOW, a2, trace, true)
          end
        elseif a1 == S.ROWS then
          VictoryRoadDeluxe.battle_bay_run_settings_draw_row(a2)
          if a2 == 0 then
            funcLuaMenuCommand(VRFW.commands.FOCUS_COUNT, S.ROWS, S.ROW_COUNT)
            funcLuaMenuCommand(@crc:CMND_LAYER_SET_FOCUS@, S.ROWS, 0, true)
            funcLuaMenuCommand(@crc:CMND_SET_CURSOR_LOCATOR@, S.ROWS, S.CURSOR, 0, S.ROW_COUNT)
          end
        else
          VictoryRoadDeluxe.battle_bay_run_settings_draw_button(a2)
        end
      end)
      if not ok then
        VictoryRoadDeluxe.battle_bay_run_settings_log("layer open error", tostring(err))
      end
    end
    return table.unpack(r, 1, r.n)
  end })

  -- frame-calls: the start only while one is asked (at most START_RETRY_FRAMES tries), the list's coroutine only while a
  -- list opens; idle frames call nothing
  Wrap("VictoryRoadDeluxe.battle_bay_draft_run_settings", "Step", { around = function(step, ...)
    local r = table.pack(step(...))
    local S = VictoryRoadDeluxe.battle_bay_run_settings
    if S.pending ~= nil then
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_run_settings_start_step)
      if not ok then
        S.pending = nil
        VictoryRoadDeluxe.battle_bay_run_settings_log("start error", tostring(err))
      end
    end
    if S.co ~= nil then
      VictoryRoadDeluxe.battle_bay_run_settings_resume()
    end
    return table.unpack(r, 1, r.n)
  end })
end
