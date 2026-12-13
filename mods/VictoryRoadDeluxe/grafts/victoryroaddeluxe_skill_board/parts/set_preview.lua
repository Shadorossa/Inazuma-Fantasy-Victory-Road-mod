-- The build summary part of victoryroaddeluxe_skill_board_menu: the Builds screen shows the focused build as one
-- summary (Board.sets_summary_show, [summary]: owner 2026-11-29, design A): its lines in the detail window, its moves,
-- Spirit and Mix on the build plates under them. The passive texts' tags: player_sets_layout.toml [preview].
-- The part runs as its own function so its locals do not count against the screen chunk's 200.
local function set_preview_part()
  local S = Board.SETS
  local PREVIEW, SUMMARY = S.preview, S.summary
  local CMD = {
    PASSIVE_SKILL_INFO = @crc:CMND_GET_PASSIVE_SKILL_INFO@, -- (0, passive) -> its effect; (1, passive, 0) -> its value
    PASSIVE_EFFECT_INFO = @crc:CMND_GET_PASSIVE_EFFECT_INFO@, -- (effect, 0) -> has, its text id
    TEXT_CONVERT = @crc:CMND_TEXT_CONVERT@,                 -- (text, 0, tag, replacement) -> the converted text
  }
  local TEXT = {
    KEEPS_PASSIVES = @crc:VictoryRoadDeluxe.PlayerSetPreviewKeepsPassives@,
    EMPTY = @crc:VictoryRoadDeluxe.PlayerSetPreviewEmpty@,
    TITLES = {
      equipment = @crc:VictoryRoadDeluxe.PlayerSetPreviewEquipment@,
      passives = @crc:VictoryRoadDeluxe.PlayerSetPreviewPassives@,
      custom_passive = @crc:VictoryRoadDeluxe.PlayerSetPreviewCustomPassive@,
    },
    USED_IN_LINE = @crc:VictoryRoadDeluxe.CardBuildUsedInLine@, WORN = @crc:VictoryRoadDeluxe.CardBuildWorn@,
    SUMMARY_LINE = @crc:VictoryRoadDeluxe.CardBuildSummaryLine@,
  }
  -- How many build plates are open, how many of them are the summary's moves.
  local state = {plates = 0, moves = 0}

  local function call(command, ...)
    local answer = table.pack(pcall(VRFW.host.command, command, ...))
    if not answer[1] then
      return nil
    end
    return table.unpack(answer, 2, answer.n)
  end

  local function text(id, ...)
    return Board.sets_text(id, ...)
  end

  -- A passive's (or a custom passive item's) retail text with its value filled, as the passive plates write it.
  local function passive_text(id)
    local effect = call(CMD.PASSIVE_SKILL_INFO, 0, id)
    if type(effect) ~= "number" or effect == 0 then
      local known, other = call(VRFW.commands.PASSIVE_EFFECT, id)
      effect = (known and type(other) == "number") and other or 0
    end
    local has, text_id = call(CMD.PASSIVE_EFFECT_INFO, effect, 0)
    local line = has == true and text_id ~= nil and call(VRFW.commands.SKILL_NAME, text_id) or nil
    if type(line) ~= "string" or line == "" then
      return string.format("%08X", VRFW.ids.unsigned(id))
    end
    for _, tag in ipairs(PREVIEW.passive_tags) do
      local converted = call(CMD.TEXT_CONVERT, line, 0, tag.tag, tag.text)
      line = type(converted) == "string" and converted or line
    end
    local value = call(CMD.PASSIVE_SKILL_INFO, 1, id, 0)
    local ok, digits, shown = pcall(MENU_DEF.CalcPassiveEffectNeedDecimalDigitAndDisplayValue, effect, value)
    if ok and shown ~= nil then
      local filled = call(VRFW.commands.TEXT_FILL_VALUE, line, "VALUE", shown, 0, 2, false, digits)
      line = type(filled) == "string" and filled or line
    end
    return (line:gsub("%s+", " "))
  end

  -- The moves the summary's plates draw, { { move, slot } }: the six move slots, then the Spirit and Mix rows.
  local PLATE_MOVES = {
    moves = function(set)
      local out = {}
      for slot = 1, #set.moves do out[#out + 1] = {move = set.moves[slot] or 0, slot = slot} end
      return out
    end,
    spirit = function(set)
      return {{move = set.spirit or 0, slot = Board.SPIRIT_SLOT}, {move = set.mix or 0, slot = Board.MIX_SLOT}}
    end,
  }

  -- Hides the build plates from plate `from` (0-based) on.
  local function hide_plates(from)
    for k = from, state.plates - 1 do
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, S.layers.build_plate, k, false)
      VRFW.move_badges.sync_row(S.layers.build_plate, k)
    end
    state.plates = math.min(state.plates, from)
  end

  -- Draws `items` ({ { move, slot } }) on the build plates, plate k (from 0) at place(k) -> x, y in scale `scale`;
  -- true when the layer is there.
  local function draw_plates(items, names, place, scale)
    local layer = S.layers.build_plate
    if not funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, layer) then
      return false
    end
    local shown = #items
    for k = 0, shown - 1 do
      local item = items[k + 1]
      local x, y = place(k)
      Board.sets_open_layer(layer, k)
      -- The plate's scale goes through the move badges, so its badge slots take the same size.
      VRFW.move_badges.set_row_scale(layer, k, scale, scale)
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, layer, x, y, 0, k)
      local locked = item.move ~= 0 and names.locked ~= nil and names.locked(item.move, item.slot)
      local ok, why = VRFW.ui_plates.move_plate.row(layer, k, chara, item.move, {open = Board.sets_open_layer,
        locked = locked, lock_color = S.list.grey, empty_text = ""})
      if not ok then
        Board.log("build plate failed", k, VRFW.ids.hex_text(item.move), tostring(why))
      end
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, layer, k, ok == true)
      VRFW.move_badges.sync_row(layer, k)
    end
    state.plates = math.max(state.plates, shown)
    hide_plates(shown)
    return true
  end

  --- Hides the summary's build plates (the list closed, or the focus left the saved sets).
  function Board.sets_preview_hide()
    hide_plates(0)
  end

  -- A summary line: a part's title and what the build keeps there.
  local function summary_line(title, value)
    return text(TEXT.SUMMARY_LINE, text(TEXT.TITLES[title]), value)
  end

  -- The summary's lines of `set`: worn now (`worn`), the teams that hold the same build, the passives, the custom
  -- passive and the equipment (an old set's role is not shown: the team slot gives the role, owner 2026-11-30).
  local function summary_lines(set, names, worn)
    local lines = {}
    if worn then
      lines[#lines + 1] = text(TEXT.WORN)
    end
    local used = names.used_in ~= nil and names.used_in() or {}
    if #used > 1 then
      lines[#lines + 1] = text(TEXT.USED_IN_LINE, table.concat(used, ", "))
    end
    local passives = {}
    for _, id in ipairs(set.passives or {}) do
      if id ~= 0 then passives[#passives + 1] = passive_text(id) end
    end
    lines[#lines + 1] = summary_line("passives", set.passives == nil and text(TEXT.KEEPS_PASSIVES)
      or #passives > 0 and table.concat(passives, ", ") or text(TEXT.EMPTY))
    if set.custom ~= nil and set.custom ~= 0 then
      lines[#lines + 1] = summary_line("custom_passive", names.item(set.custom))
    end
    local items = {}
    for _, item in ipairs(set.equip or {}) do
      if item ~= 0 then items[#items + 1] = names.item(item) end
    end
    lines[#lines + 1] = summary_line("equipment", #items > 0 and table.concat(items, ", ") or text(TEXT.EMPTY))
    return table.concat(lines, "\n")
  end

  -- Summary plate k (from 0): the six moves `columns` a row, then the Spirit and the Mix on the row after.
  local function summary_place(k)
    local move_rows = math.ceil(state.moves / SUMMARY.columns)
    local row, column = math.floor(k / SUMMARY.columns), k % SUMMARY.columns
    local extra = 0
    if k >= state.moves then
      local s = k - state.moves
      row, column, extra = move_rows + math.floor(s / SUMMARY.columns), s % SUMMARY.columns, SUMMARY.spirit_dy
    end
    return SUMMARY.first[1] + column * SUMMARY.column_dx, SUMMARY.first[2] + row * SUMMARY.pitch + extra
  end

  --- Shows build `set` named `name` as one summary (the Builds screen): its lines in the detail window (no move art
  --- over them) and its six moves, Spirit and Mix on the build plates under them. `names` = the player sets' readers
  --- ({move, item, locked, used_in}); `worn`: the build the player wears now.
  function Board.sets_summary_show(name, set, names, worn)
    Board.sets_preview_hide()
    Board.sets_panel(name, summary_lines(set, names, worn), nil)
    local items = PLATE_MOVES.moves(set)
    state.moves = #items
    for _, item in ipairs(PLATE_MOVES.spirit(set)) do items[#items + 1] = item end
    draw_plates(items, names, summary_place, SUMMARY.scale)
  end

end
set_preview_part()
