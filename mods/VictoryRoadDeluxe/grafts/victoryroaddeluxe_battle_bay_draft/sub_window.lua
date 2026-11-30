-- The Battle Bay options panels (the Draft's filters, the Tournament's and League's options) inside the retail left / right
-- sub window (sub_window_group): 2 to 4 rows (the window copies of Interface/Menus/battle_bay_tournament_groups/menu.toml for 3 and 4),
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
  -- the window copy that holds 3 or 4 rows, and how far up it moves so its button stays on screen
  LOCATORS = { [3] = @crc:victoryroaddeluxe_battle_bay_tournament_opts_locator@, [4] = @crc:victoryroaddeluxe_battle_bay_tournament_opts4_locator@ },
  SHIFT_UP = { [4] = 121 },
}

-- The row count of the open panel (2 when none is open or it has 2).
function VictoryRoadDeluxe.battle_bay_panel_rows()
  local W = VictoryRoadDeluxe.battle_bay_draft_sub_window
  local n = VRFW.param.has(W.OPEN) and VRFW.param.get(W.OPEN) or nil
  return (type(n) == "number" and n > 2) and n or 2
end

-- Swaps the retail 2-row window for the copy with `rows` rows, at the retail window's place, and opens the extra rows.
function VictoryRoadDeluxe.battle_bay_panel_extra_rows(rows)
  local W = VictoryRoadDeluxe.battle_bay_draft_sub_window
  local x, y = VRFW.host.menu_command(@crc:CMND_GET_LAYER_LOCAL_POS@, W.LOCATOR, 0)
  local locator = W.LOCATORS[rows]
  funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER@, W.LOCATOR, 0)
  funcLuaMenuCommand(@crc:CMND_OPEN_LAYER@, locator, 0)
  if type(x) == "number" and type(y) == "number" then
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, locator, x, y + (W.SHIFT_UP[rows] or 0), 0)
  end
  for row = 2, rows - 1 do
    funcLuaMenuCommand(@crc:CMND_OPEN_LAYER@, W.ROW, row)
  end
  funcLuaMenuCommand(@crc:CMND_RUN_PHOTO_START_INFO@ --[[the list's item count]], W.ROW, rows)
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

-- Writes `text` into row `row` of the panel (called by name).
function VictoryRoadDeluxe.battle_bay_draft_panel_row_text(row, text)
  local W = VictoryRoadDeluxe.battle_bay_draft_sub_window
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, W.ROW, W.TEXT_ON, text, row)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, W.ROW, W.TEXT_OFF, text, row)
  return true
end

-- The grid's cross call finds a function by its whole name.
VRFW.host.callback_name("VictoryRoadDeluxe.battle_bay_draft_panel_dress")
VRFW.host.callback_name("VictoryRoadDeluxe.battle_bay_draft_panel_row_text")

do
  -- A panel of 3 or 4 rows takes the window copy with that many rows once the retail window opened.
  Wrap("VictoryRoadDeluxe.battle_bay_draft_sub_window", "OpenWindow", { around = function(open_window, ...)
    local r = table.pack(open_window(...))
    local rows = VictoryRoadDeluxe.battle_bay_panel_rows()
    if rows > 2 then
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_panel_extra_rows, rows)
      if not ok then
        VRFW.logger.new("VictoryRoadDeluxe.battle_bay_draft_sub_window")("extra rows:", tostring(err))
      end
    end
    return table.unpack(r, 1, r.n)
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
