-- ability_list_menu: the place of the «Habilidades» move card (owner 2026-12-06: «la tarjeta de la derecha abajo y el
-- 3D arriba»). On a tab whose moves show a 3D model (keshin_skill_model.lua) and while the keshin's passive box hangs
-- under the card (passive_box.lua), the card and what hangs under it go to the bottom of the right side, ending at
-- [card] bottom above the button guide.
-- Elsewhere the card stays at its retail place. The card moves by its anchor layer's local position (the cards'
-- attach locator), written only when the place changes. While the card is down, its name band floats at the top of
-- the right side ([card.banner]; owner 2026-12-06: «quiero que lo de atenea esté más arriba», «El nombre de caballero
-- Lancelot debería ir con la placa arriba») and the plate starts under where the band was. A text node keeps its
-- layout place, so the band is not moved by its own nodes: the card's root joint goes up with everything on it (band,
-- name, icons) and the body's joints go down by as much (retail never moves them), put back when the card goes back.
-- The move-kind pill («Tiro», «Regate»…; owner 2026-12-06: «Quita lo de tiro, regate, etc de ahí (para todos)») is
-- hidden on every aura card after each of the game's aura card fills ([card.pill]), which shows it again; so is the
-- «Hiperenergía» tag on each aura card while the option whose pool pays that aura is on ([card.power]; owner 2026-12-06).
-- One page per card ([card.single_page], owner 2026-12-06): the keshin and totem cards always fill their «Supertécnica»
-- page, the miximax card its «Usuarios» page; the page dots and the page key's guide are hidden after each fill, so the
-- V key turns to the same page. The miximax card shows its technique page again; every listed kind's technique page
-- is drawn in the one «Supertécnica» box under the band (top_card.lua, which follows the band: S.follow; S.kind).
-- The compact panel ([card.panel], owner 2026-12-06): while the band floats the card is [card.panel] width wide from
-- its `left`; the band itself keeps its retail size and its pre-panel place (owner 2026-12-07: the top card is the one
-- part that does not change size), so the root joint goes back left by the anchor's panel shift and the body's joints
-- right by as much (S.band_back); a long text a fill writes on a card page is written again within the panel
-- (set_lines); the miximax «Usuarios» page shows its users in one column, the card growing upward with the rows
-- ([card.users]).
-- Event-driven: the two modules set their part on the card fill, a tab focus, a filter and Back. No engine call while
-- the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.skill_card = VictoryRoadDeluxe.skill_card or {}
do
  local S = VictoryRoadDeluxe.skill_card
  local G = @CARD@
  local BANNER = G.banner
  local C = {
    ANCHOR = @crc:item01_20_detail_win_attach_locator@,
    POS = @crc:CMND_SET_LAYER_LOCAL_POS@,                 -- (layer, x, y, z, instance)
    GET_POS = @crc:CMND_GET_LAYER_LOCAL_POS@,             -- (layer, instance) -> x, y, z
    VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,               -- (layer, instance, on)
    SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,             -- (layer, x, y, z, instance)
    MESH = @crc:CMND_SET_MESH_VISIBLE@,                   -- (layer, mesh, on, instance)
    SKILL_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@,        -- (move, field) -> known, value
  }
  local AXIS = { X = 0, Y = 1 }
  -- TEMP diagnostics (owner's next log, 2026-12-06): at most LOG_LINES a session.
  local LOG_LINES = 20
  local logs, logger = 0, nil

  local function log(...)
    if logs >= LOG_LINES then
      return
    end
    logs = logs + 1
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe skill_card")
    logger(...)
  end
  -- CMND_GET_SOCCER_SKILL_INFO fields: the move kind, its aura type.
  local INFO = { KIND = 9, AURA = 13 }
  -- the banner's cards, root joint, body joints ({ crc, retail x, retail y }) and plate by crc ([card.banner] names)
  local CARDS, BODY = {}, {}
  for i, name in ipairs(BANNER.layers) do
    CARDS[i] = VRFW.crc32(name)
  end
  for i, node in ipairs(BANNER.body) do
    BODY[i] = { VRFW.crc32(node[1]), node[2], node[3] }
  end
  local BASE, PLATE = VRFW.crc32(BANNER.base), VRFW.crc32(BANNER.plate)
  -- the compact panel ([card.panel]): px the cards' anchor moves right while the band floats (the card's left edge
  -- from its retail place to the panel's `left`); the band goes back left by as much (S.band_back)
  local PANEL = G.panel
  local PANEL_SHIFT = PANEL.left - (G.centre[1] - G.size[1] / 2)
  local POWER_NODE = VRFW.crc32(G.power.node)
  -- the long texts a fill writes, by text node crc ([card.panel] texts), and the line fit of each
  local PANEL_TEXTS = {}
  for _, text in ipairs(PANEL.texts) do
    PANEL_TEXTS[VRFW.crc32(text.node)] = { width = PANEL.right - text.left, lines = text.lines, styles = PANEL.styles,
      ellipsis = PANEL.ellipsis }
  end
  -- the body technique bar of the panel's `bar_cards` (awakening): the box's bar geometry ([card.technique.bars]) with
  -- its page at the card's x 0: joint (page px) so the plate's left is at content `left` and its centre at the retail
  -- bar's, the plate as wide as the content (bar px), its right parts that many bar px further right
  local BODY_BAR = { cards = {}, joint = VRFW.crc32(G.technique.bar), plate = VRFW.crc32(G.technique.bars.plate_node),
    right = {} }
  do
    local bars, tech = G.technique.bars, G.technique
    local b, box = bars.scale, bars.plate_box
    BODY_BAR.scale, BODY_BAR.box = b, box
    BODY_BAR.x = tech.left - b * box[1]
    BODY_BAR.y = (1 - b) * (box[2] - box[4] / 2)
    BODY_BAR.width = (tech.right - tech.left) / b
    for i, name in ipairs(PANEL.bar_cards) do
      BODY_BAR.cards[i] = VRFW.crc32(name)
    end
    for i, part in ipairs(bars.right_parts) do
      -- { node crc, x in the panel, retail x }
      BODY_BAR.right[i] = { VRFW.crc32(part[1]), part[2] + BODY_BAR.width - box[3], part[2] }
    end
  end
  -- the move-kind pill: the aura cards, its joint and its word ([card.pill])
  local PILL = { cards = {}, node = VRFW.crc32(G.pill.node), text = VRFW.crc32(G.pill.text) }
  for i, name in ipairs(G.pill.layers) do
    PILL.cards[i] = VRFW.crc32(name)
  end
  -- one page per card: the kinds ({ test, page, layer crc, technique }), the page key's guide layer, the page dots
  local SINGLE = { guide = VRFW.crc32(G.single_page.guide), dots = {}, kinds = {} }
  for i, node in ipairs(G.single_page.dots) do
    SINGLE.dots[i] = VRFW.crc32(node)
  end
  for i, kind in ipairs(G.single_page.kinds) do
    SINGLE.kinds[i] = { test = kind.test, page = kind.page, layer = VRFW.crc32(kind.layer), technique = kind.technique,
      body = kind.body ~= false, moves = kind.moves, title = kind.title }
  end
  -- the technique page: its page joint and texts, shown again after a fill of another page ([card.technique])
  local TECH = G.technique
  local TECH_PAGE = VRFW.crc32(TECH.page)
  local TECH_TEXTS, PLACEHOLDERS = {}, {}
  for i, text in ipairs(TECH.texts) do
    TECH_TEXTS[i] = VRFW.crc32(text)
  end
  for i, mesh in ipairs(TECH.placeholders) do
    PLACEHOLDERS[i] = VRFW.crc32(mesh)
  end
  -- what follows the band (functions of its lift; S.follow)
  local followers = {}

  --- The card's state on this opening: nil = untouched, else { anchor = retail local position {x, y, z},
  --- low = a model tab, hung = px hung under the card, down = px the card is moved down now, lift = px its
  --- name band is moved up from the card now, grow = px the card plate grows upward (the compact «Usuarios» page),
  --- plain = the plain move card's retail layer position {x, y, z} while its move panel places it (S.set_plain) }.
  S.state = nil

  local function state()
    if S.state == nil then
      local x, y, z = VRFW.host.menu_command(C.GET_POS, C.ANCHOR, 0)
      S.state = { anchor = { tonumber(x) or 0, tonumber(y) or 0, tonumber(z) or 0 }, low = false, hung = 0, down = 0,
        lift = 0, grow = 0 }
    end
    return S.state
  end

  -- The retail card plate's top (screen px, y down).
  local function retail_top()
    return G.centre[2] - G.size[2] / 2
  end

  -- Puts the name band of every banner card `lift` px over its retail y (0 = the retail card): the root joint up by
  -- `lift`, the body's joints and the plate down by as much, the plate's top and height (the technique page and the
  -- «Hiperenergía» tag of the focused card are then placed in the «Supertécnica» box by top_card.lua, a follower).
  local function place_banner(lift, grow)
    local half = G.size[2] / 2
    local plate_top = lift ~= 0 and BANNER.plate_top or half
    -- the band at its pre-panel place: the root joint `back` px left, the body as much right (stays in the panel)
    local back = S.band_back(lift)
    local function x(card, node, value)
      VRFW.host.menu_command(VRFW.commands.NODE_POSITION, card, 0, node, AXIS.X, value)
    end
    local function y(card, node, value)
      VRFW.host.menu_command(VRFW.commands.NODE_POSITION, card, 0, node, AXIS.Y, value)
    end
    for _, card in ipairs(CARDS) do
      x(card, BASE, -back)
      y(card, BASE, lift)
      for _, node in ipairs(BODY) do
        x(card, node[1], node[2] + back)
        y(card, node[1], node[3] - lift)
      end
      -- a quad's translation is its top left
      x(card, PLATE, back - G.size[1] / 2)
      y(card, PLATE, plate_top - lift)
      VRFW.host.menu_command(VRFW.commands.NODE_SIZE, card, 0, PLATE, lift ~= 0 and PANEL.width or G.size[1],
        plate_top + half + (lift ~= 0 and grow or 0))
      -- the «Hiperenergía» tag's right end at the panel's content edge (top_card.lua places it in its box instead)
      x(card, POWER_NODE, (lift ~= 0 and PANEL.right - PANEL.power_right or 0) + back)
    end
    -- the body technique bar of the panel's bar cards: a box bar in the panel, the retail bar on the retail card
    local on, bar = lift ~= 0, BODY_BAR
    for _, card in ipairs(bar.cards) do
      VRFW.host.menu_command(VRFW.commands.NODE_POSITION, card, 0, bar.joint, AXIS.X, on and bar.x or 0)
      VRFW.host.menu_command(VRFW.commands.NODE_POSITION, card, 0, bar.joint, AXIS.Y, on and bar.y or 0)
      VRFW.host.menu_command(VRFW.commands.NODE_SIZE, card, 0, bar.joint, on and bar.scale or 1, on and bar.scale or 1)
      VRFW.host.menu_command(VRFW.commands.NODE_SIZE, card, 0, bar.plate, on and bar.width or bar.box[3], bar.box[4])
      for _, part in ipairs(bar.right) do
        VRFW.host.menu_command(VRFW.commands.NODE_POSITION, card, 0, part[1], AXIS.X, on and part[2] or part[3])
      end
    end
  end

  -- Moves the card where its state says: at the bottom (its stack ending at G.bottom) on a model tab or while
  -- something hangs under it, its band at BANNER.top; else at its retail place.
  local function apply(st)
    local down, lift = 0, 0
    if st.low or st.hung > 0 then
      down = G.bottom - (G.size[2] + st.hung + st.grow) - retail_top()
      -- the band's top at screen y BANNER.top: the card's centre is at screen y G.centre[2] + down
      lift = G.centre[2] + down - BANNER.top - BANNER.band_top
    end
    if down == st.down and lift == st.lift then
      return
    end
    st.down = down
    local a = st.anchor
    -- layout px are y up: moving down lowers y; the compact panel's left edge at [card.panel] left while the band floats
    local shift = lift ~= 0 and PANEL_SHIFT or 0
    VRFW.host.menu_command(C.POS, C.ANCHOR, a[1] + shift + (st.away or 0), a[2] - down, a[3], 0)
    if lift ~= st.lift then
      st.lift = lift
      place_banner(lift, st.grow)
      for _, follow in ipairs(followers) do
        follow(lift)
      end
    end
  end

  --- The px the banner cards' root joint goes back left for band lift `lift` (the anchor's panel shift while the band
  --- floats, else 0), so the name band keeps its pre-panel place and size; every body joint of a banner card is placed
  --- that many px right of its card px.
  function S.band_back(lift)
    return lift ~= 0 and PANEL_SHIFT or 0
  end

  --- The px the name band floats over the card now (0 = the retail card).
  function S.lift()
    return S.state ~= nil and S.state.lift or 0
  end

  --- Calls function `follow(lift)` each time the band's lift changes (the top card, top_card.lua).
  function S.follow(follow)
    followers[#followers + 1] = follow
  end

  --- True when move `move`'s card keeps the retail look: a create entry of the skill board's Mix picker (board_pick.lua
  --- strips its retail card to the name and icon). Every other row, on the screen and on the pickers, gets this
  --- screen's card (owner 2026-12-07: the Spirit / Mix picker looks like the «Habilidades» screen).
  function S.retail(move)
    local pick = VictoryRoadDeluxe.board_pick
    return type(pick) == "table" and type(pick.create_entry) == "function" and pick.create_entry(move) == true
  end

  --- The focused move's tab shows a model (true) or not (false, also an empty list or Back).
  function S.set_low(low)
    local st = state()
    st.low = low == true
    apply(st)
  end

  --- Moves the card and everything on its anchor `dx` px right of its place (0 = back; the model viewer moves it off
  --- the screen while it shows).
  function S.set_away(dx)
    local st = state()
    st.away = dx
    st.down = nil
    apply(st)
  end

  --- The card plate grows `px` upward over its compact size (the «Usuarios» page's rows; 0 = none).
  function S.set_grow(px)
    local st = state()
    st.grow = math.max(tonumber(px) or 0, 0)
    apply(st)
  end

  local PLAIN = { LAYER = VRFW.crc32(G.plain.layer), PLATE = VRFW.crc32(G.plain.plate) }

  --- Places the plain move card as one piece (skill_panel.lua's move panel): its layer at `x`, `y` on the cards' anchor
  --- (layout px, y up; its centre there), scaled `scale` on both axes, its plate hidden; nil puts it back at its
  --- retail place, size and plate. Sent on every fill: the game's fill shows the plate again.
  function S.set_plain(scale, x, y)
    local st = state()
    if scale == nil then
      local retail = st.plain
      if retail == nil then
        return
      end
      st.plain = nil
      VRFW.host.menu_command(C.SCALE, PLAIN.LAYER, 1, 1, 1, 0)
      VRFW.host.menu_command(C.POS, PLAIN.LAYER, retail[1], retail[2], retail[3], 0)
      VRFW.host.menu_command(C.MESH, PLAIN.LAYER, PLAIN.PLATE, true, 0)
      return
    end
    if st.plain == nil then
      local rx, ry, rz = VRFW.host.menu_command(C.GET_POS, PLAIN.LAYER, 0)
      st.plain = { tonumber(rx) or 0, tonumber(ry) or 0, tonumber(rz) or 0 }
    end
    local retail = st.plain
    VRFW.host.menu_command(C.SCALE, PLAIN.LAYER, scale, scale, 1, 0)
    VRFW.host.menu_command(C.POS, PLAIN.LAYER, retail[1] + x, retail[2] + y, retail[3], 0)
    VRFW.host.menu_command(C.MESH, PLAIN.LAYER, PLAIN.PLATE, false, 0)
  end

  --- `px` hang under the card (the keshin's passive box and its gap; 0 = nothing).
  function S.set_hung(px)
    local st = state()
    st.hung = math.max(tonumber(px) or 0, 0)
    apply(st)
  end

  -- Hides the move-kind pill (its joint and its word) on aura card `card`.
  local function hide_pill_on(card)
    VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, card, PILL.node, false, 0)
    VRFW.host.menu_command(VRFW.commands.TEXT_VISIBLE, card, PILL.text, false, 0)
  end

  -- Hides the move-kind pill on every aura card.
  local function hide_pill()
    for _, card in ipairs(PILL.cards) do
      hide_pill_on(card)
    end
  end

  --- Hides the technique placeholders ([card.technique] placeholders) on layer `layer`: showing a joint shows every
  --- mesh under it again, the retail card's hidden placeholders too.
  function S.hide_placeholders(layer)
    for _, mesh in ipairs(PLACEHOLDERS) do
      VRFW.host.menu_command(VRFW.commands.SET_MESH_VISIBLE, layer, mesh, false, 0)
    end
  end

  --- Shows the technique page of aura card `card` (`on`) with only what the card keeps shown: no placeholder, no
  --- move-kind pill; or hides it.
  function S.show_technique(card, on)
    VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, card, TECH_PAGE, on, 0)
    if on then
      S.hide_placeholders(card)
      hide_pill_on(card)
    end
  end

  -- The «Hiperenergía» tag: hidden on each aura card while one of its own options is on ([card.power] panels), the
  -- options asked once per opening.
  local POWER = { node = VRFW.crc32(G.power.node), text = VRFW.crc32(G.power.text), hidden = nil }

  local function any_on(options)
    for _, key in ipairs(options) do
      local value = VRFW.host.command(@crc:CMND_VRFW_OPTION_GET@, key)
      if (type(value) == "number" and value ~= 0) or value == true then
        return true
      end
    end
    return false
  end

  -- Hides the tag after a fill on every aura card whose own option replaces the hyper gauge.
  local function hide_power()
    if POWER.hidden == nil then
      POWER.hidden = {}
      for _, panel in ipairs(G.power.panels) do
        if any_on(panel.options) then
          POWER.hidden[#POWER.hidden + 1] = VRFW.crc32(panel.layer)
        end
      end
    end
    for _, card in ipairs(POWER.hidden) do
      VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, card, POWER.node, false, 0)
      VRFW.host.menu_command(VRFW.commands.TEXT_VISIBLE, card, POWER.text, false, 0)
    end
  end

  -- a new opening builds its layers again at the retail place
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      S.state, POWER.hidden = nil, nil
      return game_init(...)
    end
  end)

  -- Field `field` of move `move`, or nil.
  local function info(move, field)
    local ok, known, value = pcall(funcLuaCommand, C.SKILL_INFO, move, field)
    if ok and known == true then
      return value
    end
    return nil
  end

  -- The [card.single_page] kind of aura move `move` ({ test, page, layer crc, technique, body }), or nil (another move,
  -- a picker's create entry).
  local function single_of(move)
    if type(move) ~= "number" or move == 0 or S.retail(move) or info(move, INFO.KIND) ~= G.single_page.aura_category then
      return nil
    end
    local aura = info(move, INFO.AURA)
    for _, kind in ipairs(SINGLE.kinds) do
      local test = rawget(_ENV, kind.test)
      if type(test) == "function" and test(aura) == true then
        return kind
      end
    end
    return nil
  end

  --- The [card.single_page] kind of aura move `move` ({ test, page, layer = its card's crc, technique, body = the card
  --- body keeps something }), or nil (another move, a picker's create entry).
  S.kind = single_of

  --- True when move `move` fills the plain move card (team02_02: a move of the move tabs, a talent, a skill), not an
  --- aura card.
  function S.plain(move)
    return type(move) == "number" and move ~= 0 and not S.retail(move)
      and info(move, INFO.KIND) ~= G.single_page.aura_category
  end

  -- After a fill of a one-page card: no page dots, no page key guide; the miximax card shows its technique page again
  -- (its texts and, through the retail UpdateChangeSkillPage, its technique bar) beside its «Usuarios» page.
  local function one_page(kind, move, chara)
    VRFW.host.menu_command(C.VISIBLE, SINGLE.guide, 0, false)
    for _, node in ipairs(SINGLE.dots) do
      VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, kind.layer, node, false, 0)
    end
    if kind.technique ~= true then
      return
    end
    S.show_technique(kind.layer, true)
    for _, text in ipairs(TECH_TEXTS) do
      VRFW.host.menu_command(VRFW.commands.TEXT_VISIBLE, kind.layer, text, true, 0)
    end
    if type(UpdateChangeSkillPage) == "function" then
      UpdateChangeSkillPage(kind.layer, move, chara)
    end
  end

  -- The miximax «Usuarios» page ([card.users]): the user plates' locators, row-major ({ node crc, row, retail x,
  -- index }), the scissor, the scroll parts; the move whose users were laid out last and whether in the panel.
  local USERS = G.users
  local U = { card = VRFW.crc32(USERS.card), item = VRFW.crc32(USERS.item), scissor = VRFW.crc32(USERS.scissor.node),
    slots = {}, hide = {}, hide_texts = {}, move = nil, compact = nil }
  for r, row in ipairs(USERS.rows) do
    for _, column in ipairs(USERS.columns) do
      U.slots[#U.slots + 1] = { node = VRFW.crc32(row .. column[1]), row = r - 1, x = column[2], index = #U.slots }
    end
  end
  for i, node in ipairs(USERS.hide) do
    U.hide[i] = VRFW.crc32(node)
  end
  for i, text in ipairs(USERS.hide_texts) do
    U.hide_texts[i] = VRFW.crc32(text)
  end

  -- The users of miximax move `move` (the retail list command), at most one per locator.
  local function users_of(move)
    local ok, known, list = pcall(funcLuaCommand, USERS.command, move)
    if not ok or not known or type(list) ~= "table" then
      return 0
    end
    return math.min(#list, #U.slots)
  end

  -- Lays the «Usuarios» page of move `move` out: in the panel (the band floats) one column of its users, the scissor
  -- and the card plate as tall as the rows, no scroll parts; else the retail page.
  local function lay_users(move)
    local compact = S.lift() ~= 0
    U.move, U.compact = move, compact
    local n = compact and users_of(move) or 0
    local rows = math.max(math.min(n, USERS.max_rows), USERS.retail_rows)
    if n > USERS.max_rows then
      log("TEMP users past the column", n, "shown", USERS.max_rows)
    end
    for _, slot in ipairs(U.slots) do
      VRFW.host.menu_command(VRFW.commands.NODE_POSITION, U.card, 0, slot.node, AXIS.X, compact and 0 or slot.x)
      VRFW.host.menu_command(VRFW.commands.NODE_POSITION, U.card, 0, slot.node, AXIS.Y,
        compact and -USERS.pitch * (slot.index - slot.row) or 0)
    end
    local box = USERS.scissor.box
    VRFW.host.menu_command(VRFW.commands.NODE_SIZE, U.card, 0, U.scissor, compact and USERS.scissor.width or box[3],
      box[4] + USERS.pitch * (rows - USERS.retail_rows))
    for _, node in ipairs(U.hide) do
      VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, U.card, node, not compact, 0)
    end
    for _, text in ipairs(U.hide_texts) do
      VRFW.host.menu_command(VRFW.commands.TEXT_VISIBLE, U.card, text, not compact, 0)
    end
    S.set_grow(USERS.pitch * (rows - USERS.retail_rows))
  end

  -- the band floating or not changes the «Usuarios» layout of the move shown
  S.follow(function(lift)
    if U.move ~= nil and (lift ~= 0) ~= U.compact then
      lay_users(U.move)
    end
  end)

  -- A long text a fill writes on a banner card while the band floats is written in the panel's width instead
  -- ([card.panel] texts); `rewriting` marks the panel's own write.
  local CARD_SET = {}
  for _, card in ipairs(CARDS) do
    CARD_SET[card] = true
  end
  local rewriting = false
  VRFW.host.hook_command(@crc:CMND_SET_MENU_TEXT_STRING@, function(nxt, id, layer, node, text, ...)
    local fit = PANEL_TEXTS[node]
    if rewriting or fit == nil or not CARD_SET[layer] or type(text) ~= "string" or S.lift() == 0 then
      return nxt(id, layer, node, text, ...)
    end
    local box = VictoryRoadDeluxe.keshin_passive_box
    rewriting = true
    local ok, err = pcall(box.set_lines, layer, node, box.plain_text(text), fit)
    rewriting = false
    if not ok then
      log("panel text failed:", tostring(err))
      return nxt(id, layer, node, text, ...)
    end
  end, "VictoryRoadDeluxe.skill_card_panel_texts", { menu = true })

  -- every aura card fill (a move focused, a page turned with V) shows the pill again: hidden after it; a one-page kind
  -- is filled at its page
  VRFW.host.wrap("UpdateAuraSkillDetailInfo", function(game_fill)
    return function(move, chara, a3, team, page, ...)
      local kind = single_of(move)
      if kind ~= nil then
        page = kind.page
      end
      local r = table.pack(game_fill(move, chara, a3, team, page, ...))
      if kind ~= nil then
        one_page(kind, move, chara)
      end
      if kind ~= nil and kind.layer == U.card then
        lay_users(move)
      elseif U.move ~= nil then
        U.move = nil
        S.set_grow(0)
      end
      hide_pill()
      hide_power()
      return table.unpack(r, 1, r.n)
    end
  end)

  -- The card of an aura kind the screen has no card for ([card.fallback]): the aura cards by retail test, the
  -- fallback card and the game fill that draws it.
  local FALLBACK = { card = VRFW.crc32(G.fallback.card), fill = G.fallback.fill, cards = {} }
  for i, own in ipairs(G.fallback.cards) do
    FALLBACK.cards[i] = { test = own.test, layer = VRFW.crc32(own.layer) }
  end

  -- The own card of aura move `move` (by its retail aura test), or nil (not an aura move, no listed kind).
  local function own_card(move)
    if type(move) ~= "number" or move == 0 or info(move, INFO.KIND) ~= G.single_page.aura_category then
      return nil
    end
    local aura = info(move, INFO.AURA)
    for _, own in ipairs(FALLBACK.cards) do
      local test = rawget(_ENV, own.test)
      if type(test) == "function" and test(aura) == true then
        return own.layer
      end
    end
    return nil
  end

  -- A move whose own card is not on this screen is filled on the fallback card by its game fill, with the game aura
  -- fill's arguments; innermost (next to the game's fill), so every other wrapper sees it as the game's own fill.
  VRFW.host.on(VRFW.host.stem(), "UpdateAuraSkillDetailInfo", { id = "VictoryRoadDeluxe.skill_card_fallback",
    phase = "around", priority = math.huge,
    fn = function(nxt, move, ...)
      local card = own_card(move)
      local fill = rawget(_ENV, FALLBACK.fill)
      if card == nil or type(fill) ~= "function" or VRFW.host.menu_command(VRFW.commands.IS_EXIST_LAYER, card) == true
          or VRFW.host.menu_command(VRFW.commands.IS_EXIST_LAYER, FALLBACK.card) ~= true then
        return nxt(move, ...)
      end
      return fill(FALLBACK.card, move, ...)
    end })
end
