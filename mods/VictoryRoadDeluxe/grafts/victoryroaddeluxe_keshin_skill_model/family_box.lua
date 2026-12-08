-- ability_list_menu: the move's technique families in the move panel (owner 2026-12-08, family_mockup2): under the
-- description box, `gap` px down, a rounded box ([family] back_layer, the panel's rounded shape and palette role) with
-- the info boxes' title row («Familia: <name>», [family] title_style) and the family's moves as the skill board's move
-- card at the board's size ([family.cards] scale; the retail move plate filled by the retail fill,
-- VRFW.ui_plates.move_plate.row: element band, element icon, name, AT / DF and power), as many columns and rows as the
-- box holds, the focused move's card with its focus frame. The cards are pages: every family of the move in order;
-- L2 / R2 turn them (input rows Keshin/Menus/family_box.toml, taken in OnFunction; not while the model viewer is open,
-- which zooms with them). With more than one page the title shows «· page/pages» across all families and the L2 / R2
-- key glyphs flank it ([family.glyphs]). Families: CMND_VICTORYROADDELUXE_MOVE_FAMILIES (VRFW.move_families, the
-- [[VRFW.HissatsuFamily]] declarations the family passive rules use; the command leaves out the override moves, the rows
-- of the override table: owner 2026-12-08); a variant with the same name shows once; a move
-- without a family has no section.
-- The card fill points the screen's move plate fill (personal_plate_inc SetSkillItemLayerName) at a card; the move
-- plate puts the screen's own setting back (its detail card, set by the retail OnInit), so the screen's detail fill
-- keeps drawing on it (owner bug 2026-12-08, train67: a fill that cleared it froze the move card).
-- skill_panel.lua asks F.layout (the box's size and the cards a page) before the card fill and F.show / F.hide after.
-- Event-driven: a card fill or a page key fills the cards; a move's families are read once per opening. No engine call
-- while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.skill_family = VictoryRoadDeluxe.skill_family or {}
do
  local F = VictoryRoadDeluxe.skill_family
  local G = @FAMILY@
  local CARD = @CARD@
  local C = {
    FAMILIES = @crc:CMND_VICTORYROADDELUXE_MOVE_FAMILIES@, -- (move) -> { count, [i] = { key, text, icon, count, moves } }
    SKILL_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@,        -- (move, field) -> known, value
    VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,               -- (layer, instance, on)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,               -- (layer, text node, string, instance)
    POS = @crc:CMND_SET_LAYER_LOCAL_POS@,                 -- (layer, x, y, z, instance)
    SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,             -- (layer, x, y, z, instance)
    MESH = @crc:CMND_SET_MESH_VISIBLE@,                   -- (layer, mesh, on, instance)
    SE = @crc:CMND_SND_PLAY_SE@,
    SE_PAGE = @crc:sy0027@,                               -- the retail detail page switch
    PREV = VRFW.crc32(G.paging.prev), NEXT = VRFW.crc32(G.paging.next),
  }
  -- CMND_GET_SOCCER_SKILL_INFO fields: the name text, the power, the category (8 = an aura move: no power)
  local INFO = { NAME = 4, POWER = 6, KIND = 9 }
  local AURA_KIND = 8
  local AXIS = { X = 0, Y = 1 }
  -- the box: its background (a copy showing only its plate) and its title layer (a copy showing the title row on its
  -- page joint `title_page` and the two key glyph texts on theirs)
  local BACK_LAYER, BOX_LAYER = VRFW.crc32(G.back_layer), VRFW.crc32(G.layer)
  local TITLE_PAGE, TITLE_ROW, TITLE = VRFW.crc32(G.title_page), VRFW.crc32(G.title_row), VRFW.crc32(G.title)
  local GLYPHS = G.glyphs
  local GLYPH = {
    PREV = { TEXT = VRFW.crc32(GLYPHS.prev.text), PAGE = VRFW.crc32(GLYPHS.prev.page), KEY = VRFW.menu_keys.GLYPH_FUNCL2 },
    NEXT = { TEXT = VRFW.crc32(GLYPHS.next.text), PAGE = VRFW.crc32(GLYPHS.next.page), KEY = VRFW.menu_keys.GLYPH_FUNCR2 },
  }
  local CARDS = G.cards
  local CARD_LAYER = VRFW.crc32(CARDS.layer)
  -- the cards' paint after the move plate's: place, scale, draw priority, focus frame and power
  local PAINT_PLACE = "VictoryRoadDeluxe.skill_family.place"

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe skill_family")
    logger(...)
  end

  --- The section's state on this opening: nil = not built, else { families = move -> its families ({ title, cards })
  --- or false, layouts = move -> { per_page, columns, rows, card_w, card_h } or false, move = the move shown (nil:
  --- hidden), page = its page (0-based), box = its box (anchor px), logged = the first card fill was logged }.
  F.state = nil

  -- Places text page `page` of the title layer so its text (`at`, `box` of [family.glyphs]) is centred on x, y.
  local function centre_text(page, x, y)
    menu(VRFW.commands.NODE_POSITION, BOX_LAYER, 0, page, AXIS.X, x - (GLYPHS.at[1] + GLYPHS.box[1] / 2))
    menu(VRFW.commands.NODE_POSITION, BOX_LAYER, 0, page, AXIS.Y, y - (GLYPHS.at[2] - GLYPHS.box[2] / 2))
  end

  local function build()
    if F.state ~= nil then
      return F.state
    end
    local B = VictoryRoadDeluxe.keshin_passive_box
    B.open_copy(BACK_LAYER, 0, 0, {}, {}, true)
    B.open_copy(BOX_LAYER, 0, 0, { TITLE_PAGE, GLYPH.PREV.PAGE, GLYPH.NEXT.PAGE },
      { TITLE, GLYPH.PREV.TEXT, GLYPH.NEXT.TEXT }, false)
    menu(VRFW.commands.TEXT_STYLE, BOX_LAYER, 0, TITLE, VRFW.crc32(G.title_style))
    for _, g in pairs(GLYPH) do
      menu(VRFW.commands.TEXT_STYLE, BOX_LAYER, 0, g.TEXT, VRFW.crc32(GLYPHS.style))
      local glyph = VRFW.host.command(VRFW.commands.TEXT_GET, g.KEY)
      menu(C.TEXT, BOX_LAYER, g.TEXT, type(glyph) == "string" and glyph or "", 0)
      menu(VRFW.commands.TEXT_VISIBLE, BOX_LAYER, g.TEXT, false, 0)
    end
    F.state = { families = {}, layouts = {}, move = nil, page = 0, box = nil, logged = false, glyphs = false }
    return F.state
  end

  -- A family's title: its text, after its icon (a gaiji name or a glyph tag) when it has one.
  local function title_of(fam)
    local s = type(fam.text) == "string" and fam.text ~= "" and VRFW.host.text(fam.text) or ""
    local icon = type(fam.icon) == "string" and fam.icon or ""
    if string.sub(icon, 1, 6) == "gaiji_" then
      s = "[$" .. icon .. "] " .. s
    elseif string.sub(icon, 1, 2) == "[$" then
      s = icon .. " " .. s
    end
    return s
  end

  -- A family's moves for its cards: one per name (a variant with the same name shows once), lowest power first; an
  -- aura move's card shows no power.
  local function cards_of(fam)
    local rows, seen = {}, {}
    for k = 1, tonumber(fam.count) or 0 do
      local move = fam.moves[k] ~= nil and VRFW.ids.unsigned(fam.moves[k]) or nil
      local known, name = false, nil
      if move ~= nil then
        known, name = VRFW.host.command(C.SKILL_INFO, move, INFO.NAME)
      end
      if known == true and type(name) == "number" and name ~= 0 then
        if seen[name] == nil then
          local _, power = VRFW.host.command(C.SKILL_INFO, move, INFO.POWER)
          local _, kind = VRFW.host.command(C.SKILL_INFO, move, INFO.KIND)
          local row = { move = move, power = tonumber(power) or 0, aura = kind == AURA_KIND, alt = { [move] = true } }
          seen[name] = row
          rows[#rows + 1] = row
        else
          seen[name].alt[move] = true
        end
      end
    end
    table.sort(rows, function(a, b)
      if a.power ~= b.power then
        return a.power < b.power
      end
      return a.move < b.move
    end)
    return rows
  end

  -- Move `move`'s families ({ title, cards }), false without one; read once per opening (an answer that is not a list,
  -- the scripts not ready, is not kept: the next card fill asks again).
  local function families_of(state, move)
    local known = state.families[move]
    if known ~= nil then
      return known
    end
    local r = VRFW.host.command(C.FAMILIES, move)
    if type(r) ~= "table" then
      return false
    end
    local list = {}
    for i = 1, tonumber(r.count) or 0 do
      local fam = r[i]
      if type(fam) == "table" and type(fam.moves) == "table" then
        local cards = cards_of(fam)
        if #cards > 0 then
          list[#list + 1] = { title = title_of(fam), cards = cards }
        end
      end
    end
    known = #list > 0 and list or false
    state.families[move] = known
    return known
  end

  --- True when move `move` has a family to show.
  function F.has(move)
    if type(move) ~= "number" or move == 0 then
      return false
    end
    return families_of(build(), move) ~= false
  end

  --- The section's layout of move `move` in a box `width` x `height` px: [family.cards] `columns` cards side by side,
  --- `gap` px apart and `pad` px from the box's sides, at the largest scale that fits them (at most `scale`; `visible` px
  --- each at scale 1), as many rows as fit (at most the card layer's instances); nil without a family or without room
  --- for one row. Made once per opening and move.
  function F.layout(move, width, height)
    local state = build()
    local known = state.layouts[move]
    if known ~= nil then
      return known or nil
    end
    known = false
    if families_of(state, move) then
      local columns = CARDS.columns
      local room = (width - 2 * CARDS.pad - (columns - 1) * CARDS.gap) / columns
      local scale = math.min(CARDS.scale, room / CARDS.visible[1])
      local card_w, card_h = scale * CARDS.visible[1], scale * CARDS.visible[2]
      local rows = math.floor((height - CARDS.top - CARDS.pad + CARDS.row_gap) / (card_h + CARDS.row_gap))
      rows = math.min(rows, math.floor(CARDS.count / columns))
      if scale > 0 and rows >= 1 then
        known = { per_page = columns * rows, columns = columns, rows = rows, scale = scale, card_w = card_w,
          card_h = card_h }
      end
    end
    state.layouts[move] = known
    return known or nil
  end

  -- Move `move`'s pages: { family index, first card index } for every page of every family, in order.
  local function pages_of(state, move)
    local fams, L = families_of(state, move), state.layouts[move]
    local pages = {}
    if not fams or not L then
      return pages
    end
    for f, fam in ipairs(fams) do
      for first = 1, #fam.cards, L.per_page do
        pages[#pages + 1] = { family = f, first = first }
      end
    end
    return pages
  end

  -- The player the screen is for (the skill board's move picker), else 0: the card fill reads his grade.
  local function chara_of()
    local pick = VictoryRoadDeluxe.board_pick
    if type(pick) == "table" and (tonumber(pick.slot) or 0) ~= 0 and type(pick.chara) == "number" then
      return pick.chara
    end
    return 0
  end

  -- Hides card instance `k`.
  local function card_off(k)
    VRFW.paint.show(CARD_LAYER, k, false)
  end

  -- the layer's instances open and close with the screen's layer group (VRFW.paint.hidden): never opened by hand
  local function keep_open() end

  -- Fills card instance `k` with `row`'s move, its visual centre at `x`, `y` (anchor px, y up), outlined when it is the
  -- focused move: the retail fill through VRFW.ui_plates.move_plate.row pointed at the card, which puts the screen's
  -- setting back after it (a paint of the instance: now when it is set up, else at its setup, and at every later
  -- one); without a player the fill draws no power, so the card shows the move's own (`power`); then this paint places it and puts the
  -- focus frame back (the fill hides it), at scale `s`. A fill refused at once logs one line per opening.
  local function card_on(state, k, row, x, y, s, current, priority)
    local chara = chara_of()
    local called, ok, why = pcall(VRFW.ui_plates.move_plate.row, CARD_LAYER, k, chara, row.move, {
      open = keep_open,
      grade = chara == 0 and false or nil, power = chara == 0 and not row.aura and row.power or nil })
    if not called or not ok then
      if not state.logged then
        state.logged = true
        log("family card fill gave no card: chara", VRFW.ids.hex_text(chara), "move", VRFW.ids.hex_text(row.move),
          "why", tostring(called and why or ok))
      end
      card_off(k)
      return
    end
    if not state.logged then
      state.logged = true
      log("family card fill sent: chara", VRFW.ids.hex_text(chara), "move", VRFW.ids.hex_text(row.move))
    end
    -- screen px (y down) of the visual centre; the layer's origin is the plate's origin, `centre` px from it
    local sx, sy = CARD.centre[1] + x, CARD.centre[2] - y
    VRFW.paint.on(CARD_LAYER, k, PAINT_PLACE, function(layer, inst)
      menu(C.SCALE, layer, s, s, 1, inst)
      menu(C.POS, layer, sx - CARDS.centre[1] * s, -sy - CARDS.centre[2] * s, 0, inst)
      if priority > 0 then
        menu(VRFW.commands.SET_DRAW_PRIORITY, layer, inst, priority, true)
      end
      menu(C.MESH, layer, VRFW.ui_plates.move_plate.FOCUS, current, inst)
    end)
    VRFW.paint.show(CARD_LAYER, k, true)
  end

  -- Shows the L2 / R2 glyphs beside the title (`on`) or not, and puts the title after the L2 glyph while they show.
  local function show_glyphs(state, on)
    local box, t = state.box, G.title_at
    local shift = on and GLYPHS.room or 0
    menu(VRFW.commands.NODE_POSITION, BOX_LAYER, 0, TITLE_ROW, AXIS.X, t[1] + shift)
    menu(VRFW.commands.NODE_POSITION, BOX_LAYER, 0, TITLE_ROW, AXIS.Y, t[2])
    if on then
      centre_text(GLYPH.PREV.PAGE, t[1] + GLYPHS.room / 2, GLYPHS.y)
      centre_text(GLYPH.NEXT.PAGE, box.width - t[1] - GLYPHS.room / 2, GLYPHS.y)
    end
    if on ~= state.glyphs then
      state.glyphs = on
      for _, g in pairs(GLYPH) do
        menu(VRFW.commands.TEXT_VISIBLE, BOX_LAYER, g.TEXT, on, 0)
      end
    end
  end

  -- Draws page `state.page` of the shown move: the title with the page count and the key glyphs when there are pages,
  -- its cards (their columns centred in the box), the other instances off.
  local function draw(state)
    local move, box = state.move, state.box
    local fams, L = families_of(state, move), state.layouts[move]
    local pages = pages_of(state, move)
    if not fams or not L or #pages == 0 then
      return
    end
    state.page = math.max(0, math.min(state.page, #pages - 1))
    local page = pages[state.page + 1]
    local fam = fams[page.family]
    local title = VRFW.text_fold.fill_template(VRFW.host.text(G.key), fam.title)
    if #pages > 1 then
      title = VRFW.text_fold.fill_template(VRFW.host.text(G.paged_key), title, state.page + 1, #pages)
    end
    menu(C.TEXT, BOX_LAYER, TITLE, title, 0)
    show_glyphs(state, #pages > 1)
    local priority = tonumber((menu(VRFW.commands.GET_DRAW_PRIORITY, BACK_LAYER, 0))) or 0
    priority = priority > 0 and priority + 1 or 0
    local cur = VRFW.ids.unsigned(move)
    local span = L.columns * L.card_w + (L.columns - 1) * CARDS.gap
    local left, top = box.left + (box.width - span) / 2, box.top - CARDS.top
    for k = 0, CARDS.count - 1 do
      local row = k < L.per_page and fam.cards[page.first + k] or nil
      if row ~= nil then
        local col, line = k % L.columns, math.floor(k / L.columns)
        local x = left + col * (L.card_w + CARDS.gap) + L.card_w / 2
        local y = top - line * (L.card_h + CARDS.row_gap) - L.card_h / 2
        card_on(state, k, row, x, y, L.scale, row.alt[cur] == true, priority)
      else
        card_off(k)
      end
    end
  end

  -- The page of move `move` that holds its own card (its first family's), 0 when none does.
  local function own_page(state, move)
    local fams, L, cur = families_of(state, move), state.layouts[move], VRFW.ids.unsigned(move)
    for i, page in ipairs(pages_of(state, move)) do
      local cards = fams[page.family].cards
      for k = page.first, math.min(#cards, page.first + L.per_page - 1) do
        if cards[k].alt[cur] == true then
          return i - 1
        end
      end
    end
    return 0
  end

  --- Shows move `move`'s section in box `box` ({ left, top, width, height }, anchor px, y up): its rounded box, title
  --- and the page holding the move's own card; `paint_back(width, height)` paints the box's background.
  function F.show(move, box, paint_back)
    local state = build()
    if not families_of(state, move) or not state.layouts[move] then
      return F.hide()
    end
    if state.move ~= move then
      state.page = own_page(state, move)
    end
    state.move, state.box = move, box
    for _, layer in ipairs({ BACK_LAYER, BOX_LAYER }) do
      menu(C.POS, layer, box.left, box.top, 0, 0)
      menu(C.VISIBLE, layer, 0, true)
    end
    paint_back(box.width, box.height)
    draw(state)
  end

  --- Hides the section (another move without a family, another tab, Back).
  function F.hide()
    local state = F.state
    if state == nil or state.move == nil then
      return
    end
    state.move = nil
    menu(C.VISIBLE, BACK_LAYER, 0, false)
    menu(C.VISIBLE, BOX_LAYER, 0, false)
    for k = 0, CARDS.count - 1 do
      card_off(k)
    end
  end

  -- Turns the shown section's page by `dir` (wraps round); true when it turned.
  local function turn(dir)
    local state = F.state
    if state == nil or state.move == nil then
      return false
    end
    local count = #pages_of(state, state.move)
    if count < 2 then
      return false
    end
    state.page = (state.page + dir) % count
    VRFW.host.command(C.SE, C.SE_PAGE)
    draw(state)
    return true
  end

  -- L2 / R2 (input rows -> OnFunction): a page back / on while the section shows pages; the model viewer, open, keeps
  -- its keys (its menus are suspended then; asked too).
  VRFW.host.wrap("OnFunction", function(game_function)
    return function(id, ...)
      if id == C.PREV or id == C.NEXT then
        local viewer = VictoryRoadDeluxe.model_viewer
        if not (viewer ~= nil and viewer.open ~= nil) and turn(id == C.PREV and -1 or 1) then
          return
        end
      end
      if game_function ~= nil then
        return game_function(id, ...)
      end
    end
  end)

  -- a new opening builds its layers again
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      F.state = nil
      return game_init(...)
    end
  end)
end
