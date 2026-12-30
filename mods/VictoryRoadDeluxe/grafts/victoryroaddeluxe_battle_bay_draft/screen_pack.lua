-- The Draft screen's pack opening: five candidates (players, or special tactics once every player is drafted) dealt face
-- down on a light panel under a navy header with the round, turned one by one with a white flash, a glow in their rarity
-- colour, the game's card shine and four-point stars (the best card last, holographic), then picked.

-- The look of [config.draft.pack]: part 0 (timings, sizes, sounds), 1 (effects), 2 (rarity glows), each its key order.
local PACK_PARTS = {
  [0] = {"intro", "deal", "deal_stagger", "flip", "settle", "flash", "gap", "suspense", "outro", "dim", "scale", "spacing",
         "se_open", "se_deal", "se_reveal", "se_best"},
  {"panel_alpha", "panel_margin", "header_height", "glow_alpha", "gold_alpha", "shine", "shine_alpha", "holo_alpha", "stars",
   "stars_best", "star_life", "star_size", "star_reach"},
}

function VictoryRoadDeluxe.battle_bay_draft_pack_look()
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  if P.loaded then
    return
  end
  P.loaded = true
  P.ART_CARD = VRFW.crc32(VRFW.atlases.CARD_BASES)
  P.ART_STAR, P.ART_STAR_BEST = VRFW.crc32(P.STAR_ATLAS), VRFW.crc32(P.STAR_BEST_ATLAS)
  for part = 0, 1 do
    local r = table.pack(VRFW.host.command(P.CMD, part))
    if r[1] ~= true then
      VictoryRoadDeluxe.battle_bay_draft_log("pack look: defaults for part " .. part .. " (no CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_PACK answer)")
    else
      for i, k in ipairs(PACK_PARTS[part]) do
        if type(r[i + 1]) == "number" then
          P[k] = r[i + 1]
        end
      end
    end
  end
  local g = table.pack(VRFW.host.command(P.CMD, 2))
  if g[1] == true and type(g[2]) == "number" and g[2] > 0 then
    P.rarity_glow = {}
    for i = 1, g[2] do
      P.rarity_glow[i] = g[i + 2]
    end
  end
  -- part 3: the crc32 of each pick kind whose cards show their name under them ([config.draft.pack] captions)
  local cap = table.pack(VRFW.host.command(P.CMD, 3))
  if cap[1] == true then
    P.captions = {}
    for i = 2, cap.n do
      P.captions[VRFW.ids.unsigned(cap[i])] = true -- the command answer may come back signed
    end
  else
    VictoryRoadDeluxe.battle_bay_draft_log("pack look: every pick kind shows its names (no CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_PACK answer for part 3)")
  end
  VictoryRoadDeluxe.battle_bay_draft_log("pack look", P.intro, P.flip, P.gap, P.dim, P.scale, P.spacing, P.shine, #P.rarity_glow)
end

function VictoryRoadDeluxe.battle_bay_draft_pack_frames(sec)
  return math.max(1, math.floor(sec * VictoryRoadDeluxe.battle_bay_draft_pack.FPS + 0.5))
end

local function clamp01(u)
  if u < 0 then
    return 0
  elseif u > 1 then
    return 1
  end
  return u
end

local function ease_out_cubic(u)
  u = 1 - clamp01(u)
  return 1 - u * u * u
end

local function ease_out_back(u)
  u = clamp01(u) - 1
  local c = 1.70158
  return 1 + (c + 1) * u * u * u + c * u * u
end

function VictoryRoadDeluxe.battle_bay_draft_pack_se(id)
  if type(id) == "number" and id ~= 0 then
    VRFW.host.command(VictoryRoadDeluxe.battle_bay_draft_pack.SE, id)
  end
end

-- A quad of the pack at (x, y) screen px, w x h, sprite `spr` of atlas `atlas` (default: the pack's swatches), alpha a.
function VictoryRoadDeluxe.battle_bay_draft_pack_quad(i, x, y, w, h, spr, a, atlas)
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  if a <= 0.001 or w <= 0.5 or h <= 0.5 then
    funcLuaMenuCommand(P.VISIBLE, P.QUAD, i, false)
    return
  end
  VictoryRoadDeluxe.battle_bay_draft_quad_draw(P.QUAD, P.spr, i, x, y, w, h, spr, math.min(1, a), atlas)
end

function VictoryRoadDeluxe.battle_bay_draft_pack_quad_off(i)
  VictoryRoadDeluxe.battle_bay_draft_pack_quad(i, 0, 0, 0, 0, VictoryRoadDeluxe.battle_bay_draft_pack.COL_DIM, 0)
end

-- Text instance i: `s` at (x, y), centred (or from its left edge with a left-aligned style), scale, alpha, style.
function VictoryRoadDeluxe.battle_bay_draft_pack_text(i, s, x, y, scale, a, style)
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  if s == nil or s == "" or a <= 0.001 then
    funcLuaMenuCommand(P.VISIBLE, P.TXT, i, false)
    return
  end
  style = style or P.STYLE
  local pk = VictoryRoadDeluxe.battle_bay_draft.pk
  funcLuaMenuCommand(P.VISIBLE, P.TXT, i, true)
  funcLuaMenuCommand(P.POS, P.TXT, x, -y, 0, i)
  funcLuaMenuCommand(P.SCALE, P.TXT, scale, scale, 1, i)
  local shown = tostring(style) .. ":" .. s
  if pk == nil or pk.texts[i] ~= shown then
    VictoryRoadDeluxe.battle_bay_draft_text_set(P.TXT, i, s, style)
    if pk ~= nil then
      pk.texts[i] = shown
    end
  end
  funcLuaMenuCommand(P.TEXT_ALPHA, P.TXT, i, P.TXT_ON, a)
end

-- every quad and text of the pack hidden
function VictoryRoadDeluxe.battle_bay_draft_pack_hide_all()
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  for i = 0, P.N_QUAD - 1 do
    VRFW.host.menu_command(P.VISIBLE, P.QUAD, i, false)
  end
  for i = 0, P.N_TXT - 1 do
    VRFW.host.menu_command(P.VISIBLE, P.TXT, i, false)
  end
  for i = 0, P.N_CREST - 1 do
    VRFW.host.menu_command(P.VISIBLE, P.CREST, i, false)
  end
end

-- a name's estimated width in px at scale 1
function VictoryRoadDeluxe.battle_bay_draft_pack_name_width(s)
  local units = 0
  for ch in s:gmatch("[^\128-\191][\128-\191]*") do
    units = units + (#ch >= 3 and 2 or 1)
  end
  return units * VictoryRoadDeluxe.battle_bay_draft_pack.GLYPH
end

-- Returns the row under card c, whose card centre is x.
function VictoryRoadDeluxe.battle_bay_draft_pack_row(c, x)
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  local w = VictoryRoadDeluxe.battle_bay_draft_pack_name_width(c.name)
  local row = P.spacing - P.ROW_MARGIN
  local room = c.crest and (row - P.ROW_CREST - P.ROW_GAP) or row
  c.ns = math.max(P.NAME_MIN, math.min(P.NAME_SCALE, room / math.max(1, w)))
  c.nx = x
  if c.crest then
    local nw = w * c.ns
    local left = x - (P.ROW_CREST + P.ROW_GAP + nw) / 2
    c.cx = left + P.ROW_CREST / 2
    c.nx = left + P.ROW_CREST + P.ROW_GAP + nw / 2
  end
end

-- Returns card c's crest at the start of a pack.
function VictoryRoadDeluxe.battle_bay_draft_pack_crest(c, x, y)
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  local i = c.i
  local team = c.team or 0
  local has, icon = false, 0
  if team ~= 0 and VRFW.team ~= nil then
    has, icon = VRFW.host.command(VRFW.team.TEAM_INFO, team, 6, 0)
  end
  c.crest = has == true and (icon or 0) ~= 0
  VictoryRoadDeluxe.battle_bay_draft_pack_row(c, x)
  funcLuaMenuCommand(P.VISIBLE, P.CREST, i, false)
  if not c.crest then
    VRFW.paint.off(P.CREST, i, P.CREST_PAINT)
    if VRFW.team ~= nil then
      VRFW.team.emblem_reset(P.CREST, i, P.crests)
    end
    return
  end
  local s = P.ROW_CREST / P.CREST_PX
  local px = c.cx - P.CREST_CX * s
  VRFW.paint.on(P.CREST, i, P.CREST_PAINT, function(layer, inst)
    VictoryRoadDeluxe.battle_bay_draft_pack_crest_paint(layer, inst, team, s, px, -y)
  end)
  c.ca = 0
end

-- Paints crest instance inst of the pack: the row's meshes and texts hidden, its scale and place, the team's emblem.
function VictoryRoadDeluxe.battle_bay_draft_pack_crest_paint(layer, inst, team, s, x, y)
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  for _, m in ipairs(P.CREST_HIDE) do
    funcLuaMenuCommand(P.MESH_VISIBLE, layer, m, false, inst)
  end
  funcLuaMenuCommand(P.TEXT_VISIBLE, layer, P.TXT_ON, false, inst)
  funcLuaMenuCommand(P.TEXT_VISIBLE, layer, P.TXT_OFF, false, inst)
  funcLuaMenuCommand(P.SCALE, layer, s, s, 1, inst)
  funcLuaMenuCommand(P.POS, layer, x, y, 0, inst)
  VRFW.team.emblem(layer, inst, team, P.crests)
end

-- Shows card c's crest at alpha a, as its name.
function VictoryRoadDeluxe.battle_bay_draft_pack_crest_show(c, a)
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  if not c.crest or c.ca == a then
    return
  end
  if a <= 0.001 then
    funcLuaMenuCommand(P.VISIBLE, P.CREST, c.i, false)
    c.ca = 0
    return
  end
  if c.ca == 0 then
    funcLuaMenuCommand(P.VISIBLE, P.CREST, c.i, true)
  end
  funcLuaMenuCommand(P.MODEL_ALPHA, P.CREST, c.i, 0, a)
  c.ca = a
end

-- The draw priority of pack quad i (OnSetupLayer and OnOpenLayer): the darkness, the panel, its header, the glows, the
-- cards (CARD_PRIO), the flashes, the shines, the stars, the screen tint.
function VictoryRoadDeluxe.battle_bay_draft_pack_quad_priority(i)
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  if i == P.I_DIM then
    return P.PRIO_DIM
  elseif i == P.I_PANEL then
    return P.PRIO_PANEL
  elseif i == P.I_HEADER then
    return P.PRIO_HEADER
  elseif i < P.I_FLASH then
    return P.PRIO_GLOW
  elseif i < P.I_SCREEN then
    return P.PRIO_FLASH
  elseif i == P.I_SCREEN then
    return P.PRIO_SCREEN
  end
  return P.PRIO_FX
end

-- Sets the draw priorities of the pack layers (OnSetupLayer and OnOpenLayer).
function VictoryRoadDeluxe.battle_bay_draft_pack_priority(layer, i)
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  local prio = P.PRIO_TEXT
  if layer == P.CREST then
    if VRFW.team ~= nil then
      VRFW.team.emblem_forget(layer, i, P.crests)
    end
  elseif layer == P.QUAD then
    prio = VictoryRoadDeluxe.battle_bay_draft_pack_quad_priority(i)
    funcLuaMenuCommand(P.SPRITE, layer, P.ART, P.COL_DIM, P.NODE_QUAD, 0, i)
    P.spr[i] = P.ART .. ":" .. P.COL_DIM
  end
  funcLuaMenuCommand(P.PRIO, layer, i, prio, true)
  funcLuaMenuCommand(P.VISIBLE, layer, i, false)
end

-- The panel's geometry for the pack's cards: centre y, height, top, left, width.
function VictoryRoadDeluxe.battle_bay_draft_pack_band()
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  local pk = VictoryRoadDeluxe.battle_bay_draft.pk
  local h = (pk and pk.h or P.CARD_H) * (pk and pk.s or P.scale) + P.PANEL_ROOM
  return P.CY, h, P.CY - h / 2, P.panel_margin, P.SCREEN_W - 2 * P.panel_margin
end

function VictoryRoadDeluxe.battle_bay_draft_pack_spot(i, n)
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  return P.CX + (i - (n - 1) / 2) * P.spacing, P.CY + P.CARDS_DY
end

-- ------------------------------------------------------------------------------------------------ card kinds

-- A pack's cards are player cards (layer B.CARD) or tactic plates (layer B.TACTIC from instance TACTIC_PACK): each kind
-- places an instance, shows its back or its face and gives its size at scale 1.
local Kinds = {}

Kinds.player = {
  layer = function(c)
    return VictoryRoadDeluxe.battle_bay_draft.CARD, c.i
  end,
  place = function(c, x, y, sx, sy)
    local B = VictoryRoadDeluxe.battle_bay_draft
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, B.CARD, x, -y, 0, c.i)
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_INDEX_LOCAL_SCALE@, B.CARD, c.i, math.max(0.001, sx), math.max(0.001, sy))
  end,
  ready = function(c)
    local B = VictoryRoadDeluxe.battle_bay_draft
    return B.ready[B.CARD .. ":" .. c.i] == true
  end,
  back = function(c)
    VictoryRoadDeluxe.battle_bay_draft_empty_card(VictoryRoadDeluxe.battle_bay_draft.CARD, c.i, nil, true)
  end,
  face = function(c)
    VictoryRoadDeluxe.battle_bay_draft_filled_card(VictoryRoadDeluxe.battle_bay_draft.CARD, c.i, c.param, c.pos)
  end,
  late_face = function(c)
    VictoryRoadDeluxe.battle_bay_draft_rehide(VictoryRoadDeluxe.battle_bay_draft.CARD, c.i) -- a late face load must not show through the back
  end,
}

Kinds.tactic = {
  layer = function(c)
    local B = VictoryRoadDeluxe.battle_bay_draft
    return B.TACTIC, B.TACTIC_PACK + c.i
  end,
  place = function(c, x, y, sx, sy)
    local B = VictoryRoadDeluxe.battle_bay_draft
    local i = B.TACTIC_PACK + c.i
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, B.TACTIC, x, -y, 0, i)
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_INDEX_LOCAL_SCALE@, B.TACTIC, i, math.max(0.001, sx), math.max(0.001, sy))
  end,
  ready = function(c)
    local B = VictoryRoadDeluxe.battle_bay_draft
    return B.ready[B.TACTIC .. ":" .. (B.TACTIC_PACK + c.i)] == true
  end,
  back = function(c)
    VictoryRoadDeluxe.battle_bay_draft_tactic_plate(VictoryRoadDeluxe.battle_bay_draft.TACTIC_PACK + c.i, 0)
  end,
  face = function(c)
    VictoryRoadDeluxe.battle_bay_draft_tactic_plate(VictoryRoadDeluxe.battle_bay_draft.TACTIC_PACK + c.i, c.param)
  end,
  late_face = function()
  end,
}

local function kind_of(pk)
  return Kinds[pk and pk.kind or "player"]
end

function VictoryRoadDeluxe.battle_bay_draft_pack_card(c, x, y, sx, sy)
  kind_of(VictoryRoadDeluxe.battle_bay_draft.pk).place(c, x, y, sx, sy)
end

function VictoryRoadDeluxe.battle_bay_draft_pack_alpha(c, a)
  local layer, i = kind_of(VictoryRoadDeluxe.battle_bay_draft.pk).layer(c)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_MODEL_ALPHA@, layer, i, 0, a)
end

function VictoryRoadDeluxe.battle_bay_draft_pack_face(c, state)
  local kind = kind_of(VictoryRoadDeluxe.battle_bay_draft.pk)
  if c.state == state or not kind.ready(c) then
    return
  end
  c.state = state
  local layer, i = kind.layer(c)
  if state == "none" then
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, layer, i, false)
  elseif state == "back" then
    kind.back(c)
  else
    kind.face(c)
  end
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_MODEL_ALPHA@, layer, i, 0, 1)
end

-- The glow swatch of a rarity (the lowest listed for a lower one, the highest for a higher one).
function VictoryRoadDeluxe.battle_bay_draft_pack_rarity_glow(rarity)
  local list = VictoryRoadDeluxe.battle_bay_draft_pack.rarity_glow
  return list[math.max(1, math.min(#list, (rarity or 0) + 1))]
end

-- Each card's stars from the shared star quads: the best card first, then the others while quads are left.
local function share_stars(pk)
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  local next_quad = P.I_STAR
  local order = {}
  if pk.best then
    order[1] = pk.best
  end
  for k = 1, pk.n do
    if k ~= pk.best then
      order[#order + 1] = k
    end
  end
  for _, k in ipairs(order) do
    local want = math.floor(k == pk.best and P.stars_best or P.stars)
    local c = pk.cards[k]
    c.star0, c.stars = next_quad, math.max(0, math.min(want, P.I_STAR + P.N_STAR - next_quad))
    next_quad = next_quad + c.stars
  end
end

-- The best card: the only one of the highest rarity, turned last.
local function turn_order(pk)
  for k = 1, pk.n do
    pk.order[k] = k
  end
  table.sort(pk.order, function(a, b)
    local ra, rb = pk.cards[a].rarity, pk.cards[b].rarity
    if ra ~= rb then
      return ra < rb
    end
    return a < b
  end)
  if pk.n >= 2 then
    local last, prev = pk.cards[pk.order[pk.n]], pk.cards[pk.order[pk.n - 1]]
    if last.rarity > prev.rarity then
      pk.best = pk.order[pk.n]
    end
  end
end

-- The frame plan: the deal of every card, then the turns, the best card after a pause.
local function frame_plan(pk)
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  local F = VictoryRoadDeluxe.battle_bay_draft_pack_frames
  local intro, deal, stag = F(P.intro), F(P.deal), F(P.deal_stagger)
  local gap = F(P.gap)
  pk.intro = intro
  for k = 1, pk.n do
    pk.cards[k].deal = intro + (k - 1) * stag
  end
  local t = intro + (pk.n - 1) * stag + deal + F(P.PAUSE)
  for r, k in ipairs(pk.order) do
    if k == pk.best then
      t = t + F(P.suspense)
    end
    pk.cards[k].turn = t
    if r < pk.n then
      t = t + gap
    end
  end
  pk.dealLen, pk.flip, pk.settle, pk.flash = deal, F(P.flip), F(P.settle), F(P.flash)
  pk.shine, pk.starLife = F(P.shine), F(P.star_life)
  pk.done = t + pk.flip + math.max(pk.settle, pk.shine, pk.starLife)
end

-- Starts a pack of `cards` ({ param, rarity, name, pos, team }) of `kind` ("player" / "tactic") under `title`.
function VictoryRoadDeluxe.battle_bay_draft_pack_open(kind, cards, title)
  local B, P = VictoryRoadDeluxe.battle_bay_draft, VictoryRoadDeluxe.battle_bay_draft_pack
  VictoryRoadDeluxe.battle_bay_draft_pack_look()
  if B.pk ~= nil then
    VictoryRoadDeluxe.battle_bay_draft_pack_end()
  end
  local n = #cards
  local tactic = kind == "tactic"
  -- the name under each card only for the kinds [config.draft.pack] captions lists (a tactic plate writes its own name)
  local caption = P.captions == nil or P.captions[VRFW.ids.unsigned(VRFW.crc32(kind))] == true
  local pk = {kind = kind, cards = {}, order = {}, f = 0, phase = "anim", texts = {}, best = nil, n = n, title = title,
              w = tactic and P.TACTIC_W or P.CARD_W, h = tactic and P.TACTIC_H or P.CARD_H,
              s = tactic and math.min(P.scale, (P.spacing - P.ROW_MARGIN) / P.TACTIC_W) or P.scale}
  B.pk = pk
  for i = 0, n - 1 do
    local src = cards[i + 1]
    local c = {i = i, param = src.param, pos = src.pos, team = src.team, rarity = src.rarity or 0, name = caption and src.name or "",
               state = nil}
    pk.cards[i + 1] = c
    local cx, cy = VictoryRoadDeluxe.battle_bay_draft_pack_spot(i, n)
    if tactic then
      c.crest = false
      VictoryRoadDeluxe.battle_bay_draft_pack_row(c, cx)
    else
      VictoryRoadDeluxe.battle_bay_draft_pack_crest(c, cx, cy + pk.h / 2 * pk.s + P.ROW_Y)
    end
  end
  turn_order(pk)
  frame_plan(pk)
  share_stars(pk)
  pk.cur = nil
  for i = 0, P.N_QUAD - 1 do
    pcall(VictoryRoadDeluxe.battle_bay_draft_pack_priority, P.QUAD, i)
  end
  local kindDef = Kinds[kind]
  for k = 1, n do
    local layer, i = kindDef.layer(pk.cards[k])
    funcLuaMenuCommand(@crc:CMND_SET_DRAW_PRIORITY@, layer, i, P.CARD_PRIO, true)
    VictoryRoadDeluxe.battle_bay_draft_pack_face(pk.cards[k], "none")
  end
  VictoryRoadDeluxe.battle_bay_draft_pack_se(P.se_open)
  VictoryRoadDeluxe.battle_bay_draft_log("pack", kind, B.k, "cards", n, "best", tostring(pk.best and pk.cards[pk.best].param), "frames", pk.done)
  VictoryRoadDeluxe.battle_bay_draft_pack_render(false)
end

-- Starts a new pack for the current player candidates (B.cands).
function VictoryRoadDeluxe.battle_bay_draft_pack_start()
  local B, P = VictoryRoadDeluxe.battle_bay_draft, VictoryRoadDeluxe.battle_bay_draft_pack
  local cards = {}
  for i, p in ipairs(B.cands) do
    local ok, r = VRFW.host.command(P.CHARA_INFO, p.param, 8)
    local ok2, name = VRFW.host.command(P.CHARA_INFO, p.param, 0)
    cards[i] = {param = p.param, pos = p.pos, team = p.team, rarity = (ok and type(r) == "number") and r or 0,
                name = (ok2 and type(name) == "string") and name or ""}
  end
  for i = #B.cands, B.N_CANDS - 1 do
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.CARD, i, false)
  end
  local rec = B.slots[B.k + 1]
  local title = rec ~= nil and VictoryRoadDeluxe.battle_bay_draft_round_title(B.TXT_PICK_POS[rec.pos or 0],
    VictoryRoadDeluxe.battle_bay_draft_filled() + 1, #B.slots) or ""
  if B.captain then
    title = VictoryRoadDeluxe.battle_bay_draft_round_title(B.TXT_PICK_CAPTAIN, 1, #B.slots)
  end
  VictoryRoadDeluxe.battle_bay_draft_pack_open("player", cards, title)
end

-- the title of a round: «<prompt>    <round> / <rounds>»
function VictoryRoadDeluxe.battle_bay_draft_round_title(text, round, rounds)
  return string.format("%s    %d / %d", VictoryRoadDeluxe.battle_bay_draft_text(text), round, rounds)
end

-- The panel, its header and the round's title at intro progress u.
local function render_panel(pk, u)
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  local cy, bh, btop, left, width = VictoryRoadDeluxe.battle_bay_draft_pack_band()
  local h = bh * u
  local top = cy - h / 2
  VictoryRoadDeluxe.battle_bay_draft_pack_quad(P.I_DIM, P.CX, P.CY, P.SCREEN_W + P.BLEED, P.SCREEN_H + P.BLEED, P.COL_DIM, P.dim * u)
  VictoryRoadDeluxe.battle_bay_draft_pack_quad(P.I_PANEL, left + width / 2, cy, width, h, P.COL_PANEL, P.panel_alpha * u)
  local hh = math.min(P.header_height, h)
  VictoryRoadDeluxe.battle_bay_draft_pack_quad(P.I_HEADER, left + width / 2, top + hh / 2, width, hh, P.COL_HEADER, u)
  VictoryRoadDeluxe.battle_bay_draft_pack_text(P.T_TITLE, pk.title, left + P.TITLE_X + P.TEXT_HALF * P.TITLE_SCALE,
                                               top + hh / 2, P.TITLE_SCALE, u, P.STYLE_TITLE)
  return btop, bh
end

-- The game's card shine (helper_ef01; the best card's holographic basara_ef01) over card c: one sweep after its turn,
-- the best card's holo breathing on while the pick waits.
local function render_shine(pk, c, best, tf, gx, gy, cw, ch)
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  local a = 0
  local u = 0
  if tf ~= nil and tf >= 0 and tf < pk.shine then
    u = tf / pk.shine
    a = math.sin(math.pi * u) * (best and P.holo_alpha or P.shine_alpha)
  elseif best and tf ~= nil and tf >= pk.shine then
    a = P.holo_alpha * P.HOLO_REST * (0.75 + 0.25 * math.sin(pk.f * P.HOLO_SPEED))
    u = 0.5
  end
  local dx = (u - 0.5) * cw * P.SHINE_DRIFT
  VictoryRoadDeluxe.battle_bay_draft_pack_quad(P.I_SHINE + c.i, gx + dx, gy, cw, ch, best and P.SPR_HOLO or P.SPR_SHINE, a,
                                               P.ART_CARD)
end

-- Card c's four-point stars (the game's sparkle; gold for the best card) drifting out of it after its turn.
local function render_stars(pk, c, best, tf, gx, gy)
  local P = VictoryRoadDeluxe.battle_bay_draft_pack
  for s = 0, c.stars - 1 do
    local q = c.star0 + s
    local u = tf ~= nil and tf >= 0 and tf / pk.starLife or 1
    if u >= 1 then
      VictoryRoadDeluxe.battle_bay_draft_pack_quad_off(q)
    else
      -- a fixed spread per star (golden angle), not random: the same pack looks the same
      local ang = (c.i * P.STAR_SEED + s) * P.GOLDEN_ANGLE
      local reach = P.star_reach * (P.STAR_NEAR + (1 - P.STAR_NEAR) * ((s * P.STAR_SPREAD) % 1)) * ease_out_cubic(u)
      local size = P.star_size * (best and P.STAR_BEST_GROW or 1) * (1 - 0.4 * u)
      VictoryRoadDeluxe.battle_bay_draft_pack_quad(q, gx + math.cos(ang) * reach * P.STAR_WIDE, gy + math.sin(ang) * reach - u * P.STAR_RISE,
        size, size, best and P.SPR_STAR_BEST or P.SPR_STAR, 1 - u, best and P.ART_STAR_BEST or P.ART_STAR)
    end
  end
end

-- One card of the pack at frame pk.f.
local function render_card(pk, c, quiet)
  local B, P = VictoryRoadDeluxe.battle_bay_draft, VictoryRoadDeluxe.battle_bay_draft_pack
  local f, S = pk.f, pk.s
  local x, y = VictoryRoadDeluxe.battle_bay_draft_pack_spot(c.i, pk.n)
  local best = c == pk.cards[pk.best or 0]
  local want, sx, sy, cx, cyy = "none", S, S, x, y
  local glow, flash, screen = 0, 0, 0
  local tf = nil
  if f >= c.deal then
    want = "back"
    local d = (f - c.deal) / pk.dealLen
    if d < 1 then
      local e = ease_out_cubic(d)
      cx = P.CX + (x - P.CX) * e
      cyy = P.DEAL_FROM_Y + (y - P.DEAL_FROM_Y) * e
      local s = S * (0.55 + 0.45 * ease_out_back(d))
      sx, sy = s, s
    elseif f < c.turn and best and f >= c.turn - VictoryRoadDeluxe.battle_bay_draft_pack_frames(P.suspense) then
      -- the best card throbs while it waits
      local w = 1 + 0.05 * math.sin((f - c.turn) * 0.9)
      sx, sy = S * w, S * w
      glow = 0.5 * clamp01(1 - (c.turn - f) / VictoryRoadDeluxe.battle_bay_draft_pack_frames(P.suspense))
    end
    if c.deal == f and not quiet then
      VictoryRoadDeluxe.battle_bay_draft_pack_se(P.se_deal)
    end
  end
  if f >= c.turn then
    local v = (f - c.turn) / pk.flip
    local over = best and P.OVER_BEST or P.OVER
    if v < 1 then
      local o = v < 0.5 and (1 + 0.12 * v) or (1 + over * (2 * v - 1))
      sx = S * math.abs(math.cos(math.pi * v)) * o
      sy = S * o
      if v >= 0.5 then
        want = "face"
      end
    else
      want = "face"
      local w = (f - c.turn - pk.flip) / pk.settle
      local o = 1 + over * (1 - ease_out_cubic(w))
      sx, sy = S * o, S * o
    end
    if want == "face" then
      tf = f - (c.turn + math.floor(pk.flip / 2))
      flash = 0.9 * (1 - clamp01(tf / pk.flash)) ^ 2
      glow = clamp01(tf / 12)
      if best then
        screen = P.SCREEN_ALPHA * (1 - clamp01(tf / (pk.flash * 1.5))) ^ 2
      end
      if c.state ~= "face" and not quiet then
        VictoryRoadDeluxe.battle_bay_draft_pack_se(best and P.se_best or P.se_reveal)
      end
    end
  end
  if pk.phase == "pick" then
    want, flash, glow = "face", 0, 1
    tf = tf or pk.shine
    local on = c.i == B.csel
    local g = on and P.SEL_GROW or 1
    sx, sy, cx, cyy = S * g, S * g, x, y - (on and P.SEL_LIFT or 0)
    if on then
      glow = 1.6
    end
  end
  VictoryRoadDeluxe.battle_bay_draft_pack_face(c, want)
  c.x, c.y, c.s = cx, cyy, sy
  if want ~= "none" then
    VictoryRoadDeluxe.battle_bay_draft_pack_card(c, cx, cyy, sx, sy)
    if want == "back" then
      kind_of(pk).late_face(c)
    end
  end
  local cw, ch = pk.w * math.abs(sx), pk.h * sy
  local gcol, ga = VictoryRoadDeluxe.battle_bay_draft_pack_rarity_glow(c.rarity), P.glow_alpha
  if best then
    gcol, ga = P.COL_GOLD, P.gold_alpha * (0.85 + 0.15 * math.sin(f * 0.15))
  end
  VictoryRoadDeluxe.battle_bay_draft_pack_quad(P.I_GLOW + c.i, cx, cyy, pk.w * sy * P.GLOW_GROW, ch * P.GLOW_GROW, gcol,
                                               math.min(1, ga * glow))
  VictoryRoadDeluxe.battle_bay_draft_pack_quad(P.I_FLASH + c.i, cx, cyy, cw * (1.25 - 0.25 * flash), ch * (1.25 - 0.25 * flash),
                                               P.COL_FLASH, flash)
  render_shine(pk, c, best, want == "face" and tf or nil, cx, cyy, cw, ch)
  render_stars(pk, c, best, (want == "face" and pk.phase ~= "pick") and tf or nil, cx, cyy)
  local na = want == "face" and clamp01((f - c.turn - pk.flip) / 9) or 0
  if pk.phase == "pick" then
    na = 1
  end
  VictoryRoadDeluxe.battle_bay_draft_pack_text(P.T_NAME + c.i, c.name, c.nx, y + pk.h * S / 2 + P.ROW_Y, c.ns, na, P.STYLE_NAME)
  VictoryRoadDeluxe.battle_bay_draft_pack_crest_show(c, na)
  return screen
end

-- Renders the pack at its frame pk.f.
function VictoryRoadDeluxe.battle_bay_draft_pack_render(quiet)
  local B, P = VictoryRoadDeluxe.battle_bay_draft, VictoryRoadDeluxe.battle_bay_draft_pack
  local pk = B.pk
  if pk == nil then
    return
  end
  local u = ease_out_cubic(pk.f / pk.intro)
  local btop, bh = render_panel(pk, u)
  local screen = 0
  for k = 1, pk.n do
    screen = math.max(screen, render_card(pk, pk.cards[k], quiet))
  end
  for i = pk.n, B.N_CANDS - 1 do
    VictoryRoadDeluxe.battle_bay_draft_pack_quad_off(P.I_GLOW + i)
    VictoryRoadDeluxe.battle_bay_draft_pack_quad_off(P.I_FLASH + i)
    VictoryRoadDeluxe.battle_bay_draft_pack_quad_off(P.I_SHINE + i)
    VictoryRoadDeluxe.battle_bay_draft_pack_text(P.T_NAME + i, "", 0, 0, 1, 0)
  end
  VictoryRoadDeluxe.battle_bay_draft_pack_quad(P.I_SCREEN, P.CX, P.CY, P.SCREEN_W + P.BLEED, P.SCREEN_H + P.BLEED, P.COL_SCREEN, screen)
  -- the skip line only while the cards are dealt and turned
  local hint = pk.phase ~= "pick" and VictoryRoadDeluxe.battle_bay_draft_text(P.TXT_SKIP) or ""
  VictoryRoadDeluxe.battle_bay_draft_pack_text(P.T_HINT, hint, P.CX, btop + bh + P.HINT_DY, P.HINT_SCALE, u * 0.85)
  if pk.phase == "pick" then
    VictoryRoadDeluxe.battle_bay_draft_pack_cursor()
  end
end

-- Draws the cursor arrow on the pack's focused card (pick phase).
function VictoryRoadDeluxe.battle_bay_draft_pack_cursor()
  local B, P = VictoryRoadDeluxe.battle_bay_draft, VictoryRoadDeluxe.battle_bay_draft_pack
  local pk = B.pk
  if pk == nil or pk.phase ~= "pick" then
    return
  end
  local c = pk.cards[B.csel + 1]
  if c == nil or c.x == nil then
    return
  end
  local s = c.s or pk.s
  local x = c.x - pk.w / 2 * s - P.CUR_DX
  local y = c.y + P.CUR_DY * s
  local key = math.floor(x + 0.5) .. ":" .. math.floor(y + 0.5)
  if pk.cur == key then
    return
  end
  pk.cur = key
  B.curMoved = true
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, B.CURSOR, x, -y, 0, 0)
end

-- Runs when the animation is over (its end or a skip).
function VictoryRoadDeluxe.battle_bay_draft_pack_done(skipped)
  local B = VictoryRoadDeluxe.battle_bay_draft
  local pk = B.pk
  if pk == nil or pk.phase ~= "anim" then
    return
  end
  pk.f = math.max(pk.f, pk.done)
  pk.phase = "pick"
  for k = 1, pk.n do
    local c = pk.cards[k]
    for s = 0, c.stars - 1 do
      VictoryRoadDeluxe.battle_bay_draft_pack_quad_off(c.star0 + s)
    end
  end
  VictoryRoadDeluxe.battle_bay_draft_pack_render(true)
  VictoryRoadDeluxe.battle_bay_draft_cursor()
  if skipped then
    VictoryRoadDeluxe.battle_bay_draft_pack_se(VictoryRoadDeluxe.battle_bay_draft_pack.se_reveal)
    VictoryRoadDeluxe.battle_bay_draft_log("pack skipped")
  end
end

-- The chosen card i flies to (tx, ty) screen px, landing at scale `land`.
function VictoryRoadDeluxe.battle_bay_draft_pack_outro(i, tx, ty, land)
  local pk = VictoryRoadDeluxe.battle_bay_draft.pk
  if pk == nil then
    return
  end
  pk.phase = "outro"
  pk.of = 0
  pk.olen = VictoryRoadDeluxe.battle_bay_draft_pack_frames(VictoryRoadDeluxe.battle_bay_draft_pack.outro)
  pk.pick = i
  pk.to = {tx, ty}
  pk.land = land
end

function VictoryRoadDeluxe.battle_bay_draft_pack_outro_render()
  local B, P = VictoryRoadDeluxe.battle_bay_draft, VictoryRoadDeluxe.battle_bay_draft_pack
  local pk = B.pk
  local u = clamp01(pk.of / pk.olen)
  local e = ease_out_cubic(u)
  local a = 1 - e
  render_panel(pk, a)
  VictoryRoadDeluxe.battle_bay_draft_pack_text(P.T_HINT, "", 0, 0, 1, 0)
  VictoryRoadDeluxe.battle_bay_draft_pack_quad_off(P.I_SCREEN)
  for k = 1, pk.n do
    local c = pk.cards[k]
    local x, y = VictoryRoadDeluxe.battle_bay_draft_pack_spot(c.i, pk.n)
    VictoryRoadDeluxe.battle_bay_draft_pack_quad_off(P.I_FLASH + c.i)
    VictoryRoadDeluxe.battle_bay_draft_pack_quad_off(P.I_SHINE + c.i)
    VictoryRoadDeluxe.battle_bay_draft_pack_text(P.T_NAME + c.i, c.name, c.nx, y + pk.h * pk.s / 2 + P.ROW_Y, c.ns, a, P.STYLE_NAME)
    VictoryRoadDeluxe.battle_bay_draft_pack_crest_show(c, a)
    if c.i == pk.pick and pk.to ~= nil then
      local tx, ty = pk.to[1], pk.to[2]
      local from = y - P.SEL_LIFT
      local cx, cyy = x + (tx - x) * e, from + (ty - from) * e
      local s = pk.s * P.SEL_GROW + (pk.land - pk.s * P.SEL_GROW) * e
      VictoryRoadDeluxe.battle_bay_draft_pack_card(c, cx, cyy, s, s)
      VictoryRoadDeluxe.battle_bay_draft_pack_quad(P.I_GLOW + c.i, cx, cyy, pk.w * s * P.GLOW_GROW, pk.h * s * P.GLOW_GROW,
                                                   P.COL_EDGE, 0.5 * a)
    else
      local s = pk.s * (1 - 0.3 * e)
      VictoryRoadDeluxe.battle_bay_draft_pack_card(c, x, y, s, s)
      VictoryRoadDeluxe.battle_bay_draft_pack_alpha(c, a)
      VictoryRoadDeluxe.battle_bay_draft_pack_quad_off(P.I_GLOW + c.i)
    end
  end
end

-- Ends the pack; the pack's cards are hidden unless the screen shows them (a picked tactic plate stays on the side).
function VictoryRoadDeluxe.battle_bay_draft_pack_end()
  local B = VictoryRoadDeluxe.battle_bay_draft
  local pk = B.pk
  B.pk = nil
  VictoryRoadDeluxe.battle_bay_draft_pack_hide_all()
  if pk ~= nil then
    local kind = Kinds[pk.kind]
    for k = 1, pk.n do
      local layer, i = kind.layer(pk.cards[k])
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_MODEL_ALPHA@, layer, i, 0, 1)
      if B.mode ~= "cands" or pk.kind == "tactic" then
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, i, false)
      end
    end
    if pk.kind == "tactic" then
      VictoryRoadDeluxe.battle_bay_draft_side_render()
    end
  end
end

-- Whether nothing but the best card's glow moves in the pick phase: every face is up and the last shine has passed.
local function pack_settled(pk)
  for k = 1, pk.n do
    if pk.cards[k].state ~= "face" then
      return false
    end
  end
  return pk.f >= pk.done + pk.shine
end

-- one frame of the pack (Step)
function VictoryRoadDeluxe.battle_bay_draft_pack_step()
  local B = VictoryRoadDeluxe.battle_bay_draft
  local pk = B.pk
  if pk == nil then
    return
  end
  if pk.phase == "anim" then
    pk.f = pk.f + 1
    if pk.f >= pk.done then
      VictoryRoadDeluxe.battle_bay_draft_pack_done(false)
    else
      VictoryRoadDeluxe.battle_bay_draft_pack_render(false)
    end
  elseif pk.phase == "pick" then
    pk.f = pk.f + 1
    if pk.sel ~= B.csel or not pack_settled(pk) then
      pk.sel = B.csel
      VictoryRoadDeluxe.battle_bay_draft_pack_render(true)
    elseif pk.cards[pk.best or 0] ~= nil then
      render_card(pk, pk.cards[pk.best], true) -- only the best card's glow and holo keep breathing
    end
  elseif pk.phase == "outro" then
    pk.of = pk.of + 1
    if pk.of >= pk.olen then
      VictoryRoadDeluxe.battle_bay_draft_pack_end()
    else
      VictoryRoadDeluxe.battle_bay_draft_pack_outro_render()
    end
  end
end

-- the animation runs (input = skip)
function VictoryRoadDeluxe.battle_bay_draft_pack_busy()
  local pk = VictoryRoadDeluxe.battle_bay_draft.pk
  return pk ~= nil and pk.phase == "anim"
end

-- The half size of card i's pointer zone and its centre (pick phase).
function VictoryRoadDeluxe.battle_bay_draft_pack_zone(i)
  local B, P = VictoryRoadDeluxe.battle_bay_draft, VictoryRoadDeluxe.battle_bay_draft_pack
  local pk = B.pk
  local x, y = VictoryRoadDeluxe.battle_bay_draft_pack_spot(i, pk.n)
  return x, y - P.SEL_LIFT / 2, pk.w * pk.s / 2, pk.h * pk.s / 2 + P.SEL_LIFT / 2
end
