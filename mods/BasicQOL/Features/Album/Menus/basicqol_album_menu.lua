INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_PROG_COMMON")

-- The framework names are read in Names() at the first callback: VRFW exists only once the patch files ran, after this
-- chunk loaded (docs/framework/recipes.md, menu screen scripts).
local CMD, C, L, L_LINE, L_BACKDROP, FRAME, GUIDE, LINE_TEXT, FN, PLATE, CREST, FILTER, SOURCES, TEAM_ROWS
local SY_MOVE, SY_PAGE, SY_ERROR, SY_BACK

local function Names()
  CMD = { OPEN = VRFW.commands.BASICQOL_ALBUM_OPEN, PAGE = VRFW.commands.BASICQOL_ALBUM_PAGE,
    TEAMS = VRFW.commands.BASICQOL_ALBUM_TEAMS, WINS = VRFW.commands.BASICQOL_ALBUM_WINS,
    SEARCH = VRFW.commands.BASICQOL_ALBUM_SEARCH,
    FILTER_COUNT = VRFW.commands.BASICQOL_ALBUM_FILTER_COUNT,
    FILTER_SET = VRFW.commands.BASICQOL_ALBUM_FILTER_SET,
    SOURCES = VRFW.commands.BASICQOL_ALBUM_SOURCES }
  -- what the «where to get him» window asks on the press: each team's matches, a Taisen Route's title, the gacha pools
  SOURCES = {
    BEATEN = VRFW.commands.VRFW_TEAM_BEATEN,               -- (team) -> rival, chain tiles, chain won, pieces, story, chain keys
    CHAIN_FIND = VRFW.commands.VRFW_TEAM_CHAIN_FIND,       -- (chain key) -> index, -1 = none
    CHAIN_GET = VRFW.commands.VRFW_TEAM_CHAIN_GET,         -- (index) -> key, mod, host, pachanga, title
    GACHA_OF = VRFW.commands.VRFW_GACHA_OF_CHARACTER,      -- (chara_base) -> pool indexes
    GACHA_TEXTS = VRFW.commands.VRFW_GACHA_TEXTS,          -- (index) -> command, banner, no cost, count, title text ids
  }
  C = {
    LANG = VRFW.commands.GET_LANGUAGE_CODE, SND = VRFW.commands.SND_PLAY, VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,
    OPEN_MENU = VRFW.commands.OPEN_MENU_OBJECT, CLOSE_MENU = VRFW.commands.CLOSE_MENU_OBJECT, IS_MENU = VRFW.commands.IS_EXIST_MENU_OBJECT, IS_OPEN_MENU = VRFW.commands.IS_OPEN_MENU_OBJECT,
  }
  -- the page's layers (content\menus\album.toml)
  L = { PLATE = VRFW.crc32("basicqol_alb_plate"), ICON = VRFW.crc32("basicqol_alb_icon"), FACE = VRFW.crc32("basicqol_alb_face"), TEXT = VRFW.crc32("basicqol_alb_text"), CREST = VRFW.crc32("basicqol_alb_crest"),
    FILTER_PLATE = VRFW.crc32("basicqol_alb_fw_plate"),
    FILTER_TEXT = VRFW.crc32("basicqol_alb_fw_text"), FW_CREST = VRFW.crc32("basicqol_alb_fw_crest") }
  -- «Equipo»'s team rows: the crest's size (options.toml [config.album.team_rows])
  TEAM_ROWS = { CREST = "album.team_rows.crest" }
  L_LINE = VRFW.crc32("mainmenu90_05_content_guide_line01")
  L_BACKDROP = VRFW.crc32("basicqol_alb_backdrop")
  FRAME = { MENU = VRFW.crc32("play_guide_top_menu"), CROSS_CALL = VRFW.commands.CROSS_CALL,
    BACKGROUND = "BasicQOL.album_visit.frame_background" }
  GUIDE = { BUTTON = VRFW.crc32("mainmenu01_07_button_guide"), GLYPH = VRFW.crc32("_text_btn01"), GLYPH_W = 50,
    GAP = 16, TEXT_PX = 26, REFRESH_NAME = "BasicQOL.album_visit.guide", SHOWN_NAME = "BasicQOL.album_visit.footer_shown" }
  LINE_TEXT = VRFW.crc32("_text_guide01")
  -- the anchor's functions (crc32 of the cmd row names)
  FN = {
    [VRFW.crc32("basicqol_alb_up")] = "up", [VRFW.crc32("basicqol_alb_down")] = "down", [VRFW.crc32("basicqol_alb_left")] = "left", [VRFW.crc32("basicqol_alb_right")] = "right",
    [VRFW.crc32("basicqol_alb_type_next")] = "type_next", [VRFW.crc32("basicqol_alb_group_prev")] = "group_prev", [VRFW.crc32("basicqol_alb_group_next")] = "group_next",
    [VRFW.crc32("basicqol_alb_plate_prev")] = "plate_prev", [VRFW.crc32("basicqol_alb_plate_next")] = "plate_next", [VRFW.crc32("basicqol_alb_accept")] = "accept",
    [VRFW.crc32("basicqol_alb_multi")] = "multi", [VRFW.crc32("basicqol_alb_filter")] = "filter", [VRFW.crc32("basicqol_alb_select_key")] = "select_key",
    [VRFW.crc32("basicqol_alb_settings")] = "settings",
  }
  -- the player plate the page opens (personal_plate_menu in its players-universe mode)
  PLATE = {
    MENU = VRFW.crc32("personal_plate_menu"), PAGE = VRFW.crc32("team11_01_personal_plate"),
    P_PARAM = BasicQOL.page.ALBUM_PLATE.P_PARAM, P_LEVEL = BasicQOL.page.ALBUM_PLATE.P_LEVEL,
    P_RARITY = BasicQOL.page.ALBUM_PLATE.P_RARITY,
    FLAG = BasicQOL.page.ALBUM_PLATE.FLAG --[[BasicQOL.album_plate: set while this page shows the plate]],
    SET = VRFW.commands.PLATE_SET --[[(param, level, rarity, false): the plate's player]],
    PAGE_PREV = 567813453, PAGE_NEXT = 2019940505, PAGE_UPDATE = VRFW.commands.UPDATE_PERSONAL_PLATE_PAGE_INFO,
    RARITY_DEFAULT = 4,
    CARD = BasicQOL.page.ALBUM_PLATE.CARD,
    CARD_TEAM = BasicQOL.page.ALBUM_PLATE.CARD_TEAM,            -- VRFW.plate_card_team: the team that dresses that card
    SET_OWNER = BasicQOL.page.ALBUM_PLATE.SET_OWNER,            -- VRFW.plate_set_owner: the plate shows the card's whole move set, learned by this saved copy (0 = none)
  }
  SY_MOVE, SY_PAGE, SY_ERROR, SY_BACK = VRFW.crc32("sy0005"), VRFW.crc32("sy0009"), VRFW.crc32("sy0003"), VRFW.crc32("sy0006")
  -- the framework values of the filter button and the windows (FILTER is the table below)
  FILTER.SOUND_OK = VRFW.crc32("sy0000")
end

local STYLE = {
  section = "fs2_26_w_lc_2d2_001_nr", tab = "fs_28_b_lc_2d0_001", name = "fs_28_b_lc_2d0_001",
  bar = "fs_28_w_lc_2d0_001",          -- white, no outline: the group labels on the tab bar
  head = "fs2_26_w_lc_2d2_001_nr",
}
local P = { x = 60, width = 900, type_y = 168, type_h = 44, tabs_y = 206, tab_h = 58, tab_gap = 4, key_w = 46,
  band_y = 274, band_h = 40, top = 280, cols = 2, rows = 10, row_h = 50, row_gap = 4, col_gap = 14, bar_gap = 10, face = 50, extra_icon = 25, extra_unit = 13.25,
  extra_scale = 0.75, name_scale = 0.95, name_min = 0.78, name_unit = 15.5, band_text_x = 36, band_right = 70, band_count_w = 260, crest = 34, row_crest = 44, page_y = 878, badge_x = 1880, badge_y = 912, badge_h = 44 }
P.col_w = math.floor((P.width - P.col_gap) / 2)
local ROW = { cap = 32, left = 26.125, right = 11, slant = 15.125, edge_inset = 5 }  -- edge_inset: the plate's visible top and bottom margin
local PER_PAGE = P.cols * P.rows
local ART, SPRITE = "#/menu/220_img/basicqol_club_stats/basicqol_club_stats.g4tx", "basicqol_club_stats_"
local RETAIL = {
  list = { tex = "#/menu/51_save/save01/save01_02/save01_02.g4tx",
           off = "list_base_s01_off", focus = "list_base_s01_ol" },
  cursor = { tex = "#/menu/20_cmn/cmn05/cmn05_01/cmn05_01.g4tx", sprite = "cur01", w = 128, h = 152 },
  tabs = { tex = "#/menu/200_icon/16_icon_list_tab/<LG>/icon_list_tab.g4tx", w = 144, h = 96 },
  strip = { tex = "#/menu/20_cmn/cmn06/cmn06_01/cmn06_01.g4tx", w = 1036, h = 76, band_t = 14, band_b = 62,
            slant = 8 / 42, tab_aspect = 1.5, label_aspect = 2.5,   -- a tab's width per bar height: an icon's, a text's
            variants = { { sprite = "list_tab_base01", left = 162, right = 882 },
                         { sprite = "list_tab_base01_02", left = 122, right = 922 } } },
  focus = { tex = "#/menu/20_cmn/cmn06/cmn06_20/cmn06_20.g4tx", sprite = "icon_base01", w = 92, h = 52,
            mid_l = 5, mid_r = 85 },
}
-- the small slanted bar on a row plate's left border (a flat coloured sprite per state: CMND_SET_PRIM_COLOR does not tint the cmn01_10 quad; transparent pad on every side for bilinear sampling): blue = in the club, red = not; its left side is the plate's border (ROW.right at the bottom, ROW.left at the top); rgb 0..1
local OWNED_BAR = { w = 32, h = 44, pad = 2, owned = "album_owned_bar", missing = "album_missing_bar", marked = "album_marked_bar" }
-- the tick of a marked row (the filter window's sprites), over the row's bar
local MARK_TICK = { tex = "#/menu/10_win/win07/win07_04/win07_04.g4tx", base = "icon_base01", check = "icon_check01", dx = 2, check_dx = -4, check_w = 44, size = 32 }
-- a locked row (Features/Album/Scripts/lib/album_unlocks.lua: none of his teams beaten yet, never in the club): the game's padlock in
-- the row's box, and in place of his face when his row has no crest (row field 15)
local LOCK = { atlas = "#/menu/102_team/team00/team00_01/team00_01.g4tx", sprite = "icon_lock01" }
-- the bust's bottom meets the row plate's bottom edge
local FACE_LIFT = 3
local KIND_GAME, KIND_TEAM, KIND_SEARCH = 2, 3, 4
local FACE_POOL = 3 * PER_PAGE      -- mini-face instances: the shown page's, the next page's and the previous page's
local FACE_OFF = -4000              -- x of a mini-face kept loaded off the screen
-- the pointer zones lit on hover (a row takes the selection instead)
local HOVER_LIT = { type = true, type_key = true, group = true, group_key = true, bar_page = true, page = true }
local HOVER_ALPHA = 0.5

local S = { ready = false, ok = false, kind = KIND_GAME, group = 1, page = 1, pages = 1, sel = 1, data = nil,
  rows = {}, total = 0, owned = 0, texts = {}, game_texts = {},
  dirty = true, frame = 0, plate = nil, line = nil, zones = {}, ptr = {},
  faces = nil, ahead = {}, faces_dirty = false,
  multi = false, marks = {}, marked = 0, marked_seq = 0, balance = 0 }

local Page, Log, M

local function Bind()
  if Page ~= nil then return end
  Names()
  Page = BasicQOL.page
  Log, M = Page.logger("basicqol album"), VRFW.host.menu_command
end

local function Tx(name)
  return Page.tx(S.texts, "BasicQOL.Album.", name)
end

-- A game text row (its id or name), read once per page open (S.game_texts is cleared in OnInit): the draws ask no text.
local function GameTx(id)
  local t = S.game_texts[id]
  if t == nil then
    t = VRFW.host.text(id)
    S.game_texts[id] = t
  end
  return t
end

local function Snd(s) VRFW.host.command(C.SND, s) end

local Kit   -- VRFW.screen_kit.new in OnInit

-- A texture the page waits for came in: the page draws again with it.
local function TextureIn()
  S.dirty = true
end

-- True once texture file `tex` is in; the first ask loads it and redraws the page when it comes in.
-- A texture path that is not a string is never loaded: the engine would read it as a null path.
local function TexReady(tex)
  if type(tex) ~= "string" then return false end
  if VRFW.paint.texture_in(tex) then return true end
  VRFW.paint.texture(tex, "BasicQOL.album.texture", TextureIn)
  return false
end

local function Quad(layer, tex, sprite, x, y, w, h, raise)
  return Kit.quad(layer, tex, sprite, x, y, w, h, { raise = raise })
end

local function Plate(layer, look, x, y, w, h)
  return Quad(layer, RETAIL.list.tex, RETAIL.list[look], x, y, w, h)
end

local function RowPlate(layer, look, x, y, w)
  local c = ROW.cap
  Quad(layer, ART, SPRITE .. "album_" .. look .. "_l", x, y, c, P.row_h)
  Quad(layer, ART, SPRITE .. "album_" .. look .. "_m", x + c, y, w - 2 * c, P.row_h)
  Quad(layer, ART, SPRITE .. "album_" .. look .. "_r", x + w - c, y, c, P.row_h)
end

-- The row's count badge (owner 2026-12-09: «menos alto y en el centro del borde derecho de la tarjeta»): half the
-- card's height, the row plate's slant, its middle on the card's slanted right edge (half on the card, half past it);
-- the card keeps its whole width. Sizes in screen units: `h` the sprite height (its frame and dark drop included),
-- `cap` a side slice's width, `edge_in` the card's right edge at mid height from the row's end, `extra` what the drawn
-- quads add to the width measured at mid height (clear px and slant), `max_w` the widest at mid height (its outer
-- half stays clear of the next column's card, 51 units away), `min_w`, `pad`, `icon`, `gap`, `scale` of the count.
local BADGE = { h = 24, cap = 12, edge_in = 18.5, extra = 10.25, max_w = 94, min_w = 52, pad = 6, icon = 16, gap = 4,
  scale = 0.6 }

local function Cursor(x, y, h)
  local R = RETAIL.cursor
  local w = h * R.w / R.h
  return Quad(L.ICON, R.tex, R.sprite, x - w, y - h / 2, w, h)
end

local function Text(s, x, y, style, sc)
  return Page.text(Kit, L.TEXT, STYLE[style] or STYLE.name, s, x, y, sc)
end

-- a text centred on cx (its width estimated from the glyph size `px` of the style at scale 1)
local function TextC(s, cx, y, style, px, sc)
  sc = sc or 1
  return Text(s, cx - Page.text_width(s, px, sc) / 2, y, style, sc)
end

local function TextR(s, rx, y, style, px, sc)
  sc = sc or 1
  return Text(s, rx - Page.text_width(s, px, sc), y, style, sc)
end

local function Fit(s, px, size) return Page.fit(s, px, size) end

local KEEPER_SHIRT = 2           -- CMND_VRFW_CONTACT_KIT flags: the keeper shirt
local function RowKit(r)
  if (r.param or 0) == 0 or VRFW.commands == nil then return nil end
  local team = r.dress_team or 0
  local id = r.param .. ":" .. team
  local kit = S.kits[id]
  if kit == nil then
    kit = false
    local t = VRFW.host.command(VRFW.commands.VRFW_CONTACT_KIT, r.param, team)
    if type(t) == "table" and type(t.uniform) == "number" and t.uniform ~= 0 then
      kit = { kit = t.uniform, keeper = bit32.band(tonumber(t.flags) or 0, KEEPER_SHIRT) ~= 0, use_args = true }
    end
    S.kits[id] = kit
  end
  return kit or nil
end

-- The look of a row's mini-face: a player in his team kit; a coach or manager card gets its role's outfit from
-- VRFW.face_icon's fixed roles (the row's card, docs/framework/card-look.md «Fixed roles»).
local function FaceLook(r)
  return RowKit(r) or { use_args = true }
end

-- The mini-face pool (basicqol_alb_face, FACE_POOL instances, outside the screen kit's slots): every face of the shown
-- page is asked in the frame its page is read, and the next page's faces load off the screen meanwhile, so a page
-- turned to shows its faces at once. A face keeps its instance while either page shows it.

-- what a mini-face shows: the same card in the same look
local function FaceSig(r)
  return r.base .. ":" .. r.param .. ":" .. (r.dress_team or 0) .. ":" .. (r.staff or "")
end

-- face instance i opened once per page opening
local function FaceOpen(i)
  if S.faces.open[i] then return end
  S.faces.open[i] = true
  M(VRFW.commands.OPEN_LAYER, L.FACE, i)
end

-- face instance i shows row r's face centred at (cx, cy); VRFW.face_icon asks a new face only when the character or
-- his look changed, and keeps the mesh hidden until that face is in
local function FacePut(i, r, cx, cy)
  local F, sig, spot = S.faces, FaceSig(r), cx .. ":" .. cy
  FaceOpen(i)
  local new = F.of[i] ~= sig
  if new then
    if F.of[i] ~= nil then F.at[F.of[i]] = nil end
    F.of[i], F.at[sig] = sig, i
  end
  if new or F.spot[i] ~= spot then
    F.spot[i] = spot
    VRFW.face_icon.card(L.FACE, i, { chara = r.base, card = r.param }, cx, cy, P.face, FaceLook(r))
  end
  Kit.set(L.FACE, i, "vis", C.VISIBLE, L.FACE, i, true)
end

-- face instance i out of the page: its face stays loaded off the screen, an empty instance is hidden. The move goes
-- through VRFW.face_icon.place so the face's next FacePut on the page moves it back.
local function FacePark(i)
  local F = S.faces
  if F.of[i] == nil then
    if F.open[i] then Kit.set(L.FACE, i, "vis", C.VISIBLE, L.FACE, i, false) end
    return
  end
  local spot = FACE_OFF .. ":" .. 0
  if F.spot[i] ~= spot then
    F.spot[i] = spot
    VRFW.face_icon.place(L.FACE, i, FACE_OFF, 0, P.face)
  end
end

local function BeginFrame()
  Kit.begin()
  S.zones = {}
  if S.ptr then S.ptr.begin() end
end

local function Zone(x, y, w, h, kind, v)
  local id = kind .. ":" .. tostring(v)
  S.zones[id] = { kind = kind, v = v, x = x, y = y, w = w, h = h }
  if S.ptr then S.ptr.rect(x, y, w, h, id) end
end

local function EndFrame()
  Kit.finish()
end

local function ParamSet(k, v)
  if VRFW.param.has(k) then VRFW.param.clear(k) end
  VRFW.param.set(k, v)
end

local function ParamClear(k)
  if VRFW.param.has(k) then VRFW.param.clear(k) end
end

-- whether the plate exists: kept until a menu opens or closes somewhere (VRFW.menu.presence), so a wait for it asks the
-- game only around a change
local function PlateExists() return VRFW.menu.presence.ask(VRFW.commands.IS_EXIST_MENU, PLATE.MENU) end

-- a row with no card to show on the plate: a locked player («???») or a team of «Equipo»'s list
local function NoCard(r)
  return r.hidden or r.team_index ~= nil
end

local function PlateUp()
  local up = VRFW.host.command(C.IS_OPEN_MENU, PLATE.MENU, PLATE.PAGE)
  return up == true
end

-- A real-time wait of options.toml [config.album] `key` seconds, started (an error names a missing key): the plate's
-- waits never count frames, menus run at any frame rate.
local function Wait(key)
  local w = VRFW.key_repeat.wait_seconds(VRFW.host.config("BasicQOL", "album." .. key, "number"))
  w:start()
  return w
end

local function DressTeam(r)
  if r.dress_team ~= nil and r.dress_team ~= 0 then
    ParamSet(PLATE.CARD_TEAM, r.dress_team)
  else
    ParamClear(PLATE.CARD_TEAM)
  end
end

local function Who(r)
  local rar = r.rarity
  if rar == nil or rar < 0 then rar = PLATE.RARITY_DEFAULT end
  return r.param, math.max(1, r.level), rar
end

-- the plate set aside while a locked row is selected (closed: its 3D model and pages would show who he is)
local function PlateHide()
  if PlateExists() then VRFW.host.command(C.CLOSE_MENU, PLATE.MENU) end
  S.plate = { state = "hidden" }
  S.first_page = true
end

local function PlateOpen(r)
  if NoCard(r) then return PlateHide() end
  local param, level, rar = Who(r)
  ParamSet(PLATE.P_PARAM, param)
  ParamSet(PLATE.P_LEVEL, level)
  ParamSet(PLATE.P_RARITY, rar)
  ParamSet(PLATE.FLAG, 1)
  ParamSet(PLATE.CARD, param)
  ParamSet(PLATE.SET_OWNER, r.owner or 0)
  DressTeam(r)
  -- a plate still closing (a locked row was just left) is revived by the open: it keeps the player it showed and never
  -- reads the open params, so it takes the row through PLATE.SET once up (PlateStep -> PlateApply)
  local revived = PlateExists()
  VRFW.host.command(C.OPEN_MENU, PLATE.MENU)
  S.plate = { state = "opening", wait = Wait("plate_open_seconds"), seen = false, param = (not revived) and param or nil,
    pending = revived and r or nil }
  Log("plate open asked: param", param, "level", level, "rarity", rar, revived and "(closing plate revived)" or "")
end

local function PlateApply()
  local r, P_ = S.rows[S.sel], S.plate
  P_.pending = nil
  if r == nil then return end
  local param, level, rar = Who(r)
  ParamSet(PLATE.SET_OWNER, r.owner or 0)
  if P_.param == param and P_.level == level and P_.rarity == rar then return end
  ParamSet(PLATE.CARD, param)
  DressTeam(r)
  M(PLATE.SET, param, level, rar, false)
  P_.param, P_.level, P_.rarity = param, level, rar
end

-- The plate takes the row once the focus settled (PlateStep): at the next Step after a key move from rest, else once
-- the focus rested [config.album] plate_rest_seconds (a scroll or the pointer goes over many rows).
local function PlateShow(by_pointer)
  local r = S.rows[S.sel]
  local P_ = S.plate
  if r == nil or P_ == nil then return end
  if NoCard(r) then
    if P_.state ~= "hidden" then PlateHide() end
    return
  end
  if P_.state == "hidden" or P_.state == "failed" or (P_.state == nil and not PlateExists()) then
    PlateOpen(r)
    return
  end
  local rested = P_.rest == nil or P_.rest:over()
  P_.pending = r
  P_.rest = Wait("plate_rest_seconds")
  P_.now = rested and not by_pointer
end

-- the page's backdrop on and the frame's background off (on = true), or the reverse, in one step
local function Cover(on)
  if S.cover == on then return end
  S.cover = on
  M(C.VISIBLE, L_BACKDROP, 0, on)
  VRFW.host.command(FRAME.CROSS_CALL, FRAME.MENU, FRAME.BACKGROUND, not on)
  Log("backdrop", on and "shown, frame background hidden" or "hidden, frame background shown")
end

local function PlateStep()
  local P_ = S.plate
  if P_ == nil or P_.state ~= "opening" then
    if P_ ~= nil and P_.state == "up" and P_.pending ~= nil and (P_.now or P_.rest:over()) then
      P_.now = false
      PlateApply()
    end
    return
  end
  if PlateExists() then
    P_.seen = true
    -- up: the plate's OnOpenEndLayer told it (135_album_pages.lua); a revived plate is asked only on menu news
    local news = VRFW.menu.presence.version()
    local asked = news ~= nil and news ~= P_.news
    P_.news = news
    if P_.told_up or (asked and PlateUp()) then
      P_.state = "up"
      ParamClear(PLATE.P_PARAM)
      ParamClear(PLATE.P_LEVEL)
      ParamClear(PLATE.P_RARITY)
      Log("plate up")
      Cover(true)
      S.dirty = true                     -- the guide's zones are read again
      if P_.pending ~= nil then PlateApply() end
    end
  elseif P_.seen or P_.wait:over() then
    Log("the plate did not open" .. (P_.seen and "" or (" within " .. P_.wait.seconds .. " s"))
      .. ": the next row shown opens it again")
    P_.state = "failed"
    Page.album_plate_release()
  end
end

-- the plate's cross-call from its OnOpenEndLayer: its page ended opening (135_album_pages.lua)
rawset(_ENV, "BasicQOL.album_plate_up", function()
  if S.plate ~= nil and S.plate.state == "opening" then S.plate.told_up = true end
end)

-- the plate's cross-call: whether it shows its first page (the album's footer follows it)
rawset(_ENV, "BasicQOL.album_plate_first_page", function(first)
  first = first ~= false
  if first ~= S.first_page then
    S.first_page = first
    S.dirty = true
  end
end)

local function PlatePage(d)
  if S.plate == nil or S.plate.state ~= "up" or not PlateUp() then
    Snd(SY_ERROR)
    return
  end
  M(d < 0 and PLATE.PAGE_PREV or PLATE.PAGE_NEXT)
  M(PLATE.PAGE_UPDATE)
end

local function Groups()
  if S.kind == KIND_TEAM then return S.team_bar or {} end
  return S.data and S.data.groups and S.data.groups[S.kind] or {}
end

-- A group's key that outlives a new read of the album (its label, series and name; its place in the list does not)
local function GroupKey(g)
  if g == nil then return nil end
  return tostring(g[1]) .. "|" .. tostring(g[3]) .. "|" .. tostring(g[6])
end

local function GroupIndex(gl, key)
  for i, g in ipairs(gl or {}) do
    if GroupKey(g) == key then return i end
  end
  return nil
end

-- The «Equipo» bar: the «Juego» bar's series that have teams, with their tabs, icons and bar pages (renumbered so that
-- no page is empty), each with its team groups (`teams`: indexes of the team kind's groups, group field 3 = series).
local function BuildTeamBar()
  local groups = S.data and S.data.groups or {}
  local of_series = {}
  for i, g in ipairs(groups[KIND_TEAM] or {}) do
    local si = tonumber(g[3]) or 0
    if si ~= 0 then
      of_series[si] = of_series[si] or {}
      of_series[si][#of_series[si] + 1] = i
    end
  end
  local bar, page, last = {}, 0, nil
  for _, g in ipairs(groups[KIND_GAME] or {}) do
    local teams = of_series[tonumber(g[3]) or 0]
    if teams ~= nil then
      if g[8] ~= last then page, last = page + 1, g[8] end
      bar[#bar + 1] = { g[1], g[2], g[3], g[4], g[5], g[6], g[7], page, g[9], teams = teams }
    end
  end
  S.team_bar = bar
end

-- True while «Equipo» lists the series' teams (no team opened yet)
local function TeamsView()
  return S.kind == KIND_TEAM and S.team == nil and S.search == nil
end

-- the group a page read asks for: the opened team in «Equipo»
local function PageGroup()
  if S.kind == KIND_TEAM then return S.team or 0 end
  return S.group
end

local function BarPage(gl, k)
  local g = gl[k]
  return g and tonumber(g[8]) or 1
end

-- the bar's last page (the groups come sorted by page)
local function BarLast(gl)
  return BarPage(gl, #gl)
end

-- a tab icon as (atlas, sprite): "<atlas>:<sprite>" as it is, a bare sprite of the retail tab atlas
local function TabPicture(picture)
  local atlas, sprite = picture:match("^(.*):([^:]+)$")
  if atlas then return atlas, sprite end
  return RETAIL.tabs.tex, picture
end

local function LineText()
  if not S.ok then return Tx("Unavailable") end
  if S.multi then
    local total = 0
    for _, m in pairs(S.marks) do total = total + m.count end
    return VRFW.text_fold.fill_template(Tx("MarkedLine"), S.marked, total, S.balance)
  end
  return Tx("Line")
end

local function SetLine()
  local s = LineText()
  if s ~= S.line then
    S.line = s
    M(C.SET_TEXT, L_LINE, LINE_TEXT, s)
  end
end

-- the box of a locked row, or of a player who cannot be signed yet (VRFW.album.locked): the padlock, no price
local function LockExtra()
  return { text = "", count = 0, atlas = LOCK.atlas, sprite = LOCK.sprite }
end

-- the row extras of the first offered AlbumActions entry with RowExtras, read once a page (its answer is whole: no retry)
local function LoadRowExtras()
  local a = VRFW.album.action("RowExtras", "function")
  if a == nil then return end
  local ok, extras = pcall(a.RowExtras, S.rows)
  if not ok then
    Log("row extras error", tostring(extras))
    return
  end
  if type(extras) == "table" then
    for k, r in ipairs(S.rows) do
      local e = extras[k]
      local whole = type(e) == "table" and type(e.text) == "string" and type(e.atlas) == "string"
        and type(e.sprite) == "string"
      local locked = r.lock or not r.owned and VRFW.album.locked(r.param) ~= nil
      r.extra = locked and LockExtra() or (whole and r.buyable and e or nil)
    end
    S.dirty = true
  end
end

-- why a row is locked: the text of the opening's unlock sources (CMND_BASICQOL_ALBUM_OPEN `lock_text`), naming no team
local function LockText()
  return Tx(S.data and S.data.lock_text or "LockChronicle")
end

-- One frame of the save's Chronicle and story wins, after the opening: asks VRFW.team_beaten about the next teams
-- CMND_BASICQOL_ALBUM_TEAMS gives (at most the opening's teams_per_frame) and hands every answer, "team:chronicle:story"
-- (1 / 0), to CMND_BASICQOL_ALBUM_WINS. While the script's team index is still being built the walk waits for the menu
-- feed BasicQOL.album_team_index (S.wins.waiting, cleared by OnTeamIndex) and asks nothing meanwhile. True
-- once the walk ended having revealed someone, or when the opening was read before the index (its rows held by no team
-- were shown locked): the page is read again then.
local function WinsStep()
  local w = S.wins
  if w == nil or w.done or w.waiting or not S.ok then return false end
  local answer = VRFW.host.command(CMD.TEAMS, S.data.teams_per_frame)
  if type(answer) == "table" and answer.building then
    w.waiting = true
    return false
  end
  if type(answer) == "table" and answer.reread then w.reread = true end
  local teams = type(answer) == "table" and answer.teams or nil
  if type(teams) ~= "table" or #teams == 0 then
    w.done = true
    if w.added > 0 then Log("Chronicle / story wins revealed", w.added, "team(s) / player(s)") end
    return w.added > 0 or w.reread == true
  end
  local out = {}
  for _, t in ipairs(teams) do
    local chronicle, story = VRFW.team_beaten.wins(t)
    -- %.0f: the game's own Lua formats %d through 32 bits, and a team id may pass 2^31
    out[#out + 1] = string.format("%.0f:%d:%d", VRFW.ids.unsigned(t), chronicle and 1 or 0, story and 1 or 0)
  end
  w.added = w.added + (tonumber((VRFW.host.command(CMD.WINS, table.concat(out, ",")))) or 0)
  return false
end

-- The script's team index is built (the menu feed's delivery): a walk that waited for it goes on.
local function OnTeamIndex()
  if S.wins ~= nil then S.wins.waiting = false end
end

-- «Equipo»: page S.page of the selected series' teams as rows (crest and name, one team a row, the players' row list);
-- `team_index` = the team's place in the bar's `teams`. The plate is set aside: a team row has no card.
local function TeamRows()
  local bar = Groups()[S.group]
  local teams, list = S.data.groups[KIND_TEAM] or {}, bar ~= nil and bar.teams or {}
  S.total, S.owned = #list, 0
  S.pages = math.max(1, math.ceil(#list / PER_PAGE))
  S.page = math.max(1, math.min(S.pages, S.page))
  local first = (S.page - 1) * PER_PAGE
  for k = 1, math.min(PER_PAGE, #list - first) do
    local g = teams[list[first + k]] or {}
    S.rows[k] = { team_index = first + k, base = 0, param = 0, name = tostring(g[6] or g[1] or ""),
      crest = tonumber(g[5]) or 0, owned = false, hidden = false, lock = false, buyable = false, teams = {} }
  end
  S.sel = math.max(1, math.min(#S.rows, S.sel))
  S.dirty = true
  SetLine()
  if S.plate == nil or S.plate.state ~= "hidden" then PlateHide() end
end

local function LoadPage()
  S.rows, S.ahead, S.faces_dirty = {}, {}, true
  if TeamsView() then return TeamRows() end
  local t = VRFW.host.command(CMD.PAGE, S.kind, PageGroup(), S.page, PER_PAGE)
  if type(t) ~= "table" then
    Log("page data refused:", tostring(t))
    S.pages, S.total, S.owned = 1, 0, 0
    return
  end
  S.page, S.pages, S.total, S.owned = t.page or 1, t.pages or 1, t.total or 0, t.owned or 0
  for k, e in ipairs(type(t.rows) == "table" and t.rows or {}) do
    S.rows[k] = { base = tonumber(e[1]) or 0, param = tonumber(e[2]) or 0, name = tostring(e[3] or ""),
      team = tostring(e[4] or ""), game = tostring(e[5] or ""), owned = e[6] == true, level = tonumber(e[7]) or 1,
      rarity = tonumber(e[8]) or 0, dress_team = tonumber(e[9]) or 0, teams = {}, hidden = e[11] == true,
      buyable = e[12] ~= false, owner = tonumber(e[13]) or 0, staff = e[14] ~= "" and e[14] or nil,
      crest = tonumber(e[15]) or 0 }
    for _, tag in ipairs(type(e[10]) == "table" and e[10] or {}) do
      S.rows[k].teams[#S.rows[k].teams + 1] = { tonumber(tag[1]) or 0, tostring(tag[2] or "") }
    end
    S.rows[k].lock = S.rows[k].hidden
    S.rows[k].extra = S.rows[k].lock and LockExtra() or nil
  end
  for k, e in ipairs(type(t.ahead) == "table" and t.ahead or {}) do
    S.ahead[k] = { base = tonumber(e[1]) or 0, param = tonumber(e[2]) or 0, dress_team = 0,
      staff = e[3] ~= "" and e[3] or nil }
  end
  S.sel = math.max(1, math.min(#S.rows, S.sel))
  S.dirty = true
  LoadRowExtras()
  SetLine()
  PlateShow()
end

local FilterApply

local function Load()
  VRFW.team_beaten.reset()
  local lang = VRFW.host.command(C.LANG)
  local t = VRFW.host.command(CMD.OPEN, lang or 1, Tx("NameGroups"), Tx("OtherGroup"), Tx("Specials"),
    Tx("OtherTeams"))
  S.ok = type(t) == "table" and type(t.groups) == "table"
  S.data = S.ok and t or nil
  if not S.ok then
    Log("no album data", tostring(t))
    return
  end
  -- the album action A runs (none: no action row is on, e.g. BasicQOL.album_recruit off, or online / a mode's slot)
  local action = VRFW.album.action("Run", "function")
  Log("page opened:", t.total, "player(s),", t.owned, "in the club, action", action ~= nil and tostring(action.id) or "none")
  VRFW.discord.status("activity", "album", t.owned or 0, t.total or 0)
  if S.filter_spec ~= nil then FilterApply() end
  BuildTeamBar()
end

local BLUE_STYLE = "tab"

local function DrawTypes()
  local y, h = P.type_y, P.type_h
  if S.search == nil then
    Text(Tx("KeysType"):match("^(<[^>]+>)") or "", P.x, y, "head")
    Zone(P.x, y - h / 2, P.key_w, h, "type_key", 1)
  end
  local x0, x1 = P.x + P.key_w + 6, P.x + P.width
  local names = { Tx("TypeName"), Tx("TypeSeries"), Tx("TypeTeam") }
  local w = (x1 - x0 - 4) / #names
  for k, s in ipairs(names) do
    local x = x0 + (k - 1) * (w + 4)
    Plate(L.PLATE, "off", x, y - h / 2, w, h)
    if k == S.kind then Plate(L.ICON, "focus", x, y - h / 2, w, h) end
    TextC(s, x + w / 2, y + 1, BLUE_STYLE, 28)
    Zone(x, y - h / 2, w, h, "type", k)
  end
end

-- a team crest (emblem id) on crest layer `layer` (basicqol_alb_crest, or the window's basicqol_alb_fw_crest), px
-- square centred at (cx, cy), from the crest's own large texture (VRFW.screen_kit crest)
local function CrestOn(layer, id, cx, cy, px)
  Kit.crest(layer, id, cx - px / 2, cy - px / 2, px, px)
end

-- a team crest on the page centred at (cx, cy)
local function Crest(id, cx, cy, px)
  CrestOn(L.CREST, id, cx, cy, px)
end

local function DrawStripBar(gl, y, h)
  local R, F = RETAIL.strip, RETAIL.focus
  local x0, w = P.x + P.key_w, P.width - 2 * P.key_w
  local sx, sy = w / R.w, h / R.h
  local by, bh = y + R.band_t * sy, (R.band_b - R.band_t) * sy
  local segs = {}
  if S.search ~= nil then
    segs[1] = { k = S.group, left = true, label = VRFW.text_fold.fill_template(Tx("SearchBand"), S.search.text, S.total) }
  else
    -- «Juego» and «Equipo» show the series tabs with their icons
    local series = S.kind == KIND_GAME or S.kind == KIND_TEAM
    local page = BarPage(gl, S.group)
    for k, g in ipairs(gl) do
      if BarPage(gl, k) == page then
        local icon = series and type(g[7]) == "string" and g[7] ~= "" and g[7] or nil
        local icon_off = icon and type(g[9]) == "string" and g[9] ~= "" and g[9] or nil
        segs[#segs + 1] = { k = k, ty = series and tonumber(g[4]) or nil, icon = icon,
                            icon_off = icon_off, label = tostring(g[1] or "") }
      end
    end
  end
  local aspect = R.label_aspect
  for _, sg in ipairs(segs) do
    if sg.icon then aspect = R.tab_aspect break end
  end
  -- the first variant whose blue part holds every tab at its natural width, else the widest
  local variant = R.variants[#R.variants]
  for _, v in ipairs(R.variants) do
    if (v.right - v.left) * sx >= #segs * aspect * bh then variant = v break end
  end
  Quad(L.PLATE, R.tex, variant.sprite, x0, y, w, h)
  -- a bar of several pages: a click on an end cap turns the page, wrapping (no key glyphs on the caps, owner
  -- 2026-12-06; L1 / R1 past a page's last tab reach the next page)
  if S.search == nil and BarLast(gl) > 1 then
    local cap = variant.left * sx
    Zone(x0, y, cap, h, "bar_page", -1)
    Zone(x0 + w - cap, y, cap, h, "bar_page", 1)
  end
  local mid = ((R.band_t + R.band_b) / 2 - R.band_t) * R.slant
  local il, ir = x0 + (variant.left - mid) * sx, x0 + (variant.right - mid) * sx
  -- a tab keeps its natural width (aspect x band height), never stretched
  local tw = (ir - il) / math.max(1, #segs)
  if S.search == nil then tw = math.min(tw, aspect * bh) end
  -- the tabs centred in the blue part
  local first = il + ((ir - il) - #segs * tw) / 2
  for n, sg in ipairs(segs) do
    local x = first + (n - 1) * tw
    Zone(x, y, tw, h, "group", sg.k)
    local on = sg.k == S.group
    if on and not sg.left then
      -- the block's visible parallelogram spans exactly this segment at mid height
      local qw = tw * F.w / (F.mid_r - F.mid_l)
      Quad(L.ICON, F.tex, F.sprite, x - F.mid_l * qw / F.w, by, qw, bh)
    end
    local drawn = false
    -- the group's own tab icon (its unfocused twin, else the "_off" sprite): a mod's series' declaration, a game
    -- series' framework list (album script, VRFW.character.game_series)
    local picture
    if sg.icon then
      picture = on and sg.icon or (sg.icon_off or sg.icon .. "_off")
    end
    if picture then
      local atlas, sprite = TabPicture(picture)
      local iw = math.min(tw, bh * RETAIL.tabs.w / RETAIL.tabs.h)
      drawn = Quad(L.ICON, atlas, sprite, x + (tw - iw) / 2, by, iw, bh, on and 1 or 0) ~= nil
    end
    if not drawn then
      -- the label centred on its segment
      local sc = 0.9
      if sg.left then
        local t = Fit(sg.label, tw - 12, 26)
        Text(t, x + (tw - Page.text_width(t, 26)) / 2, by + bh / 2 + 1, "section")
      else
        Page.text(Kit, L.TEXT, STYLE.bar, Fit(sg.label, tw - 12, 28 * sc), x + tw / 2, by + bh / 2 + 1, sc, 0.5)
      end
    end
  end
end

local function DrawGroups()
  local gl = Groups()
  local y, h = P.tabs_y, P.tab_h
  local mid = y + h / 2
  if S.search == nil then
    Text(Tx("KeysGroup"):match("^(<[^>]+>)") or "", P.x, mid, "head")
    TextR(Tx("KeysGroup"):match("(<[^>]+>)$") or "", P.x + P.width, mid, "head", 26)
    Zone(P.x, y, P.key_w, h, "group_key", -1)
    Zone(P.x + P.width - P.key_w, y, P.key_w, h, "group_key", 1)
  end
  DrawStripBar(gl, y, h)
end

-- a band of the page's atlas (cap, stretched middle, cap)
local BAND_CAP = 40
local function Band(x, y, w, h)
  Quad(L.PLATE, ART, SPRITE .. "section_l", x, y, BAND_CAP, h)
  Quad(L.PLATE, ART, SPRITE .. "section_m", x + BAND_CAP, y, w - 2 * BAND_CAP, h)
  Quad(L.PLATE, ART, SPRITE .. "section_r", x + w - BAND_CAP, y, BAND_CAP, h)
end

-- the top-left corner and width of row k
local function RowAt(k)
  local col, row = math.floor((k - 1) / P.rows), (k - 1) % P.rows
  return P.x + 14 + col * (P.col_w + P.col_gap), P.top + row * (P.row_h + P.row_gap), P.col_w - 14
end

--- Advanced: Where the players' grid stands on screen: left, top, width, height of its rows (px of the 1920x1080 screen,
--- y down), from its first row to its last. A guide stop's `find` (docs/framework/guide.md): BasicQOL.album.grid_place,
--- set in OnInit, as this chunk runs before the mod's table exists.
local function GridPlace()
  local left, top = RowAt(1)
  local last_x, last_y, last_w = RowAt(PER_PAGE)
  return left, top, last_x + last_w - left, last_y + P.row_h - top
end

-- the centre of row k's mini-face
local function FaceAt(k)
  local rx, ry = RowAt(k)
  local fx = rx + ROW.right + OWNED_BAR.w - 2 * OWNED_BAR.pad + P.bar_gap
  return fx + P.face / 2, ry + P.row_h / 2 - FACE_LIFT
end

-- The pool's faces for the rows read last (S.rows) and the next and previous pages (S.ahead): a face already loaded keeps its
-- instance; a new one takes an empty instance, else one whose face neither page shows. Run once per page read and
-- after an instance's setup, never per frame.
local function PlaceFaces()
  S.faces_dirty = false
  local F = S.faces
  local n = math.min(Kit.caps[L.FACE] or 0, FACE_POOL)
  if n == 0 or VRFW.face_icon == nil then return end
  local taken, wanted, of_row = {}, {}, {}
  for _, r in ipairs(S.rows) do
    if r.base ~= 0 then wanted[FaceSig(r)] = true end
  end
  for _, r in ipairs(S.ahead) do wanted[FaceSig(r)] = true end
  local function Free()
    local spare
    for i = 0, n - 1 do
      if not taken[i] then
        if F.of[i] == nil then return i end
        if spare == nil and not wanted[F.of[i]] then spare = i end
      end
    end
    return spare
  end
  local function Kept(r)
    local i = F.at[FaceSig(r)]
    if i ~= nil and i < n and not taken[i] then return i end
    return nil
  end
  for k, r in ipairs(S.rows) do
    if r.base ~= 0 then
      of_row[k] = Kept(r)
      if of_row[k] ~= nil then taken[of_row[k]] = true end
    end
  end
  for k, r in ipairs(S.rows) do
    if r.base ~= 0 and of_row[k] == nil then
      of_row[k] = Free()
      if of_row[k] ~= nil then taken[of_row[k]] = true end
    end
  end
  for k, r in ipairs(S.rows) do
    if of_row[k] ~= nil then
      local cx, cy = FaceAt(k)
      FacePut(of_row[k], r, cx, cy)
    end
  end
  -- the next page's faces: one loaded already moves off the screen, a new one loads there (a face both pages show stays
  -- on its row)
  for _, r in ipairs(S.ahead) do
    local i = Kept(r)
    if i ~= nil then
      FacePark(i)
    elseif F.at[FaceSig(r)] == nil then
      i = Free()
      if i ~= nil then FacePut(i, r, FACE_OFF, 0) end
    end
    if i ~= nil then taken[i] = true end
  end
  for i = 0, n - 1 do
    if not taken[i] then FacePark(i) end
  end
end

local function DrawSelection()
  if S.rows[S.sel] == nil then return end
  local rx, ry, rw = RowAt(S.sel)
  RowPlate(L.ICON, "focus", rx, ry, rw)
  Cursor(rx + 6, ry + P.row_h / 2, 38)
end

-- the zone under the pointer lit, last so that it renumbers nothing
local function DrawHover()
  local z = S.hover ~= nil and S.zones[S.hover] or nil
  if z == nil then return end
  if (z.kind == "type" and z.v == S.kind) or (z.kind == "group" and z.v == S.group) then return end
  Kit.quad(L.ICON, RETAIL.list.tex, RETAIL.list.focus, z.x, z.y, z.w, z.h, { alpha = HOVER_ALPHA })
end

-- the pointer zone of footer entry `entry`: {x, y, w, act}, or nil while the frame has not placed its button yet
local function GuideZone(entry, text, v)
  local x, y = M(VRFW.commands.GET_MESH_GLOBAL_POSITION, GUIDE.BUTTON, entry, GUIDE.GLYPH, FRAME.MENU)
  if type(x) ~= "number" or type(y) ~= "number" or (x == 0 and y == 0) then return nil end
  return { x, -y, GUIDE.GLYPH_W + GUIDE.GAP + Page.text_width(GameTx(text), GUIDE.TEXT_PX), v }
end

-- The footer's pointer zones, read from the frame once a footer (its entries) and kept for every redraw after
local function GuideZones()
  local entries = Page.album_guide(S.multi)
  local key = {}
  for _, e in ipairs(entries) do key[#key + 1] = tostring(e.text) .. ":" .. tostring(e.act) end
  key = table.concat(key, ",")
  local kept = S.guide_zones
  if kept == nil or kept.key ~= key then
    kept = { key = key, zones = {}, done = true }
    for i, e in ipairs(entries) do
      local z = GuideZone(i - 1, e.text, e.act)
      if z == nil then kept.done = false else kept.zones[#kept.zones + 1] = z end
    end
    if kept.done then S.guide_zones = kept end   -- a button not placed yet: read again at the next redraw
  end
  for _, z in ipairs(kept.zones) do Zone(z[1], z[2], z[3], GUIDE.GLYPH_W, "guide", z[4]) end
end

local function DrawRow(r, k)
  local rx, ry, rw = RowAt(k)
  RowPlate(L.PLATE, "row", rx, ry, rw)
  Zone(rx, ry, rw, P.row_h, "row", k)
  local cy = ry + P.row_h / 2
  local marked = S.multi and S.marks[r.param] ~= nil
  local team = r.team_index ~= nil
  if not team then          -- a team row has no owned stripe: a team is never owned
    local bar = marked and OWNED_BAR.marked or (r.owned and OWNED_BAR.owned or OWNED_BAR.missing)
    Quad(L.ICON, ART, SPRITE .. bar, rx + ROW.right - OWNED_BAR.pad, ry + ROW.edge_inset - OWNED_BAR.pad, OWNED_BAR.w,
      OWNED_BAR.h)
  end
  if marked then
    local tx, T = rx + ROW.right, MARK_TICK
    Quad(L.ICON, T.tex, T.base, tx + T.dx, cy - T.size / 2, T.size, T.size, 1)
    Quad(L.ICON, T.tex, T.check, tx + T.dx + T.check_dx, cy - T.size / 2, T.check_w, T.size, 2)
  end
  local fx = rx + ROW.right + OWNED_BAR.w - 2 * OWNED_BAR.pad + P.bar_gap
  -- a row with a card has its mini-face from the pool (PlaceFaces); a locked one shows his crest or the padlock
  -- a team row shows its team's crest in the face place, sized by [config.album.team_rows]
  local locked_face = r.base == 0 and r.hidden
  if team then
    if r.crest ~= 0 and S.team_crest ~= nil then Crest(r.crest, fx + P.face / 2, cy, S.team_crest) end
  elseif locked_face and r.crest ~= 0 then
    Crest(r.crest, fx + P.face / 2, cy, P.row_crest)
  elseif locked_face then
    Quad(L.ICON, LOCK.atlas, LOCK.sprite, fx + (P.face - P.extra_icon) / 2, cy - P.extra_icon / 2, P.extra_icon, P.extra_icon)
  end
  local nx = fx + P.face + 10
  local name, name_right, scale, size = r.name ~= "" and r.name or "-", rx + rw - 40, P.name_scale, 26
  local extra = r.extra
  if extra ~= nil then
    -- the count badge on the card's right edge, above the focus frame: its width follows the count
    local B = BADGE
    local room = B.max_w - 2 * B.pad - B.gap - B.icon
    local tscale = B.scale
    local width = VRFW.text_fold.units(extra.text) * P.extra_unit * tscale / P.extra_scale
    if width > room then tscale, width = tscale * room / width, room end
    local bw = math.max(B.min_w, width + B.gap + B.icon + 2 * B.pad)
    local mid = rx + rw - B.edge_in
    local qw = bw + B.extra
    local bx = mid - qw / 2
    Quad(L.ICON, ART, SPRITE .. "album_badge_l", bx, cy - B.h / 2, B.cap, B.h, 1)
    Quad(L.ICON, ART, SPRITE .. "album_badge_m", bx + B.cap, cy - B.h / 2, qw - 2 * B.cap, B.h, 1)
    Quad(L.ICON, ART, SPRITE .. "album_badge_r", bx + qw - B.cap, cy - B.h / 2, B.cap, B.h, 1)
    local gx = mid - (width + B.gap + B.icon) / 2
    Text(extra.text, gx, cy + 1, "name", tscale)
    Quad(L.ICON, extra.atlas, extra.sprite, gx + width + B.gap, cy - B.icon / 2, B.icon, B.icon, 2)
    name_right = mid - bw / 2 - B.pad                     -- the name runs to the badge
    local fit = (name_right - nx) / (VRFW.text_fold.units(name) * P.name_unit)
    scale = P.name_scale * math.max(P.name_min, math.min(1, fit))
    size = 0.99 * P.name_unit / Page.GLYPH_SHARE * scale / P.name_scale
  end
  -- the fitted name is kept on the row: a focus move redraws the page without folding every name again
  local room = name_right - nx
  if r.fit_room ~= room or r.fit_size ~= size then
    r.fit_room, r.fit_size, r.fit_text = room, size, Fit(name, room, size)
  end
  Text(r.fit_text, nx, cy + 1, "name", scale)
end

-- The game's own filter window (chara_filter_menu, the bank's art) chooses the album's filter
-- (VRFW.chara_filter_window, docs/framework/chara-filter-tab.md); the album tests its rows itself
FILTER = {
  WINDOW = "#/menu/10_win/win07/win07_01/<LG>/win07_01.g4tx",
  OPEN_BUTTON = "#/menu/20_cmn/cmn06/cmn06_04/cmn06_04.g4tx",
  TEXT = { KEY_ACCEPT = 2088669554, ACTIVE = 3763611344 },
  MENU = "basicqol_album_menu",          -- this screen's menu object: the window sends its filter here
  OWNER = "BasicQOL.album.filter",
  -- the window's tabs the album leaves out: the team tab (tab icon type 0; owner 2026-12-09 «Quita el filtro de equipo
  -- en álbum»: the album's own bar already pages by team)
  HIDE_TABS = { 0 },
}

local function WindowText(s, x, y, style)
  return Page.text(Kit, L.FILTER_TEXT, STYLE[style] or STYLE.section, s, x, y)
end

local function WindowTextCentred(s, cx, y, style, px)
  return WindowText(s, cx - Page.text_width(s, px) / 2, y, style)
end

-- the album's lists and tabs under the filter in force
FilterApply = function()
  local t = VRFW.host.command(CMD.FILTER_SET, S.filter_spec or "")
  if type(t) == "table" and type(t.groups) == "table" then
    S.data.groups = t.groups
    BuildTeamBar()
  else
    Log("filter not applied", tostring(t))
  end
end

-- opens the game's filter window over the page with the last filter chosen
local function FilterOpen()
  if S.task ~= nil or not S.ok or S.search ~= nil or S.filter_up then
    Snd(SY_ERROR)
    return
  end
  local ok, why = VRFW.chara_filter_window.open({ menu = VRFW.crc32(FILTER.MENU), count = CMD.FILTER_COUNT,
    params = S.filter_params, owner = FILTER.OWNER, hide_tabs = FILTER.HIDE_TABS })
  if not ok then
    Log("filter window not opened", tostring(why))
    Snd(SY_ERROR)
    return
  end
  S.filter_up = true
  -- set aside, not dropped: the next selection opens the plate again (PlateShow)
  PlateHide()
  S.hover = nil
end

local function FilterReopenPlate()
  local r = S.rows[S.sel]
  if r ~= nil then PlateOpen(r) end
  S.dirty = true
end

-- The keys that close the filter window (Back, the right click) are the page's Back too: one still held when the
-- window closes is no Back for the page (install152: the right click that closed the window closed the album).
local BACK_KEYS = { "CMD_BACK", "CMD_MOUSE_RIGHT_CLICK" }
local function BackHeld()
  for _, key in ipairs(BACK_KEYS) do
    if VRFW.input_news.down(VRFW.crc32(key)) then return true end
  end
  return false
end

-- S.back_latch: "held" from the filter window's close while a Back key is down, "free" for one Step after it is
-- up (its Back may come in that frame, before or after the Step), then nil
local function BackLatchStep()
  if S.back_latch == "free" then
    S.back_latch = nil
  elseif S.back_latch == "held" and not BackHeld() then
    S.back_latch = "free"
  end
end

-- the window closed: its filter (nil when the player backed out) goes on the album's lists
local function FilterClosed(params)
  S.filter_up = false
  S.back_latch = BackHeld() and "held" or "free"
  if params ~= nil then
    S.filter_params = params
    -- a filter every revealed player passes is no filter (the button shows no «filter on»)
    local spec = VRFW.chara_filter_window.spec(params)
    local every = VRFW.host.command(CMD.FILTER_COUNT, "")
    S.filter_spec = VRFW.host.command(CMD.FILTER_COUNT, spec) ~= every and spec or nil
    FilterApply()
    S.group, S.page, S.sel, S.team = 1, 1, 1, nil
    LoadPage()
  end
  FilterReopenPlate()
end


local function DrawFilterButton()
  local x, y = P.x + P.width - 120, P.page_y - 22
  Quad(L.PLATE, FILTER.OPEN_BUTTON, "sort_base03", x, y, 120, 44)
  Quad(L.ICON, FILTER.OPEN_BUTTON, "icon_sort01", x + 18, y + 6, 48, 32)
  if not S.multi then Text(GameTx(FILTER.TEXT.KEY_ACCEPT), x + 68, y + 22, "head") end   -- Start recruits meanwhile
  Zone(x, y, 120, 44, "filter_open", 1)
  if S.filter_spec ~= nil then
    local state = GameTx(FILTER.TEXT.ACTIVE):gsub("^<[^>]+>", "")
    local plain = state:gsub("%[[^%]]*%]", "")
    Text(state, x - 14 - Page.text_width(plain, 26), P.page_y, "head")
  end
end

-- The «where to get him» window of a locked row (owner 2026-11-30): the filter window's plate sized to its lines, the
-- row's crest and the player's name on top, one line per place (kind, then where), «and N more» past the
-- [config.album] source_lines, «Not available yet» when nothing is known. Asked once on the press, never per frame.
local SOURCE_WIN = { x = 460, w = 1000, mid_y = 540, head_h = 120, line_h = 56, foot_h = 84, pad_x = 60, place_x = 330,
  crest = 56, text_px = 28 }

-- two parts of a place («<series> · <team>»), either may be empty
local function SourcePlace(a, b)
  if a == "" then return b end
  if b == "" then return a end
  return VRFW.text_fold.fill_template(Tx("SourcePlace"), a, b)
end

-- the title of Taisen Route `key` in the game's language ("" when the route is unknown)
local function ChainTitle(key)
  local i = tonumber((VRFW.host.command(SOURCES.CHAIN_FIND, key)))
  if i == nil or i < 0 then return "" end
  local title = select(5, VRFW.host.command(SOURCES.CHAIN_GET, i))
  return type(title) == "string" and title or ""
end

-- the name of gacha pool `i` ("" when it declares no title)
local function GachaTitle(i)
  local title = tonumber((select(5, VRFW.host.command(SOURCES.GACHA_TEXTS, i)))) or 0
  return title ~= 0 and GameTx(title) or ""
end

-- the places of locked row data `t` (CMND_BASICQOL_ALBUM_SOURCES), each once: per team its Chronicle matches, its
-- Taisen Routes and its story match, then the gacha pools of his character; { { kind, place } }
local function SourceLines(t)
  local lines, seen = {}, {}
  local function add(kind, place)
    local key = kind .. "\0" .. place
    if seen[key] then return end
    seen[key] = true
    lines[#lines + 1] = { kind = Tx(kind), place = place }
  end
  for _, team in ipairs(type(t.teams) == "table" and t.teams or {}) do
    local id, name, series = tonumber(team[1]) or 0, tostring(team[2] or ""), tostring(team[3] or "")
    local rival, _, _, pieces, story, chains = VRFW.host.command(SOURCES.BEATEN, id)
    if rival == true then
      if type(pieces) == "string" and pieces ~= "" then add("SourceChronicle", SourcePlace(series, name)) end
      for key in string.gmatch(type(chains) == "string" and chains or "", "[^,]+") do add("SourceChain", ChainTitle(key)) end
      if type(story) == "string" and story ~= "" then add("SourceStory", name) end
    end
  end
  for _, i in ipairs({ VRFW.host.command(SOURCES.GACHA_OF, tonumber(t.base) or 0) }) do
    if type(i) == "number" and i > 0 then add("SourceGacha", GachaTitle(i)) end
  end
  return lines
end

local function SourcesOpen()
  local t = VRFW.host.command(CMD.SOURCES, S.kind, PageGroup(), S.page, PER_PAGE, S.sel)
  if type(t) ~= "table" then
    Log("sources refused", tostring(t))
    Snd(SY_ERROR)
    return
  end
  local ok, lines = pcall(SourceLines, t)
  if not ok then
    Log("sources error", tostring(lines))
    lines = {}
  end
  local shown = {}
  for k = 1, math.min(#lines, math.max(1, tonumber(t.lines) or 1)) do shown[k] = lines[k] end
  S.sources = { name = tostring(t.name or ""), crest = tonumber(t.crest) or 0, lines = shown, more = #lines - #shown }
  S.hover = nil
  Snd(FILTER.SOUND_OK)
  S.dirty = true
end

local function SourcesClose()
  S.sources = nil
  Snd(SY_BACK)
  S.dirty = true
end

local function DrawSources()
  local W, G = S.sources, SOURCE_WIN
  local rows = math.max(1, #W.lines + (W.more > 0 and 1 or 0))
  local h = G.head_h + rows * G.line_h + G.foot_h
  local y0 = G.mid_y - h / 2
  Quad(L.FILTER_PLATE, FILTER.WINDOW, "win_filter_base01", G.x, y0, G.w, h)
  local tx = G.x + G.pad_x
  if W.crest ~= 0 then
    CrestOn(L.FW_CREST, W.crest, tx + G.crest / 2, y0 + G.head_h / 2, G.crest)
    tx = tx + G.crest + 16
  end
  WindowText(Fit(VRFW.text_fold.fill_template(Tx("SourcesTitle"), W.name), G.x + G.w - G.pad_x - tx, G.text_px), tx, y0 + G.head_h / 2, "section")
  local room = G.w - G.place_x - G.pad_x
  for k, line in ipairs(W.lines) do
    local y = y0 + G.head_h + (k - 0.5) * G.line_h
    WindowText(line.kind, G.x + G.pad_x, y, "section")
    if line.place ~= "" then WindowText(Fit(line.place, room, G.text_px), G.x + G.place_x, y, "section") end
  end
  local last_y = y0 + G.head_h + (rows - 0.5) * G.line_h
  if #W.lines == 0 then
    WindowTextCentred(Tx("SourcesNone"), G.x + G.w / 2, last_y, "section", G.text_px)
  elseif W.more > 0 then
    WindowText(VRFW.text_fold.fill_template(Tx("SourcesMore"), W.more), G.x + G.place_x, last_y, "section")
  end
  local close = Tx("SourcesClose")
  WindowText(close, G.x + G.w - G.pad_x - Page.text_width(close, G.text_px), y0 + h - G.foot_h / 2, "section")
end

-- the opened team of «Equipo» under its list: its crest and name, left of the page counter
local function DrawTeamTitle()
  if S.kind ~= KIND_TEAM or S.team == nil or S.search ~= nil then return end
  local g = (S.data.groups[KIND_TEAM] or {})[S.team]
  if g == nil then return end
  local emblem, x = tonumber(g[5]) or 0, P.x + 14
  if emblem ~= 0 then
    Crest(emblem, x + P.crest / 2, P.page_y, P.crest)
    x = x + P.crest + 10
  end
  Text(Fit(tostring(g[6] or g[1] or ""), P.width / 2 - 120 - (x - P.x), 26), x, P.page_y, "head")
end

local function Draw()
  BeginFrame()
  if S.ready and S.ok then
    DrawSelection()
    DrawTypes()
    DrawGroups()
    if #S.rows == 0 then
      Text(Tx(S.filter_spec ~= nil and "FilterEmpty" or "Empty"), P.x + 40, P.top + P.row_h / 2, "head")
    end
    for k, r in ipairs(S.rows) do DrawRow(r, k) end
    DrawTeamTitle()
    -- the page counter between its two key glyphs
    local keys, cx = Tx("KeysPage"), P.x + P.width / 2
    local count = VRFW.text_fold.fill_template(Tx("Page"), S.page, S.pages)
    TextC(count, cx, P.page_y, "head", 26)
    local half = Page.text_width(count, 26) / 2 + 14
    local left, right = keys:match("^(<[^>]+>)"), keys:match("(<[^>]+>)$")
    local lw, rw = Page.text_width(left or "", 26), Page.text_width(right or "", 26)
    Text(left, cx - half - lw, P.page_y, "head")
    Text(right, cx + half, P.page_y, "head")
    Zone(cx - half - lw - 10, P.page_y - 22, lw + 20, 44, "page", -1)
    Zone(cx + half - 10, P.page_y - 22, rw + 20, 44, "page", 1)
    local r = S.rows[S.sel]
    if r ~= nil and r.team_index == nil and not r.owned and S.first_page ~= false then
      local s = r.lock and LockText() or Tx("NotOwned")
      local w = Page.text_width(s, 28) + 2 * BAND_CAP + 20
      Band(P.badge_x - w, P.badge_y, w, P.badge_h)
      TextC(s, P.badge_x - w / 2, P.badge_y + P.badge_h / 2 + 1, "section", 28)
    end
    GuideZones()
    DrawHover()
    if S.search == nil then DrawFilterButton() end
    if S.sources ~= nil then DrawSources() end
  elseif S.ready then
    Text(Tx("Unavailable"), P.x + 40, P.top, "head")
  end
  EndFrame()
end

local TurnPage

-- A key move past the page's last cell (d > 0) or before its first (d < 0) goes on in reading order, wrapping like
-- the page keys: Down to the next page's first cell, Up to the previous page's last cell (LoadPage clamps the cell to
-- the page read, so a short last page gives its last cell). One page: the error sound, as the page keys.
local function MoveAcrossPage(d)
  if S.pages > 1 then S.sel = d > 0 and 1 or PER_PAGE end
  TurnPage(d)
end

-- by_pointer: the move came from the mouse (hover or wheel)
local function Move(d, by_pointer)
  local n = #S.rows
  if n == 0 then return end
  local to = S.sel + d
  if not by_pointer and (to < 1 or to > n) then return MoveAcrossPage(d) end
  local s = math.max(1, math.min(n, to))
  if s == S.sel then return end
  S.sel = s
  Snd(SY_MOVE)
  S.dirty = true
  SetLine()
  PlateShow(by_pointer)
end

function TurnPage(d)
  if S.pages <= 1 then
    Snd(SY_ERROR)
    return
  end
  S.page = (S.page - 1 + d) % S.pages + 1
  Snd(SY_PAGE)
  LoadPage()
end

local function Group(d)
  local n = #Groups()
  if n <= 1 or S.search ~= nil then
    Snd(SY_ERROR)
    return
  end
  S.group = (S.group - 1 + d) % n + 1
  S.page, S.sel, S.team = 1, 1, nil
  Snd(SY_PAGE)
  LoadPage()
end

local function Kind(d)
  if S.search ~= nil then
    Snd(SY_ERROR)
    return
  end
  local n = S.data and #S.data.groups or 0
  if n <= 1 then return end
  S.kind = (S.kind - 1 + d) % n + 1
  S.group, S.page, S.sel, S.team = 1, 1, 1, nil
  Snd(SY_PAGE)
  LoadPage()
end

local function Side(d)
  local n = #S.rows
  local col, row = math.floor((S.sel - 1) / P.rows), (S.sel - 1) % P.rows
  local c = col + d
  if n > 0 and c >= 0 and c < P.cols then
    local k = c * P.rows + row + 1
    if k > n and n > c * P.rows then k = n end
    if k <= n then
      S.sel = k
      Snd(SY_MOVE)
      S.dirty = true
      SetLine()
      PlateShow()
      return
    end
  end
  if S.pages <= 1 then
    Snd(SY_ERROR)
    return
  end
  S.sel = (d > 0 and 0 or P.cols - 1) * P.rows + row + 1
  TurnPage(d)
end

local function Select(k, by_pointer)
  if k == S.sel or S.rows[k] == nil then return end
  Move(k - S.sel, by_pointer)
end

-- the team of row `index` (its place in the bar's teams) opened: its players, page 1; Back returns to the team list
local function OpenTeam(index)
  local bar = Groups()[S.group]
  if bar == nil or bar.teams[index] == nil then return end
  S.team_sel[GroupKey(bar)] = GroupKey((S.data.groups[KIND_TEAM] or {})[bar.teams[index]])
  S.team, S.page, S.sel = bar.teams[index], 1, 1
  Snd(SY_PAGE)
  LoadPage()
end

-- the opened team's list back to its series' team list, on the team's row
local function CloseTeam()
  local bar, teams = Groups()[S.group], S.data.groups[KIND_TEAM] or {}
  local key, index = bar ~= nil and S.team_sel[GroupKey(bar)] or nil, 1
  for k, t in ipairs(bar ~= nil and bar.teams or {}) do
    if GroupKey(teams[t]) == key then index = k break end
  end
  S.team, S.page, S.sel = nil, math.floor((index - 1) / PER_PAGE) + 1, (index - 1) % PER_PAGE + 1
  Snd(SY_BACK)
  LoadPage()
end

local function SetKind(k)
  if k ~= S.kind then Kind(k - S.kind) end
end

local function SetGroup(k)
  if k ~= S.group then Group(k - S.group) end
end

-- the bar's next (d > 0) or previous page, wrapping; its first tab becomes the group
local function BarTurn(d)
  local gl = Groups()
  local last = BarLast(gl)
  if last <= 1 or S.search ~= nil then
    Snd(SY_ERROR)
    return
  end
  local want = (BarPage(gl, S.group) - 1 + d) % last + 1
  for k = 1, #gl do
    if BarPage(gl, k) == want then return SetGroup(k) end
  end
end

-- L2 / R2: the player plate's pages while it is up, else the bar's pages
local function ShoulderTwo(d)
  if S.plate ~= nil and S.plate.state == "up" then return PlatePage(d) end
  BarTurn(d)
end

local Accept, OpenSearch, MultiToggle, RecruitMarked, OpenSettings

local function PointerStep()
  local ev = S.ptr.poll()
  if ev.changed then
    local h = ev.hot ~= nil and S.zones[ev.hot] or nil
    local lit = (S.sources == nil and h ~= nil and HOVER_LIT[h.kind]) and ev.hot or nil
    if lit ~= S.hover then
      S.hover = lit
      S.dirty = true
    end
  end
  if S.sources ~= nil then
    if ev.click ~= nil then SourcesClose() end   -- a click anywhere closes the window
    return nil
  end
  local z = ev.hot ~= nil and S.zones[ev.hot] or nil
  if z == nil then return nil end
  if z.kind == "filter_open" then
    if ev.click ~= nil then FilterOpen() end
    return nil
  end
  if z.kind == "row" then
    if ev.hover == nil and ev.click == nil then return nil end
    local was = S.sel
    Select(z.v, ev.click == nil)        -- a hover waits for the pointer to rest, a click acts like a key
    if ev.click ~= nil and was == z.v then Accept(true) end
  elseif ev.click ~= nil then
    if z.kind == "type" then SetKind(z.v)
    elseif z.kind == "type_key" then Kind(z.v)
    elseif z.kind == "group" then SetGroup(z.v)
    elseif z.kind == "group_key" then Group(z.v)
    elseif z.kind == "bar_page" then BarTurn(z.v)
    elseif z.kind == "page" then TurnPage(z.v)
    elseif z.kind == "guide" then
      if z.v == "search" then OpenSearch()
      elseif z.v == "multi" then MultiToggle()
      elseif z.v == "recruit_marked" then RecruitMarked()
      elseif z.v == "settings" then OpenSettings()
      else Accept(true) end
    end
  end
  return nil
end

local function Unmark(param)
  if S.marks[param] == nil then return end
  S.marks[param] = nil
  S.marked = S.marked - 1
end

-- the tab and opened team of place `at` ({kind, group, team}) as keys, and back to indexes in the album read again
-- (a tab or team gone: the first tab, no team)
local function PlaceKeys(at)
  local gl = at.kind == KIND_TEAM and (S.team_bar or {}) or (S.data and S.data.groups[at.kind] or {})
  return { group = GroupKey(gl[at.group]), team = at.team and GroupKey((S.data.groups[KIND_TEAM] or {})[at.team]) }
end

local function PlaceIndexes(at, keys)
  local gl = at.kind == KIND_TEAM and (S.team_bar or {}) or (S.data and S.data.groups[at.kind] or {})
  at.group = GroupIndex(gl, keys.group) or 1
  at.team = keys.team and GroupIndex(S.data.groups[KIND_TEAM], keys.team) or nil
  if keys.team ~= nil and at.team == nil then at.page, at.sel = 1, 1 end
end

local ClearSearch

-- the album read again after the club changed: the tab, the opened team and a search are kept by key
local function ReloadClub()
  local places = { S }
  if S.before ~= nil then places[2] = S.before end
  local keys = {}
  for k, at in ipairs(S.ok and places or {}) do keys[k] = PlaceKeys(at) end
  Load()
  if not S.ok then return end
  for k, at in ipairs(places) do
    if keys[k] ~= nil then PlaceIndexes(at, keys[k]) end
  end
  if S.search ~= nil and (tonumber(VRFW.host.command(CMD.SEARCH, S.search.text)) or 0) == 0 then
    return ClearSearch()
  end
  LoadPage()
end

-- What the album shows, as one set: the page, the frame under it (its footer) and the hub's top menu (the common
-- header the frame sets, the top bar); built on use: VRFW.ids comes from a patch file that runs after this chunk loads
local function Veiled()
  return { VRFW.ids.crc32("basicqol_album_menu"), FRAME.MENU, VRFW.name_ids.soccer_top_menu }
end

-- What an album action's full-screen presentation needs around it (VRFW.summon_presentation), run on a black screen:
-- the plate closes (a suspended plate never releases its 3D model) and the album's set is veiled, then the reverse.
local ACTION_PAGE = {
  before_presentation = function()
    if PlateExists() then VRFW.host.command(C.CLOSE_MENU, PLATE.MENU) end
    local wait = Wait("plate_close_seconds")
    while PlateExists() do
      if wait:over() then
        Log("the plate did not close within " .. wait.seconds .. " s before the presentation")
        break
      end
      coroutine.yield()
    end
    S.plate = nil
    Page.album_plate_release()
    Log("veiled for the presentation", VRFW.menu_veil.hide(Veiled()))
  end,
  -- signed = the cards signed from the marks, when there were marks
  after_presentation = function(signed)
    Log("unveiled after the presentation", VRFW.menu_veil.show(Veiled()))
    for _, param in ipairs(type(signed) == "table" and signed or {}) do Unmark(param) end
    local many = VRFW.album.action("RunMany", "function")
    if S.multi and many ~= nil then S.balance = many.Balance() end
    ReloadClub()
    S.reloaded = true
    -- the faces placed for the rows just read while the screen is still black
    local placed, err = pcall(PlaceFaces)
    if not placed then Log("faces error", tostring(err)) end
    local drawn, why = pcall(Draw)
    if not drawn then Log("draw error", tostring(why)) end
    S.dirty = true                 -- once more when the task ends: faces and textures are still arriving
    local r = S.rows[S.sel]
    if r == nil then return end
    PlateOpen(r)
    while S.plate ~= nil and S.plate.state == "opening" do coroutine.yield() end
  end,
}

-- a row whose rarity is not buyable (a reward-only card such as the Momento cards): the album action never signs it
local function NotBuyable(r)
  Snd(SY_ERROR)
  Log("action refused: rarity not buyable", r.param, "rarity", r.rarity)
end

-- only a player the club lacks can be marked, up to what the album action can sign at once
local function ToggleMark(r)
  if S.marks[r.param] ~= nil then
    Unmark(r.param)
    Snd(SY_MOVE)
  else
    local a = VRFW.album.action("RunMany", "function")
    if a == nil or r.owned or r.lock or r.param == 0 or S.marked >= a.MarkLimit() then
      Snd(SY_ERROR)
      return
    end
    if not r.buyable then
      NotBuyable(r)
      return
    end
    if VRFW.album.locked(r.param) ~= nil then
      Snd(SY_ERROR)
      Log("mark refused: cannot be signed yet", r.param)
      return
    end
    S.marked, S.marked_seq = S.marked + 1, S.marked_seq + 1
    S.marks[r.param] = { base = r.base, param = r.param, name = r.name, owned = r.owned, level = r.level, rarity = r.rarity,
      count = r.extra ~= nil and r.extra.count or 0, seq = S.marked_seq }
    Snd(SY_PAGE)
  end
  S.dirty = true
  SetLine()
end

Accept = function(by_pointer)
  if S.task ~= nil then return end
  if not by_pointer and S.ptr.owns() then return end      -- the pointer's click handles it
  local r = S.rows[S.sel]
  if r == nil then return end
  if r.team_index ~= nil then return OpenTeam(r.team_index) end   -- «Equipo»: the team's players
  if S.multi then
    ToggleMark(r)
    return
  end
  if r.lock then
    Log("locked row: where to get him", r.base)
    SourcesOpen()
    return
  end
  local a = VRFW.album.action("Run", "function")
  if a == nil then
    Log("A: no album action on", r.param)
    return
  end
  if not r.owned and not r.buyable then
    NotBuyable(r)
    return
  end
  local row = { base = r.base, param = r.param, name = r.name, owned = r.owned, level = r.level, rarity = r.rarity }
  S.task = coroutine.create(function() return a.Run(row, ACTION_PAGE) end)
  Log("action", tostring(a.id), "param", r.param)
end

local function TaskStep()
  if S.task == nil then return end
  local ok, changed = coroutine.resume(S.task)
  if not ok then
    Log("action error", tostring(changed))
    M(VRFW.commands.SET_INPUT_ENABLE_MENU_OBJECT, VRFW.ids.crc32("basicqol_album_menu"), true)   -- a failed search left the input off
  end
  if ok and coroutine.status(S.task) ~= "dead" then return end
  S.task = nil
  S.ptr.reset()                    -- a button still held from the windows is no click
  S.dirty = true                   -- the reset dropped the pointer zones, and only a drawing builds them
  if ok and changed == true and not S.reloaded then ReloadClub() end
  S.reloaded = nil
end

-- Back to the tab, page and row the search came from.
function ClearSearch()
  local b = S.before
  S.search, S.before = nil, nil
  S.kind, S.group, S.page, S.sel, S.team = b.kind, b.group, b.page, b.sel, b.team
  LoadPage()
end

local function ApplySearch(query, text)
  if query == "" then
    if S.search ~= nil then ClearSearch() end
    return
  end
  if S.search ~= nil and S.search.query == query then return end
  local found = VRFW.host.command(CMD.SEARCH, text)
  found = tonumber(found) or 0
  Log("search", query, "found", found)
  if found == 0 then
    BasicQOL.text_search.refuse()
    return
  end
  S.before = S.before or { kind = S.kind, group = S.group, page = S.page, sel = S.sel, team = S.team }
  S.search = { text = text, query = query }
  S.kind, S.group, S.page, S.sel = KIND_SEARCH, 1, 1, 1
  LoadPage()
end

-- S.task stays set one frame after the input is back, so the key that closed the entry is not seen
local function SearchTask()
  local title = VRFW.ids.crc32("BasicQOL.Album.SearchTitle")
  if not BasicQOL.text_search.run(VRFW.ids.crc32("basicqol_album_menu"), title, S.search and S.search.text or "", ApplySearch) then
    Log("text entry did not open")
  end
  coroutine.yield()
  return false
end

OpenSearch = function()
  if S.task ~= nil or not S.ok then return end
  S.task = coroutine.create(SearchTask)
end

-- the footer lives in the frame's menu; its entries take their places on the next frame, so the pointer zones are redrawn then
local function SetMulti(on)
  S.multi = on
  VRFW.host.command(FRAME.CROSS_CALL, FRAME.MENU, GUIDE.REFRESH_NAME, on)
  S.dirty, S.redraw_at = true, S.frame + 1
  SetLine()
end

-- X: leaves the marks in place, so a filter (Start, outside the mode) can be used between two rounds of marking
MultiToggle = function()
  if S.task ~= nil or not S.ok then return end
  local a = VRFW.album.action("RunMany", "function")
  if a == nil then return end
  S.balance = a.Balance()
  Snd(SY_PAGE)
  SetMulti(not S.multi)
end

-- The game screen whose settings rows the album's quick settings panel lists (rows with screens = ["album"]).
local SETTINGS_SCREEN = "album"

-- R3 / N: the quick settings panel over the album (VRFW.quick_settings). The album's footer (the frame's) is hidden
-- while the panel shows its own. After a change the footer follows the album action (recruiting on / off changes the
-- A entry and the multiple selection) and the album is read again (TaskStep).
local function SettingsTask()
  VRFW.host.command(FRAME.CROSS_CALL, FRAME.MENU, GUIDE.SHOWN_NAME, false)
  local changed = VRFW.quick_settings.show(SETTINGS_SCREEN, VRFW.ids.crc32("basicqol_album_menu"))
  VRFW.host.command(FRAME.CROSS_CALL, FRAME.MENU, GUIDE.SHOWN_NAME, true)
  if changed == nil or #changed == 0 then return false end
  if S.multi and VRFW.album.action("RunMany", "function") == nil then
    S.marks, S.marked = {}, 0
    SetMulti(false)
  else
    VRFW.host.command(FRAME.CROSS_CALL, FRAME.MENU, GUIDE.REFRESH_NAME, S.multi)
    S.redraw_at = S.frame + 1
  end
  Log("settings changed:", table.concat(changed, ", "))
  return true
end

OpenSettings = function()
  if S.task ~= nil or not S.ok then return end
  Snd(SY_PAGE)
  S.task = coroutine.create(SettingsTask)
end

RecruitMarked = function()
  if S.task ~= nil then return end
  local a = VRFW.album.action("RunMany", "function")
  if a == nil or S.marked == 0 then
    Snd(SY_ERROR)
    return
  end
  local rows = {}
  for _, m in pairs(S.marks) do rows[#rows + 1] = m end
  table.sort(rows, function(x, y) return x.seq < y.seq end)
  S.task = coroutine.create(function()
    return (a.RunMany(rows, ACTION_PAGE))
  end)
  Log("recruit marked", #rows)
end

local ACT = {
  select_key = OpenSearch, multi = MultiToggle, settings = OpenSettings,
  filter = function()
    if S.multi then RecruitMarked() else FilterOpen() end
  end,
  accept = function() Accept(false) end,
  up = function() Move(-1) end, down = function() Move(1) end,
  left = function() Side(-1) end, right = function() Side(1) end,
  type_next = function() Kind(1) end,
  group_prev = function() Group(-1) end, group_next = function() Group(1) end,
  plate_prev = function() ShoulderTwo(-1) end, plate_next = function() ShoulderTwo(1) end,
}

function OnInit()
  Bind()
  Page.reports_leave("basicqol_album_menu")   -- the frame's visit ends on it (VRFW.page_visit, hub:wait_closed)
  S.ready, S.ok, S.frame, S.dirty, S.plate, S.line, S.task = false, false, 0, true, nil, nil, nil
  S.search, S.before, S.hover = nil, nil, nil
  S.multi, S.marks, S.marked, S.marked_seq, S.balance, S.redraw_at = false, {}, 0, 0, 0, nil
  S.filter_up, S.filter_params, S.filter_spec = false, nil, nil
  S.back_latch, S.leaving = nil, nil
  VRFW.chara_filter_window.receive(FILTER.OWNER)
  S.kind, S.group, S.page, S.sel, S.rows, S.zones = KIND_GAME, 1, 1, 1, {}, {}
  S.faces, S.ahead, S.faces_dirty = { of = {}, at = {}, open = {}, spot = {} }, {}, false
  S.team, S.team_bar, S.team_sel, S.guide_zones = nil, {}, {}, nil
  -- the «Equipo» rows' crest size (options.toml [config.album.team_rows])
  S.team_crest = VRFW.host.config("BasicQOL", TEAM_ROWS.CREST, "number")
  S.ptr = VRFW.pointer.new()
  S.ptr.reset()                    -- a button held from the frame's Accept is no click
  Kit = VRFW.screen_kit.new({ tex_ready = TexReady })
  S.texts, S.game_texts = {}, {}
  if VRFW.face_icon ~= nil then VRFW.face_icon.forget(L.FACE) end
  S.first_page, S.kits = true, {}
  S.sources = nil
  S.wins = { added = 0, done = false, waiting = false }
  if not VRFW.menu_event.listen("BasicQOL.album_team_index", "BasicQOL.album_team_index", OnTeamIndex) then
    Log("team index feed not subscribed: a walk that waits for the index stays waiting")
  end
  BasicQOL.album = BasicQOL.album or {}
  BasicQOL.album.grid_place = GridPlace
  Load()
  Page.reports_up("basicqol_album_menu")   -- last: a page that never says it is up is closed by the frame
end

function OnSetupLayer(a1, a2)
  Bind()
  if a1 == L_BACKDROP then
    M(C.VISIBLE, a1, a2, false)          -- until the plate is up (Cover)
    S.cover = false
  elseif a1 == L_LINE then
    S.line = nil
    SetLine()
  elseif Page.setup_layer(Kit, L, a1, a2) then
    if a1 == L.FACE then
      -- a set-up instance is the bare list card again: hidden until PlaceFaces sets its face up anew
      local F = S.faces
      if F.of[a2] ~= nil then F.at[F.of[a2]] = nil end
      F.of[a2], F.spot[a2] = nil, nil
      if VRFW.face_icon ~= nil then VRFW.face_icon.forget(L.FACE, a2) end
      S.faces_dirty = true
    end
    S.dirty = true
  end
end

function OnOpenLayer(a1, a2)
  if Page.open_layer(Kit, L, a1, a2) then
    S.ready = true
    if S.ok then
      LoadPage()
      local r = S.rows[S.sel]
      if r ~= nil then PlateOpen(r) end
    end
    S.dirty = true
  end
end

function OnFunction(a1, a2)
  local act = FN[a2] or FN[a1]
  if act == nil or not S.ready or S.task ~= nil or S.leaving ~= nil then return end
  if S.sources ~= nil then
    if act == "accept" then SourcesClose() end
    return 1
  end
  if S.filter_up then return 1 end   -- the game's filter window takes the keys
  -- over the team cards the grid reads the arrows, A and the pages itself
  ACT[act]()
  return 1
end

function OnBack(a1)
  if S.leaving ~= nil then return end
  if S.task ~= nil then return 1 end
  if S.back_latch ~= nil then
    S.back_latch = nil
    Log("Back of the filter window's close: the page stays")
    return 1
  end
  if S.sources ~= nil then
    SourcesClose()
    return 1
  end
  if S.filter_up then return 1 end   -- the game's filter window closes itself
  if S.search ~= nil then
    Snd(SY_BACK)
    ClearSearch()
    return 1
  end
  if S.multi then
    Snd(SY_BACK)
    S.marks, S.marked = {}, 0
    SetMulti(false)
    return 1
  end
  if S.kind == KIND_TEAM and S.team ~= nil then
    CloseTeam()
    return 1
  end
  -- leaving: the plate's state is dropped (a plate still opening would come up and cover the closing page again,
  -- install152) and LeaveStep closes it once it is there
  Cover(false)
  S.plate, S.leaving = nil, {}
  LeaveStep()
  pcall(Page.album_plate_release)
  Log("page closed")
end

-- While the page closes: nothing of it runs but the plate's close, asked at each menu news while the plate is there
-- (a close asked while it still opens is not taken).
function LeaveStep()
  local news = VRFW.menu.presence.version()
  if S.leaving.news ~= nil and news == S.leaving.news then return end
  S.leaving.news = news
  if PlateExists() then VRFW.host.command(C.CLOSE_MENU, PLATE.MENU) end
end

function Step()
  S.frame = S.frame + 1
  if not S.ready then return end
  if S.leaving ~= nil then return LeaveStep() end
  BackLatchStep()
  PlateStep()
  if WinsStep() then ReloadClub() end
  if S.task ~= nil then
    TaskStep()
    return
  end
  if S.filter_up then
    -- the game's filter window is over the page: nothing of the page reads keys or the pointer meanwhile
    local state, params = VRFW.chara_filter_window.step()
    if state ~= "closed" then return end
    FilterClosed(params)
  end
  local wheel = Page.wheel()
  if wheel ~= 0 and S.sources == nil then Move(wheel, true) end
  PointerStep()
  -- drawn when something changed (a texture coming in is a change)
  if S.redraw_at ~= nil and S.frame >= S.redraw_at then S.dirty, S.redraw_at = true, nil end
  if S.faces_dirty and S.ready and S.ok then
    local ok, err = pcall(PlaceFaces)
    if not ok then Log("faces error", tostring(err)) end
  end
  if S.dirty then
    S.dirty = false
    local ok, err = pcall(Draw)
    if not ok then Log("draw error", tostring(err)) end
  end
end
