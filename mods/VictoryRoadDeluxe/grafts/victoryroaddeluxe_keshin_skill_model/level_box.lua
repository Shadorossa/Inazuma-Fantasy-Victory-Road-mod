-- ability_list_menu: the level row at the bottom of the plain move card's panel on the «Habilidades» move tabs (owner
-- 2026-12-08, approved mockup: 5 cells of equal width across the card). One rectangle per level of the focused move,
-- lowest first: on top the level's logo, the game's own evolution mark of that grade as the move lists draw it
-- (AppendEvoCodeToSkillName of the move's growth type; «Nivel n» for a move whose growth type has none), centred under
-- it what that level gives the move, read from CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_EFFECTS (Features/TechniqueRules
-- hissatsu_levels.lua: the recast growth of each grade and the evolution cut-in from its grade on), and at its bottom,
-- inside it, the own icon of the item that gives that level (the last grade's item, «Cuaderno de evolución definitiva»,
-- on the last grade, the raise item «Mejora de supertécnica» on the others) and how many of it the level-up takes (the
-- `item` and `cost` of CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_EFFECTS, from threshold to threshold; [levels.icon]). Per
-- player (owner 2026-12-13): where a player is known, the level after his grade shows what the skill board would take
-- from him, the uses his move still misses (CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_ITEM_AT with his uses).
-- The move panel (skill_panel.lua) gives the row its box: its left, its top and its width. A move without levels
-- (talents, auras, skills) has no row. Geometry in [levels] (keshin_skill_model.toml).
-- Where a player is known (the skill board's move pickers, VictoryRoadDeluxe.board_pick) the rectangle of that player's
-- grade of the move gets a gold outline ([levels.mark]: the plain atlas' white frame on a copy's buff icon quad,
-- tinted); in the plain «Habilidades» list (no player) no rectangle has one.
-- Each rectangle is a copy of the box's card with its plate (victoryroaddeluxe_level_cell_1.._5, the border
-- victoryroaddeluxe_level_mark; Keshin/Menus/passive_box.toml, opened with keshin_passive_box.open_copy), all on the
-- cards' anchor, so they follow the card. A text node keeps its layout place and draws centred on its layout box, so
-- each line is placed by its page joint (as the totem cells); the lines use centred (`cc`) styles.
-- Event-driven: the move panel (skill_panel.lua) shows and hides it on the card fill, a tab focus, a filter and Back;
-- a move's rectangles are read once per opening, the player's grade, uses and next cost once per card fill, a
-- rectangle's item icon asked once per opening and item (the game's item icon command, once the instance has loaded, as retail asks one). No engine
-- call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.level_box = VictoryRoadDeluxe.level_box or {}
do
  local L = VictoryRoadDeluxe.level_box
  local G = @LEVELS@
  local CELLS = @CELLS@
  local CARD = @CARD@
  local C = {
    VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,               -- (layer, instance, on)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,               -- (layer, text node, string, instance)
    POS = @crc:CMND_SET_LAYER_LOCAL_POS@,                 -- (layer, x, y, z, instance)
    EFFECTS = @crc:CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_EFFECTS@, -- (move) -> { count, [i] = { level, kind, value, text, shown } }
    USES = @crc:CMND_VICTORYROADDELUXE_HISSATSU_USES@,             -- (chara, move) -> uses, grade, uses of the next grade
    ITEM_AT = @crc:CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_ITEM_AT@, -- (item, grade, uses) -> answer, new grade, items it takes
  }
  local ITEM_OK = 0   -- the level item command's answer when the item applies (levels.lua M.ITEM.ok)
  local ICON = {
    MESH = VRFW.crc32(G.icon.mesh), SLOT = VRFW.crc32(G.icon.slot), SIZE = G.icon.size, GAP = G.icon.gap,
    COUNT_GAP = G.icon.count_gap, COUNT_STYLE = VRFW.crc32(G.icon.count_style),
    PAINT = "VictoryRoadDeluxe.level_box.icon", LOAD = "VictoryRoadDeluxe.level_box.icon_request",
  }
  local PLATE = @crc:_fs_win_base01@
  local AXIS = { X = 0, Y = 1 }
  local function line_of(spec)
    return { text = VRFW.crc32(spec.text), page = VRFW.crc32(spec.page), at = spec.at, box = spec.box, line = spec.line }
  end
  local LOGO, VALUE, COUNT = line_of(G.logo_node), line_of(G.value_node), line_of(G.icon.count)
  local CELL_LAYERS = {}
  for i, name in ipairs(G.cells) do
    CELL_LAYERS[i] = VRFW.crc32(name)
  end
  local MARK = {
    LAYER = VRFW.crc32(G.mark.layer), PAGE = VRFW.crc32(G.mark.page), NODE = VRFW.crc32(G.mark.node),
    SLOT = VRFW.crc32(G.mark.slot), ATLAS_PATH = G.mark.atlas, ATLAS = VRFW.crc32(G.mark.atlas),
    SPRITE = VRFW.crc32(G.mark.sprite), BORDER = G.mark.border, TINT = VRFW.crc32(G.mark.tint), COLOUR = G.mark.colour,
  }
  -- the copy's plate top in its own px (the box card's retail plate top)
  local COPY_TOP = CARD.size[2] / 2
  -- the item icon's top (y up from the rectangle's top): inside the rectangle, its bottom `bottom` px above the edge
  local ICON_TOP = -(G.height - G.icon.bottom - ICON.SIZE)
  -- the value lines' centre (y up from the rectangle's top): the middle of the space between the logo and the icon
  local VALUE_TOP = -(G.logo_top + LOGO.line + G.line_gap)
  local VALUE_CENTRE = (VALUE_TOP + ICON_TOP + ICON.GAP) / 2

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  --- The row's state on this opening: nil = not built, else { left / width = the row's left on the anchor and its
  --- width, cell = a rectangle's width, fit = the value lines' fit, shown = rectangles shown (0 = hidden), top = the
  --- row's top on the anchor, marked = the rectangle with the outline (0 = none), icons = the item each rectangle's icon
  --- was asked for, rows = the rectangles of each move read (move -> list of { level, logo, value, item, cost }, false
  --- when it has none) }.
  L.state = nil

  -- Rectangle i's left on the anchor.
  local function left_of(state, i)
    return state.left + (i - 1) * (state.cell + G.cell_gap)
  end

  -- Puts line `line` of rectangle `layer` (`width` px wide): its layout box's horizontal centre on the rectangle's, the
  -- box's centre at `centre` (y up from the rectangle's top), by its page joint; returns the joint's place (x, y).
  local function put(layer, width, line, centre)
    local x, y = width / 2 - (line.at[1] + line.box[1] / 2), centre - (line.at[2] - line.box[2] / 2)
    menu(VRFW.commands.NODE_POSITION, layer, 0, line.page, AXIS.X, x)
    menu(VRFW.commands.NODE_POSITION, layer, 0, line.page, AXIS.Y, y)
    return x, y
  end

  -- Opens the rectangles and the outline once per opening (hidden, the row's top at the anchor; place_row moves it),
  -- each rectangle `width` / 5 less the gaps wide from `left` on the anchor, its plate and lines in place.
  local function build(left, width)
    if L.state ~= nil then
      return L.state
    end
    local B = VictoryRoadDeluxe.keshin_passive_box
    local cell = (width - (#CELL_LAYERS - 1) * G.cell_gap) / #CELL_LAYERS
    local state = { left = left, width = width, cell = cell, shown = 0, top = 0, marked = 0, icons = {}, rows = {},
      fit = { width = cell - 2 * G.pad, lines = G.value_fit.lines, ellipsis = G.value_fit.ellipsis,
        styles = G.value_fit.styles } }
    for i, layer in ipairs(CELL_LAYERS) do
      B.open_copy(layer, left_of(state, i), -COPY_TOP, { LOGO.page, VALUE.page, COUNT.page },
        { LOGO.text, VALUE.text, COUNT.text }, true)
      menu(VRFW.commands.NODE_POSITION, layer, 0, PLATE, AXIS.X, 0)
      menu(VRFW.commands.NODE_POSITION, layer, 0, PLATE, AXIS.Y, COPY_TOP)
      menu(VRFW.commands.NODE_SIZE, layer, 0, PLATE, cell, G.height)
      -- the lines are placed from the rectangle's top: the layer sits COPY_TOP under it
      local logo_x, logo_y = put(layer, cell, LOGO, COPY_TOP - (G.logo_top + LOGO.line / 2))
      put(layer, cell, VALUE, COPY_TOP + VALUE_CENTRE)
      -- the icon quad hangs on the logo's page joint: its top left (as the outline's) where the icon goes (its x per
      -- fill, with the cost beside it: requirement)
      state.logo_x = logo_x
      menu(VRFW.commands.NODE_VISIBLE, layer, ICON.MESH, true, 0)
      menu(VRFW.commands.NODE_POSITION, layer, 0, ICON.MESH, AXIS.Y, COPY_TOP + ICON_TOP - logo_y)
      menu(VRFW.commands.NODE_SIZE, layer, 0, ICON.MESH, ICON.SIZE, ICON.SIZE)
      menu(VRFW.commands.TEXT_STYLE, layer, 0, COUNT.text, ICON.COUNT_STYLE)
      menu(VRFW.commands.NODE_POSITION, layer, 0, COUNT.page, AXIS.Y,
        COPY_TOP + ICON_TOP - ICON.SIZE / 2 - (COUNT.at[2] - COUNT.box[2] / 2))
    end
    -- the outline: only its page joint and its quad, the rectangle's size and the outline's width more
    B.open_copy(MARK.LAYER, 0, MARK.BORDER, { MARK.PAGE }, {}, false)
    menu(VRFW.commands.NODE_VISIBLE, MARK.LAYER, MARK.NODE, true, 0)
    menu(VRFW.commands.NODE_POSITION, MARK.LAYER, 0, MARK.NODE, AXIS.X, 0)
    menu(VRFW.commands.NODE_POSITION, MARK.LAYER, 0, MARK.NODE, AXIS.Y, 0)
    menu(VRFW.commands.NODE_SIZE, MARK.LAYER, 0, MARK.NODE, cell + 2 * MARK.BORDER, G.height + 2 * MARK.BORDER)
    L.state = state
    return state
  end

  -- The logo of level `level` of a move of growth type `growth`: the game's evolution mark of that grade, else
  -- «Nivel n» in the totem labels' colour.
  local function logo_of(level, growth)
    if growth ~= nil and type(AppendEvoCodeToSkillName) == "function" then
      local ok, mark = pcall(AppendEvoCodeToSkillName, "", level, growth)
      if ok and type(mark) == "string" and mark ~= "" then
        return mark
      end
    end
    local label = VRFW.text_fold.fill_template(VRFW.host.text(G.label), tostring(level))
    return CELLS.label.colour.open .. label .. CELLS.label.colour.close
  end

  -- The rectangles of move `move`, lowest level first: { level, logo, value, item, cost } with the level's effects one
  -- per line, the item that gives the level and how many of it the level takes (the runtime's); nil when the move has
  -- no levels.
  local function rows_of(state, move)
    local known = state.rows[move]
    if known ~= nil then
      return known or nil
    end
    local answer = VRFW.host.command(C.EFFECTS, move)
    local by_level, levels, items, costs = {}, {}, {}, {}
    if type(answer) == "table" then
      for i = 1, tonumber(answer.count) or 0 do
        local e = answer[i]
        local level = type(e) == "table" and tonumber(e.level) or nil
        if level ~= nil then
          if tonumber(e.item) ~= nil then
            items[level], costs[level] = tonumber(e.item), tonumber(e.cost)
          end
          local text = type(e.text) == "string" and e.text or ""
          if type(e.shown) == "string" and e.shown ~= "" then
            text = text ~= "" and (text .. " " .. e.shown) or e.shown
          end
          if by_level[level] == nil then
            by_level[level] = {}
            levels[#levels + 1] = level
          end
          if text ~= "" then
            table.insert(by_level[level], text)
          end
        end
      end
    end
    table.sort(levels)
    local growth = VictoryRoadDeluxe.skill_info.get(move, VictoryRoadDeluxe.skill_info.FIELD.growth)
    growth = type(growth) == "number" and growth or nil
    local rows = {}
    for i = 1, math.min(#levels, #CELL_LAYERS) do
      local level = levels[i]
      rows[i] = { level = level, logo = logo_of(level, growth), value = table.concat(by_level[level], "\n"),
        item = items[level] or 0, cost = costs[level] }
    end
    state.rows[move] = #rows > 0 and rows or false
    return #rows > 0 and rows or nil
  end

  -- The plain atlas' frame on the outline's quad tinted [levels.mark] colour, once the atlas is in (a menu resource,
  -- Keshin/Menus/passive_box.toml): the tint after the sprite, on the shown layer.
  local function paint_mark()
    VRFW.paint.texture(MARK.ATLAS_PATH, "VictoryRoadDeluxe.level_box.mark", function()
      menu(VRFW.commands.SET_SPRITE, MARK.LAYER, MARK.ATLAS, MARK.SPRITE, MARK.SLOT, 0, 0)
      menu(VRFW.commands.MATERIAL_COLOR, MARK.LAYER, 0, MARK.TINT, MARK.COLOUR[1], MARK.COLOUR[2], MARK.COLOUR[3])
    end)
  end

  -- Puts the outline round rectangle `cell` (0 hides it).
  local function mark(state, cell)
    if state.marked == cell then
      return
    end
    menu(C.VISIBLE, MARK.LAYER, 0, cell > 0)
    if cell > 0 then
      menu(C.POS, MARK.LAYER, left_of(state, cell) - MARK.BORDER, state.top + MARK.BORDER, 0, 0)
      paint_mark()
    end
    state.marked = cell
  end

  -- Puts the row's top at `top` on the anchor (the rectangles and the border).
  local function place_row(state, top)
    if state.top == top then
      return
    end
    state.top = top
    for i, layer in ipairs(CELL_LAYERS) do
      menu(C.POS, layer, left_of(state, i), top - COPY_TOP, 0, 0)
    end
    if state.marked > 0 then
      menu(C.POS, MARK.LAYER, left_of(state, state.marked) - MARK.BORDER, top + MARK.BORDER, 0, 0)
    end
  end

  -- Shows the first `count` rectangles (0 hides the row).
  local function show(state, count)
    if state.shown == count then
      return
    end
    for i, layer in ipairs(CELL_LAYERS) do
      menu(C.VISIBLE, layer, 0, i <= count)
    end
    state.shown = count
  end

  --- Hides the row (a move without levels, another tab, an empty list, Back).
  function L.hide()
    if L.state ~= nil then
      show(L.state, 0)
      mark(L.state, 0)
    end
  end

  -- Item `item`'s own icon on rectangle `i`'s icon quad, asked once per opening and item (a sprite set on the quad
  -- again wipes the icon): the plain blank sprite first (the game paints an item icon only on a quad whose sprite is
  -- set), then, once the instance finished loading (VRFW.paint.loaded on CMND_IS_LOADING_LAYER), the game's item icon
  -- command (docs/framework/paint.md: item icons).
  local function icon(state, i, item)
    if state.icons[i] == item then
      return
    end
    state.icons[i] = item
    local layer = CELL_LAYERS[i]
    menu(VRFW.commands.NODE_VISIBLE, layer, ICON.MESH, item ~= 0, 0)
    if item == 0 then
      return
    end
    VRFW.paint.on(layer, 0, ICON.PAINT, function(l, inst)
      local atlas, sprite = VRFW.screen_art.plain("blank")
      menu(VRFW.commands.SET_SPRITE, l, atlas, sprite, ICON.SLOT, 0, inst)
      VRFW.paint.loaded(l, inst, ICON.LOAD, function(l2, inst2)
        menu(VRFW.commands.SET_ITEM_ICON, l2, inst2, ICON.MESH, ICON.SLOT, item)
      end, VRFW.commands.IS_LOADING_LAYER)
    end)
  end

  -- Puts rectangle `i`'s requirement: its item icon and, `count_gap` px right of it, how many of it the level takes
  -- (one or unknown: the icon alone), the two centred together in the rectangle.
  local function requirement(state, i, cost)
    local layer = CELL_LAYERS[i]
    local text = cost ~= nil and cost > 1 and tostring(cost) or ""
    local wide = 0
    if text ~= "" then
      wide = ICON.COUNT_GAP + (tonumber((menu(VRFW.commands.GET_MENU_TEXT_RECT_SIZE, layer, 0, COUNT.text, text))) or 0)
      menu(C.TEXT, layer, COUNT.text, text, 0)
    end
    menu(VRFW.commands.TEXT_VISIBLE, layer, COUNT.text, text ~= "", 0)
    local left = (state.cell - ICON.SIZE - wide) / 2
    menu(VRFW.commands.NODE_POSITION, layer, 0, ICON.MESH, AXIS.X, left - state.logo_x)
    menu(VRFW.commands.NODE_POSITION, layer, 0, COUNT.page, AXIS.X, left + ICON.SIZE + ICON.COUNT_GAP - COUNT.at[1])
  end

  -- Writes rectangle `i`: its logo, its improvements centred in at most [levels.value_fit] lines, its item's icon and
  -- `cost` of it.
  local function fill(state, i, row, cost)
    local B, layer = VictoryRoadDeluxe.keshin_passive_box, CELL_LAYERS[i]
    B.fit_style(layer, LOGO.text, row.logo, state.cell - 2 * G.pad, G.logo_styles)
    menu(C.TEXT, layer, LOGO.text, row.logo, 0)
    B.set_lines(layer, VALUE.text, row.value, state.fit)
    icon(state, i, row.item)
    requirement(state, i, cost)
  end

  -- The grade and the uses of move `move` of the player the screen is for (the skill board's move picker), nil
  -- without one.
  local function player_level(move)
    local pick = VictoryRoadDeluxe.board_pick
    if type(pick) ~= "table" or (tonumber(pick.slot) or 0) == 0 or pick.chara == nil or pick.chara == 0 then
      return nil
    end
    local uses, grade = VRFW.host.command(C.USES, pick.chara, move)
    if tonumber(grade) == nil then
      return nil
    end
    return tonumber(grade), tonumber(uses) or 0
  end

  -- What rectangle `row` costs the player at `grade` with `uses` uses: the runtime's cost on the level after his
  -- grade, the move's own cost (threshold to threshold) on the others and without a player.
  local function cost_for(row, grade, uses)
    if grade == nil or row.level ~= grade + 1 or (row.item or 0) == 0 then
      return row.cost
    end
    local answer, new, cost = VRFW.host.command(C.ITEM_AT, row.item, grade, uses)
    if answer ~= ITEM_OK or new ~= row.level or tonumber(cost) == nil then
      return row.cost
    end
    return tonumber(cost)
  end

  --- The rectangles move `move` shows (0: no row) in a row `width` px wide from `left` on the cards' anchor.
  function L.count(move, left, width)
    if type(move) ~= "number" or move == 0 then
      return 0
    end
    local rows = rows_of(build(left, width), move)
    return rows ~= nil and #rows or 0
  end

  --- The card shows move `move`: its level rectangles in row `row` ({ left, top, width } on the cards' anchor, layout
  --- px, y up), the player's level outlined, or no row.
  function L.focus(move, row)
    if type(move) ~= "number" or move == 0 then
      return L.hide()
    end
    local state = build(row.left, row.width)
    local top = row.top
    local rows = rows_of(state, move)
    if rows == nil then
      show(state, 0)
      return mark(state, 0)
    end
    place_row(state, top)
    local grade, uses = player_level(move)
    for i, row in ipairs(rows) do
      fill(state, i, row, cost_for(row, grade, uses))
    end
    show(state, #rows)
    local cell = 0
    for i, row in ipairs(rows) do
      if row.level == grade then
        cell = i
      end
    end
    mark(state, cell)
  end

  -- a new opening builds its layers again
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      L.state = nil
      return game_init(...)
    end
  end)
end
