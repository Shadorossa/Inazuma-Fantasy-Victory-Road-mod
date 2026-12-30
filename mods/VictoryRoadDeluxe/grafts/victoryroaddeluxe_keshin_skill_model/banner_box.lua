-- ability_list_menu: the «Technique banner» panel under the level row of the plain move card (owner 2026-12-29, mockup
-- F:/IEVR/Guias/boceto_rotulo_habilidades_A_recuadro.png): the banner the match shows for the focused move now, in the
-- language and from the mod the match takes it from, both named at its right; «switched off» when the player hides the
-- banners of its kind; nothing at all on a move without a banner. The telop engine answers which banner it is and draws
-- it as one picture in its final pose, on a thread of its own (CMND_VRFW_TELOP_STILL_ASK, _PENDING, _GET;
-- docs/internal/types/telop.md §7): a picture drawn before shows at once, for one to draw the engine waits until the
-- selection settles; once a banner is answered, the ones of the rows around it are drawn ahead (_AHEAD). Only one wait
-- runs at a time (VRFW.paint.texture; no Lua while it lasts).
-- The move panel (skill_panel.lua) gives it its place and paints its plate. Geometry in [panel.telop]
-- (keshin_skill_model.toml). Three copies of the box's card (Keshin/Menus/passive_box.toml): the plate with its texts, the
-- line and the picture over it. The line is a copy of its own because a layer keeps one tint: a second MATERIAL_COLOR
-- gives the first one's material its own colour back (docs/framework/ui-palette.md §4). Event-driven; no engine call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.telop_box = VictoryRoadDeluxe.telop_box or {}
do
  local T = VictoryRoadDeluxe.telop_box
  local G = @TELOP@
  local C = {
    VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,               -- (layer, instance, on)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,               -- (layer, text node, string, instance)
    POS = @crc:CMND_SET_LAYER_LOCAL_POS@,                 -- (layer, x, y, z, instance)
    OPTION = @crc:CMND_VRFW_OPTION_GET@,                  -- (row key) -> value (nil: the mod is not on)
    ASK = @crc:CMND_VRFW_TELOP_STILL_ASK@,                -- (move, width, height) -> true: its picture is being made
    AHEAD = @crc:CMND_VRFW_TELOP_STILL_AHEAD@,            -- (width, height, move, …): drawn until the next question
    PENDING = @crc:CMND_VRFW_TELOP_STILL_PENDING@,        -- () -> true while it is
    GET = @crc:CMND_VRFW_TELOP_STILL_GET@,                -- (move) -> what, path, atlas, sprite, width, height, mod, language
  }
  local AXIS = { X = 0, Y = 1 }
  local PAINT = { WAIT = "VictoryRoadDeluxe.telop_box.wait", LINE = "VictoryRoadDeluxe.telop_box.line",
    PICTURE = "VictoryRoadDeluxe.telop_box.picture" }
  local BACK, PICTURE, MARK = VRFW.crc32(G.layer), VRFW.crc32(G.picture.layer), VRFW.crc32(G.line.layer)
  local QUAD = { PAGE = VRFW.crc32(G.quad.page), NODE = VRFW.crc32(G.quad.node), SLOT = VRFW.crc32(G.quad.slot),
    TINT = VRFW.crc32(G.quad.tint) }
  local LINE = { ATLAS = VRFW.crc32(G.line.atlas), SPRITE = VRFW.crc32(G.line.sprite) }
  local function text_of(spec)
    return { TEXT = VRFW.crc32(spec.text), PAGE = VRFW.crc32(spec.page), STYLE = VRFW.crc32(spec.style),
      style = spec.style, at = spec.at, box = spec.box, role = spec.role }
  end
  local TITLE, SOURCE, OFF = text_of(G.title), text_of(G.source), text_of(G.off)

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  --- The panel's state on this opening: nil = not built, else { move = the move asked for (nil: hidden), place = where
  --- ({ left, top, width }, the cards' anchor), paint = skill_panel's painter of its plate, shown = the plate shows,
  --- picture = the move whose banner shows, waiting = a wait runs, waits = how many ran }.
  T.state = nil
  local wanted = nil

  -- True while the player wants the panel ([panel.telop] option, read once per opening; without its mod: on).
  local function is_on()
    if wanted == nil then
      local value = VRFW.host.command(C.OPTION, G.option)
      wanted = value == nil or value == true or (type(value) == "number" and value ~= 0)
    end
    return wanted
  end

  --- True when move `move` keeps the panel's place: the player wants it and the move is performed in the match (a
  --- talent never is). Whether it has a banner is known later, so the parts over the panel do not jump.
  function T.has_place(move)
    local INFO = VictoryRoadDeluxe.skill_info
    return is_on() and INFO.get(move, INFO.FIELD.kind) ~= G.talent_category
  end

  -- Puts page joint `page` where text `t` has its layout box's left at `left` and its middle at `y` (the layer's px).
  local function place_text(layer, t, left, y)
    menu(VRFW.commands.NODE_POSITION, layer, 0, t.PAGE, AXIS.X, left - t.at[1])
    menu(VRFW.commands.NODE_POSITION, layer, 0, t.PAGE, AXIS.Y, y - (t.at[2] - t.box[2] / 2))
  end

  local function write(t, text)
    menu(C.TEXT, BACK, t.TEXT, text, 0)
    if text ~= "" and t.role ~= nil then
      VRFW.ui_palette.ink(BACK, 0, t.TEXT, t.role)
    end
  end

  -- The menus' contrast colour (0..1), its palette role where the player set none.
  local function contrast()
    local r, g, b = VRFW.ui_palette.contrast()
    if r == nil then
      r, g, b = VRFW.ui_palette.rgb(G.line.role)
    end
    return r, g, b
  end

  -- Opens copy `layer` showing only its quad, whose top left stands at the layer's origin (the node keeps a place of its
  -- own on its page joint).
  local function open_quad(layer)
    VictoryRoadDeluxe.keshin_passive_box.open_copy(layer, 0, 0, { QUAD.PAGE }, {}, false)
    for _, node in ipairs({ QUAD.PAGE, QUAD.NODE }) do
      menu(VRFW.commands.NODE_POSITION, layer, 0, node, AXIS.X, 0)
      menu(VRFW.commands.NODE_POSITION, layer, 0, node, AXIS.Y, 0)
    end
    menu(VRFW.commands.NODE_VISIBLE, layer, QUAD.NODE, true, 0)
  end

  -- Shows copy `layer` over the plate: copies of one object tie in draw order.
  local function show_over(layer)
    menu(C.VISIBLE, layer, 0, true)
    local priority = tonumber((menu(VRFW.commands.GET_DRAW_PRIORITY, BACK, 0))) or 0
    if priority > 0 then
      menu(VRFW.commands.SET_DRAW_PRIORITY, layer, 0, priority + 1, true)
    end
  end

  -- Opens the three layers once per opening (hidden), everything that does not change with the move in place.
  local function build(width)
    if T.state ~= nil then
      return T.state
    end
    local B = VictoryRoadDeluxe.keshin_passive_box
    B.open_copy(BACK, 0, 0, { OFF.PAGE, TITLE.PAGE, SOURCE.PAGE }, { OFF.TEXT, TITLE.TEXT, SOURCE.TEXT }, true)
    for _, t in ipairs({ TITLE, SOURCE, OFF }) do
      menu(VRFW.commands.TEXT_STYLE, BACK, 0, t.TEXT, t.STYLE)
    end
    place_text(BACK, TITLE, G.pad, -G.title.middle)
    menu(C.TEXT, BACK, TITLE.TEXT, VRFW.host.text(G.title.key), 0)
    -- «switched off» draws centred on its layout box, in the middle of the picture's place
    local middle = -(G.picture.top + G.picture.height / 2)
    place_text(BACK, OFF, (width - OFF.box[1]) / 2, middle)
    open_quad(MARK)
    menu(VRFW.commands.NODE_SIZE, MARK, 0, QUAD.NODE, G.line.width, G.height - 2 * G.line.inset)
    open_quad(PICTURE)
    T.state = { shown = false, waiting = false, waits = 0 }
    return T.state
  end

  local function hide_picture(state)
    if state.picture ~= nil then
      state.picture = nil
      menu(C.VISIBLE, PICTURE, 0, false)
    end
  end

  -- Shows the plate at the state's place, its line and its title in the contrast colour (on the shown layer: a layer
  -- tinted while hidden drew white).
  local function show_plate(state)
    menu(C.POS, BACK, state.place.left, state.place.top, 0, 0)
    menu(C.POS, MARK, state.place.left, state.place.top - G.line.inset, 0, 0)
    if state.shown then
      return
    end
    state.shown = true
    menu(C.VISIBLE, BACK, 0, true)
    show_over(MARK)
    state.paint(state.place.width, G.height)
    local r, g, b = contrast()
    if r ~= nil then
      local function byte(v)
        return math.floor(v * 255 + 0.5)
      end
      menu(VRFW.commands.TEXT_COLOUR, BACK, 0, TITLE.TEXT, true,
        VRFW.text_colour(byte(r) * 65536 + byte(g) * 256 + byte(b)))
    end
    VRFW.paint.texture(G.line.atlas, PAINT.LINE, function()
      menu(VRFW.commands.SET_SPRITE, MARK, LINE.ATLAS, LINE.SPRITE, QUAD.SLOT, 0, 0)
      if r ~= nil then
        menu(VRFW.commands.MATERIAL_COLOR, MARK, 0, QUAD.TINT, r, g, b)
      end
    end)
  end

  local function hide_plate(state)
    hide_picture(state)
    if state.shown then
      state.shown = false
      menu(C.VISIBLE, BACK, 0, false)
      menu(C.VISIBLE, MARK, 0, false)
    end
  end

  -- Writes where the banner comes from at the plate's top right: the mod's name or «the game», and the language.
  local function write_source(state, mod, language)
    local from = mod ~= "" and mod or VRFW.host.text(G.source.game_key)
    local text = VRFW.text_fold.fill_template(VRFW.host.text(G.source.key), from,
      VRFW.host.text(G.source.language_key .. language))
    local wide = VRFW.text_fold.measure(BACK, 0, SOURCE.TEXT, text) or 0
    place_text(BACK, SOURCE, state.place.width - G.pad - math.min(wide, SOURCE.box[1]), -G.title.middle)
    write(SOURCE, text)
  end

  -- Shows picture `p` of move `move` in the middle of its place once its texture is in, if that move is still shown.
  local function show_picture(state, move, p)
    VRFW.paint.texture(p.path, PAINT.PICTURE, function()
      if T.state ~= state or state.move ~= move then
        return
      end
      local width, height = p.width / G.picture.scale, p.height / G.picture.scale
      menu(VRFW.commands.NODE_SIZE, PICTURE, 0, QUAD.NODE, width, height)
      menu(C.POS, PICTURE, state.place.left + (state.place.width - width) / 2,
        state.place.top - G.picture.top - (G.picture.height - height) / 2, 0, 0)
      show_over(PICTURE)
      menu(VRFW.commands.SET_SPRITE, PICTURE, p.atlas, p.sprite, QUAD.SLOT, 0, 0)
      state.picture = move
    end)
  end

  -- Quiet frames that end the wait for the engine's answer: _PENDING is true from the question on.
  local ANSWER_FRAMES = 1

  -- The largest size (px) the engine may draw a banner in, on a panel `width` wide.
  local function picture_size(width)
    return (width - 2 * G.pad) * G.picture.scale, G.picture.height * G.picture.scale
  end

  -- Asks the engine for the banners of the rows nearest to the panel's move ([panel.telop] ahead of them), for the next
  -- step of the list to find them drawn.
  local function draw_ahead(state)
    local moves = {}
    for _, row in ipairs(VictoryRoadDeluxe.keshin_skill_model.rows_around(state.move)) do
      if #moves == G.ahead then
        break
      end
      if T.has_place(row.move) then
        moves[#moves + 1] = row.move
      end
    end
    if #moves > 0 then
      local width, height = picture_size(state.place.width)
      VRFW.host.command(C.AHEAD, width, height, table.unpack(moves))
    end
  end

  -- Takes the engine's answer for the move the panel is for.
  local function take_answer(state)
    local move = state.move
    local what, path, atlas, sprite, width, height, mod, language = VRFW.host.command(C.GET, move)
    if what ~= "picture" and what ~= "hidden" then
      return hide_plate(state)
    end
    show_plate(state)
    if what == "hidden" then
      return write(OFF, VRFW.host.text(G.off.key))
    end
    write_source(state, mod, language)
    show_picture(state, move, { path = path, atlas = atlas, sprite = sprite, width = width, height = height })
  end

  -- Waits until the engine has answered the last question; the framework waits, no Lua runs meanwhile. The wait is one of
  -- VRFW.paint's texture waits with the engine's own question in the place of «still loading»: each has a name of its
  -- own, for one that ended once counts as loaded.
  local function wait(state)
    if state.waiting then
      return
    end
    state.waiting = true
    state.waits = state.waits + 1
    VRFW.paint.texture(PAINT.WAIT .. state.waits, PAINT.WAIT, function()
      state.waiting = false
      if T.state ~= state or state.move == nil then
        return
      end
      if VRFW.host.command(C.PENDING) == true then
        return wait(state)
      end
      take_answer(state)
      draw_ahead(state)
    end, function() end, C.PENDING, ANSWER_FRAMES)
  end

  --- Hides the panel (a move without its place, an aura move, another tab, an empty list, Back).
  function T.hide()
    local state = T.state
    if state ~= nil then
      state.move = nil
      hide_plate(state)
    end
  end

  --- The card shows move `move`: its banner at `place` ({ left, top, width } on the cards' anchor, layout px, y up);
  --- `paint(width, height)` paints the plate. The last banner goes at once, the plate stays until the answer is here.
  function T.focus(move, place, paint)
    local state = build(place.width)
    state.place, state.paint = place, paint
    if state.move == move and (state.waiting or state.picture == move) then
      return
    end
    state.move = move
    hide_picture(state)
    write(SOURCE, "")
    write(OFF, "")
    if state.shown then
      show_plate(state)
    end
    if VRFW.host.command(C.ASK, move, picture_size(place.width)) ~= true then
      return hide_plate(state)
    end
    wait(state)
  end

  -- a new opening builds its layers again and reads the option
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      T.state, wanted = nil, nil
      return game_init(...)
    end
  end)
end
