-- The miximax pair panel's own screen (Menus/pair_panel.toml): while the bank asks «Miximax with <NAME>?» (or a bank
-- notice shows a pair), both cards with the Mix-Max glyph between them, the Ideal / Normal word under it, the passed
-- move on the game's move plate, and a band with the eight stats and the PE the pair adds (base gauge, the gain in
-- green, the new total and +gain; the favoured stats' names in green). The stats come from
-- CMND_VICTORYROADDELUXE_MIXIMAX_PREVIEW; art: Images/pair_panel.
-- Display only (input priority 0: the window keeps the pad). The general window opens this screen for a pair question
-- and closes it with itself (Patches/general_window/950_pair_panel.lua); the link (Patches/all/950_pair_panel_link.lua)
-- carries where the window stands (event PLACE) and when the panel is drawn (event DRAWN), so the window is first seen
-- whole. Every instance is parked hidden at its setup and at its open; the panel is drawn once every instance is open
-- and the window has stood.
-- The retail move plate fill (SetupCharaSkillItem) and the soccer helpers the move badges use.
pcall(INCLUDE, "LUA_PERSONAL_PLATE_INC")

local M = nil
local log = nil

-- The panel's names and layout; built at OnInit (VRFW exists only once the patch files ran, after this chunk loaded).
local function Build()
  local crc = VRFW.crc32
  local LINK = VictoryRoadDeluxe.pair_panel_link
  M = {LINK = LINK}
  M.OWNER = "VictoryRoadDeluxe.pair_panel@victoryroaddeluxe_pair_panel_menu"
  M.PREVIEW = VRFW.commands.VICTORYROADDELUXE_MIXIMAX_PREVIEW         -- (base, partner, move, partner set) -> ok, mask, g0..g8, kind, pe, pe favoured, pe base
  M.USES = VRFW.commands.VICTORYROADDELUXE_HISSATSU_USES               -- (chara, move) -> uses, grade, uses of the next grade
  M.CHARA_STAT = 1938088826                                        -- (card, stat) -> the card's stat
  M.STAT_COUNT = 9
  M.L_CARD = crc("victoryroaddeluxe_pair_card")                    -- x2: the base's and the partner's card
  M.L_QUAD = crc("victoryroaddeluxe_pair_quad")                    -- x38: band, glyph and gauges
  M.L_TEXT = crc("victoryroaddeluxe_pair_text")                    -- x28: the word, stat names, totals and gains
  M.L_PLATE = crc("victoryroaddeluxe_pair_plate")                  -- x1: the game's move plate
  M.LAYERS = {M.L_CARD, M.L_QUAD, M.L_TEXT, M.L_PLATE}
  M.PLATE_NAME_NODE = VRFW.name_ids._text_sp01
  M.C = {
    VIS = VRFW.commands.SET_LAYER_VISIBLE, POS = VRFW.commands.SET_LAYER_LOCAL_POS, SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE,
    PRIO = VRFW.commands.SET_DRAW_PRIORITY, TEXT_PRIO = VRFW.commands.SET_MENU_TEXT_PRIORITY, SPRITE = VRFW.commands.SET_SPRITE,
    MESH = VRFW.commands.SET_MESH_VISIBLE, TEXT = VRFW.commands.SET_MENU_TEXT_STRING, TEXT_VIS = VRFW.commands.SET_MENU_TEXT_VISIBLE, STYLE = VRFW.commands.TEXT_STYLE,
    CARD_FILL = VRFW.commands.FILL_PLAYER_CARD_BY_STATUS, GPOS = VRFW.commands.LAYER_GLOBAL_POSITION,
  }
  -- the card parts the game's card window leaves out (retail general_window NotVisibleCharaCardInfo)
  M.CARD_HIDDEN = {VRFW.name_ids._icon_card01, VRFW.name_ids._icon_card02, VRFW.name_ids._icon_chr_focus_l01,
    VRFW.name_ids._icon_chr_focus_s01, VRFW.name_ids._icon_lock01, VRFW.name_ids._icon_lock02}
  -- Atlases.
  M.TX_COMMON = crc("#/menu/200_icon/15_icon_common/icon_common.g4tx")
  M.TX_PAGE = crc("#/menu/102_team/team11/victoryroaddeluxe_page/victoryroaddeluxe_page.g4tx")   -- the page's gauge fills
  M.TX_PANEL = crc("#/menu/102_team/victoryroaddeluxe_own/victoryroaddeluxe_pair_panel.g4tx")     -- band and rule
  M.TX_TRACK = crc("#/menu/102_team/team13/team13_16/team13_16.g4tx")
  M.QUAD_SLOT, M.Q = VRFW.name_ids.icon_new01, 36          -- cmn01_10: icon_new01 slot, 36 px
  M.TEXT_ON, M.TEXT_OFF = VRFW.name_ids._text_list01_on, VRFW.name_ids._text_list01_off
  M.ROW_MESHES = {VRFW.name_ids._list_base_s01_on, VRFW.name_ids._list_base_s01_off, VRFW.name_ids._list_icon_dmy_s01_on, VRFW.name_ids._list_icon_dmy_s01_off, VRFW.name_ids._list_base_s01_ol, VRFW.name_ids._list_base_s01_ok, VRFW.name_ids._list_icon_dmy_s01_ok}  -- save01_02
  M.SPR = {
    GLYPH = crc("icon_sp_area07"),             -- the Mix-Max tab glyph
    BAND = crc("victoryroaddeluxe_pair_panel_band"),
    RULE = crc("victoryroaddeluxe_pair_panel_rule"),   -- the line between base and gain
    TRACK = crc("beans_bar_base01"),
    GAIN = crc("victoryroaddeluxe_page_gauge_gain"),
  }
  M.FILL = "victoryroaddeluxe_page_gauge_"     -- + a position colour: the ATRIBUTOS gauge fills
  M.STYLE = {
    LABEL = 2696802276,            -- fs2_28_b_lc_2d0_001_sclw (the favoured ones with the green markup)
    VALUE = 3964079179,            -- fs2_32_b_cc_2d0_001_sclw
    GAIN = 322931125,              -- fs2_28_w_cc_2d2_001_sclw (+ the green markup)
    TAG = 2001536506,              -- fs_22_b_cc_2d0_001_sclw (the Ideal / Normal word under the glyph)
  }
  M.GREEN = "[CPASSIVE01]"
  M.MUTED = "[CGRAYOUT05]"         -- the game's grey-out text colour: the Ideal / Normal word
  M.TX = {IDEAL = crc("VictoryRoadDeluxe.MixPairIdeal"), NORMAL = crc("VictoryRoadDeluxe.MixPairNormal"),
    PE = crc("VictoryRoadDeluxe.MixPairPe")}
  M.PE_COL = "fw_mf"
  -- The stat columns: the stat, its name (the game's rows; Luck the mod's) and its gauge colour.
  M.COLS = {
    {stat = 0, text = 493890773, col = "fw"},
    {stat = 2, text = 3492422219, col = "fw_mf"},
    {stat = 1, text = 3206121007, col = "fw_mf"},
    {stat = 5, text = 2895498128, col = "df_mf"},
    {stat = 3, text = 3740714941, col = "gk_df"},
    {stat = 6, text = 3773956166, col = "gk"},
    {stat = 4, text = 2851206955, col = "gk_df"},
    {stat = 8, text = crc("VictoryRoadDeluxe.TrainingLuck"), col = "all"},
  }
  -- quad / text instances (the counts of Menus/pair_panel.toml)
  M.QI = {BAND = 0, GLYPH = 1, TRACK = 2, BASE = 10, GAIN = 18, RULE = 26, PE = 34}   -- the PE row: track, base, gain, rule
  M.NQ = 38
  M.TI = {PILL = 0, LABEL = 1, VALUE = 9, GAIN = 17, PE = 25}
  M.NT = 28
  -- layout in screen px, y down (window band y 220..860, question y 484..724, buttons y 772)
  M.UI = {
    CARD = {{330, 345}, {710, 345}},                 -- card origins (plate x -101..111, y -60..72; face up to -89)
    GLYPH = {520, 336, 88},
    PLATE = {520, 482},                              -- the move plate's centre
    PILL = {520, 398},                               -- the Ideal / Normal word, centred under the glyph
    PLATE_DX = 9, PLATE_SCALE = 1.15,                -- the game's plate (-266..247 around its origin) centred, ~590 wide
    BAND = {1350, 400, 980, 296},
    COL_X = {900, 1350}, ROW_Y = {290, 345, 400, 455}, PE_Y = 510, NAME_X = 0, NAME_W = 112, TRACK_X = 118, TRACK_W = 160,
    TRACK_H = 18, FILL_X = 5, FILL_W = 151, RULE_W = 3, TOTAL_X = 330, GAIN_X = 394,
  }
  M.OFF = {-4000, 4000}
  M.PRIO = {}
  log = VRFW.logger.new("VictoryRoadDeluxe pair panel")
end

local function cmd(...)
  return VRFW.host.menu_command(...)
end

local function text(id)
  local s = VRFW.host.text(id)
  return s ~= "" and s or nil
end

-- The pair the bank asks about, with the base's stats and what the pair adds; nil when no such question is up.
local function read()
  local pair = VRFW.bank_pick.confirmation(M.LINK.PANEL)
  if pair == nil or pair.base == 0 or pair.card == 0 then
    return nil
  end
  local d = {base = pair.base, partner = pair.card, move = pair.move, set = pair.set or 0, kind = 0, mask = 0, s = {}, g = {}, pe_s = 0,
    pe_g = 0, pe_f = false}
  local r = table.pack(VRFW.host.command(M.PREVIEW, d.base, d.partner, d.move, d.set))
  if r[1] == true then
    d.mask = tonumber(r[2]) or 0
    for i = 0, M.STAT_COUNT - 1 do
      d.g[i] = tonumber(r[3 + i]) or 0
      d.s[i] = math.max(0, tonumber((VRFW.host.command(M.CHARA_STAT, d.base, i))) or 0)
    end
    d.kind = (tonumber(r[12]) or 0) > 0 and 2 or 1
    d.pe_g = math.max(0, math.floor(tonumber(r[13]) or 0))
    d.pe_f = tonumber(r[14]) == 1
    d.pe_s = math.max(0, math.floor(tonumber(r[15]) or 0))
  else
    log("no preview", VRFW.ids.hex_text(d.base), VRFW.ids.hex_text(d.partner), VRFW.ids.hex_text(d.move))
  end
  return d
end

local function fav(d, stat)
  return math.floor(d.mask / 2 ^ stat) % 2 == 1
end

local function place(L, i, cx, cy, prio)
  cmd(M.C.POS, L, cx + M.dx, -(cy + M.dy), 0, i)
  cmd(M.C.PRIO, L, i, prio, true)
end

-- Hides an instance that is not drawn.
local function park(L, i)
  cmd(M.C.VIS, L, i, false)
  cmd(M.C.POS, L, M.OFF[1], M.OFF[2], 0, i)
end

local function quad(i, tex, spr, cx, cy, w, h, prio)
  local L = M.L_QUAD
  if w < 1 or h < 1 then
    park(L, i)
    return
  end
  cmd(M.C.SPRITE, L, tex, spr, M.QUAD_SLOT, 0, i)
  cmd(M.C.SCALE, L, w / M.Q, h / M.Q, 1, i)
  place(L, i, cx, cy, prio)
  cmd(M.C.VIS, L, i, true)
end

local function text_at(i, s, style, x, y)
  local L = M.L_TEXT
  if s == nil or s == "" then
    park(L, i)
    return
  end
  for _, m in ipairs(M.ROW_MESHES) do
    cmd(M.C.MESH, L, m, false, i)
  end
  cmd(M.C.STYLE, L, i, M.TEXT_ON, style)
  cmd(M.C.TEXT, L, M.TEXT_ON, s, i)
  cmd(M.C.TEXT_VIS, L, M.TEXT_ON, true, i)
  cmd(M.C.TEXT_VIS, L, M.TEXT_OFF, false, i)
  cmd(M.C.SCALE, L, 1, 1, 1, i)
  place(L, i, x, y, M.PRIO.TEXT)
  cmd(M.C.TEXT_PRIO, L, i, M.TEXT_ON, M.PRIO.TEXT)
  cmd(M.C.VIS, L, i, true)
end

-- A gauge on quads track + base + gain + rule, with `base` and `gain` against `top`.
local function gauge(q_track, q_base, q_gain, q_rule, x0, y, col, base, gain, top)
  local U = M.UI
  local tx = x0 + U.TRACK_X
  quad(q_track, M.TX_TRACK, M.SPR.TRACK, tx + U.TRACK_W / 2, y, U.TRACK_W, U.TRACK_H, M.PRIO.BACK)
  local fx = tx + U.FILL_X
  local wb = math.max(2, U.FILL_W * base / top)
  local wg = U.FILL_W * gain / top
  quad(q_base, M.TX_PAGE, VRFW.crc32(M.FILL .. col), fx + wb / 2, y, wb, U.TRACK_H, M.PRIO.FRONT)
  if wg >= 1 then
    quad(q_gain, M.TX_PAGE, M.SPR.GAIN, fx + wb + wg / 2, y, wg, U.TRACK_H, M.PRIO.FRONT)
    quad(q_rule, M.TX_PANEL, M.SPR.RULE, fx + wb, y, U.RULE_W, U.TRACK_H - 6, M.PRIO.FRONT + 1)
  else
    park(M.L_QUAD, q_gain)
    park(M.L_QUAD, q_rule)
  end
end

local function draw_card(i)
  local d, L = M.data, M.L_CARD
  if not M.filled[i] then
    M.filled[i] = true
    VRFW.formation_card_extra = VRFW.formation_card_extra or {}
    VRFW.formation_card_extra[L] = true
    VRFW.player_card.name(L, i)
    local ok, err = VRFW.host.try_menu_command(M.C.CARD_FILL, L, i, i == 0 and d.base or d.partner, true, false,
      0, 0, 0, false, false, 0, 0, false, false, 0, false, false, false, false, false, 1)
    if not ok then
      log("card fill failed", i, tostring(err))
    end
    for _, mesh in ipairs(M.CARD_HIDDEN) do
      cmd(M.C.MESH, L, mesh, false, i)
    end
  end
  local o = M.UI.CARD[i + 1]
  cmd(M.C.SCALE, L, 1, 1, 1, i)
  place(L, i, o[1], o[2], M.PRIO.CARD)
  cmd(M.C.VIS, L, i, true)
end

-- The instance's screen position (y down), nil when unread.
local function screen_pos(L, i)
  local x, y = cmd(M.C.GPOS, L, i)
  if type(x) ~= "number" or type(y) ~= "number" then
    return nil
  end
  return x, -y
end

-- Moves instance i of L by what it lies off target tx, ty (at most twice): true when it stands there.
local function settle(L, i, tx, ty)
  local x, y = screen_pos(L, i)
  if x == nil then
    return false
  end
  local key = L .. ":" .. i
  local fix = M.fix[key] or {0, 0}
  local dx, dy = tx - x, ty - y
  if math.abs(dx) <= 4 and math.abs(dy) <= 4 then
    return true
  end
  M.fixes[key] = (M.fixes[key] or 0) + 1
  if M.fixes[key] > 2 then
    return false
  end
  M.fix[key] = {fix[1] + dx, fix[2] + dy}
  return false
end

-- The move on the game's move plate, at the partner's grade: the plate as the retail fill leaves it (the move's own
-- name, AT label and power, or the armour logo of an aura move, focus frame and AT placeholder hidden) and its badge
-- strip (VRFW move badges: the first badge in the plate's quad, the next ones in the slots of Menus/pair_panel.toml).
-- The plate's scale goes through the move badges, so its badge slots take the same size.
local function draw_plate()
  local d, U, L = M.data, M.UI, M.L_PLATE
  if d.move == 0 then
    park(L, 0)
    return
  end
  if not M.plate_filled then
    -- the partner's own level of the move (special move levels), not a list place it may not have
    local _, grade = VRFW.host.command(M.USES, d.partner, d.move)
    local ok, err = VRFW.ui_plates.move_plate.row(L, 0, d.partner, d.move,
      {grade = (type(grade) == "number" and grade >= 0) and grade or nil})
    if not ok then
      if not M.plate_failed then
        M.plate_failed = true
        log("plate fill failed", VRFW.ids.hex_text(d.move), tostring(err))
      end
      return
    end
    M.plate_filled = true
  end
  VRFW.move_badges.set_row_scale(L, 0, U.PLATE_SCALE, U.PLATE_SCALE)
  local fix = M.fix[L .. ":0"] or {0, 0}
  place(L, 0, U.PLATE[1] + U.PLATE_DX + fix[1], U.PLATE[2] + fix[2], M.PRIO.FRONT)
  cmd(M.C.TEXT_PRIO, L, 0, M.PLATE_NAME_NODE, M.PRIO.TEXT)
  cmd(M.C.VIS, L, 0, true)
  VRFW.move_badges.sync_row(L, 0)
end

local function draw_move()
  local d, U = M.data, M.UI
  local g = U.GLYPH
  quad(M.QI.GLYPH, M.TX_COMMON, M.SPR.GLYPH, g[1], g[2], g[3], g[3], M.PRIO.FRONT)
  draw_plate()
  local word = (d.kind == 1 or d.kind == 2) and text(d.kind == 2 and M.TX.IDEAL or M.TX.NORMAL) or nil
  text_at(M.TI.PILL, word and (M.MUTED .. word .. "[C]") or nil, M.STYLE.TAG, U.PILL[1], U.PILL[2])
end

local function draw_pe()
  local d, U, Q, T = M.data, M.UI, M.QI, M.TI
  local name = text(M.TX.PE)
  if name == nil or d.pe_g <= 0 or d.pe_s <= 0 then
    for i = Q.PE, Q.PE + 3 do
      park(M.L_QUAD, i)
    end
    for i = T.PE, T.PE + 2 do
      park(M.L_TEXT, i)
    end
    return
  end
  local x0, y = U.COL_X[1], U.PE_Y
  gauge(Q.PE, Q.PE + 1, Q.PE + 2, Q.PE + 3, x0, y, M.PE_COL, d.pe_s, d.pe_g, d.pe_s + d.pe_g)
  text_at(T.PE, d.pe_f and (M.GREEN .. name .. "[C]") or name, M.STYLE.LABEL, x0 + U.NAME_X + U.NAME_W / 2, y)
  text_at(T.PE + 1, tostring(d.pe_s + d.pe_g), M.STYLE.VALUE, x0 + U.TOTAL_X, y)
  text_at(T.PE + 2, M.GREEN .. "+" .. d.pe_g .. "[C]", M.STYLE.GAIN, x0 + U.GAIN_X, y)
end

local function draw_stats()
  local d, U, Q, T = M.data, M.UI, M.QI, M.TI
  if d.kind == 0 then                              -- no preview: no stats
    for i = Q.BAND, M.NQ - 1 do
      if i ~= Q.GLYPH then
        park(M.L_QUAD, i)
      end
    end
    for i = T.LABEL, M.NT - 1 do
      park(M.L_TEXT, i)
    end
    return
  end
  local b = U.BAND
  quad(Q.BAND, M.TX_PANEL, M.SPR.BAND, b[1], b[2], b[3], b[4], M.PRIO.BAND)
  local top = 1                                    -- one scale: the largest new total fills the gauge
  for _, c in ipairs(M.COLS) do
    top = math.max(top, d.s[c.stat] + math.max(0, d.g[c.stat]))
  end
  for k, c in ipairs(M.COLS) do
    local i = k - 1
    local x0, y = U.COL_X[i < 4 and 1 or 2], U.ROW_Y[(i % 4) + 1]
    local base, gain = d.s[c.stat], math.max(0, d.g[c.stat])
    gauge(Q.TRACK + i, Q.BASE + i, Q.GAIN + i, Q.RULE + i, x0, y, c.col, base, gain, top)
    local name = text(c.text) or ""
    text_at(T.LABEL + i, fav(d, c.stat) and (M.GREEN .. name .. "[C]") or name, M.STYLE.LABEL,
      x0 + U.NAME_X + U.NAME_W / 2, y)
    text_at(T.VALUE + i, tostring(base + gain), M.STYLE.VALUE, x0 + U.TOTAL_X, y)
    text_at(T.GAIN + i, gain > 0 and (M.GREEN .. "+" .. gain .. "[C]") or nil, M.STYLE.GAIN, x0 + U.GAIN_X, y)
  end
  draw_pe()
end

-- True once every created instance of the panel's layers has opened (they open with the screen, their layer group).
local function all_open()
  if M.need == 0 then
    for _, L in ipairs(M.LAYERS) do
      M.need = M.need + (VRFW.host.layers.count(L) or 0)
    end
  end
  return M.need > 0 and M.got >= M.need
end

-- The plate moved onto its centre: each pass moves it by what it still lies off (its origin is not its centre).
local function settle_plate()
  local U = M.UI
  if M.plate_filled and not settle(M.L_PLATE, 0, U.PLATE[1] + U.PLATE_DX + M.dx, U.PLATE[2] + M.dy) then
    draw_plate()
  end
end

local function draw_parts()
  for i = 0, 1 do
    draw_card(i)
  end
  draw_move()
  draw_stats()
  settle_plate()
end

-- Draws the panel once the window has stood (PLACE) and every instance is open (an open parks its instance), then
-- tells the window (DRAWN), which shows itself whole; a failed draw tells it too, so the window never stays hidden.
local function draw()
  if M.data == nil or not M.placed or not all_open() then
    return
  end
  local ok, err = pcall(draw_parts)
  if not ok then
    log("draw failed", tostring(err))
  end
  if not M.told then
    M.told = true
    VRFW.menu_event.emit(M.LINK.DRAWN)
    log("panel drawn", VRFW.ids.hex_text(M.data.base), VRFW.ids.hex_text(M.data.partner), VRFW.ids.hex_text(M.data.move),
      "kind", M.data.kind, "mask", M.data.mask, "pe", M.data.pe_s, M.data.pe_g)
  end
end

local function ours(layer)
  return layer == M.L_CARD or layer == M.L_QUAD or layer == M.L_TEXT or layer == M.L_PLATE
end

-- Every instance parked hidden (the window closes).
local function hide_all()
  for _, L in ipairs(M.LAYERS) do
    for i = 0, VRFW.host.layers.count(L) - 1 do
      park(L, i)
    end
  end
  VRFW.move_badges.sync_row(M.L_PLATE, 0)       -- the plate's badge slots hide with it
end

function OnInit()
  if M == nil then
    Build()
  end
  M.data, M.placed, M.told = read(), false, false
  M.plate_filled, M.plate_failed = false, false
  M.fix, M.fixes, M.filled = {}, {}, {}
  M.seen, M.got, M.need = {}, 0, 0
  M.dx, M.dy = 0, 0
  VRFW.menu_event.on(M.LINK.PLACE, M.LINK.SCREEN, M.OWNER .. ":place", function(dx, dy, window_prio)
    M.dx, M.dy = tonumber(dx) or 0, tonumber(dy) or 0
    local base = tonumber(window_prio) or M.LINK.WINDOW_PRIO
    for key, over in pairs(M.LINK.OVER_WINDOW) do
      M.PRIO[key] = base + over
    end
    M.placed = true
    draw()
  end)
  VRFW.menu_event.on(M.LINK.HIDE, M.LINK.SCREEN, M.OWNER .. ":hide", function()
    M.data = nil
    pcall(hide_all)
  end)
  if M.data == nil then
    log("no pair question up: nothing to draw")
    M.told = true
    VRFW.menu_event.emit(M.LINK.DRAWN)
    return
  end
  VRFW.menu_event.emit(M.LINK.READY)
  log("panel screen up", VRFW.ids.hex_text(M.data.base), VRFW.ids.hex_text(M.data.partner))
end

-- every panel instance parked off screen from its setup on (never drawn at its default place)
function OnSetupLayer(layer, instance)
  if M ~= nil and ours(layer) then
    park(layer, instance or 0)
  end
end

-- An instance opens parked; the last one to open draws the panel when the window already stood.
function OnOpenLayer(layer, instance)
  if M == nil or not ours(layer) then
    return
  end
  park(layer, instance or 0)
  local key = layer .. ":" .. (instance or 0)
  if not M.seen[key] then
    M.seen[key] = true
    M.got = M.got + 1
    if all_open() then
      draw()
    end
  end
end

-- The plate settled again once its open animation ended (its place read after the animation moved it).
function OnOpenEndLayer(layer)
  if M == nil or layer ~= M.L_PLATE or M.data == nil then
    return
  end
  local ok, err = pcall(settle_plate)
  if not ok then
    log("plate settle failed", tostring(err))
  end
end
