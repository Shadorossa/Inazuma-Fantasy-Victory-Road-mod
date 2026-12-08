-- The Draft's start panel: the options panel (VictoryRoadDeluxe.battle_bay_draft_panel_run, panel.lua) whose rows are the
-- pool filters, «Random special moves» (the drafted players play drawn special moves) and «Chaos mode» (drawn from every
-- kind whatever the position; it holds the random moves row on).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_draft_filters = {
  CMD = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_FILTERS@,
  ROWS = { "scouts", "gender", "random_moves", "chaos" },
  KEY = { scouts = @crc:VictoryRoadDeluxe.battle_bay_draft_filter_scouts@, gender = @crc:VictoryRoadDeluxe.battle_bay_draft_filter_gender@,
    random_moves = @crc:VictoryRoadDeluxe.battle_bay_draft_filter_random_moves@, chaos = @crc:VictoryRoadDeluxe.battle_bay_draft_filter_chaos@ },
  VALUE = {}, ok = false, count = 0,
}

function VictoryRoadDeluxe.battle_bay_draft_filter_text(key)
  return VRFW.host.text(key)
end

-- A row value's text key.
function VictoryRoadDeluxe.battle_bay_draft_filter_value_key(name, v)
  if name == "gender" then
    return "VictoryRoadDeluxe.battle_bay_draft_filter_gender_" .. v
  end
  return v == 0 and "VictoryRoadDeluxe.battle_bay_draft_filter_no" or "VictoryRoadDeluxe.battle_bay_draft_filter_yes"
end

function VictoryRoadDeluxe.battle_bay_draft_filter_row_text(name)
  local F = VictoryRoadDeluxe.battle_bay_draft_filters
  local v = F.VALUE[name]
  local key = VictoryRoadDeluxe.battle_bay_draft_filter_value_key(name, v)
  local value = VictoryRoadDeluxe.battle_bay_draft_filter_text(key)
  if value == "" then
    value = tostring(v)
  end
  return VRFW.text_fold.fill_template(VictoryRoadDeluxe.battle_bay_draft_filter_text("VictoryRoadDeluxe.battle_bay_draft_filter_" .. name), value)
end

-- Asks the script (row -1: read only): the row values, whether the pool fills a draft, its size.
function VictoryRoadDeluxe.battle_bay_draft_filters_read(row, dir)
  local F = VictoryRoadDeluxe.battle_bay_draft_filters
  local r = table.pack(funcLuaCommand(F.CMD, row, dir))
  if r[1] ~= true then
    return false
  end
  for i, name in ipairs(F.ROWS) do
    F.VALUE[name] = r[i + 1]
  end
  F.ok, F.count = r[#F.ROWS + 2] == true, r[#F.ROWS + 3] or 0
  return true
end

function VictoryRoadDeluxe.battle_bay_draft_filters_refresh(row)
  local F = VictoryRoadDeluxe.battle_bay_draft_filters
  VictoryRoadDeluxe.battle_bay_draft_panel_call("VictoryRoadDeluxe.battle_bay_draft_panel_row_text", row,
    VictoryRoadDeluxe.battle_bay_draft_filter_row_text(F.ROWS[row + 1]))
end

function VictoryRoadDeluxe.battle_bay_draft_filters_start_text()
  local F = VictoryRoadDeluxe.battle_bay_draft_filters
  return VRFW.text_fold.fill_template(VictoryRoadDeluxe.battle_bay_draft_filter_text(F.ok and "VictoryRoadDeluxe.battle_bay_draft_filter_start"
    or "VictoryRoadDeluxe.battle_bay_draft_filter_short"), F.count)
end

-- Left / right on a row (called by name). A row the script holds (random moves while «Chaos mode» is on) keeps its
-- value and answers the refused sound; every row is written again (chaos changes the random moves row too).
function VictoryRoadDeluxe.battle_bay_draft_filter_move(row, dir)
  local F = VictoryRoadDeluxe.battle_bay_draft_filters
  local before = F.VALUE[F.ROWS[row + 1]]
  if not VictoryRoadDeluxe.battle_bay_draft_filters_read(row, dir == 1 and 1 or -1) then
    return
  end
  local held = F.VALUE[F.ROWS[row + 1]] == before
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, held and VictoryRoadDeluxe.battle_bay_draft.SE_NG or @crc:sy0004@)
  for r = 0, #F.ROWS - 1 do
    VictoryRoadDeluxe.battle_bay_draft_filters_refresh(r)
  end
  VictoryRoadDeluxe.battle_bay_draft_panel_set_start(VictoryRoadDeluxe.battle_bay_draft_filters_start_text())
end

-- Sub window list-item refresh callback (called by name)
function VictoryRoadDeluxe.battle_bay_draft_filter_item()
  VictoryRoadDeluxe.battle_bay_draft_panel_call("VictoryRoadDeluxe.battle_bay_draft_panel_dress", #VictoryRoadDeluxe.battle_bay_draft_filters.ROWS)
end

-- Sub window end callback (called by name)
function VictoryRoadDeluxe.battle_bay_draft_filter_done(r)
  VictoryRoadDeluxe.battle_bay_draft_filters.opt_result = r
  if r ~= -1 then
    funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, VictoryRoadDeluxe.battle_bay_draft_options_panel.SUB_WINDOW)
  end
end

-- The panel in a coroutine; true = the player started with a pool that fills the draft.
function VictoryRoadDeluxe.battle_bay_draft_filters_panel()
  local F = VictoryRoadDeluxe.battle_bay_draft_filters
  while true do
    if not VictoryRoadDeluxe.battle_bay_draft_filters_read(-1, 0) then
      VictoryRoadDeluxe.battle_bay_draft_log("no filter answer from the script")
      return false
    end
    local ids = {}
    for i, name in ipairs(F.ROWS) do
      ids[i] = F.KEY[name]
    end
    local r = VictoryRoadDeluxe.battle_bay_draft_panel_run({
      state = F, rows = #F.ROWS, ids = ids,
      move_cb = "VictoryRoadDeluxe.battle_bay_draft_filter_move",
      item_cb = "VictoryRoadDeluxe.battle_bay_draft_filter_item",
      done_cb = "VictoryRoadDeluxe.battle_bay_draft_filter_done",
      refresh = VictoryRoadDeluxe.battle_bay_draft_filters_refresh,
      start_text = VictoryRoadDeluxe.battle_bay_draft_filters_start_text,
      accept = function(row)
        VictoryRoadDeluxe.battle_bay_draft_filter_move(row, 1)
      end,
    })
    if r == nil or r == -1 then
      VictoryRoadDeluxe.battle_bay_draft_log("filters: back to the grid")
      return false
    end
    if F.ok then
      return true
    end
    -- Too few players: the button's text says so; the panel opens again.
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, VictoryRoadDeluxe.battle_bay_draft.SE_NG)
  end
end

function VictoryRoadDeluxe.battle_bay_draft_filters_then_begin()
  if VictoryRoadDeluxe.battle_bay_draft_filters_panel() then
    VictoryRoadDeluxe.battle_bay_draft_begin(VictoryRoadDeluxe.battle_bay_draft.filterTile, true, true)
  end
end

function VictoryRoadDeluxe.battle_bay_draft_filters_step()
  local B = VictoryRoadDeluxe.battle_bay_draft
  local ok, err = coroutine.resume(B.filterCo)
  if not ok then
    VictoryRoadDeluxe.battle_bay_draft_log("filter panel error", tostring(err))
    B.filterCo = nil
    pcall(VictoryRoadDeluxe.battle_bay_draft_exit, true)
  elseif coroutine.status(B.filterCo) == "dead" then
    B.filterCo = nil
  end
end
