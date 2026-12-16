-- The miximax pair panel's own screen (Menus/pair_panel.toml): while the bank asks «Miximax with <NAME>?» (or a bank
-- notice shows a pair), both cards with the Mix-Max glyph between them, the Ideal / Normal word under it, the passed
-- move on the game's move plate (a notice, which passes none: the crest and the name of the team that plays the pair, and
-- how many more do), and a band with the eight stats and the PE the pair adds (base gauge, the gain in
-- green, the new total and +gain; the favoured stats' names in green). The stats come from
-- CMND_VICTORYROADDELUXE_MIXIMAX_PREVIEW; art: Images/pair_panel.
-- Display only. The pair dialog (Patches/all/950_pair_dialog.lua: its contract holds the engine values this screen
-- depends on) opens this screen with the bank, so its layers set up while the bank loads, and closes it with the bank;
-- the general window tells where it stands (event PLACE: the pair of the dialog's params is drawn) and when it closes
-- (HIDE: every instance parked). Every instance is parked hidden at its setup and at its open while no pair is shown;
-- its layer group opens them with the screen (an instance that never opened is not drawn whatever its visibility), and
-- the panel is drawn once more when opens came after its draw. Log «pair_dialog»: «drawn», or «stuck loading N
-- layer(s)», with each layer's instances set up, opened, open now, loading and visible, then one «load state» of the
-- panel and of the bank under it (what keeps a layer from being drawn).
-- The panel comes in with the window (owner 2026-12-15): drawn as the window's band starts to open, the cards' half
-- slides in from the left edge and the stats' half from the right one (M.SLIDE; place() keeps where each instance stands).
-- The retail move plate fill (SetupCharaSkillItem) and the soccer helpers the move badges use.
pcall(INCLUDE, "LUA_PERSONAL_PLATE_INC")

local M = nil
local log = nil

-- The panel's names and layout; built at OnInit (VRFW exists only once the patch files ran, after this chunk loaded).
local function Build()
  local crc = VRFW.crc32
  local D = VictoryRoadDeluxe.pair_dialog
  local C = D.CONTRACT
  M = {D = D}
  M.OWNER = C.prefix .. "@panel"
  M.PREVIEW = VRFW.commands[C.command_preview]     -- (base, partner, move, partner set) -> ok, mask, g0..g8, kind, pe, pe favoured, pe base
  M.USES = VRFW.commands[C.command_uses]           -- (chara, move) -> uses, grade, uses of the next grade
  M.LOAD_STATE = crc("CMND_VRFW_MENU_LOAD_STATE")   -- (screen) -> why its layers are not set up, one line
  M.CHARA_STAT = VRFW.commands.CHARACTERREFORGED_CHARA_STAT                                        -- (card, stat) -> the card's stat
  M.STAT_COUNT = 9
  M.L_CARD = crc("victoryroaddeluxe_pair_card")                    -- x2: the base's and the partner's card
  M.L_QUAD = crc("victoryroaddeluxe_pair_quad")                    -- x40: band, glyph, gauges, crest and its line
  M.L_TEXT = crc("victoryroaddeluxe_pair_text")                    -- x28: the word, stat names, totals and gains
  M.L_PLATE = crc("victoryroaddeluxe_pair_plate")                  -- x1: the game's move plate
  M.L_TEAM = crc("victoryroaddeluxe_pair_team")                    -- x2: the team's name and «+N»
  M.LAYERS = {M.L_CARD, M.L_QUAD, M.L_TEXT, M.L_PLATE, M.L_TEAM}
  M.PLATE_NAME_NODE = VRFW.name_ids._text_sp01
  M.C = {
    VIS = VRFW.commands.SET_LAYER_VISIBLE, POS = VRFW.commands.SET_LAYER_LOCAL_POS, SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE,
    PRIO = VRFW.commands.SET_DRAW_PRIORITY, TEXT_PRIO = VRFW.commands.SET_MENU_TEXT_PRIORITY, SPRITE = VRFW.commands.SET_SPRITE,
    MESH = VRFW.commands.SET_MESH_VISIBLE, TEXT = VRFW.commands.SET_MENU_TEXT_STRING, TEXT_VIS = VRFW.commands.SET_MENU_TEXT_VISIBLE, STYLE = VRFW.commands.TEXT_STYLE,
    CARD_FILL = VRFW.commands.FILL_PLAYER_CARD_BY_STATUS, GPOS = VRFW.commands.LAYER_GLOBAL_POSITION,
    LOADING = VRFW.commands.IS_LOADING_LAYER, SHOWN = VRFW.commands.IS_LAYER_VISIBLE,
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
    DIVIDER = crc("victoryroaddeluxe_pair_panel_divider"),   -- the line between the crest and the team's name
    TRACK = crc("beans_bar_base01"),
    GAIN = crc("victoryroaddeluxe_page_gauge_gain"),
  }
  M.FILL = "victoryroaddeluxe_page_gauge_"     -- + a position colour: the ATRIBUTOS gauge fills
  M.STYLE = {
    LABEL = VRFW.name_ids.fs2_28_w_lc_2d2_001_sclw,            -- white, dark outline (the favoured ones with the green markup)
    VALUE = VRFW.name_ids.fs2_32_w_cc_2d2_001_sclw,             -- white, dark outline
    GAIN = VRFW.name_ids.fs2_28_w_cc_2d2_001_sclw,              -- with the green markup
    TAG = VRFW.name_ids.fs_22_b_cc_2d0_001_sclw,              -- the Ideal / Normal word under the glyph
  }
  M.GREEN = "[CPASSIVE01]"
  M.INK = {TEAM = 0xF0C37D, OTHERS = 0x9A9A9A}   -- the team's name (gold) and «+N» (grey), 0xRRGGBB
  M.MUTED = "[CGRAYOUT05]"         -- the game's grey-out text colour: the Ideal / Normal word
  M.TX = {IDEAL = crc(C.text_ideal), NORMAL = crc(C.text_normal), PE = crc(C.text_pe)}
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
    {stat = 8, text = crc(C.text_luck), col = "all"},
  }
  -- quad / text instances (the counts of Menus/pair_panel.toml)
  M.QI = {BAND = 0, GLYPH = 1, TRACK = 2, BASE = 10, GAIN = 18, RULE = 26, PE = 34,   -- the PE row: track, base, gain, rule
    CREST = 38, DIVIDER = 39}
  M.NQ = 40
  M.TI = {PILL = 0, LABEL = 1, VALUE = 9, GAIN = 17, PE = 25}
  M.NT = 28
  M.TEAM = {NAME = 0, OTHERS = 1}
  -- layout in screen px, y down, as the owner's picture of 2026-12-15 (window band y 320..760, question
  -- centre y 606, buttons y 691: everything stays over y 575)
  M.UI = {
    CARD = {{330, 434}, {710, 434}},                 -- card origins (plate x -101..111, y -60..72; face up to -89)
    GLYPH = {520, 416, 80},
    PLATE = {520, 541},                              -- the move plate's centre
    PILL = {520, 474},                               -- the Ideal / Normal word, centred under the glyph
    PLATE_DX = 9, PLATE_SCALE = 0.9,                 -- the game's plate (-266..247 around its origin) centred, ~460 wide
    BAND = {1350, 456, 980, 236},
    -- the team's row, centred under the cards: the crest's side, the line, the name's box (its layout's width), gaps
    TEAM = {520, 546}, CREST = 40, DIVIDER = {2, 34}, TEAM_NAME_W = 330, TEAM_GAP = 14,
    COL_X = {900, 1350}, ROW_Y = {366, 410, 454, 498}, PE_Y = 542, NAME_X = 0, NAME_W = 112, TRACK_X = 118, TRACK_W = 160,
    TRACK_H = 18, FILL_X = 5, FILL_W = 151, RULE_W = 3, TOTAL_X = 330, GAIN_X = 394,
  }
  M.OFF = {-4000, 4000}
  -- the slide in: its time, how far each half starts off its place, the x that parts the halves
  M.SLIDE = {SECONDS = 0.22, DISTANCE = 1100, MIDDLE = 840}
  M.PRIO = {BAND = C.prio_band, BACK = C.prio_back, FRONT = C.prio_front, CARD = C.prio_card, TEXT = C.prio_text}
  M.LAYER_NAMES = {[M.L_CARD] = "card", [M.L_QUAD] = "quad", [M.L_TEXT] = "text", [M.L_PLATE] = "plate",
    [M.L_TEAM] = "team"}
  log = D.log
end

local function cmd(...)
  return VRFW.host.menu_command(...)
end

local function text(id)
  local s = VRFW.host.text(id)
  return s ~= "" and s or nil
end

-- The pair the dialog shows, with the base's stats and what the pair adds; nil when no pair window is up.
local function read()
  local pair = M.D.pair()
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

-- Puts an instance where it stands, `M.off` px short of it while the panel slides in.
local function put(at)
  local side = at.cx < M.SLIDE.MIDDLE and -1 or 1
  cmd(M.C.POS, at.L, at.cx + M.dx + side * M.off, -(at.cy + M.dy), 0, at.i)
end

local function place(L, i, cx, cy, prio)
  local at = {L = L, i = i, cx = cx, cy = cy}
  M.at[L .. ":" .. i] = at
  put(at)
  cmd(M.C.PRIO, L, i, prio, true)
end

-- Hides an instance that is not drawn.
local function park(L, i)
  M.at[L .. ":" .. i] = nil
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

local function text_on(L, i, s, style, x, y)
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

local function text_at(i, s, style, x, y)
  text_on(M.L_TEXT, i, s, style, x, y)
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

-- The crest of the team row on its quad, once its texture is in (the row keeps its place meanwhile).
local function draw_crest(path, key, x, y)
  if not VRFW.paint.texture_in(path) then
    park(M.L_QUAD, M.QI.CREST)
    return
  end
  local side = M.UI.CREST
  quad(M.QI.CREST, VRFW.crc32(path), VRFW.crc32(key), x + side / 2, y, side, side, M.PRIO.FRONT)
end

-- The width text `s` takes on instance `i` of the team layer in `style`, at most its box.
local function team_width(i, s, style)
  cmd(M.C.STYLE, M.L_TEAM, i, M.TEXT_ON, style)
  return math.min(VRFW.text_fold.measure(M.L_TEAM, i, M.TEXT_ON, s) or M.UI.TEAM_NAME_W, M.UI.TEAM_NAME_W)
end

-- The team that plays the pair (a notice): crest | name +N, the whole row centred under the cards; nothing without one.
local function draw_team()
  local team, U, L = M.team, M.UI, M.L_TEAM
  if team == nil then
    park(M.L_QUAD, M.QI.CREST)
    park(M.L_QUAD, M.QI.DIVIDER)
    park(L, M.TEAM.NAME)
    park(L, M.TEAM.OTHERS)
    return
  end
  local style, others = M.STYLE.LABEL, team.others > 0 and "+" .. team.others or nil
  local name_w = team_width(M.TEAM.NAME, team.name, style)
  local width = name_w
  if team.crest ~= nil then
    width = width + U.CREST + 2 * U.TEAM_GAP + U.DIVIDER[1]
  end
  if others ~= nil then
    width = width + U.TEAM_GAP + team_width(M.TEAM.OTHERS, others, style)
  end
  local x, y = U.TEAM[1] - width / 2, U.TEAM[2]
  if team.crest ~= nil then
    draw_crest(team.crest, team.key, x, y)
    x = x + U.CREST + U.TEAM_GAP
    quad(M.QI.DIVIDER, M.TX_PANEL, M.SPR.DIVIDER, x + U.DIVIDER[1] / 2, y, U.DIVIDER[1], U.DIVIDER[2], M.PRIO.FRONT)
    x = x + U.DIVIDER[1] + U.TEAM_GAP
  else
    park(M.L_QUAD, M.QI.CREST)
    park(M.L_QUAD, M.QI.DIVIDER)
  end
  text_on(L, M.TEAM.NAME, team.name, style, x, y)
  cmd(VRFW.commands.TEXT_COLOUR, L, M.TEAM.NAME, M.TEXT_ON, true, VRFW.text_colour(M.INK.TEAM))
  text_on(L, M.TEAM.OTHERS, others, style, x + name_w + U.TEAM_GAP, y)
  cmd(VRFW.commands.TEXT_COLOUR, L, M.TEAM.OTHERS, M.TEXT_ON, true, VRFW.text_colour(M.INK.OTHERS))
end

-- Keeps the team of the next notice and asks for its crest's texture: the row is drawn again when it comes in later.
local function set_team(name, emblem, others)
  local team = {name = tostring(name or ""), others = tonumber(others) or 0}
  M.team = team
  local id = tonumber(emblem) or 0
  local key = id ~= 0 and VRFW.host.command(VRFW.commands.VRFW_EMBLEM_KEY, id) or nil
  if type(key) ~= "string" or key == "" then
    return
  end
  team.key, team.crest = key, VRFW.atlases.EMBLEM_FOLDER .. key .. ".g4tx"
  VRFW.paint.texture(team.crest, M.OWNER .. ":crest", function()
    if M.team == team and M.drawn then
      draw_team()
    end
  end)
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
    for i = Q.BAND, Q.PE + 3 do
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

-- The plate moved onto its centre once the slide ended: each pass moves it by what it still lies off (its origin is not its centre).
local function settle_plate()
  local U = M.UI
  if M.off == 0 and M.plate_filled and not settle(M.L_PLATE, 0, U.PLATE[1] + U.PLATE_DX + M.dx, U.PLATE[2] + M.dy) then
    draw_plate()
  end
end

local function draw_parts()
  for i = 0, 1 do
    draw_card(i)
  end
  draw_move()
  draw_stats()
  draw_team()
  settle_plate()
end

-- The layers with an instance not set up or still loading (count), and one entry per layer: its instances, the ones
-- set up and opened so far (callbacks), then the ones the game answers open, still loading and visible now.
local function layer_states()
  local out, stuck = {}, 0
  for k, L in ipairs(M.LAYERS) do
    local all, open, loading, shown = VRFW.host.layers.count(L), 0, 0, 0
    for i = 0, all - 1 do
      open = open + (VRFW.host.layers.open(L, i) == true and 1 or 0)
      loading = loading + (cmd(M.C.LOADING, L, i) == true and 1 or 0)
      shown = shown + (cmd(M.C.SHOWN, L, i) == true and 1 or 0)
    end
    if loading > 0 or (M.set_up[L] or 0) < all then
      stuck = stuck + 1
    end
    out[k] = string.format("%s %d: set up %d, opened %d, open now %d, loading %d, visible %d", M.LAYER_NAMES[L], all,
      M.set_up[L] or 0, M.opened[L] or 0, open, loading, shown)
  end
  return stuck, table.concat(out, "; ")
end

-- One line of what the panel's and the bank's layers wait for, once per outcome.
local function log_load_state()
  local function load_state(menu)
    return select(2, pcall(VRFW.host.real_command, M.LOAD_STATE, menu))
  end
  log("load state", load_state(M.D.SCREEN), "bank", load_state(VRFW.param.get(M.D.K.OWNER)))
end

-- The question's one outcome line: «drawn», or «stuck loading N layer(s)» while a layer is not set up (and «drawn» once
-- more when it came later).
local function tell()
  local stuck, states = layer_states()
  local d = M.data
  if stuck > 0 then
    if not M.stuck then
      M.stuck = true
      log("stuck loading", stuck, "layer(s)", VRFW.ids.hex_text(d.base), VRFW.ids.hex_text(d.partner), states)
      log_load_state()
    end
  elseif M.stuck or not M.drawn then
    log("drawn", M.stuck and "late" or "", VRFW.ids.hex_text(d.base), VRFW.ids.hex_text(d.partner),
      VRFW.ids.hex_text(d.move), "kind", d.kind, "mask", d.mask, "pe", d.pe_s, d.pe_g, states)
    log_load_state()
    M.stuck = false
  end
end

-- Draws the panel once the window has stood (PLACE); the window never waits for it.
local function draw()
  if M.data == nil or not M.placed then
    return
  end
  if not M.drawn then
    M.off, M.slide = M.SLIDE.DISTANCE, VRFW.key_repeat.wait_seconds(M.SLIDE.SECONDS)        -- Step starts the clock, so this draw's own time is not slide time
  end
  local ok, err = pcall(draw_parts)
  if not ok then
    log("draw failed", tostring(err))
    return
  end
  tell()
  if not M.drawn then
    M.drawn = true
    VRFW.param.replace(M.D.K.DRAWN, 1)
  end
end

-- One frame of the slide in (it slows down towards its end); its last one settles the move plate.
local function slide()
  M.slide:start()
  local over = M.slide:over()
  M.off = over and 0 or M.SLIDE.DISTANCE * (1 - M.slide:progress()) ^ 3
  for _, at in pairs(M.at) do
    put(at)
  end
  if over then
    M.slide = nil
    settle_plate()
  end
end

local function ours(layer)
  return layer == M.L_CARD or layer == M.L_QUAD or layer == M.L_TEXT or layer == M.L_PLATE or layer == M.L_TEAM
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

-- No pair shown: the next PLACE draws a new one (cards, plate and its place filled again).
local function forget()
  M.data, M.team, M.placed, M.drawn, M.again, M.stuck = nil, nil, false, false, false, false
  M.plate_filled, M.plate_failed = false, false
  M.fix, M.fixes, M.filled = {}, {}, {}
  M.at, M.off, M.slide = {}, 0, nil
  M.dx, M.dy = 0, 0
end

function OnInit()
  if M == nil then
    Build()
  end
  forget()
  M.set_up, M.opened = {}, {}
  local D = M.D
  VRFW.menu_event.on(D.EVENT.TEAM, D.SCREEN, M.OWNER .. ":team", set_team)
  VRFW.menu_event.on(D.EVENT.PLACE, D.SCREEN, M.OWNER .. ":place", function(dx, dy)
    if M.data == nil then
      M.data = read()
    end
    M.dx, M.dy = tonumber(dx) or 0, tonumber(dy) or 0
    M.placed = true
    draw()
  end)
  VRFW.menu_event.on(D.EVENT.HIDE, D.SCREEN, M.OWNER .. ":hide", function()
    forget()
    pcall(hide_all)
  end)
  VRFW.menu_event.emit(D.EVENT.READY)
end

-- every panel instance parked off screen from its setup on (never drawn at its default place)
function OnSetupLayer(layer, instance)
  if M ~= nil and ours(layer) then
    M.set_up[layer] = (M.set_up[layer] or 0) + 1
    park(layer, instance or 0)
  end
end

-- An instance opens parked; those that open once the panel is drawn are drawn again together in the next Step.
function OnOpenLayer(layer, instance)
  if M == nil or not ours(layer) then
    return
  end
  M.opened[layer] = (M.opened[layer] or 0) + 1
  if M.drawn and M.data ~= nil then
    M.again = true
  else
    park(layer, instance or 0)
  end
end

-- frame-calls: the instances' places during the slide in (M.SLIDE.SECONDS); none to the game in a quiet frame (flags)
function Step()
  if M ~= nil and M.again then
    M.again = false
    draw()
  end
  if M ~= nil and M.slide ~= nil then
    slide()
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
