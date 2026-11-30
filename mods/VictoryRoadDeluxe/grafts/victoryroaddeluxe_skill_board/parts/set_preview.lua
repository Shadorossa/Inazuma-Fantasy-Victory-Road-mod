-- The set preview part of victoryroaddeluxe_skill_board_menu, ported from CharacterReforged's set preview pages: while
-- the player sets list shows a saved set, the detail window shows that set a page at a time (Left / Right or L2 / R2 turn
-- the page), in the order of the player page's own pages: its moves, its Spirit and Mix, its equipment and role, its
-- passives and its custom passive, then the teams that use it. The moves and the Spirit / Mix pages draw the moves as
-- the board's move plates over the detail window (the first [build_plates] shown plates, [preview] text_lines lines).
-- The Builds screen shows a build as one summary instead (Board.sets_summary_show, [summary]: owner 2026-11-29, design
-- A): its lines in the detail window, its moves, Spirit and Mix on the plates under them.
-- Pages, keys and tags: player_sets_layout.toml [preview], [build_plates] and [summary].
-- The part runs as its own function so its locals do not count against the screen chunk's 200.
local function set_preview_part()
  local S = Board.SETS
  local PREVIEW, K, PLATES, SUMMARY = S.preview, S.keys, S.build_plates, S.summary
  local CMD = {
    EQUIP_PARAM = @crc:CMND_GET_EQUIP_PARAM@,               -- (item, stat 0..6) -> has, the item's bonus
    PASSIVE_SKILL_INFO = @crc:CMND_GET_PASSIVE_SKILL_INFO@, -- (0, passive) -> its effect; (1, passive, 0) -> its value
    PASSIVE_EFFECT_INFO = @crc:CMND_GET_PASSIVE_EFFECT_INFO@, -- (effect, 0) -> has, its text id
    TEXT_CONVERT = @crc:CMND_TEXT_CONVERT@,                 -- (text, 0, tag, replacement) -> the converted text
  }
  local TEXT = {
    PAGE = @crc:VictoryRoadDeluxe.PlayerSetPreviewPage@, STAT_LINE = @crc:VictoryRoadDeluxe.PlayerSetPreviewStatLine@,
    KEEPS_PASSIVES = @crc:VictoryRoadDeluxe.PlayerSetPreviewKeepsPassives@,
    EMPTY = @crc:VictoryRoadDeluxe.PlayerSetPreviewEmpty@, ROLE = @crc:VictoryRoadDeluxe.RoleNow@,
    SPIRIT = @crc:VictoryRoadDeluxe.SkillBoardSpiritHalf@, MIX = @crc:VictoryRoadDeluxe.SkillBoardMixHalf@,
    TITLES = {
      stats = @crc:VictoryRoadDeluxe.PlayerSetPreviewStats@, moves = @crc:VictoryRoadDeluxe.PlayerSetPreviewMoves@,
      spirit = @crc:VictoryRoadDeluxe.PlayerSetPreviewSpirit@,
      equipment = @crc:VictoryRoadDeluxe.PlayerSetPreviewEquipment@,
      passives = @crc:VictoryRoadDeluxe.PlayerSetPreviewPassives@,
      custom_passive = @crc:VictoryRoadDeluxe.PlayerSetPreviewCustomPassive@,
      used_in = @crc:VictoryRoadDeluxe.CardBuildUsedIn@,
    },
    USED_IN_NONE = @crc:VictoryRoadDeluxe.CardBuildUsedInNone@, LOCKED = @crc:VictoryRoadDeluxe.CardBuildLocked@,
    USED_IN_LINE = @crc:VictoryRoadDeluxe.CardBuildUsedInLine@, WORN = @crc:VictoryRoadDeluxe.CardBuildWorn@,
    SUMMARY_LINE = @crc:VictoryRoadDeluxe.CardBuildSummaryLine@,
  }
  -- The page shown (an index into pages()), whether the radar shows the preview's stats, how many plates the page has
  -- open, how many move plates the summary draws.
  local state = {page = 1, radar = false, plates = 0, moves = 0}

  local function call(command, ...)
    local answer = table.pack(pcall(VRFW.host.command, command, ...))
    if not answer[1] then
      return nil
    end
    return table.unpack(answer, 2, answer.n)
  end

  local function text(id, values)
    return Board.sets_text(id, values)
  end

  local function integer(value)
    return type(value) == "number" and math.floor(value) or 0
  end

  local function grey(line)
    return S.list.grey .. line .. S.list.grey_end
  end

  -- The preview kinds in the order of the player page's own pages ([preview] player_pages, ordered as the screen's
  -- VRFW.player_pages lists them when it lists every one of them), then [preview] last_pages.
  local function kinds()
    local entries, place = {}, {}
    local ok, resolved = pcall(function() return VRFW.player_pages.resolve() end)
    for k, d in ipairs(ok and type(resolved) == "table" and resolved or {}) do
      place[d.name] = k
    end
    local every = true
    for k, e in ipairs(PREVIEW.player_pages) do
      entries[k] = {page = e.page, kinds = e.kinds, at = place[e.page] or 0, order = k}
      every = every and place[e.page] ~= nil
    end
    if every then
      table.sort(entries, function(a, b) return a.at < b.at end)
    end
    local out = {}
    for _, e in ipairs(entries) do
      for _, kind in ipairs(e.kinds) do out[#out + 1] = kind end
    end
    for _, kind in ipairs(PREVIEW.last_pages) do out[#out + 1] = kind end
    return out
  end

  -- The pages as {kind, first passive}: a passives page for every `passives_per_page` passives; the «used in» page only
  -- for a build some team holds (`names.used_in`).
  local function pages(set, names)
    local out = {}
    for _, kind in ipairs(kinds()) do
      if kind == "used_in" and (names == nil or names.used_in == nil) then
        -- a saved set of no team: no such page
      elseif kind == "passives" and set.passives ~= nil then
        for first = 1, #set.passives, PREVIEW.passives_per_page do
          out[#out + 1] = {kind = kind, first = first}
        end
      else
        out[#out + 1] = {kind = kind, first = 1}
      end
    end
    return out
  end

  -- The bonus of stat `stat` the items of `equipment` add.
  local function equipment_bonus(equipment, stat)
    local bonus = 0
    for _, item in ipairs(equipment or {}) do
      if item ~= 0 then
        local has, value = call(CMD.EQUIP_PARAM, item, stat)
        if has and type(value) == "number" then
          bonus = bonus + value
        end
      end
    end
    return bonus
  end

  -- The stat radar shows the shown player's stats and the set's (its equipment for the equipment worn); the lines name
  -- both.
  local function stats_page(set, names)
    local T, radar = Board.TRAINING.stats, DETAIL.radar
    local now_equipment = names.equipment()
    local saved, working, lines = {}, {}, {}
    for axis = 0, T.radar_entries - 1 do
      if axis < T.radar_axes then
        local field = T.status_field + axis
        local shown = integer(call(VRFW.commands.CHARA_STATUS, chara, field, true))
        local plain = integer(call(VRFW.commands.CHARA_STATUS, chara, field, true, true))
        local with_set = math.max(0, shown + equipment_bonus(set.equip, axis) - equipment_bonus(now_equipment, axis))
        saved[axis + 1], working[axis + 1] = shown - plain, with_set - plain
        lines[#lines + 1] = text(TEXT.STAT_LINE, {NAME = text(T.names[axis + 1]), SET = with_set, NOW = shown})
      else
        saved[axis + 1], working[axis + 1] = 0, 0
      end
    end
    if type(UpdateCharaParameterGraphNextBeansByCharaStHdl) == "function" then
      Board.radar_show()
      state.radar = true
      local ok, err = pcall(UpdateCharaParameterGraphNextBeansByCharaStHdl, radar.graph, radar.numbers, chara, saved,
        working, radar.base)
      if not ok then
        Board.log("set preview radar", tostring(err))
      end
    end
    return table.concat(lines, "\n"), 0
  end

  local function moves_page(set, names)
    local list, first = {}, 0
    for slot, move in ipairs(set.moves) do
      if move ~= 0 then
        local locked = names.locked ~= nil and names.locked(move, slot)
        list[#list + 1] = locked and grey(text(TEXT.LOCKED, names.move(move))) or names.move(move)
        first = first ~= 0 and first or move
      end
    end
    return #list > 0 and table.concat(list, ", ") or text(TEXT.EMPTY), first
  end

  local function spirit_page(set, names)
    local lines = {}
    for _, half in ipairs({{TEXT.SPIRIT, set.spirit}, {TEXT.MIX, set.mix}}) do
      local line = text(half[1], half[2] ~= 0 and names.move(half[2]) or "-")
      lines[#lines + 1] = half[2] ~= 0 and line or grey(line)
    end
    return table.concat(lines, "\n"), set.spirit ~= 0 and set.spirit or set.mix
  end

  local function equipment_page(set, names)
    local list = {}
    for _, item in ipairs(set.equip) do
      if item ~= 0 then
        list[#list + 1] = names.item(item)
      end
    end
    local lines = {#list > 0 and table.concat(list, ", ") or grey(text(TEXT.EMPTY))}
    if set.role ~= nil then
      lines[#lines + 1] = text(TEXT.ROLE, text(S.roles.names[set.role + 1]))
    end
    return table.concat(lines, "\n"), 0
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

  local function passives_page(set, _, first)
    if set.passives == nil then
      return grey(text(TEXT.KEEPS_PASSIVES)), 0
    end
    local lines = {}
    for k = first, math.min(first + PREVIEW.passives_per_page - 1, #set.passives) do
      local id = set.passives[k]
      lines[#lines + 1] = id ~= 0 and passive_text(id) or grey("---")
    end
    return table.concat(lines, "\n"), 0
  end

  local function custom_passive_page(set, names)
    if set.custom == 0 then
      return grey(text(TEXT.EMPTY)), 0
    end
    return names.item(set.custom) .. "\n" .. passive_text(set.custom), 0
  end

  -- The teams that hold the very same build, one per line (names.used_in()).
  local function used_in_page(_, names)
    local lines = names.used_in()
    return #lines > 0 and table.concat(lines, "\n") or grey(text(TEXT.USED_IN_NONE)), 0
  end

  local DRAW = {stats = stats_page, moves = moves_page, spirit = spirit_page, equipment = equipment_page,
    passives = passives_page, custom_passive = custom_passive_page, used_in = used_in_page}

  -- The moves a plate page draws, { { move, slot } }: the six move slots, or the Spirit and Mix rows.
  local PLATE_MOVES = {
    moves = function(set)
      local out = {}
      for slot = 1, #set.moves do out[#out + 1] = {move = set.moves[slot] or 0, slot = slot} end
      return out
    end,
    spirit = function(set)
      return {{move = set.spirit or 0, slot = Board.SPIRIT_SLOT}, {move = set.mix or 0, slot = Board.SPIRIT_SLOT + 1}}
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
        restore = {nil, S.layers.detail, 0, nil, nil}, locked = locked, lock_color = S.list.grey, empty_text = ""})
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

  -- The first [preview] text_lines lines of `body`; a body without line breaks is wrapped by the panel and shows whole.
  local function text_window(body)
    if not body:find("\n", 1, true) then
      return body
    end
    local lines = {}
    for line in (body .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
    return table.concat(lines, "\n", 1, math.min(#lines, PREVIEW.text_lines))
  end

  --- Hides the preview's radar and build plates (the list closed, or the focus left the saved sets).
  function Board.sets_preview_hide()
    if state.radar then
      state.radar = false
      Board.radar_hide()
    end
    hide_plates(0)
  end

  --- Back to the first page (the list opens).
  function Board.sets_preview_reset()
    state.page = 1
    Board.sets_preview_hide()
  end

  --- Shows page by page saved set `set` named `name` in the detail window; `names` = {move, item, equipment, and for a
  --- team's build locked(move) and used_in() -> lines} are the player sets' readers. Answers the guide words naming the
  --- page and its keys.
  function Board.sets_preview_show(name, set, names)
    local list = pages(set, names)
    state.page = math.max(1, math.min(state.page, #list))
    local page = list[state.page]
    Board.sets_preview_hide()
    local plate = PLATE_MOVES[page.kind]
    local items = {}
    if plate ~= nil then
      local all = plate(set)
      for k = 1, math.min(#all, PLATES.shown) do items[#items + 1] = all[k] end
    end
    local function column(k)
      return PLATES.first[1], PLATES.first[2] + k * PLATES.pitch
    end
    if plate ~= nil and draw_plates(items, names, column, PLATES.scale) then
      Board.sets_panel(text(TEXT.TITLES[page.kind]), "", nil)
    else
      local body, move = DRAW[page.kind](set, names, page.first)
      Board.sets_panel(text(TEXT.TITLES[page.kind]), text_window(body), move)
    end
    return text(TEXT.PAGE, {NAME = name, PAGE = state.page, PAGES = #list}) .. "   " .. PREVIEW.page_glyphs
  end

  -- A summary line: a part's title and what the build keeps there.
  local function summary_line(title, value)
    return text(TEXT.SUMMARY_LINE, {NAME = text(TEXT.TITLES[title]), VALUE = value})
  end

  -- The summary's lines of `set`: worn now (`worn`), the teams that hold the same build, the passives, the custom
  -- passive, the equipment and the role.
  local function summary_lines(set, names, worn)
    local lines = {}
    if worn then
      lines[#lines + 1] = text(TEXT.WORN)
    end
    local used = names.used_in ~= nil and names.used_in() or {}
    if #used > 1 then
      lines[#lines + 1] = text(TEXT.USED_IN_LINE, {DOCKS = table.concat(used, ", ")})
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
    if set.role ~= nil then
      lines[#lines + 1] = text(TEXT.ROLE, text(S.roles.names[set.role + 1]))
    end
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

  --- Turns the page when Left / Right (unless `no_sides`) or L2 / R2 fired this frame: true when it turned.
  function Board.sets_preview_turn(set, names, no_sides)
    local direction = 0
    local sides = not no_sides
    if (sides and Board.sets_key(K.left)) or Board.sets_key(K.preview_previous) then
      direction = -1
    elseif (sides and Board.sets_key(K.right)) or Board.sets_key(K.preview_next) then
      direction = 1
    end
    if direction == 0 then
      return false
    end
    local count = #pages(set, names)
    state.page = (state.page - 1 + direction) % count + 1
    return true
  end
end
set_preview_part()
