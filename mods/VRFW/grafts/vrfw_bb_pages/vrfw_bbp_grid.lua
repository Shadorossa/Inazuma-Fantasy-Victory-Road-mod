-- VRFW bb_pages
--@lib vrfw_menu_kit.lua#Pointer
VRFW.battle_bay_pages = {
  CMD = @crc:CMND_VRFW_BB_PAGE@,
  SLOT = @crc:CMND_VRFW_BB_PAGE_SLOT@,
  RESET = @crc:CMND_VRFW_BB_PAGE_RESET@,
  CAT = @crc:CMND_VRFW_BB_PAGE_CATEGORY@,
  SEASON = @crc:CMND_VRFW_BB_PAGE_SEASON@,
  TEXT_GET = @crc:CMND_TEXT_GET@,
  FN_PREV = @crc:vrfw_bb_page_prev@,
  FN_NEXT = @crc:vrfw_bb_page_next@,
  FN_CAT_PREV = @crc:vrfw_bb_cat_prev@,
  FN_CAT_NEXT = @crc:vrfw_bb_cat_next@,
  FN_SEASON = @crc:vrfw_bb_season_next@,
  FN_SEASON_PREV = @crc:vrfw_bb_season_prev@,
  MENU = 786045682 --[[enjoy_team_select_menu]],
  GRID = @crc:vs01_43_enjoy_team_select_emblem_icon@ --[[vs01_43_enjoy_team_select_emblem_icon]],
  OPTLIST = 2039103112 --[[win05_43_soccer_game_option_list_base]],
  DIFFWIN = 2996147312 --[[win05_11_select_difficulty_win_base]],
  SUBWIN = @crc:sub_window@ --[[sub_window]],
  LOCK = @crc:mainmenu90_30_lock_icon@ --[[mainmenu90_30_lock_icon]],
  PANEL_PITCH = {
    [@crc:team00_01_chara_card_left@] = @crc:vs01_46_enjoy_team_select_formation_frame_left@,
    [@crc:team00_01_chara_card_right@] = @crc:vs01_46_enjoy_team_select_formation_frame_right@,
  },
  GET_PRIO = @crc:CMND_GET_DRAW_PRIORITY@,
  SET_PRIO = @crc:CMND_SET_DRAW_PRIORITY@,
  -- "win it to unlock it"
  UNLOCK = @crc:CMND_VRFW_BB_UNLOCK@,
  LOCK_GUIDE = @crc:_pos_lock_guide01@ --[[_pos_lock_guide01]],
  -- The padlock's two looks (the gallery's recipe, gallery_menu UpdateItem).
  LOCK_OFF = 868450029 --[[_lock_icon01_off]],
  LOCK_ON = 3251826719 --[[`_lock_icon01_on`]],
  LOCK_ANIME = @crc:Active@ --[[Active]],
  LOCK_ANIME_TYPE = 2274335502 --[[lock]],
  TEAM_INFO = 2151743654 --[[team info by hash: field 2 = name]],
  SE_NG = 2086672038 --[[sy0003]],
  EMBLEM_TEX = @crc:enjoy_list_icon_dmy01@ --[[enjoy_list_icon_dmy01: the emblem's texture of SetupEmblemIcon]],
  EMBLEM_NODE = @crc:_pos_enjoy_list01@ --[[_pos_enjoy_list01: parent of the emblem and its outline (vs01_43)]],
  LAYER = @crc:vrfw_bb_page_guide@,
  BG = @crc:vrfw_bb_strip_bg@,
  TAB_PLATE = @crc:vrfw_bb_tab_plate@,
  TAB_ICON = @crc:vrfw_bb_tab_icon@,
  SEASON_ICON = @crc:vrfw_bb_season_icon@,
  TEXT = @crc:_text_guide01@ --[[_text_guide01]],
  BTN = @crc:_text_btn01@,
  LABEL = @crc:vrfw_bb_page@,          -- menu_text "Page" (text\rows\bb_pages.toml)
  PLATE_TEX = "#/menu/107_vs/vrfw_bb_pages/vrfw_bb_pages.g4tx",
  PLATE_ON = @crc:vrfw_bb_cat_plate_on@,
  PLATE_OFF = @crc:vrfw_bb_cat_plate_off@,
  BG_L = @crc:vrfw_bb_bg_l@, BG_M = @crc:vrfw_bb_bg_m@, BG_R = @crc:vrfw_bb_bg_r@,
  PLATE_BASE = @crc:_win_guide_base01@,   -- the change-page plate's own (opaque grey) base mesh: hidden
  -- Plate instances, ONE text or key glyph each (placed by its centre, BBP_TextAt).
  I_PAGE = 0, I_CAT_L = 1, I_SEASON = 2, I_CAT_R = 3, I_PAGE_L = 4, I_PAGE_R = 5,
  B_PAGE = 0, B_SEASON = 1, B_CAT = 2,
  DESIGN_W = 1920, SCREEN_SIZE = 4207852906, -- the 16:9 design's width; CMND_GET_SCREEN_SIZE: (2) width, (3) height in layout units
  CX = nil, Y1 = nil, Y2 = nil,               -- the strip's centre x, from the real screen (centre_x)
  GRID_CY = 545, HEX_HALF = 439, GRID_SCALE = 0.86, BADGE = 24, PAGE_GAP = 8,
  ROW_H = 52, PAD = 10, BLOCK_GAP = 28, GAP = 8,
  -- The retail text plate is right-anchored at its origin and at least ~200 px wide.
  TEXT_CX = 102,
  KEY_W = 40,                                  -- the room a key glyph takes (Tab is the widest)
  PAGE_TEXT_W = 110, PAGE_H = 36, PAGE_SCALE = 0.8, -- the page row: "Page nn/nn" width at scale 1, height, scale
  TAB = 50, TAB_GLYPH = 34, TAB_GAP = 8, TABS_MAX = 8,
  SEASON_W = 64, SEASON_H = 44, SEASON_SIDE = 0.62, SEASON_GAP = 4,
  DIM = 0.55,
  PRIO = 690,
  Q = 36,                                 -- cmn01_10 quad size
  NODE_QUAD = @crc:icon_new01@ --[[icon_new01]],
  C_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@, C_POS = @crc:CMND_SET_LAYER_LOCAL_POS@, C_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@, C_SPRITE = 558735651,
  ART_PAINT = "VRFW.battle_bay_pages.art",
  page = 1, pages = 1, count = 28, p1slot = -1, cat = 1, cats = 1, total = 1, season = 0, seasons = 0,
  catinfo = {}, cat_cursor = {}, zone_turn = {}, seasoninfo = {}, textures = {}, tex_ready = false, hidden = false,
  on = false,
}

function VRFW.battle_bay_pages.log(...)
  VRFW.battle_bay_pages.logger = VRFW.battle_bay_pages.logger or VRFW.logger.new("VRFW bb_pages")
  VRFW.battle_bay_pages.logger(...)
end

local function BBP_Text(key)
  if key == nil or key == "" or type(CRC32) ~= "function" then
    return ""
  end
  local s = VRFW.host.command(VRFW.battle_bay_pages.TEXT_GET, CRC32(key))
  if type(s) == "string" then
    return s
  end
  return ""
end

--- The name of season `series` (a declared series: CMND_GET_CHARA_SERIES_INFO), else of its text key `text`.
local function BBP_SeasonName(series, text)
  if type(series) == "number" and series ~= 0 then
    local okc, name = VRFW.host.menu_command(VRFW.commands.GET_CHARA_SERIES_INFO, 1, series)
    if okc and type(name) == "string" and name ~= "" then
      return name
    end
  end
  return BBP_Text(text)
end

local function BBP_Icon(icon)
  local tex, spr = tostring(icon or ""):match("^(.*):([^:]+)$")
  if tex == nil or type(CRC32) ~= "function" then
    return nil
  end
  return {tex = tex, tex_crc = CRC32(tex), spr = CRC32(spr)}
end

function VRFW.battle_bay_pages.query()
  local B = VRFW.battle_bay_pages
  B.CX = nil  -- the screen's middle is read again (the window may be another size)
  local page, pages, count, p1slot, cat, cats, total, season, seasons = funcLuaCommand(B.CMD, 0, 0)
  if type(page) ~= "number" then
    B.on = false
    B.pages, B.cats, B.total, B.seasons = 1, 1, 1, 0
    return false
  end
  B.on = true
  B.page, B.pages, B.count, B.p1slot = page, pages, count, p1slot
  B.cat, B.cats, B.total = cat or 1, cats or 1, total or pages
  B.season, B.seasons = season or 0, seasons or 0
  return true
end

-- The categories and seasons (names, icons) once per grid.
function VRFW.battle_bay_pages.load_info()
  local B = VRFW.battle_bay_pages
  B.catinfo, B.seasoninfo = {}, {}
  local want = {}
  for i = 1, math.min(B.cats, B.TABS_MAX) do
    local key, text, icon, pages = funcLuaCommand(B.CAT, i)
    if key ~= nil then
      B.catinfo[i] = {key = key, name = BBP_Text(text), icon = BBP_Icon(icon), pages = pages}
      if B.catinfo[i].icon ~= nil then want[B.catinfo[i].icon.tex] = true end
    end
  end
  if B.cats > 1 or B.total > 1 or B.seasons >= 2 then want[B.PLATE_TEX] = true end
  for i = 0, B.seasons do
    local key, text, icon, _, series = funcLuaCommand(B.SEASON, i)
    if key ~= nil then
      B.seasoninfo[i] = {key = key, name = BBP_SeasonName(series, text), icon = BBP_Icon(icon)}
      if B.seasoninfo[i].icon ~= nil then want[B.seasoninfo[i].icon.tex] = true end
    end
  end
  B.asked = B.asked or {}
  B.textures = {}
  for tex in pairs(want) do
    if not B.asked[tex] then
      B.asked[tex] = true
      B.textures[#B.textures + 1] = tex
    end
  end
  B.tex_ready = #B.textures == 0
  for _, tex in ipairs(B.textures) do
    VRFW.paint.texture(tex, B.ART_PAINT, VRFW.battle_bay_pages.art_in)
  end
end

-- The strip's textures came in: once every asked one is in, the strip is drawn again with its icons.
function VRFW.battle_bay_pages.art_in()
  local B = VRFW.battle_bay_pages
  if B.tex_ready then
    return
  end
  for _, tex in ipairs(B.textures) do
    if not VRFW.paint.texture_in(tex) then
      return
    end
  end
  B.tex_ready = true
  if B.on then
    B.shown = {}
    local ok, err = pcall(VRFW.battle_bay_pages.draw)
    if not ok then
      VRFW.battle_bay_pages.log("draw error", tostring(err))
    end
  end
end

VRFW.battle_bay_pages.shown = {}

local function BBP_Same(layer, idx, state)
  local B = VRFW.battle_bay_pages
  local k = tostring(layer) .. ":" .. tostring(idx)
  if B.shown[k] == state then
    return true
  end
  B.shown[k] = state
  return false
end

local function BBP_Quad(layer, idx, icon, spr, x, y, w, h, on, dim)
  local B = VRFW.battle_bay_pages
  local vis = on and icon ~= nil
  local state = vis and table.concat({tostring(icon.tex_crc), tostring(spr or icon.spr), string.format("%.1f %.1f %.1f %.1f", x, y, w, h), tostring(dim)}, " ") or "off"
  if BBP_Same(layer, idx, state) then
    return
  end
  if not vis then
    funcLuaMenuCommand(B.C_VISIBLE, layer, idx, false)
    funcLuaMenuCommand(B.C_POS, layer, -4000, 4000, 0, idx)
    return
  end
  funcLuaMenuCommand(B.C_VISIBLE, layer, idx, true)
  funcLuaMenuCommand(B.C_SCALE, layer, w / B.Q, h / B.Q, 1, idx)
  funcLuaMenuCommand(B.C_SPRITE, layer, icon.tex_crc, spr or icon.spr, B.NODE_QUAD, 0, idx)
  funcLuaMenuCommand(B.C_POS, layer, x, -y, 0, idx)
  local g = dim and B.DIM or 1
  VRFW.screen_kit.tint(layer, idx, g, g, g)
end

-- One text or key glyph, its CENTRE at (cx, y), `scale` (1).
local function BBP_TextAt(idx, text, cx, y, show, scale)
  local B = VRFW.battle_bay_pages
  if BBP_Same(B.LAYER, idx, show and string.format("%s %.1f %.1f %.2f", text, cx, y, scale or 1) or "off") then
    return
  end
  funcLuaMenuCommand(B.C_VISIBLE, B.LAYER, idx, show)
  if not show then
    return
  end
  scale = scale or 1
  funcLuaMenuCommand(B.C_POS, B.LAYER, cx + B.TEXT_CX * scale, -y, 0, idx)
  funcLuaMenuCommand(B.C_SCALE, B.LAYER, scale, scale, 1, idx)
  funcLuaMenuCommand(@crc:CMND_SET_DRAW_PRIORITY@, B.LAYER, idx, B.PRIO, true)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, B.LAYER, B.BTN, "", idx)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, B.LAYER, B.TEXT, text, idx)
  funcLuaMenuCommand(@crc:CMND_UPDATE_TEXT_PLATE@, B.LAYER, idx, B.TEXT)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, B.LAYER, B.PLATE_BASE, false, idx)
end

local function BBP_Bg(block, x, y, w, h, show)
  local B = VRFW.battle_bay_pages
  local tex = {tex_crc = CRC32(B.PLATE_TEX)}
  local cap = math.min(h / 3, w / 2)
  local i = block * 3
  BBP_Quad(B.BG, i, tex, B.BG_L, x + cap / 2, y, cap, h, show, false)
  BBP_Quad(B.BG, i + 1, tex, B.BG_M, x + w / 2, y, math.max(w - 2 * cap, 1), h, show and w > 2 * cap, false)
  BBP_Quad(B.BG, i + 2, tex, B.BG_R, x + w - cap / 2, y, cap, h, show, false)
end

-- Adds a pointer target of the strip; `d` and `mode` are the turn its click makes (none = hover only).
local function BBP_Zone(cx, cy, hw, hh, id, d, mode)
  local B = VRFW.battle_bay_pages
  if B.ptr ~= nil then
    B.ptr.box(cx, cy, hw, hh, id)
    B.zone_turn[id] = d ~= nil and {d, mode} or nil
  end
end

-- The scale of a key chip: larger while the pointer is on it.
local function BBP_ChipScale(id, scale)
  return (scale or 1) * (VRFW.battle_bay_pages.hover == id and 1.15 or 1)
end

-- "Page n/N" (the keys are separate glyphs)
function VRFW.battle_bay_pages.page_text()
  local B = VRFW.battle_bay_pages
  local label = BBP_Text("vrfw_bb_page")
  local n = tostring(B.page) .. "/" .. tostring(B.pages)
  if label ~= "" then n = label .. " " .. n end
  return n
end

function VRFW.battle_bay_pages.rows()
  local B = VRFW.battle_bay_pages
  local half = B.HEX_HALF * B.GRID_SCALE
  local y1 = B.Y1 or (B.GRID_CY - half - B.BADGE - B.ROW_H / 2)
  local y2 = B.Y2 or (B.GRID_CY + half + B.PAGE_GAP + B.PAGE_H / 2)
  return y1, y2
end

--- The screen's middle x in layout units: a 21:9 screen is wider than the 16:9 design, so the strip and the page row
--- centre on the real width (the design's middle when the game answers nothing).
function VRFW.battle_bay_pages.centre_x()
  local B = VRFW.battle_bay_pages
  if B.CX == nil then
    local w = type(funcLuaCommand) == "function" and funcLuaCommand(B.SCREEN_SIZE, 2) or nil
    B.CX = type(w) == "number" and w > 0 and w / 2 or B.DESIGN_W / 2
  end
  return B.CX
end

function VRFW.battle_bay_pages.draw()
  local B = VRFW.battle_bay_pages
  local centre = VRFW.battle_bay_pages.centre_x()
  local Y1, Y2 = VRFW.battle_bay_pages.rows()
  if B.ptr ~= nil then
    B.ptr.begin()
    B.zone_turn = {}
  end
  local live = B.on and not B.hidden
  local show_page = live and B.total > 1
  local show_cat = live and B.cats > 1
  local show_season = live and B.seasons >= 2
  local icons = B.tex_ready
  local ntab = math.min(B.cats, B.TABS_MAX)
  -- inner widths of the top row's blocks
  local w_si = B.SEASON_W * (1 + 2 * B.SEASON_SIDE) + 2 * B.SEASON_GAP
  local w_season = B.KEY_W + B.GAP + w_si + B.GAP + B.KEY_W
  local w_tabs = ntab * B.TAB + (ntab - 1) * B.TAB_GAP
  local w_cat = w_tabs + B.GAP + B.KEY_W
  local total = 0
  if show_season then total = total + w_season + 2 * B.PAD end
  if show_cat then total = total + w_cat + 2 * B.PAD end
  if show_season and show_cat then total = total + B.BLOCK_GAP end
  local x = centre - total / 2
  if show_season then
    BBP_Bg(B.B_SEASON, x, Y1, w_season + 2 * B.PAD, B.ROW_H, icons)
    BBP_TextAt(B.I_CAT_L, "<CMD_FUNCL2>", x + B.PAD + B.KEY_W / 2, Y1, true, BBP_ChipScale("key_l2"))
    BBP_Zone(x + B.PAD + B.KEY_W / 2, Y1, B.KEY_W / 2, B.ROW_H / 2, "key_l2", -1, 2)
    local x0 = x + B.PAD + B.KEY_W + B.GAP
    local n = B.seasons + 1
    local cur = B.season
    local prev, nxt = (cur - 1) % n, (cur + 1) % n
    local sw, sh = B.SEASON_W * B.SEASON_SIDE, B.SEASON_H * B.SEASON_SIDE
    local si = B.seasoninfo
    BBP_Quad(B.SEASON_ICON, 0, si[prev] and si[prev].icon, nil, x0 + sw / 2, Y1, sw, sh, icons, B.hover ~= "season_prev")
    BBP_Zone(x0 + sw / 2, Y1, sw / 2, B.SEASON_H / 2, "season_prev", -1, 2)
    BBP_Zone(x0 + sw + B.SEASON_GAP + B.SEASON_W / 2, Y1, B.SEASON_W / 2, B.SEASON_H / 2, "season_now")
    BBP_Quad(B.SEASON_ICON, 1, si[cur] and si[cur].icon, nil, x0 + sw + B.SEASON_GAP + B.SEASON_W / 2, Y1, B.SEASON_W, B.SEASON_H, icons, false)
    BBP_Quad(B.SEASON_ICON, 2, si[nxt] and si[nxt].icon, nil, x0 + w_si - sw / 2, Y1, sw, sh, icons, B.hover ~= "season_next")
    BBP_Zone(x0 + w_si - sw / 2, Y1, sw / 2, B.SEASON_H / 2, "season_next", 1, 2)
    BBP_TextAt(B.I_CAT_R, "<CMD_FUNCR2>", x0 + w_si + B.GAP + B.KEY_W / 2, Y1, true, BBP_ChipScale("key_r2"))
    BBP_Zone(x0 + w_si + B.GAP + B.KEY_W / 2, Y1, B.KEY_W / 2, B.ROW_H / 2, "key_r2", 1, 2)
    x = x + w_season + 2 * B.PAD + B.BLOCK_GAP
  else
    BBP_Bg(B.B_SEASON, 0, 0, 0, 0, false)
    for i = 0, 2 do BBP_Quad(B.SEASON_ICON, i, nil, nil, 0, 0, 0, 0, false) end
    BBP_TextAt(B.I_CAT_L, "", 0, 0, false)
    BBP_TextAt(B.I_CAT_R, "", 0, 0, false)
  end
  if show_cat then
    BBP_Bg(B.B_CAT, x, Y1, w_cat + 2 * B.PAD, B.ROW_H, icons)
    local tx = x + B.PAD
    local plate = {tex_crc = CRC32(B.PLATE_TEX)}
    for i = 1, B.TABS_MAX do
      local c = B.catinfo[i]
      local cx = tx + (i - 1) * (B.TAB + B.TAB_GAP) + B.TAB / 2
      local here = i <= ntab and c ~= nil
      local sel = i == B.cat
      local lit = sel or B.hover == "tab_" .. i
      BBP_Quad(B.TAB_PLATE, i - 1, here and plate or nil, lit and B.PLATE_ON or B.PLATE_OFF, cx, Y1, B.TAB, B.TAB * 0.86, icons and here, false)
      BBP_Quad(B.TAB_ICON, i - 1, here and c.icon or nil, nil, cx, Y1, B.TAB_GLYPH, B.TAB_GLYPH, icons and here, not lit)
      if here then
        BBP_Zone(cx, Y1, B.TAB / 2, B.TAB * 0.43, "tab_" .. i, (not sel) and (i - B.cat) or nil, 1)
      end
    end
    BBP_TextAt(B.I_SEASON, "<CMD_FUNC2>", tx + w_tabs + B.GAP + B.KEY_W / 2, Y1, true, BBP_ChipScale("key_tab"))
    BBP_Zone(tx + w_tabs + B.GAP + B.KEY_W / 2, Y1, B.KEY_W / 2, B.ROW_H / 2, "key_tab", 1, 1)
  else
    BBP_Bg(B.B_CAT, 0, 0, 0, 0, false)
    BBP_TextAt(B.I_SEASON, "", 0, 0, false)
    for i = 0, B.TABS_MAX - 1 do
      BBP_Quad(B.TAB_PLATE, i, nil, nil, 0, 0, 0, 0, false)
      BBP_Quad(B.TAB_ICON, i, nil, nil, 0, 0, 0, 0, false)
    end
  end
  -- The page row, smaller, centred on CX below the grid.
  local s = B.PAGE_SCALE
  local tw, kw, g = B.PAGE_TEXT_W * s, B.KEY_W * s, B.GAP * s
  local w = kw + g + tw + g + kw
  BBP_Bg(B.B_PAGE, centre - w / 2 - B.PAD, Y2, w + 2 * B.PAD, B.PAGE_H, show_page and icons)
  BBP_TextAt(B.I_PAGE, VRFW.battle_bay_pages.page_text(), centre, Y2, show_page, s)
  BBP_TextAt(B.I_PAGE_L, "<CMD_FUNCL1>", centre - w / 2 + kw / 2, Y2, show_page, BBP_ChipScale("key_l1", s))
  BBP_TextAt(B.I_PAGE_R, "<CMD_FUNCR1>", centre + w / 2 - kw / 2, Y2, show_page, BBP_ChipScale("key_r1", s))
  if show_page then
    BBP_Zone(centre - w / 2 + kw / 2, Y2, kw / 2, B.PAGE_H / 2, "key_l1", -1, 0)
    BBP_Zone(centre + w / 2 - kw / 2, Y2, kw / 2, B.PAGE_H / 2, "key_r1", 1, 0)
  end
end

-- Entry point (called when a mod's screen gives the grid back).
function VRFW.battle_bay_pages.setup_line(a2)
  VRFW.battle_bay_pages.hidden = false
  VRFW.battle_bay_pages.draw()
end

-- A mod's screen over the grid.
function VRFW.battle_bay_pages.hide()
  VRFW.battle_bay_pages.hidden = true
  VRFW.battle_bay_pages.draw()
end

-- Every slot of the grid from the live records.
VRFW.battle_bay_pages.ICON_REQ = 3190452549
VRFW.battle_bay_pages.TEAM_INFO = 2151743654
VRFW.battle_bay_pages.PRE_KEY = @crc:vrfw_bbp_preload_emblem@
VRFW.battle_bay_pages.CLOCK = @crc:CMND_VRFW_BB_PAGE_CLOCK@
-- The paint id of a turn's crest waits (VRFW.paint.loaded): the preload on a slot's spare key, then its reveal.
VRFW.battle_bay_pages.TURN_PAINT = "VRFW.battle_bay_pages.turn"
VRFW.battle_bay_pages.hidden_slots = {}
VRFW.battle_bay_pages.drawn = {}
VRFW.battle_bay_pages.spares = {}
VRFW.battle_bay_pages.pend = nil

function VRFW.battle_bay_pages.grid_slot_count()
  return funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, VRFW.battle_bay_pages.GRID) or 0
end

-- milliseconds of the framework's monotonic clock, nil without it
function VRFW.battle_bay_pages.now()
  local t = VRFW.host.command(VRFW.battle_bay_pages.CLOCK)
  if type(t) == "number" then
    return t
  end
  return nil
end

function VRFW.battle_bay_pages.release_spares()
  local B = VRFW.battle_bay_pages
  for i in pairs(B.spares) do
    VRFW.host.menu_command(VRFW.commands.MODEL_SLOT_RESET, B.GRID, i, B.PRE_KEY)
  end
  B.spares = {}
end

-- Showing _pos_enjoy_list01 turns its WHOLE subtree on, the 1P / 2P mark plates included
VRFW.battle_bay_pages.marks = {}
VRFW.battle_bay_pages.after_restore_marks = VRFW.battle_bay_pages.after_restore_marks or {}

local function restore_marks(i)
  local B = VRFW.battle_bay_pages
  local a = B.marks[i]
  if a ~= nil and UpdateEmblemIconMesh ~= nil then
    local ok = pcall(UpdateEmblemIconMesh, table.unpack(a, 1, a.n))
    if ok then
      return (a[3] == true or a[4] == true) and "P" or "c"
    end
  end
  funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, B.GRID, @crc:_pos_enjoy_list01_p1@, false, i)
  funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, B.GRID, @crc:_pos_enjoy_list01_p2@, false, i)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, B.GRID, @crc:_enjoy_list_p2_base02@, false, i)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, B.GRID, @crc:_enjoy_list_p1_base02@, false, i)
  funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, B.GRID, @crc:_pos_1p01@, false, i)
  funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, B.GRID, @crc:_pos_1p02@, false, i)
  return "f"
end

function VRFW.battle_bay_pages.restore_marks(i)
  local r = restore_marks(i)
  for _, f in ipairs(VRFW.battle_bay_pages.after_restore_marks) do
    pcall(f, i)
  end
  return r
end

function VRFW.battle_bay_pages.show_nodes(only)
  local B = VRFW.battle_bay_pages
  local t = {}
  for i = 0, VRFW.battle_bay_pages.grid_slot_count() - 1 do
    if only ~= nil and not only[i] then
      t[#t + 1] = "="
    elseif B.hidden_slots[i] ~= true then
      funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, B.GRID, B.EMBLEM_NODE, true, i)
      t[#t + 1] = VRFW.battle_bay_pages.restore_marks(i)
    else
      t[#t + 1] = "-"
    end
  end
  return table.concat(t)
end

-- Drops the crest waits of turn p (their slots stay as they are).
local function unload_turn(p)
  local B = VRFW.battle_bay_pages
  for i in pairs(p.waiting or {}) do
    VRFW.paint.unload(B.GRID, i, B.TURN_PAINT)
  end
  for i in pairs(p.changed or {}) do
    VRFW.paint.unload(B.GRID, i, B.TURN_PAINT)
  end
end

function VRFW.battle_bay_pages.cancel(why)
  local B = VRFW.battle_bay_pages
  local p = B.pend
  B.pend = nil
  if p ~= nil then
    VRFW.battle_bay_pages.log("turn cancelled", why, "phase", p.phase)
    unload_turn(p)
    if p.phase ~= "preload" then
      VRFW.battle_bay_pages.show_nodes(p.changed)
    end
  end
  VRFW.battle_bay_pages.release_spares()
end

function VRFW.battle_bay_pages.ms(from)
  local now = VRFW.battle_bay_pages.now()
  if now == nil or from == nil then
    return -1
  end
  return now - from
end

-- A preloaded crest is in: the turn swaps once every one it waits for is in.
local function preload_in(_, i)
  local p = VRFW.battle_bay_pages.pend
  if p == nil or p.phase ~= "preload" or not p.waiting[i] then
    return
  end
  p.waiting[i] = nil
  if next(p.waiting) == nil then
    VRFW.battle_bay_pages.swap()
  end
end

-- A changed slot's new crest is in: the slot shows it, and the turn is done once every changed slot shows.
local function reveal_in(_, i)
  local B = VRFW.battle_bay_pages
  local p = B.pend
  if p == nil or p.phase ~= "reveal" or not p.changed[i] then
    return
  end
  p.changed[i] = nil
  VRFW.battle_bay_pages.show_nodes({[i] = true})
  if next(p.changed) == nil then
    VRFW.battle_bay_pages.done(p)
  end
end

-- A turn keeps the old crests on screen while the new ones load into spare icon slots, then swaps in one go; each
-- changed slot shows its crest once it is in (VRFW.paint.loaded: no Lua runs while they load).
function VRFW.battle_bay_pages.preload(what)
  local B = VRFW.battle_bay_pages
  -- A turn during the previous turn's reveal carries the slots that still wait for their crest.
  local carry = {}
  local old = B.pend
  if old ~= nil and old.phase ~= "preload" and old.changed ~= nil then
    for i in pairs(old.changed) do
      carry[i] = true
    end
  elseif old ~= nil and old.carry ~= nil then
    carry = old.carry
  end
  if old ~= nil then
    unload_turn(old)
  end
  VRFW.battle_bay_pages.release_spares()
  local teams, waiting, asked = {}, {}, 0
  B.pend = {phase = "preload", teams = teams, waiting = waiting, page = what, carry = carry, t0 = VRFW.battle_bay_pages.now()}
  for i = 0, VRFW.battle_bay_pages.grid_slot_count() - 1 do
    local team = funcLuaCommand(B.SLOT, i)
    if type(team) == "number" and team ~= 0 then
      teams[i] = team
      if B.drawn[i] ~= team or B.hidden_slots[i] == true then
        local ok, emblem = funcLuaCommand(B.TEAM_INFO, team, 6, 0)
        if ok then
          funcLuaMenuCommand(B.ICON_REQ, B.GRID, i, B.PRE_KEY, B.PRE_KEY, emblem, false, false)
          B.spares[i] = true
          asked = asked + 1
          waiting[i] = VRFW.paint.loaded(B.GRID, i, B.TURN_PAINT, preload_in) or nil
        end
      end
    end
  end
  VRFW.battle_bay_pages.log("preload", what, "crests", asked)
  if next(waiting) == nil then
    VRFW.battle_bay_pages.swap()
  end
end

function VRFW.battle_bay_pages.swap()
  local B = VRFW.battle_bay_pages
  local p = B.pend or {teams = {}}
  local changed = VRFW.battle_bay_pages.redraw(true)
  for i in pairs(p.carry or {}) do
    if B.hidden_slots[i] ~= true then
      changed[i] = true
    end
  end
  local turn = {phase = "reveal", teams = p.teams, page = p.page, changed = changed, t0 = p.t0,
                preload_ms = VRFW.battle_bay_pages.ms(p.t0)}
  B.pend = turn
  VRFW.battle_bay_pages.log("swap", p.page, "after", turn.preload_ms, "ms")
  for i in pairs(changed) do
    if not VRFW.paint.loaded(B.GRID, i, B.TURN_PAINT, reveal_in) then
      reveal_in(B.GRID, i)
    end
  end
  if B.pend == turn and next(changed) == nil then
    VRFW.battle_bay_pages.done(turn)
  end
end

function VRFW.battle_bay_pages.done(p)
  local B = VRFW.battle_bay_pages
  B.pend = nil
  VRFW.battle_bay_pages.release_spares()
  VRFW.battle_bay_pages.log(string.format("ready %s in %d ms (preload %d ms)", tostring(p.page),
               VRFW.battle_bay_pages.ms(p.t0), p.preload_ms or -1))
end

-- A mod's screen that only hid the grid's layers (the crest textures stay loaded) calls
function VRFW.battle_bay_pages.keep_crests(on)
  VRFW.battle_bay_pages.crests_kept = on == true
end

-- A team panel card instance set up by the game (OnSetupLayer, after the game's own priority).
function VRFW.battle_bay_pages.card_over_pitch(layer, idx)
  local B = VRFW.battle_bay_pages
  local pitch = funcLuaMenuCommand(B.GET_PRIO, B.PANEL_PITCH[layer], 0)
  local card = funcLuaMenuCommand(B.GET_PRIO, layer, idx)
  if type(pitch) ~= "number" or type(card) ~= "number" or card > pitch then
    return
  end
  funcLuaMenuCommand(B.SET_PRIO, layer, idx, pitch + 1, true)
  if idx == 0 then
    VRFW.battle_bay_pages.log("panel cards " .. tostring(layer) .. " over the pitch: priority " .. tostring(card) .. " -> "
                 .. tostring(pitch + 1))
  end
end

function VRFW.battle_bay_pages.redraw(turn)
  local B = VRFW.battle_bay_pages
  turn = turn == true
  if not turn then
    VRFW.battle_bay_pages.cancel("redraw")
  end
  local changed = {}
  for i = 0, VRFW.battle_bay_pages.grid_slot_count() - 1 do
    local team, unlocked, check, lock = funcLuaCommand(B.SLOT, i)
    if type(team) == "number" then
      local show = team ~= 0
      local was = B.hidden_slots[i] ~= true
      local same = turn and was == show and B.drawn[i] == (show and team or 0)
      if not turn or was ~= show then
        funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.GRID, i, show)
      end
      if show and not same then
        changed[i] = true
        funcLuaMenuCommand(VRFW.commands.MATERIAL_COLOR, B.GRID, i, @crc:gray_out@, 1, 1, 1)
        local kept = not turn and B.crests_kept == true and was and B.drawn[i] == team
        if (not turn or B.hidden_slots[i] == true) and not kept then
          funcLuaMenuCommand(VRFW.commands.MODEL_SLOT_RESET, B.GRID, i, B.EMBLEM_TEX)
        end
        SetupEmblemIcon(i, team, unlocked == true, check == true)
        funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, B.GRID, B.EMBLEM_NODE, not turn, i)
        if not turn then
          VRFW.battle_bay_pages.restore_marks(i)
        end
      end
      B.hidden_slots[i] = not show
      B.drawn[i] = show and team or 0
    end
  end
  VRFW.battle_bay_pages.lock_sync()
  return changed
end

function VRFW.battle_bay_pages.lock_look(lock, gold)
  local B = VRFW.battle_bay_pages
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, B.LOCK, B.LOCK_OFF, not gold, lock)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, B.LOCK, B.LOCK_ON, gold, lock)
  funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, B.LOCK, lock, B.LOCK_ANIME, gold and 0 or 2, B.LOCK_ANIME_TYPE)
end

function VRFW.battle_bay_pages.lock_sync()
  local B = VRFW.battle_bay_pages
  local held = {}
  for i = 0, VRFW.battle_bay_pages.grid_slot_count() - 1 do
    local team, unlocked, _, lock = funcLuaCommand(B.SLOT, i)
    if type(lock) == "number" and lock >= 0 then
      local on = type(team) == "number" and team ~= 0 and B.hidden_slots[i] ~= true
      if on then
        VRFW.battle_bay_pages.lock_look(lock, unlocked == true)
      end
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.LOCK, lock, on)
      held[lock] = true
    end
  end
  local n = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, B.LOCK)
  if type(n) == "number" then
    for k = 0, n - 1 do
      if not held[k] then
        funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.LOCK, k, false)
      end
    end
  end
  B.lock_sync_due = false
  B.hint_key = false
end

-- The lock hint of the focused slot.
function VRFW.battle_bay_pages.hint_off()
  local B = VRFW.battle_bay_pages
  if B.hint_lock ~= nil then
    funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, B.LOCK, B.LOCK_GUIDE, false, B.hint_lock)
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, B.LOCK, B.TEXT, false, B.hint_lock)
  end
  B.hint_lock = nil
  B.hint_key = nil
end

-- Every padlock instance's balloon and text hidden but `keep`'s (a padlock instance, or nil).
function VRFW.battle_bay_pages.guides_off(keep)
  local B = VRFW.battle_bay_pages
  local n = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, B.LOCK)
  if type(n) ~= "number" then
    return
  end
  for k = 0, n - 1 do
    if k ~= keep then
      funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, B.LOCK, B.LOCK_GUIDE, false, k)
      funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, B.LOCK, B.TEXT, false, k)
    end
  end
end

function VRFW.battle_bay_pages.hint()
  local B = VRFW.battle_bay_pages
  local cur = funcLuaMenuCommand(VRFW.commands.FOCUS_INDEX, B.GRID)
  if type(cur) ~= "number" or cur < 0 then
    return
  end
  local ok, locked, text, chain, buzz = pcall(funcLuaCommand, B.UNLOCK, cur)
  if not ok then
    return
  end
  if buzz == true then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, B.SE_NG)
  end
  local team, _, _, lock = funcLuaCommand(B.SLOT, cur)
  local key = nil
  if locked == true and type(text) == "number" and text ~= 0 and not B.hidden then
    -- Text ids are u32 crc32s.
    key = table.concat({ tostring(cur), tostring(team), tostring(text), tostring(chain), tostring(lock) }, ":")
  end
  if key == B.hint_key then
    return
  end
  VRFW.battle_bay_pages.hint_off()
  VRFW.battle_bay_pages.guides_off(lock)
  if key == nil or type(lock) ~= "number" or lock < 0 then
    return
  end
  local s = funcLuaCommand(B.TEXT_GET, text)
  if type(s) ~= "string" or s == "" then
    return
  end
  local has, name = funcLuaCommand(B.TEAM_INFO, team, 2)
  name = (has and type(name) == "string") and name or ""
  chain = type(chain) == "string" and chain or ""
  s = s:gsub("{team}", function() return name end)
  s = s:gsub("{chain}", function() return chain end)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, B.LOCK, B.TEXT, s, lock)
  funcLuaMenuCommand(@crc:CMND_UPDATE_TEXT_PLATE@, B.LOCK, lock, B.TEXT)
  funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, B.LOCK, B.LOCK_GUIDE, true, lock)
  funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, B.LOCK, B.TEXT, true, lock)
  B.hint_lock = lock
  B.hint_key = key
end

function VRFW.battle_bay_pages.can_turn()
  local B = VRFW.battle_bay_pages
  if not B.on or B.hidden then
    return false
  end
  if funcLuaMenuCommand(@crc:CMND_IS_OPEN_LAYER@, B.OPTLIST, 0, B.MENU) == true then
    return false
  end
  if funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, B.SUBWIN) == true then
    return false
  end
  if funcLuaMenuCommand(@crc:CMND_IS_OPEN_LAYER@, B.DIFFWIN, 0, B.MENU) == true then
    return false
  end
  return true
end

-- Sets the function a turn asks first (delta, mode): it may prepare the target page's rows and answer another delta.
function VRFW.battle_bay_pages.set_before_turn(fn)
  VRFW.battle_bay_pages.before_turn = fn
end

-- One frame of the strip's pointer targets: hovering lights a target, a left click makes its turn.
function VRFW.battle_bay_pages.pointer_step()
  local B = VRFW.battle_bay_pages
  local hot, ev = nil, nil
  if B.on and not B.hidden and B.tex_ready and B.pend == nil then
    ev = B.ptr.poll()
    hot = ev.hot
    if hot ~= nil and not VRFW.battle_bay_pages.can_turn() then
      hot = nil
    end
  else
    B.ptr.forget()
  end
  if hot ~= B.hover then
    B.hover = hot
    VRFW.battle_bay_pages.draw()
  end
  local turn = hot ~= nil and ev.left and ev.click == hot and B.zone_turn[hot] or nil
  if turn ~= nil then
    VRFW.battle_bay_pages.turn(turn[1], turn[2])
  end
end

-- mode 0 = page (L1 / R1), 1 = category (the bank's filter key, Tab), 2 = season (L2 / R2)
function VRFW.battle_bay_pages.turn(d, mode)
  local B = VRFW.battle_bay_pages
  VRFW.battle_bay_pages.query()
  if not VRFW.battle_bay_pages.can_turn() then
    return
  end
  if (mode == 0 and B.total <= 1) or (mode == 1 and B.cats <= 1) or (mode == 2 and B.seasons < 2) then
    return
  end
  local from = {B.season, B.cat, B.page}
  local cursor = funcLuaMenuCommand(VRFW.commands.FOCUS_INDEX, B.GRID)
  -- a mod may prepare the target page's rows first, and answer another delta
  if type(B.before_turn) == "function" then
    local ok, delta = pcall(B.before_turn, d, mode)
    if not ok then
      VRFW.battle_bay_pages.log("before_turn error: " .. tostring(delta))
    elseif type(delta) == "number" then
      d = delta
    end
  end
  local page = funcLuaCommand(B.CMD, d, mode)
  if type(page) ~= "number" then
    return
  end
  VRFW.battle_bay_pages.query()
  if from[1] == B.season and from[2] == B.cat and from[3] == B.page then
    return
  end
  if mode == 2 then
    VRFW.battle_bay_pages.load_info()   -- the categories of the new season (their count / names may differ)
    B.cat_cursor = {}
  end
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0005@)
  VRFW.battle_bay_pages.preload(string.format("s%d c%d p%d", B.season, B.cat, B.page))
  -- the cursor stays on its slot (a category turn: the slot left on that category), or the last filled one on a short page
  local to = cursor
  if mode == 1 and type(cursor) == "number" then
    B.cat_cursor[from[2]] = cursor
    to = B.cat_cursor[B.cat] or cursor
  end
  if type(to) == "number" and B.count > 0 then
    to = math.min(to, B.count - 1)
  end
  if type(to) == "number" and to ~= cursor then
    local n = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, B.GRID) or 0
    funcLuaMenuCommand(VRFW.commands.FOCUS_SET, B.GRID, to, true)
    funcLuaMenuCommand(@crc:CMND_SET_CURSOR_LOCATOR@, B.GRID, @crc:cursor@, to, n)
  end
  VRFW.battle_bay_pages.draw()
  VRFW.battle_bay_pages.log(string.format("turn mode %d %+d -> season %d/%d category %d/%d page %d/%d cursor %s 1P slot %s", mode, d,
               B.season, B.seasons, B.cat, B.cats, B.page, B.pages, tostring(cursor), tostring(B.p1slot)))
end

do
  local init = OnInit
  function OnInit(...)
    local r = table.pack(init(...))
    local ok, err = pcall(function()
      VRFW.battle_bay_pages.hidden = false
      VRFW.battle_bay_pages.shown, VRFW.battle_bay_pages.asked = {}, {}
      VRFW.battle_bay_pages.cat_cursor = {}
      VRFW.battle_bay_pages.query()
      VRFW.battle_bay_pages.load_info()
      local B = VRFW.battle_bay_pages
      B.ptr = B.ptr or VRFW.pointer.new()
      B.ptr.reset()
      B.hover = nil
      local names = {}
      for i = 1, math.min(B.cats, B.TABS_MAX) do
        names[#names + 1] = B.catinfo[i] and B.catinfo[i].key or "?"
      end
      local snames = {}
      for i = 0, B.seasons do
        snames[#snames + 1] = B.seasoninfo[i] and (B.seasoninfo[i].key ~= "" and B.seasoninfo[i].key or "all") or "?"
      end
      VRFW.battle_bay_pages.log(string.format("open page %d/%d categories %d [%s] pages %d seasons %d [%s] textures %d", B.page, B.pages,
                   B.cats, table.concat(names, " "), B.total, B.seasons, table.concat(snames, " "), #B.textures))
    end)
    if not ok then
      VRFW.battle_bay_pages.log("init error", tostring(err))
    end
    return table.unpack(r, 1, r.n)
  end
  if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(OnInit, init) end

  local function ours(a1)
    local B = VRFW.battle_bay_pages
    return a1 == B.LAYER or a1 == B.BG or a1 == B.TAB_PLATE or a1 == B.TAB_ICON or a1 == B.SEASON_ICON
  end

  local setup = OnSetupLayer
  function OnSetupLayer(a1, a2, ...)
    if ours(a1) then
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2, false)
      VRFW.battle_bay_pages.shown = {}
      pcall(VRFW.battle_bay_pages.draw)
      return
    end
    local r = table.pack(setup(a1, a2, ...))
    if VRFW.battle_bay_pages.PANEL_PITCH[a1] ~= nil then
      local ok, err = pcall(VRFW.battle_bay_pages.card_over_pitch, a1, a2)
      if not ok then
        VRFW.battle_bay_pages.log("card priority error", tostring(err))
      end
    end
    return table.unpack(r, 1, r.n)
  end
  if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(OnSetupLayer, setup) end

  local open = OnOpenLayer
  function OnOpenLayer(a1, a2, ...)
    if ours(a1) then
      VRFW.battle_bay_pages.shown = {}
      pcall(VRFW.battle_bay_pages.draw)
      return
    end
    if a1 == VRFW.battle_bay_pages.GRID or a1 == VRFW.battle_bay_pages.LOCK then
      VRFW.battle_bay_pages.lock_sync_due = true   -- the game gave the padlocks out: shown / hidden on the next Step
    end
    return open(a1, a2, ...)
  end
  if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(OnOpenLayer, open) end

  local fn = OnFunction
  function OnFunction(a1, a2, ...)
    local B = VRFW.battle_bay_pages
    local d, mode = nil, nil
    if a1 == B.FN_PREV then d, mode = -1, 0
    elseif a1 == B.FN_NEXT then d, mode = 1, 0
    elseif a1 == B.FN_CAT_PREV then d, mode = -1, 1
    elseif a1 == B.FN_CAT_NEXT then d, mode = 1, 1
    elseif a1 == B.FN_SEASON then d, mode = 1, 2
    elseif a1 == B.FN_SEASON_PREV then d, mode = -1, 2
    end
    if d ~= nil then
      local ok, err = pcall(VRFW.battle_bay_pages.turn, d, mode)
      if not ok then
        VRFW.battle_bay_pages.log("turn error", tostring(err))
      end
      return 1
    end
    -- the online variant has no OnFunction of its own: the page keys are its only functions
    if fn == nil then
      return 0
    end
    return fn(a1, a2, ...)
  end
  if fn ~= nil and type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(OnFunction, fn) end

  local back = OnBack
  function OnBack(a1, a2, ...)
    if a1 == VRFW.battle_bay_pages.GRID then
      pcall(VRFW.battle_bay_pages.cancel, "back")
      VRFW.host.command(VRFW.battle_bay_pages.RESET)
    end
    return back(a1, a2, ...)
  end
  if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(OnBack, back) end

  local setupIcon = SetupEmblemIcon
  function SetupEmblemIcon(a1, a2, a3, a4, ...)
    local r = table.pack(setupIcon(a1, a2, a3, a4, ...))
    if type(a1) == "number" then
      VRFW.battle_bay_pages.drawn[a1] = a2 or 0
    end
    if (a2 == nil or a2 == 0) and VRFW.battle_bay_pages.on and (VRFW.battle_bay_pages.total > 1 or VRFW.battle_bay_pages.seasons >= 2) then
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, VRFW.battle_bay_pages.GRID, a1, false)
      if type(a1) == "number" then
        VRFW.battle_bay_pages.hidden_slots[a1] = true
      end
    end
    return table.unpack(r, 1, r.n)
  end

  local marks = UpdateEmblemIconMesh
  if marks ~= nil then
    function UpdateEmblemIconMesh(a1, ...)
      if type(a1) == "number" then
        VRFW.battle_bay_pages.marks[a1] = table.pack(a1, ...)
      end
      return marks(a1, ...)
    end
  end

  local step = Step
  -- frame-calls: loop left: the unlock hint asks the grid's focus and the slot's unlock state (two VRFW commands, which also carry the locked-press buzz) each frame; the pointer and the padlock sync run only while due
  function Step(...)
    local r = {n = 0}
    if step ~= nil then
      r = table.pack(step(...))
    end
    local B = VRFW.battle_bay_pages
    if B.ptr ~= nil then
      local pok, perr = pcall(VRFW.battle_bay_pages.pointer_step)
      if not pok then
        VRFW.battle_bay_pages.log("pointer error, the strip's pointer targets are off: " .. tostring(perr))
        B.ptr = nil
      end
    end
    if B.lock_sync_due == true and B.on and B.pend == nil then
      local lok, lerr = pcall(VRFW.battle_bay_pages.lock_sync)
      if not lok then
        B.lock_sync_due = false
        VRFW.battle_bay_pages.log("padlock sync error", tostring(lerr))
      end
    end
    if B.hint_err == nil then
      local hok, herr = pcall(VRFW.battle_bay_pages.hint)
      if not hok then
        B.hint_err = tostring(herr)
        VRFW.battle_bay_pages.log("unlock hint error (hint off)", B.hint_err)
      end
    end
    return table.unpack(r, 1, r.n)
  end
  if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(Step, step) end
end
