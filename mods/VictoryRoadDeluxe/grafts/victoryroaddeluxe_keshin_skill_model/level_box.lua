-- ability_list_menu: the level row at the bottom of the plain move card's panel on the «Habilidades» move tabs (owner
-- 2026-12-08; low boxes since 2026-12-28, mockup F:/IEVR/Guias/boceto_pasivas_tecnica_A2.png): one box per level of the
-- focused move, lowest first, on one line: on the left the level's mark, the game's own evolution mark of that grade as
-- the move lists draw it (AppendEvoCodeToSkillName of the move's growth type; «Nivel n» for a move whose growth type has
-- none); on the right what the level takes: the own icon of the item that gives it and how many of it the level-up takes
-- (its `item` and `cost`, from the uses of the level before; [levels.icon]). Per player (owner 2026-12-13): where a
-- player is known, the level after his grade shows what the skill board would take from him, the uses his move still
-- misses (CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_ITEM_AT with his uses). What each level gives the move is the table over
-- the row (skill_table.lua); both come from one read, CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_EFFECTS
-- (Features/TechniqueRules hissatsu_levels.lua).
-- The move panel (skill_panel.lua) gives the row its place: its left, its top and its width. A move without levels
-- (talents, auras, skills) has no row. Geometry in [levels] (keshin_skill_model.toml).
-- On a move with a table the row is the table's last strip (owner 2026-12-30: «juntar lo de abajo con lo de arriba»): only
-- what each level takes, under what it gives, without the boxes, their marks nor the outline, which the table draws.
-- Where a player is known (the skill board's move pickers, VictoryRoadDeluxe.board_pick) the box of that player's grade of
-- the move gets an outline in the menus' contrast colour ([levels.mark]: the plain atlas' white frame on a copy's buff
-- icon quad, tinted); in the plain «Habilidades» list (no player) no box has one.
-- Each box is a copy of the box's card with its plate (victoryroaddeluxe_level_cell_1.._5, the border
-- victoryroaddeluxe_level_mark; Keshin/Menus/passive_box.toml, opened with keshin_passive_box.open_copy), all on the
-- cards' anchor. Event-driven: the card fill and what hides the panel. No engine call while the chunk loads.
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
    EFFECTS = @crc:CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_EFFECTS@, -- (move) -> { count, title, lines, [i] = { level, item, cost, values } }
    USES = @crc:CMND_VICTORYROADDELUXE_HISSATSU_USES@,             -- (chara, move) -> uses, grade, uses of the next grade
    ITEM_AT = @crc:CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_ITEM_AT@, -- (move, grade, uses) -> answer, new grade, item, how many
  }
  local ITEM_OK = 0   -- the level item command's answer when the item applies (levels.lua M.ITEM.ok)
  local ICON = {
    MESH = VRFW.crc32(G.icon.mesh), SLOT = VRFW.crc32(G.icon.slot), SIZE = G.icon.size,
    COUNT_GAP = G.icon.count_gap, COUNT_STYLE = VRFW.crc32(G.icon.count_style),
    PAINT = "VictoryRoadDeluxe.level_box.icon", LOAD = "VictoryRoadDeluxe.level_box.icon_request",
  }
  local PLATE = @crc:_fs_win_base01@
  local AXIS = { X = 0, Y = 1 }
  local function line_of(spec)
    return { text = VRFW.crc32(spec.text), page = VRFW.crc32(spec.page), at = spec.at, box = spec.box, line = spec.line }
  end
  local LOGO, COUNT = line_of(G.logo_node), line_of(G.icon.count)
  local CELL_LAYERS = {}
  for i, name in ipairs(G.cells) do
    CELL_LAYERS[i] = VRFW.crc32(name)
  end
  local MARK = {
    LAYER = VRFW.crc32(G.mark.layer), PAGE = VRFW.crc32(G.mark.page), NODE = VRFW.crc32(G.mark.node),
    SLOT = VRFW.crc32(G.mark.slot), ATLAS_PATH = G.mark.atlas, ATLAS = VRFW.crc32(G.mark.atlas),
    SPRITE = VRFW.crc32(G.mark.sprite), BORDER = G.mark.border, TINT = VRFW.crc32(G.mark.tint), ROLE = G.mark.role,
  }
  -- the copy's plate top in its own px (the box card's retail plate top)
  local COPY_TOP = CARD.size[2] / 2
  -- a rectangle's middle line (y up from its top): everything in it stands on it
  local MIDDLE = -G.height / 2

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  --- The row's state on this opening: nil = not built, else { left / width = the row's left on the anchor and its
  --- width, cell = a rectangle's width, shown = rectangles shown (0 = hidden), top = the
  --- row's top on the anchor, marked = the rectangle with the outline (0 = none), icons = the item each rectangle's icon
  --- was asked for, rows = the levels of each move read (rows_of; false when it has none), in_table = the row is the
  --- table's strip }.
  L.state = nil

  -- Rectangle i's left on the anchor.
  local function left_of(state, i)
    return state.left + (i - 1) * (state.cell + G.cell_gap)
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
      in_table = false }
    for i, layer in ipairs(CELL_LAYERS) do
      B.open_copy(layer, left_of(state, i), -COPY_TOP, { LOGO.page, COUNT.page }, { LOGO.text, COUNT.text }, true)
      menu(VRFW.commands.NODE_POSITION, layer, 0, PLATE, AXIS.X, 0)
      menu(VRFW.commands.NODE_POSITION, layer, 0, PLATE, AXIS.Y, COPY_TOP)
      menu(VRFW.commands.NODE_SIZE, layer, 0, PLATE, cell, G.height)
      -- everything is placed from the rectangle's top: the layer sits COPY_TOP under it; the x of the three per fill
      local logo_y = COPY_TOP + MIDDLE - (LOGO.at[2] - LOGO.box[2] / 2)
      menu(VRFW.commands.NODE_POSITION, layer, 0, LOGO.page, AXIS.Y, logo_y)
      -- the icon quad hangs on the logo's page joint: its top left where the icon goes
      menu(VRFW.commands.NODE_VISIBLE, layer, ICON.MESH, true, 0)
      menu(VRFW.commands.NODE_POSITION, layer, 0, ICON.MESH, AXIS.Y, COPY_TOP + MIDDLE + ICON.SIZE / 2 - logo_y)
      menu(VRFW.commands.NODE_SIZE, layer, 0, ICON.MESH, ICON.SIZE, ICON.SIZE)
      menu(VRFW.commands.TEXT_STYLE, layer, 0, COUNT.text, ICON.COUNT_STYLE)
      menu(VRFW.commands.NODE_POSITION, layer, 0, COUNT.page, AXIS.Y,
        COPY_TOP + MIDDLE - (COUNT.at[2] - COUNT.box[2] / 2))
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

  -- The levels of move `move`, lowest first: { level, logo, item, cost, values } each, the item that gives the level, how
  -- many of it the level takes (the runtime's) and what the level gives ({ amount, name } each); with `title` and `lines`,
  -- when its passive acts and what it does at every level. nil when the move has no levels.
  local function rows_of(state, move)
    local known = state.rows[move]
    if known ~= nil then
      return known or nil
    end
    local answer = VRFW.host.command(C.EFFECTS, move)
    local growth = VictoryRoadDeluxe.skill_info.get(move, VictoryRoadDeluxe.skill_info.FIELD.growth)
    growth = type(growth) == "number" and growth or nil
    local rows = type(answer) == "table" and { title = answer.title, lines = answer.lines } or {}
    for i = 1, math.min(type(answer) == "table" and tonumber(answer.count) or 0, #CELL_LAYERS) do
      local e = answer[i]
      rows[i] = { level = e.level, logo = logo_of(e.level, growth), item = e.item, cost = e.cost, values = e.values }
    end
    state.rows[move] = #rows > 0 and rows or false
    return #rows > 0 and rows or nil
  end

  -- The plain atlas' frame on the outline's quad tinted the menus' contrast colour ([levels.mark] role without one), once the atlas is in (a menu resource,
  -- Keshin/Menus/passive_box.toml): the tint after the sprite, on the shown layer.
  local function paint_mark()
    local r, g, b = VRFW.ui_palette.contrast()
    if r == nil then
      r, g, b = VRFW.ui_palette.rgb(MARK.ROLE)
    end
    VRFW.paint.texture(MARK.ATLAS_PATH, "VictoryRoadDeluxe.level_box.mark", function()
      menu(VRFW.commands.SET_SPRITE, MARK.LAYER, MARK.ATLAS, MARK.SPRITE, MARK.SLOT, 0, 0)
      menu(VRFW.commands.MATERIAL_COLOR, MARK.LAYER, 0, MARK.TINT, r, g, b)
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

  -- Puts rectangle `i`'s requirement at its right, or in the table's strip `strip.at` px from its left: its item icon and,
  -- `count_gap` px right of it, how many of it the level takes (one or unknown: the icon alone). Answers its left.
  local function requirement(state, i, cost, strip)
    local layer = CELL_LAYERS[i]
    local text = cost ~= nil and cost > 1 and tostring(cost) or ""
    local wide = 0
    if text ~= "" then
      wide = ICON.COUNT_GAP + (VRFW.text_fold.measure(layer, 0, COUNT.text, text) or 0)
      menu(C.TEXT, layer, COUNT.text, text, 0)
      VRFW.ui_palette.ink(layer, 0, COUNT.text, strip ~= nil and strip.role or G.text_role)
    end
    menu(VRFW.commands.TEXT_VISIBLE, layer, COUNT.text, text ~= "", 0)
    local left = strip ~= nil and strip.at or state.cell - G.pad - ICON.SIZE - wide
    menu(VRFW.commands.NODE_POSITION, layer, 0, COUNT.page, AXIS.X, left + ICON.SIZE + ICON.COUNT_GAP - COUNT.at[1])
    return left
  end

  -- Makes the row the table's strip or boxes of its own: the plates and the marks go or come back.
  local function dress(state, in_table)
    if state.in_table == in_table then
      return
    end
    state.in_table = in_table
    for _, layer in ipairs(CELL_LAYERS) do
      menu(VRFW.commands.SET_MESH_VISIBLE, layer, PLATE, not in_table, 0)
      menu(VRFW.commands.TEXT_VISIBLE, layer, LOGO.text, not in_table, 0)
    end
  end

  -- Writes rectangle `i`: its logo at its left, its item's icon and `cost` of it at its right; in the table's strip
  -- `strip` only the icon and the cost, over the table's plate.
  local function fill(state, i, row, cost, strip)
    local B, layer = VictoryRoadDeluxe.keshin_passive_box, CELL_LAYERS[i]
    local item = requirement(state, i, cost, strip)
    if strip ~= nil then
      menu(VRFW.commands.NODE_POSITION, layer, 0, LOGO.page, AXIS.X, 0)
      menu(VRFW.commands.NODE_POSITION, layer, 0, ICON.MESH, AXIS.X, item)
      VictoryRoadDeluxe.panel_draw.raise(layer, 0, VictoryRoadDeluxe.panel_draw.ABOVE.TEXT)
      return icon(state, i, row.item)
    end
    B.fit_style(layer, LOGO.text, row.logo, item - G.icon.gap - G.pad, G.logo_styles)
    menu(C.TEXT, layer, LOGO.text, row.logo, 0)
    VRFW.ui_palette.ink(layer, 0, LOGO.text, G.text_role)
    -- the logo draws centred on its layout box; the icon hangs on the logo's page joint
    local logo = VRFW.text_fold.measure(layer, 0, LOGO.text, row.logo) or 0
    local joint = G.pad + logo / 2 - (LOGO.at[1] + LOGO.box[1] / 2)
    menu(VRFW.commands.NODE_POSITION, layer, 0, LOGO.page, AXIS.X, joint)
    menu(VRFW.commands.NODE_POSITION, layer, 0, ICON.MESH, AXIS.X, item - joint)
    icon(state, i, row.item)
  end

  --- The grade and the uses of move `move` of the player the screen is for (the skill board's move picker), nil
  --- without one.
  function L.player_level(move)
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

  -- What rectangle `row` of move `move` costs the player at `grade` with `uses` uses: the runtime's cost on the level
  -- after his grade, the move's own cost (from the uses of the level before) on the others and without a player.
  local function cost_for(move, row, grade, uses)
    if grade == nil or row.level ~= grade + 1 or row.item == 0 then
      return row.cost
    end
    local answer, new, _, cost = VRFW.host.command(C.ITEM_AT, move, grade, uses)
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

  --- What the levels of move `move` give (rows_of), nil when none of them gives anything or it has none; `left(i)` = the
  --- left of level i's rectangle from the row's, `width` = its width.
  function L.given(move, left, width)
    local state = build(left, width)
    local rows = rows_of(state, move)
    for _, row in ipairs(rows or {}) do
      if #row.values > 0 then
        return rows, { left = function(i) return left_of(state, i) - state.left end, width = state.cell }
      end
    end
    return nil
  end

  --- The index in `rows` (L.given) of the player's level of move `move`, 0 without a player or before its first level.
  function L.player_column(move, rows)
    local grade = L.player_level(move)
    for i, row in ipairs(rows) do
      if row.level == grade then
        return i
      end
    end
    return 0
  end

  --- The card shows move `move`: its level rectangles in row `row` ({ left, top, width, strip } on the cards' anchor, layout
  --- px, y up), the player's level outlined, or no row. `strip` = the row is the strip of the table drawn over it
  --- (skill_table.lua strip: { at = the costs' left from their column's, role = their ink }; nil: boxes of its own).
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
    dress(state, row.strip ~= nil)
    place_row(state, top)
    local grade, uses = L.player_level(move)
    for i, level in ipairs(rows) do
      fill(state, i, level, cost_for(move, level, grade, uses), row.strip)
    end
    show(state, #rows)
    mark(state, row.strip == nil and L.player_column(move, rows) or 0)
  end

  -- a new opening builds its layers again
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      L.state = nil
      return game_init(...)
    end
  end)
end
