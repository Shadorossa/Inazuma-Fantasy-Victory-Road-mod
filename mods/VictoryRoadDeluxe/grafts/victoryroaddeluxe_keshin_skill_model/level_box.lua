-- ability_list_menu: the level row under the plain move card on the «Habilidades» move tabs (owner 2026-12-07: «5
-- slots abajo que sean Nivel 1 y texto abajo…»; then the approved mockup: one row of 5 equal rectangles under the card,
-- the card at its normal size and place). One rectangle per level of the focused move, lowest first: on top the level's
-- logo, the game's own evolution mark of that grade as the move lists draw it (AppendEvoCodeToSkillName of the move's
-- growth type; «Nivel n» for a move whose growth type has none), centred under it what that level gives the move, read
-- from CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_EFFECTS (Features/TechniqueRules hissatsu_levels.lua: the recast growth of
-- each grade and the evolution cut-in from its grade on), and at the bottom the own icon of the item that gives that
-- level (owner 2026-12-07: the last grade's item, «Cuaderno de evolución definitiva», on the last grade, the raise item
-- «Mejora de supertécnica» on the others; CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_ITEMS, [levels.icon]). The row runs
-- from [levels] left_gap px right of the narrow list ([layout]) to the card's right edge, its top where the move
-- panel puts it (skill_panel.lua: under the card, its picture and its passive band). A move without levels (talents,
-- auras, skills) has no row. Geometry in [levels] (keshin_skill_model.toml).
-- Where a player is known (the skill board's move pickers, VictoryRoadDeluxe.board_pick) the rectangle of that player's
-- grade of the move gets a border ([levels.mark]: the plain atlas' white frame on a copy's buff icon quad); in the plain
-- «Habilidades» list (no player) no rectangle has one.
-- Each rectangle is a copy of the box's card with its plate (victoryroaddeluxe_level_cell_1.._5, the border
-- victoryroaddeluxe_level_mark; Keshin/Menus/passive_box.toml, opened with keshin_passive_box.open_copy), all on the
-- cards' anchor, so they follow the card. A text node keeps its layout place and draws centred on its layout box, so
-- each line is placed by its page joint (as the totem cells); the lines use centred (`cc`) styles.
-- Event-driven: the move panel (skill_panel.lua) shows and hides it on the card fill, a tab focus, a filter and Back;
-- a move's rectangles are read once per opening, the player's grade once per card fill, a rectangle's item icon asked
-- once per opening and item (the game's item icon command, once the instance has loaded, as retail asks one). No engine
-- call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.level_box = VictoryRoadDeluxe.level_box or {}
do
  local L = VictoryRoadDeluxe.level_box
  local G = @LEVELS@
  local CELLS = @CELLS@
  local CARD = @CARD@
  local LAYOUT = @LAYOUT@
  local C = {
    VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,               -- (layer, instance, on)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,               -- (layer, text node, string, instance)
    POS = @crc:CMND_SET_LAYER_LOCAL_POS@,                 -- (layer, x, y, z, instance)
    EFFECTS = @crc:CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_EFFECTS@, -- (move) -> { count, [i] = { level, kind, value, text, shown } }
    ITEMS = @crc:CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_ITEMS@,     -- () -> raise item, last grade item, last grade by use, ...
    USES = @crc:CMND_VICTORYROADDELUXE_HISSATSU_USES@,             -- (chara, move) -> uses, grade, uses of the next grade
    MOVE_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@,                  -- (move, field) -> known, value
  }
  local MOVE_INFO_GROWTH = 16                             -- CMND_GET_SOCCER_SKILL_INFO field: the move's growth type
  local ICON = {
    MESH = VRFW.crc32(G.icon.mesh), SLOT = VRFW.crc32(G.icon.slot), SIZE = G.icon.size, GAP = G.icon.gap,
    PAINT = "VictoryRoadDeluxe.level_box.icon", LOAD = "VictoryRoadDeluxe.level_box.icon_request",
  }
  local PLATE = @crc:_fs_win_base01@
  local AXIS = { X = 0, Y = 1 }
  local function line_of(spec)
    return { text = VRFW.crc32(spec.text), page = VRFW.crc32(spec.page), at = spec.at, box = spec.box, line = spec.line }
  end
  local LOGO, VALUE = line_of(G.logo_node), line_of(G.value_node)
  local CELL_LAYERS = {}
  for i, name in ipairs(G.cells) do
    CELL_LAYERS[i] = VRFW.crc32(name)
  end
  local MARK = {
    LAYER = VRFW.crc32(G.mark.layer), PAGE = VRFW.crc32(G.mark.page), NODE = VRFW.crc32(G.mark.node),
    SLOT = VRFW.crc32(G.mark.slot), ATLAS_PATH = G.mark.atlas, ATLAS = VRFW.crc32(G.mark.atlas),
    SPRITE = VRFW.crc32(G.mark.sprite), BORDER = G.mark.border,
  }
  -- the row's left on the anchor (layout px, y up; the anchor is the card's centre, [card] centre in screen px):
  -- left_gap px right of the narrow list's right edge
  local ROW_LEFT = LAYOUT.anchor[1] + LAYOUT.right * LAYOUT.scale + G.left_gap - CARD.centre[1]
  -- a rectangle's width: the row (to the plain card's right edge) less the gaps, over the rectangles
  local WIDTH = (CARD.plain.size[1] / 2 - ROW_LEFT - (#CELL_LAYERS - 1) * G.cell_gap) / #CELL_LAYERS
  -- the copy's plate top in its own px (the box card's retail plate top)
  local COPY_TOP = CARD.size[2] / 2
  -- the item icon's top (y up from the rectangle's top): its centre on the rectangle's bottom edge, half out
  local ICON_TOP = -(G.height - ICON.SIZE / 2)
  -- the value lines' centre (y up from the rectangle's top): the middle of the space between the logo and the icon
  local VALUE_TOP = -(G.logo_top + LOGO.line + G.line_gap)
  local VALUE_CENTRE = (VALUE_TOP + ICON_TOP + ICON.GAP) / 2
  local VALUE_FIT = { width = WIDTH - 2 * G.pad, lines = G.value_fit.lines, ellipsis = G.value_fit.ellipsis,
    styles = G.value_fit.styles }

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  --- The row's state on this opening: nil = not built, else { shown = rectangles shown (0 = hidden), top = the row's
  --- top on the anchor, marked = the rectangle with the border (0 = none), raise / last_item = the raise and last grade items, last_grade = the last
  --- grade, icons = the item each rectangle's icon was asked for, rows = the rectangles of each move read (move -> list
  --- of { level, logo, value, item }, false when it has none) }.
  L.state = nil

  -- Rectangle i's left on the anchor.
  local function left_of(i)
    return ROW_LEFT + (i - 1) * (WIDTH + G.cell_gap)
  end

  -- Puts line `line` of rectangle `layer`: its layout box's horizontal centre on the rectangle's, the box's centre at
  -- `centre` (y up from the rectangle's top), by its page joint; returns the joint's place (x, y).
  local function put(layer, line, centre)
    local x, y = WIDTH / 2 - (line.at[1] + line.box[1] / 2), centre - (line.at[2] - line.box[2] / 2)
    menu(VRFW.commands.NODE_POSITION, layer, 0, line.page, AXIS.X, x)
    menu(VRFW.commands.NODE_POSITION, layer, 0, line.page, AXIS.Y, y)
    return x, y
  end

  -- Opens the rectangles and the border once per opening (hidden, the row's top at the anchor; place_row moves it),
  -- each rectangle's plate and lines in place.
  local function build()
    if L.state ~= nil then
      return L.state
    end
    local B = VictoryRoadDeluxe.keshin_passive_box
    for i, layer in ipairs(CELL_LAYERS) do
      B.open_copy(layer, left_of(i), -COPY_TOP, { LOGO.page, VALUE.page }, { LOGO.text, VALUE.text }, true)
      menu(VRFW.commands.NODE_POSITION, layer, 0, PLATE, AXIS.X, 0)
      menu(VRFW.commands.NODE_POSITION, layer, 0, PLATE, AXIS.Y, COPY_TOP)
      menu(VRFW.commands.NODE_SIZE, layer, 0, PLATE, WIDTH, G.height)
      -- the lines are placed from the rectangle's top: the layer sits COPY_TOP under it
      local logo_x, logo_y = put(layer, LOGO, COPY_TOP - (G.logo_top + LOGO.line / 2))
      put(layer, VALUE, COPY_TOP + VALUE_CENTRE)
      -- the icon quad hangs on the logo's page joint: its top left (as the border's) where the icon goes, centred
      menu(VRFW.commands.NODE_VISIBLE, layer, ICON.MESH, true, 0)
      menu(VRFW.commands.NODE_POSITION, layer, 0, ICON.MESH, AXIS.X, (WIDTH - ICON.SIZE) / 2 - logo_x)
      menu(VRFW.commands.NODE_POSITION, layer, 0, ICON.MESH, AXIS.Y, COPY_TOP + ICON_TOP - logo_y)
      menu(VRFW.commands.NODE_SIZE, layer, 0, ICON.MESH, ICON.SIZE, ICON.SIZE)
    end
    -- the border: only its page joint and its quad, the rectangle's size and the border's width more
    B.open_copy(MARK.LAYER, 0, MARK.BORDER, { MARK.PAGE }, {}, false)
    menu(VRFW.commands.NODE_VISIBLE, MARK.LAYER, MARK.NODE, true, 0)
    menu(VRFW.commands.NODE_POSITION, MARK.LAYER, 0, MARK.NODE, AXIS.X, 0)
    menu(VRFW.commands.NODE_POSITION, MARK.LAYER, 0, MARK.NODE, AXIS.Y, 0)
    menu(VRFW.commands.NODE_SIZE, MARK.LAYER, 0, MARK.NODE, WIDTH + 2 * MARK.BORDER, G.height + 2 * MARK.BORDER)
    local raise, last_item, _, last_grade = VRFW.host.command(C.ITEMS)
    L.state = { shown = 0, top = 0, marked = 0, raise = tonumber(raise) or 0, last_item = tonumber(last_item) or 0,
      last_grade = tonumber(last_grade), icons = {}, rows = {} }
    return L.state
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

  -- The rectangles of move `move`, lowest level first: { level, logo, value, item } with the level's effects one per
  -- line and the item that gives the level (the last grade item on the last grade, else the raise item); nil when the
  -- move has no levels.
  local function rows_of(state, move)
    local known = state.rows[move]
    if known ~= nil then
      return known or nil
    end
    local answer = VRFW.host.command(C.EFFECTS, move)
    local by_level, levels = {}, {}
    if type(answer) == "table" then
      for i = 1, tonumber(answer.count) or 0 do
        local e = answer[i]
        local level = type(e) == "table" and tonumber(e.level) or nil
        if level ~= nil then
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
    local has, growth = VRFW.host.command(C.MOVE_INFO, move, MOVE_INFO_GROWTH)
    growth = has == true and type(growth) == "number" and growth or nil
    local rows = {}
    for i = 1, math.min(#levels, #CELL_LAYERS) do
      local level = levels[i]
      local item = level == state.last_grade and state.last_item or state.raise
      rows[i] = { level = level, logo = logo_of(level, growth), value = table.concat(by_level[level], "\n"),
        item = item }
    end
    state.rows[move] = #rows > 0 and rows or false
    return #rows > 0 and rows or nil
  end

  -- The plain atlas' frame on the border's quad, once the atlas is in (a menu resource, Keshin/Menus/passive_box.toml).
  local function paint_mark()
    VRFW.paint.texture(MARK.ATLAS_PATH, "VictoryRoadDeluxe.level_box.mark", function()
      menu(VRFW.commands.SET_SPRITE, MARK.LAYER, MARK.ATLAS, MARK.SPRITE, MARK.SLOT, 0, 0)
    end)
  end

  -- Puts the border round rectangle `cell` (0 hides it).
  local function mark(state, cell)
    if state.marked == cell then
      return
    end
    if cell > 0 then
      menu(C.POS, MARK.LAYER, left_of(cell) - MARK.BORDER, state.top + MARK.BORDER, 0, 0)
      paint_mark()
    end
    menu(C.VISIBLE, MARK.LAYER, 0, cell > 0)
    state.marked = cell
  end

  -- Puts the row's top at `top` on the anchor (the rectangles and the border).
  local function place_row(state, top)
    if state.top == top then
      return
    end
    state.top = top
    for i, layer in ipairs(CELL_LAYERS) do
      menu(C.POS, layer, left_of(i), top - COPY_TOP, 0, 0)
    end
    if state.marked > 0 then
      menu(C.POS, MARK.LAYER, left_of(state.marked) - MARK.BORDER, top + MARK.BORDER, 0, 0)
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

  -- Writes rectangle `i`: its logo, its improvements centred in at most [levels.value_fit] lines, its item's icon.
  local function fill(state, i, row)
    local B, layer = VictoryRoadDeluxe.keshin_passive_box, CELL_LAYERS[i]
    B.fit_style(layer, LOGO.text, row.logo, WIDTH - 2 * G.pad, G.logo_styles)
    menu(C.TEXT, layer, LOGO.text, row.logo, 0)
    B.set_lines(layer, VALUE.text, row.value, VALUE_FIT)
    icon(state, i, row.item)
  end

  -- The grade of move `move` of the player the screen is for (the skill board's move picker), nil without one.
  local function player_grade(move)
    local pick = VictoryRoadDeluxe.board_pick
    if type(pick) ~= "table" or (tonumber(pick.slot) or 0) == 0 or pick.chara == nil or pick.chara == 0 then
      return nil
    end
    local _, grade = VRFW.host.command(C.USES, pick.chara, move)
    return tonumber(grade)
  end

  --- The rectangles move `move` shows (0: no row).
  function L.count(move)
    if type(move) ~= "number" or move == 0 then
      return 0
    end
    local rows = rows_of(build(), move)
    return rows ~= nil and #rows or 0
  end

  --- The card shows move `move`: its level rectangles, their top at `top` on the cards' anchor (layout px, y up), the
  --- player's level bordered, or no row.
  function L.focus(move, top)
    if type(move) ~= "number" or move == 0 then
      return L.hide()
    end
    local state = build()
    local rows = rows_of(state, move)
    if rows == nil then
      show(state, 0)
      return mark(state, 0)
    end
    place_row(state, top)
    for i, row in ipairs(rows) do
      fill(state, i, row)
    end
    show(state, #rows)
    local grade, cell = player_grade(move), 0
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
