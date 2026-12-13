-- victoryroaddeluxe_totem_reel_menu: the totem reel's carousel (Features/Souls/Menus/soul_reel/menu.toml). Opened by Features/Souls/Scripts/lib/souls/reel.lua
-- when the cut-in of a totem's own move starts (or over play when the move has no cut-in); closed by itself after its last
-- frame, or by the script when that cut-in ends first.
-- The totem's 6 skills are small flat cards in a row at the top of the screen: the centre card in front, the cards beside
-- it smaller and dimmer. The row spins through the 6 cards a few times, slows down, runs a little past the result and
-- settles back on it: the card in the centre is the result. Each card: its plate in the totem's element colour (grey for
-- a miss), the skill family's icon, its short name and, under it, «Nv.N» and three level diamonds. A roll of the rival
-- team shows the rival label above the centre card. The result plays the hit or the miss sound of [config.totem_reel].
-- Data: CMND_VICTORYROADDELUXE_TOTEM_REEL once in OnInit (the roll, the layout of [config.totem_reel], the cards); the stop
-- is reported with CMND_VICTORYROADDELUXE_TOTEM_REEL_LANDED. The spin runs as a coroutine resumed from Step, as the game's
-- tactics_roulette_menu does. No input. No engine call at load.

-- The framework's command ids, read when a callback asks: the patch files build VRFW after this chunk loads.
local Cmd = setmetatable({}, {
  __index = function(_, name)
    return VRFW.commands[name]
  end,
})

local MENU = "victoryroaddeluxe_totem_reel_menu"
local LOG_TAG = "victoryroaddeluxe totem reel"
-- The screen's layers and their pieces.
local LAYER_NAME = { QUAD = "victoryroaddeluxe_totem_reel_quad", TEXT = "victoryroaddeluxe_totem_reel_text" }
local QUAD = { SLOT = "icon_new01", SIDE = 36 }   -- cmn01_10: the quad's sprite slot, side
local TXT = { NODE = "_text_cmd_back01", PLATE_MESHES = { "_cmd_back_base01", "_cmd_back_base01_add" },
  BOX_LEFT = -384, BOX_MID_Y = 144, STYLE = "fs2_26_w_lc_2d2_001_nr", STYLE_PX = 26 }
local ATLAS = "#/menu/02_btl/victoryroaddeluxe_totem_reel/victoryroaddeluxe_totem_reel.g4tx"
local SPRITE = { PLATE = "victoryroaddeluxe_totem_reel_plate", LEVEL_ON = "victoryroaddeluxe_totem_reel_level_on",
  LEVEL_OFF = "victoryroaddeluxe_totem_reel_level_off" }
local PRIORITY = { PLATE = 318, FRONT = 319 }
local CARDS_DRAWN = 5        -- the 3 shown and the 2 entering or leaving
local QUADS_PER_CARD = 5     -- plate, icon, 3 diamonds
local TEXTS_PER_CARD = 2     -- name, level
local LABEL_TEXT = CARDS_DRAWN * TEXTS_PER_CARD   -- the rival label: the text after the cards' texts
local DIAMONDS = 3
local WAIT_LOAD_S = 3        -- layers or textures not ready after this long: closed
local CARD_PAD = 8           -- room kept free at each end of a card (px)
local LEVEL_GAP = 8          -- between the level text and the first diamond (px)
local SHORTEST_S, LONGEST_DT = 1 / 60, 0.5   -- the least a timed phase lasts; the longest frame counted
local MEASURE_MIN, MEASURE_MAX = 1, 4000
local SHOWN_RANGE, FADE_RANGE = 1.5, 0.5   -- cards further than this from the centre are hidden; the last half fades
local ROUND_STEPS = 100

local S = { widths = {}, co = nil, roll = nil }
local Kit, log = nil, nil

local function Crc(text)
  return VRFW.crc32(text)
end

-- The layers by their hash, filled at the first use.
local LAYER = setmetatable({}, { __index = function(layers, key)
  local crc = Crc(LAYER_NAME[key])
  rawset(layers, key, crc)
  return crc
end })

local function Log(...)
  log = log or VRFW.logger.new(LOG_TAG)
  local p = {}
  for i = 1, select("#", ...) do p[#p + 1] = tostring((select(i, ...))) end
  log(table.concat(p, " "))
end

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function Round(v) return math.floor(v * ROUND_STEPS + 0.5) / ROUND_STEPS end

local function Hide(layer, i) Kit.set(layer, i, "vis", Cmd.SET_LAYER_VISIBLE, layer, i, false) end

-- ---- the roll ----------------------------------------------------------------------------------------------------

local function ParseLayout(s)
  local t = {}
  for k, v in tostring(s or ""):gmatch("([%w_]+)=([^;]*)") do t[k] = tonumber(v) or v end
  return t
end

local function ParseCards(s)
  local cards = {}
  for line in (tostring(s or "") .. "\n"):gmatch("([^\n]*)\n") do
    if line ~= "" then
      local f = {}
      for part in (line .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = part end
      cards[#cards + 1] = { icon = f[1] or "", level = tonumber(f[2]) or 0, miss = f[3] == "1", name = f[4] or "",
        level_text = f[5] or "" }
    end
  end
  return cards
end

local function AskRoll()
  local seq, slot, look, cards, label = VRFW.host.command(Cmd.VICTORYROADDELUXE_TOTEM_REEL)
  if type(seq) ~= "number" or seq == 0 then return nil end
  local roll = { seq = seq, slot = tonumber(slot) or 1, look = ParseLayout(look), cards = ParseCards(cards),
    label = type(label) == "string" and label or "" }
  roll.rival = roll.look.rival == 1 and roll.label ~= ""
  if #roll.cards == 0 then return nil end
  return roll
end

-- ---- drawing -----------------------------------------------------------------------------------------------------

-- A text's width in screen px at height `px`, measured by the game; 0, logged, when it gives none.
local function TextWidth(i, s, px)
  local w = S.widths[s]
  if w == nil then
    -- measured on the instance at scale 1 in the cards' style (the next Text() of it sets its own scale again)
    Menu(Cmd.TEXT_STYLE, LAYER.TEXT, i, Crc(TXT.NODE), Crc(TXT.STYLE))
    Menu(Cmd.SET_LAYER_LOCAL_SCALE, LAYER.TEXT, 1, 1, 1, i)
    Kit.forget(LAYER.TEXT, i, "sc")
    w = Menu(Cmd.GET_MENU_TEXT_RECT_SIZE, LAYER.TEXT, i, Crc(TXT.NODE), s)
    if type(w) ~= "number" or w <= MEASURE_MIN or w > MEASURE_MAX then
      Log("the game gave no width for", s, "(", tostring(w), "): laid out as 0 wide")
      w = 0
    end
    S.widths[s] = w
  end
  return w * px / TXT.STYLE_PX
end

local function Quad(i, tex, sprite, cx, cy, w, h, alpha, priority, tint)
  local L = LAYER.QUAD
  Kit.set(L, i, "sp", Cmd.SET_SPRITE, L, Crc(tex), Crc(sprite), Crc(QUAD.SLOT), 0, i)
  Kit.set(L, i, "sc", Cmd.SET_LAYER_LOCAL_SCALE, L, Round(w / QUAD.SIDE), Round(h / QUAD.SIDE), 1, i)
  Kit.set(L, i, "pos", Cmd.SET_LAYER_LOCAL_POS, L, Round(cx), Round(-cy), 0, i)
  Kit.set(L, i, "prio", Cmd.SET_DRAW_PRIORITY, L, i, priority, true)
  local t = tint or { 1, 1, 1 }
  Kit.colour(L, i, t)
  Kit.set(L, i, "a", Cmd.SET_LAYER_MODEL_ALPHA, L, i, 0, Round(alpha))
  Kit.set(L, i, "vis", Cmd.SET_LAYER_VISIBLE, L, i, true)
end

-- A text: left edge x, vertical middle y, height px.
local function Text(i, s, x, y, px, alpha)
  local L = LAYER.TEXT
  local sc = px / TXT.STYLE_PX
  for _, m in ipairs(TXT.PLATE_MESHES) do Kit.set(L, i, "m" .. m, Cmd.SET_MESH_VISIBLE, L, Crc(m), false, i) end
  Kit.set(L, i, "st", Cmd.TEXT_STYLE, L, i, Crc(TXT.NODE), Crc(TXT.STYLE))
  Kit.set(L, i, "txt", Cmd.SET_MENU_TEXT_STRING, L, Crc(TXT.NODE), s, i)
  Kit.set(L, i, "sc", Cmd.SET_LAYER_LOCAL_SCALE, L, Round(sc), Round(sc), 1, i)
  Kit.set(L, i, "pos", Cmd.SET_LAYER_LOCAL_POS, L, Round(x - TXT.BOX_LEFT * sc), Round(-y - TXT.BOX_MID_Y * sc), 0, i)
  Kit.set(L, i, "a", Cmd.SET_LAYER_MODEL_ALPHA, L, i, 0, Round(alpha))
  Kit.set(L, i, "ta", Cmd.SET_MENU_TEXT_ALPHA, L, i, Crc(TXT.NODE), Round(alpha))
  Kit.set(L, i, "vis", Cmd.SET_LAYER_VISIBLE, L, i, true)
end

local function HideCard(n)
  for k = 0, QUADS_PER_CARD - 1 do Hide(LAYER.QUAD, n * QUADS_PER_CARD + k) end
  for k = 0, TEXTS_PER_CARD - 1 do Hide(LAYER.TEXT, n * TEXTS_PER_CARD + k) end
end

-- Card `card` drawn with the pieces of drawn card `n`, centred on (x, y) at scale s and opacity a.
local function DrawCard(n, card, x, y, s, a)
  local L = S.roll.look
  local q, t = n * QUADS_PER_CARD, n * TEXTS_PER_CARD
  local plate = card.miss and { L.mr, L.mg, L.mb } or { L.r, L.g, L.b }
  Quad(q, ATLAS, SPRITE.PLATE, x, y, L.w * s, L.h * s, a, PRIORITY.PLATE, plate)
  -- the icon and the text block as one group centred on the card, made smaller when it is wider than the card
  local name_w = TextWidth(t, card.name, L.name_px)
  local level_text_w = card.level > 0 and TextWidth(t + 1, card.level_text, L.level_px) or 0
  local level_w = card.level > 0 and (level_text_w + LEVEL_GAP + L.dia_gap * (DIAMONDS - 1) + L.dia) or 0
  local block_w = math.max(name_w, level_w)
  local has_icon = card.icon ~= "" and type(L.atlas) == "string" and L.atlas ~= ""
  local icon_w = has_icon and (L.icon + L.icon_gap) or 0
  local room = L.w - 2 * CARD_PAD
  local g = s * math.min(1, room / math.max(icon_w + block_w, 1))
  local left = x - (icon_w + block_w) * g / 2
  if has_icon then
    Quad(q + 1, L.atlas, card.icon, left + L.icon * g / 2, y, L.icon * g, L.icon * g, a, PRIORITY.FRONT)
  else
    Hide(LAYER.QUAD, q + 1)
  end
  local tx = left + icon_w * g
  if card.level > 0 then
    local top = y - (L.name_px + L.line_gap + L.level_px) * g / 2
    Text(t, card.name, tx + (block_w - name_w) * g / 2, top + L.name_px * g / 2, L.name_px * g, a)
    local lx = tx + (block_w - level_w) * g / 2
    local ly = top + (L.name_px + L.line_gap + L.level_px / 2) * g
    Text(t + 1, card.level_text, lx, ly, L.level_px * g, a)
    local dx = lx + (level_text_w + LEVEL_GAP + L.dia / 2) * g
    for k = 0, DIAMONDS - 1 do
      Quad(q + 2 + k, ATLAS, k < card.level and SPRITE.LEVEL_ON or SPRITE.LEVEL_OFF, dx + k * L.dia_gap * g, ly,
        L.dia * g, L.dia * g, a, PRIORITY.FRONT)
    end
  else
    Text(t, card.name, tx + (block_w - name_w) * g / 2, y, L.name_px * g, a)
    Hide(LAYER.TEXT, t + 1)
    for k = 0, DIAMONDS - 1 do Hide(LAYER.QUAD, q + 2 + k) end
  end
end

-- The rival label centred above the centre card at opacity ga (only for a roll of the rival team).
local function DrawLabel(ga)
  local L = S.roll.look
  if not S.roll.rival or ga <= 0 then
    Hide(LAYER.TEXT, LABEL_TEXT)
    return
  end
  local w = TextWidth(LABEL_TEXT, S.roll.label, L.rival_px)
  Text(LABEL_TEXT, S.roll.label, L.cx - w / 2, L.cy - L.h / 2 - L.rival_gap - L.rival_px / 2, L.rival_px, ga)
end

-- The row at position p (card index at the centre, 0-based, fractional while it moves), global opacity ga.
local function Draw(p, ga)
  local L = S.roll.look
  local cards = S.roll.cards
  local base = math.floor(p + 0.5)
  local half = math.floor((CARDS_DRAWN - 1) / 2)
  for j = -half, half do
    local n = j + half
    local k = base + j
    local d = k - p
    local ad = math.abs(d)
    if ad > SHOWN_RANGE or ga <= 0 then
      HideCard(n)
    else
      local near = math.min(ad, 1)
      local s = 1 - (1 - L.side_scale) * near
      local a = (1 - (1 - L.side_alpha) * near) * ga
      if ad > 1 then a = a * (SHOWN_RANGE - ad) / FADE_RANGE end
      DrawCard(n, cards[k % #cards + 1], L.cx + d * L.gap, L.cy, s, a)
    end
  end
  DrawLabel(ga)
end

-- ---- the spin ----------------------------------------------------------------------------------------------------

-- The frame's seconds (a hitch counts as LONGEST_DT); 0, logged once, when the game gives none: the reel stands still.
local function Dt()
  local dt = VRFW.host.command(Cmd.FRAME_SECONDS)
  if type(dt) ~= "number" or dt < 0 then
    if not S.no_clock then
      S.no_clock = true
      Log("the game gave no frame time (", tostring(dt), "): the reel does not move")
    end
    return 0
  end
  return math.min(dt, LONGEST_DT)
end

-- The result's sound: the miss sound for a miss, else the hit sound (a cue of the common sound bank; empty = silent).
local function PlayResultSound()
  local L = S.roll.look
  local card = S.roll.cards[S.roll.slot]
  local cue = (card and card.miss) and L.miss_se or L.hit_se
  if type(cue) == "string" and cue ~= "" then VRFW.host.command(Cmd.SND_PLAY_SE, Crc(cue)) end
end

local function Close()
  for n = 0, CARDS_DRAWN - 1 do HideCard(n) end
  Hide(LAYER.TEXT, LABEL_TEXT)
  VRFW.host.command(Cmd.CLOSE_MENU_OBJECT, Crc(MENU))
end

local function Run()
  -- the layers open with the screen; the atlases are in its resource list
  local waited = 0
  while true do
    local open = VRFW.host.layers.open(LAYER.QUAD) == true and VRFW.host.layers.open(LAYER.TEXT) == true
    local icons = S.roll.look.atlas
    if open and Kit.tex_ready(ATLAS) and (type(icons) ~= "string" or icons == "" or Kit.tex_ready(icons)) then break end
    waited = waited + Dt()
    if waited > WAIT_LOAD_S then
      Log("not ready after", WAIT_LOAD_S, "s: closed")
      Close()
      return
    end
    coroutine.yield()
  end
  local L = S.roll.look
  local n = #S.roll.cards
  local start = S.roll.slot - 1
  local target = start + n * L.loops
  local over = L.settle
  local t_spin, t_land = L.open, L.open + L.spin + L.settle_s
  local t_close = t_land + L.hold
  local t_end = t_close + L.close
  local t, landed = 0, false
  Log("roll", S.roll.seq, "slot", S.roll.slot, "of", n, S.roll.rival and "(rival)" or "")
  while t < t_end do
    local p
    if t < t_spin then
      p = start
    elseif t < t_spin + L.spin then
      local u = (t - t_spin) / L.spin
      p = start + (target + over - start) * (1 - (1 - u) ^ 3)
    elseif t < t_land then
      local u = (t - t_spin - L.spin) / math.max(L.settle_s, SHORTEST_S)
      p = target + over * (1 - u * u * (3 - 2 * u))
    else
      p = target
      if not landed then
        landed = true
        PlayResultSound()
        VRFW.host.command(Cmd.VICTORYROADDELUXE_TOTEM_REEL_LANDED, S.roll.seq)
      end
    end
    local ga = 1
    if t < L.open then
      ga = t / math.max(L.open, SHORTEST_S)
    elseif t > t_close then
      ga = 1 - (t - t_close) / math.max(L.close, SHORTEST_S)
    end
    Draw(p, math.max(0, math.min(1, ga)))
    coroutine.yield()
    t = t + Dt()
  end
  Close()
end

-- ---- the screen --------------------------------------------------------------------------------------------------

function OnInit()
  Kit = VRFW.screen_kit.new({ log = Log })
  S.widths, S.co = {}, nil
  S.roll = AskRoll()
  if S.roll == nil then
    Log("no roll to show: closed")
    S.close_now = true
    return
  end
  S.close_now = false
  S.co = coroutine.create(Run)
end

function OnSetupLayer(a1, a2)
  if a1 == LAYER.QUAD or a1 == LAYER.TEXT then
    Menu(Cmd.SET_LAYER_VISIBLE, a1, a2, false)
    if Kit ~= nil then Kit.forget(a1, a2) end
  end
end

function OnOpenLayer()
end

function Step()
  if S.close_now then
    S.close_now = false
    Close()
    return
  end
  if S.co == nil then return end
  local ok, err = coroutine.resume(S.co)
  if not ok then
    Log("error", tostring(err))
    S.co = nil
    Close()
  elseif coroutine.status(S.co) == "dead" then
    S.co = nil
  end
end

function FinalizeMenu()
end
