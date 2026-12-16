-- ability_list_menu: the cells of the totem box on the «Habilidades» Totems tab (owner 2026-12-06: «deben ser 2 filas y
-- cada fila 3 columnas que no se solapen ni salgan del espacio», no slot numbers, ∞ for «mientras dure»; then line 1
-- the reel's label in purple, line 2 what it gives, smaller and white; 2026-12-07: «el nivel x ponlo un poco más
-- pequeño, solo esa parte del texto»: the label's level part «Nv.2» is its own text node in a smaller style).
-- Each of the 6 reel slots is a layer of its own ([passive.cells] layers, Keshin/Menus/passive_box.toml): a copy of the
-- box's card without plate (B.open_copy) showing two text nodes. The layer's position is its cell's top left in the
-- grid under the box's title (the box hangs [passive] gap px under the card, [card] size). A text node keeps its layout
-- place and the engine draws its text centred on its LAYOUT box (NODE_SIZE does not move that centre: train 32 owner
-- shots, the value line drew 13 px under the label and the rows ~60 px low), so each line is placed by its page joint:
-- the layout box's centre on the line's centre in the cell, the box's left where the line starts. A text is set in the
-- first style whose width fits the cell (B.fit_style) and centred on the cell by its measured width (owner 2026-12-06:
-- «Intenta centrar todo a sus boxes en la ruleta de tótem»); the two lines are a block centred on the cell's height. A
-- miss («¡Fallo!») is one line on the label node, centred the same way, so it shares the block's centre.
-- The game's text markup has no size tag (only colour, gaiji and ruby), so the level part of the label («Nv.2») is a
-- third text node right of the name, in a smaller style ([passive.cells.level]: one style per label style, the mod's
-- own font styles of Keshin/Menus/Fonts), on the label line's centre; name, gap and level are measured as one line.
-- Built once per opening with the box; filled on the card fill of a totem (passive_box.lua). No engine call while the
-- chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.totem_cells = VictoryRoadDeluxe.totem_cells or {}
do
  local T = VictoryRoadDeluxe.totem_cells
  local G = @CELLS@
  local PASSIVE = @PASSIVE@
  local CARD = @CARD@
  local C = {
    VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,               -- (layer, instance, on)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,               -- (layer, text node, string, instance)
    GET_POS = @crc:CMND_GET_LAYER_LOCAL_POS@,             -- (layer, instance) -> x, y, z
    POS = @crc:CMND_SET_LAYER_LOCAL_POS@,                 -- (layer, x, y, z, instance)
  }
  local AXIS = { X = 0, Y = 1 }
  -- a line of the cell: its text node, its page joint and the text's top left there ([passive.cells] label / value)
  local function line_of(spec)
    return { text = VRFW.crc32(spec.text), page = VRFW.crc32(spec.page), at = spec.at, box = spec.box, line = spec.line,
      styles = spec.styles, colour = spec.colour, gap = spec.gap }
  end
  local LABEL, VALUE, LEVEL = line_of(G.label), line_of(G.value), line_of(G.level)
  local LAYERS = {}
  for i, name in ipairs(G.layers) do
    LAYERS[i] = VRFW.crc32(name)
  end
  -- the width of a cell: the grid's width less the gaps, over the columns
  local WIDTH = (G.grid[3] - (G.columns - 1) * G.gap) / G.columns
  -- the height of a cell: the label line, the gap, the value line
  local HEIGHT = LABEL.line + G.line_gap + VALUE.line
  -- TEMP diagnostics (owner's next log, 2026-12-06): one line per distinct message, at most LOG_LINES a session.
  local LOG_LINES = 40
  local logs, logger, said = 0, nil, {}

  local function log(...)
    local parts = table.pack(...)
    for i = 1, parts.n do
      parts[i] = tostring(parts[i])
    end
    local line = table.concat(parts, " ", 1, parts.n)
    if logs >= LOG_LINES or said[line] then
      return
    end
    said[line] = true
    logs = logs + 1
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe totem_cells")
    logger(...)
  end

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  --- The cells' state on this opening: nil = not built, else { shown = the cells show, logged = their places logged }.
  T.state = nil

  -- Cell i's layer position on the cards' anchor: the box's place under the card plus the cell's top left in the grid
  -- (row (i - 1) / columns, column (i - 1) % columns).
  local function place_of(i)
    local row, column = math.floor((i - 1) / G.columns), (i - 1) % G.columns
    local x = G.grid[1] + column * (WIDTH + G.gap)
    local y = G.grid[2] - row * (HEIGHT + G.row_gap)
    return x, -(CARD.size[2] + PASSIVE.gap) + y + VictoryRoadDeluxe.keshin_passive_box.dy
  end

  -- Puts line `line`'s text in its cell (y up from the cell's top left): its layout box's left at `left`, the box's
  -- centre at `centre`, by its page joint (the text node keeps its layout place and box).
  local function put(layer, line, left, centre)
    menu(VRFW.commands.NODE_POSITION, layer, 0, line.page, AXIS.X, left - line.at[1])
    menu(VRFW.commands.NODE_POSITION, layer, 0, line.page, AXIS.Y, centre - (line.at[2] - line.box[2] / 2))
  end

  -- Opens the cells once per opening, each at its grid cell's top left, its value line under its label line.
  local function build()
    if T.state ~= nil then
      return T.state
    end
    for i, layer in ipairs(LAYERS) do
      local x, y = place_of(i)
      VictoryRoadDeluxe.keshin_passive_box.open_copy(layer, x, y, { LABEL.page, VALUE.page, LEVEL.page },
        { LABEL.text, VALUE.text, LEVEL.text }, false)
    end
    T.state = { shown = false, logged = false }
    return T.state
  end

  -- The left of a line `wide` px wide centred on the cell's width (left-aligned style, measured width).
  local function centred(wide)
    return math.max(0, (WIDTH - (tonumber(wide) or 0)) / 2)
  end

  -- The label in its game font colour ([passive.cells] label colour: the opening and closing tags).
  local function coloured(text)
    return LABEL.colour.open .. text .. LABEL.colour.close
  end

  -- The px text `text` takes on text node `node` of `layer` in style `style` (VRFW.text_fold.measure).
  local function measure(layer, node, style, text)
    menu(VRFW.commands.TEXT_STYLE, layer, 0, node, VRFW.crc32(style))
    return VRFW.text_fold.measure(layer, 0, node, text) or 0
  end

  -- Sets the label line's name and level styles: the first pair (label style i, level style i) in which name, gap and
  -- level fit the cell, else the last; answers the label style, the whole line's width and the px from the name's
  -- left to the level's left.
  local function fit_label(layer, name, level)
    local style, name_wide, level_wide
    for i, candidate in ipairs(LABEL.styles) do
      style = candidate
      name_wide = measure(layer, LABEL.text, candidate, name)
      level_wide = level == "" and 0 or measure(layer, LEVEL.text, LEVEL.styles[i], level)
      if name_wide + (level == "" and 0 or LEVEL.gap + level_wide) <= WIDTH then
        break
      end
    end
    local wide = name_wide + (level == "" and 0 or LEVEL.gap + level_wide)
    return style, wide, name_wide + LEVEL.gap
  end

  -- Fills cell layer `layer` with slot `slot` ({ label, level, terms }): the label with its smaller level and what it
  -- gives, or a miss on one line.
  local function fill(layer, slot)
    local fit = VictoryRoadDeluxe.keshin_passive_box.fit_style
    local miss = slot.terms == nil or slot.terms == ""
    local label_style, label_wide
    if miss then
      -- one line in the middle of the cell, centred by its width; the value node emptied and hidden
      label_style, label_wide = fit(layer, LABEL.text, slot.label, WIDTH, G.miss)
      put(layer, LABEL, centred(label_wide), -HEIGHT / 2)
      menu(C.TEXT, layer, LABEL.text, slot.label, 0)
      VRFW.ui_palette.ink(layer, 0, LABEL.text, G.text_role)
      menu(C.TEXT, layer, VALUE.text, "", 0)
    else
      local level_left
      label_style, label_wide, level_left = fit_label(layer, slot.label, slot.level)
      -- the block (label, gap, value) is the cell's height: its centre is the cell's centre, as a miss's; the level
      -- sits right of the name on the label line's centre
      local left = centred(label_wide)
      put(layer, LABEL, left, -LABEL.line / 2)
      put(layer, LEVEL, left + level_left, -LABEL.line / 2)
      menu(C.TEXT, layer, LABEL.text, coloured(slot.label), 0)
      menu(C.TEXT, layer, LEVEL.text, coloured(slot.level), 0)
      local value_style, value_wide = fit(layer, VALUE.text, slot.terms, WIDTH, VALUE.styles)
      put(layer, VALUE, centred(value_wide), -(LABEL.line + G.line_gap + VALUE.line / 2))
      menu(C.TEXT, layer, VALUE.text, slot.terms, 0)
      VRFW.ui_palette.ink(layer, 0, LABEL.text, nil)
      VRFW.ui_palette.ink(layer, 0, VALUE.text, G.text_role)
      log("value", slot.terms, value_style, value_wide, "of", WIDTH)
    end
    menu(VRFW.commands.TEXT_VISIBLE, layer, VALUE.text, not miss, 0)
    menu(VRFW.commands.TEXT_VISIBLE, layer, LEVEL.text, not miss and slot.level ~= "", 0)
    log("label", slot.label, slot.level, miss and "miss" or "line", label_style, label_wide, "of", WIDTH, "x", HEIGHT)
  end

  -- TEMP: each cell's layer position as the engine reads it back, once per opening.
  local function log_places(state)
    if state.logged then
      return
    end
    state.logged = true
    for i, layer in ipairs(LAYERS) do
      local x, y = menu(C.GET_POS, layer, 0)
      local want_x, want_y = place_of(i)
      log("cell", i, "at", tostring(x), tostring(y), "want", want_x, want_y)
    end
  end

  --- Shows the cells with the reel slots `cells` (slot 1 first; a cell without a slot hides).
  function T.show(cells)
    local state = build()
    for i, layer in ipairs(LAYERS) do
      local slot = cells[i]
      if slot ~= nil then
        fill(layer, slot)
      end
      menu(C.VISIBLE, layer, 0, slot ~= nil)
    end
    state.shown = true
    log_places(state)
  end

  --- Puts the cells at their places again (the box moved: keshin_passive_box.shift).
  function T.place()
    if T.state == nil then
      return
    end
    for i, layer in ipairs(LAYERS) do
      local x, y = place_of(i)
      menu(C.POS, layer, x, y, 0, 0)
    end
  end

  --- Hides the cells (another kind of box, no box, Back).
  function T.hide()
    local state = T.state
    if state == nil or not state.shown then
      return
    end
    state.shown = false
    for _, layer in ipairs(LAYERS) do
      menu(C.VISIBLE, layer, 0, false)
    end
  end

  -- a new opening builds its layers again: the cells are built again
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      T.state = nil
      return game_init(...)
    end
  end)
end
