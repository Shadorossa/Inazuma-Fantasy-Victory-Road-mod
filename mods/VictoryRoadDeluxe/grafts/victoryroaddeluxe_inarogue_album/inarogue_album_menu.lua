-- the crc / num placeholders are filled and the geometry table G replaces the GEOM marker line.
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")   -- header helpers (soccer top inc, soccer_common) + general window inc
INCLUDE("LUA_MENU_DEF")
INCLUDE("LUA_SOCCER_FORMATION_MENU_INC")

--@lib victoryroaddeluxe_inarogue_art.lua#Art
local G = {BX = 40, BY = 90, BW = 1160, BH = 826, LX = 64, RX = 620, PY = 102, PW = 556, PH = 802, SPINE = 620, ROW0 = 116, ROW_H = 108, ROWS = 7, COLS = 3, SX0 = 58, SDX = 166, SW = 108, SH = 97, SDY = 5, STRIP = 16, CARD_S = 0.7, CARD_W = 154, CARD_H = 116, PLX = 26, PLW = 504, PLH = 60, PLY = 24, EMX = 60, EMS = 76, EMY = 54, HNX = 110, HCX = 438, HTY = 54, PNY = 889, Q = 36, TXT_H = 68, TXT_S_NUM = 0.44, TXT_S_HDR = 0.72, TXT_S_CNT = 0.6, TXT_S_PAGE = 0.46, GLOW_W = 124, GLOW_H = 97, WIN_X = 960, WIN_Y = 530, FLIP_FRAMES = 18, IX = 1240, IY = 90, IW = 640, IH = 826, I_PAD = 64, I_NAME_W = 560, I_NAME_H = 85, I_NAME_Y = 66, I_CARD_X = 194, I_CARD_Y = 248, PANEL_S = 2, I_GX1 = 425, I_GX2 = 545, I_GY1 = 187, I_GY2 = 309, I_BOX_W = 110, I_BOX_H = 110, I_POS_W = 84, I_POS_H = 48, I_ELEM_S = 52, I_CLUB_S = 72, I_UNK_S = 48, I_OL = 3, I_ROW_Y = 452, I_ROW_H = 96, I_R1_W = 172, I_R1_DX = 194, I_ROW2_Y = 572, I_R2_W = 250, I_R2_DX = 136, I_LBL_DY = -24, I_NUM_DY = 16, TXT_S_ITITLE = 0.8, TXT_S_ILBL = 0.5, TXT_S_INUM = 1.2, TXT_S_IVAL = 0.85, TXT_EM = 34.7}

local TXT = {
  title = {@crc:inarogue_album_title@},
  unknown = {@crc:inarogue_album_unknown@},
  date = {@crc:inarogue_album_date@},
  guide = {@crc:inarogue_album_guide@},
  order_fmt = {@crc:inarogue_album_order_fmt@},
  orders = {
    {@crc:inarogue_album_order_0@},
    {@crc:inarogue_album_order_1@},
    {@crc:inarogue_album_order_2@},
    {@crc:inarogue_album_order_3@},
    {@crc:inarogue_album_order_4@},
    {@crc:inarogue_album_order_5@},
  },
  sec_tier = {@crc:inarogue_album_sec_tier@},
  sec_date = {@crc:inarogue_album_sec_date@},
  sec_cost = {@crc:inarogue_album_sec_cost@},
  sec_cont = {@crc:inarogue_album_sec_cont@},
  others = {@crc:inarogue_album_others@},
  number = {@crc:inarogue_album_number@},
  missing = {@crc:inarogue_album_missing@},
  missing_hint = {@crc:inarogue_album_missing_hint@},
  rarity = {@crc:inarogue_album_rarity@},
  cost = {@crc:inarogue_album_cost@},
  games = {@crc:inarogue_album_games@},
  goals = {@crc:inarogue_album_goals@},
  obtained = {@crc:inarogue_album_obtained@},
  source = {@crc:inarogue_album_source@},
  src = {
    {@crc:inarogue_album_src_1@},
    {@crc:inarogue_album_src_2@},
    {@crc:inarogue_album_src_3@},
    {@crc:inarogue_album_src_4@},
    {@crc:inarogue_album_src_5@},
  },
  signed = {@crc:inarogue_album_signed@},
  collected = {@crc:inarogue_album_collected@},
  pos = {{@crc:inarogue_album_pos_1@}, {@crc:inarogue_album_pos_2@}, {@crc:inarogue_album_pos_3@},
         {@crc:inarogue_album_pos_4@}},
  elem = {
    {@crc:inarogue_ir_album_elem_1@},
    {@crc:inarogue_ir_album_elem_2@},
    {@crc:inarogue_ir_album_elem_3@},
    {@crc:inarogue_ir_album_elem_4@},
  },
  empty = {@crc:inarogue_album_empty@},
  no_loader = {@crc:inarogue_album_no_loader@},
  -- collection tabs (text\rows\menu_text.toml, 9 languages)
  tab = {@crc:inarogue_album_tab@},
  tabs = {
    {@crc:inarogue_album_tab_players@},
    {@crc:inarogue_album_tab_items@},
    {@crc:inarogue_album_tab_teams@},
  },
  section = {@crc:inarogue_album_section@},
  items_hint = {@crc:inarogue_album_items_hint@},
  team_hint = {@crc:inarogue_album_team_hint@},
  teams_guide = {@crc:inarogue_album_teams_guide@},
  price = {@crc:inarogue_album_price@},
  max_level = {@crc:inarogue_album_max_level@},
  times = {@crc:inarogue_album_times@},
  first_time = {@crc:inarogue_album_first_time@},
  rarity_label = {@crc:inarogue_album_rarity_name@},
  wins = {@crc:inarogue_album_wins@},
  matches = {@crc:inarogue_album_matches@},
  best_phase = {@crc:inarogue_album_best_phase@},
  first_met = {@crc:inarogue_album_first_met@},
  team_type = {@crc:inarogue_album_type@},
  team_kinds = {
    {@crc:inarogue_album_team_kind_1@},
    {@crc:inarogue_album_team_kind_2@},
    {@crc:inarogue_album_team_kind_3@},
  },
}
local TEAM_KEY = @crc:inarogue_album_team@          -- menu_text id of a team name = (team id + TEAM_KEY) mod 2^32

local MENU = @crc:inarogue_album_menu@
local KEY_RESULT = 4152609444
local RL = {
  VERSION = @crc:CMND_VRFW_LOADER_VERSION@,
  CHARA = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_CHARA@,          -- (param) -> tier, cost, inPool, statTotal, card, element, position
  ALBUM = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_ALBUM_INFO@,
  COLLECTION = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_COLLECTION@,
  EMBLEM = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_EMBLEM@,
}
local CMD_CHARA_INFO = @crc:CMND_GET_CHARA_INFO@   -- CMND_GET_CHARA_INFO (paramId, 0) -> ok, name
local N_ORDERS = 6
-- Sort cycle values; the first is the base order.
local SORT_CYCLE = {0, 1, 3, 4, 5}
local TEAM_ORDERS = {[0] = true, [2] = true, [3] = true}
local Tabs = {TAB_PLAYERS = 0, TAB_ITEMS = 1, TAB_TEAMS = 2, N_TABS = 3}

local L_ROW = @crc:save01_02_list_item@        -- save01_02_list_item (1 instance: the input anchor, off screen)
local L_WINBASE = @crc:save01_03_detail_window_attach_base@    -- save01_03_detail_window_attach_base (inarogue_album_win.objbin)
local L_WIN = @crc:save01_04_savedata_detail_window@         -- save01_04_savedata_detail_window (never shown)
local L_CARD = @crc:team00_01_chara_card_for_list@       -- team00_01_chara_card_for_list (43 instances)
local L_NEW = @crc:inarogue_mark@
local FRONT_MARK = false
local L_HEADER = @crc:mainmenu90_01_header@      -- mainmenu90_01_header
local L_GUIDE_LINE = @crc:mainmenu90_05_content_guide_line01@ -- mainmenu90_05_content_guide_line01
local L_CURSOR = @crc:cmn05_01_cursor@     -- cmn05_01_cursor (hidden: the glow is the cursor)
local L_BTN_GUIDE = @crc:mainmenu01_06_base_button_guide@  -- mainmenu01_06_base_button_guide
local L_BTN = @crc:mainmenu01_07_button_guide@           -- mainmenu01_07_button_guide
local L_RET = @crc:mainmenu01_10_return_arrow_button_guide@        -- mainmenu01_10_return_arrow_button_guide
local L_BOOK = @crc:rogue_album_book@
local L_SLOT = @crc:inarogue_album_slot@
local L_PLATE = @crc:rogue_album_plate@
local L_EMBLEM = @crc:inarogue_album_emblem@
local L_TEXT = @crc:rogue_album_text@
local L_OVER = @crc:inarogue_album_over@
local L_LEAF = @crc:inarogue_album_leaf@
local L_INFO_BG = @crc:rogue_album_info_bg@
local L_INFO = @crc:rogue_album_info@
Tabs.L_BACK = @crc:inarogue_album_back@       -- x42: the rarity card base of an item / team sticker
Tabs.L_ICON = @crc:inarogue_album_icon@       -- x42: the item icon / team crest on it
local BOOK_LAYERS = {[L_BOOK] = 1, [L_SLOT] = 42, [L_PLATE] = 14, [L_EMBLEM] = 8,
                     [L_TEXT] = 78, [L_OVER] = 2, [L_LEAF] = 1, [L_INFO_BG] = 1, [L_INFO] = 5,
                     [Tabs.L_BACK] = 42, [Tabs.L_ICON] = 42}
local WIN_LABEL = @crc:rogue_album_win01@
local CARD_LABEL = @crc:rogue_album_card01@
local MARK_LABEL = @crc:rogue_album_mark01@
local N_SLOTS = 42
local N_HDR = 8
local PER_PAGE = G.ROWS * G.COLS
local PILL_HALF_W, PILL_GAP, GLYPH_W = 35, 6, 17
local HDR_PER_PAGE = N_HDR / 2
local PANEL = N_SLOTS            -- card instance of the info card
local T_NUM0, T_HDR0, T_PAGE0 = 0, N_SLOTS, N_SLOTS + 2 * N_HDR   -- text instances
local T_INFO0 = T_PAGE0 + 2
local I = {TITLE = 0, COST = 1, COST_N = 2, GAMES = 3, GAMES_N = 4, GOALS = 5, GOALS_N = 6, GOT = 7, GOT_N = 8,
           SRC = 9, SRC_N = 10, NUM = 11, NUM_N = 12}   -- data box labels / values
-- text instances reserved for the info card
local N_INFO_TEXT = 13
local INFO_BANNER, INFO_MISSING, INFO_POS, INFO_ELEM, INFO_CLUB = 0, 1, 2, 3, 4   -- rogue_album_info (0 = name banner)
local PLATE_OL_ELEM, PLATE_OL_POS = N_HDR, N_HDR + 1   -- rogue_album_plate 8 / 9: the icons' black outlines
Tabs.PLATE_BIG_BACK = PLATE_OL_ELEM
Tabs.PLATE_TAB0 = N_HDR + 2           -- rogue_album_plate 10-12: the tab buttons, 13: the active tab's frame
Tabs.PLATE_TAB_ON = Tabs.PLATE_TAB0 + Tabs.N_TABS
Tabs.T_TAB0 = T_INFO0 + 13            -- rogue_album_text 73-75: the tab labels
local T_GLYPH0 = T_INFO0 + 16
-- the tab buttons at the foot of the info page (relative to IX / IY), the big icon / crest of the info card
Tabs.TAB_Y, Tabs.TAB_W, Tabs.TAB_H, Tabs.TAB_DX, Tabs.TAB_ON_PAD, Tabs.TXT_S_TAB = 726, 184, 56, 196, 10, 0.55
Tabs.BIG_BACK_W, Tabs.BIG_BACK_H, Tabs.BIG_ICON_S, Tabs.STICKER_BACK_H, Tabs.STICKER_ICON_S = 300, 186, 150, 67, 54
Tabs.BADGE_S, Tabs.BIG_BADGE_S = 78, 210   -- a team crest alone (badge) in a slot / on the info card
local OVER_SHADOW, OVER_GLOW = 0, 1
local CARD_CURSOR = 945715707   -- card objbin cursor labels (retail seasonal turns both off)
local CARD_CURSOR2 = 1967169874
local MARK_SCALE_X, MARK_SCALE_Y = 2.0 * G.PANEL_S, 1.0 * G.PANEL_S

local C = {
  TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,          -- CMND_SET_MENU_TEXT_STRING (layer, node, string, idx)
  TEXT_VISIBLE = @crc:CMND_SET_MENU_TEXT_VISIBLE@,  -- CMND_SET_MENU_TEXT_VISIBLE (layer, text, visible, idx)
  MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@,  -- (layer, mesh, bool, idx)
  LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,  -- (layer, idx, bool)
  LOAD_TEX = @crc:CMND_LOAD_MENU_RES_TEXTURE@,       -- CMND_LOAD_MENU_RES_TEXTURE (path)
  SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,         -- CMND_SET_LAYER_LOCAL_SCALE (layer, sx, sy, sz, idx)
  POS = @crc:CMND_SET_LAYER_LOCAL_POS@,           -- CMND_SET_LAYER_LOCAL_POS (layer, x, y, z, idx); layout units, y up
  PRIM_INDEX = @crc:CMND_SEARCH_PRIM_INDEX@,    -- (layer, idx, primName) -> prim
  ATTACH_TRACE = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@,  -- (layer, idx, label, bool)
  OPEN_LAYER = @crc:CMND_OPEN_LAYER@,
  FOCUS_ENABLE = @crc:CMND_SET_ENABLE_CTRL_FOCUS@,  -- (layer, bool)
  GUIDE_OPT = 1432240275,     -- (menu, layer, false): retail chara_bank_menu after its guide
  SE = @crc:CMND_SND_PLAY_SE@,
  CLOSE_MENU = @crc:CMND_CLOSE_MENU_OBJECT@,     -- CMND_CLOSE_MENU_OBJECT
}
local CUR = @crc:cursor@          -- crc32("cursor"): the anchor row's cursor label
local FN = {
  SORT = @crc:rogue_album_sort@, UP = @crc:rogue_album_up@, DOWN = @crc:rogue_album_down@, LEFT = @crc:rogue_album_left@,
  RIGHT = @crc:rogue_album_right@, PAGE_PREV = @crc:rogue_album_page_prev@, PAGE_NEXT = @crc:rogue_album_page_next@,
  TEAM_PREV = @crc:rogue_album_team_prev@, TEAM_NEXT = @crc:rogue_album_team_next@,
  TAB_NEXT = @crc:inarogue_album_tab_next@,       -- crc32("inarogue_album_tab_next"): CMD_FUNC3, the next collection tab
}
local G_SORT, G_PAGE, G_TEAM = 1844975998, 884337385, 2058233886
local I_FUNC2, I_R1, I_R2 = 2387151820, 1596629152, 3487556099
local K_FUNC2, K_R1, K_R2 = @crc:CMD_FUNC2@, @crc:CMD_FUNCR1@, @crc:CMD_FUNCR2@
Tabs.I_FUNC3, Tabs.K_FUNC3 = 3794706590 --[[<CMD_FUNC3>: Y on a pad, V on the keyboard]], @crc:CMD_FUNC3@
local SE_OK, SE_BACK = @crc:sy0000@, @crc:sy0006@
local SE_PAGE = @crc:sy0000@
local SE_ERROR = @crc:sy0003@

-- textures and sprite nodes
local TEX = "#/menu/220_img/rogue/rogue_album.g4tx"
local TEX_RARITY = "#/menu/220_img/rogue/rogue_rarity.g4tx"
-- Info card emblems (both textures are in the menu's res list).
-- The paint id of the own team emblems' texture waits.
Tabs.EMBLEM_PAINT = "VictoryRoadDeluxe.inarogue_album.emblem"
-- Archetype icon on the info page's paper boxes.
Tabs.TEX_ARCH = "#/menu/102_team/team13/team13_05/team13_05.g4tx"
Tabs.ARCH_S = 84
local POS_SPRITE = {"icon_param2_position04", "icon_param2_position01", "icon_param2_position02", "icon_param2_position03"}
local ELEM_SPRITE = {"icon_cmd_type01", "icon_cmd_type02", "icon_cmd_type03", "icon_cmd_type04"}
local crest_key = {}      -- crc -> crest key ("" none)
local NODE_QUAD = @crc:icon_new01@    -- icon_new01 (the cmn01_10 quad's sprite node)
local NODE_GUIDE = @crc:_text_guide01@
local NODE_BASE, NODE_COLOR = @crc:icon_chr_base01_l01@, @crc:icon_chr_color01_l01@
local CARD_HIDE = {@crc:_icon_lock01@, @crc:_icon_card01@, @crc:_leader_base01@,
                   @crc:_gtxt_leader01@, @crc:_icon_captain01@, @crc:_icon_chr_grayout01@,
                   @crc:_basara_avatar_l01@, @crc:_icon_synergy_l01@, @crc:_icon_synergy_l02@,
                   @crc:_icon_ai_role_dmy01@, @crc:_icon_chr_focus_l01@,
                   @crc:_seasonal_frame_l01@, @crc:_avatar_frame_l01@, @crc:_seasonal_frame_s01@,
                   @crc:_avatar_frame_s01@, @crc:_icon_chr_focus_s01@}
local CARD_FACE = @crc:_icon_chr_dmy_l01@   -- portrait mesh: hidden until its texture is in (VRFW.paint.loaded)
local FACE_PAINT = "VictoryRoadDeluxe.inarogue_album.face"   -- the paint id of a card's portrait wait
local CMD_CARD_APPLY = 3810560722
local ROW_MESHES = {@crc:_list_base_s01_on@, @crc:_list_base_s01_off@, @crc:_list_icon_dmy_s01_on@, @crc:_list_icon_dmy_s01_off@, @crc:_list_base_s01_ol@, @crc:_list_base_s01_ok@, @crc:_list_icon_dmy_s01_ok@}  -- anchor row
local CARD_LV_MESHES = {@crc:_gtxt_lv_l01@, @crc:_gtxt_lv_s01@, @crc:_num_chr_dmy_l01@, @crc:_num_chr_dmy_l02@,
                        @crc:_num_chr_dmy_s01@, @crc:_num_chr_dmy_s02@}
local CARD_LV_PRIMS = {"num_chr_l01", "num_chr_s01", "num_chr_l01_q", "num_chr_s01_q", "num_chr_l01_gray",
                       "num_chr_s01_gray", "num_chr_l01_cup", "num_chr_s01_cup", "num_chr_l01_basara", "num_chr_s01_basara"}
local CARD_NAME = @crc:_text_chr01@

-- the hidden window's attach-base arrow (save01_03)
local N_ARROW = @crc:_save_arrow_01@

local has_loader = false
local tab = Tabs.TAB_PLAYERS
local tab_place = {}
local order = 0
local book = {pages = 0, sections = 0, count = 0, total = 0, owned = 0}
local spread = 0          -- pages 2*spread (left) and 2*spread + 1 (right)
local sel = -1            -- selected list position (-1 = none)
local rows_cache = {}     -- page -> {row = {kind, sec, first, n, cont}}
local sec_cache = {}      -- section -> info
local card_cache, card_cached = {}, 0
local slot_pos = {}       -- slot 0-41 -> list position on the spread shown
local scene = {quad = {}, text = {}, card = {}}   -- what every free instance / card shows (re-applied on open)
local card_ready = {}
local flip = nil          -- page turn in progress {frame, dir, target, sel}
local ready = false
local open_guard              -- made by OnInit (VRFW.key_repeat.wait: VRFW is built after the chunk)
local closing = false
local emb_pending = {}

--@lib vrfw_menu_kit.lua#Call

local function Log(...)
  VRFW.logger.new("rogue_album")(...)
end

--@lib vrfw_menu_kit.lua#Int

--@lib vrfw_menu_kit.lua#Pointer
local Ptr = VRFW.pointer.new()

-- a menu_text row in the game's language ("" when missing)
local function T(t)
  return VRFW.host.text(t[1])
end

--@lib vrfw_menu_kit.lua#Pct

local function DateText(a)
  if a > 19000000 then
    return VRFW.text_fold.fill_template(T(TXT.date), string.format("%02d", a % 100),
      string.format("%02d", math.floor(a / 100) % 100), tostring(math.floor(a / 10000)))
  end
  return "-"
end

-- the name of an entry not found yet
local function Unknown()
  return T(TXT.unknown)
end

local function Tier(e)
  return math.max(1, math.min(5, e.tier))
end

local function ReadBook()
  rows_cache, sec_cache, card_cache, card_cached = {}, {}, {}, 0
  book = {pages = 0, sections = 0, count = 0, total = 0, owned = 0}
  local api, mods = Call(RL.VERSION)
  has_loader = type(api) == "number" and type(mods) == "number" and math.floor(mods / 32768) % 2 == 1
  if not has_loader then
    return
  end
  if tab ~= Tabs.TAB_PLAYERS then
    local pages, secs, n, found = Call(RL.COLLECTION, 0, tab)
    book = {pages = math.max(1, Int(pages)), sections = Int(secs), count = Int(n), total = Int(n), owned = Int(found)}
    return
  end
  local pages, secs, n, total, owned = Call(RL.ALBUM, 7, order)
  book = {pages = math.max(1, Int(pages)), sections = Int(secs), count = Int(n), total = Int(total), owned = Int(owned)}
  local _, total0, owned0 = Call(RL.ALBUM, 0)
  book.total, book.owned = Int(total0), Int(owned0)
end

local function PageRows(p)
  if p < 0 or p >= book.pages or not has_loader then
    return nil
  end
  local r = rows_cache[p]
  if r ~= nil then
    return r
  end
  local v
  if tab ~= Tabs.TAB_PLAYERS then
    v = table.pack(Call(RL.COLLECTION, 1, tab, p))
  else
    v = table.pack(Call(RL.ALBUM, 8, order, p))
  end
  r = {}
  for k = 0, G.ROWS - 1 do
    local b = k * 5
    r[k] = {kind = Int(v[b + 1]), sec = Int(v[b + 2]), first = Int(v[b + 3]), n = Int(v[b + 4]), cont = v[b + 5] == true}
  end
  rows_cache[p] = r
  return r
end

local function TeamName(tid)
  if tid == 0 then
    return T(TXT.others)
  end
  return VRFW.host.text(VRFW.ids.unsigned(tid + TEAM_KEY))
end

-- a text row by its key string; "" for no key
function Tabs.TK(key)
  if type(key) ~= "string" or key == "" then
    return ""
  end
  return VRFW.host.text(key)
end

-- Draws a section of the Objetos / Equipos tab (op 2).
function Tabs.collection_section(s)
  local ok, n, found, page, key_text, _, icon = Call(RL.COLLECTION, 2, tab, s)
  if ok ~= true then
    return nil
  end
  return {count = Int(n), page = Int(page), title = Tabs.TK(key_text),
          a = Int(found), b = Int(n), icon = type(icon) == "string" and icon or ""}
end

local function Section(s)
  local c = sec_cache[s]
  if c ~= nil then
    return c
  end
  if tab ~= Tabs.TAB_PLAYERS then
    c = Tabs.collection_section(s)
    sec_cache[s] = c
    return c
  end
  local ok, key, n, sowned, page, towned, tcount, tid, emblem = Call(RL.ALBUM, 9, order, s)
  if ok ~= true then
    return nil
  end
  c = {key = Int(key), count = Int(n), sowned = Int(sowned), page = Int(page), towned = Int(towned),
       tcount = Int(tcount), tid = Int(tid), emblem = Int(emblem)}
  if TEAM_ORDERS[order] then
    c.title, c.a, c.b = TeamName(c.tid), c.towned, c.tcount
  elseif order == 1 then
    c.title, c.a, c.b = VRFW.text_fold.fill_template(T(TXT.sec_tier), c.key), c.sowned, c.count
  elseif order == 4 then
    c.title, c.a, c.b = VRFW.text_fold.fill_template(T(TXT.sec_date), DateText(c.key)), c.count, nil
  else
    c.title, c.a, c.b = VRFW.text_fold.fill_template(T(TXT.sec_cost), c.key), c.count, nil
  end
  sec_cache[s] = c
  return c
end

function Tabs.collection_entry(i)
  if tab == Tabs.TAB_ITEMS then
    local ok, found, number, name_key, description_key, tier, max_level, price, arch1, arch2, arch_key, arch_name, icon_atlas, icon, count,
      first, rarity_key = Call(RL.COLLECTION, 3, tab, i)
    if ok ~= true then
      return nil
    end
    local e = {pos = i, owned = found == true, number = Int(number), tier = Int(tier),
               max_level = Int(max_level), price = Int(price), arch1 = type(arch1) == "string" and arch1 or "",
               arch2 = type(arch2) == "string" and arch2 or "", icon = type(icon) == "string" and icon or "",
               icon_atlas = type(icon_atlas) == "string" and icon_atlas or "",
               count = Int(count), first = Int(first), name = Unknown(), desc = ""}
    if e.owned then
      e.name = Tabs.TK(name_key)
      e.desc = Tabs.TK(description_key)
      e.rarity_name = Tabs.TK(rarity_key)
    end
    return e
  end
  local ok, found, number, name, emblem, kind, tier, met, beaten, best, first = Call(RL.COLLECTION, 3, tab, i)
  if ok ~= true then
    return nil
  end
  local e = {pos = i, owned = found == true, number = Int(number), emblem = Int(emblem), kind = Int(kind),
             tier = Int(tier), met = Int(met), beaten = Int(beaten), best = Int(best), first = Int(first), name = Unknown()}
  if e.owned then
    e.name = type(name) == "string" and name or "?"
  end
  return e
end

local function Entry(i)
  if i == nil or i < 0 or i >= book.count then
    return nil
  end
  local e = card_cache[i]
  if e ~= nil then
    return e
  end
  if tab ~= Tabs.TAB_PLAYERS then
    e = Tabs.collection_entry(i)
    card_cache[i] = e
    return e
  end
  local ok, param, owned, tier, uid, team, towned, tcount, cost, runs, added, tname, whatif, number, club, goals, source,
    real = Call(RL.ALBUM, 4, i, order)
  if ok ~= true then
    return nil
  end
  e = {pos = i, param = param, owned = owned == true, tier = Int(tier), uid = uid, team = Int(team), towned = Int(towned),
       tcount = Int(tcount), cost = Int(cost), runs = Int(runs), added = Int(added),
       tname = type(tname) == "string" and tname or "?", whatif = whatif == true, number = Int(number),
       goals = Int(goals), source = Int(source),
       real = real == true,
       club = Int(club),
       name = Unknown(), element = 0, position = 0}
  if e.owned then
    local _, name = Call(CMD_CHARA_INFO, param, 0)
    local _, _, _, _, _, element, position = Call(RL.CHARA, param)
    e.name = type(name) == "string" and name or "?"
    e.element, e.position = Int(element), Int(position)
  end
  if card_cached >= 256 then
    card_cache, card_cached = {}, 0
  end
  card_cache[i] = e
  card_cached = card_cached + 1
  return e
end

local function Current()
  return Entry(sel)
end

local function ApplyQuad(layer, idx)
  local q = scene.quad[layer] and scene.quad[layer][idx]
  if q == nil then
    funcLuaMenuCommand(C.LAYER_VISIBLE, layer, idx, false)
    funcLuaMenuCommand(C.POS, layer, -4000, 4000, 0, idx)
    return
  end
  funcLuaMenuCommand(C.LAYER_VISIBLE, layer, idx, true)
  funcLuaMenuCommand(C.SCALE, layer, q.w / G.Q, q.h / G.Q, 1, idx)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, layer, CRC32(q.tex), q.sprite, NODE_QUAD, 0, idx)
  funcLuaMenuCommand(C.POS, layer, q.x, -q.y, 0, idx)
end

local function SetQuad(layer, idx, tex, sprite, x, y, w, h)
  scene.quad[layer] = scene.quad[layer] or {}
  if tex == nil then
    scene.quad[layer][idx] = nil
  else
    scene.quad[layer][idx] = {tex = tex, sprite = type(sprite) == "string" and CRC32(sprite) or sprite, x = x, y = y, w = w, h = h}
  end
  ApplyQuad(layer, idx)
end

local function ApplyText(idx)
  local t = scene.text[idx]
  if t == nil then
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_TEXT, idx, false)
    funcLuaMenuCommand(C.POS, L_TEXT, -4000, 4000, 0, idx)
    return
  end
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_TEXT, idx, true)
  funcLuaMenuCommand(C.TEXT, L_TEXT, NODE_GUIDE, t.s, idx)
  funcLuaMenuCommand(C.SCALE, L_TEXT, t.scale, t.scale, 1, idx)
  funcLuaMenuCommand(C.POS, L_TEXT, t.x, -t.y, 0, idx)
end

-- Sets text instance idx.
local function SetText(idx, s, x, y, scale)
  scene.text[idx] = s ~= nil and {s = s, x = x, y = y, scale = scale} or nil
  ApplyText(idx)
end

local function HideCard(idx)
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_CARD, idx, false)
  VRFW.paint.unload(L_CARD, idx, FACE_PAINT)
  if idx == PANEL then
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_NEW, 0, false)
  end
end

-- Shows the portrait of card instance idx once its face texture is in.
local function ShowFace(layer, idx)
  funcLuaMenuCommand(C.MESH_VISIBLE, layer, CARD_FACE, true, idx)
end

local function ApplyCard(idx)
  local e = scene.card[idx]
  if e == nil or not e.owned then
    HideCard(idx)
    return
  end
  if not card_ready[idx] then
    return            -- drawn from OnOpenLayer once the card's node names are set
  end
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_CARD, idx, true)
  local s = idx == PANEL and G.PANEL_S or G.CARD_S
  funcLuaMenuCommand(C.SCALE, L_CARD, s, s, 1, idx)
  funcLuaMenuCommand(C.MESH_VISIBLE, L_CARD, CARD_FACE, false, idx)
  -- Uses the exact argument list of the retail seasonal roster cards (players by param id).
  funcLuaMenuCommand(VRFW.commands.FILL_PLAYER_CARD, L_CARD, idx, e.param, true, false, 0, 0, 5, false, false, 4, 0, false, true, 0, false, true)
  funcLuaMenuCommand(CMD_CARD_APPLY, L_CARD, idx)
  if not VRFW.paint.loaded(L_CARD, idx, FACE_PAINT, ShowFace) then
    ShowFace(L_CARD, idx)
  end
  for _, m in ipairs(CARD_HIDE) do
    funcLuaMenuCommand(C.MESH_VISIBLE, L_CARD, m, false, idx)
  end
  for _, m in ipairs(CARD_LV_MESHES) do
    funcLuaMenuCommand(C.MESH_VISIBLE, L_CARD, m, false, idx)
  end
  for _, prim in ipairs(CARD_LV_PRIMS) do
    funcLuaMenuCommand(VRFW.commands.PRIM_VISIBLE, L_CARD, idx, CRC32(prim), false)
  end
  funcLuaMenuCommand(C.TEXT, L_CARD, CARD_NAME, "", idx)
  funcLuaMenuCommand(C.TEXT_VISIBLE, L_CARD, CARD_NAME, false, idx)
  local t = Tier(e)
  local tex = CRC32(TEX_RARITY)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_CARD, tex, CRC32(string.format("rogue_card_base_%02d", t)), NODE_BASE, 0, idx)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_CARD, tex, CRC32(string.format("rogue_card_color_%02d", t)), NODE_COLOR, 0, idx)
  if idx == PANEL and FRONT_MARK then
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_NEW, 0, true)
    funcLuaMenuCommand(C.SCALE, L_NEW, MARK_SCALE_X, MARK_SCALE_Y, 1, 0)
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_NEW, tex, CRC32(string.format("rogue_mark_wide_%02d", t)), NODE_QUAD, 0, 0)
  end
end

local function SetCard(idx, e)
  local old = scene.card[idx]
  scene.card[idx] = e
  if old ~= nil and e ~= nil and old.param == e.param and old.owned == e.owned and old.name == e.name then
    return            -- the same sticker: no new card command (no portrait reload)
  end
  ApplyCard(idx)
end

local function PageX(side)
  return side == 0 and G.LX or G.RX
end

local function SlotXY(k)
  local side = math.floor(k / PER_PAGE)
  local rem = k % PER_PAGE
  local r, c = math.floor(rem / G.COLS), rem % G.COLS
  return PageX(side) + G.SX0 + c * G.SDX, G.ROW0 + r * G.ROW_H + G.SDY
end

local EmblemQuad

-- Draws an item or team sticker.
function Tabs.draw_sticker(k, e)
  emb_pending[Tabs.L_ICON .. ":" .. k] = nil
  if e == nil or not e.owned or tab == Tabs.TAB_PLAYERS then
    SetQuad(Tabs.L_BACK, k, nil)
    SetQuad(Tabs.L_ICON, k, nil)
    return
  end
  local x, y = SlotXY(k)
  local cx, cy = x + G.SW / 2, y + G.STRIP + (G.SH - G.STRIP) / 2
  if tab == Tabs.TAB_ITEMS then
    SetQuad(Tabs.L_BACK, k, TEX_RARITY, string.format("rogue_card_base_%02d", Tier(e)), cx, cy, G.SW, Tabs.STICKER_BACK_H)
    Tabs.atlas_quad(Tabs.L_ICON, k, e.icon_atlas, CRC32(e.icon), cx, cy, Tabs.STICKER_ICON_S, Tabs.STICKER_ICON_S)
  else
    SetQuad(Tabs.L_BACK, k, nil)
    Tabs.team_crest(Tabs.L_ICON, k, e.emblem, cx, cy, Tabs.BADGE_S, Tabs.BADGE_S)
  end
end

local function DrawSlot(k, e)
  local x, y = SlotXY(k)
  Tabs.draw_sticker(k, e)
  if e == nil then
    SetQuad(L_SLOT, k, nil)
    SetText(T_NUM0 + k, nil)
    SetCard(k, nil)
    return
  end
  SetQuad(L_SLOT, k, TEX, e.owned and "rogue_album_slot_owned" or "rogue_album_slot_missing", x + G.SW / 2, y + G.SH / 2, G.SW, G.SH)
  SetText(T_NUM0 + k, tostring(e.number), x + 6, y + G.STRIP / 2 + 1, G.TXT_S_NUM)
  SetCard(k, tab == Tabs.TAB_PLAYERS and e or nil)
end

-- Draws a team emblem on quad `layer` and `inst`.
function Tabs.own_emblem_quad(layer, inst, em, x, y, w, h)
  Tabs.atlas_quad(layer, inst, VRFW.atlases.EMBLEM_FOLDER .. em .. "_s.g4tx", CRC32(em .. "_s01"), x, y, w, h)
end

-- Draws `sprite` (crc) of atlas `path` on quad `layer` and `inst`, once the atlas is in.
function Tabs.atlas_quad(layer, inst, path, sprite, x, y, w, h)
  local key = layer .. ":" .. inst
  if VRFW.paint.texture_in(path) then
    SetQuad(layer, inst, path, sprite, x, y, w, h)
    return
  end
  SetQuad(layer, inst, nil)
  emb_pending[key] = {layer = layer, inst = inst, path = path, sprite = sprite, x = x, y = y, w = w, h = h}
  VRFW.paint.texture(path, Tabs.EMBLEM_PAINT, Tabs.emblem_in)
end

-- the crest key of crc32("<em>_s01") / crc32("emNNNNNN"), nil when the game has none
function Tabs.crest_key(crc)
  local key = crest_key[crc]
  if key == nil then
    local _, own = Call(RL.EMBLEM, crc)
    key = type(own) == "string" and own or ""
    crest_key[crc] = key
  end
  return key ~= "" and key or nil
end

function EmblemQuad(layer, inst, sprite, x, y, w, h)
  emb_pending[layer .. ":" .. inst] = nil
  if sprite == 0 then
    SetQuad(layer, inst, TEX, "rogue_album_crest", x, y, w, h)
    return
  end
  local em = Tabs.crest_key(sprite)
  if em == nil then
    SetQuad(layer, inst, VRFW.atlases.VS_ROUTE_EMBLEMS, sprite, x, y, w, h)
    return
  end
  Tabs.own_emblem_quad(layer, inst, em, x, y, w, h)
end

-- Draws a rival crest of the Equipos tab.
function Tabs.team_crest(layer, inst, emblem, x, y, w, h)
  emb_pending[layer .. ":" .. inst] = nil
  local em = (emblem or 0) ~= 0 and Tabs.crest_key(emblem) or nil
  if em == nil then
    SetQuad(layer, inst, TEX, "rogue_album_crest", x, y, w, h)
    return
  end
  Tabs.own_emblem_quad(layer, inst, em, x, y, w, h)
end

-- An emblem texture came in: the quads that wait for it are drawn.
function Tabs.emblem_in(path)
  for key, q in pairs(emb_pending) do
    if q.path == path then
      emb_pending[key] = nil
      SetQuad(q.layer, q.inst, q.path, q.sprite, q.x, q.y, q.w, q.h)
    end
  end
end

local function DrawHeader(side, h, row_top, row)
  local px = PageX(side)
  local inst = side * HDR_PER_PAGE + h
  local s = row ~= nil and Section(row.sec) or nil
  emb_pending[L_EMBLEM .. ":" .. inst] = nil
  if s == nil then
    SetQuad(L_PLATE, inst, nil)
    SetQuad(L_EMBLEM, inst, nil)
    SetText(T_HDR0 + 2 * inst, nil)
    SetText(T_HDR0 + 2 * inst + 1, nil)
    return
  end
  SetQuad(L_PLATE, inst, TEX, "rogue_album_plate", px + G.PLX + G.PLW / 2, row_top + G.PLY + G.PLH / 2, G.PLW, G.PLH)
  local ex, ey = px + G.EMX, row_top + G.EMY
  if tab ~= Tabs.TAB_PLAYERS then
    if s.icon ~= "" then
      SetQuad(L_EMBLEM, inst, VRFW.chara_icons.ELEMENT_TEX, s.icon, ex, ey, 64, 64)       -- the archetype's icon
    else
      SetQuad(L_EMBLEM, inst, TEX, "rogue_album_crest", ex, ey, G.EMS, G.EMS)
    end
  elseif order == 1 then
    SetQuad(L_EMBLEM, inst, TEX_RARITY, string.format("rogue_mark_%02d", math.max(1, math.min(5, s.key))), ex, ey, 76, 48)
  elseif TEAM_ORDERS[order] and s.emblem ~= 0 then
    EmblemQuad(L_EMBLEM, inst, s.emblem, ex, ey, G.EMS, G.EMS)
  else
    SetQuad(L_EMBLEM, inst, TEX, "rogue_album_crest", ex, ey, G.EMS, G.EMS)
  end
  local title = s.title
  SetText(T_HDR0 + 2 * inst, title, px + G.HNX, row_top + G.HTY, G.TXT_S_HDR)
  local count = s.b ~= nil and string.format("%d/%d", s.a, s.b) or tostring(s.a)
  SetText(T_HDR0 + 2 * inst + 1, count, px + G.HCX, row_top + G.HTY, G.TXT_S_CNT)
end

-- Draws one page of the spread (side 0 left, 1 right).
-- Declares the pointer zones of the drawn spread: page arrows, its slots, the tabs (at each page drawn, not each frame).
local function PointerZones()
  Ptr.begin()
  Ptr.rect(G.BX, G.PY, G.LX + G.SX0 - G.BX - 8, G.PH, "prev")
  local rx = PageX(1) + G.SX0 + (G.COLS - 1) * G.SDX + G.SW + 8
  Ptr.rect(rx, G.PY, G.BX + G.BW - rx, G.PH, "next")
  for k = 0, N_SLOTS - 1 do
    if slot_pos[k] ~= nil then
      local x, y = SlotXY(k)
      Ptr.rect(x, y, G.SW, G.SH, k)
    end
  end
  for t = 0, Tabs.N_TABS - 1 do
    Ptr.rect(Tabs.tab_x(t) - Tabs.TAB_W / 2, G.IY + Tabs.TAB_Y - Tabs.TAB_H / 2, Tabs.TAB_W, Tabs.TAB_H, "tab" .. t)
  end
end

local function DrawSide(side)
  local p = 2 * spread + side
  local rows = PageRows(p)
  local h = 0
  for r = 0, G.ROWS - 1 do
    local row = rows and rows[r] or nil
    local row_top = G.ROW0 + r * G.ROW_H
    for c = 0, G.COLS - 1 do
      local k = side * PER_PAGE + r * G.COLS + c
      local e = nil
      slot_pos[k] = nil
      if row ~= nil and row.kind == 2 and c < row.n then
        slot_pos[k] = row.first + c
        e = Entry(row.first + c)
      end
      DrawSlot(k, e)
    end
    if row ~= nil and row.kind == 1 and h < HDR_PER_PAGE then
      DrawHeader(side, h, row_top, row)
      h = h + 1
    end
  end
  for k = h, HDR_PER_PAGE - 1 do
    DrawHeader(side, k, 0, nil)
  end
  if rows ~= nil then
    SetText(T_PAGE0 + side, tostring(p + 1), PageX(side) + G.PW / 2 - 8 * #tostring(p + 1) * G.TXT_S_PAGE, G.PNY, G.TXT_S_PAGE)
    SetText(T_GLYPH0 + side, side == 0 and "<CMD_FUNCL1>" or "<CMD_FUNCR1>", PageX(side) + G.PW / 2 + (side == 0 and -(PILL_HALF_W + PILL_GAP + GLYPH_W) or PILL_HALF_W + PILL_GAP), G.PNY, G.TXT_S_PAGE)
  else
    SetText(T_PAGE0 + side, nil)
    SetText(T_GLYPH0 + side, nil)
  end
  PointerZones()
end

local function SlotOf(pos)
  for k = 0, N_SLOTS - 1 do
    if slot_pos[k] == pos then
      return k
    end
  end
  return nil
end

-- The selection glow; it pulses (3 % of its size, 60 frames a breath) on the loader (VRFW.layer_pulse), with no write
-- of this script per Step.
local GLOW_PULSE = "inarogue_album.glow"
local function ShowGlow()
  local k = SlotOf(sel)
  local pulse = VRFW.layer_pulse
  if k == nil or flip ~= nil then
    if pulse ~= nil then pulse.stop(GLOW_PULSE) end
    SetQuad(L_OVER, OVER_GLOW, nil)
    return
  end
  local x, y = SlotXY(k)          -- the selection frame surrounds the card (below the number tab)
  SetQuad(L_OVER, OVER_GLOW, TEX, "rogue_album_glow", x + G.SW / 2, y + G.STRIP + (G.SH - G.STRIP) / 2, G.GLOW_W, G.GLOW_H)
  if pulse ~= nil then
    pulse.start(GLOW_PULSE, L_OVER, OVER_GLOW, {width = G.GLOW_W / G.Q, height = G.GLOW_H / G.Q, amplitude = 0.03,
      period = 60, curve = "sine"})
  end
end

local function UpdateGuideLine()
  local t
  if not has_loader then
    t = T(TXT.no_loader)
  elseif tab == Tabs.TAB_ITEMS then
    local e = Current()
    t = e ~= nil and e.owned and e.desc ~= "" and e.desc or T(TXT.items_hint)
  elseif tab == Tabs.TAB_TEAMS then
    t = VRFW.text_fold.fill_template(T(TXT.teams_guide), book.owned, book.total, Pct(book.owned, book.total))
  else
    t = VRFW.text_fold.fill_template(T(TXT.guide), book.owned, book.total, Pct(book.owned, book.total))
  end
  funcLuaMenuCommand(C.TEXT, L_GUIDE_LINE, NODE_GUIDE, t, 0)
end

local function UpdateButtonGuide()
  local texts, icons, offs, cmds = {TXT.tab[1]}, {Tabs.I_FUNC3}, {0}, {Tabs.K_FUNC3}
  if tab == Tabs.TAB_PLAYERS then
    table.insert(texts, 1, G_SORT)
    table.insert(icons, 1, I_FUNC2)
    table.insert(offs, 1, 0)
    table.insert(cmds, 1, K_FUNC2)
    if TEAM_ORDERS[order] then
      texts[#texts + 1], icons[#icons + 1], offs[#offs + 1], cmds[#cmds + 1] = G_TEAM, I_R2, 0, K_R2
    end
  else
    texts[#texts + 1], icons[#icons + 1], offs[#offs + 1], cmds[#cmds + 1] = TXT.section[1], I_R2, 0, K_R2
  end
  funcLuaMenuCommand(VRFW.commands.GUIDE_TEXTS, MENU, L_BTN_GUIDE, texts, icons, offs, {}, {})
  funcLuaMenuCommand(VRFW.commands.GUIDE_KEYS, MENU, L_BTN_GUIDE, cmds)
  funcLuaMenuCommand(C.GUIDE_OPT, MENU, L_BTN_GUIDE, false)
end

local function InfoText(i, s, dx, dy, scale)
  SetText(T_INFO0 + i, s, G.IX + dx, G.IY + dy, scale)
end

local function InfoQuad(inst, tex, sprite, dx, dy, w, h)
  if tex == nil then
    SetQuad(L_INFO, inst, nil)
    return
  end
  SetQuad(L_INFO, inst, tex, sprite, G.IX + dx, G.IY + dy, w, h)
end

-- Returns the estimated width (px) of `s` at text scale `scale`.
local function TextW(s, scale)
  local w = 0
  for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    w = w + (#ch >= 3 and 1.0 or 0.56)
  end
  return w * G.TXT_EM * scale
end

-- Sets a centred text instance.
local function InfoTextC(i, s, cx, cy, scale)
  InfoText(i, s, cx - TextW(s, scale) / 2, cy, scale)
end

local function Label(t)
  return (T(t):gsub("%s*[:：]?%s*{1}%s*", ""))
end

-- Draws a data box.
local function Box(il, iv, label, value, cx, cy, vscale)
  InfoTextC(il, label, cx, cy + G.I_LBL_DY, G.TXT_S_ILBL)
  InfoTextC(iv, value, cx, cy + G.I_NUM_DY, vscale)
end

-- Returns the x of a tab button at the foot of the info page.
function Tabs.tab_x(t)
  return G.IX + G.IW / 2 + (t - 1) * Tabs.TAB_DX
end

function Tabs.draw_tabs()
  local y = G.IY + Tabs.TAB_Y
  for t = 0, Tabs.N_TABS - 1 do
    local x = Tabs.tab_x(t)
    SetQuad(L_PLATE, Tabs.PLATE_TAB0 + t, TEX, "rogue_album_plate", x, y, Tabs.TAB_W, Tabs.TAB_H)
    local label = T(TXT.tabs[t + 1])
    SetText(Tabs.T_TAB0 + t, label, x - TextW(label, Tabs.TXT_S_TAB) / 2, y, Tabs.TXT_S_TAB)
  end
  SetQuad(L_PLATE, Tabs.PLATE_TAB_ON, TEX, "rogue_album_glow", Tabs.tab_x(tab), y, Tabs.TAB_W + 2 * Tabs.TAB_ON_PAD, Tabs.TAB_H + 2 * Tabs.TAB_ON_PAD)
end

-- Fills the info card of an item or team (Objetos / Equipos).
function Tabs.fill_collection_info(e, at, Unknown, Missing, Boxes)
  local function Box3(l1, v1, l2, v2, l3, v3, l4, v4, l5, v5)
    Box(I.COST, I.COST_N, l1, v1, G.IW / 2 - G.I_R1_DX, G.I_ROW_Y, G.TXT_S_INUM)
    Box(I.GAMES, I.GAMES_N, l2, v2, G.IW / 2, G.I_ROW_Y, G.TXT_S_INUM)
    Box(I.GOALS, I.GOALS_N, l3, v3, G.IW / 2 + G.I_R1_DX, G.I_ROW_Y, G.TXT_S_INUM)
    Box(I.GOT, I.GOT_N, l4, v4, G.IW / 2 - G.I_R2_DX, G.I_ROW2_Y, G.TXT_S_IVAL)
    Box(I.SRC, I.SRC_N, l5, v5, G.IW / 2 + G.I_R2_DX, G.I_ROW2_Y, G.TXT_S_IVAL)
  end
  local items = tab == Tabs.TAB_ITEMS
  local labels = items and {T(TXT.price), T(TXT.max_level), T(TXT.times), T(TXT.first_time), T(TXT.rarity_label)}
                       or {T(TXT.wins), T(TXT.matches), T(TXT.best_phase), T(TXT.first_met), T(TXT.team_type)}
  emb_pending[L_INFO .. ":" .. INFO_MISSING] = nil
  SetQuad(L_PLATE, Tabs.PLATE_BIG_BACK, nil)
  if e == nil or not e.owned then
    InfoTextC(I.TITLE, Unknown(), G.IW / 2, G.I_NAME_Y, G.TXT_S_ITITLE)
    Missing(true)
    Unknown(INFO_ELEM, 1)
    Unknown(INFO_POS, 2)
    Unknown(INFO_CLUB, 3)
    Box3(labels[1], "?", labels[2], "?", labels[3], "?", labels[4], "?", labels[5], "?")
    return
  end
  InfoTextC(I.TITLE, e.name, G.IW / 2, G.I_NAME_Y, G.TXT_S_ITITLE)
  local tier = Tier(e)
  if items then
    SetQuad(L_PLATE, Tabs.PLATE_BIG_BACK, TEX_RARITY, string.format("rogue_card_base_%02d", tier), G.IX + G.I_CARD_X,
            G.IY + G.I_CARD_Y, Tabs.BIG_BACK_W, Tabs.BIG_BACK_H)
  end
  local mark = string.format("rogue_mark_%02d", tier)
  if items then
    Tabs.atlas_quad(L_INFO, INFO_MISSING, e.icon_atlas, CRC32(e.icon), G.IX + G.I_CARD_X, G.IY + G.I_CARD_Y, Tabs.BIG_ICON_S, Tabs.BIG_ICON_S)
    if e.arch1 ~= "" then
      InfoQuad(INFO_ELEM, Tabs.TEX_ARCH, e.arch1, at[1][1], at[1][2], Tabs.ARCH_S, Tabs.ARCH_S)
    else
      InfoQuad(INFO_ELEM, nil)
    end
    if e.arch2 ~= "" then
      InfoQuad(INFO_POS, Tabs.TEX_ARCH, e.arch2, at[2][1], at[2][2], Tabs.ARCH_S, Tabs.ARCH_S)
    else
      InfoQuad(INFO_POS, nil)
    end
    InfoQuad(INFO_CLUB, nil)
    Box3(labels[1], tostring(e.price), labels[2], tostring(e.max_level), labels[3], tostring(e.count), labels[4],
         DateText(e.first), labels[5], e.rarity_name or "-")
    return
  end
  Tabs.team_crest(L_INFO, INFO_MISSING, e.emblem, G.IX + G.I_CARD_X, G.IY + G.I_CARD_Y, Tabs.BIG_BADGE_S, Tabs.BIG_BADGE_S)
  InfoQuad(INFO_ELEM, TEX_RARITY, mark, at[1][1], at[1][2], 76, 48)
  InfoQuad(INFO_POS, nil)
  InfoQuad(INFO_CLUB, nil)
  local kind = TXT.team_kinds[e.kind]
  Box3(labels[1], tostring(e.beaten), labels[2], tostring(e.met), labels[3], e.best > 0 and tostring(e.best) or "-",
       labels[4], DateText(e.first), labels[5], kind ~= nil and T(kind) or "-")
end

local function FillInfo()
  local e = Current()
  SetQuad(L_INFO_BG, 0, TEX, "rogue_album_info", G.IX + G.IW / 2, G.IY + G.IH / 2, G.IW, G.IH)
  Tabs.draw_tabs()
  for k = 0, N_INFO_TEXT - 1 do
    SetText(T_INFO0 + k, nil)
  end
  -- Round 5 positions.
  local at = {{G.I_GX1, G.I_GY1}, {G.I_GX2, G.I_GY1}, {G.I_GX1, G.I_GY2}}     -- element, position, club
  local ol = 2 * G.I_OL
  SetQuad(L_PLATE, PLATE_OL_ELEM, nil)
  SetQuad(L_PLATE, PLATE_OL_POS, nil)
  local function Unknown(inst, k)
    emb_pending[L_INFO .. ":" .. inst] = nil
    InfoQuad(inst, TEX, "rogue_album_unknown", at[k][1], at[k][2], G.I_UNK_S, G.I_UNK_S)
  end
  local function Missing(on)
    if on then
      InfoQuad(INFO_MISSING, TEX, "rogue_album_card_missing", G.I_CARD_X, G.I_CARD_Y, G.CARD_W * G.PANEL_S, G.CARD_H * G.PANEL_S)
    else
      InfoQuad(INFO_MISSING, nil)
    end
  end
  local tier = e ~= nil and Tier(e) or 1
  InfoQuad(INFO_BANNER, TEX_RARITY, string.format("rogue_banner_%02d", tier), G.IW / 2, G.I_NAME_Y, G.I_NAME_W, G.I_NAME_H)
  local c = G.IW / 2
  local function Boxes(cost, runs, goals, date, src)
    Box(I.COST, I.COST_N, Label(TXT.cost), cost, c - G.I_R1_DX, G.I_ROW_Y, G.TXT_S_INUM)
    Box(I.GAMES, I.GAMES_N, Label(TXT.games), runs, c, G.I_ROW_Y, G.TXT_S_INUM)
    Box(I.GOALS, I.GOALS_N, Label(TXT.goals), goals, c + G.I_R1_DX, G.I_ROW_Y, G.TXT_S_INUM)
    Box(I.GOT, I.GOT_N, T(TXT.obtained), date, c - G.I_R2_DX, G.I_ROW2_Y, G.TXT_S_IVAL)
    Box(I.SRC, I.SRC_N, T(TXT.source), src, c + G.I_R2_DX, G.I_ROW2_Y, G.TXT_S_IVAL)
  end
  Box(I.NUM, I.NUM_N, Label(TXT.number), e ~= nil and tostring(e.number) or "?", G.I_GX2, G.I_GY2, G.TXT_S_INUM)
  if tab ~= Tabs.TAB_PLAYERS then
    SetCard(PANEL, nil)
    Tabs.fill_collection_info(e, at, Unknown, Missing, Boxes)
    return
  end
  if e == nil or not e.owned then
    InfoTextC(I.TITLE, Unknown(), G.IW / 2, G.I_NAME_Y, G.TXT_S_ITITLE)
    Missing(true)
    Unknown(INFO_ELEM, 1)
    Unknown(INFO_POS, 2)
    Unknown(INFO_CLUB, 3)
    Boxes("?", "?", "?", "?", "?")
    SetCard(PANEL, nil)
    return
  end
  InfoTextC(I.TITLE, e.name, G.IW / 2, G.I_NAME_Y, G.TXT_S_ITITLE)   -- only the name, centred (round 5)
  local ps, es = POS_SPRITE[e.position], ELEM_SPRITE[e.element]
  if es ~= nil then
    SetQuad(L_PLATE, PLATE_OL_ELEM, TEX, "rogue_album_ol_elem", G.IX + at[1][1], G.IY + at[1][2], G.I_ELEM_S + ol, G.I_ELEM_S + ol)
    InfoQuad(INFO_ELEM, VRFW.chara_icons.ELEMENT_TEX, es, at[1][1], at[1][2], G.I_ELEM_S, G.I_ELEM_S)
  else
    Unknown(INFO_ELEM, 1)
  end
  if ps ~= nil then
    SetQuad(L_PLATE, PLATE_OL_POS, TEX, "rogue_album_ol_pos", G.IX + at[2][1], G.IY + at[2][2], G.I_POS_W + ol, G.I_POS_H + ol)
    InfoQuad(INFO_POS, VRFW.atlases.POSITION_ICONS, ps, at[2][1], at[2][2], G.I_POS_W, G.I_POS_H)
  else
    Unknown(INFO_POS, 2)
  end
  EmblemQuad(L_INFO, INFO_CLUB, e.club, G.IX + at[3][1], G.IY + at[3][2], G.I_CLUB_S, G.I_CLUB_S)
  local src = TXT.src[e.source]
  if e.real then
    Boxes(tostring(e.cost), tostring(e.runs), tostring(e.goals), DateText(e.added), src ~= nil and T(src) or "-")
  else
    Boxes(tostring(e.cost), "-", "-", "-", "-")
  end
  Missing(false)
  SetCard(PANEL, e)
end

local function DrawBook()
  SetQuad(L_BOOK, 0, TEX, "rogue_album_book", G.BX + G.BW / 2, G.BY + G.BH / 2, G.BW, G.BH)
  DrawSide(0)
  DrawSide(1)
  ShowGlow()
  UpdateGuideLine()
  FillInfo()
end

-- the spread of list position pos
local function SpreadOf(pos)
  local p
  if tab ~= Tabs.TAB_PLAYERS then
    p = Int((Call(RL.COLLECTION, 5, tab, pos)))
  else
    p = Int((Call(RL.ALBUM, 10, order, pos)))
  end
  return math.max(0, math.floor(p / 2))
end

local function Select(pos, sound)
  if pos == nil or pos < 0 or pos >= book.count then
    return
  end
  sel = pos
  if sound then
    funcLuaCommand(C.SE, SE_OK)
  end
  ShowGlow()
  UpdateGuideLine()
  FillInfo()
end

-- page turn to spread `target` (dir +1 forward / -1 back), then select `pos`
local function TurnTo(target, pos)
  local last = math.max(0, math.floor((book.pages - 1) / 2))
  target = math.max(0, math.min(last, target))
  if target == spread then
    Select(pos, true)
    return
  end
  local dir = target > spread and 1 or -1
  spread = target
  flip = {frame = 0, dir = dir, sel = pos}
  funcLuaCommand(C.SE, SE_PAGE)
  DrawSide(dir > 0 and 1 or 0)
  ShowGlow()
end

local function FlipStep()
  local fl = flip
  fl.frame = fl.frame + 1
  local t = fl.frame / G.FLIP_FRAMES
  if t >= 1 then
    SetQuad(L_LEAF, 0, nil)
    SetQuad(L_OVER, OVER_SHADOW, nil)
    flip = nil
    DrawSide(fl.dir > 0 and 0 or 1)    -- the leaf has landed: the other page shows the new spread too
    sel = -1
    Select(fl.sel, false)
    return
  end
  local f = math.cos(t * math.pi)
  local w = math.max(2, G.PW * math.abs(f))
  local lift = 10 * math.sin(t * math.pi)
  local on_start = f > 0                -- still over the page it left
  local right = (fl.dir > 0) == on_start
  local x = right and (G.SPINE + w / 2) or (G.SPINE - w / 2)
  SetQuad(L_LEAF, 0, TEX, right and "rogue_album_leaf_r" or "rogue_album_leaf_l", x, G.PY + G.PH / 2, w, G.PH + 2 * lift)
  local sw = 90 * math.sin(t * math.pi)
  if sw > 2 then
    if right then
      SetQuad(L_OVER, OVER_SHADOW, TEX, "rogue_album_shadow", G.SPINE + w + sw / 2, G.PY + G.PH / 2, sw, G.PH)
    else
      SetQuad(L_OVER, OVER_SHADOW, TEX, "rogue_album_shadow_l", G.SPINE - w - sw / 2, G.PY + G.PH / 2, sw, G.PH)
    end
  else
    SetQuad(L_OVER, OVER_SHADOW, nil)
  end
end

local function FirstOnSpread(s)
  for side = 0, 1 do
    local rows = PageRows(2 * s + side)
    if rows ~= nil then
      for r = 0, G.ROWS - 1 do
        if rows[r].kind == 2 then
          return rows[r].first
        end
      end
    end
  end
  return -1
end

local function MoveBy(delta)
  if book.count == 0 or sel < 0 then
    return
  end
  local new = sel + delta
  if new < 0 or new >= book.count then
    return
  end
  local s = SpreadOf(new)
  if s ~= spread then
    TurnTo(s, new)
  else
    Select(new, true)
  end
end

-- Moves the focus up or down.
-- the list position of page p's first cell (last = true: its last cell), nil when the page has no cell
local function PageCell(p, last)
  local rows = PageRows(p)
  if rows == nil then
    return nil
  end
  local a, b, step = 0, G.ROWS - 1, 1
  if last then
    a, b, step = b, a, -1
  end
  for r = a, b, step do
    local row = rows[r]
    if row.kind == 2 and row.n > 0 then
      return last and (row.first + row.n - 1) or row.first
    end
  end
  return nil
end

-- Up / Down past a page's edge, as the BasicQOL album (owner 2026-12-09): Down to the next page's first cell, Up to the
-- previous page's last cell (the other page of the spread, else the spread turned to), wrapping from the last page to
-- the first and back; pages with no cell are passed over. One page with cells: the error sound.
local function MoveAcrossPage(side, dir)
  local here = 2 * spread + side
  for step = 1, book.pages - 1 do
    local p = (here + dir * step) % book.pages
    local pos = PageCell(p, dir < 0)
    if pos ~= nil then
      TurnTo(math.floor(p / 2), pos)
      return
    end
  end
  funcLuaCommand(C.SE, SE_ERROR)
end

local function MoveVert(dir)
  local k = SlotOf(sel)
  if k == nil then
    return
  end
  local side = math.floor(k / PER_PAGE)
  local r, c = math.floor((k % PER_PAGE) / G.COLS), k % G.COLS
  r = r + dir
  while r >= 0 and r < G.ROWS do
    local best = nil
    for cc = c, 0, -1 do         -- the same column, else the nearest one to its left (short rows)
      local pos = slot_pos[side * PER_PAGE + r * G.COLS + cc]
      if pos ~= nil then
        best = pos
        break
      end
    end
    if best ~= nil then
      Select(best, true)
      return
    end
    r = r + dir
  end
  MoveAcrossPage(side, dir)
end

local function Page(dir)
  if book.count == 0 then
    return
  end
  local last = math.max(0, math.floor((book.pages - 1) / 2))
  local target = math.max(0, math.min(last, spread + dir))
  if target == spread then
    return
  end
  TurnTo(target, FirstOnSpread(target))
end

local function Group(dir)
  if book.count == 0 or sel < 0 then
    return
  end
  local j
  if tab ~= Tabs.TAB_PLAYERS then
    j = Call(RL.COLLECTION, 4, tab, sel, dir)
  else
    j = Call(RL.ALBUM, 5, sel, order, dir)
  end
  if type(j) ~= "number" then
    return
  end
  j = math.max(0, math.min(book.count - 1, Int(j)))
  if j == sel then
    return
  end
  TurnTo(SpreadOf(j), j)
end

local function Sort()
  if tab ~= Tabs.TAB_PLAYERS then
    return                        -- Objetos / Equipos have one order
  end
  local cur = Current()
  local at = 1
  for k, o in ipairs(SORT_CYCLE) do
    if o == order then
      at = k
    end
  end
  order = SORT_CYCLE[at % #SORT_CYCLE + 1]
  Log("album order", order)
  funcLuaCommand(C.SE, SE_OK)
  ReadBook()
  sel = book.count > 0 and 0 or -1
  if cur ~= nil and book.count > 0 then
    local k = Call(RL.ALBUM, 6, cur.param, order)
    if type(k) == "number" and k >= 0 and k < book.count then
      sel = Int(k)
    end
  end
  spread = sel >= 0 and SpreadOf(sel) or 0
  DrawBook()
  UpdateButtonGuide()
end

function Tabs.switch_tab(to)
  to = to % Tabs.N_TABS
  if to == tab then
    return
  end
  tab_place[tab] = {spread = spread, sel = sel}
  tab = to
  Log("album tab", tab)
  funcLuaCommand(C.SE, SE_OK)
  ReadBook()
  local at = tab_place[tab]
  sel = book.count > 0 and 0 or -1
  if at ~= nil and at.sel >= 0 and at.sel < book.count then
    sel = at.sel
  end
  spread = sel >= 0 and SpreadOf(sel) or 0
  emb_pending = {}
  DrawBook()
  UpdateButtonGuide()
end

local function Close(result)
  closing = true
  VRFW.param.clear(KEY_RESULT)
  VRFW.param.set(KEY_RESULT, result)
  VRFW.menu_input.set(MENU, false)
  funcLuaCommand(C.CLOSE_MENU, MENU)
end

local function OpenBookLayers()
  for layer, n in pairs(BOOK_LAYERS) do
    for i = 0, n - 1 do
      funcLuaMenuCommand(C.OPEN_LAYER, layer, i)
    end
  end
end

function OnInit()
  VRFW.param.clear(KEY_RESULT)
  funcLuaMenuCommand(C.LOAD_TEX, TEX)
  funcLuaMenuCommand(C.LOAD_TEX, TEX_RARITY)
  funcLuaMenuCommand(C.LOAD_TEX, VRFW.atlases.VS_ROUTE_EMBLEMS)
  funcLuaMenuCommand(C.LOAD_TEX, VRFW.atlases.POSITION_ICONS)
  funcLuaMenuCommand(C.LOAD_TEX, VRFW.chara_icons.ELEMENT_TEX)
  funcLuaMenuCommand(C.LOAD_TEX, Tabs.TEX_ARCH)
  order, spread, sel, flip = 0, 0, -1, nil
  tab, tab_place = Tabs.TAB_PLAYERS, {}
  closing, ready = false, false
  open_guard = VRFW.key_repeat.wait(20)
  ReadBook()
  if book.count > 0 then
    sel = 0
  end
  Log("open", has_loader, "pages", book.pages, "cards", book.count, "owned", book.owned, "of", book.total)
end

--@lib victoryroaddeluxe_inarogue_screen.lua#Header
--@lib victoryroaddeluxe_inarogue_screen.lua#RowAnchor

function OnSetupLayer(a1, a2)
  if a1 == L_HEADER then
    SetupRogueHeader(a1)
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, a1, VRFW.crc32("#/menu/220_img/rogue/rogue_mode.g4tx"), @crc:rogue_mode_plate@ --[[INAROGUE's phoenix plate]], @crc:mode_base01@, 0, 0)
    funcLuaMenuCommand(C.TEXT, a1, @crc:_text_sub_title02@, T(TXT.title))
    OpenBookLayers()
  elseif a1 == L_ROW then
    BlankRowAnchor(a1, a2)
  elseif a1 == L_WINBASE then
    funcLuaMenuCommand(C.MESH_VISIBLE, a1, N_ARROW, false, 0)
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, 0, WIN_LABEL, true)
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, 0, CARD_LABEL, true)
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, 0, MARK_LABEL, true)
    for k = 1, N_SLOTS do
      funcLuaMenuCommand(C.ATTACH_TRACE, a1, 0, CRC32(string.format("inarogue_album_grid%02d", k)), true)
    end
    funcLuaMenuCommand(C.OPEN_LAYER, L_WIN, 0)
    funcLuaMenuCommand(C.OPEN_LAYER, L_NEW, 0)
    for k = 0, N_SLOTS do
      funcLuaMenuCommand(C.OPEN_LAYER, L_CARD, k)
    end
  elseif a1 == L_WIN and a2 == 0 then
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_WIN, 0, false)
  elseif a1 == L_NEW then
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, false)
  elseif a1 == L_CARD then
    if scene.card[a2] == nil then
      funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, false)
    end
  elseif a1 == L_TEXT then
    ApplyText(a2)
  elseif BOOK_LAYERS[a1] ~= nil then
    ApplyQuad(a1, a2)
  elseif a1 == L_GUIDE_LINE then
    UpdateGuideLine()
  end
end

function OnOpenLayer(a1, a2)
  if a1 == L_ROW and a2 == 0 then
    funcLuaMenuCommand(C.OPEN_LAYER, L_CURSOR, 0)
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_CURSOR, 0, false)
    funcLuaMenuCommand(C.FOCUS_ENABLE, a1, true)
    funcLuaMenuCommand(VRFW.commands.FOCUS_COUNT, a1, 1)
    funcLuaMenuCommand(VRFW.commands.FOCUS_MOVE, a1, 0)
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, 0, CUR, false)
    funcLuaMenuCommand(C.POS, a1, -4000, 4000, 0, 0)   -- the anchor never shows (off screen, meshes hidden)
    spread = sel >= 0 and SpreadOf(sel) or 0
    DrawBook()
    UpdateButtonGuide()
    Ptr.reset()
    ready = true
    if funcLuaCommand(VRFW.commands.FADE_DONE) then
      funcLuaCommand(VRFW.commands.FADE, 0, 0.3)
    end
  elseif a1 == L_CARD then
    NameSetting_CharaCardForSoccer(a1, a2)
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, CARD_CURSOR, false)
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, CARD_CURSOR2, false)
    card_ready[a2] = true
    ApplyCard(a2)
  elseif a1 == L_CURSOR then
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, false)
  elseif a1 == L_TEXT then
    ApplyText(a2)
  elseif BOOK_LAYERS[a1] ~= nil then
    ApplyQuad(a1, a2)
  elseif a1 == L_GUIDE_LINE then
    UpdateGuideLine()
  end
end

function OnChangeFocus(a1, a2)
end

function OnDecideFocus(a1, a2)
end

-- MENU_CMD_INFO CMD_FUNCTION ids of the anchor row (rogue_album_book_build.py ROW_FUNCTIONS)
local FN_SET = {}
for _, v in pairs(FN) do
  FN_SET[v] = true
end

function OnFunction(a1, a2)
  if not ready then
    return 1
  end
  local id = FN_SET[a1] and a1 or a2
  if not FN_SET[id] then
    return
  end
  if flip ~= nil then
    return 1                      -- a page is turning
  end
  if id == FN.UP then
    MoveVert(-1)
  elseif id == FN.DOWN then
    MoveVert(1)
  elseif id == FN.LEFT then
    MoveBy(-1)
  elseif id == FN.RIGHT then
    MoveBy(1)
  elseif id == FN.PAGE_PREV then
    Page(-1)
  elseif id == FN.PAGE_NEXT then
    Page(1)
  elseif id == FN.TEAM_PREV then
    Group(-1)
  elseif id == FN.TEAM_NEXT then
    Group(1)
  elseif id == FN.SORT then
    Sort()
  elseif id == FN.TAB_NEXT then
    Tabs.switch_tab(tab + 1)
  end
  return 1
end

function OnEnter(a1, a2)
  if a1 == L_BTN or a1 == L_RET then
    return 1
  end
end

function OnBack(a1)
  if not ready or not open_guard:over() then
    return 1                      -- the opening input (see open_guard)
  end
  funcLuaCommand(C.SE, SE_BACK)
  Close(0)
  return 1
end

-- Polls the pointer over the zones the last drawn spread declared (PointerZones).
local function PollPointer()
  local ev = Ptr.poll()
  if flip ~= nil or closing or not ready or not open_guard:over() then
    return
  end
  if type(ev.hover) == "number" and slot_pos[ev.hover] ~= nil and slot_pos[ev.hover] ~= sel then
    Select(slot_pos[ev.hover], true)
  end
  if ev.click == "prev" or ev.wheel == -1 then
    Page(-1)
  elseif ev.click == "next" or ev.wheel == 1 then
    Page(1)
  elseif type(ev.click) == "string" and ev.click:sub(1, 3) == "tab" then
    Tabs.switch_tab(tonumber(ev.click:sub(4)) or tab)
  end
end

local step_error_logged = false

local function StepPoll(fn)
  local ok, err = pcall(fn)
  if not ok and not step_error_logged then
    step_error_logged = true
    Log("step error", tostring(err))
  end
end

-- frame-calls: own screen: polls the pointer on input news (VRFW.pointer); the selection glow pulses on the loader
-- (VRFW.layer_pulse), the card flip animates while it runs.
function Step()
  -- The open guard counts down first.
  if ready then
    open_guard:start()
  end
  if ready then
    StepPoll(PollPointer)
  end
  if flip ~= nil and not closing then
    FlipStep()
  end
end
