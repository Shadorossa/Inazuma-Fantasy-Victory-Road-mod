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
-- The player page's stat icons (its [chart_numbers.stats]): the gauges show the same icons as the page's stat rows.
Board.PAGE_STATS = @PAGE_STATS@
-- The part runs as its own function so its locals do not count against the screen chunk's 200.
local function training_mode_part()
  local TL = Board.TRAINING
  local L, N = TL.layers, TL.counts
  local CMD = {
    EXIST = @crc:CMND_IS_EXIST_LAYER@, IS_VISIBLE = @crc:CMND_IS_LAYER_VISIBLE@,
    LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@, PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@,
    MESH = @crc:CMND_SET_MESH_VISIBLE@, IS_MESH = @crc:CMND_IS_MESH_VISIBLE@, TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,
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
    ORB_AT = @crc:CMND_VRFW_ITEM_LEVEL_USE_AT@,                  -- (k) -> item, levels per unit | nothing past the last
  }
  local K = Board.SETS.keys
  local POSITION_ROW = 0
  local ON_POSITION = -1          -- the selection while the position row has the focus
  -- The mode's state: whether it is on, the shown player, his info, stats and positions, the selected stat, the row to
  -- stat map, the bar scale, the hold counters, the open instances, the board layers it covered.
  local M = {on = false, handle = 0, name = "", info = {ok = false}, stats = {}, position = {ok = false},
    selected = 0, map = {}, scale = nil, hint = nil, big_steps = false, held = {}, ready = {}, gauge_icon = {}, cursor_at = nil, covered = nil,
    saved_notice = false, uses_at = nil, uses_over = {}, uses_logged = {}, drawn = {}, layers = {}, widths = {},
    uses = {}, use_place = {}, card_bottom = nil, settling = false, settled_at = nil, orb = nil, orbs = nil, orb_icon = {}, level = 0, level_cap = 0}
  local counts = {[L.panel] = 1, [L.row] = N.rows, [L.gauge] = N.rows, [L.arrow] = 2 * N.arrow_rows,
    [L.keys] = N.keys, [L.card] = 1, [L.talent] = N.rows}
  local priorities = {[L.panel] = TL.priority.panel, [L.row] = TL.priority.row, [L.gauge] = TL.priority.gauge,
    [L.arrow] = TL.priority.arrow, [L.keys] = TL.priority.keys, [L.card] = TL.priority.card,
    [L.talent] = TL.priority.talent}
  counts[L.head], priorities[L.head] = #TL.head.segments + 4, TL.priority.head   -- segments, track, total, Freedom, preview
  counts[L.use_line], priorities[L.use_line] = TL.uses.columns * TL.uses.rows, TL.priority.use   -- the use cells ([uses])
  counts[L.orb], priorities[L.orb] = N.orbs, TL.priority.orb                                      -- the level orbs ([orbs])

  -- ------------------------------------------------------------------------------------------- the drawn state
  -- What the mode last set on its own layers' open instances (M.drawn[layer][instance][target] = value): a redraw
  -- sends a setter only when its value differs, so a step or a player switch costs the changed parts, not the whole
  -- screen again. An instance's entry goes when the instance is set up or opened (the open resets its layout) and with
  -- the screen (Board.init). Each setter: the argument position of the instance, then those naming its target; the
  -- other arguments are the value. Built at the first setter: the chunk runs before the patch files that make
  -- VRFW.commands (_all/002_commands.lua), so the table cannot name them at load.
  local SETTERS
  local function setters()
    if SETTERS ~= nil then
      return SETTERS
    end
    SETTERS = {
      [CMD.LAYER_VISIBLE] = {2}, [CMD.NUMBERS_VISIBLE] = {2}, [CMD.MODEL_ALPHA] = {2, 3},
      [CMD.MESH] = {4, 2}, [CMD.TEXT] = {4, 2}, [CMD.LOCAL_POS] = {5}, [CMD.LOCAL_SCALE] = {5},
      [VRFW.commands.NODE_POSITION] = {2, 3, 4}, [VRFW.commands.NODE_SIZE] = {2, 3},
      [VRFW.commands.TEXT_STYLE] = {2, 3}, [VRFW.commands.TEXT_COLOUR] = {2, 3},
      [VRFW.commands.TEXT_VISIBLE] = {4, 2}, [VRFW.commands.NODE_VISIBLE] = {4, 2},
      [VRFW.commands.PRIM_VISIBLE] = {2, 3}, [VRFW.commands.PRIM_VALUE] = {2, 3},
      [VRFW.commands.SET_SPRITE] = {6, 4, 5}, [VRFW.commands.GROUP_RATE] = {5, 2},
    }
    return SETTERS
  end

  local function drawn_of(layer, instance)
    local of_layer = M.drawn[layer]
    if of_layer == nil then
      of_layer = {}
      M.drawn[layer] = of_layer
    end
    local of_instance = of_layer[instance]
    if of_instance == nil then
      of_instance = {}
      of_layer[instance] = of_instance
    end
    return of_instance
  end

  local function forget(layer, instance)
    if M.drawn[layer] ~= nil then
      M.drawn[layer][instance] = nil
    end
  end

  -- Sends setter `id` through `send` (funcLuaMenuCommand or VRFW.host.try_menu_command) unless the mode's open
  -- instance it targets already shows that value; any other command goes through as it is, with its answers.
  local function put(send, id, layer, ...)
    local spec = setters()[id]
    if spec == nil or counts[layer] == nil then
      return send(id, layer, ...)
    end
    local args = table.pack(layer, ...)
    local instance = args[spec[1]]
    if not ((M.ready[layer] or {})[instance] == true) then
      return send(id, layer, ...)
    end
    local target, value, named = {id}, {}, {[1] = true, [spec[1]] = true}
    for k = 2, #spec do
      target[#target + 1] = tostring(args[spec[k]])
      named[spec[k]] = true
    end
    for k = 1, args.n do
      if not named[k] then
        value[#value + 1] = tostring(args[k])
      end
    end
    local slot, key, shown = drawn_of(layer, instance), table.concat(target, "|"), table.concat(value, "|")
    if slot[key] == shown then
      return
    end
    local ok = send(id, layer, ...)
    if send ~= VRFW.host.try_menu_command or ok ~= false then
      slot[key] = shown
    end
    return ok
  end

  local function F(id, ...)
    return put(funcLuaMenuCommand, id, ...)
  end

  -- Whether `layer` is in the screen (fixed for the screen's life: asked once).
  local function exists(layer)
    local known = M.layers[layer]
    if known == nil then
      known = F(CMD.EXIST, layer) == true
      M.layers[layer] = known
    end
    return known
  end

  local function ready(layer, instance)
    return (M.ready[layer] or {})[instance] == true
  end

  local function show(layer, instance, visible)
    F(CMD.LAYER_VISIBLE, layer, instance, visible == true)
  end

  local function node_at(layer, instance, node, x, y)
    F(VRFW.commands.NODE_POSITION, layer, instance, node, 0, x)
    F(VRFW.commands.NODE_POSITION, layer, instance, node, 1, y)
  end

  local function node_size(layer, instance, node, width, height)
    F(VRFW.commands.NODE_SIZE, layer, instance, node, width, height)
  end

  local function alpha(layer, instance, value)
    put(VRFW.host.try_menu_command, CMD.MODEL_ALPHA, layer, instance, 0, value)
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

  local function text(id, ...)
    return Board.sets_text(id, ...)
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
    M.level, M.level_cap = VRFW.item_level_use.level(M.handle)   -- the level orbs show below the cap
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
          local visible = F(CMD.IS_VISIBLE, item[1], item[2])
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

  local function hide_all()
    for layer, count in pairs(counts) do
      if exists(layer) then
        for instance = 0, count - 1 do
          if VRFW.host.layers.open(layer, instance) then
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
      at = M.orb == nil and (M.selected == ON_POSITION and POSITION_ROW or row_of(M.selected)) or nil
      show(L_CURSOR, 0, true)
    end
    if at == M.cursor_at then
      return
    end
    if on and M.cursor_at == nil then
      F(CMD.CURSOR, L_ROW, label, Board.ROWS + 1, Board.ROWS + 1)
    end
    M.cursor_at = at
    F(CMD.CURSOR, L.row, label, at or count, count)
  end

  -- ----------------------------------------------------------------------------------------------------- the rows
  -- A stat row: the plate cut to the name, the focus frame on the focused row.
  local function draw_row(row)
    local R, stat = TL.row, stat_of(row)
    if stat == nil or not ready(L.row, row) then
      return
    end
    for k, locator in ipairs(R.list_locators) do
      F(VRFW.commands.NODE_VISIBLE, L.row, locator, k == 1, row)
    end
    for _, mesh in ipairs(R.hidden_meshes) do
      F(CMD.MESH, L.row, mesh, false, row)
    end
    -- the plate cut to the name, and the focus frame exactly over it (the retail frame is the full plate's size)
    local box = R.plate_box
    for _, node in ipairs({R.plate, R.focus}) do
      node_at(L.row, row, node, box[1], box[2])
      node_size(L.row, row, node, box[3], box[4])
    end
    F(CMD.MESH, L.row, R.focus, stat == M.selected, row)
    F(CMD.MESH, L.row, R.plate, true, row)
    F(VRFW.commands.TEXT_STYLE, L.row, row, R.text, R.style)
    F(CMD.TEXT, L.row, R.text, stat_name(stat), row)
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

  -- The engine's width of `s` in `node` of `layer`'s `instance` (its current style), or nil when it measures none.
  -- The text nodes a width is asked of keep one style each, so an answer is kept per node kind and text
  -- (M.widths[kind][s]) for the screen's life.
  local function measure(kind, layer, instance, node, s)
    local known = M.widths[kind]
    if known == nil then
      known = {}
      M.widths[kind] = known
    end
    if known[s] == nil then
      local ok, width = VRFW.host.try_menu_command(CMD.TEXT_WIDTH, layer, instance, node, s)
      width = ok and tonumber(width) or nil
      if width == nil or width <= 0 then
        return nil
      end
      known[s] = width
    end
    return known[s]
  end

  -- The engine's width of `s` in the position row's text node (row units), or nil.
  local function text_width(s)
    return measure("position", L.row, POSITION_ROW, TL.row.text, s)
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
      F(VRFW.commands.NODE_VISIBLE, L.row, locator, k == 1, row)
    end
    for _, mesh in ipairs(R.hidden_meshes) do
      F(CMD.MESH, L.row, mesh, false, row)
    end
    F(CMD.MESH, L.row, R.focus, false, row)
    F(CMD.MESH, L.row, R.plate, false, row)
    F(VRFW.commands.TEXT_STYLE, L.row, row, R.text, R.style)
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
    F(CMD.TEXT, L.row, R.text, string.rep(" ", lead) .. line, row)
    if sprite ~= nil then
      F(VRFW.commands.SET_SPRITE, L.row, VRFW.crc32(VRFW.atlases.POSITION_ICONS), sprite, P.icon_slot, 0,
        row)
      node_at(L.row, row, P.icon_mesh, left + before + (gap_width - icon_width) / 2, P.line_dy + icon_height / 2)
      node_size(L.row, row, P.icon_mesh, icon_width, icon_height)
      F(CMD.MESH, L.row, P.icon_mesh, true, row)
    end
    alpha(L.row, row, M.selected == ON_POSITION and 1.0 or P.dim_alpha)
    show(L.row, row, true)
  end

  -- The key ring glyph of key ring `ring` (0 the -1 key on the left, 1 the +1 key on the right) at x, y.
  local function place_key_ring(ring, x, y)
    local R = TL.key_rings
    F(CMD.TEXT, L.keys, R.text, VRFW.host.text(ring == 0 and R.glyph_left or R.glyph_right), ring)
    F(VRFW.commands.GROUP_RATE, L.keys, R.rate, 0, 0, ring)
    F(CMD.LOCAL_SCALE, L.keys, R.scale, R.scale, 1, ring)
    F(CMD.LOCAL_POS, L.keys, x, y, 0, ring)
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

  -- ------------------------------------------------------------------------------------------------ the level orbs
  -- The level-use items (VRFW.Item.LevelUse, CMND_VRFW_ITEM_LEVEL_USE_AT, fewest levels per unit first): {item, levels};
  -- fixed while the game runs, asked once per screen, at most the orb layer's count ([counts] orbs).
  local function orb_items()
    if M.orbs ~= nil then
      return M.orbs
    end
    M.orbs = {}
    local k = 1
    while true do
      local item, levels = VRFW.host.command(RUNTIME.ORB_AT, k)
      if type(item) ~= "number" then
        break
      end
      if k > N.orbs then
        Board.log("training mode: ERROR more level-use items than the orb layer's", N.orbs,
          "icons ([counts] orbs and the orb layer's count)")
        break
      end
      M.orbs[k] = {item = VRFW.ids.unsigned(item), levels = integer(levels)}
      k = k + 1
    end
    return M.orbs
  end

  local function orb_stock(item)
    return integer(VRFW.host.command(VRFW.commands.GET_ITEM_NUM, item, false))
  end

  local function item_name(item)
    local name = VRFW.host.command(VRFW.commands.GET_ITEM_PARAM, item, 0)
    return type(name) == "string" and name or ""
  end

  -- Whether the orbs show: the mode is on, a level-use item exists and the player is below his level cap.
  local function orbs_shown()
    return M.on and exists(L.orb) and #orb_items() > 0 and M.level < M.level_cap
  end

  -- Orb instance `instance`'s icon: the plain blank sprite on its quad (the game puts an item icon only on a quad whose
  -- sprite is set), then, once the instance finished loading, the game's item icon command, asked once per item and
  -- setup (an icon asked on a still-loading instance never shows; docs/framework/level-picker.md section 7).
  local function orb_icon(instance, item)
    if M.orb_icon[instance] == item then
      return
    end
    M.orb_icon[instance] = item
    local O = TL.orbs
    local atlas, sprite = VRFW.screen_art.plain("blank")
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L.orb, atlas, sprite, O.icon_slot, 0, instance)
    VRFW.paint.loaded(L.orb, instance, "VictoryRoadDeluxe.training_orb_icon", function(layer, inst)
      VRFW.host.menu_command(VRFW.commands.SET_ITEM_ICON, layer, inst, O.icon_mesh, O.icon_slot, item)
    end, VRFW.commands.IS_LOADING_LAYER)
  end

  -- The orb row over the player's card, centred on the position line and [orbs] rise above it: each orb's icon, its
  -- count (dimmed at none) and the focus frame on the focused one; hidden at the level cap.
  local function draw_orbs()
    if not exists(L.orb) then
      return
    end
    local O, items = TL.orbs, orb_items()
    local x, y = global_position(L.gauge, POSITION_ROW, TL.gauge.origin)
    local visible = orbs_shown() and x ~= nil
    local left, right = M.position.line_left, M.position.line_right
    local middle = left ~= nil and (left + right) / 2 or TL.position_row.centre_x
    local centre = visible and x - TL.gauge.origin_x + middle or 0
    local top = visible and y + TL.position_row.line_dy + O.rise + O.icon / 2 or 0
    for k = 1, N.orbs do
      local instance, orb = k - 1, items[k]
      if ready(L.orb, instance) and visible and orb ~= nil then
        local owned = orb_stock(orb.item)
        F(CMD.LOCAL_POS, L.orb, centre + (k - (#items + 1) / 2) * O.pitch - O.icon / 2, top, 0, instance)
        orb_icon(instance, orb.item)
        F(VRFW.commands.TEXT_STYLE, L.orb, instance, O.count_text, O.count_style)
        F(CMD.TEXT, L.orb, O.count_text, text(TL.texts.orb_count, owned), instance)
        F(CMD.MESH, L.orb, O.focus, M.orb == k, instance)
        alpha(L.orb, instance, owned > 0 and 1.0 or O.empty_alpha)
        show(L.orb, instance, true)
      elseif ready(L.orb, instance) then
        show(L.orb, instance, false)
      end
    end
  end

  -- ---------------------------------------------------------------------------------------------------- the gauges
  local function set_number(row, number, value, visible)
    -- the primitive index of a number node is fixed while the instance stays open (kept with its drawn state)
    local slot = drawn_of(L.gauge, row)
    local index = slot["index|" .. tostring(number)]
    if index == nil then
      index = F(CMD.PRIM_INDEX, L.gauge, row, number)
      slot["index|" .. tostring(number)] = index
    end
    if index ~= nil then
      F(VRFW.commands.PRIM_VALUE, L.gauge, row, index, value, true)
    end
    F(VRFW.commands.PRIM_VISIBLE, L.gauge, row, number, visible)
  end

  -- The stat icon of gauge `row`: the player page's icon of the stat (the item card atlas's stat sprite, coloured by the
  -- theme as on the player page; [chart_numbers.stats] of the player page layout, Luck its own dice `luck`). Set only
  -- when the row's stat changes or the layer was opened again.
  local function gauge_icon(row, stat)
    local G, S = TL.gauge, Board.PAGE_STATS
    if M.gauge_icon[row] == stat then
      return
    end
    M.gauge_icon[row] = stat
    local word = S.words[stat + 1]
    local n = word ~= nil and S.icons[word] or nil
    local atlas, sprite
    if n ~= nil then
      atlas, sprite = S.icon_atlas, VRFW.crc32(string.format(S.icon_sprite, n))
    elseif stat == S.luck.stat then
      atlas, sprite = S.luck.atlas, S.luck.sprite
    end
    if sprite == nil then
      F(CMD.MESH, L.gauge, G.icon_mesh, false, row)
      return
    end
    F(VRFW.commands.SET_SPRITE, L.gauge, atlas, sprite, G.icon_slot, 0, row)
    F(CMD.MESH, L.gauge, G.icon_mesh, true, row)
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
    F(CMD.MESH, L.gauge, G.icon_mesh, false, row)
    F(CMD.MESH, L.gauge, G.slash, false, row)
    for _, number in ipairs({G.number_current, G.number_next, G.number_max}) do
      set_number(row, number, 0, false)
    end
    F(VRFW.commands.NODE_POSITION, L.gauge, row, G.bar, 0, B.parked_x)
    F(CMD.MESH, L.gauge, G.pill, true, row)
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
      F(CMD.MESH, L.talent, mesh, false, row)
    end
    F(CMD.NUMBERS_VISIBLE, L.talent, row, false)
    local stretch_x = (G.bar_x[2] - G.bar_x[1]) / G.track_size[1]
    local stretch_y = G.bar_height / G.track_size[2]
    node_at(L.talent, row, G.bar, G.bar_x[1] - G.track_at[1] * stretch_x, G.bar_top - G.track_at[2] * stretch_y)
    node_size(L.talent, row, G.bar, stretch_x, stretch_y)
    node_at(L.talent, row, T.quad, T.fill_at[1] + T.fill_w * r0, T.fill_at[2] - (G.track_size[2] - T.height) / 2)
    node_size(L.talent, row, T.quad, math.max(T.fill_w * (r1 - r0), 0), T.height)
    F(CMD.MESH, L.talent, T.quad, true, row)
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
    F(VRFW.commands.GROUP_RATE, L.gauge, G.rate, 0, rate, row, false, G.rate_group)
    F(VRFW.commands.GROUP_RATE, L.gauge, G.rate_lowered, 0, math.max(rate, rate_saved), row, false,
      G.rate_group)
    alpha(L.gauge, row, row_alpha(stat))
    gauge_icon(row, stat)
    F(CMD.MESH, L.gauge, G.pill, false, row)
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
    put(VRFW.host.try_menu_command, CMD.NUMBERS_VISIBLE, L.arrow, instance, false)
    for _, style in ipairs(A.number_styles) do
      F(VRFW.commands.PRIM_VISIBLE, L.arrow, instance, style, false)
    end
    F(VRFW.commands.NODE_VISIBLE, L.arrow, A.number, false, instance)
    for _, side in ipairs(A.sides) do
      F(VRFW.commands.NODE_VISIBLE, L.arrow, side, false, instance)
    end
    F(VRFW.commands.NODE_VISIBLE, L.arrow, up and A.up or A.down, true, instance)
    local sprite = up and A.up_sprite or A.down_sprite
    F(VRFW.commands.SET_SPRITE, L.arrow, A.atlas, sprite[1], sprite[2], 0, instance)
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
        M.card_meshes[mesh] = F(CMD.IS_MESH, layer, mesh, 0) == true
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
      F(VRFW.commands.NODE_VISIBLE, layer, locator, on, 0)
    end
    for _, mesh in ipairs(meshes) do
      F(CMD.MESH, layer, mesh, on and kept[mesh] == true, 0)
    end
    for _, node in ipairs(C.hidden_texts) do
      F(VRFW.commands.TEXT_VISIBLE, layer, node, on, 0)
    end
    for _, number in ipairs(C.hidden_numbers) do
      F(VRFW.commands.PRIM_VISIBLE, layer, 0, number, on)
    end
  end

  -- The card's geometry: the detail locator placed so the name lands right of the icon, the band and icon placed back
  -- from it (`on`), or the window's own joints again. The window's flavour text stays empty while the card shows.
  -- The move window's draw priority while the stat card shows: [priority] band, and at least one over the page's band
  -- (the black page), so the purple header draws on top of the page; its own priority is put back on exit.
  local function band_priority(on)
    local layer = Board.MOVE_DETAIL_LAYER
    if on and M.band_priority == nil then
      local own = funcLuaMenuCommand(VRFW.commands.GET_DRAW_PRIORITY, layer, 0)
      local page = exists(L.page_band) and funcLuaMenuCommand(VRFW.commands.GET_DRAW_PRIORITY, L.page_band, 0) or nil
      local want = math.max(TL.priority.band, type(page) == "number" and page + 1 or 0)
      if want >= TL.priority.head_track then
        Board.log("training mode: ERROR the page band's draw priority", page, "puts the card's header over its bar",
          "([priority] head_track", TL.priority.head_track .. ")")
      end
      M.band_priority = type(own) == "number" and own or false
      funcLuaMenuCommand(CMD.PRIORITY, layer, 0, want, true)
    elseif not on and M.band_priority ~= nil then
      if M.band_priority then
        funcLuaMenuCommand(CMD.PRIORITY, layer, 0, M.band_priority, true)
      end
      M.band_priority = nil
    end
  end

  local function card_layout(on)
    local C, layer = TL.card, Board.MOVE_DETAIL_LAYER
    local locator_x = C.x0 + C.pad + C.icon + C.gap - C.name_x
    if on then
      local base, places = DETAIL.layers.base, DETAIL.places
      node_at(base, 0, places.detail_locator, locator_x, places.detail.compact[2])
    end
    band_priority(on)
    -- the header overhangs the page: overhang_top above its top, overhang_side past each side
    local top, side = C.overhang_top, C.overhang_side
    for _, band in ipairs(C.bands) do
      local d = C.band_default
      node_at(layer, 0, band, on and C.x0 - side - locator_x or d[1], on and C.band_y + top or d[2])
      node_size(layer, 0, band, on and C.x1 - C.x0 + 2 * side or d[3], on and C.band_height or d[4])
    end
    local icon = on and {C.x0 + C.pad - locator_x, C.icon_y + top, C.icon, C.icon} or C.icon_default
    node_at(layer, 0, C.icon_mesh, icon[1], icon[2])
    node_size(layer, 0, C.icon_mesh, icon[3], icon[4])
    local name = on and {C.name_at[1], C.name_at[2] + top, C.name_at[3], C.name_at[4]} or C.name_default
    node_at(layer, 0, C.name, name[1], name[2])
    node_size(layer, 0, C.name, name[3], name[4])
    F(CMD.TEXT, layer, C.flavor, "", 0)
    F(VRFW.commands.TEXT_VISIBLE, layer, C.flavor, not on, 0)
  end

  -- The card's box under the header (owner 2026-12-08, as retail: the purple header sits above the box, never on it):
  -- its top `page_gap` under the header's bottom and its bottom the card's content's (M.card_bottom), both from the
  -- header's top, screen px.
  local function white_card_top()
    return TL.card.band_height + TL.card.page_gap
  end

  local function white_card_height()
    return math.max(0, (M.card_bottom or white_card_top()) - white_card_top())
  end

  --- The right page's white card while the training mode shows: the host's rect `rect` (x0, page top, x1), from under
  --- the header (which overhangs the page top by `[card] overhang_top`) down to the stat card's content, so no row of
  --- the card hangs below it.
  function Board.training_card(rect)
    local top = rect[2] - TL.card.overhang_top + white_card_top()
    return {rect[1], top, rect[3], top + white_card_height()}
  end

  -- The host's white card under the stat card (CharacterReforged's EVT_PPG_HOST.card): the card instance's pill from the
  -- header's top-left over the card's width and its content's height, placed from the instance's origin node (both in
  -- global units).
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
    F(CMD.MESH, L.card, G.icon_mesh, false, 0)
    F(CMD.MESH, L.card, G.slash, false, 0)
    F(CMD.NUMBERS_VISIBLE, L.card, 0, false)
    F(VRFW.commands.NODE_POSITION, L.card, 0, G.bar, 0, TL.backing.parked_x)
    F(CMD.MESH, L.card, G.pill, true, 0)
    -- the box's top-left: under the header's bottom, inside its side overhang (global units, y up)
    node_at(L.card, 0, G.pill, band_x + C.overhang_side - origin_x, band_y - white_card_top() - origin_y)
    node_size(L.card, 0, G.pill, C.x1 - C.x0, white_card_height())
    show(L.card, 0, true)
  end

  -- A text of the card in style `style` and colour `colour` (0xRRGGBB): on the header (the mod's own sprite, the same
  -- in every theme) a fixed [card_text] colour, on the box and its cells a UI palette role's ([palette]).
  local function card_text(layer, instance, node, line, style, colour)
    if style ~= nil then                         -- nil: the node keeps its own style
      F(VRFW.commands.TEXT_STYLE, layer, instance, node, style)
    end
    F(CMD.TEXT, layer, node, line, instance)
    F(VRFW.commands.TEXT_COLOUR, layer, instance, node, true, VRFW.text_colour(colour))
  end

  -- A text box's size: node `node` of `layer`'s `instance`, `size` = [width, height] (screen px); its place is the
  -- layout's (a text node does not move by node translation).
  local function text_size(layer, instance, node, size)
    node_size(layer, instance, node, size[1], size[2])
  end

  -- A use's number: rounded to [uses] decimals, written by `format` ([uses] amount_format) with the
  -- language's decimal mark ([texts] decimal_mark).
  local function figure_text(value, format)
    local scale = 10 ^ TL.uses.decimals
    local figure = string.format(format, math.floor(value * scale + 0.5) / scale)
    return (figure:gsub("%.", Board.sets_text(TL.texts.decimal_mark), 1))
  end

  -- The parts of a card object (a copy of the retail equipment plate): its `shown` locators on, the rest of its
  -- locators, the `hidden` meshes off.
  local function card_object_parts(layer, instance, P)
    for _, locator in ipairs(TL.row.list_locators) do
      local on = false
      for _, shown in ipairs(P.shown_locators) do
        on = on or shown == locator
      end
      F(VRFW.commands.NODE_VISIBLE, layer, locator, on, instance)
    end
    for _, mesh in ipairs(P.hidden_meshes) do
      F(CMD.MESH, layer, mesh, false, instance)
    end
  end

  -- ------------------------------------------------------------------------------------------- the header's bar
  -- The head instances ([head]): one per segment, then the track, the total, the Freedom text and the Freedom preview.
  -- A text node does not move at run time (Menus/training_mode.toml places the head layout's text boxes): each
  -- instance stands at its first text box's top-left and its plates are placed from there.
  local function track_instance()
    return #TL.head.segments
  end

  local function total_instance()
    return #TL.head.segments + 1
  end

  local function free_instance()
    return #TL.head.segments + 2
  end

  local function preview_instance()
    return #TL.head.segments + 3
  end

  -- A head instance's mesh `mesh` as a box: [x, y] from the instance (screen px, y down), w x h.
  local function head_box(instance, mesh, x, y, w, h)
    node_at(L.head, instance, mesh, x, -y)
    node_size(L.head, instance, mesh, w, h)
  end

  -- The striped Freedom preview right of the segments, from `at` (the final value) over what the player's unspent
  -- Freedom `free` would add, up to the track's end `span`; hidden at none.
  local function draw_preview(at, free, span, shown)
    local H = TL.head
    local preview = preview_instance()
    if not ready(L.head, preview) then
      return
    end
    local x = math.floor(at * H.track_w / span + 0.5)
    local w = math.floor(math.min(span, at + free) * H.track_w / span + 0.5) - x
    if not shown or w <= 0 then
      show(L.head, preview, false)
      return
    end
    M.head_at[preview] = {H.track_x + x, H.track_y}
    head_box(preview, H.fill, 0, 0, w, H.track_h)
    F(CMD.MESH, L.head, H.fill, true, preview)
    show(L.head, preview, true)
  end

  -- «Libertad N / total» (the player's unspent Freedom `free` over his whole Freedom `pool`, not part of the total;
  -- shown at 0 too, owner 2026-12-08: a spent pool must not read as none) as plain text in the legend's style and the
  -- palette's purple role (owner 2026-12-08: the lilac pill clipped it), written and measured before the legend so the
  -- entries end before it; its width, 0 while hidden (`shown` false: no stat).
  local function write_free(free, pool, shown)
    local H = TL.head
    local instance = free_instance()
    if not ready(L.head, instance) then
      return 0
    end
    if not shown then
      show(L.head, instance, false)
      return 0
    end
    local line = Board.sets_text(TL.texts.free_left, tostring(free), tostring(pool))
    F(CMD.MESH, L.head, H.fill, false, instance)
    card_text(L.head, instance, H.label_text, line, H.legend_style, VRFW.ui_palette.hex(TL.palette.free))
    return math.ceil(measure("legend", L.head, instance, H.label_text, line) or H.legend_w)
  end

  -- The bar's segments and their legend entries: `parts` = {base, trained, talent} of the shown stat (nil: hidden),
  -- each part's share of the track `span` long (the stat's cap) in its colour, its square and «name value» under it
  -- (the palette's text role: light on the dark box, dark on the light one), the Freedom text after them, then the
  -- Freedom preview. A segment instance stands at its legend name's top-left; its bar part and square are placed from
  -- there. The legend entries follow each other from `legend_x`, each as wide as the engine measures its text (owner
  -- 2026-12-08: a fixed width let «Entrenado 373» run over «Talento 0»), `legend_spacing` apart; an entry that would
  -- reach the Freedom text (kept inside the track's width) is squeezed to end before it (`legend_fit_style`).
  local function draw_segments(parts, span, free, pool)
    local H = TL.head
    local legend_colour = VRFW.ui_palette.hex(TL.palette.legend)
    local free_w = write_free(free, pool, parts ~= nil)
    local limit = H.track_x + H.track_w - (free_w > 0 and free_w + H.legend_spacing or 0)
    local at = 0
    local square_x = H.legend_x
    for k, segment in ipairs(H.segments) do
      local instance = k - 1
      if ready(L.head, instance) and parts ~= nil then
        local value = math.max(0, parts[k] or 0)
        local x = math.floor(at * H.track_w / span + 0.5)
        at = math.min(span, at + value)
        local w = math.floor(at * H.track_w / span + 0.5) - x
        local name_x = square_x + H.legend_square + H.legend_gap
        M.head_at[instance] = {name_x, H.legend_y}
        head_box(instance, H.fill, H.track_x + x - name_x, H.track_y - H.legend_y, w, H.track_h)
        F(CMD.MESH, L.head, H.fill, w > 0, instance)
        head_box(instance, H.legend_mesh, square_x - name_x, (H.legend_h - H.legend_square) / 2, H.legend_square,
          H.legend_square)
        F(CMD.MESH, L.head, H.legend_mesh, true, instance)
        local line = Board.sets_text(TL.texts.use_label, Board.sets_text(segment.label), tostring(value))
        card_text(L.head, instance, H.label_text, line, H.legend_style, legend_colour)
        local text_w = math.ceil(measure("legend", L.head, instance, H.label_text, line) or H.legend_w)
        local room = limit - name_x
        if text_w > room then
          text_w = math.max(0, room)
          F(VRFW.commands.TEXT_STYLE, L.head, instance, H.label_text, H.legend_fit_style)
        end
        text_size(L.head, instance, H.label_text, {text_w, H.legend_h})
        square_x = name_x + text_w + H.legend_spacing
        show(L.head, instance, true)
      elseif ready(L.head, instance) then
        show(L.head, instance, false)
      end
    end
    if free_w > 0 then
      M.head_at[free_instance()] = {square_x, H.legend_y}
      show(L.head, free_instance(), true)
    end
    draw_preview(at, free, span, parts ~= nil)
    local track = track_instance()
    if ready(L.head, track) and parts ~= nil then
      M.head_at[track] = {H.track_x, H.track_y}
      head_box(track, H.fill, 0, 0, H.track_w, H.track_h)
      F(CMD.MESH, L.head, H.fill, true, track)
      show(L.head, track, true)
    elseif ready(L.head, track) then
      show(L.head, track, false)
    end
  end

  -- The header's total ([total]): «Total» (or «✓ Máximo» once the Freedom is spent) over the final value, the cap
  -- beside it; hidden without a stat.
  local function draw_total(total, cap, maxed)
    local H, T, TO = TL.head, TL.card_text, TL.total
    local cell = total_instance()
    if not ready(L.head, cell) then
      return
    end
    if total == nil then
      show(L.head, cell, false)
      return
    end
    M.head_at[cell] = {TO.x, TO.y}
    F(CMD.MESH, L.head, H.fill, false, cell)
    text_size(L.head, cell, H.label_text, TO.label_size)
    text_size(L.head, cell, H.value_text, TO.value_size)
    text_size(L.head, cell, H.spare_text, TO.cap_size)
    card_text(L.head, cell, H.label_text, Board.sets_text(maxed and TL.texts.max_label or TL.texts.total_label),
      TO.label_style, maxed and T.max_label or T.label)
    card_text(L.head, cell, H.value_text, tostring(total), TO.value_style, T.value)
    card_text(L.head, cell, H.spare_text, string.format(TO.cap_format, cap), TO.cap_style, T.label)
    show(L.head, cell, true)
  end

  -- The panel's pieces (owner sketch v2, 2026-12-03; 2026-12-08): `parts` = {base, trained, talent} of the shown stat
  -- (nil on the position row: no bar, no total), `free` the player's unspent Freedom, `pool` his whole Freedom,
  -- `total` the final value, `cap` the stat's highest value (the bar's track). Each piece's place from the header's
  -- top-left goes to M.head_at; place_card_parts moves the instances there.
  local function draw_head(parts, free, pool, total, cap)
    if not exists(L.head) then
      return
    end
    M.head_at = {}
    local span = math.max(cap or 0, total or 0, 1)
    draw_segments(parts, span, free, pool)
    draw_total(parts ~= nil and total or nil, math.max(cap or 0, total or 0), parts ~= nil and free <= 0)
    M.uses_at = nil
  end

  -- ------------------------------------------------------------------------------------------------ the stat uses
  -- The header's pieces and the use cells, placed from the header's global top-left (it settles after its layout: the
  -- pieces move again only when it moved or they were drawn again): head instance k at M.head_at[k], a drawn use cell
  -- at its {column, row} of M.use_place ([uses]).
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
        F(CMD.LOCAL_POS, L.head, x + place[1], y - place[2], 0, instance)
      end
    end
    if exists(L.use_line) then
      for cell, place in pairs(M.use_place) do
        F(CMD.LOCAL_POS, L.use_line, x + U.pad + place[1] * (U.cell[1] + U.gap[1]),
          y - U.top - place[2] * (U.cell[2] + U.gap[2]), 0, cell)
      end
    end
  end

  -- The uses of stat index `stat` (the mods' VRFW.Character.StatUse declarations, fixed while the game runs: asked
  -- once per stat for the screen's life).
  local function stat_uses(stat)
    local uses = M.uses[stat]
    if uses ~= nil then
      return uses
    end
    uses = {}
    while true do
      local ok, name, value, atlas, icon, rule, amount = VRFW.host.command(RUNTIME.STAT_USE, stat, #uses + 1)
      if ok ~= true then
        break
      end
      uses[#uses + 1] = {name = name, value = value, atlas = atlas, icon = icon, rule = rule, amount = amount}
    end
    M.uses[stat] = uses
    return uses
  end

  -- The uses of stat index `stat` that add something at the stat's final value `total` (a use whose amount rounds to 0
  -- gives no bonus and is not shown); none without a stat.
  local function shown_uses(stat, total)
    local shown = {}
    if stat == nil then
      return shown
    end
    for _, u in ipairs(stat_uses(stat)) do
      if figure_text(u.value * total, TL.uses.amount_format) ~= figure_text(0, TL.uses.amount_format) then
        shown[#shown + 1] = u
      end
    end
    return shown
  end

  -- How many rows the grid takes for `count` uses ([uses] columns that fill column by column, at most `rows`).
  local function use_rows(count)
    local U = TL.uses
    return math.min(U.rows, math.ceil(count / U.columns))
  end

  -- How far the card's content reaches under the header's top (screen px): the uses' last row, else the legend row
  -- while a stat shows, else the header, plus [card] bottom_pad.
  local function content_bottom(shown, rows)
    local H, U, C = TL.head, TL.uses, TL.card
    local bottom = C.band_height
    if rows > 0 then
      bottom = U.top + rows * U.cell[2] + (rows - 1) * U.gap[2]
    elseif shown then
      bottom = H.legend_y + H.legend_h
    end
    return bottom + C.bottom_pad
  end

  -- The uses `uses` (shown_uses) in the grid's cells, one each ([uses]), filling column by column (owner 2026-12-08): a
  -- matte cell in the palette's cell role, the use's icon and whole name (the text role; a squeezing style shrinks it
  -- to its box) on the left, the amount it adds at the stat's final value `total` (figure x total) right-aligned in the
  -- green role, from the same values as the bar and the total; the cells past the uses are not drawn. The texts sit
  -- in their own boxes of the use_line layout (Menus/training_mode.toml), so they never overlap. The tint goes on the
  -- shown cell, with the mode read at this paint. Each cell logs once per name what it drew.
  local function draw_uses(stat, uses, total)
    local U, P = TL.uses, TL.palette
    local name_colour, amount_colour = VRFW.ui_palette.hex(P.name), VRFW.ui_palette.hex(P.amount)
    local cell_r, cell_g, cell_b = VRFW.ui_palette.rgb(P.cell)
    local capacity = U.columns * U.rows
    if #uses > capacity and not M.uses_over[stat] then
      M.uses_over[stat] = true
      Board.log("training mode: ERROR stat", stat, "has", #uses, "uses, more than the card's", capacity,
        "cells ([uses] columns x rows and the use_line layer's count)")
    end
    local rows = use_rows(#uses)
    M.use_place = {}
    for cell = 0, capacity - 1 do
      local u = uses[cell + 1]
      if ready(L.use_line, cell) and u == nil then
        show(L.use_line, cell, false)
      elseif ready(L.use_line, cell) then
        M.use_place[cell] = {math.floor(cell / rows), cell % rows}
        F(VRFW.commands.SET_SPRITE, L.use_line, u.atlas, u.icon, U.icon_slot, 0, cell)
        local name = Board.sets_text(u.name)
        card_text(L.use_line, cell, U.name_text, name, U.name_style, name_colour)
        local amount = Board.sets_text(u.amount, figure_text(u.value * total, U.amount_format))
        card_text(L.use_line, cell, U.amount_text, amount, U.amount_style, amount_colour)
        local drawn = stat .. ":" .. cell .. ":" .. name
        if M.uses_logged[drawn] == nil then
          M.uses_logged[drawn] = true
          Board.log("training mode: use cell", cell, "stat", stat, "name id", u.name, "text '" .. name .. "'",
            "bytes", #name, "amount '" .. amount .. "'", "colours", string.format("%06X %06X", name_colour,
            amount_colour))
        end
        show(L.use_line, cell, true)
        if cell_r ~= nil then
          F(VRFW.commands.MATERIAL_COLOR, L.use_line, cell, U.cell_tint, cell_r, cell_g, cell_b)
        end
      end
    end
    M.uses_at = nil
    place_card_parts()
  end

  -- A use cell's fixed parts ([uses]): its plate (VRFW's white UI palette square, tinted when drawn) and its icon,
  -- placed and sized here; its name and amount boxes are the use_line layout's, the plate's other text node hidden.
  local function use_cell_layout(cell)
    local U = TL.uses
    F(VRFW.commands.SET_SPRITE, L.use_line, VRFW.crc32(VRFW.ui_palette.ATLAS), VRFW.crc32(VRFW.ui_palette.SQUARE),
      U.plate_slot, 0, cell)
    F(CMD.MESH, L.use_line, U.plate, true, cell)
    F(CMD.MESH, L.use_line, U.icon_mesh, true, cell)
    node_at(L.use_line, cell, U.plate, 0, 0)
    node_size(L.use_line, cell, U.plate, U.cell[1], U.cell[2])
    node_at(L.use_line, cell, U.icon_mesh, U.icon_at[1], -U.icon_at[2])
    node_size(L.use_line, cell, U.icon_mesh, U.icon_at[3], U.icon_at[4])
    for _, node in ipairs({U.name_text, U.amount_text}) do
      F(VRFW.commands.TEXT_VISIBLE, L.use_line, node, true, cell)
    end
    for _, node in ipairs(U.hidden_texts) do
      F(VRFW.commands.TEXT_VISIBLE, L.use_line, node, false, cell)
    end
  end

  -- `icon`: a sprite of `atlas` (nil: the retail stat icons' atlas), 0 = none.
  local function draw_card(title, icon, s, stat, atlas)
    local C, layer = TL.card, Board.MOVE_DETAIL_LAYER
    if not exists(layer) then
      return
    end
    Board.hide_details()
    Board.sets_open_layer(layer)
    card_move_parts(false)
    F(CMD.MESH, layer, C.bands[1], true, 0)
    F(VRFW.commands.SET_SPRITE, layer, TL.atlas.own, C.band_sprite, C.band_slot, 0, 0)
    F(CMD.TEXT, layer, C.name, title, 0)
    F(VRFW.commands.TEXT_VISIBLE, layer, C.name, true, 0)
    if icon ~= 0 then
      F(VRFW.commands.SET_SPRITE, layer, atlas or TL.gauge.icon_atlas, icon, C.icon_slot, 0, 0)
    end
    F(CMD.MESH, layer, C.icon_mesh, icon ~= 0, 0)
    card_layout(true)
    show(layer, 0, true)
    M.settling = true                           -- the band's global position settles after this layout
    -- One set of values for the bar, the total and the uses: the trained value (base + trained points; a drained stat
    -- shows its lowered value as the base part), the carried Talents' points on top (the final value, the rows'), and
    -- the player's unspent Freedom (the runtime's «available», what a raise spends before draining a counterpart) over
    -- his whole Freedom (the runtime's free points).
    local shown = M.info.ok and s ~= nil
    local free = M.info.ok and math.max(0, M.info.available or 0) or 0
    local pool = M.info.ok and math.max(0, M.info.total or 0) or 0
    local parts, value, cap = nil, nil, nil
    if shown then
      local trained_value = math.max(0, working_value(s))
      local base = math.min(s.base, trained_value)
      value = math.max(0, s.final)
      parts = {base, trained_value - base, math.max(0, value - trained_value)}
      cap = math.max(value, s.final_top or 0)
    end
    local uses = shown_uses(shown and stat or nil, value or 0)
    local rows = use_rows(#uses)
    M.card_bottom = content_bottom(shown, rows)
    draw_head(parts, free, pool, value, cap)
    draw_uses(stat, uses, value or 0)
    Board.page_card()                            -- the white card follows the content's height
    draw_white_card()
  end

  local function draw_panel()
    if M.selected == ON_POSITION then
      local title = string.gsub(Board.sets_text(TL.texts.position_label), "[:%s]+$", "")
      return draw_card(title, 0, nil)
    end
    local stat = M.selected
    local icon, atlas = 0, nil
    local luck = Board.PAGE_STATS.luck
    if stat < TL.icons.retail_count then
      local ok, retail = pcall(MENU_DEF.GetStatusParamIconName, stat)
      icon = ok and type(retail) == "number" and retail or 0
    elseif stat == luck.stat then
      icon, atlas = luck.plain_sprite, luck.atlas
    end
    draw_card(stat_name(stat), icon, M.stats[stat], stat, atlas)
  end

  local function draw_guide()
    local T, line = TL.texts, M.hint
    if line == nil then
      if M.orb ~= nil then
        line = text(T.orb_guide, M.name)
      elseif not M.info.ok then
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
    if M.orb ~= nil then
      keys[#keys + 1] = {text = VRFW.menu_keys.TEXT_ACCEPT, glyph = K.glyph_enter, input = K.enter}
    end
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
    show(L.panel, 0, true)
    draw_position_row()
    for row = 1, N.stat_rows do
      draw_row(row)
      draw_gauge(row)
    end
    if M.selected == ON_POSITION and M.orb == nil then
      pcall(draw_position_keys)
    elseif M.orb ~= nil then
      for ring = 0, N.keys - 1 do
        if ready(L.keys, ring) then
          show(L.keys, ring, false)
        end
      end
    end
    draw_orbs()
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

  -- The orb to focus when the orb row takes the focus: the first the bag holds, else the first.
  local function first_orb()
    for k, orb in ipairs(orb_items()) do
      if orb_stock(orb.item) > 0 then
        return k
      end
    end
    return 1
  end

  -- Up / Down over the orb row (while it shows), the position row and the stat rows, wrapping around; the orb row
  -- stands above the position row (on it the selection stays the position row's).
  local function move_row(direction)
    M.hint = nil
    local orbs = orbs_shown() and 1 or 0
    local at = M.orb ~= nil and -1 or (M.selected == ON_POSITION and POSITION_ROW or row_of(M.selected))
    local row = (at + orbs + direction) % (N.stat_rows + 1 + orbs) - orbs
    M.orb = row == -1 and first_orb() or nil
    M.selected = (row == -1 or row == POSITION_ROW) and ON_POSITION or stat_of(row)
    sound(TL.sounds.cursor)
    redraw(false)
  end

  -- Left / Right on the orb row: the next shown orb, no wrap.
  local function move_orb(direction)
    local target = M.orb + direction
    if target < 1 or target > #orb_items() then
      Board.sound("REFUSED")
      return
    end
    M.orb, M.hint = target, nil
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

  -- The mode's keys (names of the board's key table, Board.SETS.keys) and the ones that repeat while held ([keys]).
  local KEY_NAMES = {"enter", "click", "back", "right_click", "func1", "func2", "func4", "up", "down", "left", "right",
    "previous_page", "next_page", "mouse_left"}
  local REPEATING = {}
  for _, name in ipairs(TL.keys.repeating) do
    REPEATING[name] = true
  end
  -- The keys that step a stat's value ([keys] value_keys): on a stat row they repeat on their own, faster beat
  -- (value_first_ms, then every value_every_ms; owner 2026-12-08); elsewhere (the position row, the orbs) on the
  -- menus' cursor beat.
  local VALUE_KEYS = {}
  for _, name in ipairs(TL.keys.value_keys) do
    VALUE_KEYS[name] = true
  end
  -- The step of a held value key by time held ([keys] value_steps, owner 2026-12-09): each row's points from the first
  -- repeat at or past its after_ms held (the n-th repeat comes value_first_ms + (n - 1) * value_every_ms after the press).
  local VALUE_STEPS = {}
  for _, row in ipairs(TL.keys.value_steps) do
    local from = row.after_ms <= 0 and 0
      or 1 + math.max(0, math.ceil((row.after_ms - TL.keys.value_first_ms) / TL.keys.value_every_ms))
    VALUE_STEPS[#VALUE_STEPS + 1] = {from = from, points = row.points}
  end

  -- The points one beat of a value key steps on its `repeats`-th repeat (0 = its press).
  local function value_step(repeats)
    local points = 1
    for _, row in ipairs(VALUE_STEPS) do
      if repeats >= row.from then
        points = row.points
      end
    end
    return points
  end

  -- The beat of key `name` (VRFW.key_repeat), made on its first read: the menus' cursor beat, or with `value` the
  -- value keys' beat ([keys] value_first_ms / value_every_ms).
  local function key_beat(name, value)
    local slot = value and name .. "#value" or name
    local beat = M.held[slot]
    if beat == nil then
      beat = value and VRFW.key_repeat.new(TL.keys.value_first_ms, TL.keys.value_every_ms) or VRFW.key_repeat.new()
      M.held[slot] = beat
    end
    return beat
  end

  -- Whether Left / Right step a stat's value now (a stat row has the focus, no orb).
  local function on_value_row()
    return M.orb == nil and M.selected ~= ON_POSITION
  end

  -- This frame's presses: {[name] = 0} on the frame a key goes down, {[name] = n} on the n-th repeat of a held
  -- repeating key (VRFW.key_repeat: real time, the same pace at any frame rate). Keys are read as levels
  -- (VRFW.key_repeat.held: true for as long as the key is held), so a key acts only on its press and its repeats.
  -- A value key reads both its beats (they agree on the press), the stat rows taking the value beat's repeats.
  local function read_presses()
    local presses = {}
    local value_row = on_value_row()
    for _, name in ipairs(KEY_NAMES) do
      local held = VRFW.key_repeat.held(K[name], K.controls) or nil
      presses[name] = key_beat(name):beat(held, REPEATING[name] == true)
      if VALUE_KEYS[name] then
        local value = key_beat(name, true):beat(held, true)
        if value_row then
          presses[name] = value
        end
      end
    end
    return presses
  end

  -- Takes the keys held now as already pressed (the Accept that opened the mode acts on nothing).
  local function hold_keys()
    for _, name in ipairs(KEY_NAMES) do
      local held = VRFW.key_repeat.held(K[name], K.controls) or nil
      key_beat(name):hold(held)
      if VALUE_KEYS[name] then
        key_beat(name, true):hold(held)
      end
    end
  end

  -- Left / Right on a stat row: the points of [keys] value_steps for how long the key is held (`repeats`: how many times
  -- the held key repeated, 0 on its press), at least big_step with the big steps on. On the position row only the press
  -- switches (a held key would switch back and forth); the switch may ask first, so the keys held after it count as
  -- already pressed.
  local function step(direction, repeats)
    if M.orb ~= nil then
      return move_orb(direction)
    end
    if M.selected == ON_POSITION then
      if repeats == 0 then
        switch_position()
        hold_keys()
      end
      return
    end
    if not M.info.ok then
      Board.sound("REFUSED")
      return
    end
    local KS = TL.keys
    local amount = value_step(repeats)
    if M.big_steps then
      amount = math.max(amount, KS.big_step)
    end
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
    if not orbs_shown() then
      M.orb = nil
    end
    redraw(true)
  end

  -- Accept / click on orb `k`: the level picker (VRFW.level_picker, its pick window with the orb's icon on the cost
  -- row, stepped with L1 / R1 as the move level items' question) offers from one orb up to what the bag holds and what the player needs to reach his level cap (the last orb
  -- may pass it: he stops at the cap); unsaved training is saved or dropped first, as a player switch asks. The levels
  -- are the inventory's own (VRFW.item_level_use.give, the retail EXP grant), the orbs leave the bag.
  local function use_orb(k)
    local orb = orb_items()[k]
    if orb == nil then
      return
    end
    local name = item_name(orb.item)
    local most = math.min(orb_stock(orb.item), VRFW.item_level_use.units_to_cap(M.handle, orb.levels))
    if most < 1 then
      Board.sound("REFUSED")
      M.hint = text(TL.texts.orb_none, name)
      draw_guide()
      return
    end
    if M.info.ok and M.info.dirty then
      if VRFW.question.ask(text(TL.texts.ask_level, M.name)) then
        if not commit() then
          draw_guide()
          return
        end
      else
        VRFW.host.command(RUNTIME.CANCEL, M.handle)
      end
    end
    local from = text(TL.texts.orb_level, M.level)
    local steps = {}
    for units = 1, most do
      steps[units] = {item = orb.item, count = 1,
        label = text(TL.texts.orb_level, math.min(M.level + units * orb.levels, M.level_cap))}
    end
    Board.sound("DECIDE")
    local units = VRFW.level_picker.ask({steps = steps, item_name = item_name, level_keys = "shoulder", cost_form = "icons",
      overlay = {move = 0, chara = M.handle}, message = function(values)
        return text(TL.texts.orb_confirm, values.items, M.name, values.before, from, values.target, values.after,
          values.cost)
      end})
    if units ~= nil and units > 0 then
      VRFW.item_level_use.give(M.handle, orb.levels, units)
      VRFW.host.command(VRFW.commands.DELETE_ITEM, orb.item, units)
      Board.log("training mode orbs", VRFW.ids.hex_text(M.handle), "used", units, "x", VRFW.ids.hex_text(orb.item),
        "from level", M.level)
    end
    load_player(true)                            -- the level and the Freedom it gives
    if units ~= nil and units > 0 then
      update_chara_card()
      update_chara_status()
      Board.radar_hide()                         -- the rows show the stats; the status redraw shows the radar
      keep_covered()
      Board.sound("DECIDE")
      VRFW.question.notice(text(TL.texts.orb_done, M.name, text(TL.texts.orb_level, M.level)))
    end
    if not orbs_shown() then
      M.orb = nil
    end
    redraw(true)
  end

  -- -------------------------------------------------------------------------------------------------------- the mode
  -- The mode's layers are in the screen (without them the mode does not open and the log says why).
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
    return F(CMD.IS_VISIBLE, layer, instance) ~= false
      and VRFW.host.menu_command(VRFW.commands.POINTER_ON_TOUCH, Board.MENU, layer, instance, joint) and true or false
  end

  -- `presses`: this frame's presses (read_presses).
  local function mouse_frame(presses)
    local repeats = presses.mouse_left
    local click = repeats ~= nil
    local moved = Board.sets_pointer_moved()
    if moved then
      Board.sets_probe_moved()
    end
    if not (click or moved) then
      return false
    end
    for ring = 0, N.keys - 1 do
      if ready(L.keys, ring) and on_touch(L.keys, ring, TL.touch.key_ring) then
        if click then
          step(ring == 0 and -1 or 1, repeats)
        end
        return click
      end
    end
    for k = 1, #orb_items() do
      if ready(L.orb, k - 1) and on_touch(L.orb, k - 1, TL.touch.row) then
        if k ~= M.orb then
          M.hint, M.orb, M.selected = nil, k, ON_POSITION
          sound(TL.sounds.cursor)
          redraw(false)
        end
        if click and repeats == 0 then
          use_orb(k)
          hold_keys()
        end
        return click
      end
    end
    for row = POSITION_ROW, N.stat_rows do
      if ready(L.row, row) and on_touch(L.row, row, TL.touch.row) then
        local target = row == POSITION_ROW and ON_POSITION or stat_of(row)
        if target ~= nil and (target ~= M.selected or M.orb ~= nil) then
          M.hint, M.orb = nil, nil
          M.selected = target
          sound(TL.sounds.cursor)
          redraw(false)
        end
        if click and repeats == 0 and row == POSITION_ROW and M.info.ok then
          switch_position()
          hold_keys()
        end
        return click
      end
    end
    return false
  end

  -- The card's white card and header pieces follow the detail band's global position, which settles some frames after
  -- a layout: from a draw on (M.settling), each frame places them again until the band and the white card's origin
  -- stand still for one frame; then nothing is asked until the next draw.
  local function settle_card()
    if not M.settling then
      return
    end
    local band_x, band_y = global_position(Board.MOVE_DETAIL_LAYER, 0, TL.card.bands[1])
    local origin_x, origin_y = global_position(L.card, 0, TL.gauge.origin)
    local at = table.concat({tostring(band_x), tostring(band_y), tostring(origin_x), tostring(origin_y)}, ",")
    draw_white_card()
    place_card_parts()
    if at == M.settled_at then
      M.settling = false
    end
    M.settled_at = at
  end

  -- The key pressed this frame, as the mode's action. An action that may open a window (a question, a notice) takes
  -- the keys held when it ends as already pressed (hold_keys), so the key that closed the window acts on nothing here.
  local function run_frame()
    local P = read_presses()
    local enter, click = P.enter == 0, P.click == 0
    if P.back == 0 or P.right_click == 0 then
      local left = back()
      hold_keys()
      return left and "leave" or nil
    elseif mouse_frame(P) then
      return nil
    elseif M.orb ~= nil and (enter or click) then
      use_orb(M.orb)
    elseif M.selected == ON_POSITION and (enter or click) then
      switch_position()
    elseif M.info.ok and (enter or click) then
      if save(true) then
        return "leave"
      end
    elseif M.info.ok and P.func4 == 0 then
      save(false)
    elseif P.func1 == 0 then
      reset()
    elseif P.up ~= nil then
      move_row(-1)
      return nil
    elseif P.down ~= nil then
      move_row(1)
      return nil
    elseif P.left ~= nil then
      step(-1, P.left)
      return nil
    elseif P.right ~= nil then
      step(1, P.right)
      return nil
    elseif P.previous_page == 0 then
      switch_player(-1)
    elseif P.next_page == 0 then
      switch_player(1)
    elseif P.func2 == 0 then
      M.hint = nil
      M.big_steps = not M.big_steps
      Board.sound("OK")
      draw_guide()
      return nil
    else
      return nil
    end
    hold_keys()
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
    M.hint, M.big_steps, M.cursor_at, M.gauge_icon, M.scale, M.orb = nil, false, nil, {}, nil, nil
    Board.hide_details()
    Board.move_detail_changed(0)
    cover(true)
    load_player(true)
    M.selected = stat_of(1) or 0
    Board.log("training mode on", VRFW.ids.hex_text(M.handle))
    for _ = 1, TL.keys.open_wait do               -- the gauges bind their bars when the board opens them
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
    hold_keys()                                  -- the Accept that opened the mode must not count
    while true do
      coroutine.yield()
      settle_card()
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

  --- Runs the training mode as the board's action when an opener asked for it (VictoryRoadDeluxe.training_keys.TRAINING);
  --- without the mode's layers the board stays as it is and the log says why.
  function Board.training_open()
    Board.log("opened in the training mode", VRFW.ids.hex_text(Board.chara()))
    if not Board.training_run() then
      VRFW.logger.new("skill board screen").warn("training mode not opened: its layers are not in the screen")
    end
  end

  -- The mode's layers open with the board (its layer group) and start hidden at their draw order; they draw while
  -- the mode is on.
  local setup_layer = Board.setup_layer
  function Board.setup_layer(layer, instance)
    if counts[layer] == nil then
      return setup_layer(layer, instance)
    end
    forget(layer, instance)
    local priority = priorities[layer]
    if layer == L.gauge and instance == POSITION_ROW then
      priority = TL.priority.backing
    end
    if layer == L.head and instance == track_instance() then
      priority = TL.priority.head_track
    end
    F(CMD.PRIORITY, layer, instance, priority, true)
    show(layer, instance, false)
    return true
  end

  local open_layer = Board.open_layer
  function Board.open_layer(layer, instance)
    if counts[layer] == nil then
      return open_layer(layer, instance)
    end
    instance = instance or 0
    forget(layer, instance)                      -- the open resets the instance's layout
    if layer == L.card or layer == L.head or layer == L.use_line then
      M.settling = true
    end
    local G = TL.gauge
    if layer == L.card then
      F(VRFW.commands.SET_SPRITE, layer, TL.card.white_card_atlas, TL.card.white_card_sprite,
        TL.gauge.pill_slot, 0, instance)
    elseif layer == L.gauge and instance == POSITION_ROW then
      F(VRFW.commands.SET_SPRITE, layer, TL.atlas.own, TL.backing.sprite, TL.gauge.pill_slot, 0,
        instance)
    elseif layer == L.talent then
      F(VRFW.commands.SET_SPRITE, layer, TL.talent.atlas, TL.talent.sprite, TL.talent.slot, 0, instance)
    elseif layer == L.gauge then
      M.gauge_icon[instance] = nil              -- the open resets the layout: the icon is set again
      local group = F(CMD.GROUP_INDEX, layer, instance, G.rate_group)
      F(VRFW.commands.GROUP_RESET, layer, G.rate, group, instance)
      F(VRFW.commands.GROUP_RESET, layer, G.rate_lowered, group, instance)
    end
    if layer == L.head then
      -- a segment instance wears its segment's colour and legend square, the track its track, the preview its stripes;
      -- the total and the Freedom text have no plate
      local H = TL.head
      card_object_parts(layer, instance, H)
      local segment = H.segments[instance + 1]
      local sprite = segment ~= nil and segment.sprite or (instance == track_instance() and H.track_sprite)
        or (instance == preview_instance() and H.preview_sprite) or nil
      if sprite ~= nil then
        F(VRFW.commands.SET_SPRITE, layer, H.atlas, sprite, H.fill_slot, 0, instance)
      end
      if segment ~= nil then
        F(VRFW.commands.SET_SPRITE, layer, H.atlas, segment.square, H.legend_slot, 0, instance)
      end
      for _, node in ipairs({H.label_text, H.value_text, H.spare_text}) do
        F(CMD.TEXT, layer, node, "", instance)
      end
    elseif layer == L.use_line then
      card_object_parts(layer, instance, TL.uses)
      use_cell_layout(instance)
    elseif layer == L.orb then
      card_object_parts(layer, instance, TL.orbs)
      F(VRFW.commands.SET_SPRITE, layer, TL.atlas.own, TL.orbs.focus_sprite, TL.orbs.focus_slot, 0, instance)
      M.orb_icon[instance] = nil                 -- the open resets the layout: the icon is asked again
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
    elseif layer == L.orb then
      pcall(draw_orbs)
    end
    return true
  end

  local init = Board.init
  function Board.init()
    init()
    M.on, M.ready, M.saved_notice, M.covered, M.cursor_at, M.card_meshes = false, {}, false, nil, nil, nil
    M.uses_at, M.uses_over, M.uses_logged, M.use_place, M.card_bottom = nil, {}, {}, {}, nil
    M.drawn, M.layers, M.widths, M.uses, M.settling, M.settled_at = {}, {}, {}, {}, false, nil
    M.band_priority = nil
    M.orb, M.orbs, M.orb_icon = nil, nil, {}
  end
end
training_mode_part()
