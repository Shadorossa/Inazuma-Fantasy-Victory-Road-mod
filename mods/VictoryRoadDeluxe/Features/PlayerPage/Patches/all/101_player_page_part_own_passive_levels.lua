-- lua_patch.scope: lazy

-- The player page piece «own_passive_levels» (plate).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_own_passive_levels(E)
  local C, Log, Exists, Opened, Ready, Cmd = E.C, E.Log, E.Exists, E.Opened, E.Ready, E.Cmd
-- A player whose own passive is a levels passive (VRFW passive engine: a Stack block of kind "levels",
-- CMND_VRFW_PASSIVE_LEVELS) shows, instead of the card's name band, effect text, icon tile and crest: the passive's icon
-- and name over an orange line, one slanted bar per level with the count of levels reached inside (the ways up' icon
-- and «1/2»; orange once reached), the effect of each level under its bar (green while it holds), and two columns, the
-- ways up («Sube», green) and the ways down («Se pierde», red), a row each: what it is on the left, what it does on the
-- right. Outside a match the bars show the start level; in a match his live level. The face and the slanted card stay.
-- Layers: the card's tile layer (gauge copies: the line, the icon's tile and icon, the bars and their icons) and its text
-- layer (value line cells), both in mods/VictoryRoadDeluxe/Features/OwnPassive/own_passive_card.toml; the sprites in
-- Features/OwnPassive/Images/OwnPassiveCard (texture 3); the numbers in player_page_layout.toml [plate.own_passive_card.levels].
  local G = VictoryRoadDeluxe.player_page   -- the page table of the block this piece joins
  G.OPL = {
    TILE = 3931496356 --[[victoryroaddeluxe_own_passive_card_level_tile]],
    TEXT = 2807157095 --[[victoryroaddeluxe_own_passive_card_level_text]],
    BAR_LIT = 907025887 --[[victoryroaddeluxe_own_passive_card_level_bar_lit]],
    BAR_OFF = 1081593345 --[[victoryroaddeluxe_own_passive_card_level_bar_off]],
    UNDERLINE = 2923895745 --[[victoryroaddeluxe_own_passive_card_level_underline]],
    TEXTS = {up = "VictoryRoadDeluxe.OwnPassiveLevelsUp", down = "VictoryRoadDeluxe.OwnPassiveLevelsDown",
      step = "VictoryRoadDeluxe.OwnPassiveLevelsStep", drop = "VictoryRoadDeluxe.OwnPassiveLevelsDrop"},
  }
  G.oplShown = G.oplShown or false     -- the panel's layers made visible since the panel was last placed or hidden

  -- The panel's numbers (player_page_layout.toml [plate.own_passive_card.levels]); nil on a host without them.
  local function Spec()
    local card = G.H.own_passive_card
    return card ~= nil and card.levels or nil
  end

  local function Command(...)
    return VRFW.host.command(...)
  end

  -- The text of key `key` ("<mod>.<key>") with {1}, {2}... filled from the arguments; "" when the key has no text.
  local function Text(key, ...)
    if type(key) ~= "string" or key == "" then
      return ""
    end
    return VRFW.text_fold.fill_template(VRFW.host.text(key), ...)
  end

  -- A number as the panel writes it: whole when it is whole, else with one decimal.
  local function Number(v)
    return v == math.floor(v) and string.format("%d", v) or string.format("%.1f", v)
  end

  --- G.own_passive_levels_read(hdl, display) -> the levels of player hdl's own passive (display: the card's display),
  --- nil when it is no levels passive: {top, level, icon, effect, amounts = {per level}, ups = {{text, step}},
  --- downs = {{text, to}}}.
  function G.own_passive_levels_read(hdl, display)
    if Spec() == nil or display == nil or display.passive == 0 then
      return nil
    end
    local r = table.pack(Command(VRFW.commands.VRFW_PASSIVE_LEVELS, display.passive, hdl))
    if r[1] ~= true or type(r[2]) ~= "number" or r[2] <= 0 then
      return nil
    end
    local out = {top = r[2], level = tonumber(r[3]) or 0, icon = r[4], effect = r[5], amounts = {}, ups = {}, downs = {}}
    local at = 7
    for k = 1, out.top do
      out.amounts[k] = tonumber(r[at]) or 0
      at = at + 1
    end
    for _, list in ipairs({out.ups, out.downs}) do
      local n = tonumber(r[at]) or 0
      at = at + 1
      for _ = 1, n do
        list[#list + 1] = {text = r[at], value = tonumber(r[at + 1]) or 0}
        at = at + 2
      end
    end
    return out
  end

  --- G.own_passive_levels_window(L, on): the card window's parts the panel replaces (its name band and element icon, its
  --- name, its effect text, its icon tile and icon) hidden while `on`; the name shown again otherwise (the card's fill
  --- sets the others each time).
  function G.own_passive_levels_window(L, on)
    local K = G.OPC
    Cmd(C.TEXT_VIS, L, K.NAME, not on, 0)
    if on then
      for _, m in ipairs({K.BAND, K.ELEMENT, K.TILE, K.ICON}) do
        Cmd(C.MESH, L, m, false, 0)
      end
      Cmd(C.TEXT_VIS, L, K.TEXT, false, 0)
    end
  end

  -- The pieces of the panel in drawing order: tiles {sprite or icon} and texts {text, style, left, cy, w}, each with its
  -- place in screen px.
  local function Pieces(levels, display, hdl)
    local P = Spec()
    local tiles, texts = {}, {}
    local function Tile(t) tiles[#tiles + 1] = t end
    local function Txt(text, style, left, cy, w) texts[#texts + 1] = {text = text, style = P.styles[style], left = left,
      cy = cy, w = w} end
    local left, right, H = P.left, P.right, P.header
    -- header: the passive's icon on its tile, its name, the orange line under the name
    local s = H.icon[3]
    Tile({atlas = VRFW.crc32(G.OPC.TILE_ATLAS), sprite = G.OPC.TILE_SPRITE, left = H.icon[1], top = H.icon[2], w = s, h = s})
    Tile({icon_of = {display = display, hdl = hdl}, left = H.icon[1] + H.icon_inset, top = H.icon[2] + H.icon_inset,
      w = s - 2 * H.icon_inset, h = s - 2 * H.icon_inset, above = true})
    Txt(display.name, "name", H.name[1], H.name[2], H.name[3])
    local u = H.underline
    Tile({atlas = VRFW.crc32(G.OPC.ATLAS), sprite = G.OPL.UNDERLINE, left = u[1], top = u[2], w = u[3], h = u[4]})
    -- one bar per level: the count reached inside with the ways up' icon, the effect under it
    local B, Colour = P.bars, P.colours
    local n = levels.top
    local bw = (right - left - B.gap * (n - 1)) / n
    local icon = nil
    if type(levels.icon) == "string" and levels.icon ~= "" then
      local has, atlas, sprite = Command(VRFW.commands.VRFW_IMAGE_ICON, levels.icon)
      if has == true and type(atlas) == "number" and type(sprite) == "number" then
        icon = {atlas = atlas, sprite = sprite}
      end
    end
    for k = 1, n do
      local x, lit = left + (k - 1) * (bw + B.gap), levels.level >= k
      local cx = x + bw / 2
      Tile({atlas = VRFW.crc32(G.OPC.ATLAS), sprite = lit and G.OPL.BAR_LIT or G.OPL.BAR_OFF, left = x, top = B.top, w = bw,
        h = B.height})
      if icon ~= nil then
        Tile({atlas = icon.atlas, sprite = icon.sprite, left = cx + B.icon_dx - B.icon / 2,
          top = B.top + (B.height - B.icon) / 2, w = B.icon, h = B.icon, above = true})
      end
      local count = string.format("%d/%d", math.min(levels.level, k), k)
      Txt(lit and count or (Colour.count_off .. count .. "[C]"), "count", cx + B.count_dx - B.count_w / 2, B.top + B.height / 2,
        B.count_w)
      local effect = Text(levels.effect, Number(levels.amounts[k] or 0))
      Txt((lit and Colour.effect_on or Colour.effect_off) .. effect .. "[C]", "effect", x, P.effect_y, bw)
    end
    -- the two columns: the ways up and the ways down, the title centred over each, a row per way
    local Q = P.columns
    local mid = (left + right) / 2
    local columns = {
      {x0 = left, x1 = mid - Q.gap / 2, title = G.OPL.TEXTS.up, colour = Colour.up, rows = levels.ups,
        result = function(row) return Text(G.OPL.TEXTS.step, Number(row.value)) end},
      {x0 = mid + Q.gap / 2, x1 = right, title = G.OPL.TEXTS.down, colour = Colour.down, rows = levels.downs,
        result = function(row) return Text(G.OPL.TEXTS.drop, Number(row.value)) end},
    }
    for _, col in ipairs(columns) do
      local w = col.x1 - col.x0
      Txt(col.colour .. Text(col.title) .. "[C]", "title", col.x0, Q.title_y, w)
      for i, row in ipairs(col.rows) do
        if i > P.max_rows then
          break
        end
        local cy = Q.row_y + (i - 1) * Q.row_pitch
        Txt(Text(row.text), "condition", col.x0 + Q.pad, cy, w - Q.result_w - Q.pad)
        Txt(col.colour .. col.result(row) .. "[C]", "result", col.x1 - Q.result_w, cy, Q.result_w)
      end
    end
    return tiles, texts
  end

  -- Shows icon source `icon_of` (the card's icon sources in their order: series, own, buff) on tile instance i.
  local function IconTile(i, t, first)
    for _, source in ipairs(G.OPC_ICON_SOURCES) do
      local atlas, sprite = source(t.icon_of.display, t.icon_of.hdl)
      if atlas ~= nil then
        atlas = type(atlas) == "string" and VRFW.crc32(atlas) or atlas
        G.gauge_tile(G.OPL.TILE, i, atlas, sprite, t.left, t.top, t.w, t.h, first)
        return true
      end
    end
    return false
  end

  -- Writes text piece `t` into text cell instance i: its style, its box w wide with its left at t.left, centred on t.cy.
  local function TextCell(i, t)
    local K, cell = G.OPC, Spec().cell
    local L = G.OPL.TEXT
    Cmd(VRFW.commands.TEXT_STYLE, L, i, K.VALUE_TEXT, VRFW.crc32(t.style))
    Cmd(C.NODE_SCALE, L, i, K.VALUE_TEXT, t.w, cell.height)
    Cmd(C.SET_TEXT, L, K.VALUE_TEXT, t.text, i)
    Cmd(C.SET_TEXT, L, K.VALUE_OTHER, "", i)
    Cmd(C.POS, L, t.left - cell.left, -(t.cy + cell.top - cell.height / 2), 0, i)
  end

  -- Hides instances from..count-1 of layer L.
  local function HideFrom(L, from, count)
    for i = from, count - 1 do
      if Opened(L, i) == true then
        Cmd(C.VIS, L, i, false)
      end
    end
  end

  -- The instance count of a panel layer (0 while it does not exist).
  local function Count(L)
    if not Exists(L) then
      return 0
    end
    return tonumber((Cmd(VRFW.commands.GET_CREATE_LAYER_NUM, L))) or 0
  end

  --- G.own_passive_levels_hide(): the panel's layers hidden (another page, a player without a levels passive).
  function G.own_passive_levels_hide()
    if not G.oplShown and G.oplPlaced == nil then
      return
    end
    G.oplShown, G.oplPlaced = false, nil
    for _, L in ipairs({G.OPL.TILE, G.OPL.TEXT}) do
      HideFrom(L, 0, Count(L))
    end
  end

  --- G.own_passive_levels_step(w): with the card's frame (w = the filled card): the panel placed once per fill, once
  --- every instance it uses is ready, and shown while the card shows; hidden otherwise.
  function G.own_passive_levels_step(w)
    local P = Spec()
    if P == nil or w == nil or w.levels == nil or not G.opcShown or not G.opcWindowShown then
      G.own_passive_levels_hide()
      return
    end
    local L1, L2 = G.OPL.TILE, G.OPL.TEXT
    local n1, n2 = Count(L1), Count(L2)
    if n1 == 0 or n2 == 0 then
      return
    end
    if w.oplPieces == nil then
      w.oplTiles, w.oplTexts = Pieces(w.levels, w.display, w.hdl)
      w.oplPieces = true
    end
    local tiles, texts = w.oplTiles, w.oplTexts
    local used1, used2 = math.min(#tiles, n1), math.min(#texts, n2)
    for i = 0, used1 - 1 do
      if not Ready(L1, i) then
        return
      end
    end
    for i = 0, used2 - 1 do
      if not Ready(L2, i) then
        return
      end
    end
    if G.oplPlaced ~= w then
      local priority = tonumber(Cmd(VRFW.commands.GET_DRAW_PRIORITY, G.OPC.WINDOW, 0)) or G.H.own_passive_card.min_priority
      for i = 0, used1 - 1 do
        local t, first = tiles[i + 1], not G.ready[L1 * 16 + i]
        if first then
          G.ready[L1 * 16 + i] = true
          Cmd(C.TRACE, G.PAGE, 0, L1, true)      -- in the page's frame, as the window
        end
        local drawn = true
        if t.icon_of ~= nil then
          drawn = IconTile(i, t, first)
        else
          G.gauge_tile(L1, i, t.atlas, t.sprite, t.left, t.top, t.w, t.h, first)
        end
        t.drawn = drawn
        Cmd(VRFW.commands.SET_DRAW_PRIORITY, L1, i, priority + (t.above and P.over_window + 1 or P.over_window), true)
      end
      for i = 0, used2 - 1 do
        if not G.ready[L2 * 16 + i] then
          G.ready[L2 * 16 + i] = true
          Cmd(C.TRACE, G.PAGE, 0, L2, true)
        end
        TextCell(i, texts[i + 1])
        Cmd(VRFW.commands.SET_DRAW_PRIORITY, L2, i, priority + P.over_window + 2, true)
      end
      HideFrom(L1, used1, n1)
      HideFrom(L2, used2, n2)
      G.oplPlaced, G.oplShown = w, false
      Log("PlayerPage own passive levels", w.levels.level .. "/" .. w.levels.top, #tiles, #texts)
    end
    if not G.oplShown then
      G.oplShown = true
      for i = 0, used1 - 1 do
        Cmd(C.VIS, L1, i, tiles[i + 1].drawn ~= false)
      end
      for i = 0, used2 - 1 do
        Cmd(C.VIS, L2, i, true)
      end
    end
  end

  -- The panel's layers hide with the card's when the host menu closes.
  G.OPC_LAYERS[#G.OPC_LAYERS + 1] = G.OPL.TILE
  G.OPC_LAYERS[#G.OPC_LAYERS + 1] = G.OPL.TEXT

  -- A setup of a panel layer puts its defaults back: the panel is placed again, or hidden again when not up.
  G.on_screen_setup.own_passive_levels = function(layer)
    if layer == G.OPL.TILE or layer == G.OPL.TEXT then
      G.oplPlaced, G.oplShown = nil, true
    end
  end
end
