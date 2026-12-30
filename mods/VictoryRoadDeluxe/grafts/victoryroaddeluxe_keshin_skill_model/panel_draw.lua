-- ability_list_menu: what the panels of the screen draw themselves on: a pool of plain quads and one of text lines
-- (Keshin/Menus/aura_users.toml), [draw]. One panel draws at a time, its `owner`: an awakening's panels
-- (awakening_panel.lua) or a move's table (skill_table.lua). Every text is measured and made smaller until it fits.
-- Colours: the VRFW UI palette. Event-driven: a panel draws when its content changes, never per frame. No engine call
-- while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.panel_draw = VictoryRoadDeluxe.panel_draw or {}
do
  local D = VictoryRoadDeluxe.panel_draw
  local G = @DRAW@
  local TEXT = @crc:CMND_SET_MENU_TEXT_STRING@            -- (layer, text node, string, instance)
  local QUADS, TEXTS = VRFW.crc32(G.quads.layer), VRFW.crc32(G.texts.layer)
  -- the last text instance is never drawn: every text is measured on it
  local PROBE = G.texts.count - 1
  local PAINT, BASE = "VictoryRoadDeluxe.panel_draw", "VictoryRoadDeluxe.panel_draw base"
  --- The draw order over the plate the owner draws on.
  D.ABOVE = { QUAD = 1, FACE = 2, TEXT = 3 }
  local logger

  local function log(...)
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe panel_draw")
    logger(...)
  end

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  --- Who draws now: nil = nobody, else { owner, base = the layer whose plate is under it, draw, left = the px every x
  --- counts from }.
  D.now = nil

  -- the text lines are set up on this opening
  local ready = false
  -- the instances drawn so far in this draw, and in the last one
  local used, drawn = { quad = 0, text = 0 }, { quad = 0, text = 0 }

  --- The draw priority `above` steps over the owner's plate, nil where the game keeps none.
  function D.priority(above)
    local base = D.now ~= nil and tonumber((menu(VRFW.commands.GET_DRAW_PRIORITY, D.now.base, 0))) or 0
    return base > 0 and base + above or nil
  end

  --- Puts instance `inst` of `layer` `above` steps over the owner's plate.
  function D.raise(layer, inst, above)
    local priority = D.priority(above)
    if priority ~= nil then
      menu(VRFW.commands.SET_DRAW_PRIORITY, layer, inst, priority, true)
    end
  end

  --- The next plain rectangle: palette role or colour `ink`, its top left at x, y (px of a 1920 x 1080 screen, y down).
  --- No two overlap: one layer's instances have no order of their own.
  function D.quad(ink, x, y, w, h)
    local i = used.quad
    if i >= G.quads.count then
      log("no quad left")
      return
    end
    used.quad = i + 1
    local K = VRFW.screen_kit
    local tex, sprite = VRFW.screen_art.plain("square")
    local r, g, b
    if type(ink) == "table" then
      r, g, b = ink[1], ink[2], ink[3]
    else
      r, g, b = VRFW.ui_palette.rgb(ink)
    end
    local cx, cy = D.now.left + x + w / 2, y + h / 2
    VRFW.paint.on(QUADS, i, PAINT, function(layer, inst)
      menu(K.C.SPRITE, layer, tex, sprite, K.QUAD_SLOT, 0, inst)
      menu(K.C.SCALE, layer, w / K.QUAD_SIDE, h / K.QUAD_SIDE, 1, inst)
      K.tint(layer, inst, r, g, b)
      menu(K.C.POS, layer, cx, -cy, 0, inst)
      D.raise(layer, inst, D.ABOVE.QUAD)
    end)
    VRFW.paint.show(QUADS, i, true)
  end

  --- The menus' contrast colour as an ink, palette role `role` when the player set none.
  function D.contrast(role)
    local r, g, b = VRFW.ui_palette.contrast()
    return r ~= nil and { r, g, b } or role
  end

  --- The width of `text` drawn `px` px high.
  function D.width_of(text, px)
    local node = VRFW.crc32(VRFW.screen_kit.TEXT_LINE.TEXT_ON)
    return (VRFW.text_fold.measure(TEXTS, PROBE, node, text) or 0) * px / G.texts.px
  end

  -- `text` `size` px high broken into at most `most` lines of `room` px (nil: as many as it takes).
  local function rows_of(text, size, room, most, ellipsis)
    local function width(piece)
      return D.width_of(piece, size)
    end
    return VRFW.text_fold.measured_lines(text, room, { width = width, most = most, box = G.texts.box * size / G.texts.px,
      space = math.max(1, width("x x") - width("xx")), ellipsis = ellipsis })
  end

  -- True when a word of `text` that breaks nowhere (no Japanese or Chinese character) is wider than `room`.
  local function word_too_long(text, size, room)
    for word in text:gmatch("%S+") do
      local wide = false
      for _, atom in ipairs(VRFW.text_fold.atoms(word)) do
        wide = wide or atom.wide
      end
      if not wide and D.width_of(word, size) > room then
        return true
      end
    end
    return false
  end

  --- `text` in at most `most` lines of `room` px: at `px` px high, else at the smaller sizes of [draw.texts] `shrink`; at
  --- the last one its last line is cut. Answers the lines (VRFW.text_fold.measured_lines) and their size.
  function D.fit(text, px, room, most)
    for k, share in ipairs(G.texts.shrink) do
      local size, last = px * share, k == #G.texts.shrink
      local rows = rows_of(text, size, room, most, last and G.texts.ellipsis or nil)
      local fits = not word_too_long(text, size, room)
      for _, row in ipairs(rows) do
        fits = fits and row.w <= room
      end
      if fits or last then
        return rows, size
      end
    end
    return {}, px
  end

  --- The blocks `list` ({ text, px, room } each) drawn one under another in `height` px, never cut: all of them at the
  --- largest share of their size, from 1 down in steps of [draw.texts] `whole_step`, where no word is broken and the
  --- lines are not taller; under `whole_least` the size stays and the words break. Answers { lines, size } for each, and
  --- how tall they are.
  function D.whole(list, height)
    local share = 1
    while true do
      local out, tall, fits = {}, 0, true
      for i, one in ipairs(list) do
        local size = one.px * share
        local lines = rows_of(one.text, size, one.room)
        out[i] = { lines = lines, size = size }
        tall = tall + #lines * size * G.texts.line
        fits = fits and not word_too_long(one.text, size, one.room)
      end
      if (fits and tall <= height) or share <= G.texts.whole_least then
        return out, tall
      end
      share = share - G.texts.whole_step
    end
  end

  -- The next text instance: `text`, its left edge at x and its middle at y.
  local function run(text, x, y, px, role)
    local i = used.text
    if i >= PROBE then
      log("no text line left for", text)
      return
    end
    used.text = i + 1
    local scale = px / G.texts.px
    local left = D.now.left + x - G.texts.node_x * scale
    VRFW.paint.on(TEXTS, i, PAINT, function(layer, inst)
      local node = VRFW.crc32(VRFW.screen_kit.TEXT_LINE.TEXT_ON)
      menu(TEXT, layer, node, text, inst)
      VRFW.ui_palette.ink(layer, inst, node, role)
      menu(VRFW.screen_kit.C.SCALE, layer, scale, scale, 1, inst)
      menu(VRFW.screen_kit.C.POS, layer, left, -y, 0, inst)
      D.raise(layer, inst, D.ABOVE.TEXT)
    end)
    VRFW.paint.show(TEXTS, i, true)
  end

  --- A line of D.fit or D.whole `px` px high in palette role `role`, its middle at y and its left edge (`align` 0), centre
  --- (0.5) or right edge (1) at x. The game squeezes a text wider than its node's box, so each run is a text of its own.
  function D.line(line, x, y, px, align, role)
    local space = math.max(1, D.width_of("x x", px) - D.width_of("xx", px))
    x = x - line.w * align
    for _, piece in ipairs(line.runs) do
      x = x + (piece.space and space or 0)
      run(piece.text, x, y, px, role)
      x = x + piece.w
    end
  end

  --- `text` on one line, as wide as it is (D.line).
  function D.text(text, x, y, px, align, role)
    local wide = D.width_of(text, px)
    D.line({ w = wide, runs = { { text = text, w = wide, space = false } } }, x, y, px, align, role)
  end

  --- `text` fitted (D.fit) in `room` px and at most `most` lines, the block's middle at y.
  function D.block(text, x, y, px, align, role, room, most)
    local lines, size = D.fit(text, px, room, most)
    local pitch = size * G.texts.line
    for i, line in ipairs(lines) do
      D.line(line, x, y + (i - (#lines + 1) / 2) * pitch, size, align, role)
    end
  end

  --- What D.whole answered for one block, its top at y; answers where it ends.
  function D.lines(block, x, y, align, role)
    local pitch = block.size * G.texts.line
    for i, line in ipairs(block.lines) do
      D.line(line, x, y + (i - 0.5) * pitch, block.size, align, role)
    end
    return y + #block.lines * pitch
  end

  -- Hides what the last draw had and this one has not.
  local function finish()
    for i = used.quad, drawn.quad - 1 do
      VRFW.paint.show(QUADS, i, false)
    end
    for i = used.text, drawn.text - 1 do
      VRFW.paint.show(TEXTS, i, false)
    end
    drawn = used
  end

  -- Readies the text lines, once per opening.
  local function build()
    if ready then
      return
    end
    ready = true
    local T = VRFW.screen_kit.TEXT_LINE
    for i = 0, PROBE do
      VRFW.paint.on(TEXTS, i, BASE, function(layer, inst)
        for _, mesh in ipairs(T.ROW_MESHES) do
          menu(VRFW.commands.SET_MESH_VISIBLE, layer, VRFW.crc32(mesh), false, inst)
        end
        menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, VRFW.crc32(T.TEXT_ON), true, inst)
        menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, VRFW.crc32(T.TEXT_OFF), false, inst)
        menu(VRFW.commands.TEXT_STYLE, layer, inst, VRFW.crc32(T.TEXT_ON), VRFW.crc32(G.texts.style))
      end)
    end
  end

  -- Hides everything and lets the pools go.
  local function clear()
    VRFW.paint.off(TEXTS, PROBE, PAINT)
    used = { quad = 0, text = 0 }
    finish()
    D.now = nil
  end

  --- Panel `owner` draws over the plate of layer `base` with `draw()`, its x counted from screen px `left`; what another
  --- one drew goes. Drawn once the text the others are measured on is set up: now, or at its setup.
  function D.start(owner, base, left, draw)
    build()
    if D.now ~= nil and D.now.owner ~= owner then
      clear()
    end
    D.now = { owner = owner, base = base, left = left }
    VRFW.paint.on(TEXTS, PROBE, PAINT, function()
      used = { quad = 0, text = 0 }
      draw()
      finish()
    end)
  end

  --- Hides what panel `owner` drew (nothing when another one draws now).
  function D.stop(owner)
    if D.now ~= nil and D.now.owner == owner then
      clear()
    end
  end

  -- a new opening builds its layers again
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      if ready then
        clear()
        ready = false
      end
      return game_init(...)
    end
  end)
end
