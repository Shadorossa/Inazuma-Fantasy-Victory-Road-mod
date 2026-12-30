-- ability_list_menu: the move panel of the plain move card on the «Habilidades» move tabs and the skill board's move
-- pickers (owner 2026-12-08, option B), one box right of the narrow list ([panel]): the top row with the move's preview
-- picture on the left (the preview.png of its folder, CMND_VRFW_IMAGE_TECHNIQUE_PREVIEW; «Sin imagen» without one,
-- [panel.image.empty]) and the preview key in its corner while the move can be previewed (the footer prompt of role
-- [panel.glyph] role, VRFW.footer_prompts.shown_role), on the right the plain card itself, filled by the game and
-- scaled as one piece to its column (card_place.lua S.set_plain), with its description on a dark box
-- ([panel.description]); under it, on a matte rectangle across the box, what each level of the move gives as a table
-- (skill_table.lua, [panel.table]), and for a move whose levels give nothing or that has none its passive on one line
-- (its buff icon and description, no name: an aura move's effect row, VictoryRoadDeluxe.keshin_passive_box.passive_of,
-- else the technique passive rules that name the move, CMND_VICTORYROADDELUXE_MOVE_RULE_TEXTS, [panel.band.rule] icon);
-- at the bottom the level row (level_box.lua; the table's last strip on a move with one) and under it the banner the match shows for the move (banner_box.lua).
-- Option C (owner 2026-12-08): the top row is the picture's height, the card's
-- top at the picture's top and its description box down to the picture's bottom (the description kept inside it,
-- [panel.description.fit]); the whole stack centred between [panel] top and [card] bottom (layout_of). A move without
-- a level row (talents, skills) has no picture and its card's column is the whole box; the band's place stays.
-- Each part but the card is a copy of the box's card (Keshin/Menus/passive_box.toml, opened with
-- keshin_passive_box.open_copy) hung on the cards' anchor, placed in its px (the anchor stays at its retail place).
-- Event-driven: the card fill places and fills the parts, the screen's guide call shows or hides the key, a tab focus,
-- a filter and Back hide the panel; a move's picture and passive are read once per opening, a picture's atlas loaded
-- once. No engine call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.skill_panel = VictoryRoadDeluxe.skill_panel or {}
do
  local P = VictoryRoadDeluxe.skill_panel
  local G = @PANEL@
  local CARD = @CARD@
  local LEVELS = @LEVELS@
  local FAMILY_G = @FAMILY@
  local C = {
    LIST = @crc:team05_03_ability_list@,
    TAB_ITEM = @crc:cmn06_20_list_tab_item@,
    VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,               -- (layer, instance, on)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,               -- (layer, text node, string, instance)
    POS = @crc:CMND_SET_LAYER_LOCAL_POS@,                 -- (layer, x, y, z, instance)
    PREVIEW = @crc:CMND_VRFW_IMAGE_TECHNIQUE_PREVIEW@,    -- (move) -> atlas path, atlas crc, sprite crc
    RULES = @crc:CMND_VICTORYROADDELUXE_MOVE_RULE_TEXTS@, -- (move) -> { count, [i] = sentence }
  }
  local AXIS = { X = 0, Y = 1 }
  local PAINT = { IMAGE = "VictoryRoadDeluxe.skill_panel.image", BACK = "VictoryRoadDeluxe.skill_panel.back",
    DESCRIPTION = "VictoryRoadDeluxe.skill_panel.description", EMPTY = "VictoryRoadDeluxe.skill_panel.empty",
    FAMILY = "VictoryRoadDeluxe.skill_panel.family", TELOP = "VictoryRoadDeluxe.skill_panel.telop" }
  local CARD_W, CARD_H = CARD.plain.size[1], CARD.plain.size[2]
  local IMAGE = { LAYER = VRFW.crc32(G.image.layer), PAGE = VRFW.crc32(G.image.page), NODE = VRFW.crc32(G.image.node),
    SLOT = VRFW.crc32(G.image.slot), W = G.image.size[1], H = G.image.size[2] }
  local EMPTY = { TEXT = VRFW.crc32(G.image.empty.text), PAGE = VRFW.crc32(G.image.empty.page),
    STYLE = VRFW.crc32(G.image.empty.style) }
  local GLYPH = { TEXT = VRFW.crc32(G.glyph.text), PAGE = VRFW.crc32(G.glyph.page), STYLE = VRFW.crc32(G.glyph.style) }
  local BAND = { LAYER = VRFW.crc32(G.band.layer), ICON = VRFW.crc32(G.band.icon_node),
    TEXTS = {}, TEXT_NODES = {}, PAGES = {} }
  for i, page in ipairs(G.band.pages) do
    BAND.PAGES[i] = VRFW.crc32(page)
  end
  for i, t in ipairs(G.band.texts) do
    BAND.TEXTS[i] = { TEXT = VRFW.crc32(t.text), PAGE = VRFW.crc32(t.page), at = t.at, box = t.box }
    BAND.TEXT_NODES[i] = BAND.TEXTS[i].TEXT
  end
  -- the panel's rounded boxes ([panel.box]): VRFW's UI palette rounded shape on a copy's plate (a nine-slice mesh,
  -- the level cells' radius at any size), tinted its role's colour; the shape shows `MARGIN` px inside the plate
  local BOX = { NODE = VRFW.crc32(G.box.node), SLOT = VRFW.crc32(G.box.slot), TINT = VRFW.crc32(G.box.tint),
    ATLAS_PATH = VRFW.ui_palette.ATLAS, ATLAS = VRFW.crc32(VRFW.ui_palette.ATLAS),
    SPRITE = VRFW.crc32(VRFW.ui_palette.ROUND), MARGIN = VRFW.ui_palette.ROUND_MARGIN }
  -- a rounded box: its palette role, its paint owner and its layer
  local function box(role, paint, layer)
    return { role = role, paint = paint, LAYER = VRFW.crc32(layer) }
  end
  -- the band's background: the band layer's own plate (one layer: the card draws its plate under its icon quad)
  local BACK = box(G.band.back.role, PAINT.BACK, G.band.layer)
  local DESCRIPTION = box(G.description.role, PAINT.DESCRIPTION, G.description.layer)
  -- the «Familia» section's box (family_box.lua, [family])
  local FAMILY_BOX = box(FAMILY_G.role, PAINT.FAMILY, FAMILY_G.back_layer)
  -- the «Technique banner» panel's plate (banner_box.lua, [panel.telop])
  local TELOP_BOX = box(G.telop.role, PAINT.TELOP, G.telop.layer)
  -- «Sin imagen»'s place: the picture layer's plate
  local EMPTY_BOX = box(G.image.empty.role, PAINT.EMPTY, G.image.layer)
  -- the card's description text and its fit in the description box ([panel.description.fit])
  local DESC_FIT = G.description.fit
  local DESC = { CARD = VRFW.crc32(CARD.plain.layer), TEXT = VRFW.crc32(DESC_FIT.text) }
  -- the band's icon: the team buff icon atlas and the icon quad's slot; a rule passive's sprite
  local ICON = { ATLAS = VRFW.crc32(G.band.rule.atlas), RULE = VRFW.crc32(G.band.rule.sprite),
    SLOT = VRFW.crc32(G.band.rule.slot) }
  -- the band's text: its left after the pad, the icon and the gap
  local TEXT_LEFT = G.band.pad + G.band.icon + G.band.icon_gap
  -- the band's height: its icon or its line, and its pads
  local BAND_HEIGHT = math.max(G.band.icon, G.band.fit.line) + 2 * G.band.pad
  -- the key's centre on the picture's layer (its top left): [panel.glyph] inset px inside its bottom right corner
  local GLYPH_X = IMAGE.W - G.glyph.inset[1]
  local GLYPH_Y = -(IMAGE.H - G.glyph.inset[2])
  -- the level row's left on the anchor (layout px; the anchor is the card's centre, [card] centre in screen px) and its
  -- width: from [levels] left_gap px right of the narrow list's right edge to the card's right edge (read at the first
  -- card fill: the list's layout is another chunk)
  local function level_row()
    local left = VictoryRoadDeluxe.aura_list_layout.right_edge() + LEVELS.left_gap - CARD.centre[1]
    return left, CARD_W / 2 - left
  end

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  --- The panel's layout of each move shown on this opening: move -> { left, width (the box and the level row), levels
  --- (its level cells, 0 = none), given, boxes (what its levels give and their columns, level_box.lua L.given; nil: the
  --- one-line band), band (the height of either), column (the card's column's left), scale (the card's), top, row_bottom (the top row),
  --- description_top, description_bottom (the description box: from the card's body down to the row's bottom; beside
  --- a picture [family] description_gap px under the body and [family] description px high, never under the
  --- picture's bottom), family (the «Familia» box under it down to the picture's bottom: { left, top, width, height },
  --- nil without one), band_top, levels_top, telop_top (the «Technique banner» panel's; nil: the move keeps no place
  --- for it) } on the anchor (layout px, y up).
  P.layouts = {}

  -- The layout of move `move` (P.layouts), made once per opening and move. The stack: the top row (a move with a level
  -- row: the picture and right of it the card's column, as high as the picture or the scaled card if taller; else the
  -- card alone over the whole width, as high as the card), `gap`, the table's (the level row its last strip) or the band's
  -- place, and on a move with a level row and no table `gap` and the level row; centred between [panel] top and [card] bottom (screen px), and raised as much as the
  -- «Technique banner» panel under it needs to end at [panel.telop] bottom.
  local function layout_of(move)
    local known = P.layouts[move]
    if known ~= nil then
      return known
    end
    local left, width = level_row()
    local levels = VictoryRoadDeluxe.level_box.count(move, left, width)
    -- the card's column right of the picture up to the box's right edge (the card's right edge), the card scaled
    -- down to it, never up
    local column = levels > 0 and left + IMAGE.W + G.column_gap or left
    local scale = math.min(1, (CARD_W / 2 - column) / CARD_W)
    local row = scale * CARD_H
    if levels > 0 then
      row = math.max(IMAGE.H, row)
    end
    local given, boxes = VictoryRoadDeluxe.level_box.given(move, left, width)
    -- the table's box holds the level row as its last strip
    local band = given ~= nil and G.table.height + LEVELS.height or BAND_HEIGHT
    local stack = row + G.gap + band + (given == nil and levels > 0 and G.gap + LEVELS.height or 0)
    local top = CARD.centre[2] - (G.top + (CARD.bottom - G.top - stack) / 2)
    local has_telop = VictoryRoadDeluxe.telop_box.has_place(move)
    if has_telop then
      local lowest = CARD.centre[2] - G.telop.bottom + G.telop.height + G.telop.gap
      top = math.min(top + math.max(0, lowest - (top - stack)), CARD.centre[2] - G.top)
    end
    local telop_top = has_telop and top - stack - G.telop.gap or nil
    local band_top = top - row - G.gap
    -- the top row lifted off the band: `row_gap` px over it instead of `gap` (owner 2026-12-08: «sube un poco la parte
    -- de arriba para que no esté pegada a la pasiva»), the band and the level row where they were, never over [panel] top
    top = math.min(top + G.row_gap - G.gap, CARD.centre[2] - G.top)
    local body = top - scale * CARD_H / 2 + scale * CARD.plain.body
    local description_top, description_bottom = body, top - row
    local family = nil
    if levels > 0 then
      -- beside the picture: a short box clear of the tension row, family or not (owner 2026-12-08: «aunque no haya
      -- familia el cuadro de descripción se tiene que recortar»), never under the picture's bottom
      local image_bottom = top - IMAGE.H
      description_top = body - FAMILY_G.description_gap
      description_bottom = math.max(description_top - FAMILY_G.description, image_bottom)
      -- a move of a technique family: [family] gap under it the «Familia» box down to the picture's bottom
      local family_top = description_bottom - FAMILY_G.gap
      if VictoryRoadDeluxe.skill_family.has(move) then
        family = { left = column, top = family_top, width = CARD_W / 2 - column, height = family_top - image_bottom }
        if VictoryRoadDeluxe.skill_family.layout(move, family.width, family.height) == nil then
          family = nil
        end
      end
    end
    known = { left = left, width = width, levels = levels, column = column, scale = scale, top = top,
      row_bottom = top - row, description_top = description_top, description_bottom = description_bottom,
      family = family, given = given, boxes = boxes, band = band, band_top = band_top,
      levels_top = given ~= nil and band_top - G.table.height + G.table.strip.edge / 2 or band_top - band - G.gap,
      telop_top = telop_top }
    P.layouts[move] = known
    return known
  end

  --- The panel's state on this opening: nil = not built, else { move = the move shown (nil: hidden), image = the move
  --- whose picture shows (nil: none), place = the picture's place shows, empty = it shows «Sin imagen», glyph = the key shows, pictures = move -> { path, atlas, sprite } or false, passives = move -> passive
  --- or false }.
  P.state = nil

  -- Puts rounded box `q`'s plate round a `width` x `height` box whose top left is its layer's origin (the shape's
  -- margin outside it), then its shape and its role's tint once the atlas is in (on the shown layer: a layer tinted
  -- while hidden drew white). Read when shown (a fill), never per frame.
  local function paint_box(q, width, height)
    menu(VRFW.commands.NODE_POSITION, q.LAYER, 0, BOX.NODE, AXIS.X, -BOX.MARGIN)
    menu(VRFW.commands.NODE_POSITION, q.LAYER, 0, BOX.NODE, AXIS.Y, BOX.MARGIN)
    menu(VRFW.commands.NODE_SIZE, q.LAYER, 0, BOX.NODE, width + 2 * BOX.MARGIN, height + 2 * BOX.MARGIN)
    local r, g, b = VRFW.ui_palette.rgb(q.role)
    VRFW.paint.texture(BOX.ATLAS_PATH, q.paint, function()
      menu(VRFW.commands.SET_SPRITE, q.LAYER, BOX.ATLAS, BOX.SPRITE, BOX.SLOT, 0, 0)
      if r ~= nil then
        menu(VRFW.commands.MATERIAL_COLOR, q.LAYER, 0, BOX.TINT, r, g, b)
      end
    end)
  end

  -- Opens the picture, the description box, the band and its background once per opening (hidden).
  local function build()
    if P.state ~= nil then
      return P.state
    end
    local B = VictoryRoadDeluxe.keshin_passive_box
    B.open_copy(IMAGE.LAYER, 0, 0, { IMAGE.PAGE, GLYPH.PAGE, EMPTY.PAGE }, { GLYPH.TEXT, EMPTY.TEXT }, false)
    -- «Sin imagen» centred on the picture's place (its rounded box painted when shown, show_empty)
    local e = G.image.empty
    menu(VRFW.commands.TEXT_STYLE, IMAGE.LAYER, 0, EMPTY.TEXT, EMPTY.STYLE)
    menu(C.TEXT, IMAGE.LAYER, EMPTY.TEXT, VRFW.host.text(e.key), 0)
    VRFW.ui_palette.ink(IMAGE.LAYER, 0, EMPTY.TEXT, e.text_role)
    menu(VRFW.commands.NODE_POSITION, IMAGE.LAYER, 0, EMPTY.PAGE, AXIS.X, IMAGE.W / 2 - (e.at[1] + e.box[1] / 2))
    menu(VRFW.commands.NODE_POSITION, IMAGE.LAYER, 0, EMPTY.PAGE, AXIS.Y, -IMAGE.H / 2 - (e.at[2] - e.box[2] / 2))
    menu(VRFW.commands.TEXT_VISIBLE, IMAGE.LAYER, EMPTY.TEXT, false, 0)
    menu(VRFW.commands.NODE_POSITION, IMAGE.LAYER, 0, IMAGE.NODE, AXIS.X, 0)
    menu(VRFW.commands.NODE_POSITION, IMAGE.LAYER, 0, IMAGE.NODE, AXIS.Y, 0)
    menu(VRFW.commands.NODE_SIZE, IMAGE.LAYER, 0, IMAGE.NODE, IMAGE.W, IMAGE.H)
    menu(VRFW.commands.TEXT_STYLE, IMAGE.LAYER, 0, GLYPH.TEXT, GLYPH.STYLE)
    local g = G.glyph
    menu(VRFW.commands.NODE_POSITION, IMAGE.LAYER, 0, GLYPH.PAGE, AXIS.X, GLYPH_X - (g.at[1] + g.box[1] / 2))
    menu(VRFW.commands.NODE_POSITION, IMAGE.LAYER, 0, GLYPH.PAGE, AXIS.Y, GLYPH_Y - (g.at[2] - g.box[2] / 2))
    menu(VRFW.commands.TEXT_VISIBLE, IMAGE.LAYER, GLYPH.TEXT, false, 0)
    -- the description box: only the copy's plate (its rounded box, placed when shown)
    B.open_copy(DESCRIPTION.LAYER, 0, 0, {}, {}, true)
    -- the band: its plate is its rounded background (placed when shown), the icon over it in the middle of its height
    B.open_copy(BAND.LAYER, 0, 0, BAND.PAGES, BAND.TEXT_NODES, true)
    menu(VRFW.commands.NODE_VISIBLE, BAND.LAYER, BAND.ICON, true, 0)
    menu(VRFW.commands.NODE_SIZE, BAND.LAYER, 0, BAND.ICON, G.band.icon, G.band.icon)
    menu(VRFW.commands.NODE_POSITION, BAND.LAYER, 0, BAND.ICON, AXIS.X, G.band.pad)
    menu(VRFW.commands.NODE_POSITION, BAND.LAYER, 0, BAND.ICON, AXIS.Y, -(BAND_HEIGHT - G.band.icon) / 2)
    P.state = { move = nil, image = nil, place = false, empty = false, glyph = false, pictures = {},
      passives = {} }
    return P.state
  end

  -- The preview picture of move `move` ({ path, atlas, sprite }), nil without one; asked once per opening and move.
  local function picture_of(state, move)
    local known = state.pictures[move]
    if known == nil then
      local path, atlas, sprite = VRFW.host.command(C.PREVIEW, move)
      known = type(path) == "string" and path ~= "" and { path = path, atlas = atlas, sprite = sprite } or false
      state.pictures[move] = known
    end
    return known or nil
  end

  -- The texts of the passives move `move` has at grade `grade` as a passive ([panel.band.rule]), nil without one.
  local function rule_passive(move, grade)
    local r = VRFW.host.command(C.RULES, move, grade)
    if type(r) ~= "table" then
      return nil
    end
    local parts = {}
    for i = 1, tonumber(r.count) or 0 do
      if type(r[i]) == "string" and r[i] ~= "" then
        parts[#parts + 1] = r[i]
      end
    end
    if #parts == 0 then
      return nil
    end
    return { rule = true, columns = { table.concat(parts, G.band.rule.separator) } }
  end

  -- The passive of move `move`: its effect row (an aura move), else its rules at the grade of the screen's player (its
  -- first without one); nil without one; read once per opening, move and grade.
  local function passive_of(state, move)
    local grade = VictoryRoadDeluxe.level_box.player_level(move) or 0
    local key = move .. ":" .. grade
    local known = state.passives[key]
    if known == nil then
      known = VictoryRoadDeluxe.keshin_passive_box.passive_of(move) or rule_passive(move, grade) or false
      state.passives[key] = known
    end
    return known or nil
  end

  -- Shows «Sin imagen» on the picture's place (`on`) or not: its rounded box the picture's size and its text.
  local function show_empty(state, on)
    if state.empty == on then
      return
    end
    state.empty = on
    menu(VRFW.commands.SET_MESH_VISIBLE, IMAGE.LAYER, BOX.NODE, on, 0)
    menu(VRFW.commands.TEXT_VISIBLE, IMAGE.LAYER, EMPTY.TEXT, on, 0)
    if on then
      paint_box(EMPTY_BOX, IMAGE.W, IMAGE.H)
    end
  end

  -- Shows the picture's place of move `move` with its top left at `left`, `top` on the anchor (nil `left` hides it):
  -- picture `pic`, its quad shown once its atlas is in and only while that move is still the one shown; without `pic`,
  -- «Sin imagen».
  local function show_image(state, move, pic, left, top)
    state.place = left ~= nil
    if left == nil then
      state.image = nil
      menu(C.VISIBLE, IMAGE.LAYER, 0, false)
      return
    end
    menu(C.POS, IMAGE.LAYER, left, top, 0, 0)
    menu(C.VISIBLE, IMAGE.LAYER, 0, true)
    show_empty(state, pic == nil)
    if pic == nil then
      state.image = nil
      menu(VRFW.commands.NODE_VISIBLE, IMAGE.LAYER, IMAGE.NODE, false, 0)
      return
    end
    if state.image == move then
      return
    end
    state.image = move
    menu(VRFW.commands.NODE_VISIBLE, IMAGE.LAYER, IMAGE.NODE, false, 0)
    VRFW.paint.texture(pic.path, PAINT.IMAGE, function()
      if P.state == state and state.image == move then
        menu(VRFW.commands.SET_SPRITE, IMAGE.LAYER, pic.atlas, pic.sprite, IMAGE.SLOT, 0, 0)
        menu(VRFW.commands.NODE_VISIBLE, IMAGE.LAYER, IMAGE.NODE, true, 0)
      end
    end)
  end

  -- Fills the band `width` px wide with passive `p`: its description on one line, shrunk (its page joints
  -- scaled, not under [panel.band] fit.min_scale) to fit the space, past that cut. The game squeezes a line wider than
  -- its text node's box, so a line wider than one box goes on in the next text node, right after the first part.
  local function fill_band(p, width)
    local B, fit, first = VictoryRoadDeluxe.keshin_passive_box, G.band.fit, BAND.TEXTS[1]
    local room = width - TEXT_LEFT - G.band.pad
    local line = ""
    B.set_lines(BAND.LAYER, first.TEXT, B.plain_text(p.columns[1]):gsub("\n", " "), { width = room / fit.min_scale,
      lines = 1, ellipsis = fit.ellipsis, styles = { { style = fit.style, line = fit.line } },
      send = function(fitted)
        line = fitted
      end })
    local function wide(text)
      return VRFW.text_fold.measure(BAND.LAYER, 0, first.TEXT, text) or 0
    end
    local scale = math.max(fit.min_scale, math.min(1, room / math.max(1, wide(line))))
    local space = math.max(1, wide("x x") - wide("xx"))
    local parts = VRFW.text_fold.measured_lines(line, first.box[1],
      { width = wide, space = space, most = #BAND.TEXTS, ellipsis = fit.ellipsis })
    local left = TEXT_LEFT
    for i, t in ipairs(BAND.TEXTS) do
      local text = parts[i] and VRFW.text_fold.line_text(parts[i]) or ""
      menu(VRFW.commands.TEXT_STYLE, BAND.LAYER, 0, t.TEXT, VRFW.crc32(fit.style))
      menu(C.TEXT, BAND.LAYER, t.TEXT, text, 0)
      VRFW.ui_palette.ink(BAND.LAYER, 0, t.TEXT, G.band.text_role)
      menu(VRFW.commands.NODE_SIZE, BAND.LAYER, 0, t.PAGE, scale, scale)
      menu(VRFW.commands.NODE_POSITION, BAND.LAYER, 0, t.PAGE, AXIS.X, left - scale * t.at[1])
      menu(VRFW.commands.NODE_POSITION, BAND.LAYER, 0, t.PAGE, AXIS.Y,
        -BAND_HEIGHT / 2 - scale * (t.at[2] - t.box[2] / 2))
      left = left + scale * (wide(text) + space)
    end
  end

  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe skill_panel")
    logger(...)
  end

  -- Paints passive `p`'s icon on the shown band: a rule passive's [panel.band.rule] sprite, an aura move's buff icon
  -- (its type, GeTeamBuffIconTextureName); only the icon quad, its base stays the band's background. No sprite: no icon.
  local function paint_icon(p)
    local sprite = nil
    if p.rule then
      sprite = ICON.RULE
    elseif p.icon ~= nil and type(GeTeamBuffIconTextureName) == "function" then
      sprite = GeTeamBuffIconTextureName(p.icon)
    end
    local drawn = sprite ~= nil and menu(VRFW.commands.SET_SPRITE, BAND.LAYER, ICON.ATLAS, sprite, ICON.SLOT, 0, 0)
    menu(VRFW.commands.NODE_VISIBLE, BAND.LAYER, BAND.ICON, sprite ~= nil, 0)
    -- one line per sprite: SET_SPRITE answers true when the atlas had it (diagnostic for the in-game check)
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe skill_panel")
    logger.once("band icon " .. tostring(sprite), "band icon", tostring(sprite), "set:", tostring(drawn))
  end

  -- Shows rounded box `q` `width` x `height` px with its top left at `left`, `top` on the anchor (nil `left` hides
  -- its layer): its layer placed and shown, then its box painted (paint_box).
  local function show_square(q, left, top, width, height)
    local on = left ~= nil
    if on then
      menu(C.POS, q.LAYER, left, top, 0, 0)
    end
    menu(C.VISIBLE, q.LAYER, 0, on)
    if on then
      paint_box(q, width, height)
    end
  end

  -- Shows the band of passive `p` on the place of layout `L` (nil hides it): the layer shown with its background
  -- (show_square), then its icon, sent on the shown layer as the squares'.
  local function show_band(p, L)
    VictoryRoadDeluxe.skill_table.hide()
    if p == nil then
      return show_square(BACK, nil)
    end
    fill_band(p, L.width)
    show_square(BACK, L.left, L.band_top, L.width, L.band)
    paint_icon(p)
  end

  -- Shows what the levels of move `move` give on the place of layout `L`: the band's plate alone, the table over it.
  local function show_table(move, L)
    show_square(BACK, L.left, L.band_top, L.width, L.band)
    menu(VRFW.commands.NODE_VISIBLE, BAND.LAYER, BAND.ICON, false, 0)
    for _, node in ipairs(BAND.TEXT_NODES) do
      menu(C.TEXT, BAND.LAYER, node, "", 0)
    end
    VictoryRoadDeluxe.skill_table.show(L.given, BAND.LAYER, CARD.centre[1] + L.left, CARD.centre[2] - L.band_top, L.width,
      L.boxes, VictoryRoadDeluxe.level_box.player_column(move, L.given), LEVELS.height)
  end

  --- Shows the preview key in the picture's corner while the screen's guide shows the prompt of role [panel.glyph]
  --- role (asked after the screen set its guide), else hides it.
  function P.glyph()
    local state = P.state
    if state == nil then
      return
    end
    local icon = state.place and VRFW.footer_prompts ~= nil
      and VRFW.footer_prompts.shown_role(VRFW.host.stem(), G.glyph.role) or nil
    local on = icon ~= nil
    if on then
      local glyph = VRFW.host.command(VRFW.commands.TEXT_GET, icon)
      menu(C.TEXT, IMAGE.LAYER, GLYPH.TEXT, type(glyph) == "string" and glyph or "", 0)
    end
    if on ~= state.glyph then
      state.glyph = on
      menu(VRFW.commands.TEXT_VISIBLE, IMAGE.LAYER, GLYPH.TEXT, on, 0)
    end
  end

  --- Hides the panel and puts the card back at its retail place (an aura move, another tab, an empty list, Back).
  function P.hide()
    VictoryRoadDeluxe.level_box.hide()
    VictoryRoadDeluxe.telop_box.hide()
    VictoryRoadDeluxe.skill_family.hide()
    VictoryRoadDeluxe.skill_card.set_plain(nil)
    local state = P.state
    if state == nil or state.move == nil then
      return
    end
    state.move = nil
    show_image(state, nil, nil, nil)
    show_square(DESCRIPTION, nil)
    show_band(nil)
    P.glyph()
  end

  --- The card shows move `move`: on the plain move card its panel, the card in its column; else no panel.
  function P.focus(move)
    if not VictoryRoadDeluxe.skill_card.plain(move) then
      return P.hide()
    end
    local state = build()
    state.move = move
    local pic, L = picture_of(state, move), layout_of(move)
    -- the top row: the picture on the left (a move with a level row), the card's top at the row's top, its right edge
    -- at the box's right edge, its description box down to the picture's bottom (the row's without a picture)
    local right = CARD_W / 2
    local centre_y = L.top - L.scale * CARD_H / 2
    VictoryRoadDeluxe.skill_card.set_plain(L.scale, right - L.scale * CARD_W / 2, centre_y)
    show_square(DESCRIPTION, L.column, L.description_top, right - L.column, L.description_top - L.description_bottom)
    show_image(state, move, pic, L.levels > 0 and L.left or nil, L.top)
    if L.family ~= nil then
      VictoryRoadDeluxe.skill_family.show(move, L.family, function(width, height)
        paint_box(FAMILY_BOX, width, height)
      end)
    else
      VictoryRoadDeluxe.skill_family.hide()
    end
    if L.given ~= nil then
      show_table(move, L)
    else
      show_band(passive_of(state, move), L)
    end
    if L.levels > 0 then
      VictoryRoadDeluxe.level_box.focus(move, { left = L.left, top = L.levels_top, width = L.width,
        strip = L.given ~= nil and VictoryRoadDeluxe.skill_table.strip or nil })
    else
      VictoryRoadDeluxe.level_box.hide()
    end
    if L.telop_top ~= nil then
      VictoryRoadDeluxe.telop_box.focus(move, { left = L.left, top = L.telop_top, width = L.width }, function(width, height)
        paint_box(TELOP_BOX, width, height)
      end)
    else
      VictoryRoadDeluxe.telop_box.hide()
    end
    P.glyph()
  end

  -- The lines the card's description may take in move `move`'s description box: from the text's top ([panel.description
  -- .fit] top, card px; the text draws down from it) to the description box's bottom less `pad`, `line` px each, at
  -- least one: a longer text is wrapped and cut with the ellipsis inside the box.
  local function description_lines(move)
    local L = layout_of(move)
    local bottom = CARD_H / 2 - (L.top - L.description_bottom) / L.scale
    return math.max(1, math.floor((DESC_FIT.top - bottom - DESC_FIT.pad) / DESC_FIT.line))
  end

  -- True when `text`'s own lines are at most `lines` and each narrower than the description's width.
  local function description_fits(text, lines)
    local count = 0
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
      count = count + 1
      local wide = VRFW.text_fold.measure(DESC.CARD, 0, DESC.TEXT, line) or 0
      if count > lines or wide >= DESC_FIT.width then
        return false
      end
    end
    return true
  end

  local function guarded(why, f, ...)
    local ok, err = pcall(f, ...)
    if not ok then
      log(why, "failed:", tostring(err))
    end
  end

  -- a new opening builds its layers again; the old move card's passive page leaves out the rules this panel's band shows
  -- (MoveCard move_card.lua)
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      P.state, P.layouts, P.filling = nil, {}, nil
      VRFW.ui_plates.set_card_pages(true)
      SKILL_CARD_RULES_SHOWN = true
      return game_init(...)
    end
  end)

  VRFW.host.wrap("UpdateSkillDetailWindow", function(game_detail)
    return function(move, ...)
      P.filling = move
      -- a move whose family the panel shows: the move card's pages (MoveCard's family page among them) are off for
      -- this fill, the others keep them; laid out before the fill, which reads it
      local family = false
      if VictoryRoadDeluxe.skill_card.plain(move) then
        local ok, L = pcall(layout_of, move)
        family = ok and L.family ~= nil
      end
      VRFW.ui_plates.set_card_pages(not family)
      local r = table.pack(game_detail(move, ...))
      P.filling = nil
      guarded("card fill", P.focus, move)
      return table.unpack(r, 1, r.n)
    end
  end)

  --- The move whose card the game is filling (its description written for that move's layout), nil outside a fill.
  P.filling = nil

  -- The card's description in the panel stays inside its box ([panel.description.fit]): a text the game, MoveCard or
  -- BasicQOL writes on the plain card's description node while the panel lays that card out (a card fill of a plain
  -- move, or a page turned on the shown move) whose lines do not fit is written in at most the box's lines, wrapped
  -- by words in the card's own style, the last line cut with `ellipsis`. Innermost: it sees the final text (after the
  -- mods' rewrites) and passes its lines straight to the game.
  VRFW.host.hook_command(C.TEXT, function(nxt, id, layer, node, text, ...)
    local state = P.state
    local move = P.filling or (state ~= nil and state.move) or nil
    if layer ~= DESC.CARD or node ~= DESC.TEXT or type(text) ~= "string" or text == "" or move == nil
      or not VictoryRoadDeluxe.skill_card.plain(move) then
      return nxt(id, layer, node, text, ...)
    end
    local rest = table.pack(...)
    local ok, err = pcall(function()
      local B = VictoryRoadDeluxe.keshin_passive_box
      local plain, lines = B.plain_text(text), description_lines(move)
      if description_fits(plain, lines) then
        return nxt(id, layer, node, text, table.unpack(rest, 1, rest.n))
      end
      B.set_lines(layer, node, plain, { width = DESC_FIT.width, lines = lines, ellipsis = DESC_FIT.ellipsis,
        send = function(fitted)
          nxt(id, layer, node, fitted, table.unpack(rest, 1, rest.n))
        end })
    end)
    if not ok then
      log("description fit failed:", tostring(err))
      return nxt(id, layer, node, text, ...)
    end
  end, "VictoryRoadDeluxe.skill_panel_description", { menu = true, priority = VRFW.host.INNERMOST })

  -- the screen sets its guide after the card fill: the preview prompt shows or not
  VRFW.host.wrap("UpdateButtonGuide", function(game_guide)
    return function(...)
      local r = table.pack(game_guide(...))
      guarded("guide", P.glyph)
      return table.unpack(r, 1, r.n)
    end
  end)

  -- another tab or filter: a list with rows fills the card again; an empty one fills no card, so the panel goes
  local function hide_when_empty()
    local rows = menu(VRFW.commands.LIST_COUNT, C.LIST)
    if type(rows) ~= "number" or rows <= 0 then
      P.hide()
    end
  end

  VRFW.host.wrap("OnChangeFocus", function(game_focus)
    return function(layer, ...)
      local r = table.pack(game_focus(layer, ...))
      if layer == C.TAB_ITEM then
        guarded("tab focus", hide_when_empty)
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("OnAfterReceiveFilterParam", function(game_filter)
    return function(...)
      local r = table.pack(game_filter(...))
      guarded("filter", hide_when_empty)
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("OnBack", function(game_back)
    return function(...)
      guarded("back", P.hide)
      return game_back(...)
    end
  end)
end
