-- ability_list_menu: the move's base cooldown on the plain move card's tension row (owner 2026-12-08: «a la izquierda de
-- tensión pon uno de icono de reloj y el tiempo de recarga de esa técnica»). Left of the card's «TENSIÓN» label, on its
-- line: the game's clock glyph ([panel.cooldown] icon, a gaiji of the game's font atlas) and the move's base recast in
-- seconds (CMND_VICTORYROADDELUXE_MOVE_RECAST(move): skill_config recastTime, before levels; Features/TechniqueRules
-- hissatsu_levels.lua) in the unit of the language (text [panel.cooldown] unit), the number in the label's orange
-- ([panel.cooldown] colour, VRFW.commands.TEXT_COLOUR on its node). A move without a recast (talents, passives: 0)
-- shows nothing.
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
    RECAST = @crc:CMND_VICTORYROADDELUXE_MOVE_RECAST@,    -- (move) -> base recast in seconds, 0 = none
  }
  local AXIS = { X = 0, Y = 1 }
  local LAYER, TEXT, PAGE = VRFW.crc32(D.layer), VRFW.crc32(D.node.text), VRFW.crc32(D.node.page)
  local ICON_TEXT, ICON_PAGE = VRFW.crc32(D.node.icon), VRFW.crc32(D.node.icon_page)
  local ICON = "[$" .. D.icon .. "]"
  local COLOUR = D.colour[1] * 0x10000 + D.colour[2] * 0x100 + D.colour[3]

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  --- The row's state on this opening: nil = not built, else { shown = the text on show (nil = hidden), recasts = the
  --- base recast of each move asked (move -> seconds) }.
  R.state = nil

  -- Places page joint `page` so its node's layout box ends at x `right` and is centred on the label's line (card px).
  local function place_page(page, right)
    local at, box = D.node.at, D.node.box
    menu(VRFW.commands.NODE_POSITION, LAYER, 0, page, AXIS.X, right - (at[1] + box[1]))
    menu(VRFW.commands.NODE_POSITION, LAYER, 0, page, AXIS.Y, D.centre - (at[2] - box[2] / 2))
  end

  -- Opens the copy once per opening (hidden): both text nodes in style [panel.cooldown] style, the number's box
  -- ending `gap` px left of the label's ink; the glyph's text set once.
  local function build()
    if R.state ~= nil then
      return R.state
    end
    VictoryRoadDeluxe.keshin_passive_box.open_copy(LAYER, 0, 0, { PAGE, ICON_PAGE }, { TEXT, ICON_TEXT }, false)
    menu(VRFW.commands.TEXT_STYLE, LAYER, 0, TEXT, VRFW.crc32(D.style))
    menu(VRFW.commands.TEXT_STYLE, LAYER, 0, ICON_TEXT, VRFW.crc32(D.style))
    menu(C.TEXT, LAYER, ICON_TEXT, ICON, 0)
    place_page(PAGE, D.right - D.gap)
    place_page(ICON_PAGE, D.right - D.gap)
    R.state = { shown = nil, recasts = {} }
    return R.state
  end

  -- Move `move`'s base recast in seconds (0 = none), asked once per opening.
  local function recast_of(state, move)
    local known = state.recasts[move]
    if known == nil then
      known = tonumber((VRFW.host.command(C.RECAST, move))) or 0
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
  end

  --- The plain card shows move `move` at scale `scale`, its centre at x, y on the cards' anchor: its cooldown on the
  --- card's tension row, or no row for a move without a recast.
  function R.focus(move, scale, x, y)
    if type(move) ~= "number" or move == 0 then
      return R.hide()
    end
    local state = build()
    local seconds = recast_of(state, move)
    if seconds <= 0 then
      return R.hide()
    end
    local text = text_of(seconds)
    menu(C.SCALE, LAYER, scale, scale, 1, 0)
    menu(C.POS, LAYER, x, y, 0, 0)
    if state.shown ~= text then
      menu(C.TEXT, LAYER, TEXT, text, 0)
      menu(VRFW.commands.TEXT_COLOUR, LAYER, 0, TEXT, true, VRFW.text_colour(COLOUR))
      -- the glyph ends `icon_gap` px left of the number's ink (the box is right-aligned: its ink ends at its right)
      local width = VRFW.text_fold.measure(LAYER, 0, TEXT, text) or 0
      place_page(ICON_PAGE, D.right - D.gap - width - D.icon_gap)
    end
    if state.shown == nil then
      menu(C.VISIBLE, LAYER, 0, true)
    end
    state.shown = text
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
      return game_init(...)
    end
  end)
end
