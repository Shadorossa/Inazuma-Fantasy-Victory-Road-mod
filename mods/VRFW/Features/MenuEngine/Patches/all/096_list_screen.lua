-- lua_patch.scope: lazy

-- VRFW.list_screen: the shared base of the screens built on the list screen preset (Features/MenuEngine/Menus/list_screen.toml,
-- docs/framework/list-screen.md): the names of the preset's layers, the plate and text line pools, the set-up of their
-- instances and of the list anchor. It draws only when its screen asks (its own events), never per frame.
if VRFW.list_screen == nil then
  -- The preset's layers a screen script addresses (the [rows] layer list of VRFW.list_screen).
  local LAYERS = {
    anchor = "save01_02_list_item", header = "mainmenu90_01_header", guide_line = "mainmenu90_05_content_guide_line01",
    cursor = "cmn05_01_cursor", button_guide = "mainmenu01_06_base_button_guide", button = "mainmenu01_07_button_guide",
    back_arrow = "mainmenu01_10_return_arrow_button_guide", background = "mainmenu90_00_background",
  }

  local function Menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  -- The hashes of the preset's layers, of the screen's pool layers `plate` / `text` and of the text line's nodes.
  local function Names(plate, text)
    local crc, line = VRFW.crc32, VRFW.screen_kit.TEXT_LINE
    local N = {plate = crc(plate), text = crc(text), text_on = crc(line.TEXT_ON), text_off = crc(line.TEXT_OFF),
      row_meshes = {}}
    for key, layer in pairs(LAYERS) do
      N[key] = crc(layer)
    end
    for i, mesh in ipairs(line.ROW_MESHES) do
      N.row_meshes[i] = crc(mesh)
    end
    return N
  end

  --- VRFW.list_screen.new({plate = <layer>, text = <layer>}): the base of one list screen, its pool layers named.
  --- Call in OnInit: `names()` gives a fresh table of the layer hashes (the screen adds its own), `start(kit, layout)`
  --- binds the screen kit and the layout (text_scale, text_node_x, priority_text). The pool sizes are the instances
  --- of the pool layers (their `count` in the screen's [rows] pools: one source), read when the pools open.
  local function New(o)
    local B = {}
    local N = Names(o.plate, o.text)
    local kit, L = nil, nil
    local size = {plate = 0, text = 0}
    local used = {plate = 0, text = 0, plate_was = 0, text_was = 0}
    local widths = {}            -- text -> its width at text scale 1 (B.width)

    --- A fresh table of the layer hashes: the preset's layers, plate, text, text_on, text_off and row_meshes.
    function B.names()
      local out = {}
      for k, v in pairs(N) do
        out[k] = v
      end
      return out
    end

    --- Binds the screen kit and the layout.
    function B.start(screen_kit, layout)
      kit, L = screen_kit, layout
    end

    --- A drawing starts: the kit's frame and empty pools.
    function B.begin()
      kit.begin()
      used.plate, used.text = 0, 0
    end

    -- The next plate of the pool at draw priority `priority`, drawn by draw(layer, instance).
    local function NextPlate(priority, alpha, draw)
      local idx = used.plate
      if idx >= size.plate then
        return
      end
      used.plate = idx + 1
      draw(N.plate, idx)
      kit.set(N.plate, idx, "prio", VRFW.screen_kit.C.SET_PRIO, N.plate, idx, priority, true)
      kit.set(N.plate, idx, "a", VRFW.screen_kit.C.ALPHA, N.plate, idx, 0, alpha or 1)
    end

    --- Draws the next plate of the pool: picture role `role` centred on (x, y), w x h, at draw priority `priority`.
    function B.plate(role, x, y, w, h, priority, alpha)
      NextPlate(priority, alpha, function(layer, idx)
        kit.art_quad(layer, idx, role, x, y, w, h)
      end)
    end

    --- Draws the next plate of the pool as plain shape `shape` (VRFW.screen_art.plain) in `colour`: a plain colour
    --- ({r, g, b}, 0..1), or a VRFW UI palette role (VRFW.ui_palette.rgb: the dark theme's or the light mode's), so the
    --- shape follows the mode in force.
    function B.shape(shape, colour, x, y, w, h, priority, alpha)
      local rgb = type(colour) == "table" and colour or {VRFW.ui_palette.rgb(colour)}
      if rgb[1] == nil then
        return
      end
      NextPlate(priority, alpha, function(layer, idx)
        kit.tinted_quad(layer, idx, shape, rgb, x, y, w, h)
      end)
    end

    --- Draws the next plate of the pool as a square of the plain colour `rgb` ({r, g, b}, 0..1).
    function B.swatch(rgb, x, y, w, h, priority, alpha)
      B.shape("square", rgb, x, y, w, h, priority, alpha)
    end

    --- Draws the next plate of the pool as a square of VRFW UI palette role `role`'s colour.
    function B.fill(role, x, y, w, h, priority, alpha)
      B.shape("square", role, x, y, w, h, priority, alpha)
    end

    --- Draws the next plate of the pool as sprite `sprite` of atlas `atlas`, of the game or of any mod. The atlas is
    --- loaded here: the screen draws again once it is in (the kit's `redraw`).
    function B.sprite(atlas, sprite, x, y, w, h, priority, alpha)
      local texture = kit.texture(atlas)
      if not texture then
        return
      end
      NextPlate(priority, alpha, function(layer, idx)
        kit.textured_quad(layer, idx, texture, VRFW.crc32(sprite), x, y, w, h)
      end)
    end

    --- The width of `text` at the layout's text size times `scale`, as the game measures it on the pool's last line
    --- (each text once); nil when the game does not answer. Call it before the lines of a drawing.
    function B.width(text, scale)
      if widths[text] == nil then
        local idx = math.max(0, size.text - 1)
        kit.scale(N.text, idx, 1, 1)
        widths[text] = VRFW.text_fold.measure(N.text, idx, N.text_on, text)
      end
      return widths[text] ~= nil and widths[text] * L.text_scale * (scale or 1) or nil
    end

    --- Draws the next text line of the pool, its left edge at x and its middle at y, `scale` times the layout's size, in
    --- VRFW UI palette role `role`'s colour (VRFW.ui_palette.hex), or the text style's own colour without one.
    function B.line(text, x, y, scale, role)
      local idx = used.text
      if idx >= size.text then
        return
      end
      used.text = idx + 1
      local size = L.text_scale * (scale or 1)
      kit.show(N.text, idx)
      kit.scale(N.text, idx, size, size)
      Menu(VRFW.commands.SET_MENU_TEXT_STRING, N.text, N.text_on, text, idx)
      local rgb = role ~= nil and VRFW.ui_palette.hex(role) or nil
      kit.set(N.text, idx, "ink", VRFW.commands.TEXT_COLOUR, N.text, idx, N.text_on, rgb ~= nil,
        rgb ~= nil and VRFW.text_colour(rgb) or 0)
      Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, N.text, N.text_on, true, idx)
      Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, N.text, N.text_off, false, idx)
      kit.set(N.text, idx, "prio", VRFW.screen_kit.C.SET_PRIO, N.text, idx, L.priority_text, true)
      kit.place(N.text, idx, x - L.text_node_x * size, y)
    end

    --- A drawing ends: the pool instances the last drawing used and this one did not are hidden.
    function B.finish()
      for i = used.plate, used.plate_was - 1 do
        kit.hide_off_screen(N.plate, i)
      end
      for i = used.text, used.text_was - 1 do
        kit.hide_off_screen(N.text, i)
      end
      used.plate_was, used.text_was = used.plate, used.text
    end

    --- Opens every instance of the plate and text pools (once the header layer is set up: the pool layers come
    --- before it); every instance counts as drawn, so the first drawing hides them all. Answers nil, or the reason
    --- when a pool layer has no instance.
    function B.open_pools()
      size.plate, size.text = VRFW.host.layers.count(N.plate), VRFW.host.layers.count(N.text)
      used.plate_was, used.text_was = size.plate, size.text
      for i = 0, size.plate - 1 do
        Menu(VRFW.commands.OPEN_LAYER, N.plate, i)
      end
      for i = 0, size.text - 1 do
        Menu(VRFW.commands.OPEN_LAYER, N.text, i)
      end
      if size.plate == 0 or size.text == 0 then
        return string.format("pool layers %s / %s have %d / %d instances", o.plate, o.text, size.plate, size.text)
      end
      return nil
    end

    --- A text line of the pool, or the input anchor: no text, no row look, no cursor trace.
    local function BlankListItem(layer, idx)
      Menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, N.text_on, "", idx)
      Menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, N.text_off, "", idx)
      Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, N.text_on, false, idx)
      Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, N.text_off, false, idx)
      for _, mesh in ipairs(N.row_meshes) do
        Menu(VRFW.commands.SET_MESH_VISIBLE, layer, mesh, false, idx)
      end
    end

    --- OnSetupLayer of a pool or anchor instance: blanked and hidden off screen; answers true when `layer` was one.
    function B.setup_layer(layer, idx)
      if layer == N.anchor or layer == N.text then
        BlankListItem(layer, idx)
        Menu(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, layer, idx, VRFW.screen_kit.CURSOR_LOCATOR, false)
        if layer == N.text then
          kit.hide_off_screen(layer, idx)
        end
        return true
      end
      if layer == N.plate then
        kit.hide_off_screen(layer, idx)
        return true
      end
      return false
    end

    --- True for the first instance of the input anchor opening: the screen then calls open_anchor and draws.
    function B.is_anchor_open(layer, idx)
      return layer == N.anchor and idx == 0
    end

    --- The input anchor opened: the list cursor hidden and the anchor set as the list.
    function B.open_anchor()
      kit.open_list_anchor(N.anchor, N.cursor, VRFW.screen_kit.CURSOR_LOCATOR)
    end

    --- The anchor is set and drawn: the pointer `ptr` starts fresh and the virtual mouse cursor is free.
    function B.ready(ptr)
      ptr.reset()
      Menu(VRFW.commands.SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE, true, false, true)
    end

    --- The screen closes: the virtual mouse cursor is given back.
    function B.release()
      Menu(VRFW.commands.SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE, true, false, true)
    end

    --- True for the footer's own layers (button guide, return arrow): an Enter on them is no pick.
    function B.is_footer(layer)
      return layer == N.button or layer == N.back_arrow
    end

    --- Runs draw(); a failure is logged with `log` and on_fail() runs, so a fault never leaves the screen without input.
    function B.safe_draw(draw, log, on_fail)
      local ok, why = pcall(draw)
      if not ok then
        log("draw failed: closing:", tostring(why))
        on_fail()
      end
    end

    return B
  end

  --- Advanced: List screen base: new and the preset's layer names LAYERS.
  VRFW.list_screen = {new = New, LAYERS = LAYERS}
end
