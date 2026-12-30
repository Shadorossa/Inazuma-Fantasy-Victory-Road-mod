INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_PROG_COMMON")

-- The framework names are read in Names() at the first callback: VRFW exists only once the patch files ran, after this
-- chunk loaded (docs/framework/recipes.md, menu screen scripts).
local CMD, C, L, L_LINE, LINE_TEXT, FN, QUAD, SY_MOVE, SY_ERROR, MINI, FLAT
local QUAD_SIDE = 36               -- the cmn01_10 quad side

local function Names()
  CMD = { CLUB = VRFW.commands.BASICQOL_CLUB_STATS, TOTALS = VRFW.commands.BASICQOL_CLUB_TOTALS,
    ROW = VRFW.commands.BASICQOL_CLUB_STATS_ROW, HISTORY_ROW = VRFW.commands.BASICQOL_CLUB_HISTORY_ROW,
    DETAIL = VRFW.commands.BASICQOL_CLUB_HISTORY_DETAIL }
  C = {
    LANG = VRFW.commands.GET_LANGUAGE_CODE, SND = VRFW.commands.SND_PLAY, POS = VRFW.commands.SET_LAYER_LOCAL_POS, SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE,
    SPRITE = VRFW.commands.SET_SPRITE, ALPHA = VRFW.commands.SET_LAYER_MODEL_ALPHA, MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE, SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,
    PRIM_COLOR = VRFW.commands.SET_PRIM_COLOR, TEXT_COLOUR = VRFW.commands.TEXT_COLOUR, MAP_NAME = VRFW.commands.GET_MAP_NAME,
  }
  -- the page's layers (Menus/menu.toml)
  L = { BACK = VRFW.crc32("basicqol_cst_back"), PLATE = VRFW.crc32("basicqol_cst_plate"), ICON = VRFW.crc32("basicqol_cst_icon"),
    FACE = VRFW.crc32("basicqol_cst_face"), TEXT = VRFW.crc32("basicqol_cst_text") }
  L_LINE = VRFW.crc32("mainmenu90_05_content_guide_line01")
  LINE_TEXT = VRFW.crc32("_text_guide01")
  -- the anchor's functions (crc32 of the cmd row names)
  FN = { [VRFW.crc32("basicqol_cst_up")] = "up", [VRFW.crc32("basicqol_cst_down")] = "down",
    [VRFW.crc32("basicqol_cst_tab_prev")] = "tab", [VRFW.crc32("basicqol_cst_tab_next")] = "tab",
    [VRFW.crc32("basicqol_cst_mode_prev")] = "mode_prev", [VRFW.crc32("basicqol_cst_mode_next")] = "mode_next",
    [VRFW.crc32("basicqol_cst_sort")] = "sort" }
  QUAD = VRFW.crc32("icon_new01")            -- icon_new01: the cmn01_10 quad's sprite slot
  SY_MOVE, SY_ERROR = VRFW.crc32("sy0005"), VRFW.crc32("sy0003")
  -- the white shapes the page tints (VRFW.ui_palette's atlas: no theme recolours it, so a tint gives its colour exactly)
  FLAT = { tex = VRFW.ui_palette.ATLAS, square = VRFW.ui_palette.SQUARE, circle = VRFW.ui_palette.CIRCLE }
  -- the kit minifaces' nodes
  MINI = { MESH = VRFW.crc32("_icon_chr_dmy01"), SLOT = VRFW.crc32("icon_chr_dmy01"), PX = 64, CX = 63,
    TEXT = VRFW.crc32("_text_name01"), TEXT_VISIBLE = VRFW.commands.SET_MENU_TEXT_VISIBLE,
    HIDE = { VRFW.crc32("_icon_check_box01"), VRFW.crc32("_icon_check01"), VRFW.crc32("_chr_line01"), VRFW.crc32("_icon_series_dmy01"), VRFW.crc32("_icon_series_dmy02"), VRFW.crc32("_icon_series_dmy03"), VRFW.crc32("_chr_base01") } }
end

-- retail text rules: no outline (2d0); white for the open tab and the bands, grey (k) for the other tab, headings,
-- empty values and dim lines, blue for numbers, green / red for good / bad numbers
local STYLE = {
  section = "fs_26_w_lc_2d0_001", label = "fs_22_k_lc_2d0_001_nr_sclw", value = "fs_32_b_lc_2d0_001",
  good = "fs_32_g_lc_2d0_001", bad = "fs_32_r_lc_2d0_001", empty = "fs_32_k_lc_2d0_001",
  name = "fs_28_b_lc_2d0_001", cell = "fs_28_b_lc_2d0_001", cell_bad = "fs_28_r_lc_2d0_001_nr",
  head = "fs_28_k_lc_2d0_001", dim = "fs_28_k_lc_2d0_001", pill = "fs_28_w_lc_2d0_001", score = "fs_48_w_lc_2d0_001",
}
-- the tints of the plain quads (pills, dots, bars, medals, the form lines)
local TINT = {
  white = { 1, 1, 1 }, win = { 0.24, 0.70, 0.36 }, draw = { 0.56, 0.58, 0.62 }, loss = { 0.85, 0.27, 0.24 },
  club = { 0.24, 0.48, 0.86 },
  medal = { { 0.93, 0.74, 0.20 }, { 0.72, 0.75, 0.79 }, { 0.78, 0.50, 0.26 } },
}
-- the exact inks (0xRRGGBB, VRFW.commands.TEXT_COLOUR) of the closed tab on the gold band and of a rank on its medal
local INK = { tab_off = 0x5C3E16, medal = 0x221E18 }
local RESULT_TINT = { TINT.win, TINT.draw, TINT.loss }
local RESULT_LETTER = { "ResultWin", "ResultDraw", "ResultLoss" }
-- the palette roles (VRFW.ui_palette) of the page's own plain boxes and the empty part of its bars
local ROLE = { box = "panel", track = "cell", line = "cell" }
local KEY_GAP, TAB_GAP = 10, 40   -- space between a key glyph and its words, space between the two tabs
-- bottom: the lowest y the page draws at; the retail guide line under it («Totales del club desde…»,
-- mainmenu90_05_content_guide_line01) starts at about 917 (owner shot 2026-12-08), so the lists end above it
local P = { x = 60, width = 1800, top = 84, bottom = 900, block_title = 32, cell_h = 84, cell_gap = 10, block_gap = 16,
  section_h = 40, columns_h = 32, row_h = 52, row_gap = 2, history_rows = 5, face = 44, facebox = 48,
  band_gap = 10, head_gap = 6, bar_w = 8, bar_gap = 16, detail_gap = 14, box_gap = 12, box_pad = 20,
  records_w = 600, records_gap = 20, dot = 18, dot_gap = 8, pill_w = 104, pill_h = 38, medal = 40,
  goal_line = 34, mvp_h = 64, form_label = 22,
  figure_mid = 13,   -- from a figure's text line down to the middle of the text and its bar
  filter_at = 0.6 }   -- filter_at: the mode filter's centre, as a share of the band (between the tabs and the right end)
-- the players list leaves room for the records box on its right
P.players_w = P.width - P.records_w - P.records_gap
-- the history list spans the page; its scrollbar sits on its right edge
P.history_w = P.width
-- the first list row's top: under the totals, the band and the column heads
P.list_top = P.top + P.block_title + P.cell_h + P.band_gap + P.section_h + P.head_gap + P.columns_h + P.head_gap
-- the players list shows the rows that fit above the bottom (scrolled with a scrollbar past them); the match history
-- shows the matches it has, history_rows at most, and the selected match's boxes fill the rest under them
P.player_rows = math.floor((P.bottom - P.list_top + P.row_gap) / (P.row_h + P.row_gap))
-- the players columns (centres; name and goals per match: left edges); every column sits inside the row frame, whose
-- right end (slanted cap) is at P.x + players_w - bar_w - bar_gap
local COL = { rank = 100, face = 158, name = 196, matches = 640, goals = 750, assists = 860, mvp = 970, gpm = 1032,
  gpm_bar = 1106, gpm_bar_w = 60 }
COL.gpm_head = (COL.gpm + COL.gpm_bar + COL.gpm_bar_w) / 2   -- the goals per match head: over its value and its bar
-- the match history's columns (centres for number / date / result, left edges for the rest)
local HCOL = { number = 120, date = 240, mode = 340, crest = 620, rival = 660, result = 1080, mvp_face = 1190, mvp = 1224,
  scorers = 1480, right = 1840 }
local TAB_PLAYERS, TAB_HISTORY = 1, 2
local SORTS = { "goals", "matches", "assists", "mvp", "gpm" }
local SORT_TEXT = { goals = "SortGoals", matches = "SortMatches", assists = "SortAssists", mvp = "SortMvp",
  gpm = "SortGoalsPerMatch" }
local FORM_MATCHES, LAST_RESULTS = 10, 5
local ART, SPRITE = "#/menu/220_img/basicqol_club_stats/basicqol_club_stats.g4tx", "basicqol_club_stats_"
local RETAIL = {
  list = { tex = "#/menu/51_save/save01/save01_02/save01_02.g4tx",
           off = "list_base_s01_off", on = "list_base_s01_on", focus = "list_base_s01_ol" },
  cursor = { tex = "#/menu/20_cmn/cmn05/cmn05_01/cmn05_01.g4tx", sprite = "cur01", w = 128, h = 152 },
}

local S = { ready = false, art_ok = false, ok = false, rows = {}, sel = 1, top = 1, sort = 1,
  texts = {}, faces = {}, dirty = true, tab = TAB_PLAYERS, all_hist = {}, hist = {}, hsel = 1, htop = 1,
  players = 0, modes = { "" }, mode_at = 1, totals = nil, maps = {}, today = 0 }

local Page, Log, M

local function Bind()
  if Page ~= nil then return end
  Names()
  Page = BasicQOL.page
  Log, M = Page.logger("BasicQOL club_stats"), VRFW.host.menu_command
end

local function Tx(name)
  return Page.tx(S.texts, "BasicQOL.ClubStats.", name)
end

local function Fill(name, ...)
  return VRFW.text_fold.fill_template(Tx(name), ...)
end

local function Snd(s) VRFW.host.command(C.SND, s) end

-- the career page's texts (Features/Career/career_texts.toml), kept with the page's
local function CareerText(name)
  return Page.tx(S.texts, "BasicQOL.", name)
end

local function Day(d)
  d = tonumber(d) or 0
  if d <= 0 then return Tx("Unknown") end
  return Page.date(d, CareerText("cs_date"))
end

-- a date (yyyymmdd) as day and short month name («07 dic»)
local function DayShort(d)
  d = tonumber(d) or 0
  if d <= 0 then return Tx("Unknown") end
  local month = math.floor(d / 100) % 100
  return Fill("DateShort", string.format("%02d", d % 100), Tx("Month" .. month))
end

-- the game mode's name (the career page's mode rows)
local function ModeName(mode)
  return CareerText("cs_mode_" .. mode)
end

-- the mode key the filter shows ("" = every mode)
local function ModeKey()
  return S.modes[S.mode_at] or ""
end

local function Pct(w, m)
  if (m or 0) <= 0 then return "-" end
  return tostring(math.floor(w * 100 / m + 0.5)) .. "%"
end

-- goals per match played, two decimals with the language's decimal mark; nil with no match played
local function GoalsPerMatch(r)
  if r.matches <= 0 then return nil end
  return r.goals / r.matches
end

local function Decimal(v)
  local mark = Tx("DecimalMark")
  return (string.format("%.2f", v):gsub("%.", function() return mark end))
end

local Kit   -- VRFW.screen_kit.new in OnInit (only what changed is sent)

-- a quad of `sprite` of texture `tex` with the top-left corner (x, y), tinted `rgb` (white when nil)
local function Quad(layer, tex, sprite, x, y, w, h, alpha, rgb)
  local i = Kit.slot(layer)
  if i == nil then return nil end
  Kit.show(layer, i)
  Kit.set(layer, i, "sc", C.SCALE, layer, w / QUAD_SIDE, h / QUAD_SIDE, 1, i)
  Kit.set(layer, i, "sp", C.SPRITE, layer, VRFW.ids.crc32(tex), VRFW.ids.crc32(sprite), QUAD, 0, i)
  Kit.set(layer, i, "pos", C.POS, layer, x + w / 2, -(y + h / 2), 0, i)
  Kit.set(layer, i, "a", C.ALPHA, layer, i, 0, alpha or 1)
  Kit.colour(layer, i, rgb or TINT.white)
  return i
end

local function Art(layer, name, x, y, w, h, alpha)
  return Quad(layer, ART, SPRITE .. name, x, y, w, h, alpha)
end

-- a plain shape of the framework's neutral atlas (square, circle), tinted `rgb`
local function Shape(layer, shape, x, y, w, h, rgb)
  return Quad(layer, FLAT.tex, FLAT[shape], x, y, w, h, 1, rgb)
end

-- a bar w wide of one or two colours side by side: `left` up to `split` px, `right` from there on. The two never overlap:
-- plain quads of one layer have one draw priority, so a full-width back would hide the part laid over it.
local function SplitBar(x, y, w, h, split, left, right)
  if split > 0 then Shape(L.ICON, "square", x, y, split, h, left) end
  if split < w then Shape(L.ICON, "square", x + split, y, w - split, h, right) end
end

-- the palette colours of this draw, role -> { r, g, b } (asked once per draw: a theme change shows on the next one)
local role_tints = {}

-- the colour of palette role `role` (VRFW.ui_palette: the dark theme's colour while it is served, else the light one);
-- white for a role the palette lacks (VRFW.ui_palette logs it)
local function RoleTint(role)
  local tint = role_tints[role]
  if tint == nil then
    local r, g, b = VRFW.ui_palette.rgb(role)
    tint = r ~= nil and { r, g, b } or TINT.white
    role_tints[role] = tint
  end
  return tint
end

-- the text inks of this draw, role -> 0xRRGGBB (asked once per draw, like role_tints)
local role_inks = {}

-- the text ink (0xRRGGBB) of palette role `role` for a text on the page's boxes; nil (the style's own ink) for a role
-- the palette lacks
local function RoleInk(role)
  local ink = role_inks[role]
  if ink == nil then
    ink = VRFW.ui_palette.hex(role) or false
    role_inks[role] = ink
  end
  return ink or nil
end

-- True once texture file `tex` came in (RequestTextures asked for it in OnInit).
local function TexReady(tex)
  return VRFW.paint.texture_in(tex)
end

-- The page's own atlas came in: its sprites are sent again and the page draws with it.
local function ArtIn()
  S.art_ok = true
  Kit.forget()
  S.dirty = true
end

-- The tint shapes' atlas came in: every shape's sprite is sent again and the page draws with it.
local function FlatIn()
  Kit.forget()
  S.dirty = true
end

-- A retail texture came in: the page draws again with it.
local function RetailIn()
  S.dirty = true
end

-- Asks once for every texture the page draws with; each one redraws the page when it is in.
local function RequestTextures()
  VRFW.paint.texture(ART, "BasicQOL.club_stats.art", ArtIn)
  VRFW.paint.texture(RETAIL.list.tex, "BasicQOL.club_stats.list", RetailIn)
  VRFW.paint.texture(RETAIL.cursor.tex, "BasicQOL.club_stats.cursor", RetailIn)
  VRFW.paint.texture(FLAT.tex, "BasicQOL.club_stats.flat", FlatIn)
end

local FALLBACK = { off = "row", on = "sel", focus = "focus" }
local function Plate(layer, look, x, y, w, h)
  local R = RETAIL.list
  if TexReady(R.tex) then return Quad(layer, R.tex, R[look], x, y, w, h, 1) end
  return Art(layer, FALLBACK[look], x, y, w, h, 1)
end

local CAP = 24
local function Bar(layer, look, x, y, w, h)
  Art(layer, look .. "_l", x, y, CAP, h, 1)
  Art(layer, look .. "_m", x + CAP, y, w - 2 * CAP, h, 1)
  Art(layer, look .. "_r", x + w - CAP, y, CAP, h, 1)
end

-- the focused row's cursor; it is placed on a draw only (input, selection or a texture change), never per frame
local function Cursor(x, y, h)
  local R = RETAIL.cursor
  local w = h * R.w / R.h
  if TexReady(R.tex) then
    Quad(L.ICON, R.tex, R.sprite, x - w, y - h / 2, w, h, 1)
  else
    Art(L.ICON, "cursor", x - w, y - h / 2, w, h, 1)
  end
end

-- a text whose left edge is x (align 0), centre (0.5) or right edge (1) is at x, in its style's ink or in exact ink
-- `ink` (0xRRGGBB); answers its instance and its width on screen (the game's measure, BasicQOL.page.text)
local function Text(s, x, y, style, sc, align, ink)
  local i, w = Page.text(Kit, L.TEXT, STYLE[style] or STYLE.cell, s, x, y, sc, align)
  if i ~= nil and ink ~= nil then
    -- an exact ink goes after the text on every draw (a new string may reset it); the next plain text there clears it
    M(C.TEXT_COLOUR, L.TEXT, i, Page.TXT.NODE, true, VRFW.text_colour(ink))
    Kit.forget(L.TEXT, i, "ink")
  elseif i ~= nil then
    Kit.set(L.TEXT, i, "ink", C.TEXT_COLOUR, L.TEXT, i, Page.TXT.NODE, false, 0)
  end
  return i, w
end

-- a text centred on cx
local function TextC(s, cx, y, style, sc, ink)
  return Text(s, cx, y, style, sc, 0.5, ink)
end

-- a text whose right edge is `rx`
local function TextR(s, rx, y, style, sc)
  return Text(s, rx, y, style, sc, 1)
end

local function Fit(s, px, size) return Page.fit(s, px, size) end

local function Face(key, cx, cy, size)
  if VRFW.face_icon == nil then return end
  local i = Kit.slot(L.FACE)
  if i == nil then return end
  local s = size / MINI.PX
  Kit.show(L.FACE, i)
  Kit.set(L.FACE, i, "sc", C.SCALE, L.FACE, s, s, 1, i)
  Kit.set(L.FACE, i, "pos", C.POS, L.FACE, cx - MINI.CX * s, -cy, 0, i)
  if S.faces[i] ~= key then
    for _, m in ipairs(MINI.HIDE) do M(C.MESH_VISIBLE, L.FACE, m, false, i) end
    M(MINI.TEXT_VISIBLE, L.FACE, MINI.TEXT, false, i)
    M(C.PRIM_COLOR, L.FACE, i, MINI.MESH, 1, 1, 1)
    S.faces[i] = key
  end
  VRFW.face_icon.face(L.FACE, i, key, MINI.MESH, MINI.SLOT)
end

-- the small crest of a team (its emblem key) in a size x size box at (x, y); nothing while it loads or without one
local function Crest(key, x, y, size)
  if key == "" then return end
  local path = VRFW.atlases.EMBLEM_FOLDER .. key .. "_s.g4tx"
  if not Kit.texture(path) then return end
  Quad(L.ICON, path, key .. "_s01", x, y, size, size)
end

local function BeginFrame()
  role_tints, role_inks = {}, {}
  Kit.begin()
end

local function EndFrame()
  Kit.finish(function(layer, i)
    if layer == L.FACE then
      S.faces[i] = nil
      if VRFW.face_icon ~= nil then VRFW.face_icon.forget(L.FACE, i) end
    end
  end)
end

-- ---------------------------------------------------------------- data

local function SortRows()
  local key = SORTS[S.sort]
  local function value(r)
    if key == "gpm" then return GoalsPerMatch(r) or -1 end
    return r[key] or 0
  end
  table.sort(S.rows, function(a, b)
    local va, vb = value(a), value(b)
    if va ~= vb then return va > vb end
    if a.goals ~= b.goals then return a.goals > b.goals end
    if a.matches ~= b.matches then return a.matches > b.matches end
    return a.name < b.name
  end)
end

-- the history row `i` of the career commands (newest first)
local function ReadHistoryRow(i)
  local v = table.pack(VRFW.host.command(CMD.HISTORY_ROW, i))
  if v[1] == "" or v[1] == nil then return nil end
  local r = { index = i, number = tonumber(v[1]) or 0, day = tonumber(v[2]) or 0, mode = tostring(v[3] or ""),
    rival = tostring(v[4] or ""), gf = tonumber(v[5]) or 0, ga = tonumber(v[6]) or 0, result = tonumber(v[7]) or 0,
    mvp = tostring(v[8] or ""), mvp_base = tonumber(v[9]) or 0, crest = tostring(v[10] or ""), scorers = {} }
  for k = 11, v.n - 1, 2 do
    r.scorers[#r.scorers + 1] = { name = tostring(v[k]), goals = tonumber(v[k + 1]) or 1 }
  end
  return r
end

-- the club totals of the filter's mode (nil when that mode has none yet)
local function LoadTotals()
  local v = table.pack(VRFW.host.command(CMD.TOTALS, ModeKey()))
  if v[1] ~= true then return nil end
  local n = {}
  for i = 2, v.n do n[#n + 1] = tonumber(v[i]) or 0 end
  return { since = n[1], matches = n[2], wins = n[3], draws = n[4], losses = n[5], gf = n[6], ga = n[7], clean = n[8],
    best_for = n[9], best_against = n[10], best_day = n[11], best_win_run = n[12], best_unbeaten_run = n[13],
    best_clean_run = n[14] }
end

-- the players and the matches of the filter's mode, sorted, the selections back on the first row
local function LoadMode()
  local key = ModeKey()
  S.totals = LoadTotals()
  S.rows = {}
  for i = 1, S.players do
    local base, name, m, w, d, l, g, a, mvp, signed = VRFW.host.command(CMD.ROW, i, key)
    if base == "" or base == nil then break end
    local r = { base = tonumber(base) or 0, name = tostring(name or ""), matches = tonumber(m) or 0,
      wins = tonumber(w) or 0, draws = tonumber(d) or 0, losses = tonumber(l) or 0, goals = tonumber(g) or 0,
      assists = tonumber(a) or 0, mvp = tonumber(mvp) or 0, signed = tonumber(signed) or 0 }
    if r.matches > 0 then S.rows[#S.rows + 1] = r end
  end
  SortRows()
  S.hist = {}
  for _, r in ipairs(S.all_hist) do
    if key == "" or r.mode == key then S.hist[#S.hist + 1] = r end
  end
  S.sel, S.top, S.hsel, S.htop = 1, 1, 1, 1
  S.dirty = true
end

local function Load()
  S.rows, S.all_hist, S.hist, S.modes, S.totals = {}, {}, {}, { "" }, nil
  local lang = VRFW.host.command(C.LANG)
  local v = table.pack(VRFW.host.command(CMD.CLUB, lang or 1))
  S.ok = v[1] == true
  if not S.ok then
    Log("no numbers for this save", tostring(v[1]))
    return
  end
  S.players, S.today = tonumber(v[2]) or 0, tonumber(v[4]) or 0
  local history = tonumber(v[5]) or 0
  for i = 6, v.n do S.modes[#S.modes + 1] = tostring(v[i]) end
  for i = 1, history do
    local r = ReadHistoryRow(i)
    if r == nil then break end
    S.all_hist[#S.all_hist + 1] = r
  end
  LoadMode()
  Log("page opened:", S.players, "player(s),", #S.all_hist, "match(es) in the history,", #S.modes - 1, "mode(s) with data")
end

-- the detail of history row `r` (asked once, when the row is first shown selected)
local function Detail(r)
  if r.detail ~= nil then return r.detail end
  local v = table.pack(VRFW.host.command(CMD.DETAIL, r.index))
  local d = { stadium = 0, pairs = {}, goals = {} }
  if v[1] ~= "" and v[1] ~= nil then
    d.stadium = tonumber(v[1]) or 0
    for k = 0, 2 do d.pairs[k + 1] = { tonumber(v[2 + 2 * k]) or -1, tonumber(v[3 + 2 * k]) or -1 } end
    for k = 8, v.n - 4, 5 do
      d.goals[#d.goals + 1] = { side = tonumber(v[k]) or 1, second = tonumber(v[k + 1]) or -1, name = tostring(v[k + 2] or ""),
        own = tonumber(v[k + 3]) == 1, assist = tostring(v[k + 4] or "") }
    end
  end
  r.detail = d
  return d
end

-- the stadium name of map `map` ("" unknown), asked once per map
local function MapName(map)
  if map == 0 then return "" end
  local n = S.maps[map]
  if n == nil then
    local got = VRFW.host.command(C.MAP_NAME, map)
    n = type(got) == "string" and got or ""
    S.maps[map] = n
  end
  return n
end

-- the run of equal results the newest matches of `hist` end on: result code and length (nil without matches)
local function CurrentRun(hist)
  local first = hist[1]
  if first == nil then return nil end
  local n = 0
  for _, r in ipairs(hist) do
    if r.result ~= first.result then break end
    n = n + 1
  end
  return first.result, n
end

-- the row of `rows` with the most of `key` (nil when nobody has any)
local function Best(rows, key)
  local best = nil
  for _, r in ipairs(rows) do
    if r[key] > 0 and (best == nil or r[key] > best[key]) then best = r end
  end
  return best
end

-- ---------------------------------------------------------------- drawing

local function SinceLine()
  if not S.ok then return Tx("NoSave") end
  local t = S.totals
  if ModeKey() ~= "" then
    if t == nil or t.matches <= 0 then return Tx("ModeNone") end
    return Fill("ModeSince", Day(t.since))
  end
  if t == nil or t.matches <= 0 then return Tx("ClubNone") end
  if t.since > 0 then return Fill("ClubSince", Day(t.since)) end
  return Tx("ClubTotals")
end

-- a number cell's style: grey when it is zero
local function NumberStyle(v)
  return v == 0 and "empty" or "value"
end

-- one totals cell: its label and what `draw(cx, cy, cw)` puts under it
local function Cell(x, y, w, label, draw)
  Plate(L.PLATE, "off", x, y, w, P.cell_h)
  TextC(Fit(Tx(label), w - 40, 22), x + w / 2, y + 22, "label")
  draw(x + w / 2, y + 56, w)
end

-- a value centred in a cell: every cell's value is one text of one style at one size and height
local function CellValue(s, style)
  return function(cx, cy) TextC(s, cx, cy, style, 1.1) end
end

local function DrawBlock(x, y, w, title, cells)
  Text(Tx(title), x + 4, y + P.block_title / 2, "section")
  local n = #cells
  local cw = math.floor((w - (n - 1) * P.cell_gap) / n)
  for i, c in ipairs(cells) do
    Cell(x + (i - 1) * (cw + P.cell_gap), y + P.block_title, cw, c[1], c[2])
  end
end

local function DrawTotals(x, y, w)
  local t = S.totals or { matches = 0, wins = 0, draws = 0, losses = 0, gf = 0, ga = 0, clean = 0 }
  local dash = Tx("Unknown")
  local known = S.totals ~= nil and t.matches > 0
  local result, run = CurrentRun(S.hist)
  local streak = result and (Tx(RESULT_LETTER[result]) .. tostring(run)) or dash
  local streak_style = ({ "good", "empty", "bad" })[result or 2]
  local diff = t.gf - t.ga
  local diff_style = diff > 0 and "good" or (diff < 0 and "bad" or "empty")
  local half = math.floor((w - P.block_gap) / 2)
  DrawBlock(x, y, half, "BlockResults", {
    { "Matches", CellValue(tostring(t.matches), NumberStyle(t.matches)) },
    { "Record", CellValue(known and string.format("%d-%d-%d", t.wins, t.draws, t.losses) or dash, known and "value" or "empty") },
    { "WinPct", CellValue(Pct(t.wins, t.matches), known and "value" or "empty") },
    { "Streak", CellValue(streak, result and streak_style or "empty") },
  })
  DrawBlock(x + half + P.block_gap, y, w - half - P.block_gap, "BlockGoals", {
    { "GoalsForShort", CellValue(tostring(t.gf), NumberStyle(t.gf)) },
    { "GoalsAgainstShort", CellValue(tostring(t.ga), NumberStyle(t.ga)) },
    { "GoalDiffShort", CellValue((diff > 0 and "+" or "") .. tostring(diff), diff_style) },
    { "CleanSheets", CellValue(tostring(t.clean), NumberStyle(t.clean)) },
  })
  return y + P.block_title + P.cell_h
end

-- A list row's plate, `w` wide, with the focus bar and cursor when `on`; answers the row's middle line.
local function RowFrame(y, w, on)
  local px = P.x
  Bar(L.PLATE, "row", px, y, w, P.row_h)
  if on then
    Bar(L.ICON, "focus", px, y, w, P.row_h)
    Cursor(px + 8, y + P.row_h / 2, 40)
  end
  return y + P.row_h / 2
end

-- the list the open tab shows: rows, selected index, first visible index, visible rows
local function List()
  if S.tab == TAB_HISTORY then return S.hist, S.hsel, S.htop, P.history_rows end
  return S.rows, S.sel, S.top, P.player_rows
end

local function SetList(sel, top)
  if S.tab == TAB_HISTORY then S.hsel, S.htop = sel, top else S.sel, S.top = sel, top end
end

local function ListHeight(rows)
  return rows * (P.row_h + P.row_gap) - P.row_gap
end

local function DrawScrollbar(x, y0, y1)   -- x = the bar's left edge
  local rows, _, top, view = List()
  local n = #rows
  if n <= view then return end
  Art(L.PLATE, "sbar", x, y0, P.bar_w, y1 - y0, 1)
  local h = y1 - y0
  local th = math.max(40, math.floor(h * view / n))
  local ty = y0 + math.floor((h - th) * (top - 1) / (n - view) + 0.5)
  Art(L.ICON, "sthumb", x, ty, P.bar_w, th, 1)
end

-- a score in a pill of its result's colour, centred on (cx, cy)
local function ResultPill(r, cx, cy, w, h, style)
  Shape(L.ICON, "square", cx - w / 2, cy - h / 2, w, h, RESULT_TINT[r.result] or TINT.draw)
  TextC(string.format("%d-%d", r.gf, r.ga), cx, cy, style)
end

-- the scorers short: «Jade ×2, Byron…»
local function ScorersShort(r, room)
  if #r.scorers == 0 then return Tx("Unknown") end
  local parts = {}
  for _, sc in ipairs(r.scorers) do
    parts[#parts + 1] = sc.goals > 1 and Fill("ScorerGoals", sc.name, tostring(sc.goals)) or sc.name
  end
  return Fit(table.concat(parts, Tx("ListSeparator")), room, 28)
end

local function RivalName(r)
  if r.rival ~= "" then return r.rival end
  if r.mode == "free" then return Tx("Friendly") end
  return Tx("Unknown")
end

local function DrawHistoryRow(r, y, on)
  local mid = RowFrame(y, P.history_w - P.bar_w - P.bar_gap, on)
  TextC(tostring(r.number), HCOL.number, mid, "cell")
  TextC(DayShort(r.day), HCOL.date, mid, "cell")
  Text(Fit(ModeName(r.mode), HCOL.crest - HCOL.mode - 20, 28), HCOL.mode, mid, "cell")
  Crest(r.crest, HCOL.crest - 4, mid - 18, 36)
  Text(Fit(RivalName(r), HCOL.result - P.pill_w / 2 - HCOL.rival - 20, 28), HCOL.rival, mid, "name")
  ResultPill(r, HCOL.result, mid, P.pill_w, P.pill_h, "pill")
  if r.mvp_base ~= 0 then Face(r.mvp_base, HCOL.mvp_face, mid, 40) end
  Text(Fit(r.mvp ~= "" and r.mvp or Tx("Unknown"), HCOL.scorers - HCOL.mvp - 20, 28), HCOL.mvp, mid,
    r.mvp ~= "" and "cell" or "dim")
  Text(ScorersShort(r, HCOL.right - HCOL.scorers), HCOL.scorers, mid, #r.scorers > 0 and "cell" or "dim")
end

-- the rank of a player row centred on (cx, cy): on a gold / silver / bronze disc for the top three of the sort
local function Rank(rank, cx, cy)
  local medal = TINT.medal[rank]
  if medal then
    Shape(L.ICON, "circle", cx - P.medal / 2, cy - P.medal / 2, P.medal, P.medal, medal)
    TextC(tostring(rank), cx, cy, "pill", 1, INK.medal)
    return
  end
  TextC(tostring(rank), cx, cy, "cell")
end

-- the face of a player row in its frame, centred on (cx, cy)
local function RowFace(r, cx, cy)
  Art(L.ICON, "facebox", cx - P.facebox / 2, cy - P.facebox / 2, P.facebox, P.facebox, 1)
  if r.base ~= 0 then Face(r.base, cx, cy, P.face) end
end

-- one players row: every row shows its rank, the face and the numbers in the same columns
local function DrawRow(r, rank, y, on, best_gpm)
  local mid = RowFrame(y, P.players_w - P.bar_w - P.bar_gap, on)
  Rank(rank, COL.rank, mid)
  RowFace(r, COL.face, mid)
  Text(Fit(r.name ~= "" and r.name or "-", COL.matches - COL.name - 70, 28), COL.name, mid, "name")
  TextC(tostring(r.matches), COL.matches, mid, "cell")
  TextC(tostring(r.goals), COL.goals, mid, r.goals > 0 and "cell" or "dim")
  TextC(tostring(r.assists), COL.assists, mid, r.assists > 0 and "cell" or "dim")
  TextC(tostring(r.mvp), COL.mvp, mid, r.mvp > 0 and "cell" or "dim")
  local gpm = GoalsPerMatch(r)
  Text(gpm and Decimal(gpm) or Tx("Unknown"), COL.gpm, mid, gpm and gpm > 0 and "cell" or "dim")
  local filled = gpm and best_gpm > 0 and COL.gpm_bar_w * gpm / best_gpm or 0
  SplitBar(COL.gpm_bar, mid - 3, COL.gpm_bar_w, 6, filled, TINT.club, RoleTint(ROLE.track))
end

-- the last LAST_RESULTS results of the filter as dots (oldest left), right-aligned at `rx`
local function ResultDots(rx, cy)
  local n = math.min(LAST_RESULTS, #S.hist)
  local x = rx - n * (P.dot + P.dot_gap) + P.dot_gap
  for k = n, 1, -1 do
    Shape(L.ICON, "circle", x, cy - P.dot / 2, P.dot, P.dot, RESULT_TINT[S.hist[k].result] or TINT.draw)
    x = x + P.dot + P.dot_gap
  end
  return rx - n * (P.dot + P.dot_gap)
end

-- the two key glyphs of a key pair text («<CMD_FUNCL1><CMD_FUNCR1>»)
local function KeyPair(name)
  local keys = Tx(name)
  return keys:match("^(<[^>]+>)") or "", keys:match("(<[^>]+>)$") or ""
end

-- the lower section's band, each control with its keys beside it (the same keys as the footer): L1, the two tab names
-- (the open one white, the other grey), R1; L2, the mode filter, R2 in the middle; on the players tab the sort key
-- and the sort column on the right, on the history tab the last results
local function DrawBand(x, y, w)
  Art(L.PLATE, "section_l", x, y, 40, P.section_h, 1)
  Art(L.PLATE, "section_m", x + 40, y, w - 80, P.section_h, 1)
  Art(L.PLATE, "section_r", x + w - 40, y, 40, P.section_h, 1)
  local mid = y + P.section_h / 2 + 1
  local left, right = KeyPair("TabKeys")
  local _, kw = Text(left, x + 52, mid, "section")
  local cx = x + 52 + (kw or 0) + KEY_GAP
  local names = { Fill("Players", #S.rows), Fill("History", #S.hist) }
  for k, name in ipairs(names) do
    -- the open tab in the band's white, the closed one in the band's dark ink
    local _, nw = Text(name, cx, mid, "section", 1, 0, k ~= S.tab and INK.tab_off or nil)
    cx = cx + (nw or 0) + (k == 1 and TAB_GAP or KEY_GAP)
  end
  Text(right, cx, mid, "section")
  local mleft, mright = KeyPair("ModeKeys")
  local key = ModeKey()
  local fcx = x + w * P.filter_at
  local _, fw = TextC(Fill("ModeFilter", key == "" and Tx("ModeAll") or ModeName(key)), fcx, mid, "section")
  TextR(mleft, fcx - (fw or 0) / 2 - KEY_GAP, mid, "section")
  Text(mright, fcx + (fw or 0) / 2 + KEY_GAP, mid, "section")
  local rx = x + w - 52
  if S.tab == TAB_PLAYERS then
    local _, sw = TextR(Fill("SortBy", Tx(SORT_TEXT[SORTS[S.sort]])), rx, mid, "section")
    TextR(Tx("SortKey"), rx - (sw or 0) - KEY_GAP, mid, "section")
  else
    local dots_x = ResultDots(rx, mid)
    TextR(Tx("Last5"), dots_x - 8, mid, "section")
  end
end

-- the empty-state line: grey, centred in a list area of `rows` rows that starts at y
local function EmptyLine(s, cx, y, rows)
  TextC(s, cx, y + ListHeight(rows) / 2, "dim")
end

-- a box of the page: a plain quad in the palette's box colour, exactly x .. x + w, y .. y + h (a retail list plate
-- stretched to a box carries its clear margins and slant, so its body would not match the box)
local function Panel(x, y, w, h)
  if TexReady(FLAT.tex) then Shape(L.PLATE, "square", x, y, w, h, RoleTint(ROLE.box)) end
end

-- a detail box: its panel and its title; answers the inner left, top and width
local function Box(x, y, w, h, title)
  Panel(x, y, w, h)
  Text(Fit(title, w - 2 * P.box_pad, 22), x + P.box_pad, y + 24, "label")
  return x + P.box_pad, y + 44, w - 2 * P.box_pad
end

-- a game second from the kick-off as the clock's minute («23'»); «-» when unknown
local function Minute(second)
  if second < 0 then return Tx("Unknown") end
  return Fill("Minute", tostring(math.floor(second / 60) + 1))
end

-- `s` cut into at most `lines` lines of `px` wide at glyph size `size`, at the spaces (the last line cut to fit)
local function Wrap(s, px, size, lines)
  local out, line = {}, ""
  for word in string.gmatch(s, "%S+") do
    local try = line == "" and word or (line .. " " .. word)
    if line ~= "" and Page.text_width(try, size) > px and #out < lines - 1 then
      out[#out + 1] = line
      line = word
    else
      line = try
    end
  end
  out[#out + 1] = Fit(line, px, size)
  return out
end

-- one side's goals grouped by scorer, in the order of their first goal: { name, goals, minutes (the known ones) }
local function ScorerLines(d, side)
  local list, at = {}, {}
  for _, g in ipairs(d.goals) do
    if g.side == side then
      local name = g.name ~= "" and g.name or Tx("Unknown")
      if g.own then name = name ~= Tx("Unknown") and (name .. " " .. Tx("OwnGoal")) or Tx("OwnGoal") end
      local e = at[name]
      if e == nil then
        e = { name = name, goals = 0, minutes = {} }
        at[name] = e
        list[#list + 1] = e
      end
      e.goals = e.goals + 1
      if g.second >= 0 then e.minutes[#e.minutes + 1] = Minute(g.second) end
    end
  end
  return list
end

-- a side's scorers from (x, y) down, `lines` at most in a column `w` wide: a dot of the side's colour, the name with
-- its goals («Jade Beor ×2») and the known minutes grey; «Sin goles» grey when the side scored none
local function DrawScorers(list, x, y, w, lines, dot)
  if #list == 0 then
    Text(Tx("NoGoals"), x, y, "dim")
    return
  end
  for k, e in ipairs(list) do
    if k > lines then break end
    local gy = y + (k - 1) * P.goal_line
    Shape(L.ICON, "circle", x, gy - 6, 12, 12, dot)
    local name = e.goals > 1 and Fill("ScorerGoals", e.name, tostring(e.goals)) or e.name
    local _, nw = Text(Fit(name, w - 24, 28), x + 24, gy, "cell", 1, 0, RoleInk("text"))
    local room = w - 24 - (nw or 0) - 12
    if #e.minutes > 0 and room > 40 then
      Text(Fit(table.concat(e.minutes, Tx("ListSeparator")), room, 28), x + 36 + (nw or 0), gy, "dim")
    end
  end
end

-- the goals and assists of the match's MVP («2 goles · 1 asistencia»); "" when he made none
local function MvpNumbers(r, d)
  local goals, assists = 0, 0
  for _, sc in ipairs(r.scorers) do
    if sc.name == r.mvp then goals = sc.goals end
  end
  for _, g in ipairs(d.goals) do
    if g.side == 1 and g.assist == r.mvp then assists = assists + 1 end
  end
  local g = goals > 0 and Fill(goals == 1 and "GoalOne" or "GoalMany", tostring(goals)) or nil
  local a = assists > 0 and Fill(assists == 1 and "AssistOne" or "AssistMany", tostring(assists)) or nil
  if g and a then return Fill("MvpNumbers", g, a) end
  return g or a or ""
end

-- a thin line across a box at y
local function Divider(x, y, w)
  Shape(L.ICON, "square", x, y - 1, w, 2, RoleTint(ROLE.line))
end

local RESULT_WORDS = { "DetailWin", "DetailDraw", "DetailLoss" }

-- the selected match: the score pill with the result against the rival and the date / stadium under it; both sides'
-- scorers (the club left, the rival right); the MVP at the bottom with his face, name and numbers
local function DrawMatchBox(r, d, x, y, w, h)
  local ix, iy, iw = Box(x, y, w, h, Fill("DetailTitle", tostring(r.number), ModeName(r.mode)))
  ResultPill(r, ix + 75, iy + 30, 150, 60, "score")
  local tx = ix + 176
  Text(Fit(Fill(RESULT_WORDS[r.result] or "DetailDraw", RivalName(r)), iw - 176, 28), tx, iy + 14, "cell", 1, 0, RoleInk("text"))
  local place = MapName(d.stadium)
  Text(Fit(place ~= "" and Fill("DetailPlace", place, Day(r.day)) or Day(r.day), iw - 176, 28), tx, iy + 48, "dim")
  Divider(ix, iy + 80, iw)
  local cw = math.floor(iw / 2)
  Text(Tx("DetailClub"), ix, iy + 106, "label")
  Text(Tx("ColRival"), ix + cw, iy + 106, "label")
  local foot = y + h - P.mvp_h
  local g0 = iy + 144
  local lines = math.max(1, math.floor((foot - 16 - g0) / P.goal_line) + 1)
  DrawScorers(ScorerLines(d, 1), ix, g0, cw - 20, lines, TINT.win)
  DrawScorers(ScorerLines(d, 2), ix + cw, g0, iw - cw, lines, TINT.loss)
  Divider(ix, foot, iw)
  local my = foot + P.mvp_h / 2 - 6
  local _, lw = Text(Tx("ColMvp"), ix, my, "label")
  if r.mvp == "" then
    Text(Tx("Unknown"), ix + (lw or 0) + 20, my, "dim")
    return
  end
  local fx = ix + (lw or 0) + 20
  if r.mvp_base ~= 0 then
    Face(r.mvp_base, fx + 22, my, 40)
    fx = fx + 56
  end
  local numbers = MvpNumbers(r, d)
  local _, nw = TextR(numbers, ix + iw, my, "dim")
  Text(Fit(r.mvp, ix + iw - (nw or 0) - 24 - fx, 30), fx, my, "cell", 1, 0, RoleInk("text"))
end

-- the match's possession, shots and techniques as two-sided bars: club share from the left (club colour), rival from
-- the right (red), the bars spread over the box's height; one grey sentence instead when the match kept none of them (matches before the figures were saved)
local FIGURES = { { "Possession", true }, { "Shots", false }, { "Techniques", false } }
local function DrawFiguresBox(d, x, y, w, h)
  local ix, iy, iw = Box(x, y, w, h, Tx("Figures"))
  local any = false
  for k = 1, #FIGURES do
    local p = d.pairs[k]
    if p and p[1] >= 0 and p[2] >= 0 then any = true end
  end
  if not any then
    local cy = iy + (h - 44) / 2 - 20
    TextC(Fit(Tx("FiguresNone"), iw, 28), ix + iw / 2, cy, "dim")
    for k, line in ipairs(Wrap(Tx("FiguresNoneHelp"), iw, 22, 2)) do
      TextC(line, ix + iw / 2, cy + 18 + k * 28, "label")
    end
    return
  end
  local step = (h - 44 - P.box_pad) / #FIGURES
  for k, f in ipairs(FIGURES) do
    local us, them = d.pairs[k] and d.pairs[k][1] or -1, d.pairs[k] and d.pairs[k][2] or -1
    local fy = iy + (k - 0.5) * step - P.figure_mid
    TextC(Tx(f[1]), ix + iw / 2, fy, "dim")
    local known = us >= 0 and them >= 0
    local total = known and us + them or 0
    local a, b = Tx("Unknown"), Tx("Unknown")
    if known then
      if f[2] then
        local pa = total > 0 and math.floor(us * 100 / total + 0.5) or 50
        a, b = pa .. "%", (100 - pa) .. "%"
      else
        a, b = tostring(us), tostring(them)
      end
    end
    Text(a, ix, fy, "cell", 1, 0, known and RoleInk("text") or nil)
    TextR(b, ix + iw, fy, known and "cell_bad" or "dim")
    local by = fy + 30
    if total > 0 then
      SplitBar(ix, by, iw, 10, iw * us / total, TINT.club, TINT.loss)
    else
      Shape(L.ICON, "square", ix, by, iw, 10, RoleTint(ROLE.track))
    end
  end
end

-- the last FORM_MATCHES matches of the filter, one slot each (oldest left): goals for as a green bar up from the
-- middle line, goals against as a red bar down, both scaled to the most goals shown; an empty slot is a short dash
local function DrawFormBox(x, y, w, h)
  local ix, iy, iw = Box(x, y, w, h, Tx("Form"))
  local n = math.min(FORM_MATCHES, #S.hist)
  local legend_y = y + h - 26
  if n == 0 then
    TextC(Tx("HistoryNone"), ix + iw / 2, iy + (legend_y - iy) / 2, "dim")
    return
  end
  Shape(L.ICON, "square", ix, legend_y - 8, 16, 16, TINT.win)
  local _, fw = Text(Tx("FormFor"), ix + 26, legend_y, "label")
  local lx = ix + 26 + (fw or 0) + 34
  Shape(L.ICON, "square", lx, legend_y - 8, 16, 16, TINT.loss)
  Text(Tx("FormAgainst"), lx + 26, legend_y, "label")
  local top_goals = 1
  for k = 1, n do top_goals = math.max(top_goals, S.hist[k].gf, S.hist[k].ga) end
  -- the chart between the title and the legend: the middle line, half its height up and down, room for the labels
  local base_y = math.floor((iy + legend_y - 30) / 2)
  local half = math.floor((legend_y - 30 - iy) / 2) - P.form_label
  local ax = ix + 34
  Text(tostring(top_goals), ix, base_y - half, "dim")
  Text("0", ix, base_y, "dim")
  Text(tostring(top_goals), ix, base_y + half, "dim")
  Shape(L.ICON, "square", ax, base_y - 1, ix + iw - ax, 2, RoleTint(ROLE.track))
  local sw = (ix + iw - ax) / FORM_MATCHES
  local bw = math.min(32, math.floor(sw * 0.6))
  for k = 1, FORM_MATCHES do
    local cx = ax + sw * (k - 0.5)
    local r = k <= n and S.hist[n - k + 1] or nil
    if r == nil then
      Shape(L.ICON, "square", cx - 10, base_y - 2, 20, 4, RoleTint(ROLE.track))
    else
      local up, down = math.floor(half * r.gf / top_goals), math.floor(half * r.ga / top_goals)
      if up > 0 then Shape(L.ICON, "square", cx - bw / 2, base_y - up, bw, up, TINT.win) end
      if down > 0 then Shape(L.ICON, "square", cx - bw / 2, base_y, bw, down, TINT.loss) end
      TextC(tostring(r.gf), cx, base_y - up - 16, r.gf > 0 and "cell" or "dim", 0.8, r.gf > 0 and RoleInk("text") or nil)
      TextC(tostring(r.ga), cx, base_y + down + 16, r.ga > 0 and "cell" or "dim", 0.8, r.ga > 0 and RoleInk("text") or nil)
    end
  end
end

-- the selected match's boxes from y down to the page's bottom: the match, its figures and the filter's form
local function DrawDetail(x, y, w)
  local r = S.hist[S.hsel]
  local h = P.bottom - y
  local w1, w2 = math.floor(w * 0.40), math.floor(w * 0.28)
  local w3 = w - w1 - w2 - 2 * P.box_gap
  if r ~= nil then
    local d = Detail(r)
    DrawMatchBox(r, d, x, y, w1, h)
    DrawFiguresBox(d, x + w1 + P.box_gap, y, w2, h)
  end
  DrawFormBox(x + w1 + w2 + 2 * P.box_gap, y, w3, h)
end

-- the records box beside the players list: per record its grey label and its value under it (the biggest win as a
-- green score pill with its date on the right), a thin line between records
local function DrawRecords(x, y, w, h)
  local ix, iy, iw = Box(x, y, w, h, Tx("Records"))
  local t = S.totals
  local dash = Tx("Unknown")
  local scorer, mvp = Best(S.rows, "goals"), Best(S.rows, "mvp")
  local function run(v) return (t and v and v >= 0) and tostring(v) or dash end
  local won = t ~= nil and t.best_day > 0
  local entries = {
    { "RecBiggestWin", won and string.format("%d-%d", t.best_for, t.best_against) or dash, won and Day(t.best_day) or nil },
    { "RecTopScorer", scorer and Fill("RecPlayerValue", scorer.name, tostring(scorer.goals)) or dash },
    { "RecMostMvp", mvp and Fill("RecPlayerValue", mvp.name, tostring(mvp.mvp)) or dash },
    { "RecWinRun", run(t and t.best_win_run) },
    { "RecUnbeatenRun", run(t and t.best_unbeaten_run) },
    { "RecCleanRun", run(t and t.best_clean_run) },
  }
  local eh = (h - 44 - P.box_pad) / #entries
  for k, e in ipairs(entries) do
    local ey = iy + (k - 1) * eh
    Text(Fit(Tx(e[1]), iw, 22), ix, ey + 14, "label")
    local vy = ey + 46
    if k == 1 and won then
      Shape(L.ICON, "square", ix, vy - 20, P.pill_w, 40, TINT.win)
      TextC(e[2], ix + P.pill_w / 2, vy, "pill")
    else
      Text(Fit(e[2], iw - 140, 32), ix, vy, e[2] == dash and "empty" or "value", 1, 0,
        e[2] ~= dash and RoleInk("text") or nil)
    end
    if e[3] then TextR(e[3], ix + iw, vy, "dim") end
    if k < #entries then Divider(ix, ey + eh - 4, iw) end
  end
end

local function DrawPlayers(x, y)
  local hs = 0.8
  local cy = y + P.columns_h / 2
  Text(Tx("ColName"), COL.name, cy, "head", hs)
  TextC(Tx("ColMatches"), COL.matches, cy, "head", hs)
  TextC(Tx("ColGoals"), COL.goals, cy, "head", hs)
  TextC(Tx("ColAssists"), COL.assists, cy, "head", hs)
  TextC(Tx("ColMvp"), COL.mvp, cy, "head", hs)
  TextC(Tx("ColGoalsPerMatch"), COL.gpm_head, cy, "head", hs)
  local y0 = y + P.columns_h + P.head_gap
  local yl = y0
  if #S.rows == 0 then EmptyLine(Tx("NoPlayers"), x + P.players_w / 2, y0, P.player_rows) end
  local best_gpm = 0
  for _, r in ipairs(S.rows) do best_gpm = math.max(best_gpm, GoalsPerMatch(r) or 0) end
  for k = 0, P.player_rows - 1 do
    local r = S.rows[S.top + k]
    if r == nil then break end
    DrawRow(r, S.top + k, yl, S.top + k == S.sel, best_gpm)
    yl = yl + P.row_h + P.row_gap
  end
  DrawScrollbar(x + P.players_w - P.bar_w, y0, y0 + ListHeight(P.player_rows))
  DrawRecords(x + P.players_w + P.records_gap, y, P.records_w, P.columns_h + P.head_gap + ListHeight(P.player_rows))
end

-- the match history: as many rows as it has matches, history_rows at most (one row for the empty line), and the
-- selected match's boxes right under them down to the page's bottom
local function DrawHistory(x, y)
  local hs = 0.8
  local cy = y + P.columns_h / 2
  TextC(Tx("ColNumber"), HCOL.number, cy, "head", hs)
  TextC(Tx("ColDate"), HCOL.date, cy, "head", hs)
  Text(Tx("ColMode"), HCOL.mode, cy, "head", hs)
  Text(Tx("ColRival"), HCOL.crest, cy, "head", hs)
  TextC(Tx("ColResult"), HCOL.result, cy, "head", hs)
  Text(Tx("ColMvp"), HCOL.mvp_face - 20, cy, "head", hs)
  Text(Tx("ColScorers"), HCOL.scorers, cy, "head", hs)
  local y0 = y + P.columns_h + P.head_gap
  local shown = math.max(1, math.min(#S.hist, P.history_rows))
  local yl = y0
  if #S.hist == 0 then EmptyLine(Tx("HistoryNone"), x + P.history_w / 2, y0, shown) end
  for k = 0, shown - 1 do
    local r = S.hist[S.htop + k]
    if r == nil then break end
    DrawHistoryRow(r, yl, S.htop + k == S.hsel)
    yl = yl + P.row_h + P.row_gap
  end
  local y1 = y0 + ListHeight(shown)
  DrawScrollbar(x + P.history_w - P.bar_w, y0, y1)
  DrawDetail(x, y1 + P.detail_gap, P.history_w)
end

local function Draw()
  BeginFrame()
  if S.ready and S.art_ok and S.ok then
    local x, w = P.x, P.width
    local y = DrawTotals(x, P.top, w) + P.band_gap
    DrawBand(x, y, w)
    y = y + P.section_h + P.head_gap
    if S.tab == TAB_HISTORY then DrawHistory(x, y) else DrawPlayers(x, y) end
  end
  EndFrame()
end

-- ---------------------------------------------------------------- input

local function Move(d)
  local rows, sel, top, view = List()
  local n = #rows
  if n == 0 then return end
  local s = math.max(1, math.min(n, sel + d))
  if s == sel then return end
  if s < top then top = s end
  if s >= top + view then top = s - view + 1 end
  SetList(s, top)
  Snd(SY_MOVE)
  S.dirty = true
end

-- L1 / R1: the players tab and the match history tab
local function SwitchTab()
  S.tab = S.tab == TAB_PLAYERS and TAB_HISTORY or TAB_PLAYERS
  Snd(SY_MOVE)
  S.dirty = true
end

-- L2 / R2 (Q / E): the mode filter of the cards and both tabs; the footer line follows it
local function StepMode(d)
  if #S.modes <= 1 then
    Snd(SY_ERROR)
    return
  end
  S.mode_at = (S.mode_at - 1 + d) % #S.modes + 1
  LoadMode()
  M(C.SET_TEXT, L_LINE, LINE_TEXT, SinceLine())
  Snd(SY_MOVE)
end

local function NextSort()
  if S.tab ~= TAB_PLAYERS or #S.rows == 0 then
    Snd(SY_ERROR)
    return
  end
  S.sort = S.sort % #SORTS + 1
  SortRows()
  S.sel, S.top = 1, 1
  Snd(SY_MOVE)
  S.dirty = true
end

local ACTIONS = {
  up = function() Move(-1) end, down = function() Move(1) end, tab = SwitchTab,
  mode_prev = function() StepMode(-1) end, mode_next = function() StepMode(1) end, sort = NextSort,
}

function OnInit()
  S.ready, S.art_ok, S.sel, S.top, S.sort, S.dirty = false, false, 1, 1, 1, true
  S.tab, S.hsel, S.htop, S.mode_at, S.maps = TAB_PLAYERS, 1, 1, 1, {}
  Bind()
  Page.reports_leave("basicqol_club_stats_menu")   -- the frame's visit ends on it (VRFW.page_visit, hub:wait_closed)
  Kit = VRFW.screen_kit.new({ redraw = function() S.dirty = true end })
  S.faces, S.texts = {}, {}
  if VRFW.face_icon ~= nil then VRFW.face_icon.forget(L.FACE) end
  Load()
  RequestTextures()
  Page.reports_up("basicqol_club_stats_menu")   -- last: a page that never says it is up is closed by the frame
end

function OnSetupLayer(a1, a2)
  Bind()
  if a1 == L_LINE then
    M(C.SET_TEXT, a1, LINE_TEXT, SinceLine())
  elseif Page.setup_layer(Kit, L, a1, a2) then
    S.dirty = true
  end
end

function OnOpenLayer(a1, a2)
  if Page.open_layer(Kit, L, a1, a2) then
    S.ready = true
    S.dirty = true
  end
end

function OnFunction(a1, a2)
  local action = FN[a2] or FN[a1]
  if action == nil then return end
  ACTIONS[action]()
  return 1
end

function OnBack(a1)
  Log("page closed")
end

function Step()
  if not S.ready then return end
  local wheel = Page.wheel()
  if wheel ~= 0 then Move(wheel) end
  -- the page draws on a change only: no game call on a frame without one
  if S.dirty then
    S.dirty = false
    local ok, err = pcall(Draw)
    if not ok then Log("draw error", tostring(err)) end
  end
end
