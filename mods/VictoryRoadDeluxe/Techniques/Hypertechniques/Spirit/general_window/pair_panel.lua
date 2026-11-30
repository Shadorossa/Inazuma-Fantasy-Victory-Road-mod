-- The miximax pair panel of the partner bank's question (CharacterReforged's pair confirmation, ported): while the
-- bank's move step asks «Miximax with <NAME>?» (VRFW.bank_pick spec.confirm with panel VictoryRoadDeluxe.miximax_pair_panel),
-- the game's card window (type 191) shows, instead of its single card, both cards with the Mix-Max glyph between them,
-- the Ideal / Normal word under it, the passed move on the game's move plate, and a band with the eight stats and the
-- PE the pair adds (base gauge, the gain in green, the new total and +gain; the favoured stats' names in green). The
-- stats come from CMND_VICTORYROADDELUXE_MIXIMAX_PREVIEW. Layers: Menus/pair_panel.toml; art: Images/pair_panel.
-- Definitions only at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.pair_panel == nil and VRFW.host.stem() ~= nil then
  local M = {}
  VictoryRoadDeluxe.pair_panel = M
  local crc = VRFW.crc32
  M.ID = "VictoryRoadDeluxe.pair_panel"
  M.PANEL = crc("VictoryRoadDeluxe.miximax_pair_panel")             -- the bank question's panel id (skill board spirit.lua)
  M.PREVIEW = crc("CMND_VICTORYROADDELUXE_MIXIMAX_PREVIEW")         -- (base, partner, move) -> ok, mask, g0..g8, kind, pe, pe favoured, pe base
  M.CHARA_STAT = 1938088826                                        -- (card, stat) -> the card's stat
  M.STAT_COUNT = 9
  M.L_CARD = crc("victoryroaddeluxe_pair_card")                    -- x2: the base's and the partner's card
  M.L_QUAD = crc("victoryroaddeluxe_pair_quad")                    -- x42: glyph, band and gauges
  M.L_TEXT = crc("victoryroaddeluxe_pair_text")                    -- x28: the word, stat names, totals and gains
  M.L_PLATE = crc("victoryroaddeluxe_pair_plate")                  -- x1: the game's move plate
  M.LAYERS = {M.L_CARD, M.L_QUAD, M.L_TEXT, M.L_PLATE}
  M.PLATE_NAME_NODE = 3359986143
  M.WINDOW = 292844459             -- general_win (the window layer of type 191)
  M.C = {
    EXISTS = 262659071, OPEN = 629267548, OPEN_ARRAY = 2152386330, CLOSE_ARRAY = 2323943931, VIS = 711242136,
    POS = 1389957207, SCALE = 3778714801, PRIO = 1491630496, TEXT_PRIO = 1848885328, SPRITE = VRFW.commands.SET_SPRITE,
    MESH = 3405944500, TEXT = 1083631230, TEXT_VIS = 1505208242, STYLE = VRFW.commands.TEXT_STYLE,
    TEXT_GET = VRFW.commands.TEXT_GET, CARD_FILL = VRFW.commands.FILL_PLAYER_CARD_BY_STATUS, IS_OPEN = 2640875187,
    IS_VISIBLE = 1262717583, GET_PRIO = 1018283794, GPOS = VRFW.commands.LAYER_GLOBAL_POSITION,
  }
  -- Atlases.
  M.TX_COMMON = crc("#/menu/200_icon/15_icon_common/icon_common.g4tx")
  M.TX_PAGE = crc("#/menu/102_team/team11/victoryroaddeluxe_page/victoryroaddeluxe_page.g4tx")   -- the page's gauge fills
  M.TX_PANEL = crc("#/menu/102_team/victoryroaddeluxe_own/victoryroaddeluxe_pair_panel.g4tx")     -- band and rule
  M.TX_TRACK = crc("#/menu/102_team/team13/team13_16/team13_16.g4tx")
  M.QUAD_SLOT, M.Q = 1909474081, 36          -- cmn01_10: icon_new01 slot, 36 px
  M.TEXT_ON, M.TEXT_OFF = 931545948, 3705682548
  M.ROW_MESHES = {3025401186, 486732393, 376662541, 3232607807, 1516082254, 3292070381, 1712955010}  -- save01_02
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
  -- quad / text instances
  M.QI = {BAND = 0, GLYPH = 1, TRACK = 2, BASE = 10, GAIN = 18, RULE = 26, PE = 34}   -- the PE row: track, base, gain, rule
  M.NQ = 42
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
  M.PRIO = {BAND = 881, BACK = 883, FRONT = 884, CARD = 885, TEXT = 886, BTN = 890}
  M.WINDOW_PRIO = 880
  M.PRIO_OVER_WINDOW = {BAND = 1, BACK = 3, FRONT = 4, CARD = 5, TEXT = 6, BTN = 10}
  M.YN = {L = 1465363740 --[[general_win_yn_btn]], CURSOR = 1319214747 --[[general_win_btn_cursor]],
    DX = 300, DY = 150}   -- the buttons' text node: VRFW.window_buttons.TEXT_NODE
  -- Window centre measured from the game's card attach (screen pixels, y down).
  M.RETAIL_CARD = 1973487846       -- team00_01_chara_card_for_soccer (general_window's own card)
  M.CARD_ABOVE_CENTRE = 101
  M.DESIGN_CENTRE = {960, 540}
  M.ANCHOR_BOX = {400, 200, 1520, 900}   -- a plausible window centre lies within x / y min..max

  local function log(...)
    M.logger = M.logger or VRFW.logger.new("VictoryRoadDeluxe pair panel")
    M.logger(...)
  end

  local function cmd(...)
    return VRFW.host.menu_command(...)
  end

  local function text(id)
    local s = VRFW.host.command(M.C.TEXT_GET, id)
    return (type(s) == "string" and s ~= "") and s or nil
  end

  -- The pair the bank asks about, with the base's stats and what the pair adds; nil when no such question is up.
  function M.read()
    local pair = VRFW.bank_pick.confirmation(M.PANEL)
    if pair == nil or pair.base == 0 or pair.card == 0 then
      return nil
    end
    local d = {base = pair.base, partner = pair.card, move = pair.move, kind = 0, mask = 0, s = {}, g = {}, pe_s = 0,
      pe_g = 0, pe_f = false}
    local r = table.pack(VRFW.host.command(M.PREVIEW, d.base, d.partner, d.move))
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

  function M.fav(d, stat)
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
    cmd(M.C.VIS, L, i, M.shown)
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
    cmd(M.C.VIS, L, i, M.shown)
  end

  -- A gauge on quads track + base + gain + rule from quad `q`, with `base` and `gain` against `top`.
  local function gauge(q_track, q_base, q_gain, q_rule, x0, y, col, base, gain, top)
    local U = M.UI
    local tx = x0 + U.TRACK_X
    quad(q_track, M.TX_TRACK, M.SPR.TRACK, tx + U.TRACK_W / 2, y, U.TRACK_W, U.TRACK_H, M.PRIO.BACK)
    local fx = tx + U.FILL_X
    local wb = math.max(2, U.FILL_W * base / top)
    local wg = U.FILL_W * gain / top
    quad(q_base, M.TX_PAGE, crc(M.FILL .. col), fx + wb / 2, y, wb, U.TRACK_H, M.PRIO.FRONT)
    if wg >= 1 then
      quad(q_gain, M.TX_PAGE, M.SPR.GAIN, fx + wb + wg / 2, y, wg, U.TRACK_H, M.PRIO.FRONT)
      quad(q_rule, M.TX_PANEL, M.SPR.RULE, fx + wb, y, U.RULE_W, U.TRACK_H - 6, M.PRIO.FRONT + 1)
    else
      park(M.L_QUAD, q_gain)
      park(M.L_QUAD, q_rule)
    end
  end

  function M.draw_card(i)
    local d = M.data
    if not M.filled[i] then
      M.filled[i] = true
      VRFW.formation_card_extra = VRFW.formation_card_extra or {}
      VRFW.formation_card_extra[M.L_CARD] = true
      local ok, err = VRFW.host.try_menu_command(M.C.CARD_FILL, M.L_CARD, i, i == 0 and d.base or d.partner, true, false,
        0, 0, 0, false, false, 0, 0, false, false, 0, false, false, false, false, false, 1)
      if not ok then
        log("card fill failed", i, tostring(err))
      end
      if type(NotVisibleCharaCardInfo) == "function" then
        NotVisibleCharaCardInfo(M.L_CARD, i)
      end
    end
    local o = M.UI.CARD[i + 1]
    cmd(M.C.SCALE, M.L_CARD, 1, 1, 1, i)
    place(M.L_CARD, i, o[1], o[2], M.PRIO.CARD)
    cmd(M.C.VIS, M.L_CARD, i, M.shown)
  end

  -- The move on the game's move plate, at the partner's grade: the plate as the retail fill leaves it (the move's own
  -- name, AT label and power, or the armour logo of an aura move, focus frame and AT placeholder hidden) and its badge
  -- strip (VRFW move badges: the first badge in the plate's quad, the next ones in the slots of Menus/pair_panel.toml).
  -- The plate's scale goes through the move badges, so its badge slots take the same size.
  function M.draw_plate()
    local d, U, L = M.data, M.UI, M.L_PLATE
    if d.move == 0 or not M.opened.plate then
      return
    end
    if cmd(M.C.IS_OPEN, L, 0) ~= true then
      cmd(M.C.OPEN, L, 0)
    end
    if not M.plate_filled then
      local ok, err = VRFW.ui_plates.move_plate.row(L, 0, d.partner, d.move)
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
    cmd(M.C.VIS, L, 0, M.shown)
    VRFW.move_badges.sync_row(L, 0)
  end

  function M.draw_move()
    local d, U = M.data, M.UI
    local g = U.GLYPH
    quad(M.QI.GLYPH, M.TX_COMMON, M.SPR.GLYPH, g[1], g[2], g[3], g[3], M.PRIO.FRONT)
    M.draw_plate()
    local word = (d.kind == 1 or d.kind == 2) and text(d.kind == 2 and M.TX.IDEAL or M.TX.NORMAL) or nil
    text_at(M.TI.PILL, word and (M.MUTED .. word .. "[C]") or nil, M.STYLE.TAG, U.PILL[1], U.PILL[2])
  end

  function M.draw_stats()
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
      text_at(T.LABEL + i, M.fav(d, c.stat) and (M.GREEN .. name .. "[C]") or name, M.STYLE.LABEL,
        x0 + U.NAME_X + U.NAME_W / 2, y)
      text_at(T.VALUE + i, tostring(base + gain), M.STYLE.VALUE, x0 + U.TOTAL_X, y)
      text_at(T.GAIN + i, gain > 0 and (M.GREEN .. "+" .. gain .. "[C]") or nil, M.STYLE.GAIN, x0 + U.GAIN_X, y)
    end
    M.draw_pe()
  end

  function M.draw_pe()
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

  -- The instance's screen position (y down), nil when unread.
  local function screen_pos(L, i)
    local x, y = cmd(M.C.GPOS, L, i)
    if type(x) ~= "number" or type(y) ~= "number" then
      return nil
    end
    return x, -y
  end

  -- Moves instance i of L by what it lies off target tx, ty (at most twice): true when it stands there.
  function M.settle(L, i, tx, ty)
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

  -- The yes / no buttons of the question under the panel, at the measured window centre.
  function M.buttons()
    local B = M.YN
    if M.anchor == nil or cmd(M.C.IS_OPEN, B.L, 1) ~= true then   -- a notice keeps the game's single button
      return
    end
    local wx, wy = M.anchor[1], M.anchor[2]
    for i = 0, 1 do
      if cmd(M.C.IS_OPEN, B.L, i) == true then
        cmd(M.C.PRIO, B.L, i, M.PRIO.BTN, true)
        cmd(M.C.TEXT_PRIO, B.L, i, VRFW.window_buttons.TEXT_NODE, M.PRIO.BTN + 1)
        cmd(M.C.VIS, B.L, i, true)
        if not M.settle(B.L, i, wx + (i == 0 and -B.DX or B.DX), wy + B.DY) then
          local fix = M.fix[B.L .. ":" .. i]
          if fix ~= nil then
            cmd(M.C.POS, B.L, fix[1], -fix[2], 0, i)
          end
        end
      end
    end
    if cmd(M.C.IS_OPEN, B.CURSOR, 0) == true then
      cmd(M.C.PRIO, B.CURSOR, 0, M.PRIO.BTN + 2, true)
    end
  end

  -- The window centre, measured once from the game's own card (kept hidden: the panel replaces it).
  function M.measure_anchor()
    local open = cmd(M.C.IS_OPEN, M.RETAIL_CARD, 0) == true
    if open then
      cmd(M.C.VIS, M.RETAIL_CARD, 0, false)
    end
    if M.anchor ~= nil or not open then
      return
    end
    local x, y = screen_pos(M.RETAIL_CARD, 0)
    if x == nil then
      return
    end
    y = y + M.CARD_ABOVE_CENTRE
    local box = M.ANCHOR_BOX
    if x < box[1] or x > box[3] or y < box[2] or y > box[4] then
      log("anchor not plausible", math.floor(x + 0.5), math.floor(y + 0.5))
      return
    end
    M.anchor = {x, y}
    M.dx, M.dy = x - M.DESIGN_CENTRE[1], y - M.DESIGN_CENTRE[2]
    log("window centre", math.floor(x + 0.5), math.floor(y + 0.5))
  end

  -- The panel's priorities over the window's own.
  function M.follow_window()
    if M.window_prio ~= nil then
      return
    end
    local prio = cmd(M.C.GET_PRIO, M.WINDOW, 0)
    if type(prio) ~= "number" then
      return
    end
    M.window_prio = prio
    local base = math.max(prio, M.WINDOW_PRIO)
    for key, over in pairs(M.PRIO_OVER_WINDOW) do
      M.PRIO[key] = base + over
    end
  end

  function M.draw()
    if M.data == nil then
      return
    end
    M.follow_window()
    M.measure_anchor()
    for i = 0, 1 do
      if M.opened[M.L_CARD .. ":" .. i] then
        M.draw_card(i)
      end
    end
    if M.opened.quads and M.opened.texts then
      M.draw_move()
      M.draw_stats()
      if not M.logged and M.shown then
        M.logged = true
        log("panel drawn", VRFW.ids.hex_text(M.data.base), VRFW.ids.hex_text(M.data.partner), VRFW.ids.hex_text(M.data.move),
          "kind", M.data.kind, "mask", M.data.mask, "pe", M.data.pe_s, M.data.pe_g)
      end
    end
  end

  local function draw()
    local ok, err = pcall(M.draw)
    if not ok then
      log("draw failed", tostring(err))
    end
  end

  local function layers_exist()
    for _, L in ipairs(M.LAYERS) do
      if cmd(M.C.EXISTS, L) ~= true then
        return false
      end
    end
    return true
  end

  local function ours(layer)
    return layer == M.L_CARD or layer == M.L_QUAD or layer == M.L_TEXT or layer == M.L_PLATE
  end

  function M.reset()
    M.data, M.shown, M.logged = nil, false, false
    M.plate_filled, M.plate_failed = false, false
    M.fix, M.fixes = {}, {}
    M.opened, M.filled = {}, {}
    M.anchor, M.dx, M.dy = nil, 0, 0
    M.window_prio = nil
  end
  M.reset()

  function M.open(d)
    M.data = d
    for i = 0, 1 do
      if type(NameSetting_CharaCard) == "function" then
        NameSetting_CharaCard(M.L_CARD, i)
      end
    end
    for _, L in ipairs(M.LAYERS) do
      cmd(M.C.OPEN_ARRAY, L)
    end
    log("panel opening", VRFW.ids.hex_text(d.base), VRFW.ids.hex_text(d.partner))
  end

  -- The type 190 / 191 setup: the panel opens instead of the game's single card when the bank asks about a pair.
  VRFW.host.wrap_once("setupChangeAvatarRarity", M.ID, function(prev, ...)
    M.reset()
    local d = M.read()
    if d ~= nil then
      if layers_exist() then
        M.open(d)
      else
        log("panel layers missing in general_window (menu data): the game's card")
      end
    end
    return prev(...)
  end)

  -- every panel instance parked off screen from its setup on (never drawn at its default place)
  VRFW.host.wrap_once("OnSetupLayer", M.ID, function(prev, layer, instance, ...)
    local r = table.pack(prev(layer, instance, ...))
    if ours(layer) then
      park(layer, instance or 0)
    end
    return table.unpack(r, 1, r.n)
  end)

  VRFW.host.wrap_once("OnOpenLayer", M.ID, function(prev, layer, instance, ...)
    local r = table.pack(prev(layer, instance, ...))
    if layer == M.RETAIL_CARD and M.data ~= nil then
      cmd(M.C.VIS, M.RETAIL_CARD, 0, false)          -- the panel replaces the game's own card
    end
    if ours(layer) then
      park(layer, instance or 0)                     -- shown by draw once the window has opened
      if M.data ~= nil then
        if layer == M.L_CARD then
          M.opened[layer .. ":" .. (instance or 0)] = true
        elseif layer == M.L_QUAD then
          M.opened.quads = true
        elseif layer == M.L_TEXT then
          M.opened.texts = true
        else
          M.opened.plate = true
        end
        -- one draw when the window is up (OnOpenEndLayer), not one per instance of the 70 that open before it
        if M.shown then
          draw()
        end
      end
    end
    return table.unpack(r, 1, r.n)
  end)

  -- The plate and the yes / no buttons moved to where they belong (one settle pass; each pass moves them by what they
  -- still lie off, at most twice), then the panel drawn.
  local function settle_and_draw()
    if M.plate_filled then
      local U = M.UI
      pcall(M.settle, M.L_PLATE, 0, U.PLATE[1] + U.PLATE_DX + M.dx, U.PLATE[2] + M.dy)
    end
    local ok, err = pcall(M.buttons)
    if not ok then
      log("buttons failed", tostring(err))
    end
    draw()
  end

  -- Everything runs on the window's own layer callbacks, nothing per frame: the game's card has its place once its open
  -- animation ends (the window centre is measured from it, the card hidden: the panel replaces it), the panel shows
  -- when the window's open animation has ended (the band is up), as the game's card does, and the yes / no buttons
  -- settle when theirs end.
  VRFW.host.wrap_once("OnOpenEndLayer", M.ID, function(prev, layer, ...)
    local r = table.pack(prev(layer, ...))
    if M.data == nil then
      return table.unpack(r, 1, r.n)
    end
    if layer == M.RETAIL_CARD then
      pcall(M.measure_anchor)
      if M.shown then
        settle_and_draw()
      end
    elseif layer == M.WINDOW and not M.shown then
      M.shown = true
      pcall(M.measure_anchor)
      settle_and_draw()
    elseif layer == M.YN.L and M.shown then
      settle_and_draw()
    end
    return table.unpack(r, 1, r.n)
  end)

  VRFW.host.wrap_once("CloseBasaraShopLayer", M.ID, function(prev, ...)
    if M.data ~= nil then
      for _, L in ipairs(M.LAYERS) do
        cmd(M.C.CLOSE_ARRAY, L)
      end
      -- the plate's badge slots hide with it
      VRFW.move_badges.sync_row(M.L_PLATE, 0)
      M.reset()
    end
    return prev(...)
  end)
end
