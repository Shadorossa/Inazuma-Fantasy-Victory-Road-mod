-- The Draft's options panel on the Campaign grid: the retail left / right sub window (sub_window_group) with a row per
-- option and a start button, run in a coroutine. Its rows are dressed by sub_window.lua in the sub window's own script.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_draft_options_panel = {
  SUB_WINDOW = @crc:sub_window@,
  OPEN = @crc:victoryroaddeluxe_battle_bay_panel_open@,   -- parameter: the panel is open (its row count)
  ENTER = @crc:victoryroaddeluxe_battle_bay_panel_enter@, -- parameter: Accept on a row (row + 1), written by the sub window
  CURSOR = @crc:cmn05_01_cursor@,
  -- the retail texts of the start button's two prompts
  START_PROMPTS = { 932232033, 2223530141 },
  OPEN_WAIT = 120, -- frames the sub window may take to open
  WAITING_EVERY = 300,
}

-- Calls function `name` of the open sub window's script with the arguments.
function VictoryRoadDeluxe.battle_bay_draft_panel_call(name, ...)
  return VRFW.host.command(VRFW.commands.CROSS_CALL, VictoryRoadDeluxe.battle_bay_draft_options_panel.SUB_WINDOW, name, ...)
end

-- Sets the bottom button's label of the open panel.
function VictoryRoadDeluxe.battle_bay_draft_panel_set_start(text)
  local P = VictoryRoadDeluxe.battle_bay_draft_options_panel
  VictoryRoadDeluxe.battle_bay_draft_panel_call("UpdateTextSubListItemLR", 0, text, text,
    funcLuaCommand(@crc:CMND_TEXT_GET@, P.START_PROMPTS[1]), funcLuaCommand(@crc:CMND_TEXT_GET@, P.START_PROMPTS[2]))
end

-- Shows or hides the grid menu's own cursor arrow (the panel is another menu).
function VictoryRoadDeluxe.battle_bay_draft_panel_cursor(on)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, VictoryRoadDeluxe.battle_bay_draft_options_panel.CURSOR, 0, on)
end

-- Runs the panel with spec.rows rows and a start button, in a coroutine; returns its result (-1 = back).
-- spec: state (.opt_result), rows, ids, move_cb / item_cb / done_cb (global names), refresh(row), start_text(), accept(row),
-- waiting(frames).
function VictoryRoadDeluxe.battle_bay_draft_panel_run(spec)
  local P = VictoryRoadDeluxe.battle_bay_draft_options_panel
  local state = spec.state
  state.opt_result = nil
  VRFW.param.clear(P.ENTER)
  VRFW.param.clear(P.OPEN)
  VRFW.param.set(P.OPEN, spec.rows, "plain")
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
  -- The sub window calls the three callbacks by their whole name: each dotted name becomes a key of the globals.
  MENU_DEF.SetSubWindowCallback_MoveSubIndex(VRFW.host.callback_name(spec.move_cb))
  MENU_DEF.SetSubwindowCallback_UpdateListItem(VRFW.host.callback_name(spec.item_cb))
  VictoryRoadDeluxe.battle_bay_draft_panel_cursor(false)
  local enabled = {}
  for row = 1, spec.rows do
    enabled[row] = 1
  end
  MENU_DEF.OpenSubWindow(VRFW.host.callback_name(spec.done_cb),"", spec.rows, spec.ids, 5, 0, enabled, 0, false, false, 3)
  local frames = 0
  while funcLuaCommand(@crc:CMND_IS_OPEN_MENU_OBJECT@, P.SUB_WINDOW, P.CURSOR) ~= true and frames < P.OPEN_WAIT do
    frames = frames + 1
    coroutine.yield()
  end
  for row = 0, spec.rows - 1 do
    spec.refresh(row)
  end
  VictoryRoadDeluxe.battle_bay_draft_panel_set_start(spec.start_text())
  VictoryRoadDeluxe.battle_bay_draft_panel_call("VictoryRoadDeluxe.battle_bay_draft_panel_dress", spec.rows)
  local waited = 0
  while state.opt_result == nil and funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, P.SUB_WINDOW) do
    VictoryRoadDeluxe.battle_bay_draft_panel_cursor(false)
    waited = waited + 1
    if spec.waiting ~= nil and waited % P.WAITING_EVERY == 0 then
      spec.waiting(waited)
    end
    if VRFW.param.has(P.ENTER) then
      local row = VRFW.param.get(P.ENTER)
      VRFW.param.clear(P.ENTER)
      if type(row) == "number" and row >= 1 then
        spec.accept(row - 1)
      end
    end
    coroutine.yield()
  end
  VictoryRoadDeluxe.battle_bay_draft_panel_cursor(true)
  VRFW.param.clear(P.OPEN)
  VRFW.param.clear(P.ENTER)
  MENU_DEF.SetSubWindowCallback_MoveSubIndex("OnMoveSubIndex")
  MENU_DEF.SetSubwindowCallback_UpdateListItem("OnSubWindowUpdateListItem")
  local result = state.opt_result
  state.opt_result = nil
  return result
end
