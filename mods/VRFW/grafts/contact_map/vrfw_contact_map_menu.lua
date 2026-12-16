-- vrfw_contact_map_menu (plain Lua 5.2 source)
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")   -- header helpers (soccer top inc) + general window inc
INCLUDE("LUA_SOCCER_COMMON")                  -- the panel's status plate (UpdateCharaStatusPlateInfoByCharaParamId)
INCLUDE("LUA_SOCCER_FORMATION_MENU_INC")

local MENU = @crc:vrfw_contact_map_menu@
local KEY_SET = @crc:vrfw_contact_set@        -- crc32("vrfw_contact_set"): parameter in, the set
local KEY_RESULT = 1506951015
local KEY_PARENT = @crc:vrfw_contact_parent@
-- Text key crc32("vrfw_contact_game") (3811836272).
local OWNER = "VRFW"

-- Text keys.
local T = {
  REQ_SIGN = 2161724870, REQ_GET = 2154068131,   -- vrfw_cm_req_sign "Sign {1}" / vrfw_cm_req_get "Get {1}"
  SHOP_BTN = 3501672787, COUNT = 3593287085, LEVEL_PRICE = 3823326167, REQ_PLAYER = 14895046, REQ_ITEM = 12384550,
  NO_REQ = 1749383623, STATE_READY = 435451300, STATE_MISSING = 2934530415, STATE_DONE = 525534213,
  STATE_LOCKED = 2100392169, GATE = 4291389286, GATE_DONE = 4040265050, OPEN_TILE = 919875809, START = 3431801920,
  ASK = 940992270, JOINED = 1584734803, NEED_PRICE = 3071106297, NEED_REQS = 2477148030, BANK_FULL = 3014680302,
  OWNED = 1749033698, FAILED = 2500036647, SHOP_ROW = 30181753, SHOP_ASK = 3990525250, SHOP_BOUGHT = 3271124074,
  SHOP_EMPTY = 877398782, BAG_FULL = 2728655910, ZONE_HINT = 1603344950, UNKNOWN = 3326508568,
  -- Text keys of the special requirements.
  REQ_TEAM_LEVEL = 1040602938, REQ_ELEM = 1482667094, REQ_WINS = 3179220225, REQ_GOALS = 4013490541,
  REQ_BEAT = 3395213988,
  TEAMS_NONE = 239112625,
  SOLD_AT = 1992691150,
  GO = 2207531302, CLOSE = 1089859595,
  GO_HINT = 4001254672,                            -- vrfw_cm_go_hint (a ghost's card: Accept opens his home page)
  REQ_PAY = 2211476719,
  REQ_TITLE = 53176105,                            -- vrfw_cm_req_title "Requirements" (the requirement card's header)
  REQ_COUNT = 2915326752,
  -- Short plate names of the counted requirements (their numbers are the plate's have and need).
  REQ_SHORT = {team_level = 559733864, element = 3410057724, position = 3410057724, wins = 3355883171,
               goals = 2743560636},
  REQ_PLAYER_LEVEL = 4185569193, REQ_BEAT_MORE = 1292820146,
  TRIAL = {@crc:vrfw_cm_trial_hold@, @crc:vrfw_cm_trial_goals@, @crc:vrfw_cm_trial_steals@},   -- vrfw_cm_trial_hold / _goals / _steals (by the objective's kind)
  TRIAL_BTN = 3837556680, TRIAL_ASK = 3654396889, TRIAL_FAIL = 3650311168, TRIAL_PASSED = 2195445266,
  RELEASE_BTN = 1399328150, RELEASE_Q = 3291638255, RELEASE_DONE = 3288151915, RELEASE_FAIL = 1442315401,
  RELEASE_BUSY = 474644034,
  ELEM = {@crc:vrfw_cm_elem_1@, @crc:vrfw_cm_elem_2@, @crc:vrfw_cm_elem_3@, @crc:vrfw_cm_elem_4@, @crc:vrfw_cm_elem_5@}, POS = {@crc:vrfw_cm_pos_1@, @crc:vrfw_cm_pos_2@, @crc:vrfw_cm_pos_3@, @crc:vrfw_cm_pos_4@},
  VIEW_MARK = 2320547439,                          -- vrfw_reveal_all_mark "VIEW MODE" (config [debug] reveal_all)
  STORY_ONLY = 3991482902,
}
local MARK_ON, MARK_OFF = "[$gaiji_check01_on] ", "[$gaiji_check01_off] "   -- the office's requirement marks

local L_ROW = @crc:save01_02_list_item@        -- save01_02_list_item (1 instance: the input anchor, off screen)
local L_HEADER = @crc:mainmenu90_01_header@      
local L_GUIDE_LINE = @crc:mainmenu90_05_content_guide_line01@ 
local L_CURSOR = @crc:cmn05_01_cursor@     -- cmn05_01_cursor (hidden: the ring is the cursor)
local L_BTN_GUIDE = @crc:mainmenu01_06_base_button_guide@  
local L_BTN = @crc:mainmenu01_07_button_guide@           
local L_RET = @crc:mainmenu01_10_return_arrow_button_guide@        
local L_RETAIL_BG = @crc:mainmenu90_00_background@
local L_BACK = 707542725
local L_ZONEART = 1849226512
local L_LINE = 2532723460       -- vrfw_cm_line    x210 (453) links
local L_TILE = 829249270
local L_FACE = 1123452053       -- vrfw_cm_face    x60  (457) faces
local L_TAG = 1404648045        -- vrfw_cm_tag     x70  (458) check / padlock badges, card borders
local L_UI = 302224576          -- vrfw_cm_ui      x8   (459) 0 ring, 1-2 page arrows
local L_CARD = 1375102753
local L_PANEL = 4049183424
local L_MODEL = 2220950294
local L_SHADOW = @crc:mainmenu01_08_chara_3d_shadow@
local L_STATUS = 561386529
-- (the player's header as the green ROW of the team screens, not the shop's two-row block)
local L_PPROW = 1844915256      -- soccer11_04_formation_chara_status (team_dock_menu's header plate)
local L_SLANT = 3210151533      -- vrfw_cm_slant (soccer11_04_universe_chara_stasus: the band only)
local L_ICON = 578213417        -- vrfw_cm_icon    x1   (461) the card's face
local L_TITLE = 2025982372      -- vrfw_cm_title   x10  (551) list rows' text
local L_CARDTXT = 1541069194    -- vrfw_cm_cardtxt x4   (551) the card's lines
local L_REQ = 3347854986
local L_REQOK = 1997209491      -- vrfw_cm_reqok   x4   (463) their met / unmet badges
-- vrfw_cm_req also holds 7-10, the plates' bar fills.
local L_BUST = 4140378829      -- vrfw_cm_bust     x162 (457) player busts: the game's miniface + kit
local L_BUSTICON = 2593122072  -- vrfw_cm_busticon x1   (461) the card's player bust
-- Sizes of the pools (tiles vanished while moving on a network).
local N = {LINE = 210, TILE = 200, FACE = 60, BUST = 162, TAG = 70, UI = 8, TITLE = 20, CARDTXT = 12, REQ = 5,
           CARD_BUSTS = 4, full = false}
local BUST = {
  MESH = @crc:_icon_chr_dmy_l01@ --[[_icon_chr_dmy_l01]], TEX = 21929195 --[[icon_chr_dmy_l01]], NAME = 170976702 --[[_text_chr01]],
  RH = 156, OX = 59, OY = 11,
  -- (the face cut at the edges, offset)
  T_MASK = 3073015345 --[[icon_chr_msk_l01]], T_COLOR = 3896534971 --[[icon_chr_color01_l01]],
  MASK_TRIES = 30, tries = {},
  HIDE = {"_icon_chr_base_l01", "_icon_chr_gradation_l01", "_seasonal_frame_l01", "_avatar_frame_l01",
    "_icon_chr_focus_l01", "_icon_chr_position_dmy_l01", "_icon_base_l01", "_icon_chr_type_dmy_l01", "_icon_lock01",
    "_icon_captain01", "_icon_ai_role_dmy01", "_gtxt_lv_l01", "_icon_card01", "_icon_chr_def01_l",
    "_icon_chr_grayout01", "_basara_avatar_l01", "_num_chr_dmy_l01", "_num_chr_dmy_l02", "_gauge_exp_base_l01",
    "_gauge_exp_l01", "_icon_synergy_l01", "_icon_synergy_l02", "_leader_base01", "_gtxt_leader01"},
  HIDE_NODES = {"_pos_base02", "_pos_leader01", "_pos_ai_role01", "_num_chr_l01", "_num_chr_l02", "_pos_gauge_exp_l01"},
  key = {},
  chara = {},
}

local C = {
  TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@, LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
  SPRITE = 558735651, SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@, POS = @crc:CMND_SET_LAYER_LOCAL_POS@,
  ATTACH_TRACE = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, OPEN_LAYER = @crc:CMND_OPEN_LAYER@,
  HIT_ZONE = @crc:CMND_SET_MENU_COLLISION_HIT_ALL@,        -- (layer, idx, bool): the instance's engine mouse zone
  HOVER_FOCUS = @crc:CMND_SET_ON_CHANGE_FOCUS_MOUSE@,   -- (layer, idx, bool): CMND_SET_ON_CHANGE_FOCUS_MOUSE
  GUIDE_SET = 2209673388, GUIDE_CMD = 452337289, GUIDE_OPT = 1432240275,
  SE = @crc:CMND_SND_PLAY_SE@, MENU_ACTIVE = 1558704558, CLOSE_MENU = @crc:CMND_CLOSE_MENU_OBJECT@,
  FADE = 609722083, FADE_DONE = 2259183189,
  MSG_OPEN = 2289627655, MSG_KIND = 2351835063, MSG_RESULT = 1523741473, MSG_DONE = 682363669, MSG_BUSY = 898725220,
  TEXT_VISIBLE = @crc:CMND_SET_MENU_TEXT_VISIBLE@,
  ROTATE = 3476640154,
  LANG = @crc:CMND_GET_LANGUAGE_CODE@,           -- CMND_GET_LANGUAGE_CODE
  CM_MAPS = @crc:CMND_VRFW_CONTACT_MAPS@,       -- CMND_VRFW_CONTACT_MAPS (set, lang)
  CM_MAP = @crc:CMND_VRFW_CONTACT_MAP@,        -- CMND_VRFW_CONTACT_MAP (map, lang)
  SAVE_GET = @crc:CMND_VRFW_SAVE_GET@,
  SAVE_SET = @crc:CMND_VRFW_SAVE_SET@,
  NODE_VISIBLE = 2158717427,
  NAME_VISIBLE = 2735666188, CHARA_OF_PARAM = 347353059, LAYER_NUM = @crc:CMND_GET_CREATE_LAYER_NUM@, IS_VISIBLE = @crc:CMND_IS_LAYER_VISIBLE@,
  MENU_CALL = 830228314,
}
local MESH_QUAD = @crc:_icon_new01@     -- the cmn01_10 quad's mesh
local NODE_QUAD = @crc:icon_new01@    -- icon_new01 (the cmn01_10 quad's sprite node)
local CUR = @crc:cursor@
local FN = {UP = 1986542592, DOWN = 1528655817, LEFT = 1032132762, RIGHT = 3879601371, SHOP = 3951604560,
            TRIAL = 659959792, RELEASE = 4113029826}   -- vrfw_cm_trial (CMD_FUNC3), vrfw_cm_release (CMD_FUNC4)
local G_ACCEPT = 1847312674 --[[Accept]]
local I_ENTER = 2750714971 --[[<CMD_ENTER>]]
local K_ENTER, K_FUNC2 = @crc:CMD_ENTER@, @crc:CMD_FUNC2@
local SE_OK, SE_DECIDE, SE_BACK, SE_NG = @crc:sy0000@, @crc:sy0010@, @crc:sy0006@, @crc:sy0003@
local ROW_MESHES = {@crc:_list_base_s01_on@, @crc:_list_base_s01_off@, @crc:_list_icon_dmy_s01_on@, @crc:_list_icon_dmy_s01_off@, @crc:_list_base_s01_ol@, @crc:_list_base_s01_ok@, @crc:_list_icon_dmy_s01_ok@}
local TEXT_ON, TEXT_OFF = @crc:_text_list01_on@, @crc:_text_list01_off@
-- the list item's own plates (the list of maps as the game's menu rows)
local ROW_PLATE = {OFF = 486732393 --[[_list_base_s01_off]], ON = 3025401186 --[[`_list_base_s01_on`]], used = {},
                   texts = {}}
local TEXT_DX = 226             -- the list item's text node starts this far right of its origin

-- The screen's pictures by ROLE (the framework ships no mod's pictures).
local ART_SCREEN = "contact_map"
local FALLBACK = {
  list_row = {"square", {0.30, 0.38, 0.62}},            -- a row of the list of maps / zones / the shelf (tinted on screen)
  cursor = {"ring", {1, 0.86, 0.3}},                    -- the cursor ring
  link = {"square", {1, 1, 1}},                         -- a network link (tinted by its state on screen)
  arrow_left = {"arrow_l", {1, 1, 1}},                  -- the grid's page arrows
  arrow_right = {"arrow_r", {1, 1, 1}},
  tile_hidden = {"square", {0.36, 0.40, 0.50}},         -- a tile not open yet ("?")
  tile_done = {"square", {0.45, 0.70, 1}},              -- an open / acquired small tile
  tile_start = {"square", {1, 0.84, 0.35}},             -- the network's start tile
  player_plate = {"square", {1, 1, 1}},                 -- a player's / gate's card (tinted by its state on screen)
  icon_unknown = {"circle", {0.60, 0.62, 0.70}},        -- a face that is not there
  icon_lock = {"circle", {0.95, 0.72, 0.30}},           -- the padlock badge / card icon
  icon_check = {"circle", {0.40, 0.88, 0.50}},          -- the signed badge / open tile's card icon
  icon_start = {"circle", {1, 0.84, 0.35}},             -- the start tile's card icon
  requirement_level = {"circle", {0.45, 0.70, 1}},      -- the requirement icons (team level, wins, goals, item, player)
  requirement_wins = {"circle", {1, 0.80, 0.30}},
  requirement_goals = {"circle", {0.92, 0.94, 0.96}},
  requirement_item = {"circle", {0.85, 0.60, 0.35}},
  requirement_player = {"circle", {0.60, 0.80, 1}},
  requirement_position_1 = {"circle", {0.96, 0.59, 0.16}},   -- N players of a position: the game's position colours
  requirement_position_2 = {"circle", {0.88, 0.24, 0.24}},   -- (1 GK orange, 2 FW red, 3 MF green, 4 DF blue)
  requirement_position_3 = {"circle", {0.24, 0.67, 0.31}},
  requirement_position_4 = {"circle", {0.24, 0.43, 0.82}},
  badge_met = {"circle", {0.35, 0.85, 0.45}},           -- a requirement met / not met
  badge_unmet = {"circle", {0.92, 0.28, 0.28}},
  badge_new = {"circle", {1, 0.84, 0.20}},
  card_panel = {"square", {0.13, 0.29, 0.64}},          -- the cost / requirements card (tinted darker on screen)
  requirement_plate_met = {"square", {0.20, 0.50, 0.95}},     -- a requirement line met / not met / unused
  requirement_plate_unmet = {"square", {0.30, 0.36, 0.52}},
  requirement_plate_empty = {"square", {0.16, 0.22, 0.40}},
  requirement_bar_base = {"square", {0.10, 0.12, 0.18}},      -- a line's progress bar: its track and its fill
  requirement_bar_met = {"square", {0.35, 0.85, 0.45}},
  requirement_bar_unmet = {"square", {1, 0.60, 0.15}},
  requirement_counter = {"square", {0.08, 0.13, 0.30}},       -- the header's met / all chip (slanted like the plates)
  card_border_signed = {"frame", {0.30, 1, 0.45}},
  card_border_ready = {"frame", {0.25, 0.60, 1}},
  card_border_unmet = {"frame", {1, 0.28, 0.28}},
  panel_ground = {"square", {0.10, 0.16, 0.30}},        -- the player panel's ground (right side)
}
local FALLBACK_ANY = {"square", {1, 1, 1}}
local art = {}
local HUB = {menu = nil, on = false}   -- the menu this screen opened over (HubYield)
local FACE_DIR = "#/menu/200_icon/10_icon_chr/face/"
local ELEM_ICON = {"icon_cmd_type01", "icon_cmd_type02", "icon_cmd_type03", "icon_cmd_type04"}   -- wind forest fire mountain
-- Layout of the requirement icons on the card.
local REQ = {X = 1590, DX = 50, Y = 716, SIZE = 40, BADGE = 20}
-- The game's check box (the synergy screen's condition rows, team16_03).
REQ.CHECK = {TEX = "#/menu/102_team/team16/team16_03/team16_03.g4tx", BOX = 1480816304 --[[icon_check_box01]],
                   MARK = 1651181571 --[[the box's mark]], BOX_IX = 5, MARK_IX = 6, SIZE = 32, MARK_SIZE = 40}
-- Layout of the info card (the chain board's card art, taller).
local AREA = {X0 = 40, X1 = 1200, Y0 = 110, Y1 = 1010, CX = 620, CY = 560}
local PANEL = {X = 1240, FADE = 40, ICON_X = 1580, ICON_Y = 520, ICON = 160, MODEL = true, MODEL_DX = 213,
               MODEL_X = 0.84, MODEL_AT = {2.12, 0.64, 2.05}}
local STATUS_AT = {S = 0.69, DX = 600, DY = 675}
-- Layout of the header row.
local HEADROW = {TEMP_ADD = @crc:CMND_ADD_TEMP_CHARA@, TEMP_FREE = 1829720801, hdl = nil}
local INFO = {CX = 1580, CY = 236, W = 620, H = 252, ICON_X = 1300, TEXT_X = 1330, ICON = 32, GAP = 8, CHAR_W = 19,
              YS = {136, 172, 208, 244, 286, 324}, NAME_S = 0.78, LINE_S = 0.62, CLIP = 40, BLANK = "________",
              TINT = {0.55, 0.6, 0.8}}
-- Layout of the requirement card of a player.
INFO.PLATES = {L_PLATE = 857504632, L_BAR = 4149169221, X = 1580, W = 592, H = 34, Y = {165, 203, 241, 279},
               HEAD_Y = 128, LINE_Y = {318, 346}, ICON_X = 1330, ICON = 28, TEXT_X = 1352, TEXT_S = 0.56,
               HEAD_S = 0.64, CLIP = 24, NOTE_CLIP = 40, COUNT_R = 1836, BAR_W = 96, BAR_H = 12, BAR_IN = 2,
               BAR_GAP = 14, CHIP_X = 1805, CHIP_W = 88, CHIP_H = 26, CHIP_IX = 4, FILL_IX = 7, TXT_COUNT = 6,
               TXT_HEAD = 10, TXT_TALLY = 11, TOP = 110, BOTTOM = 306,
               MET = "[CG]", UNMET = "[CR]", RESET = "[C]"}
local GRID = {COLS = 6, ROWS = 4, CELL = 176, TOP = 236, FACE = 0.72, CHECK = 0.35, REQNG = 0.26}
local PIN = {PLATE = 92, FACE = 72, COLS = 4, X0 = 245, DX = 250, Y0 = 250, DY = 200}
-- The network's view (zoom and pan).
local NET = {S0 = 1.9, S = 1.9, T = 1.9, PLATE0 = 44, SMALL0 = 26, LINE0 = 8,
             PLATE = 44, SMALL = 26, LINE = 8, FIT = 1, MAX = 3.0, cx = 0, cy = 0, drag = nil,
             WHEEL = 1.25, ZOOM_RATE = 2.2, EASE = 0.12, DT = 1 / 60, PAN = 18, DEAD = 0.2, CAP = 150,
             FACE_IN = 1 - 2 * 5 / 96, START = 1.4, HOLD = 8,
             DT_MAX = 0.1,      -- the longest frame time (s) zoom, ease and pan take: a long frame does not jump
             last_ms = nil}     -- the clock (ms) of the last moving frame (nil while the view stands still)
NET.FACE0, NET.FACE = NET.PLATE0 * NET.FACE_IN, NET.PLATE0 * NET.FACE_IN
local VIEW = {X0 = 40, X1 = 1240, Y0 = 110, Y1 = 1010, CX = 640, CY = 560, MARGIN = 70}
-- COUNT_PAD / COUNT_CH (the count right-aligned)
local LIST = {CX = 620, TOP = 200, ROW = 76, W = 1080, H = 60, ROWS = 10, COUNT_PAD = 40, COUNT_CH = 17}
local COLOUR = {READY = {0.55, 0.95, 0.6}, MISSING = {0.72, 0.74, 0.8}, DONE = {1, 0.55, 0.5}, LOCKED = {1, 1, 1},
                GATE = {0.85, 0.8, 1}, WHITE = {1, 1, 1}, LINK_DONE = {0.38, 0.84, 0.55}, LINK_OPEN = {0.32, 0.64, 1},
                LINK_LOCKED = {0.62, 0.68, 0.78}, ROW = {0.72, 0.74, 0.82}, ROW_FOCUS = {1, 1, 1}}

local SET = nil         -- the set (CMND_VRFW_CONTACT_MAPS)
local MAP = nil         -- the open map (CMND_VRFW_CONTACT_MAP) + its key
local lang = 0
local mode = "list"     -- list / zones / grid / network / shop
local prev_mode = nil   -- the shop returns here
local focus = {list = 1, zones = 1, grid = 1, network = 1, shop = 1}
local zone = 0          -- the open zone (grid)
local members = {}      -- grid: the node numbers of the open zone
local shelf = {}        -- shop: the items shown
local signed = {}       -- the open map's record: node -> true
local acquired, opened = {}, {}   -- network state
-- TEMPORARY view-everything mode (VRFW config [debug] reveal_all, served as SET.reveal)
local VIEW_ALL = {on = false, real = {}}
local pos = {}          -- item -> {x, y, hw, hh} on screen (hit areas; the cursor's place)
local tex_changed = false
local ready, open_guard, vrfw_co = false, nil, nil   -- open_guard: made by OnInit (VRFW.key_repeat.wait: VRFW is built after the chunk)

local Log                       -- set in OnInit

-- OPEN TRACE (perf, diagnostics).
local OT = {f = 0, FRAMES = 150, EVERY = 10, MAX = 40, lines = 0, setup = {}, ev = {}, names = nil}
local function OtNote(what)
  if OT.f <= OT.FRAMES then
    OT.ev[#OT.ev + 1] = what
  end
end

--@lib vrfw_menu_kit.lua#Call,Int,Ask,Message,Close,StartCo

--@lib vrfw_menu_kit.lua#Pointer,Keys
local Kit, Ptr                  -- set in OnInit

--@lib vrfw_menu_kit.lua#CharaModel
local Model = nil

-- Returns a map's name.
VRFW_ContactMapPages = {series = {}, own = {}, trail = {}}
function VRFW_ContactMapPages.map_title(m)
  local sid = m and Int(m.series) or 0
  if sid ~= 0 then
    if VRFW_ContactMapPages.series[sid] == nil then
      local ok, okc, s = pcall(funcLuaMenuCommand, @crc:CMND_GET_CHARA_SERIES_INFO@, 1, sid)
      VRFW_ContactMapPages.series[sid] = (ok and okc and type(s) == "string" and s ~= "") and s or false
    end
    if VRFW_ContactMapPages.series[sid] then
      return VRFW_ContactMapPages.series[sid]
    end
  end
  return Kit.text(m and m.title or 0)
end

-- Returns the recruit currency's name.
function VRFW_ContactMapPages.currency_name()
  local s = SET ~= nil and Kit.text(SET.rct) or ""
  if s == "" and SET ~= nil and Int(SET.rc) ~= 0 then
    local ok, name = pcall(funcLuaCommand, @crc:CMND_GET_ITEM_PARAM@ --[[item name (item, 0)]], SET.rc, 0)
    if ok and type(name) == "string" then
      s = name
    end
  end
  return s
end

-- Returns a zone's name.
function VRFW_ContactMapPages.zone_title(z)
  if z ~= nil and type(z.label) == "string" and z.label ~= "" then
    return z.label
  end
  return Kit.text(z and z.title or 0)
end

local function Line(layer, idx, s, x, y, scale)
  if s == nil or s == "" then
    Kit.hide_off_screen(layer, idx)
    return
  end
  Kit.show(layer, idx)
  Kit.scale(layer, idx, scale or 1, scale or 1)
  funcLuaMenuCommand(C.TEXT, layer, TEXT_ON, s, idx)
  funcLuaMenuCommand(C.TEXT_VISIBLE, layer, TEXT_ON, true, idx)
  Kit.place(layer, idx, x - TEXT_DX * (scale or 1), y)
end

local function BustLayer(layer)
  if layer == L_FACE then
    return L_BUST
  elseif layer == L_ICON then
    return L_BUSTICON
  end
  return nil
end

local function HideBust(layer, idx)
  if layer ~= nil then
    Kit.hide_off_screen(layer, idx)
  end
end

-- the game's miniface + kit bust of chara_param `card`, centred at (x, y), `size` px high
local function DrawBust(layer, idx, card, x, y, size)
  local s = size / BUST.RH
  Kit.scale(layer, idx, s, s)
  Kit.place(layer, idx, x - BUST.OX * s, y + BUST.OY * s)
  BUST.key[layer] = BUST.key[layer] or {}
  if BUST.key[layer][idx] ~= card then
    for _, m in ipairs(BUST.HIDE) do
      funcLuaMenuCommand(C.MESH_VISIBLE, layer, CRC32(m), false, idx)
    end
    for _, m in ipairs(BUST.HIDE_NODES) do
      funcLuaMenuCommand(C.NODE_VISIBLE, layer, CRC32(m), false, idx)
    end
    funcLuaMenuCommand(C.NAME_VISIBLE, layer, BUST.NAME, false, idx)
    local mask_tex, mask_sprite = VRFW.screen_art.plain("mask")
    local blank_tex, blank_sprite = VRFW.screen_art.plain("blank")
    local okm = funcLuaMenuCommand(C.SPRITE, layer, mask_tex, mask_sprite, BUST.T_MASK, 0, idx)
    funcLuaMenuCommand(C.SPRITE, layer, blank_tex, blank_sprite, BUST.T_COLOR, 0, idx)
    local tk = layer .. ":" .. idx
    if okm == false and (BUST.tries[tk] or 0) < BUST.MASK_TRIES then
      BUST.tries[tk] = (BUST.tries[tk] or 0) + 1   -- the atlas is not in yet: swap again next draw
      Kit.hide(layer, idx)
      return
    end
    BUST.tries[tk] = nil
    local ok, chara = pcall(funcLuaCommand, C.CHARA_OF_PARAM, card)
    if not ok or type(chara) ~= "number" or chara == 0 then
      chara = card
    end
    BUST.key[layer][idx] = card
    BUST.chara[tk] = chara
  end
  -- the face mesh stays hidden while the face loads (VRFW.face_icon settles it after Step)
  VRFW.face_icon.face(layer, idx, BUST.chara[layer .. ":" .. idx], BUST.MESH, BUST.TEX,
    {kit = 0, keeper = false, use_args = true})
  Kit.show(layer, idx)
end

-- Notes when the busts that were loading have all come in (VRFW.face_icon settles them after Step).
local bust_loading = false
local function BustStep()
  local loading = VRFW.face_icon.pending()
  if bust_loading and not loading then
    OtNote("face in")
  end
  bust_loading = loading
end

local function DrawFace(layer, idx, face, x, y, size)
  local card = 0
  if type(face) == "table" then
    card = Int(face.card)
    face = face.face
  end
  local bl = BustLayer(layer)
  if card ~= 0 and bl ~= nil then
    Kit.hide_off_screen(layer, idx)
    DrawBust(bl, idx, card, x, y, size)
    return
  end
  HideBust(bl, idx)
  if face == nil or face == "" then
    Kit.art_quad(layer, idx, "icon_unknown", x, y, size, size)
    return
  end
  local tc = Kit.texture(FACE_DIR .. face .. "_l.g4tx")
  if tc == false then
    Kit.hide_off_screen(layer, idx)              -- still loading: Step redraws
  elseif tc == nil then
    Kit.art_quad(layer, idx, "icon_unknown", x, y, size, size)
  else
    Kit.textured_quad(layer, idx, tc, CRC32(face .. "_1_l00"), x, y, size, size)
  end
end

local function LoadSet(set)
  lang = Int(Call(C.LANG))
  local s = Call(C.CM_MAPS, set, lang)
  if type(s) ~= "table" or type(s.maps) ~= "table" or #s.maps == 0 then
    return nil
  end
  VIEW_ALL.on = s.reveal == true
  return s
end

-- ("contact.<map>"), which a rebuilt map gives to other tiles (a tile two steps from the start looked signed)
local function RecordKey()
  return "contact.cards." .. MAP.key
end

local function LoadRecord()
  signed = {}
  local cards = {}
  local v = Call(C.SAVE_GET, OWNER, RecordKey(), "")
  for x in string.gmatch(type(v) == "string" and v or "", "%d+") do
    cards[tonumber(x)] = true
  end
  for i, n in ipairs(MAP.nodes) do
    if n.kind == "player" and cards[Int(n.card)] then
      signed[i] = true
    end
  end
end

local function SaveRecord()
  local t = {}
  for k in pairs(signed) do
    local n = MAP.nodes[k]
    if n ~= nil and Int(n.card) ~= 0 then
      t[#t + 1] = Int(n.card)
    end
  end
  table.sort(t)
  Call(C.SAVE_SET, OWNER, RecordKey(), table.concat(t, ","), 1)
end

-- The cards that the set's Exclude took off the map (m.excl) are not counted.
local function MapSigned(m)
  local v = Call(C.SAVE_GET, OWNER, "contact.cards." .. m.key, "")
  local skip = {}
  for _, c in ipairs(type(m.excl) == "table" and m.excl or {}) do
    skip[Int(c)] = true
  end
  local n = 0
  for x in string.gmatch(type(v) == "string" and v or "", "%d+") do
    if not skip[tonumber(x)] then
      n = n + 1
    end
  end
  return n
end

local function ReqsMet(node)
  return #VRFW.recruit.missing(node.reqs) == 0
end

local function IsSigned(i)
  local n = MAP.nodes[i]
  if signed[i] == true and not (type(n.cards) == "table" and #n.cards > 0) then
    return true
  end
  if n.kind ~= "player" then
    return false
  end
  if type(n.cards) == "table" and #n.cards > 0 then
    if VRFW_ContactMapPages.own[i] == nil then
      VRFW_ContactMapPages.own[i] = VRFW.recruit.owned_any(n.cards) > 0
    end
    return VRFW_ContactMapPages.own[i]
  end
  return VRFW.recruit.owned(n.card) > 0
end

-- Computes the node states in the strict order (IE's Connection Map).
local function NetState()
  acquired, opened = {}, {}
  local nodes = MAP.nodes
  local changed = true
  local guard = 0
  while changed and guard < #nodes + 2 do
    changed, guard = false, guard + 1
    for i, n in ipairs(nodes) do
      if not opened[i] then
        local o = n.kind == "start" or MAP.strict == false
        for _, l in ipairs(n.links) do
          if acquired[l] then
            o = true
            break
          end
        end
        if o then
          opened[i], changed = true, true
        end
      end
      if opened[i] and not acquired[i] then
        local a = false
        if n.kind == "start" or n.kind == "open" then
          a = true
        elseif n.kind == "gate" then
          a = ReqsMet(n)
        else
          a = IsSigned(i)
        end
        if a then
          acquired[i], changed = true, true
        end
      end
    end
  end
  VIEW_ALL.real = opened
  if VIEW_ALL.on then
    local all = {}
    for i in ipairs(nodes) do
      all[i] = true
    end
    opened = all
  end
end

local function Price(node)
  return node.price or 0
end

local function CanAfford(node)
  return VRFW.recruit.wallet(VRFW_ContactMapPages.price_of(node)) >= Price(node)
end

-- Returns a player's state.
local function State(i)
  local n = MAP.nodes[i]
  if MAP.kind == "network" and not opened[i] then
    return "locked"
  end
  if IsSigned(i) then
    return "done"
  end
  if MAP.kind == "network" and VIEW_ALL.on and not VIEW_ALL.real[i] then
    return "missing"
  end
  if ReqsMet(n) and CanAfford(n) then
    return "ready"
  end
  return "missing"
end

local function ZoneMembers(z)
  local out = {}
  for i, n in ipairs(MAP.nodes) do
    if n.kind == "player" and n.zone == z then
      out[#out + 1] = i
    end
  end
  return out
end

local function ZoneSigned(z)
  local k = 0
  for i, n in ipairs(MAP.nodes) do
    if n.kind == "player" and n.zone == z and IsSigned(i) then
      k = k + 1
    end
  end
  return k
end

local function ItemTitle(id)
  for _, it in ipairs(MAP and MAP.items or {}) do
    if it.item == id then
      return Kit.text(it.title)
    end
  end
  if SET ~= nil and id == SET.ic then
    return Kit.text(SET.ict)
  end
  if SET ~= nil and id == SET.rc then
    return VRFW_ContactMapPages.currency_name()
  end
  return "#" .. tostring(id)
end

local function ReqLines(node)
  local out = {}
  for _, r in ipairs(node.reqs or {}) do
    local have = VRFW.recruit.have(r)
    local mark = have >= (r.count or 1) and MARK_ON or MARK_OFF
    local count = "  " .. tostring(math.min(have, r.count or 1)) .. "/" .. tostring(r.count or 1)
    if r.kind == "player" and (r.level or 0) > 1 then
      out[#out + 1] = mark .. Kit.format(T.REQ_PLAYER_LEVEL, VRFW_ContactMapClip((r.name or "") ~= "" and r.name or Kit.text(T.UNKNOWN), INFO.CLIP - 14),
        r.level)
    elseif r.kind == "player" then
      -- the name, cut so the count stays visible
      out[#out + 1] = mark .. VRFW_ContactMapClip((r.name or "") ~= "" and r.name or Kit.text(T.UNKNOWN), INFO.CLIP - 8) .. count
    elseif r.kind == "item" then
      local title = (r.title ~= nil and r.title ~= 0) and Kit.text(r.title) or ItemTitle(r.id)
      out[#out + 1] = mark .. VRFW_ContactMapClip(title, INFO.CLIP - 8) .. count
    elseif r.kind == "team_level" then
      out[#out + 1] = mark .. Kit.format(T.REQ_TEAM_LEVEL, r.count or 1, have)
    elseif r.kind == "element" then
      out[#out + 1] = mark .. Kit.format(T.REQ_ELEM, Kit.text(T.ELEM[r.element] or T.UNKNOWN), r.count or 1, have)
    elseif r.kind == "position" then
      out[#out + 1] = mark .. Kit.format(T.REQ_ELEM, Kit.text(T.POS[r.position] or T.UNKNOWN), r.count or 1, have)
    elseif r.kind == "wins" then
      out[#out + 1] = mark .. Kit.format(T.REQ_WINS, r.count or 1, have)
    elseif r.kind == "goals" then
      out[#out + 1] = mark .. Kit.format(T.REQ_GOALS, r.count or 1, have)
    elseif r.kind == "cleared" then
      out[#out + 1] = mark .. Kit.format(T.REQ_BEAT, VRFW_ContactMapClip((r.name or "") ~= "" and r.name or Kit.text(T.UNKNOWN), INFO.CLIP - 8))
    elseif r.kind == "unlock" then
      out[#out + 1] = mark .. Kit.format(T.REQ_BEAT_MORE, VRFW_ContactMapClip((r.name or "") ~= "" and r.name or Kit.text(T.UNKNOWN), INFO.CLIP - 14))
    elseif r.kind == "trial" then
      out[#out + 1] = mark .. VRFW_ContactMapPages.trial_text(r)
    end
  end
  return out
end
