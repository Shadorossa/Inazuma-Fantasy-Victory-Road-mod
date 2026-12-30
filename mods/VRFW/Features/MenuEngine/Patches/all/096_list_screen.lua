-- lua_patch.scope: lazy

-- VRFW.list_screen: the shared base of the screens built on the list screen preset (Features/MenuEngine/Menus/list_screen.toml,
-- docs/framework/list-screen.md): the names of the preset's layers, the plate and text line pools, the set-up of their
-- instances and of the list anchor, its texts folded to their room, the pointer's boxes and what waits for a window of the
-- game. It draws only when its screen asks (its own events), never per frame.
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

  --- VRFW.list_screen.layout(mod, config, {numbers = , boxes = , sounds = }): the layout of a screen, read from options
  --- `config` .. name of mod `mod`: single numbers, boxes {left, top, width, height} as {x, y, w, h} and sounds as hashes.
  local function Layout(mod, config, names)
    local function read(name, kind)
      return VRFW.host.config(mod, config .. name, kind)
    end
    local out = {}
    for _, name in ipairs(names.numbers) do
      out[name] = read(name, "number")
    end
    for _, name in ipairs(names.boxes) do
      local x, y, w, h = read(name, "number")
      out[name] = {x = x, y = y, w = w or 0, h = h or 0}
    end
    for _, name in ipairs(names.sounds) do
      out[name] = VRFW.crc32(read(name, "string"))
    end
    return out
  end

  --- VRFW.list_screen.new({plate = <layer>, text = <layer>}): the base of one list screen, its pool layers named.
  --- Call in OnInit: `names()` gives a fresh table of the layer hashes (the screen adds its own), `start(kit, layout)`
  --- binds the screen kit and the layout (text_scale, text_node_x, priority_text; for `text` also char_w, line_h,
  --- least_scale and text_box). The pool sizes are the instances
  --- of the pool layers (their `count` in the screen's [rows] pools: one source), read when the pools open.
  local function New(o)
    local B = {}
    local N = Names(o.plate, o.text)
    local kit, L = nil, nil
    local size = {plate = 0, text = 0}
    local used = {plate = 0, text = 0, plate_was = 0, text_was = 0}
    local widths = {}            -- text -> its width at text scale 1 (B.width)
    local queued = {}            -- the lines of this drawing's B.text, drawn by B.finish
    local zones, on_hover, on_click = {}, {}, {}
    local task = nil             -- the coroutine that waits for a window of the game
    local fade = nil             -- the screen's fade (B.use_fade): {tween, hold, icons, on_in, on_out}
    local alphas = {}            -- plate instance -> the opacity its drawing gave it, before the fade

    -- How much of the screen shows, 0..1; 1 for a screen that does not fade.
    local function Shown()
      return fade ~= nil and fade.tween:value("shown", 0) or 1
    end

    local function PlateAlpha(idx, shown)
      kit.set(N.plate, idx, "a", VRFW.screen_kit.C.ALPHA, N.plate, idx, 0, alphas[idx] * shown)
    end

    local function TextAlpha(idx, shown)
      kit.set(N.text, idx, "fade", VRFW.commands.SET_MENU_TEXT_ALPHA, N.text, idx, N.text_on, shown)
    end

    -- Gives everything of the last drawing the opacity the fade is at.
    local function ApplyFade()
      local shown = Shown()
      for i = 0, used.plate_was - 1 do
        if alphas[i] ~= nil then
          PlateAlpha(i, shown)
        end
      end
      for i = 0, used.text_was - 1 do
        TextAlpha(i, shown)
      end
      for _, layer in ipairs(fade.icons) do
        for i = 0, VRFW.host.layers.count(layer) - 1 do
          kit.set(layer, i, "a", VRFW.screen_kit.C.ALPHA, layer, i, 0, shown)
        end
      end
    end

    --- A fresh table of the layer hashes: the preset's layers, plate, text, text_on, text_off and row_meshes.
    function B.names()
      local out = {}
      for k, v in pairs(N) do
        out[k] = v
      end
      return out
    end

    --- Binds the screen kit and the layout (text_scale, text_node_x, priority_text; the ones of B.text when used).
    function B.start(screen_kit, layout)
      kit, L = screen_kit, layout
    end

    --- A drawing starts: the kit's frame, empty pools, no queued lines and no pointer boxes.
    function B.begin()
      kit.begin()
      zones, on_hover, on_click = {}, {}, {}
      used.plate, used.text = 0, 0
      queued = {}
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
      alphas[idx] = alpha or 1
      PlateAlpha(idx, Shown())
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

    --- Draws the next plate of the pool as a plain box with its top left corner at (x, y), in `colour` (as B.shape).
    function B.box(colour, x, y, w, h, priority, alpha)
      B.shape("square", colour, x + w / 2, y + h / 2, w, h, priority, alpha)
    end

    --- Draws the next plate of the pool as a plain band from edge to edge of the screen, whatever its shape, `h` high from
    --- `y` in the design. On a screen higher than 16:9 it grows with the header and the footer, which stand further apart.
    function B.band(colour, y, h, priority, alpha)
      local left, _, w = VRFW.screen_space.bounds()
      local above = VRFW.screen_space.above()
      B.box(colour, left, y - above, w, h + 2 * above, priority, alpha)
    end

    --- Draws the next plate of the pool as a plain box over the whole screen, whatever its shape.
    function B.cover(colour, priority, alpha)
      local left, top, w, h = VRFW.screen_space.bounds()
      B.box(colour, left, top, w, h, priority, alpha)
    end

    --- Draws the next plate of the pool as sprite `sprite` of atlas `atlas`, of the game or of any mod. The atlas is
    --- loaded here: the screen draws again once it is in (the kit's `redraw`). With `role` a white sprite takes that
    --- colour: a VRFW UI palette role or {r, g, b} (0..1), as B.shape.
    function B.sprite(atlas, sprite, x, y, w, h, priority, alpha, role)
      local texture = kit.texture(atlas)
      if not texture then
        return
      end
      NextPlate(priority, alpha, function(layer, idx)
        kit.textured_quad(layer, idx, texture, type(sprite) == "number" and sprite or VRFW.crc32(sprite), x, y, w, h,
          type(role) == "table" and role or role ~= nil and {VRFW.ui_palette.rgb(role)} or nil)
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
    --- VRFW UI palette role `role`'s colour (VRFW.ui_palette.hex), or the text style's own colour without one, at draw
    --- priority `priority` (the layout's priority_text without one).
    function B.line(text, x, y, scale, role, priority)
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
      if fade ~= nil then
        TextAlpha(idx, Shown())
      end
      kit.set(N.text, idx, "prio", VRFW.screen_kit.C.SET_PRIO, N.text, idx, priority or L.priority_text, true)
      kit.place(N.text, idx, x - L.text_node_x * size, y)
    end

    --- Queues a text line as `line` takes it: B.finish draws it, once every width was measured.
    function B.queue(text, x, y, scale, role, priority)
      queued[#queued + 1] = {text, x, y, scale, role, priority}
    end

    -- The width of `text` at `scale`: the game's, or counted from its characters while the game cannot measure.
    local function TextWidth(text, scale)
      return B.width(text, scale) or VRFW.text_fold.units(text) * L.char_w * L.text_scale * scale
    end

    --- Queues `text` with its left edge (o.align "centre" / "right": its middle / right edge) at x and its middle at y,
    --- in at most o.room px and o.lines lines (1), o.scale times the layout's size, in UI palette role o.role ("text"): a
    --- text that does not fit gets smaller down to least_scale, then is cut; o.priority = its draw priority (the layout's
    --- priority_text without one). Answers its width. B.finish draws the queued
    --- lines, after every width was measured. The layout gives text_box, char_w, line_h and least_scale.
    function B.text(text, x, y, o)
      local scale = o.scale or 1
      local lines, space, margin
      local function fold()
        local pair = TextWidth("00", scale)
        space = TextWidth("0 0", scale) - pair
        -- the room the game counts around every text it measures: the next piece of a line starts without it
        margin = math.max(0, 2 * TextWidth("0", scale) - pair)
        lines = VRFW.text_fold.measured_lines(text, o.room, {width = function(piece) return TextWidth(piece, scale) end,
          space = space, box = L.text_box * L.text_scale * scale, most = o.lines or 1, ellipsis = "…"})
      end
      fold()
      if #lines > 0 and lines[#lines].cut then
        scale = scale * L.least_scale
        fold()
      end
      local widest = 0
      for i, line in ipairs(lines) do
        local at = o.align == "centre" and x - line.w / 2 or o.align == "right" and x - line.w or x
        local line_y = y + (i - (#lines + 1) / 2) * L.line_h * scale
        for _, run in ipairs(line.runs) do
          at = at + (run.space and space or 0)
          B.queue(run.text, at, line_y, scale, o.role or "text", o.priority)
          at = at + run.w - margin
        end
        widest = math.max(widest, line.w)
      end
      return widest
    end

    --- The pointer's box `id` of this drawing, its left top corner at (x, y): hovering runs `hover`, a click runs `click`.
    function B.zone(id, x, y, w, h, hover, click)
      zones[id] = {x = x + w / 2, y = y + h / 2, hw = w / 2, hh = h / 2}
      on_hover[id], on_click[id] = hover, click
    end

    --- One frame of the pointer: runs what the box under it does. Answers the step of its wheel (-1 up, 1 down), or nil.
    function B.point()
      local ev = kit.poll_pointer(zones)
      if ev.click ~= nil and on_click[ev.click] ~= nil then
        kit.key_reported("ENTER")
        on_click[ev.click]()
      elseif ev.hover ~= nil and on_hover[ev.hover] ~= nil then
        on_hover[ev.hover]()
      elseif type(ev.wheel) == "number" then
        return ev.wheel < 0 and -1 or 1
      end
      return nil
    end

    --- Runs `fn`, which asks the game's windows, in a coroutine that step_task resumes.
    function B.start_task(fn)
      task = coroutine.create(fn)
    end

    --- Whether a task waits: the screen takes no input meanwhile.
    function B.busy()
      return task ~= nil
    end

    --- One frame of the task; a failure is logged with `log`, and the pointer `ptr` starts fresh after it (a button still
    --- held from the window is no click).
    function B.step_task(log, ptr)
      local ok, why = coroutine.resume(task)
      if not ok then
        log("failed:", tostring(why))
      end
      if not ok or coroutine.status(task) == "dead" then
        task = nil
        ptr.reset()
      end
    end

    --- A drawing ends: the queued texts are drawn, and the pool instances the last drawing used and this one did not are
    --- hidden.
    function B.finish()
      for _, line in ipairs(queued) do
        B.line(table.unpack(line, 1, 6))
      end
      for i = used.plate, used.plate_was - 1 do
        kit.hide_off_screen(N.plate, i)
      end
      for i = used.text, used.text_was - 1 do
        kit.hide_off_screen(N.text, i)
      end
      used.plate_was, used.text_was = used.plate, used.text
      if fade ~= nil then
        ApplyFade()
      end
    end

    --- The screen fades in and out as one piece (call in OnInit, after B.start): it stays unseen until the pictures of its
    --- first drawing are in (at most o.hold_seconds), then shows in o.frames frames; o.icons = its layers of item icons and faces, if any;
    --- o.on_in() runs as it starts to show (its footer, which would stand alone before).
    --- The screen's Step calls B.step_fade, and closes with B.fade_out.
    function B.use_fade(o)
      fade = {tween = VRFW.tween.new({frames = o.frames, easing = "smoothstep"}), icons = o.icons or {},
        hold = VRFW.key_repeat.wait_seconds(o.hold_seconds), on_in = o.on_in}
      fade.tween:snap("shown", 0)
    end

    --- Fades the screen out, then runs done() (which closes it). Everything is hidden by then, the footer too: the game frees
    --- the pictures of a closing menu before its layers have gone, so its texts would stay alone for some frames.
    function B.fade_out(done)
      fade.hold, fade.on_out = nil, done
      fade.tween:to("shown", 0)
    end

    --- One frame of the fade; `drawn` = the screen has made its first drawing. Calls the game only while the opacity changes.
    function B.step_fade(drawn)
      if fade == nil then
        return
      end
      if fade.hold ~= nil and drawn then
        fade.hold:start()
        if fade.hold:over() or not kit.pending() then
          fade.hold = nil
          if fade.on_in ~= nil then
            fade.on_in()
          end
          fade.tween:to("shown", 1)
        end
      end
      if fade.tween:step() then
        ApplyFade()
      elseif fade.on_out ~= nil then
        local done = fade.on_out
        fade.on_out = nil
        for i = 0, used.plate_was - 1 do
          kit.hide_off_screen(N.plate, i)
        end
        for i = 0, used.text_was - 1 do
          kit.hide_off_screen(N.text, i)
        end
        for _, layer in ipairs(fade.icons) do
          for i = 0, VRFW.host.layers.count(layer) - 1 do
            kit.hide_off_screen(layer, i)
          end
        end
        VRFW.bottom_bars.hide({N.button_guide, N.button, N.back_arrow})
        done()
      end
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

    --- The header layer set up with `title`, and with sprite `sprite` of atlas `atlas` on its plate.
    function B.set_header(title, atlas, sprite)
      VRFW.top_header.setup(N.header, "mode_base02", VRFW.top_header.SAVE_SCREEN_TITLE)
      Menu(VRFW.commands.SET_MENU_TEXT_STRING, N.header, VRFW.crc32("_text_sub_title02"), title, 0)
      Menu(VRFW.commands.SET_SPRITE, N.header, VRFW.crc32(atlas), VRFW.crc32(sprite), VRFW.crc32("mode_base01"), 0, 0)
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

  --- Advanced: List screen base: new, layout and the preset's layer names LAYERS.
  VRFW.list_screen = {new = New, layout = Layout, LAYERS = LAYERS}
end
