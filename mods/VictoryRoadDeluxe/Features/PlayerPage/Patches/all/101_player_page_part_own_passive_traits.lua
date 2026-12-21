-- lua_patch.scope: lazy

-- The player page piece «own_passive_traits» (plate).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_own_passive_traits(E)
  local C, Log, Ready, Cmd = E.C, E.Log, E.Ready, E.Cmd
-- The trait cards of the own passive card (101_player_page_part_own_passive_card.lua): one slanted card per trait on the card's top
-- edge, side by side before the crest, each with the trait's icon and name (his archetype tags, G.character_tags: the
-- icon sprite and the text key of each). A card is two flat white shapes of the card's own atlas (a wedge, the slanted
-- left end, and a body) tinted with the same exact colour (CMND_SET_PRIM_COLOR), so it is one tone from edge to edge; the
-- colour goes against the ink: the icon and name take the theme's contrast colour ([contrast] ink_key of the layout) and the
-- card is dark under a light ink, light under a dark one (no theme: the card goes against the player's card plate). The cards are as wide as their content up to a maximum; a long text takes a
-- smaller style, then squeezes. Layers: the card's tile layer copies (wedge, body, icon per card) and text layer copy
-- (the names), Features/OwnPassive/own_passive_card.toml; the numbers: player_page_layout.toml [plate.own_passive_card.traits].
-- Event-driven: the traits are read when the card is filled (a player or page change, G.opc.traits) and the cards are
-- placed once per fill; a card with no traits, or a levels panel (no name band under them), shows none.
  local G = VictoryRoadDeluxe.player_page   -- the page table of the block this piece joins
  G.OPT = {
    TILE = VRFW.name_ids.victoryroaddeluxe_own_passive_card_trait_tile,
    TEXT = VRFW.name_ids.victoryroaddeluxe_own_passive_card_trait_text,
    TILES_PER_CARD = 3,         -- the tile instances a card takes at most: wedge, body, icon
    FRAME_MESH = VRFW.crc32("_hp_base01"),   -- the tile's frame quad, the mesh the colour goes to
  }
  G.otShown = G.otShown or false         -- the tab's layers made visible since the tab was last placed or hidden

  -- The cards' numbers (player_page_layout.toml [plate.own_passive_card.traits]); nil on a host without them.
  local function Spec()
    local card = G.H.own_passive_card
    return card ~= nil and card.traits or nil
  end

  --- G.own_passive_traits_read(hdl) -> the traits of player hdl, {{text = name ("" = none), icon = sprite crc or nil}} in
  --- declared order, at most the layout's `max`; nil for a player with none.
  function G.own_passive_traits_read(hdl)
    local P = Spec()
    if P == nil then
      return nil
    end
    local out = {}
    for _, tag in ipairs(G.character_tags(hdl)) do
      if #out >= P.max then
        break
      end
      local text = tag.key ~= "" and VRFW.host.text(tag.key) or ""
      local icon = tag.sprite ~= "" and VRFW.crc32(tag.sprite) or nil
      if text ~= "" or icon ~= nil then
        out[#out + 1] = {text = text, icon = icon}
      end
    end
    if #out == 0 then
      return nil
    end
    local fill, ink = G.own_passive_traits_colours(hdl)
    for _, t in ipairs(out) do
      t.fill, t.ink = fill, ink
    end
    return out
  end

  --- G.own_passive_traits_colours(hdl) -> fill, ink: the cards' colour and their icon and name ink ({r, g, b} 0..255).
  --- The ink is the menus' contrast colour (the served theme's palette key `ink_key`, layout [contrast]); the card goes
  --- against it, so any theme reads: a light ink gets the dark card, a dark ink the light card. Without a served theme
  --- the card goes against the player's card plate (a light plate gets the dark card, `plate_tone` of his card frame)
  --- and the ink is the rule's own `dark_ink` / `light_ink`. Read when the card is filled, never per frame.
  function G.own_passive_traits_colours(hdl)
    local R = Spec().contrast
    local r, g, b = VRFW.host.command(VRFW.commands.VRFW_THEME_COLOR, R.ink_key)
    local ink, dark_card = nil, nil
    if type(r) == "number" and type(g) == "number" and type(b) == "number" then
      ink = {r, g, b}
      dark_card = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255 >= R.threshold   -- a light ink: the card is dark
    else
      local frame = VRFW.card_style.card_frame(hdl) or G.H.own_passive_card.default_frame
      local tone = R.plate_tone[string.format("%02d", frame)] or R.unknown
      dark_card = (0.2126 * tone[1] + 0.7152 * tone[2] + 0.0722 * tone[3]) / 255 >= R.threshold
    end
    if dark_card then
      return R.dark, ink or R.dark_ink
    end
    return R.light, ink or R.light_ink
  end

  -- The cards' pieces for `traits` in screen px: tiles {sprite, atlas, rgb, left, top, w, h, above} (per card its wedge,
  -- its body, its icon) and texts {text, style, ink, left, cy, w}. The names are measured in the first style of the
  -- layout where the row fits the widest width; in the last one they are squeezed to fit. The row ends at `right`.
  local function Pieces(traits)
    local P, K = Spec(), G.OPC
    local cell = G.H.own_passive_card.text_cell
    local n = #traits
    local end_pad = P.slant / 2 + 2 * P.pad            -- a card's own width beside its content
    local names, fixed = {}, n * end_pad + (n - 1) * P.gap
    for i, t in ipairs(traits) do
      names[i] = t.text
      if t.icon ~= nil then
        fixed = fixed + P.icon + (names[i] ~= "" and P.icon_gap or 0)
      end
    end
    local room = P.max_width - fixed                           -- what the names may take
    local style, widths, total
    for _, S in ipairs(P.styles) do
      style, widths, total = S, {}, 0
      for i, name in ipairs(names) do
        local w = 0
        if name ~= "" then
          Cmd(VRFW.commands.TEXT_STYLE, G.OPT.TEXT, i - 1, K.VALUE_TEXT, VRFW.crc32(S.style))
          Cmd(C.NODE_SCALE, G.OPT.TEXT, i - 1, K.VALUE_TEXT, P.max_width, cell.height)   -- a wide box: nothing squeezed yet
          w = VRFW.text_fold.measure(G.OPT.TEXT, i - 1, K.VALUE_TEXT, name)
            or VRFW.text_fold.width(name, S.px * VRFW.text_fold.GLYPH_WIDTH)
        end
        widths[i] = w
        total = total + w
      end
      if total <= room then
        break
      end
    end
    if total > room and total > 0 then                         -- even the last style is too wide: its boxes squeeze it
      for i, w in ipairs(widths) do
        widths[i] = w * room / total
      end
      total = room
    end
    local atlas = VRFW.crc32(K.ATLAS)
    local wedge, flat = VRFW.crc32(P.sprites.wedge), VRFW.crc32(P.sprites.flat)
    local tiles, texts = {}, {}
    local function Tile(t) tiles[#tiles + 1] = t end
    local x = P.right - (fixed + total)                         -- the first card's left edge
    local cy = P.top + P.height / 2
    for i, t in ipairs(traits) do
      local icon_w = t.icon ~= nil and (P.icon + (names[i] ~= "" and P.icon_gap or 0)) or 0
      local card_w = end_pad + icon_w + widths[i]
      Tile({atlas = atlas, sprite = wedge, rgb = t.fill, left = x, top = P.top, w = P.slant, h = P.height})
      Tile({atlas = atlas, sprite = flat, rgb = t.fill, left = x + P.slant - P.overlap, top = P.top,
        w = card_w - P.slant + P.overlap, h = P.height})
      local cx = x + P.slant / 2 + P.pad
      if t.icon ~= nil then
        Tile({atlas = G.TX_T1101, sprite = t.icon, rgb = t.ink, left = cx, top = cy - P.icon / 2, w = P.icon, h = P.icon,
          above = true})
        cx = cx + P.icon + (names[i] ~= "" and P.icon_gap or 0)
      end
      if names[i] ~= "" then
        texts[#texts + 1] = {text = names[i], style = style.style, ink = t.ink, left = cx, cy = cy, w = widths[i] + P.text_slack}
      end
      x = x + card_w + P.gap
    end
    return tiles, texts
  end

  --- G.own_passive_traits_hide(): the cards' layers hidden (another page, a card without traits).
  function G.own_passive_traits_hide()
    if not G.otShown and G.otPlaced == nil then
      return
    end
    G.otShown, G.otPlaced = false, nil
    for _, L in ipairs({G.OPT.TILE, G.OPT.TEXT}) do
      G.own_passive_hide_from(L, 0, G.own_passive_layer_count(L))
    end
  end

  --- G.own_passive_traits_step(w): with the card's frame (w = the filled card): the cards placed once per fill, once every
  --- instance it uses is ready, and shown while the card shows; hidden otherwise. Placed and up it makes no engine call.
  function G.own_passive_traits_step(w)
    local P = Spec()
    if P == nil or w == nil or w.traits == nil or not G.opcShown or not G.opcWindowShown then
      G.own_passive_traits_hide()
      return
    end
    if G.otPlaced == w and G.otShown then
      return
    end
    local L1, L2 = G.OPT.TILE, G.OPT.TEXT
    local n1, n2 = G.own_passive_layer_count(L1), G.own_passive_layer_count(L2)
    if n1 < G.OPT.TILES_PER_CARD or n2 == 0 then
      return
    end
    if w.otTraits == nil then
      w.otTraits = {table.unpack(w.traits, 1, math.min(#w.traits, n2, math.floor(n1 / G.OPT.TILES_PER_CARD)))}
    end
    local icons = 0
    for _, t in ipairs(w.otTraits) do
      icons = icons + (t.icon ~= nil and 1 or 0)
    end
    local want1, want2 = 2 * #w.otTraits + icons, #w.otTraits   -- the instances the cards use (a wedge and a body each, the icons; a name each)
    for i = 0, want1 - 1 do
      if not Ready(L1, i) then
        return
      end
    end
    for i = 0, want2 - 1 do
      if not Ready(L2, i) then
        return
      end
    end
    if w.otTiles == nil then
      w.otTiles, w.otTexts = Pieces(w.otTraits)
    end
    local tiles, texts = w.otTiles, w.otTexts
    local used1, used2 = #tiles, #texts
    if G.otPlaced ~= w then
      local priority = tonumber(Cmd(VRFW.commands.GET_DRAW_PRIORITY, G.OPC.WINDOW, 0)) or G.H.own_passive_card.min_priority
      for i = 0, used1 - 1 do
        local t, first = tiles[i + 1], not G.ready[L1 * 16 + i]
        if first then
          G.ready[L1 * 16 + i] = true
          Cmd(C.TRACE, G.PAGE, 0, L1, true)      -- in the page's frame, as the window
        end
        G.gauge_tile(L1, i, t.atlas, t.sprite, t.left, t.top, t.w, t.h, first)
        -- The exact colour on the tile's frame quad (the shapes are white; the icons are white glyphs).
        Cmd(VRFW.commands.SET_PRIM_COLOR, L1, i, G.OPT.FRAME_MESH, t.rgb[1] / 255, t.rgb[2] / 255, t.rgb[3] / 255)
        Cmd(VRFW.commands.SET_DRAW_PRIORITY, L1, i, priority + (t.above and P.over_window + 1 or P.over_window), true)
      end
      for i = 0, used2 - 1 do
        if not G.ready[L2 * 16 + i] then
          G.ready[L2 * 16 + i] = true
          Cmd(C.TRACE, G.PAGE, 0, L2, true)
        end
        G.own_passive_text_cell(L2, i, texts[i + 1])
        local ink = texts[i + 1].ink
        Cmd(VRFW.commands.TEXT_COLOUR, L2, i, G.OPC.VALUE_TEXT, true, VRFW.text_colour(ink[1] * 65536 + ink[2] * 256 + ink[3]))
        Cmd(VRFW.commands.SET_DRAW_PRIORITY, L2, i, priority + P.over_window + 2, true)
      end
      G.own_passive_hide_from(L1, used1, n1)
      G.own_passive_hide_from(L2, used2, n2)
      G.otPlaced, G.otShown = w, false
      Log("PlayerPage own passive traits", #w.otTraits, used1, used2)
    end
    if not G.otShown then
      G.otShown = true
      for i = 0, used1 - 1 do
        Cmd(C.VIS, L1, i, true)
      end
      for i = 0, used2 - 1 do
        Cmd(C.VIS, L2, i, true)
      end
    end
  end

  -- The cards' layers hide with the card's when the host menu closes.
  G.OPC_LAYERS[#G.OPC_LAYERS + 1] = G.OPT.TILE
  G.OPC_LAYERS[#G.OPC_LAYERS + 1] = G.OPT.TEXT

  -- A setup of a card layer puts its defaults back: the cards are placed again, or hidden again when not up.
  G.on_screen_setup.own_passive_traits = function(layer)
    if layer == G.OPT.TILE or layer == G.OPT.TEXT then
      G.otPlaced, G.otShown = nil, true
    end
  end
end
