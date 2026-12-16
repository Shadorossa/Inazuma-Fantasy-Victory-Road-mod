@ORB_BAR@
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.chronicle_list = VictoryRoadDeluxe.chronicle_list or {}
local T = VictoryRoadDeluxe.chronicle_list
T.CMD = {
  NODE_TRANSLATION = VRFW.commands.NODE_TRANSLATION,  -- (layer, instance, node, x, y, z)
  NODE_SCALE = VRFW.commands.NODE_SIZE,          -- (layer, instance, node, width, height)
  MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@,      -- (layer, mesh, visible, instance)
  NODE_VISIBLE = VRFW.commands.NODE_VISIBLE,  -- (layer, locator, visible[, instance])
  FOCUSED_PIECE = 3963237677,
  PIECE_SLOT = VRFW.commands.PIECE_INFO,  -- (piece index, 6) -> ok, the piece's statusFlagIndex
  SET_SPRITE = VRFW.commands.SET_SPRITE,  -- (layer, atlas, sprite, mesh sprite, 0, instance)
}
T.CLASS_ATLAS = VRFW.crc32("#/menu/200_icon/06_icon_class/<LG>/icon_class.g4tx")  -- the class titles of the info window
T.CLEAR_ICON_LAYER = @crc:vsroute01_06c_town_map_piece_clear_icon@   -- one instance per row
T.INFO_LAYER = @crc:vsroute01_10b_info_window@
T.GATE = 5                        -- eventType of a gate piece
T.INFO_ROWS = {
  [@crc:_pos_clear01@] = {socket = @crc:_vsroute_win_hole01@, socket_x = 1320, socket_y = -568, title = @crc:_vsroute_icon_class_dmy01@, title_x = 1380, title_y = -535}, -- normal 01
  [@crc:_pos_clear02@] = {socket = @crc:_vsroute_win_hole02@, socket_x = 1320, socket_y = -626, title = @crc:_vsroute_icon_class_dmy02@, title_x = 1380, title_y = -593},  -- normal 02
  [@crc:_pos_clear03@] = {socket = @crc:_vsroute_win_hole03@, socket_x = 1320, socket_y = -684, title = @crc:_vsroute_icon_class_dmy03@, title_x = 1380, title_y = -651}, -- normal 03
  [@crc:_pos_clear04@] = {socket = @crc:_vsroute_win_hole04@, socket_x = 1320, socket_y = -742, title = @crc:_vsroute_icon_class_dmy04@, title_x = 1380, title_y = -711},    -- normal 04
  [@crc:_pos_clear06@] = {socket = @crc:_vsroute_win_hole06@, socket_x = 1320, socket_y = -800, title = @crc:_vsroute_icon_class_dmy06@, title_x = 1380, title_y = -771},  -- normal 06
  [@crc:_pos_clear08_01@] = {socket = @crc:_vsroute_win_hole08_01@, socket_x = 1320, socket_y = -858, title = @crc:_vsroute_icon_class_dmy08_01@, title_x = 1380, title_y = -831}, -- normal 08_01
  [@crc:_pos_clear05@] = {socket = @crc:_vsroute_win_hole05@, socket_x = 1310, socket_y = -613, title = @crc:_vsroute_icon_class_dmy05@, title_x = 1346, title_y = -570}, -- gate 05
  [@crc:_pos_clear07@] = {socket = @crc:_vsroute_win_hole07@, socket_x = 1310, socket_y = -713, title = @crc:_vsroute_icon_class_dmy07@, title_x = 1346, title_y = -670}, -- gate 07
  [@crc:_pos_clear08_02@] = {socket = @crc:_vsroute_win_hole08_02@, socket_x = 1310, socket_y = -813, title = @crc:_vsroute_icon_class_dmy08_02@, title_x = 1346, title_y = -770}   -- gate 08_02
}
T.INFO_FIT = {
  window = {node = @crc:_vsroute_win_base01@, width = 616, height = 1080},
  line = {node = @crc:_vsroute_win_line02@, width = 8, height = 351},
  reward = {node = @crc:_pos_present01@, x = -1540, y = 490}
}
T.info_gap = nil

function T.shown(kind)
  return VRFW.match_difficulty ~= nil and VRFW.match_difficulty.set(kind == T.GATE and "gate" or "route") or nil
end

-- the script's rows of a piece kind as two arrays (retail difficulty, orb locator)
function T.slots(kind)
  local rows = GetInfoWindowDifficultyArray(kind)
  local difficulties, locators = {}, {}
  for i = 1, #(rows or {}) do
    difficulties[i], locators[i] = rows[i].difficultyType, rows[i].iconLocatorName
  end
  return difficulties, locators
end

function T.fit_info(gap)
  if gap == nil or gap < 0 then
    gap = 0
  end
  if T.info_gap == gap then
    return
  end
  T.info_gap = gap
  local f, L = T.INFO_FIT, T.INFO_LAYER
  funcLuaMenuCommand(T.CMD.NODE_SCALE, L, 0, f.window.node, f.window.width, f.window.height - gap)
  funcLuaMenuCommand(T.CMD.NODE_SCALE, L, 0, f.line.node, f.line.width, math.max(8, f.line.height - gap))
  funcLuaMenuCommand(T.CMD.NODE_TRANSLATION, L, 0, f.reward.node, f.reward.x, f.reward.y + gap, 0)
end

-- The info window row's title as its difficulty declares it (defaults\match_difficulty.toml Badge), like the command
-- menu's rows: a retail difficulty a mod gave a new title shows that title here too.
function T.title_badge(kind, row)
  local m = row.classIconTexture ~= nil and VRFW.match_difficulty.of(kind == T.GATE and "gate" or "route", row.difficultyType) or nil
  if m ~= nil and m.sprite ~= "" and CRC32(m.sprite) ~= row.classTextTexture then
    funcLuaMenuCommand(T.CMD.SET_SPRITE, T.INFO_LAYER, T.CLASS_ATLAS, CRC32(m.sprite), row.classIconTexture, 0, 0)
  end
end

function T.info_rows(kind, rows)
  local shown = T.shown(kind)
  if shown == nil or rows == nil or #rows == 0 then
    return
  end
  local L = T.INFO_LAYER
  local placed = 0
  for i = 1, #rows do
    local row = rows[i]
    local from = T.INFO_ROWS[row.iconLocatorName]
    if from ~= nil then
      -- the Deluxe battle is folded into the Heroic battle's row (only two rows show) or the gate battle's (chronicle_orb_bar.lua)
      if shown[row.difficultyType] and not VictoryRoadDeluxe.chronicle_orb_bar.folded(row.difficultyType, kind == T.GATE and "gate" or "route") then
        placed = placed + 1
        local to = T.INFO_ROWS[rows[placed].iconLocatorName] or from
        funcLuaMenuCommand(T.CMD.NODE_TRANSLATION, L, 0, from.socket, to.socket_x, to.socket_y, 0)
        funcLuaMenuCommand(T.CMD.NODE_TRANSLATION, L, 0, from.title, to.title_x, to.title_y, 0)
        funcLuaMenuCommand(T.CMD.NODE_TRANSLATION, L, 0, row.iconLocatorName, 0, to.socket_y - from.socket_y, 0)
        funcLuaMenuCommand(T.CMD.MESH_VISIBLE, L, from.socket, true, 0)
        funcLuaMenuCommand(T.CMD.MESH_VISIBLE, L, from.title, true, 0)
        T.title_badge(kind, row)
      else
        funcLuaMenuCommand(T.CMD.MESH_VISIBLE, L, from.socket, false, 0)
        funcLuaMenuCommand(T.CMD.MESH_VISIBLE, L, from.title, false, 0)
        funcLuaMenuCommand(T.CMD.NODE_VISIBLE, L, row.iconLocatorName, false)
      end
    end
  end
  local last = T.INFO_ROWS[rows[#rows].iconLocatorName]
  local last_shown = placed > 0 and T.INFO_ROWS[rows[placed].iconLocatorName] or nil
  T.fit_info((last ~= nil and last_shown ~= nil) and (last_shown.title_y - last.title_y) or 0)
end

VRFW.host.wrap("UpdateItem", function(game_update_item)
  return function(a1, a2, a3, a4, a5, ...)
    local r = table.pack(game_update_item(a1, a2, a3, a4, a5, ...))
    local ok, kind = GetTownMapResourceEvent(a5, 1, true)
    if ok then
      local layout_kind = kind == T.GATE and T.GATE or 0
      local difficulties, locators = T.slots(kind)
      local okS, slot = funcLuaCommand(T.CMD.PIECE_SLOT, a5, 6)
      VictoryRoadDeluxe.chronicle_orb_bar.fit(T.CLEAR_ICON_LAYER, a2, layout_kind, difficulties, locators, okS and slot or nil)
    end
    return table.unpack(r, 1, r.n)
  end
end, { id = "VictoryRoadDeluxe.chronicle_list.update_item" })

VRFW.host.wrap("SetInfoWindowClassName", function(game_set_info_window_class_name)
  return function(a1, ...)
    local r = table.pack(game_set_info_window_class_name(a1, ...))
    local piece = funcLuaMenuCommand(T.CMD.FOCUSED_PIECE, 2)
    local ok, kind = GetTownMapResourceEvent(piece, 1, true)
    if not ok then
      kind = 0
    end
    T.info_rows(kind, GetInfoWindowDifficultyArray(kind))
    return table.unpack(r, 1, r.n)
  end
end, { id = "VictoryRoadDeluxe.chronicle_list.info_window_class" })

-- The window comes back in its layout pose when it opens again.
VRFW.host.wrap("OpenCloseInfoWindow", function(game_open_close_info_window)
  return function(a1, a2, ...)
    T.info_gap = nil
    return game_open_close_info_window(a1, a2, ...)
  end
end, { id = "VictoryRoadDeluxe.chronicle_list.info_window_open" })
