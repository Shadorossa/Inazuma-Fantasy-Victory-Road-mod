-- ability_list_menu: the move's base cooldown on the plain move card's tension row (owner 2026-12-08: «a la izquierda de
-- tensión pon uno de icono de reloj y el tiempo de recarga de esa técnica»). Left of the card's «TENSIÓN» label, on its
-- line: the game's clock glyph ([panel.cooldown] icon, a gaiji of the game's font atlas) and the move's base recast in
-- seconds (CMND_VICTORYROADDELUXE_MOVE_VALUES(move): at its first grade; Features/TechniqueRules
-- hissatsu_levels.lua) in the unit of the language (text [panel.cooldown] unit), the number in the label's orange
-- ([panel.cooldown] colour, VRFW.commands.TEXT_COLOUR on its node). A move without a recast (talents, passives: 0)
-- shows nothing.
-- Left of the clock, a shot's damage to the keeper's barrier («✸ 25  ● 30 s», owner 2026-12-15: «en habilidades
-- debería salir el icono con el nº»): the number and the look of every screen (VRFW.technique_looks.barrier at the
-- first grade, barrier_look: glyph, colour, size, gaps), on its own copy ([panel.cooldown] barrier_layer, the same
-- nodes), its number `gap` units left of the clock's ink, or where the clock would be without a recast. The card's
-- pill keeps the game's word here (barrier_drawn_here). Nothing for a move that is no shot or while the barrier is off.
-- Left of both, how hard the move is («Dif. 120», VRFW.technique_looks.difficulty_text), a plain text in the label's
-- orange on a third copy ([panel.cooldown] difficulty_layer); nothing for a move without a difficulty.
-- One copy of the box's card (layer [panel.cooldown] layer, Keshin/Menus/cooldown_row.toml) on the cards' anchor,
-- showing two text nodes and no plate, at the plain card's centre and scale, so its text lands in the card's own px:
-- the number right-aligned (an `rc` style) `gap` px left of the label's ink, the glyph on its own uncoloured node
-- `icon_gap` px left of the number (its measured width), both vertically centred on the label.
-- Event-driven: it follows the move panel's placing of the plain card (VictoryRoadDeluxe.skill_card.set_plain, called
-- by skill_panel.lua P.focus with the card's scale and centre, and with nil by P.hide), wrapped here; the move's
-- recast is asked once per opening and move. No engine call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.cooldown_row = VictoryRoadDeluxe.cooldown_row or {}
do
  local R = VictoryRoadDeluxe.cooldown_row
  local D = @COOLDOWN@
  local C = {
    VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,               -- (layer, instance, on)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,               -- (layer, text node, string, instance)
    POS = @crc:CMND_SET_LAYER_LOCAL_POS@,                 -- (layer, x, y, z, instance)
    SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,             -- (layer, x, y, z, instance)
    VALUES = @crc:CMND_VICTORYROADDELUXE_MOVE_VALUES@,    -- (move) -> recast in seconds at its first grade, 0 = none
  }
  local AXIS = { X = 0, Y = 1 }
  local LAYER, TEXT, PAGE = VRFW.crc32(D.layer), VRFW.crc32(D.node.text), VRFW.crc32(D.node.page)
  local BARRIER, DIFFICULTY = VRFW.crc32(D.barrier_layer), VRFW.crc32(D.difficulty_layer)
  local ICON_TEXT, ICON_PAGE = VRFW.crc32(D.node.icon), VRFW.crc32(D.node.icon_page)
  local ICON = "[$" .. D.icon .. "]"
  local COLOUR = D.colour[1] * 0x10000 + D.colour[2] * 0x100 + D.colour[3]

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  --- The row's state on this opening: nil = not built, else { shown = the recast text on show (nil = hidden), recasts =
  --- the base recast of each move asked (move -> seconds), number_width / icon_width = the shown recast's ink widths,
  --- barrier / barrier_right / barrier_left = the barrier damage on show (nil = hidden), what it stands left of and
  --- where its ink begins, difficulty / difficulty_right = the difficulty text on show and what it stands left of }.
  R.state = nil

  -- Places page joint `page` of `layer` (none: the clock's) so its node's layout box ends at x `right` and is centred
  -- on the label's line (card px); `size` (none = 1) is the copy's scale over the card's.
  local function place_page(page, right, layer, size)
    local at, box, size = D.node.at, D.node.box, size or 1
    menu(VRFW.commands.NODE_POSITION, layer or LAYER, 0, page, AXIS.X, right / size - (at[1] + box[1]))
    menu(VRFW.commands.NODE_POSITION, layer or LAYER, 0, page, AXIS.Y, D.centre / size - (at[2] - box[2] / 2))
  end

  -- Opens the copy once per opening (hidden): both text nodes in style [panel.cooldown] style, the number's box
  -- ending `gap` px left of the label's ink; the glyph's text set once.
  local function build()
    if R.state ~= nil then
      return R.state
    end
    for _, layer in ipairs({ LAYER, BARRIER }) do
      VictoryRoadDeluxe.keshin_passive_box.open_copy(layer, 0, 0, { PAGE, ICON_PAGE }, { TEXT, ICON_TEXT }, false)
      menu(VRFW.commands.TEXT_STYLE, layer, 0, TEXT, VRFW.crc32(D.style))
      menu(VRFW.commands.TEXT_STYLE, layer, 0, ICON_TEXT, VRFW.crc32(D.style))
    end
    VictoryRoadDeluxe.keshin_passive_box.open_copy(DIFFICULTY, 0, 0, { PAGE }, { TEXT }, false)
    menu(VRFW.commands.TEXT_STYLE, DIFFICULTY, 0, TEXT, VRFW.crc32(D.style))
    menu(VRFW.commands.TEXT_COLOUR, DIFFICULTY, 0, TEXT, true, VRFW.text_colour(COLOUR))
    menu(C.TEXT, LAYER, ICON_TEXT, ICON, 0)
    place_page(PAGE, D.right - D.gap)
    place_page(ICON_PAGE, D.right - D.gap)
    local look = VRFW.technique_looks.barrier_look()
    if look ~= nil then
      menu(C.TEXT, BARRIER, ICON_TEXT, look.glyph, 0)
      for _, node in ipairs({ TEXT, ICON_TEXT }) do
        menu(VRFW.commands.TEXT_COLOUR, BARRIER, 0, node, true, VRFW.text_colour(look.colour))
      end
    end
    R.state = { shown = nil, recasts = {}, barrier = nil }
    return R.state
  end

  -- Move `move`'s base recast in seconds (0 = none), asked once per opening.
  local function recast_of(state, move)
    local known = state.recasts[move]
    if known == nil then
      known = tonumber((VRFW.host.command(C.VALUES, move))) or 0
      state.recasts[move] = known
    end
    return known
  end

  -- The row's text for `seconds`: the seconds (one decimal at most) in the language's unit.
  local function text_of(seconds)
    local shown = string.format("%g", math.floor(seconds * 10 + 0.5) / 10)
    return VRFW.text_fold.fill_template(VRFW.host.text(D.unit), shown)
  end

  --- Hides the row (another tab, an aura move, an empty list, Back).
  function R.hide()
    local state = R.state
    if state ~= nil and state.shown ~= nil then
      state.shown = nil
      menu(C.VISIBLE, LAYER, 0, false)
    end
    if state ~= nil and state.barrier ~= nil then
      state.barrier = nil
      menu(C.VISIBLE, BARRIER, 0, false)
    end
    if state ~= nil and state.difficulty ~= nil then
      state.difficulty = nil
      menu(C.VISIBLE, DIFFICULTY, 0, false)
    end
  end

  -- The clock and seconds of `text` (nil = none) at scale `scale`, centre x, y; answers the x (card px) where the clock's
  -- ink begins (the number's box end without a recast).
  local function draw_recast(state, text, scale, x, y)
    if text == nil then
      if state.shown ~= nil then
        state.shown = nil
        menu(C.VISIBLE, LAYER, 0, false)
      end
      return D.right - D.gap
    end
    menu(C.SCALE, LAYER, scale, scale, 1, 0)
    menu(C.POS, LAYER, x, y, 0, 0)
    if state.shown ~= text then
      menu(C.TEXT, LAYER, TEXT, text, 0)
      menu(VRFW.commands.TEXT_COLOUR, LAYER, 0, TEXT, true, VRFW.text_colour(COLOUR))
      -- the glyph ends `icon_gap` px left of the number's ink (the box is right-aligned: its ink ends at its right)
      state.number_width = VRFW.text_fold.measure(LAYER, 0, TEXT, text) or 0
      state.icon_width = VRFW.text_fold.measure(LAYER, 0, ICON_TEXT, ICON) or 0
      place_page(ICON_PAGE, D.right - D.gap - state.number_width - D.icon_gap)
    end
    if state.shown == nil then
      menu(C.VISIBLE, LAYER, 0, true)
    end
    state.shown = text
    return D.right - D.gap - state.number_width - D.icon_gap - state.icon_width
  end

  -- The barrier damage `damage` (nil = none) right of nothing but the clock: its number ends the look's gap left of
  -- card x `right`, the glyph the look's icon_gap left of the number, the copy at the look's size; answers the x (card px)
  -- where the glyph's ink begins (`right` without a barrier damage).
  local function draw_barrier(state, damage, right, scale, x, y)
    local look = VRFW.technique_looks.barrier_look()
    if damage == nil or look == nil then
      if state.barrier ~= nil then
        state.barrier = nil
        menu(C.VISIBLE, BARRIER, 0, false)
      end
      return right
    end
    local text = tostring(damage)
    menu(C.SCALE, BARRIER, scale * look.size, scale * look.size, 1, 0)
    menu(C.POS, BARRIER, x, y, 0, 0)
    if state.barrier ~= text or state.barrier_right ~= right then
      menu(C.TEXT, BARRIER, TEXT, text, 0)
      local number = (VRFW.text_fold.measure(BARRIER, 0, TEXT, text) or 0) * look.size
      place_page(PAGE, right - look.gap, BARRIER, look.size)
      local icon_right = right - look.gap - number - look.icon_gap
      place_page(ICON_PAGE, icon_right, BARRIER, look.size)
      state.barrier_left = icon_right - (VRFW.text_fold.measure(BARRIER, 0, ICON_TEXT, look.glyph) or 0) * look.size
    end
    if state.barrier == nil then
      menu(C.VISIBLE, BARRIER, 0, true)
    end
    state.barrier, state.barrier_right = text, right
    return state.barrier_left
  end

  -- The difficulty's `text` (nil = none) ending [panel.cooldown] difficulty_gap px left of card x `right`, smaller when
  -- it would start left of difficulty_left.
  local function draw_difficulty(state, text, right, scale, x, y)
    if text == nil then
      if state.difficulty ~= nil then
        state.difficulty = nil
        menu(C.VISIBLE, DIFFICULTY, 0, false)
      end
      return
    end
    if state.difficulty ~= text or state.difficulty_right ~= right then
      menu(C.TEXT, DIFFICULTY, TEXT, text, 0)
      local width = VRFW.text_fold.measure(DIFFICULTY, 0, TEXT, text) or 0
      local room = right - D.difficulty_gap - D.difficulty_left
      state.difficulty_size = width > room and room > 0 and room / width or 1
      place_page(PAGE, right - D.difficulty_gap, DIFFICULTY, state.difficulty_size)
    end
    local size = scale * state.difficulty_size
    menu(C.SCALE, DIFFICULTY, size, size, 1, 0)
    menu(C.POS, DIFFICULTY, x, y, 0, 0)
    if state.difficulty == nil then
      menu(C.VISIBLE, DIFFICULTY, 0, true)
    end
    state.difficulty, state.difficulty_right = text, right
  end

  --- The plain card shows move `move` at scale `scale`, its centre at x, y on the cards' anchor: its cooldown on the
  --- card's tension row, a shot's barrier damage left of it and the move's difficulty left of both; nothing of a part the move has not.
  function R.focus(move, scale, x, y)
    if type(move) ~= "number" or move == 0 then
      return R.hide()
    end
    local state = build()
    local seconds = recast_of(state, move)
    local right = draw_recast(state, seconds > 0 and text_of(seconds) or nil, scale, x, y)
    right = draw_barrier(state, VRFW.technique_looks.barrier(move, 0), right, scale, x, y)
    draw_difficulty(state, VRFW.technique_looks.difficulty_text(move), right, scale, x, y)
  end

  -- the move panel places the plain card (scale, centre) for its move, or puts it back (nil): the row follows
  local card = VictoryRoadDeluxe.skill_card
  local set_plain = card.set_plain
  card.set_plain = function(scale, x, y)
    set_plain(scale, x, y)
    local panel = VictoryRoadDeluxe.skill_panel.state
    if scale == nil or panel == nil then
      return R.hide()
    end
    R.focus(panel.move, scale, x, y)
  end

  -- a new opening builds its layer again
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      R.state = nil
      VRFW.technique_looks.barrier_drawn_here()
      return game_init(...)
    end
  end)
end
