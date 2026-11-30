-- The training mode part of victoryroaddeluxe_skill_board_menu, ported from CharacterReforged's skill table: the footer
-- button «Train» turns the board itself into the training of the shown player. The move rows give way to the position
-- row and the eight stat rows (retail equipment plates and bean gauges over one translucent backing), the focused row
-- shows its -1 / +1 key rings and the trade arrows, the detail card shows the focused stat (owner design 2026-11-30):
-- one header row (icon and name, a bar of base / trained / talent / Libertad segments, the total) and under it a grid
-- of the match actions the stat feeds (every mod's VRFW.Character.StatUse, CMND_VRFW_STAT_USE) with the amount each
-- adds at that total. The retail stat radar stays hidden: the rows already show every value, and the radar lay under
-- the card. Rules and storage are the training runtime (CMND_VICTORYROADDELUXE_TRAINING_*);
-- layers: Menus/SkillBoard/training_mode.toml; values: training_mode_layout.toml.
Board.TRAINING = @TRAINING_MODE_LAYOUT@
-- The part runs as its own function so its locals do not count against the screen chunk's 200.
local function training_mode_part()
  local TL = Board.TRAINING
  local L, N = TL.layers, TL.counts
  local CMD = {
    EXIST = @crc:CMND_IS_EXIST_LAYER@, IS_OPEN = @crc:CMND_IS_OPEN_LAYER@, IS_VISIBLE = @crc:CMND_IS_LAYER_VISIBLE@,
    LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@, PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@,
    MESH = @crc:CMND_SET_MESH_VISIBLE@, IS_MESH = @crc:CMND_IS_MESH_VISIBLE@, TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, TEXT_GET = @crc:CMND_TEXT_GET@,
    TEXT_WIDTH = @crc:CMND_GET_MENU_TEXT_RECT_SIZE@, MODEL_ALPHA = @crc:CMND_SET_LAYER_MODEL_ALPHA@,
    MESH_GLOBAL = @crc:CMND_GET_MESH_GLOBAL_POSITION@, LOCAL_POS = @crc:CMND_SET_LAYER_LOCAL_POS@,
    LOCAL_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@, GROUP_INDEX = @crc:CMND_GET_GROUP_INDEX@,
    PRIM_INDEX = @crc:CMND_SEARCH_PRIM_INDEX@, CURSOR = @crc:CMND_SET_CURSOR_LOCATOR@,
    CHARA_NAME = @crc:CMND_GET_CHARA_NAME_TEXT@, SOUND = @crc:CMND_SND_PLAY_SE@,
    NUMBERS_VISIBLE = 551395392,    -- (layer, instance, visible): every number primitive of the instance
  }
  local RUNTIME = {
    INFO = @crc:CMND_VICTORYROADDELUXE_TRAINING_INFO@,           -- (handle, fresh) -> ok, free points, available, level, position, dirty, rule
    STAT = @crc:CMND_VICTORYROADDELUXE_TRAINING_STAT@,           -- (handle, stat) -> ok, value, base, bonus, delta, committed, min, max, partner 1, partner 2
    SET = @crc:CMND_VICTORYROADDELUXE_TRAINING_SET@,             -- (handle, stat, target) -> reached, stop word, delta reached
    COMMIT = @crc:CMND_VICTORYROADDELUXE_TRAINING_COMMIT@,       -- (handle) -> ok, reason
    CANCEL = @crc:CMND_VICTORYROADDELUXE_TRAINING_CANCEL@,       -- (handle | 0 = every player) -> ok
    RESET = @crc:CMND_VICTORYROADDELUXE_TRAINING_RESET@,         -- (handle) -> ok, available
    POSITION = @crc:CMND_VICTORYROADDELUXE_TRAINING_POSITION@,   -- (handle) -> ok, chosen, main, sub, trained, next, previous
    SET_POSITION = @crc:CMND_VICTORYROADDELUXE_TRAINING_SET_POSITION@,   -- (handle, position) -> ok, available
    STAT_USE = @crc:CMND_VRFW_STAT_USE@,                         -- (stat, k) -> true, text, figure, atlas, icon | false
  }
  local K = Board.SETS.keys
  local POSITION_ROW = 0
  local ON_POSITION = -1          -- the selection while the position row has the focus
  -- The mode's state: whether it is on, the shown player, his info, stats and positions, the selected stat, the row to
  -- stat map, the bar scale, the hold counters, the open instances, the board layers it covered.
  local M = {on = false, handle = 0, name = "", info = {ok = false}, stats = {}, position = {ok = false},
    selected = 0, map = {}, scale = nil, hint = nil, big_steps = false, frame = 0, last_direction = 0,
    last_frame = -100, repeats = 0, ready = {}, gauge_icon = {}, cursor_at = nil, covered = nil, dark_icons = nil,
    saved_notice = false, uses_at = nil, uses_over = {}, uses_logged = {}}
  local counts = {[L.panel] = 1, [L.row] = N.rows, [L.gauge] = N.rows, [L.arrow] = 2 * N.arrow_rows,
    [L.keys] = N.keys, [L.card] = 1, [L.talent] = N.rows}
  local priorities = {[L.panel] = TL.priority.panel, [L.row] = TL.priority.row, [L.gauge] = TL.priority.gauge,
    [L.arrow] = TL.priority.arrow, [L.keys] = TL.priority.keys, [L.card] = TL.priority.card,
    [L.talent] = TL.priority.talent}
  counts[L.head], priorities[L.head] = #TL.head.segments + 2, TL.priority.head      -- segments, outline, total ([head])
  counts[L.use_line], priorities[L.use_line] = TL.uses.columns * TL.uses.rows, TL.priority.use   -- the use cells ([uses])

  local function exists(layer)
    return funcLuaMenuCommand(CMD.EXIST, layer) == true
  end

  local function ready(layer, instance)
    return (M.ready[layer] or {})[instance] == true
  end

  local function show(layer, instance, visible)
    funcLuaMenuCommand(CMD.LAYER_VISIBLE, layer, instance, visible == true)
  end

  local function node_at(layer, instance, node, x, y)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, layer, instance, node, 0, x)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, layer, instance, node, 1, y)
  end

  local function node_size(layer, instance, node, width, height)
    funcLuaMenuCommand(VRFW.commands.NODE_SIZE, layer, instance, node, width, height)
  end

  local function alpha(layer, instance, value)
    VRFW.host.try_menu_command(CMD.MODEL_ALPHA, layer, instance, 0, value)
  end

  local function sound(id)
    funcLuaCommand(CMD.SOUND, id)
  end

  -- The global position of `node` on instance `instance` of `layer`, or nil.
  local function global_position(layer, instance, node)
    local ok, x, y = VRFW.host.try_menu_command(CMD.MESH_GLOBAL, layer, instance, node)
    if ok and type(x) == "number" and type(y) == "number" then
      return x, y
    end
    return nil
  end

  local function integer(v)
    return type(v) == "number" and math.floor(v + 0.5) or 0
  end

  local function text(id, a, b)
    return Board.sets_text(id, {VALUE = a, A = a, B = b})
  end

  local function stat_name(stat)
    local id = TL.stats.names[stat + 1]
    return id ~= nil and Board.sets_text(id) or ""
  end

  local function position_name(code)
    local id = TL.positions.names[code]
    return id ~= nil and Board.sets_text(id) or ""
  end

  -- The value shown and edited: the base stat with the working training (no equipment, beans or board).
  local function working_value(s)
    return s.base + s.delta
  end

  local function saved_value(s)
    return s.base + s.committed
  end

  -- The shown values of stat entry `s` of stat `stat` (read_stats): the working, saved and highest values after the
  -- unconditional Talents of the moves he carries (VictoryRoadDeluxe.page.static_stat, the player page's own piece;
  -- owner 2026-11-28). The edits, the pairs and the Freedom stay on the trained values above: a talent spends no point.
  local function final_values(stat, s, moves)
    local page = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe.page or nil
    local trained, saved = working_value(s), saved_value(s)
    if type(page) ~= "table" or page.static_stat == nil then
      return trained, saved, s.base + s.max
    end
    return page.static_stat(stat, trained, moves), page.static_stat(stat, saved, moves),
      page.static_stat(stat, s.base + s.max, moves)
  end

  local function stat_of(row)
    return M.map[row]
  end

  local function row_of(stat)
    for row = 1, N.stat_rows do
      if M.map[row] == stat then
        return row
      end
    end
    return 1
  end

  -- ---------------------------------------------------------------------------------------------------------- data
  local function read_positions()
    local ok, chosen, main, sub, trained, following
    if M.info.ok then
      ok, chosen, main, sub, trained, following = VRFW.host.command(RUNTIME.POSITION, M.handle)
    end
    M.position = {ok = ok == true, chosen = integer(chosen), main = integer(main), sub = integer(sub),
      trained = trained == true, following = integer(following)}
    M.position.switchable = M.position.ok and M.position.following ~= 0 and M.position.following ~= M.position.chosen
  end

  local function read_info()
    local ok, total, available, level, position, dirty, rule = VRFW.host.command(RUNTIME.INFO, M.handle, 0)
    M.info = {ok = ok == true, reason = ok ~= true and total or nil, total = integer(total),
      available = integer(available), level = integer(level), position = integer(position), dirty = dirty == true,
      pool = rule == TL.runtime.pool_rule}
    read_positions()
  end

  -- The rows show the stat slots in engine order that have a counterpart (the retired slot has none); without an
  -- answer for exactly one slot per row, the layout's rows.
  local function build_map()
    local map, row = {}, 1
    for stat = 0, TL.stats.slots - 1 do
      local s = M.stats[stat]
      if s ~= nil and (s.partner1 >= 0 or s.partner2 >= 0) and row <= N.stat_rows then
        map[row] = stat
        row = row + 1
      end
    end
    if row ~= N.stat_rows + 1 then
      map = {}
      for k, stat in ipairs(TL.stats.fallback_rows) do
        map[k] = stat
      end
    end
    M.map = map
  end

  local function read_stats()
    M.stats = {}
    local page = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe.page or nil
    local moves = type(page) == "table" and page.carried_moves ~= nil and page.carried_moves(M.handle) or {}
    for stat = 0, TL.stats.slots - 1 do
      local ok, _, base, bonus, delta, committed, min, max, partner1, partner2 =
        VRFW.host.command(RUNTIME.STAT, M.handle, stat)
      if ok == true then
        M.stats[stat] = {base = integer(base), bonus = integer(bonus), delta = integer(delta),
          committed = integer(committed), min = integer(min), max = integer(max), partner1 = integer(partner1),
          partner2 = integer(partner2)}
      else
        M.stats[stat] = {base = 0, bonus = 0, delta = 0, committed = 0, min = 0, max = 0, partner1 = -1, partner2 = -1}
      end
      local s = M.stats[stat]
      s.final, s.final_saved, s.final_top = final_values(stat, s, moves)
    end
    build_map()
  end

  -- The counterpart a raise of stat `stat` drains next (of two, the one with the higher trained base), or nil.
  local function partner(stat)
    local s = M.stats[stat]
    if M.info.pool or s == nil then
      return nil
    end
    local best = nil
    for _, p in ipairs({s.partner1, s.partner2}) do
      local q = p >= 0 and M.stats[p] or nil
      if q ~= nil and (best == nil or working_value(q) > working_value(M.stats[best])) then
        best = p
      end
    end
    return best
  end

  local function is_partner(stat)
    local s = M.stats[M.selected]
    return not M.info.pool and s ~= nil and (s.partner1 == stat or s.partner2 == stat)
  end

  local function row_alpha(stat)
    if M.info.pool or M.selected == ON_POSITION or stat == M.selected or is_partner(stat) then
      return 1.0
    end
    return TL.row.dim_alpha
  end

  local function load_player(fresh)
    M.handle = chara
    M.hint = nil
    local name = VRFW.host.command(CMD.CHARA_NAME, M.handle)
    M.name = type(name) == "string" and name or ""
    VRFW.host.command(RUNTIME.INFO, M.handle, fresh and 1 or 0)
    read_info()
    M.stats = {}
    if M.info.ok then
      read_stats()
    else
      build_map()
    end
    Board.log("training mode player", VRFW.ids.hex_text(M.handle), "ok", tostring(M.info.ok), "free",
      M.info.available, "of", M.info.total, "pool", tostring(M.info.pool), tostring(M.info.reason or ""))
  end

  -- The bar scale of the eight rows: it only grows while a player is shown (`reset` starts it again).
  local function update_scale(reset)
    local S, top = TL.scale, 0
    for stat = 0, TL.stats.slots - 1 do
      local s = M.stats[stat]
      if s ~= nil then
        top = math.max(top, s.final, s.final_saved)
      end
    end
    local want = math.max(S.floor, math.ceil(top * S.headroom / S.step) * S.step)
    if reset or M.scale == nil or want > M.scale then
      M.scale = want
    end
  end

  -- --------------------------------------------------------------------------------------------------- the board
  -- The board's rows, cursor, footer button, «Player sets» button and role medal make way for the mode (each layer's
  -- visibility is kept and given back on exit).
  local function cover(on)
    if on then
      local items = {}
      for row = 0, Board.ROWS - 1 do
        items[#items + 1] = {L_ROW, row}
      end
      items[#items + 1] = {L_CURSOR, 0}
      items[#items + 1] = {L_BTN, 0}
      items[#items + 1] = {Board.SETS.layers.button, 0}
      M.covered = {}
      for _, item in ipairs(items) do
        if exists(item[1]) then
          local visible = funcLuaMenuCommand(CMD.IS_VISIBLE, item[1], item[2])
          M.covered[#M.covered + 1] = {item[1], item[2], visible ~= false}
          show(item[1], item[2], false)
        end
      end
      -- The row plates and their badge slots follow the list rows.
      Board.rows_cover(true)
      Board.sync_plates()
      Board.sets_clear_hover()
      Board.sets_cover_changed(true)
    elseif M.covered ~= nil then
      for _, item in ipairs(M.covered) do
        show(item[1], item[2], item[3])
      end
      M.covered = nil
      Board.rows_cover(false)
      Board.sync_plates()
      Board.sets_cover_changed(false)
    end
  end

  -- After a player change the board redraws its rows: the covered ones are hidden again.
  local function keep_covered()
    for _, item in ipairs(M.covered or {}) do
      if item[1] ~= L_CURSOR then
        show(item[1], item[2], false)
      end
    end
  end

  local function open_all()
    Board.sets_open_layer(L.panel, 0)
    for layer, count in pairs(counts) do
      if layer ~= L.panel then
        for instance = 0, count - 1 do
          Board.sets_open_layer(layer, instance)
        end
      end
    end
  end

  local function hide_all()
    for layer, count in pairs(counts) do
      if exists(layer) then
        for instance = 0, count - 1 do
          if funcLuaMenuCommand(CMD.IS_OPEN, layer, instance) then
            show(layer, instance, false)
          end
        end
      end
    end
  end

  -- The screen's arrow cursor on the focused row (`on`) or given back to the board's rows.
  local function cursor(on)
    local label, count = Board.SETS.list.cursor, N.rows
    local at = nil
    if on then
      at = M.selected == ON_POSITION and POSITION_ROW or row_of(M.selected)
      show(L_CURSOR, 0, true)
    end
    if at == M.cursor_at then
      return
    end
    if on and M.cursor_at == nil then
      funcLuaMenuCommand(CMD.CURSOR, L_ROW, label, Board.ROWS + 1, Board.ROWS + 1)
    end
    M.cursor_at = at
    funcLuaMenuCommand(CMD.CURSOR, L.row, label, at or count, count)
  end

  -- ----------------------------------------------------------------------------------------------------- the rows
  -- A stat row: the plate cut to the name, the focus frame on the focused row.
  local function draw_row(row)
    local R, stat = TL.row, stat_of(row)
    if stat == nil or not ready(L.row, row) then
      return
    end
    for k, locator in ipairs(R.list_locators) do
      funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L.row, locator, k == 1, row)
    end
    for _, mesh in ipairs(R.hidden_meshes) do
      funcLuaMenuCommand(CMD.MESH, L.row, mesh, false, row)
    end
    -- the plate cut to the name, and the focus frame exactly over it (the retail frame is the full plate's size)
    local box = R.plate_box
    for _, node in ipairs({R.plate, R.focus}) do
      node_at(L.row, row, node, box[1], box[2])
      node_size(L.row, row, node, box[3], box[4])
    end
    funcLuaMenuCommand(CMD.MESH, L.row, R.focus, stat == M.selected, row)
    funcLuaMenuCommand(CMD.MESH, L.row, R.plate, true, row)
    funcLuaMenuCommand(VRFW.commands.TEXT_STYLE, L.row, row, R.text, R.style)
    funcLuaMenuCommand(CMD.TEXT, L.row, R.text, stat_name(stat), row)
    alpha(L.row, row, row_alpha(stat))
    show(L.row, row, true)
  end

  -- The number of characters of a UTF-8 text (continuation bytes not counted).
  local function char_count(s)
    local n = 0
    for k = 1, #s do
      local b = string.byte(s, k)
      if b < 128 or b >= 192 then
        n = n + 1
      end
    end
    return n
  end

  -- The engine's width of `s` in the position row's text node (row units), or nil.
  local function text_width(s)
    local ok, width = VRFW.host.try_menu_command(CMD.TEXT_WIDTH, L.row, POSITION_ROW, TL.row.text, s)
    width = ok and tonumber(width) or nil
    return (width ~= nil and width > 0) and width or nil
  end

  -- The game's position badge of position code `code` (the one the player card shows), or nil.
  local function position_sprite(code)
    local icon_type = VRFW.chara_icons.ICON_TYPE[code]
    if icon_type == nil or type(GetSoccerCharaPositionIconByPosIconType) ~= "function" then
      return nil
    end
    local ok, sprite = pcall(GetSoccerCharaPositionIconByPosIconType, icon_type)
    return (ok and type(sprite) == "number" and sprite ~= 0) and sprite or nil
  end

  -- The position row: «Position: ← [badge] →» centred over the stat column, the badge in a gap of spaces, the arrows
  -- only when the player has another position to switch to.
  local function draw_position_row()
    local R, P, row = TL.row, TL.position_row, POSITION_ROW
    if not ready(L.row, row) then
      return
    end
    if not (M.info.ok and M.position.ok) then
      show(L.row, row, false)
      return
    end
    for k, locator in ipairs(R.list_locators) do
      funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L.row, locator, k == 1, row)
    end
    for _, mesh in ipairs(R.hidden_meshes) do
      funcLuaMenuCommand(CMD.MESH, L.row, mesh, false, row)
    end
    funcLuaMenuCommand(CMD.MESH, L.row, R.focus, false, row)
    funcLuaMenuCommand(CMD.MESH, L.row, R.plate, false, row)
    funcLuaMenuCommand(VRFW.commands.TEXT_STYLE, L.row, row, R.text, R.style)
    local sprite = position_sprite(M.position.chosen)
    local label = Board.sets_text(TL.texts.position_label)
    local wide, narrow = text_width("x x"), text_width("xx")
    local space = (wide ~= nil and narrow ~= nil and wide > narrow) and (wide - narrow) or P.space_width
    local function width(s)
      return text_width(s) or P.char_width * char_count(s)
    end
    local icon_width, icon_height = P.icon_size[1], P.icon_size[2]
    local gap = sprite ~= nil and string.rep(" ", math.ceil((icon_width + 2 * P.icon_pad) / space))
      or (" " .. position_name(M.position.chosen) .. " ")
    local gap_width = sprite ~= nil and #gap * space or width(gap)
    local line, before = label .. " ", width(label) + space
    if M.position.switchable then
      line, before = line .. P.arrow_left, before + width(P.arrow_left)
    end
    line = line .. gap
    local total = before + gap_width
    if M.position.switchable then
      line, total = line .. P.arrow_right, total + width(P.arrow_right)
    end
    local lead = math.max(0, math.floor((P.centre_x - P.text_x - total / 2) / space + 0.5))
    local left = P.text_x + lead * space
    M.position.line_left, M.position.line_right = left, left + total
    funcLuaMenuCommand(CMD.TEXT, L.row, R.text, string.rep(" ", lead) .. line, row)
    if sprite ~= nil then
      funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L.row, VRFW.crc32(VRFW.atlases.POSITION_ICONS), sprite, P.icon_slot, 0,
        row)
      node_at(L.row, row, P.icon_mesh, left + before + (gap_width - icon_width) / 2, P.line_dy + icon_height / 2)
      node_size(L.row, row, P.icon_mesh, icon_width, icon_height)
      funcLuaMenuCommand(CMD.MESH, L.row, P.icon_mesh, true, row)
    end
    alpha(L.row, row, M.selected == ON_POSITION and 1.0 or P.dim_alpha)
    show(L.row, row, true)
  end

  -- The key ring glyph of key ring `ring` (0 the -1 key on the left, 1 the +1 key on the right) at x, y.
  local function place_key_ring(ring, x, y)
    local R = TL.key_rings
    local glyph = VRFW.host.command(CMD.TEXT_GET, ring == 0 and R.glyph_left or R.glyph_right)
    funcLuaMenuCommand(CMD.TEXT, L.keys, R.text, type(glyph) == "string" and glyph or "", ring)
    funcLuaMenuCommand(VRFW.commands.GROUP_RATE, L.keys, R.rate, 0, 0, ring)
    funcLuaMenuCommand(CMD.LOCAL_SCALE, L.keys, R.scale, R.scale, 1, ring)
    funcLuaMenuCommand(CMD.LOCAL_POS, L.keys, x, y, 0, ring)
  end

  -- The position row's key rings beside the position line (hidden when it can not be switched).
  local function draw_position_keys()
    if not exists(L.keys) then
      return
    end
    local x, y = global_position(L.gauge, POSITION_ROW, TL.gauge.origin)
    local visible = x ~= nil and M.info.ok and M.position.switchable
    local row_x = visible and x - TL.gauge.origin_x or 0
    local gap = TL.position_row.key_gap
    for ring = 0, N.keys - 1 do
      if ready(L.keys, ring) then
        if visible then
          local at = ring == 0 and (M.position.line_left or 0) - gap or (M.position.line_right or 0) + gap
          place_key_ring(ring, row_x + at, y + TL.position_row.line_dy)
        end
        show(L.keys, ring, visible)
      end
    end
  end

  -- The focused stat row's key rings, placed from its gauge's origin node.
  local function draw_keys(row)
    if not exists(L.keys) then
      return
    end
    local x, y = global_position(L.gauge, row, TL.gauge.origin)
    if x == nil then
      return
    end
    local R = TL.key_rings
    for ring = 0, N.keys - 1 do
      if ready(L.keys, ring) then
        place_key_ring(ring, x + (ring == 0 and R.left_dx or R.right_dx), y + R.dy)
        show(L.keys, ring, M.info.ok)
      end
    end
  end

  -- ---------------------------------------------------------------------------------------------------- the gauges
  local function set_number(row, number, value, visible)
    local index = funcLuaMenuCommand(CMD.PRIM_INDEX, L.gauge, row, number)
    if index ~= nil then
      funcLuaMenuCommand(VRFW.commands.PRIM_VALUE, L.gauge, row, index, value, true)
    end
    funcLuaMenuCommand(VRFW.commands.PRIM_VISIBLE, L.gauge, row, number, visible)
  end

  -- The dark copy of retail stat icon `icon` (a sprite of the mod's atlas), or nil when it has none.
  local function dark_icon(icon)
    if M.dark_icons == nil then
      local I = TL.icons
      M.dark_icons = {}
      for n = 1, I.retail_count do
        local name = string.format(I.retail_format, n)
        M.dark_icons[VRFW.crc32(name)] = VRFW.crc32(I.dark_prefix .. name)
      end
    end
    return M.dark_icons[icon]
  end

  -- The stat icon of gauge `row` (the dark copy of the retail glyph; a stat without a glyph shows none), set only when
  -- the row's stat changes or the layer was opened again.
  local function gauge_icon(row, stat)
    local G = TL.gauge
    if M.gauge_icon[row] == stat then
      return
    end
    M.gauge_icon[row] = stat
    local ok, icon = false, 0
    if stat < TL.icons.retail_count then
      ok, icon = pcall(MENU_DEF.GetStatusParamIconName, stat)
    end
    if not ok or type(icon) ~= "number" or icon == 0 then
      funcLuaMenuCommand(CMD.MESH, L.gauge, G.icon_mesh, false, row)
      return
    end
    local dark = dark_icon(icon)
    if dark ~= nil then
      funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L.gauge, TL.atlas.own, dark, G.icon_slot, 0, row)
    else
      funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L.gauge, G.icon_atlas, icon, G.icon_slot, 0, row)
    end
    funcLuaMenuCommand(CMD.MESH, L.gauge, G.icon_mesh, true, row)
  end

  -- The column's backing (gauge instance 0): only its navy pill shows, stretched over the eight stat rows.
  local function draw_backing()
    local G, B, row = TL.gauge, TL.backing, POSITION_ROW
    if not ready(L.gauge, row) then
      return
    end
    local last = N.rows - 1
    local _, top = global_position(L.gauge, 0, G.origin)
    local _, bottom = global_position(L.gauge, last, G.origin)
    if not (M.info.ok and top ~= nil and bottom ~= nil and top ~= bottom) then
      show(L.gauge, row, false)
      return
    end
    local pitch = math.abs(top - bottom) / last / G.scale
    local height = TL.row.plate_box[4] / G.scale
    funcLuaMenuCommand(CMD.MESH, L.gauge, G.icon_mesh, false, row)
    funcLuaMenuCommand(CMD.MESH, L.gauge, G.slash, false, row)
    for _, number in ipairs({G.number_current, G.number_next, G.number_max}) do
      set_number(row, number, 0, false)
    end
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, L.gauge, row, G.bar, 0, B.parked_x)
    funcLuaMenuCommand(CMD.MESH, L.gauge, G.pill, true, row)
    node_at(L.gauge, row, G.pill, (B.x0 - G.origin_x) / G.scale, (row - 1) * pitch + height / 2)
    node_size(L.gauge, row, G.pill, (B.x1 - B.x0) / G.scale, (N.stat_rows - 1) * pitch + height)
    alpha(L.gauge, row, 1.0)
    show(L.gauge, row, true)
  end

  -- The carried Talents' part of row `row`'s bar ([talent]): from the trained value to the final one at the bar's end,
  -- on the talent layer's instance of the row (the gauge's bar node, only its track quad in the talent sprite); hidden
  -- when the talents add nothing.
  local function draw_talent(row)
    local T, G = TL.talent, TL.gauge
    if not ready(L.talent, row) then
      return
    end
    local stat = stat_of(row)
    local s = stat ~= nil and M.stats[stat] or nil
    local trained = s ~= nil and math.max(0, working_value(s)) or 0
    if s == nil or not M.info.ok or not M.on or s.final <= trained then
      show(L.talent, row, false)
      return
    end
    local r0 = math.max(0, math.min(1, trained / M.scale))
    local r1 = math.max(0, math.min(1, s.final / M.scale))
    for _, mesh in ipairs(T.hidden) do
      funcLuaMenuCommand(CMD.MESH, L.talent, mesh, false, row)
    end
    funcLuaMenuCommand(CMD.NUMBERS_VISIBLE, L.talent, row, false)
    local stretch_x = (G.bar_x[2] - G.bar_x[1]) / G.track_size[1]
    local stretch_y = G.bar_height / G.track_size[2]
    node_at(L.talent, row, G.bar, G.bar_x[1] - G.track_at[1] * stretch_x, G.bar_top - G.track_at[2] * stretch_y)
    node_size(L.talent, row, G.bar, stretch_x, stretch_y)
    node_at(L.talent, row, T.quad, T.fill_at[1] + T.fill_w * r0, T.fill_at[2] - (G.track_size[2] - T.height) / 2)
    node_size(L.talent, row, T.quad, math.max(T.fill_w * (r1 - r0), 0), T.height)
    funcLuaMenuCommand(CMD.MESH, L.talent, T.quad, true, row)
    alpha(L.talent, row, row_alpha(stat))
    show(L.talent, row, true)
  end

  -- A stat gauge: icon, «value / max» (the green next number when raised), the bar (its red part the lowered value).
  local function draw_gauge(row)
    if row == POSITION_ROW then
      return draw_backing()
    end
    local G, stat = TL.gauge, stat_of(row)
    local s = stat ~= nil and M.stats[stat] or nil
    if not ready(L.gauge, row) then
      return
    end
    if s == nil or not M.info.ok then
      show(L.gauge, row, false)
      pcall(draw_talent, row)
      return
    end
    local value, saved, top = s.final, s.final_saved, s.final_top
    set_number(row, G.number_current, math.max(0, value), value <= saved)
    set_number(row, G.number_next, math.max(0, value), value > saved)
    set_number(row, G.number_max, math.max(0, top), true)
    local rate = math.max(0, math.min(1, value / M.scale))
    local rate_saved = math.max(0, math.min(1, saved / M.scale))
    funcLuaMenuCommand(VRFW.commands.GROUP_RATE, L.gauge, G.rate, 0, rate, row, false, G.rate_group)
    funcLuaMenuCommand(VRFW.commands.GROUP_RATE, L.gauge, G.rate_lowered, 0, math.max(rate, rate_saved), row, false,
      G.rate_group)
    alpha(L.gauge, row, row_alpha(stat))
    gauge_icon(row, stat)
    funcLuaMenuCommand(CMD.MESH, L.gauge, G.pill, false, row)
    local stretch_x = (G.bar_x[2] - G.bar_x[1]) / G.track_size[1]
    local stretch_y = G.bar_height / G.track_size[2]
    node_at(L.gauge, row, G.bar, G.bar_x[1] - G.track_at[1] * stretch_x, G.bar_top - G.track_at[2] * stretch_y)
    node_size(L.gauge, row, G.bar, stretch_x, stretch_y)
    node_at(L.gauge, row, G.icon_mesh, (TL.row.plate_box[1] + G.icon_pad - G.origin_x) / G.scale, G.icon_y)
    for _, move in ipairs(G.moves) do
      node_at(L.gauge, row, move.node, move.at[1], move.at[2])
    end
    show(L.gauge, row, true)
    pcall(draw_talent, row)
    if stat == M.selected then
      pcall(draw_keys, row)
    end
  end

  -- ---------------------------------------------------------------------------------------------------- the arrows
  -- The trade: the raise arrow on the focused stat's row, the drain arrow on the row of the counterpart a raise takes
  -- from (none under the pool rule or without a counterpart).
  local function arrows_wanted()
    local want = {}
    if not M.on or not M.info.ok or M.stats[M.selected] == nil then
      return want
    end
    want[row_of(M.selected)] = true
    local p = partner(M.selected)
    if p ~= nil and stat_of(row_of(p)) == p then
      want[N.arrow_rows + row_of(p)] = true
    end
    return want
  end

  local function draw_arrow(instance, want)
    local A = TL.arrows
    if not ready(L.arrow, instance) then
      return
    end
    if not (want or arrows_wanted())[instance] then
      show(L.arrow, instance, false)
      return
    end
    local up = instance < N.arrow_rows
    VRFW.host.try_menu_command(CMD.NUMBERS_VISIBLE, L.arrow, instance, false)
    for _, style in ipairs(A.number_styles) do
      funcLuaMenuCommand(VRFW.commands.PRIM_VISIBLE, L.arrow, instance, style, false)
    end
    funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L.arrow, A.number, false, instance)
    for _, side in ipairs(A.sides) do
      funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L.arrow, side, false, instance)
    end
    funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L.arrow, up and A.up or A.down, true, instance)
    local sprite = up and A.up_sprite or A.down_sprite
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L.arrow, A.atlas, sprite[1], sprite[2], 0, instance)
    show(L.arrow, instance, true)
  end

  local function draw_arrows()
    if not exists(L.arrow) then
      return
    end
    local want = arrows_wanted()
    for instance = 0, counts[L.arrow] - 1 do
      draw_arrow(instance, want)
    end
  end

  -- ----------------------------------------------------------------------------------------------- the detail card
  -- Hides the move parts of the detail window the stat card leaves out, or (`on`) gives them back. The meshes are
  -- per-move tags and gauge pips the window's fill shows only for a move that has them (override, long shot, the cost's
  -- pips): the first hide keeps each mesh's visibility and the give-back sets exactly that again, never a blanket show
  -- (a shown «override» tag stayed on every move's detail after the training).
  local function card_move_parts(on)
    local C, layer = TL.card, Board.MOVE_DETAIL_LAYER
    local meshes = {}
    for _, mesh in ipairs(C.hidden_meshes) do
      meshes[#meshes + 1] = mesh
    end
    for k = 1, C.tension_count do
      meshes[#meshes + 1] = VRFW.crc32(string.format(C.tension_format, k))
    end
    if not on and M.card_meshes == nil then
      M.card_meshes = {}
      for _, mesh in ipairs(meshes) do
        M.card_meshes[mesh] = funcLuaMenuCommand(CMD.IS_MESH, layer, mesh, 0) == true
      end
    end
    local kept = M.card_meshes
    if on then
      if kept == nil then
        return                                   -- nothing hidden since the last give-back
      end
      M.card_meshes = nil
    end
    for _, locator in ipairs(C.hidden_locators) do
      funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, layer, locator, on, 0)
    end
    for _, mesh in ipairs(meshes) do
      funcLuaMenuCommand(CMD.MESH, layer, mesh, on and kept[mesh] == true, 0)
    end
    for _, node in ipairs(C.hidden_texts) do
      funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, layer, node, on, 0)
    end
    for _, number in ipairs(C.hidden_numbers) do
      funcLuaMenuCommand(VRFW.commands.PRIM_VISIBLE, layer, 0, number, on)
    end
  end

  -- The card's geometry: the detail locator placed so the name lands right of the icon, the band and icon placed back
  -- from it (`on`), or the window's own joints again. The window's flavour text stays empty while the card shows.
  local function card_layout(on)
    local C, layer = TL.card, Board.MOVE_DETAIL_LAYER
    local locator_x = C.x0 + C.pad + C.icon + C.gap - C.name_x
    if on then
      local base, places = DETAIL.layers.base, DETAIL.places
      node_at(base, 0, places.detail_locator, locator_x, places.detail.compact[2])
    end
    for _, band in ipairs(C.bands) do
      local d = C.band_default
      node_at(layer, 0, band, on and C.x0 - locator_x or d[1], on and C.band_y or d[2])
      node_size(layer, 0, band, on and C.x1 - C.x0 or d[3], on and C.band_height or d[4])
    end
    local icon = on and {C.x0 + C.pad - locator_x, C.icon_y, C.icon, C.icon} or C.icon_default
    node_at(layer, 0, C.icon_mesh, icon[1], icon[2])
    node_size(layer, 0, C.icon_mesh, icon[3], icon[4])
    local name = on and C.name_at or C.name_default
    node_at(layer, 0, C.name, name[1], name[2])
    node_size(layer, 0, C.name, name[3], name[4])
    funcLuaMenuCommand(CMD.TEXT, layer, C.flavor, "", 0)
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, layer, C.flavor, not on, 0)
  end

  -- The host's white card under the stat card (CharacterReforged's EVT_PPG_HOST.card): the card instance's pill from the
  -- header's top-left over the card's width and height, placed from the instance's origin node (both in global units).
  local function draw_white_card()
    local C, G = TL.card, TL.gauge
    if not (exists(L.card) and ready(L.card, 0)) then
      return
    end
    -- With the right page's own card (the player page's band body, as on CharacterReforged) this card stays hidden:
    -- one card under the stat card is enough.
    if Board.page_card_present() then
      show(L.card, 0, false)
      return
    end
    local band_x, band_y = global_position(Board.MOVE_DETAIL_LAYER, 0, C.bands[1])
    local origin_x, origin_y = global_position(L.card, 0, G.origin)
    if band_x == nil or origin_x == nil then
      show(L.card, 0, false)
      return
    end
    funcLuaMenuCommand(CMD.MESH, L.card, G.icon_mesh, false, 0)
    funcLuaMenuCommand(CMD.MESH, L.card, G.slash, false, 0)
    funcLuaMenuCommand(CMD.NUMBERS_VISIBLE, L.card, 0, false)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, L.card, 0, G.bar, 0, TL.backing.parked_x)
    funcLuaMenuCommand(CMD.MESH, L.card, G.pill, true, 0)
    node_at(L.card, 0, G.pill, band_x - origin_x, band_y - origin_y)
    node_size(L.card, 0, G.pill, C.x1 - C.x0, C.white_card_height)
    show(L.card, 0, true)
  end

  -- A text of the card in style `style` and colour `colour` (the card's header, segments and cells are the mod's own
  -- sprites, the same in every theme, so its texts take fixed colours: [card_text]).
  local function card_text(layer, instance, node, line, style, colour)
    if style ~= nil then                         -- nil: the node keeps its own style
      funcLuaMenuCommand(VRFW.commands.TEXT_STYLE, layer, instance, node, style)
    end
    funcLuaMenuCommand(CMD.TEXT, layer, node, line, instance)
    funcLuaMenuCommand(VRFW.commands.TEXT_COLOUR, layer, instance, node, true, colour)
  end

  -- A text box: node `node` of `layer`'s `instance` at (x, y) from the instance's origin (screen px, y down), w x h.
  local function text_box(layer, instance, node, x, y, w, h)
    node_at(layer, instance, node, x, -y)
    node_size(layer, instance, node, w, h)
  end

  -- A number as the game writes it: rounded to `decimals`, no trailing zeros.
  local function figure_text(value, decimals)
    local scale = 10 ^ decimals
    return string.format(TL.uses.figure_format, math.floor(value * scale + 0.5) / scale)
  end

  -- The parts of a card object (a copy of the retail equipment plate): its `shown` locators on, the rest of its
  -- locators, the `hidden` meshes off.
  local function card_object_parts(layer, instance, P)
    for _, locator in ipairs(TL.row.list_locators) do
      local on = false
      for _, shown in ipairs(P.shown_locators) do
        on = on or shown == locator
      end
      funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, layer, locator, on, instance)
    end
    for _, mesh in ipairs(P.hidden_meshes) do
      funcLuaMenuCommand(CMD.MESH, layer, mesh, false, instance)
    end
  end

  -- ------------------------------------------------------------------------------------------- the header's bar
  -- The head instances ([head]): one per segment, then the gold outline, then the total.
  local function outline_instance()
    return #TL.head.segments
  end

  local function total_instance()
    return #TL.head.segments + 1
  end

  -- The left edges and widths of the bar's segments: `values[k]` a number (shown) or false (gone). A shown segment
  -- takes its value's share of `width`, never under `min`: a segment whose share is under it takes `min` and the
  -- others share what is left in proportion to their values (equally when they are all zero), until none is under it.
  local function segment_widths(values, width, min)
    local fixed, share = {}, {}
    while true do
      local left, sum, free = width, 0, 0
      for k = 1, #values do
        if values[k] and fixed[k] then
          left = left - min
        elseif values[k] then
          sum, free = sum + values[k], free + 1
        end
      end
      local grew = false
      for k = 1, #values do
        if values[k] and fixed[k] then
          share[k] = min
        elseif values[k] then
          share[k] = sum > 0 and left * values[k] / sum or left / free
          if share[k] < min then
            fixed[k], grew = true, true
          end
        end
      end
      if not grew then
        break
      end
    end
    local xs, ws, at = {}, {}, 0
    for k = 1, #values do
      if values[k] then
        local x = math.floor(at + 0.5)
        at = at + share[k]
        xs[k], ws[k] = x, math.floor(at + 0.5) - x
      end
    end
    return xs, ws
  end

  -- The header's bar and total (owner design 2026-11-30): `parts` = {base, trained, talent} of the shown stat (nil on
  -- the position row: the bar is the Libertad alone, no total), `free` the player's unspent Freedom, `total` the final
  -- value. Each piece's place from the header's top-left goes to M.head_at; place_card_parts moves the instances there.
  local function draw_head(parts, free, total)
    local H, T, TO = TL.head, TL.card_text, TL.total
    if not exists(L.head) then
      return
    end
    local values = {}
    for k = 1, #H.segments - 1 do
      values[k] = parts ~= nil and math.max(0, parts[k] or 0) or false
    end
    values[#H.segments] = free > 0 and free or false
    local maxed = parts ~= nil and free <= 0
    local xs, ws = segment_widths(values, H.bar_w, H.min_segment_w)
    M.head_at = {}
    for k, segment in ipairs(H.segments) do
      local instance = k - 1
      if ready(L.head, instance) and values[k] then
        M.head_at[instance] = {H.bar_x + xs[k], H.bar_top}
        node_at(L.head, instance, H.fill, 0, 0)
        node_size(L.head, instance, H.fill, ws[k], H.bar_h)
        funcLuaMenuCommand(CMD.MESH, L.head, H.fill, true, instance)
        text_box(L.head, instance, H.label_text, 0, H.label_y, ws[k], H.label_h)
        text_box(L.head, instance, H.value_text, 0, H.value_y, ws[k], H.value_h)
        card_text(L.head, instance, H.label_text, Board.sets_text(segment.label), H.label_style, T.label)
        card_text(L.head, instance, H.value_text, tostring(values[k]), H.value_style, T.value)
        show(L.head, instance, true)
      elseif ready(L.head, instance) then
        show(L.head, instance, false)
      end
    end
    local outline = outline_instance()
    if ready(L.head, outline) and maxed then
      M.head_at[outline] = {H.bar_x - H.outline_pad, H.bar_top - H.outline_pad}
      node_at(L.head, outline, H.fill, 0, 0)
      node_size(L.head, outline, H.fill, H.bar_w + 2 * H.outline_pad, H.bar_h + 2 * H.outline_pad)
      funcLuaMenuCommand(CMD.MESH, L.head, H.fill, true, outline)
      show(L.head, outline, true)
    elseif ready(L.head, outline) then
      show(L.head, outline, false)
    end
    local cell = total_instance()
    if ready(L.head, cell) and parts ~= nil then
      M.head_at[cell] = {TO.x, 0}
      funcLuaMenuCommand(CMD.MESH, L.head, H.fill, false, cell)
      text_box(L.head, cell, H.label_text, 0, TO.label_y, TO.w, TO.label_h)
      text_box(L.head, cell, H.value_text, 0, TO.value_y, TO.w, TO.value_h)
      card_text(L.head, cell, H.label_text, Board.sets_text(maxed and TL.texts.max_label or TL.texts.total_label),
        TO.label_style, maxed and T.max_label or T.label)
      card_text(L.head, cell, H.value_text, tostring(total), TO.value_style, T.value)
      show(L.head, cell, true)
    elseif ready(L.head, cell) then
      show(L.head, cell, false)
    end
    M.uses_at = nil
  end

  -- ------------------------------------------------------------------------------------------------ the stat uses
  -- The header's pieces and the use cells, placed from the header's global top-left (it settles after its layout: the
  -- pieces move again only when it moved or they were drawn again): head instance k at M.head_at[k], use cell k (from
  -- 0) in column k % columns of row k // columns ([uses]).
  local function place_card_parts()
    local x, y = global_position(Board.MOVE_DETAIL_LAYER, 0, TL.card.bands[1])
    if x == nil then
      return
    end
    local at = x .. "," .. y
    if at == M.uses_at then
      return
    end
    M.uses_at = at
    local U = TL.uses
    if exists(L.head) then
      for instance, place in pairs(M.head_at or {}) do
        funcLuaMenuCommand(CMD.LOCAL_POS, L.head, x + place[1], y - place[2], 0, instance)
      end
    end
    if exists(L.use_line) then
      for cell = 0, U.columns * U.rows - 1 do
        local column, row = cell % U.columns, math.floor(cell / U.columns)
        funcLuaMenuCommand(CMD.LOCAL_POS, L.use_line, x + U.pad + column * (U.cell[1] + U.gap[1]),
          y - U.top - row * (U.cell[2] + U.gap[2]), 0, cell)
      end
    end
  end

  -- The engine's width of `s` in use cell `cell`'s name node (in its current style), char_width per character when the
  -- engine measures none.
  local function name_width(cell, s)
    local ok, width = VRFW.host.try_menu_command(CMD.TEXT_WIDTH, L.use_line, cell, TL.uses.name_text, s)
    width = ok and tonumber(width) or nil
    return (width ~= nil and width > 0) and width or char_count(s) * TL.uses.char_width
  end

  -- Use cell `cell`'s left text: «name ×factor» ([texts] use_label) as it fits the name box ([uses] name_w): whole, or
  -- the name cut to whole UTF-8 characters + the ellipsis (the factor always shows).
  local function fit_use_label(cell, name, factor)
    local U = TL.uses
    local function line(n)
      return Board.sets_text(TL.texts.use_label, {A = n, B = factor})
    end
    if name_width(cell, line(name)) <= U.name_w then
      return line(name)
    end
    local cut = name
    while #cut > 0 do
      local last = #cut
      while last > 1 and string.byte(cut, last) >= 128 and string.byte(cut, last) < 192 do
        last = last - 1
      end
      cut = cut:sub(1, last - 1)
      local shown = line(cut:gsub("%s+$", "") .. U.ellipsis)
      if name_width(cell, shown) <= U.name_w then
        return shown
      end
    end
    return line(U.ellipsis)
  end

  -- The uses of stat index `stat` (nil: none, the grid hides) in the grid's cells, one each ([uses]): the use's icon,
  -- «name ×factor» (the use's rule) in light grey and the amount it adds at the stat's final value `total` (figure x
  -- total) in white, from the same values as the bar and the total; the cells past the uses are empty slots. Each cell
  -- logs once per text what it drew (the owner's 2026-11-29 missing «Tiro» / «Regate»).
  local function draw_uses(stat, total)
    local U, T = TL.uses, TL.card_text
    local capacity = U.columns * U.rows
    local uses = {}
    while stat ~= nil do
      local ok, name, value, atlas, icon, rule, amount = VRFW.host.command(RUNTIME.STAT_USE, stat, #uses + 1)
      if ok ~= true then
        break
      end
      uses[#uses + 1] = {name = name, value = value, atlas = atlas, icon = icon, rule = rule, amount = amount}
    end
    if #uses > capacity and not M.uses_over[stat] then
      M.uses_over[stat] = true
      Board.log("training mode: ERROR stat", stat, "has", #uses, "uses, more than the card's", capacity,
        "cells ([uses] columns x rows and the use_line layer's count)")
    end
    for cell = 0, capacity - 1 do
      local u = uses[cell + 1]
      if ready(L.use_line, cell) and stat == nil then
        show(L.use_line, cell, false)
      elseif ready(L.use_line, cell) then
        funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L.use_line, TL.atlas.own,
          u ~= nil and U.cell_sprite or U.empty_sprite, U.plate_slot, 0, cell)
        funcLuaMenuCommand(CMD.MESH, L.use_line, U.plate, true, cell)
        funcLuaMenuCommand(CMD.MESH, L.use_line, U.icon_mesh, u ~= nil, cell)
        funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, L.use_line, U.name_text, u ~= nil, cell)
        funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, L.use_line, U.amount_text, u ~= nil, cell)
        if u ~= nil then
          funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L.use_line, u.atlas, u.icon, U.icon_slot, 0, cell)
          funcLuaMenuCommand(VRFW.commands.TEXT_STYLE, L.use_line, cell, U.name_text, U.name_style)
          local label = fit_use_label(cell, Board.sets_text(u.name),
            Board.sets_text(u.rule, {VALUE = figure_text(u.value, U.decimals)}))
          card_text(L.use_line, cell, U.name_text, label, U.name_style, T.label)
          card_text(L.use_line, cell, U.amount_text,
            Board.sets_text(u.amount, {VALUE = figure_text(u.value * total, U.decimals)}), U.amount_style, T.value)
          local drawn = stat .. ":" .. cell .. ":" .. label
          if M.uses_logged[drawn] == nil then
            M.uses_logged[drawn] = true
            Board.log("training mode: use cell", cell, "stat", stat, "name id", u.name, "text '" .. label .. "'",
              "bytes", #label, "colour", string.format("%06X", T.label))
          end
        end
        show(L.use_line, cell, true)
      end
    end
    M.uses_at = nil
    place_card_parts()
  end

  -- A use cell's fixed boxes ([uses]): its plate, icon, left text and amount; the factor node stays empty (the factor
  -- is in the left text).
  local function use_cell_layout(cell)
    local U = TL.uses
    node_at(L.use_line, cell, U.plate, 0, 0)
    node_size(L.use_line, cell, U.plate, U.cell[1], U.cell[2])
    node_at(L.use_line, cell, U.icon_mesh, U.icon_at[1], -U.icon_at[2])
    node_size(L.use_line, cell, U.icon_mesh, U.icon_at[3], U.icon_at[4])
    text_box(L.use_line, cell, U.name_text, U.name_at[1], U.name_at[2], U.name_at[3], U.name_at[4])
    text_box(L.use_line, cell, U.amount_text, U.amount_at[1], U.amount_at[2], U.amount_at[3], U.amount_at[4])
    funcLuaMenuCommand(CMD.TEXT, L.use_line, U.rule_text, "", cell)
  end

  local function draw_card(title, icon, s, stat)
    local C, layer = TL.card, Board.MOVE_DETAIL_LAYER
    if not exists(layer) then
      return
    end
    Board.hide_details()
    Board.sets_open_layer(layer)
    card_move_parts(false)
    funcLuaMenuCommand(CMD.MESH, layer, C.bands[1], true, 0)
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, layer, TL.atlas.own, C.band_sprite, C.band_slot, 0, 0)
    funcLuaMenuCommand(CMD.TEXT, layer, C.name, title, 0)
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, layer, C.name, true, 0)
    if icon ~= 0 then
      funcLuaMenuCommand(VRFW.commands.SET_SPRITE, layer, TL.gauge.icon_atlas, icon, C.icon_slot, 0, 0)
    end
    funcLuaMenuCommand(CMD.MESH, layer, C.icon_mesh, icon ~= 0, 0)
    card_layout(true)
    show(layer, 0, true)
    draw_white_card()
    -- One set of values for the bar, the total and the uses: the trained value (base + trained points; a drained stat
    -- shows its lowered value as the base part), the carried Talents' points on top (the final value, the rows'), and
    -- the player's unspent Freedom (the runtime's «available», what a raise spends before draining a counterpart).
    local shown = M.info.ok and s ~= nil
    local free = M.info.ok and math.max(0, M.info.available or 0) or 0
    local parts, value = nil, nil
    if shown then
      local trained_value = math.max(0, working_value(s))
      local base = math.min(s.base, trained_value)
      value = math.max(0, s.final)
      parts = {base, trained_value - base, math.max(0, value - trained_value)}
    end
    draw_head(parts, free, value)
    draw_uses(shown and stat or nil, value or 0)
  end

  local function draw_panel()
    if M.selected == ON_POSITION then
      local title = string.gsub(Board.sets_text(TL.texts.position_label), "[:%s]+$", "")
      return draw_card(title, 0, nil)
    end
    local stat = M.selected
    local icon = 0
    if stat < TL.icons.retail_count then
      local ok, retail = pcall(MENU_DEF.GetStatusParamIconName, stat)
      icon = ok and type(retail) == "number" and retail or 0
    end
    draw_card(stat_name(stat), icon, M.stats[stat], stat)
  end

  local function draw_guide()
    local T, line = TL.texts, M.hint
    if line == nil then
      if not M.info.ok then
        line = Board.sets_text(T.no_data)
      elseif M.selected == ON_POSITION and M.position.switchable then
        line = text(T.position_guide, position_name(M.position.chosen), position_name(M.position.following))
      elseif M.selected == ON_POSITION then
        line = text(T.position_single, position_name(M.position.chosen))
      else
        line = Board.sets_text(T.guide)
      end
    end
    Board.sets_guide_line(line)
    local keys = {}
    if M.info.ok then
      if M.selected ~= ON_POSITION then
        keys[#keys + 1] = {text = VRFW.menu_keys.TEXT_ACCEPT, glyph = K.glyph_enter, input = K.enter}
      end
      keys[#keys + 1] = {text = K.save_text, glyph = K.glyph_func4, input = K.func4}
      keys[#keys + 1] = {text = Board.SETS.key_hints.reset_text, glyph = K.glyph_func1, input = K.func1}
    end
    keys[#keys + 1] = {text = TL.keys.back_text, glyph = TL.keys.back_glyph, input = K.back}
    Board.sets_footer(keys)
  end

  local function redraw(reset_scale)
    update_scale(reset_scale)
    Board.sets_open_layer(L.panel, 0)
    show(L.panel, 0, true)
    draw_position_row()
    for row = 1, N.stat_rows do
      draw_row(row)
      draw_gauge(row)
    end
    if M.selected == ON_POSITION then
      pcall(draw_position_keys)
    end
    draw_backing()
    draw_arrows()
    draw_panel()
    draw_guide()
    cursor(true)
  end

  local function refresh(reset_scale)
    read_info()
    if M.info.ok then
      read_stats()
    end
    redraw(reset_scale)
  end

  -- ---------------------------------------------------------------------------------------------------- the actions
  local function commit()
    if not M.info.ok or not M.info.dirty then
      return true
    end
    local ok, why = VRFW.host.command(RUNTIME.COMMIT, M.handle)
    Board.log("training mode commit", VRFW.ids.hex_text(M.handle), tostring(ok), tostring(why))
    if ok ~= true then
      VRFW.question.notice(text(TL.texts.save_failed, tostring(why)))
      return false
    end
    return true
  end

  -- Accept (`close`) or Save: false when the save failed.
  local function save(close)
    local dirty = M.info.ok and M.info.dirty
    if not commit() then
      return false
    end
    Board.sound("DECIDE")
    if dirty and not M.saved_notice then
      M.saved_notice = true
      VRFW.question.notice(Board.sets_text(TL.texts.saved))
    end
    if not close then
      M.hint = nil
      refresh(false)
      update_chara_status()
    end
    return true
  end

  -- Back: true when the mode may end (asked first when there are unsaved changes).
  local function back()
    if M.info.ok and M.info.dirty then
      Board.sound("OK")
      if not VRFW.question.ask(Board.sets_text(TL.texts.ask_discard)) then
        draw_guide()
        return false
      end
    end
    Board.sound("BACK")
    return true
  end

  local function reset()
    if not M.info.ok then
      Board.sound("REFUSED")
      return
    end
    if VRFW.question.ask(text(TL.texts.ask_reset, M.name)) then
      VRFW.host.command(RUNTIME.RESET, M.handle)
      Board.sound("OK")
    end
    M.hint = nil
    refresh(false)
  end

  -- Up / Down over the position row and the stat rows, wrapping around.
  local function move_row(direction)
    M.hint = nil
    local at = M.selected == ON_POSITION and POSITION_ROW or row_of(M.selected)
    local row = (at - POSITION_ROW + direction) % (N.stat_rows + 1) + POSITION_ROW
    M.selected = row == POSITION_ROW and ON_POSITION or stat_of(row)
    sound(TL.sounds.cursor)
    redraw(false)
  end

  -- The position row's Left / Right / Accept / click: the other training position, the training back to zero (asked
  -- first when the player has any trained point).
  local function switch_position()
    M.hint = nil
    if not (M.info.ok and M.position.switchable) then
      Board.sound("REFUSED")
      draw_guide()
      return
    end
    local target = M.position.following
    if M.position.trained then
      Board.sound("OK")
      if not VRFW.question.ask(text(TL.texts.ask_position, M.name, position_name(target))) then
        draw_guide()
        return
      end
    end
    local ok = VRFW.host.command(RUNTIME.SET_POSITION, M.handle, target)
    Board.log("training mode position", VRFW.ids.hex_text(M.handle), target, tostring(ok))
    Board.sound(ok == true and "DECIDE" or "REFUSED")
    refresh(false)
  end

  -- Why a step stopped, as the guide line's hint (also after a partial big step).
  local function stop_hint(stop, stat, s)
    local T = TL.texts
    if stop == "no_room" and M.info.pool then
      return Board.sets_text(T.pool_empty)
    elseif stop == "no_room" then
      local p = partner(stat)
      return text(T.no_trade, stat_name(stat), p ~= nil and stat_name(p) or "-")
    elseif (stop == "floor" or stop == "not_trained") and not M.info.pool then
      return text(T.floor_base, stat_name(stat), s.base)
    elseif stop == "floor" then
      return text(T.floor, stat_name(stat), s.base + s.min)
    elseif stop == "cap" then
      return text(T.cap, stat_name(stat), s.base + s.max)
    end
    return nil
  end

  -- Left / Right on a stat row: one point, or a big step while held or with the big steps on.
  local function step(direction)
    if M.selected == ON_POSITION then
      return switch_position()
    end
    if not M.info.ok then
      Board.sound("REFUSED")
      return
    end
    local KS = TL.keys
    if direction == M.last_direction and M.frame - M.last_frame <= KS.hold_gap then
      M.repeats = M.repeats + 1
    else
      M.repeats = 0
    end
    M.last_direction, M.last_frame = direction, M.frame
    local amount = (M.big_steps or M.repeats >= KS.hold_repeats) and KS.big_step or 1
    local s = M.stats[M.selected]
    local ok, stop, reached = VRFW.host.command(RUNTIME.SET, M.handle, M.selected, s.delta + direction * amount)
    if type(reached) ~= "number" or integer(reached) == s.delta then
      Board.sound("REFUSED")
    else
      sound(TL.sounds.cursor)
    end
    M.hint = ok ~= true and stop_hint(stop, M.selected, s) or nil
    refresh(false)
  end

  -- L1 / R1: the previous / next player of the board (asked first when there are unsaved changes).
  local function switch_player(direction)
    if not Board.members_walkable() then
      Board.sound("REFUSED")
      return
    end
    if M.info.ok and M.info.dirty then
      if VRFW.question.ask(text(TL.texts.ask_switch, M.name)) then
        if not commit() then
          draw_guide()
          return
        end
      else
        VRFW.host.command(RUNTIME.CANCEL, M.handle)
      end
    end
    Board.next_member(direction)
    keep_covered()
    load_player(true)
    redraw(true)
  end

  -- -------------------------------------------------------------------------------------------------------- the mode
  -- The mode's layers are in the screen (without them the button opens the training window).
  local function layers_ready()
    for _, layer in ipairs({L.panel, L.row, L.gauge, L.head}) do
      if not exists(layer) then
        return false
      end
    end
    return true
  end

  local function leave()
    VRFW.host.command(RUNTIME.CANCEL, 0)         -- every working copy goes; the saved training stays
    M.on = false
    Board.page_card()
    hide_all()
    card_move_parts(true)
    card_layout(false)
    Board.detail_restore()
    cover(false)
    pcall(cursor, false)
    M.cursor_at = nil
    coroutine.yield()                            -- the closing input must not reach the board
    Board.child_menu_closed()
    Board.log("training mode off", VRFW.ids.hex_text(chara))
  end

  -- The mouse on the mode's controls. The mode holds the menu input off (its keys are read here), so it asks the
  -- engine itself, as the set lists do (parts/set_list.lua): only when the pointer moved or the left button fired, the
  -- engine answers which shown row or key ring has the pointer on its touch box (TL.touch). The pointer over a row
  -- selects it; a click on the position row switches the position, a click on a key ring is its Left / Right.
  -- Answers true when a click landed on a control (it is then no Accept).
  local function on_touch(layer, instance, joint)
    return funcLuaMenuCommand(CMD.IS_VISIBLE, layer, instance) ~= false
      and VRFW.host.menu_command(VRFW.commands.POINTER_ON_TOUCH, Board.MENU, layer, instance, joint) and true or false
  end

  local function mouse_frame()
    local click = Board.sets_key(K.mouse_left)
    local moved = VRFW.host.menu_command(VRFW.commands.POINTER_MOVED) == true
    if moved then
      Board.sets_probe_moved()
    end
    if not (click or moved) then
      return false
    end
    for ring = 0, N.keys - 1 do
      if ready(L.keys, ring) and on_touch(L.keys, ring, TL.touch.key_ring) then
        if click then
          step(ring == 0 and -1 or 1)
        end
        return click
      end
    end
    for row = POSITION_ROW, N.stat_rows do
      if ready(L.row, row) and on_touch(L.row, row, TL.touch.row) then
        local target = row == POSITION_ROW and ON_POSITION or stat_of(row)
        if target ~= nil and target ~= M.selected then
          M.hint = nil
          M.selected = target
          sound(TL.sounds.cursor)
          redraw(false)
        end
        if click and row == POSITION_ROW and M.info.ok then
          switch_position()
        end
        return click
      end
    end
    return false
  end

  -- The key pressed this frame, as the mode's action.
  local function run_frame()
    local enter, click = Board.sets_key(K.enter), Board.sets_key(K.click)
    local on_control = mouse_frame()
    if Board.sets_key(K.back) or Board.sets_key(K.right_click) then
      return back() and "leave" or nil
    elseif on_control then
      return nil
    elseif M.selected == ON_POSITION and (enter or click) then
      switch_position()
    elseif M.info.ok and (enter or click) then
      if save(true) then
        return "leave"
      end
    elseif M.info.ok and Board.sets_key(K.func4) then
      save(false)
    elseif Board.sets_key(K.func1) then
      reset()
    elseif Board.sets_key(K.up) then
      move_row(-1)
    elseif Board.sets_key(K.down) then
      move_row(1)
    elseif Board.sets_key(K.left) then
      step(-1)
    elseif Board.sets_key(K.right) then
      step(1)
    elseif Board.sets_key(K.previous_page) then
      switch_player(-1)
    elseif Board.sets_key(K.next_page) then
      switch_player(1)
    elseif Board.sets_key(K.func2) then
      M.hint = nil
      M.big_steps = not M.big_steps
      Board.sound("OK")
      draw_guide()
    end
    return nil
  end

  -- The mode, inside the screen's action coroutine: until Accept saves or Back leaves.
  local function run_mode()
    VRFW.menu_input.set(Board.MENU, false)
    local _, reason = VRFW.host.command(RUNTIME.INFO, chara, 0)
    if reason == TL.runtime.off_reason then
      Board.sound("REFUSED")
      VRFW.question.notice(Board.sets_text(TL.texts.no_loader))
      VRFW.menu_input.set(Board.MENU, true)
      return
    end
    M.on = true
    Board.page_card()
    M.hint, M.big_steps, M.cursor_at, M.gauge_icon, M.scale = nil, false, nil, {}, nil
    M.frame, M.last_direction, M.last_frame, M.repeats = 0, 0, -100, 0
    Board.hide_details()
    Board.move_detail_changed(0)
    cover(true)
    open_all()
    load_player(true)
    M.selected = stat_of(1) or 0
    Board.log("training mode on", VRFW.ids.hex_text(M.handle))
    for _ = 1, TL.keys.open_wait do               -- the gauges bind their bars when they open
      local all = true
      for row = 1, N.stat_rows do
        all = all and ready(L.gauge, row)
      end
      if all then
        break
      end
      coroutine.yield()
    end
    Board.radar_hide()                           -- the rows show the stats; the retail radar would lie under the card
    redraw(true)
    coroutine.yield()                            -- the Accept that opened the mode must not count
    while true do
      coroutine.yield()
      M.frame = M.frame + 1
      draw_white_card()                          -- the band's global position settles after its layout
      place_card_parts()
      if run_frame() == "leave" then
        break
      end
    end
    Board.sets_probe_close()
    leave()
  end

  --- Turns the board into the training mode of the shown player (inside the screen's action coroutine) and answers
  --- true, or false when the mode's layers are not in the screen.
  function Board.training_run()
    if not layers_ready() then
      return false
    end
    run_mode()
    return true
  end

  function Board.training_active()
    return M.on
  end

  -- The mode's layers start hidden at their draw order; once open they draw while the mode is on.
  local setup_layer = Board.setup_layer
  function Board.setup_layer(layer, instance)
    if counts[layer] == nil then
      return setup_layer(layer, instance)
    end
    local priority = priorities[layer]
    if layer == L.gauge and instance == POSITION_ROW then
      priority = TL.priority.backing
    end
    funcLuaMenuCommand(CMD.PRIORITY, layer, instance, priority, true)
    show(layer, instance, false)
    return true
  end

  local open_layer = Board.open_layer
  function Board.open_layer(layer, instance)
    if counts[layer] == nil then
      return open_layer(layer, instance)
    end
    instance = instance or 0
    local G = TL.gauge
    if layer == L.card then
      funcLuaMenuCommand(VRFW.commands.SET_SPRITE, layer, TL.card.white_card_atlas, TL.card.white_card_sprite,
        TL.gauge.pill_slot, 0, instance)
    elseif layer == L.gauge and instance == POSITION_ROW then
      funcLuaMenuCommand(VRFW.commands.SET_SPRITE, layer, TL.atlas.own, TL.backing.sprite, TL.gauge.pill_slot, 0,
        instance)
    elseif layer == L.talent then
      funcLuaMenuCommand(VRFW.commands.SET_SPRITE, layer, TL.talent.atlas, TL.talent.sprite, TL.talent.slot, 0, instance)
    elseif layer == L.gauge then
      M.gauge_icon[instance] = nil              -- the open resets the layout: the icon is set again
      local group = funcLuaMenuCommand(CMD.GROUP_INDEX, layer, instance, G.rate_group)
      funcLuaMenuCommand(VRFW.commands.GROUP_RESET, layer, G.rate, group, instance)
      funcLuaMenuCommand(VRFW.commands.GROUP_RESET, layer, G.rate_lowered, group, instance)
    end
    if layer == L.head then
      -- a segment instance wears its segment's sprite, the outline instance the gold frame; the total has no plate
      local H = TL.head
      card_object_parts(layer, instance, H)
      local segment = H.segments[instance + 1]
      local sprite = segment ~= nil and segment.sprite or (instance == outline_instance() and H.outline_sprite or nil)
      if sprite ~= nil then
        funcLuaMenuCommand(VRFW.commands.SET_SPRITE, layer, H.atlas, sprite, H.fill_slot, 0, instance)
      end
      funcLuaMenuCommand(CMD.TEXT, layer, H.spare_text, "", instance)
    elseif layer == L.use_line then
      card_object_parts(layer, instance, TL.uses)
      use_cell_layout(instance)
    end
    M.ready[layer] = M.ready[layer] or {}
    M.ready[layer][instance] = true
    if not M.on then
      show(layer, instance, false)
    elseif layer == L.gauge then
      pcall(draw_gauge, instance)
    elseif layer == L.row and instance == POSITION_ROW then
      pcall(draw_position_row)
    elseif layer == L.talent and instance ~= POSITION_ROW then
      pcall(draw_talent, instance)
    elseif layer == L.row then
      pcall(draw_row, instance)
    elseif layer == L.arrow then
      pcall(draw_arrow, instance)
    elseif layer == L.card then
      pcall(draw_white_card)
    elseif layer == L.head or layer == L.use_line then
      pcall(draw_panel)
    end
    return true
  end

  local init = Board.init
  function Board.init()
    init()
    M.on, M.ready, M.saved_notice, M.covered, M.cursor_at, M.card_meshes = false, {}, false, nil, nil, nil
    M.uses_at, M.uses_over, M.uses_logged = nil, {}, {}
  end
end
training_mode_part()
