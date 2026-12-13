-- The Battle Bay options panels (the Draft's filters, the Tournament's and League's options) inside the retail left / right
-- sub window (sub_window_group): 2 to 4 rows (the window copies of Modes/BattleBay/Menus/battle_bay_tournament_groups/menu.toml for 3 and 4),
-- the row dress and the row texts the grid asks for by name (panel.lua), and Accept on a row handed back to the grid while
-- the panel is open.
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_draft_sub_window = {
  ROW = @crc:win05_08_sub_list_item_lr@,
  LOCATOR = @crc:win05_17_sub_list_locator_lr@,
  RANK_ICON = @crc:_icon_rank_dmy01@,
  TEXT_ON = @crc:_text_list01_on@, TEXT_OFF = @crc:_text_list01_off@,
  OPEN = @crc:victoryroaddeluxe_battle_bay_panel_open@,
  ENTER = @crc:victoryroaddeluxe_battle_bay_panel_enter@,
  -- the settings window's left / right row look (vs01_21)
  ROW_TEXTURE = "#/menu/107_vs/vs01/vs01_21/<LG>/vs01_21.g4tx",
  ROW_SPRITE = "gtxt_settings01",
  ROW_MATERIAL = "gtxt_list_lr01",
  -- the window copy that holds 3 or 4 rows; its place on the screen is its layout's (win05_17_output offset, menu.toml):
  -- the sub window script places no window of this kind
  LOCATORS = { [3] = @crc:victoryroaddeluxe_battle_bay_tournament_opts_locator@, [4] = @crc:victoryroaddeluxe_battle_bay_tournament_opts4_locator@ },
  -- the texts the grid wrote into the open panel's rows (0-based row -> string), cleared when a window opens
  row_texts = {},
}

-- The row count of the open panel (2 when none is open or it has 2).
function VictoryRoadDeluxe.battle_bay_panel_rows()
  local W = VictoryRoadDeluxe.battle_bay_draft_sub_window
  local n = VRFW.param.has(W.OPEN) and VRFW.param.get(W.OPEN) or nil
  return (type(n) == "number" and n > 2) and n or 2
end

-- The window copies open and close with the sub window (its layer group, default flags) and stay hidden unless the
-- open panel has their row count: a copy opened by hand outside the group was outside the window's close too, and an
-- open one held the closing window for ever (docs/framework/paint.md §5).
VRFW.paint.hidden({ VictoryRoadDeluxe.battle_bay_draft_sub_window.LOCATORS[3], VictoryRoadDeluxe.battle_bay_draft_sub_window.LOCATORS[4] })

-- Shows the window copy with `rows` rows (none for 2) from the window's next setup or now.
function VictoryRoadDeluxe.battle_bay_panel_show_copy(rows)
  for n, locator in pairs(VictoryRoadDeluxe.battle_bay_draft_sub_window.LOCATORS) do
    VRFW.paint.show(locator, 0, n == rows)
  end
end

-- Swaps the retail 2-row window for the copy with `rows` rows and opens the extra rows. The copy stands where its
-- layout puts it (centred on the screen, menu.toml); nothing writes its position at run time.
function VictoryRoadDeluxe.battle_bay_panel_extra_rows(rows)
  local W = VictoryRoadDeluxe.battle_bay_draft_sub_window
  funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER@, W.LOCATOR, 0)
  for row = 2, rows - 1 do
    funcLuaMenuCommand(@crc:CMND_OPEN_LAYER@, W.ROW, row)
  end
  funcLuaMenuCommand(VRFW.commands.FOCUS_COUNT, W.ROW, rows)
  funcLuaMenuCommand(@crc:CMND_SET_CURSOR_LOCATOR@, W.ROW, @crc:select_cur@, 0, rows)
  return true
end

-- The panel's rows without the rank icon, the settings window's row look on the locator (called by name).
function VictoryRoadDeluxe.battle_bay_draft_panel_dress(rows)
  local W = VictoryRoadDeluxe.battle_bay_draft_sub_window
  for row = 0, (rows or 2) - 1 do
    funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, W.ROW, W.RANK_ICON, false, row)
  end
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, W.LOCATORS[rows or 2] or W.LOCATOR, CRC32(W.ROW_TEXTURE), CRC32(W.ROW_SPRITE),
    CRC32(W.ROW_MATERIAL), 0, 0)
  return true
end

-- Writes `text` into row `row` of the panel (called by name). The text is kept for the row: every redraw of a row
-- (the window's UpdateListItem on open, focus and arrows) writes the row's text again from the text id the panel opened
-- with, and a template id («Scouts: {1}») came back raw; the kept text is the one that redraw writes (see OpenWindow).
function VictoryRoadDeluxe.battle_bay_draft_panel_row_text(row, text)
  local W = VictoryRoadDeluxe.battle_bay_draft_sub_window
  W.row_texts[row] = text
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, W.ROW, W.TEXT_ON, text, row)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, W.ROW, W.TEXT_OFF, text, row)
  return true
end

-- The grid's cross call finds a function by its whole name.
VRFW.host.callback_name("VictoryRoadDeluxe.battle_bay_draft_panel_dress")
VRFW.host.callback_name("VictoryRoadDeluxe.battle_bay_draft_panel_row_text")

do
  -- A panel of 3 or 4 rows takes the window copy with that many rows once the retail window opened (the copy is shown
  -- from its setup); any other window shows neither copy.
  Wrap("VictoryRoadDeluxe.battle_bay_draft_sub_window", "OpenWindow", { around = function(open_window, ...)
    VictoryRoadDeluxe.battle_bay_draft_sub_window.row_texts = {}
    local rows = VictoryRoadDeluxe.battle_bay_panel_rows()
    VictoryRoadDeluxe.battle_bay_panel_show_copy(rows)
    local r = table.pack(open_window(...))
    if rows > 2 then
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_panel_extra_rows, rows)
      if not ok then
        VRFW.logger.new("VictoryRoadDeluxe.battle_bay_draft_sub_window")("extra rows:", tostring(err))
      end
    end
    return table.unpack(r, 1, r.n)
  end })
  -- A row redraw of the open panel writes the text the grid gave that row: the retail __UpdateListItemCommon(layer, row,
  -- enabled, text id, text) writes `text` when given, else the text of the id. Rows the grid wrote no text for (the
  -- Tournament's, one whole text id per value) keep their id's text.
  Wrap("VictoryRoadDeluxe.battle_bay_draft_sub_window", "__UpdateListItemCommon", { around = function(update, layer, row, enabled, id, text, ...)
    local W = VictoryRoadDeluxe.battle_bay_draft_sub_window
    local kept = W.row_texts[row]
    if layer == W.ROW and kept ~= nil and (text == nil or text == 0) and VRFW.param.has(W.OPEN) then
      text = kept
    end
    return update(layer, row, enabled, id, text, ...)
  end })
  -- Accept on a row of the open panel hands row + 1 to the grid and keeps the window open.
  Wrap("VictoryRoadDeluxe.battle_bay_draft_sub_window", "OnEnter", { around = function(enter, a1, a2, ...)
    local W = VictoryRoadDeluxe.battle_bay_draft_sub_window
    if a1 == W.ROW and VRFW.param.has(W.OPEN) then
      VRFW.param.clear(W.ENTER)
      VRFW.param.set(W.ENTER, (a2 or 0) + 1, "plain")
      return 1
    end
    return enter(a1, a2, ...)
  end })
end
