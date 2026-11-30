VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.InaRogue = VictoryRoadDeluxe.InaRogue or {}
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")   -- header helpers (soccer top inc) + general window inc
INCLUDE("LUA_MENU_DEF")

local TXT = {
  HEADER = "INAROGUE",         -- the mode's name, the same in every language
  START = {@crc:VictoryRoadDeluxe.InaRogue.menu.start@},
  CONTINUE = {@crc:VictoryRoadDeluxe.InaRogue.menu.continue@},
  ENTER = {@crc:VictoryRoadDeluxe.InaRogue.menu.enter@},
  NO_SLOTS = {@crc:VictoryRoadDeluxe.InaRogue.menu.no_slots@},
  NO_MAP = {@crc:VictoryRoadDeluxe.InaRogue.menu.no_map@},
  NO_LOADER_RUN = {@crc:VictoryRoadDeluxe.InaRogue.menu.no_loader_run@},
  RUN_ERROR = {@crc:VictoryRoadDeluxe.InaRogue.menu.run_error@},
  GIFT = {@crc:VictoryRoadDeluxe.InaRogue.menu.gift@},
  ALBUM = {@crc:VictoryRoadDeluxe.InaRogue.menu.album@},
  NO_ALBUM = {@crc:VictoryRoadDeluxe.InaRogue.menu.no_album@},
  MATCH_GO = {@crc:VictoryRoadDeluxe.InaRogue.menu.match_go@},
  MATCH_FAIL = {@crc:VictoryRoadDeluxe.InaRogue.menu.match_fail@},
  MATCH_WON_ONE = {@crc:VictoryRoadDeluxe.InaRogue.menu.match_won_one@},
  MATCH_WON = {@crc:VictoryRoadDeluxe.InaRogue.menu.match_won@},
  MATCH_WON_BOSS_ONE = {@crc:VictoryRoadDeluxe.InaRogue.menu.match_won_boss_one@},
  MATCH_WON_BOSS = {@crc:VictoryRoadDeluxe.InaRogue.menu.match_won_boss@},
  MATCH_LOST = {@crc:VictoryRoadDeluxe.InaRogue.menu.match_lost@},
  MATCH_AGAIN = {@crc:VictoryRoadDeluxe.InaRogue.menu.match_again@},
  MATCH_NO_RESULT = {@crc:VictoryRoadDeluxe.InaRogue.menu.match_no_result@},
  MATCH_DRAW = {@crc:VictoryRoadDeluxe.InaRogue.menu.match_draw@},
  MATCH_ERROR = {@crc:VictoryRoadDeluxe.InaRogue.menu.match_error@},
}

local MENU = @crc:inarogue_menu@
-- The functions the feature files and the appended blocks share (one chunk: an upvalue, never a global).
local IRM = {}
local ALBUM_MENU = @crc:inarogue_album_menu@
local MAP_MENU = @crc:inarogue_map_menu@     -- child menu: the run's route map (rogue_map_build.py)
local RL_VERSION = @crc:CMND_VRFW_LOADER_VERSION@
local SL = {CMD = @crc:CMND_VICTORYROADDELUXE_INAROGUE_SLOT@, rogue = false, slot = 4, active = 0, ret = 0, has = false, known = false}
local RL_RUN_INFO = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_INFO@     -- () -> exists, phase, cols, nodes, edges, cur, curCol, seed, done
local RL_RUN_START = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_START@   -- (seed) -> code, seed
local RL_RUN_ABANDON = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_ABANDON@
local RL_STARTER = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_STARTER_INFO@   -- () -> budget, bestPhase, giftPending, bankCount, squadSize, pickOn
local RL_GIFT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_STARTER_GIFT@      -- () -> added (-1 = not pending)
local RN = {
  LABEL = {@crc:inarogue_ir_run_new@},
  GUIDE = {@crc:inarogue_ir_run_new_guide@},
  ASK = {@crc:inarogue_ir_run_new_ask@},
}
local VS = {
  TEAM_MENU = 831645521,       -- vs_route_town_vs_team_menu
  ENEMY_MENU = 747772244,      -- vs_route_town_vs_enemy_formation_menu
  KEY = 1572442148,
  KEY_RESULT = 827505213,
}
local SAVE = {BUSY = @crc:CMND_VRFW_SLOT_BUSY@, AUTO = @crc:CMND_SYSTEM_AUTO_SAVE@, FRAMES = 45, TRIES = 3}
local KEY_MAP_RESULT = @crc:evt_rogue_map_result@   -- 0 back, 2 abandoned, 3 a match is reserved (launched here)
local RL_RESUME = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_RESUME@
local RL_RESULT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_RESULT@
local RL_RECORDED = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_RECORDED@  -- () -> result, gf, ga recorded at the match's end (0 none)
local RL_NEXT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_NEXT_PHASE@   -- () -> code, phase
-- Texts come from the script, in the game's language.
local RL_OUTRO = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_OUTRO@
local RL_SUMMARY = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_SUMMARY@  -- () -> text ("" = none)
local RL_OFFER = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_OFFER@
local RL_CHARA_NAME = @crc:CMND_GET_CHARA_INFO@   -- (param, 0) -> ok, name
-- Run command ids; the options command returns ok (cleared) for op 6.
local RL_OPTIONS = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_OPTIONS@
local RL_LAUNCH = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_LAUNCH@     -- (op 0 read / 1 set / 2 clear) -> pending
local RL_RESERVE = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_RESERVE@
local RL_SQUAD = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_SQUAD@       -- (slot) -> ok, uid, param, hdl, tier, cost
local RL_SET_HDL = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_SET_HDL@   -- (slot, hdl) -> code
local RL_PARTY_COUNT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_PARTY_COUNT@   -- (bank 0 normal / 1 story) -> n (-1 = off / not INAROGUE's slot)
local RL_PARTY_HDL = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_PARTY_HDL@
local RL_NO_ROLE_ALL = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_NO_ROLE_ALL@     -- () -> cleared (-1 off / not INAROGUE's slot)
local RL_ROLE_CARRY = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_ROLE_CARRY@
local MT = {
  PRE_MATCH = @crc:CMND_SET_PRE_MATCH_SOCCER_GAME_ID@,      -- CMND_SET_PRE_MATCH_SOCCER_GAME_ID (game)
  RESERVE = @crc:CMND_RESERVE_SOCCER@,        -- CMND_RESERVE_SOCCER (game, stadium, difficulty)
  SET_BYTE = @crc:CMND_SET_GLOBAL_BYTE_FLAG@, GET_BYTE = @crc:CMND_GET_GLOBAL_BYTE_FLAG@,
  F_RESULT = @crc:VictoryRoadDeluxe.InaRogue.result@,
  F_GF = @crc:VictoryRoadDeluxe.InaRogue.goals_for@, F_GA = @crc:VictoryRoadDeluxe.InaRogue.goals_against@, F_PROBE = @crc:VictoryRoadDeluxe.InaRogue.probe@,   -- bytes 620 / 621 / 629 (trigger loaded 11, full time 12)
  F_STATE = @crc:VictoryRoadDeluxe.InaRogue.state@,        -- VictoryRoadDeluxe.InaRogue.state (byte 600): 2 = match pending (mirror of the run file)
}
local KEY_RESULT = 3558246415
-- (the scratch repo's rogue_play_text_build.py), the literal is the fallback
local LT = {
  CMD = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_LOOT@,
  SALT_BOSS = 2,
  CAN_ADD = 765340069, ADD = @crc:CMND_ADD_ITEM_ONLY@, ITEM_GET = @crc:sysmes_item_get@,
  BOSS = {@crc:inarogue_ir_loot_boss@},
  FORM = {@crc:inarogue_rmap_form@},
  FULL = {@crc:inarogue_rmap_full@},
  USE_GEAR = {@crc:inarogue_rmap_use_gear@},
  USE_MOVE = {@crc:inarogue_rmap_use_move@},
}

local L_MID = 4042532538
local L_SMALL = @crc:mainmenu90_12_list_item_small@       -- mainmenu90_12_list_item_small (7 instances in the setting, 1 used)
local L_LOC = 234014212
local L_HEADER = @crc:mainmenu90_01_header@      -- mainmenu90_01_header
local L_GUIDE_LINE = @crc:mainmenu90_05_content_guide_line01@ -- mainmenu90_05_content_guide_line01
local L_CURSOR = @crc:cmn05_01_cursor@     -- cmn05_01_cursor
local L_BTN_GUIDE = @crc:mainmenu01_06_base_button_guide@  -- mainmenu01_06_base_button_guide
local L_BTN = @crc:mainmenu01_07_button_guide@           -- mainmenu01_07_button_guide
local L_RET = @crc:mainmenu01_10_return_arrow_button_guide@        -- mainmenu01_10_return_arrow_button_guide
local L_BG = 2623918507
local L_TXT = 998675212
local N_MID, N_SMALL, N_SMALL_LAYER = 1, 3, 7   -- N_SMALL: small rows in use (RefreshItems); the setting has 7
local TEAM_ROW = {LABEL = 1923260944,
  GUIDE = {@crc:inarogue_ir_team_guide@}}

local C = {
  TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,          -- CMND_SET_MENU_TEXT_STRING (layer, node, string, idx)
  MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@,  -- (layer, mesh, bool, idx)
  LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,  -- (layer, idx, bool)
  PRIM_INDEX = @crc:CMND_SEARCH_PRIM_INDEX@,    -- (layer, idx, primName) -> prim
  ATTACH_TRACE = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@,  -- (layer, idx, label, bool)
  OPEN_LAYER = @crc:CMND_OPEN_LAYER@,
  ANIME = @crc:CMND_PLAY_ANIME_TYPE@,         -- CMND_PLAY_ANIME_TYPE (layer, idx, type, event 0 in / 2 out, set)
  FOCUS_ENABLE = @crc:CMND_SET_ENABLE_CTRL_FOCUS@,  -- (layer, bool)
  FOCUS_ACTIVE = @crc:CMND_IS_CTRL_FOCUS_ACTIVE@,   -- (layer) -> bool
  FOCUS_CMD = 2559269762,
  CURSOR_LOC = @crc:CMND_SET_CURSOR_LOCATOR@,     -- (layer, crc32("cursor"), idx, count)
  DRAW_PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@, -- CMND_SET_DRAW_PRIORITY (layer, idx, prio, bool)
  SE = @crc:CMND_SND_PLAY_SE@,
  CLOSE_MENU = @crc:CMND_CLOSE_MENU_OBJECT@,     -- CMND_CLOSE_MENU_OBJECT
  OPEN_MENU = @crc:CMND_OPEN_MENU_OBJECT@,      -- CMND_OPEN_MENU_OBJECT (menu)
  EXIST_MENU = @crc:CMND_IS_EXIST_MENU_OBJECT@,    -- CMND_IS_EXIST_MENU_OBJECT (menu)
}
local CUR = @crc:cursor@
local T_ACTIVE, T_FOCUS, T_BUTTON = @crc:Active@, @crc:Focus@, @crc:button@
local SIGNAL_LABEL = 1946981877
local G_ACCEPT, I_ENTER, K_ENTER = 1847312674 --[[Aceptar]], 2750714971 --[[<CMD_ENTER>]], @crc:CMD_ENTER@
local SE_OK, SE_DECIDE, SE_BACK = @crc:sy0000@, @crc:sy0010@, @crc:sy0006@

-- list item sprites (retail chronicle_mode_top_menu t3 table)
local TEX_MID = {tex = 2791184640 --[[#/menu/100_mainmenu/mainmenu90/mainmenu90_11/mainmenu90_11.g4tx]],
                 on = @crc:list_icon_dmy_m01_on@, ok = 3791942492, off = @crc:list_icon_dmy_m01_off@}

-- 2.
local GRID = {
  {id = "album", pic = "album"},
  {id = "team", pic = "team"},
  {id = "shop", pic = "shop"},
}
local SHOP_LABEL = {@crc:inarogue_ir_shop_label@}
local ITEMS = {}
local ITEM_DEFS = {}
local TEX_SMALL = {tex = 2405639780 --[[#/menu/100_mainmenu/mainmenu90/mainmenu90_12/mainmenu90_12.g4tx]],
                   on = @crc:list_icon_dmy_s01_on@, ok = 3688370359, off = @crc:list_icon_dmy_s01_off@}

local ARC = {
  CX = 960, ROW_W = 1280, GAP = 22, SLANT = 14 * (874 / 524) / 85,
  MAIN_CY = 628, MAIN_H = 124, NEW_W = 250, NEW_BAND = 40,
  TILE_TOP = 714, TILE_H = 186, BAND_H = 50,
  HELP_W = 250, HELP_H = 70, HELP_CY = 949,
  FOCUS_S = 1.04, OL_PAD = 18,
  MAIN_LABEL_S = 1.4, NEW_LABEL_S = 0.74, HELP_LABEL_S = 0.82,
  CAP_S = {1.0, 1.0, 0.9, 0.66},             -- caption text scale by tile count
  MID_ATC_Y = 222, MID_PITCH = 108,          -- vsroute04_02 _list01 / _list02 (y, down)
  SMALL_ATC_Y = 438, SMALL_PITCH = 82,
  MID_TOUCH = {346, 918, 88},                -- mainmenu90_11 _touch_list01: centre x, w, h (item units)
  SMALL_TOUCH = {311, 848, 68},              -- mainmenu90_12 _touch_list01
  -- glyph sizes in the atlas (the builder prints them)
  PIC = {main = {192, 176}, new = {128, 128}, album = {152, 172}, team = {178, 152}, help = {224, 224},
         avatars = {192, 176}, shop = {176, 176}},
  UI_TEX = "#/menu/220_img/rogue/rogue_menu_ui.g4tx",
  SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,          -- CMND_SET_LAYER_LOCAL_SCALE (layer, sx, sy, sz, idx)
  HIT = @crc:CMND_SET_MENU_COLLISION_HIT_ALL@,             -- (layer, idx, bool): the mouse hit area of one instance
  BG_TEX = 3903144974 --[[#/menu/220_img/rogue/rogue_menu_bg.g4tx]], BG_SPRITE = @crc:rogue_ir_menu_bg@,
  BG_W = 2640,
  NODE_QUAD = @crc:icon_new01@,      -- icon_new01 (the cmn01_10 quad: 36 px, centred on the origin)
  NODE_TEXT = @crc:_text_guide01@,
  SE_MOVE = @crc:sy0005@,        -- sy0005 (cursor move)
}
local L_PLATE = 2099822935
local L_OL = 3189339758
local L_PIC = 3321928270
local N_QUAD = 8
local N_CAP = 8
local FN = {UP = @crc:inarogue_up@, DOWN = @crc:inarogue_down@,
            LEFT = @crc:inarogue_left@, RIGHT = @crc:inarogue_right@}
local LAYOUT = {
  POS = @crc:CMND_SET_LAYER_LOCAL_POS@,            -- CMND_SET_LAYER_LOCAL_POS (layer, x, y, z, idx)
  frames = 0,
  nat = nil,
  busy = false,                -- the menu's own FOCUS_SET is running (its OnChangeFocus is ignored)
  mouse = false,
  mem = {},
  closed = false,              -- Close() ran: the menu is going away
  guard = 0,
}
-- Help texts are in menu_text.toml (es and en) and editable there.
local HELP_LABEL = {@crc:inarogue_ir_help_label@}
local HELP = {
  {t = {@crc:inarogue_ir_help_1_t@}, b = {@crc:inarogue_ir_help_1_b@}},
  {t = {@crc:inarogue_ir_help_2_t@}, b = {@crc:inarogue_ir_help_2_b@}},
  {t = {@crc:inarogue_ir_help_3_t@}, b = {@crc:inarogue_ir_help_3_b@}},
  {t = {@crc:inarogue_ir_help_4_t@}, b = {@crc:inarogue_ir_help_4_b@}},
  {t = {@crc:inarogue_ir_help_5_t@}, b = {@crc:inarogue_ir_help_5_b@}},
}

local cur = 0          -- focused item (index into ITEMS, 0-based)
local items_changed = false
local SyncNativeFocus   -- below FocusItem
local vrfw_co = nil
local run = {active = false}

--@lib vrfw_menu_kit.lua#Call

local function Log(...)
  VRFW.logger.new("inarogue")(...)
end

--@lib vrfw_menu_kit.lua#Int

local function T(t, ...)
  local s = Call(@crc:CMND_TEXT_GET@, t[1])
  if type(s) ~= "string" or s == "" then
    s = t[2] or ""
  end
  return VRFW.text_fold.fill_template(s, ...)
end

local function HasRogueLoader()
  local api, mods = Call(RL_VERSION)
  return type(api) == "number" and type(mods) == "number" and math.floor(mods / 32768) % 2 == 1
end

local function ReadRun()
  local s = {active = false, phase = 0, node = 0, puntos = 0, animo = 0, best = 0, runs = 0, loader = false}
  if HasRogueLoader() then
    s.loader = true
    local exists, phase, cols, _, _, _, col, _, done = Call(RL_RUN_INFO)
    if exists == true then
      s.active, s.phase, s.node, s.cols = true, Int(phase), Int(col), Int(cols)
      s.best = Int(phase)
      s.runs = Int(done)
    end
  end
  return s
end

-- Reads the run file again into `run`: the feature files call it (they never assign the chunk's locals).
function IRM.RefreshRun()
  run = ReadRun()
  return run
end

local function ItemText(it)
  if it.id == "new" then
    return T(RN.LABEL)
  elseif it.id == "start" then
    if not SL.rogue then
      return T(TXT.ENTER)
    end
    return T(run.active and TXT.CONTINUE or TXT.START)
  elseif it.id == "team" then
    local s = Call(@crc:CMND_TEXT_GET@, TEAM_ROW.LABEL)
    return type(s) == "string" and s or ""
  elseif it.id == "help" then
    return T(HELP_LABEL)
  elseif it.id == "shop" then
    local x = type(VictoryRoadDeluxe.InaRogue.shop_extra) == "table" and VictoryRoadDeluxe.InaRogue.shop_extra.shop or nil
    if x ~= nil and type(x.text) == "function" then
      return x.text()
    end
    return T(SHOP_LABEL)
  end
  return T(TXT.ALBUM)
end

ARC.DESC = {   -- (in ARC: the chunk is near the 200-locals limit)
  continue = {@crc:inarogue_ir_desc_continue@},
  start = {@crc:inarogue_ir_desc_start@},
  enter = {@crc:inarogue_ir_desc_enter@},
  new = {@crc:inarogue_ir_desc_new@},
  album = {@crc:inarogue_ir_desc_album@},
  team = {@crc:inarogue_ir_desc_team@},
  shop = {@crc:inarogue_ir_desc_shop@},
  help = {@crc:inarogue_ir_desc_help@},
}
local function ItemGuide(it)
  local key = it.id
  if it.id == "start" then
    key = (not SL.rogue and "enter") or (run.active and "continue") or "start"
  end
  local x = type(VictoryRoadDeluxe.InaRogue.shop_extra) == "table" and VictoryRoadDeluxe.InaRogue.shop_extra[it.id] or nil
  if type(x) == "table" and type(x.desc) == "function" then
    return x.desc()               -- a graft's tile describes itself
  end
  if ARC.DESC[key] ~= nil then
    return T(ARC.DESC[key])
  end
  return ItemText(it)
end

local function ItemOf(layer, idx)
  for k, it in ipairs(ITEMS) do
    if it.layer == layer and it.idx == idx then
      return it, k - 1
    end
  end
  return nil
end

local function LayerCount(layer)
  return layer == L_MID and N_MID or N_SMALL
end

local function BuildItems()
  local keep = ITEMS[cur + 1] ~= nil and ITEMS[cur + 1].id or nil
  local A = ARC
  local x0 = A.CX - A.ROW_W / 2
  local list = {}
  N_MID = 1
  if SL.rogue and run.active then
    local mw = A.ROW_W - A.GAP - A.NEW_W
    table.insert(list, {id = "start", kind = "quad", shape = "mainrun", pic = "main", label = true, layer = L_MID,
                        idx = 0, cx = x0 + mw / 2, cy = A.MAIN_CY, w = mw, h = A.MAIN_H, band = 0})
    table.insert(list, {id = "new", kind = "quad", shape = "new", pic = "new", label = true, layer = L_MID, idx = 1,
                        cx = x0 + A.ROW_W - A.NEW_W / 2, cy = A.MAIN_CY, w = A.NEW_W, h = A.MAIN_H, band = A.NEW_BAND})
    N_MID = 2
  else
    table.insert(list, {id = "start", kind = "quad", shape = "main", pic = "main", label = true, layer = L_MID, idx = 0,
                        cx = A.CX, cy = A.MAIN_CY, w = A.ROW_W, h = A.MAIN_H, band = 0})
  end
  local tiles = {}
  for _, g in ipairs(GRID) do
    if g.when == nil or g.when(run) then
      table.insert(tiles, g)
    end
  end
  local n = math.min(#tiles, 4)
  local tw = (A.ROW_W - (n - 1) * A.GAP) / math.max(n, 1)
  for k = 1, n do
    local g = tiles[k]
    table.insert(list, {id = g.id, kind = "quad", shape = "tile" .. n, pic = g.pic or g.id, label = true,
                        cap_s = A.CAP_S[n], layer = L_SMALL, idx = k - 1, cx = x0 + tw / 2 + (k - 1) * (tw + A.GAP),
                        cy = A.TILE_TOP + A.TILE_H / 2, w = tw, h = A.TILE_H, band = A.BAND_H})
  end
  table.insert(list, {id = "help", kind = "quad", shape = "help", pic = "help", label = true, layer = L_SMALL, idx = n,
                      cx = x0 + A.ROW_W - A.HELP_W / 2, cy = A.HELP_CY, w = A.HELP_W, h = A.HELP_H, band = 0})
  local sig_old, sig_new = {}, {}
  for _, it in ipairs(ITEMS) do
    table.insert(sig_old, it.id)
  end
  for _, it in ipairs(list) do
    table.insert(sig_new, it.id)
  end
  items_changed = table.concat(sig_old, ",") ~= table.concat(sig_new, ",")
  ITEMS, N_SMALL, cur = list, n + 1, 0
  for k, it in ipairs(ITEMS) do
    if it.id == keep then
      cur = k - 1
    end
  end
end

local function SetupItem(it)
  funcLuaMenuCommand(C.TEXT, it.layer, @crc:_text_list01_on@, "", it.idx)
  funcLuaMenuCommand(C.TEXT, it.layer, @crc:_text_list01_off@, "", it.idx)
end

local function PlaceRows()
  for _, it in ipairs(ITEMS) do
    local t = it.layer == L_MID and ARC.MID_TOUCH or ARC.SMALL_TOUCH
    local sx, sy = it.w / t[2], it.h / t[3]
    local atc = it.layer == L_MID and (ARC.MID_ATC_Y + ARC.MID_PITCH * it.idx)
                or (ARC.SMALL_ATC_Y + ARC.SMALL_PITCH * it.idx)
    local x, y = it.cx - t[1] * sx, atc - it.cy
    funcLuaMenuCommand(LAYOUT.POS, it.layer, x, y, 0, it.idx)
    funcLuaMenuCommand(ARC.SCALE, it.layer, sx, sy, 1, it.idx)
  end
end

-- one sprite of the menu atlas on a 36 px cmn01_10 quad, centred at (cx, cy) screen px (y down), w x h
local function Quad(layer, idx, sprite, cx, cy, w, h)
  funcLuaMenuCommand(C.LAYER_VISIBLE, layer, idx, true)
  funcLuaMenuCommand(ARC.SCALE, layer, w / 36, h / 36, 1, idx)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, layer, CRC32(ARC.UI_TEX), CRC32(sprite), ARC.NODE_QUAD, 0, idx)
  funcLuaMenuCommand(LAYOUT.POS, layer, cx, -cy, 0, idx)
end

function ARC.para_x(it, y)
  return it.cx + ARC.SLANT * (it.cy - y)
end

function ARC.pic_place(it, pw, ph, s)
  local x, y, k
  if it.shape == "main" or it.shape == "mainrun" then
    k = 0.62 * it.h / ph
    y = it.cy
    x = it.cx - it.w / 2 + ARC.SLANT * it.h / 2 + 46 + pw * k / 2
  elseif it.shape == "help" then
    k = 0.66 * it.h / ph
    y = it.cy
    x = it.cx - it.w / 2 + ARC.SLANT * it.h / 2 + 22 + pw * k / 2
  else
    local area = it.h - it.band
    k = math.min(0.66 * area / ph, 0.5 * it.w / pw)
    y = it.cy - it.h / 2 + area / 2 + 2
    x = ARC.para_x(it, y)
  end
  return it.cx + (x - it.cx) * s, it.cy + (y - it.cy) * s, pw * k * s, ph * k * s
end

function ARC.label_place(it, s)
  local x, y, ts
  if it.shape == "main" or it.shape == "mainrun" then
    x, y, ts = it.cx + 40, it.cy, ARC.MAIN_LABEL_S
  elseif it.shape == "help" then
    x, y, ts = it.cx + 30, it.cy, ARC.HELP_LABEL_S
  else
    y = it.cy + it.h / 2 - it.band / 2
    x = ARC.para_x(it, y)
    ts = it.shape == "new" and ARC.NEW_LABEL_S or (it.cap_s or 1)
  end
  return it.cx + (x - it.cx) * s, it.cy + (y - it.cy) * s, ts * s
end

local function DrawButtons()
  local q, c = 0, 0
  local ol = false
  for k, it in ipairs(ITEMS) do
    if it.kind == "quad" and q < N_QUAD then
      local lit = (k - 1 == cur)
      local st = lit and "on" or "off"
      local s = (lit and it.shape ~= "main" and it.shape ~= "mainrun") and ARC.FOCUS_S or 1
      Quad(L_PLATE, q, "rogue_ir_plate_" .. it.shape .. "_" .. st, it.cx, it.cy, it.w * s, it.h * s)
      local p = ARC.PIC[it.pic] or {100, 100}
      local px, py, pw, ph = ARC.pic_place(it, p[1], p[2], s)
      Quad(L_PIC, q, "rogue_ir_pic_" .. it.pic .. "_" .. st, px, py, pw, ph)
      if lit then
        local P = ARC.OL_PAD
        Quad(L_OL, 0, "rogue_ir_plate_" .. it.shape .. "_ol", it.cx, it.cy, (it.w + 2 * P) * s, (it.h + 2 * P) * s)
        ol = true
      end
      if it.label and c < N_CAP then
        local lx, ly, ts = ARC.label_place(it, s)
        funcLuaMenuCommand(C.LAYER_VISIBLE, L_TXT, c, true)
        funcLuaMenuCommand(C.TEXT, L_TXT, ARC.NODE_TEXT, ItemText(it), c)
        funcLuaMenuCommand(ARC.SCALE, L_TXT, ts, ts, 1, c)
        funcLuaMenuCommand(LAYOUT.POS, L_TXT, lx, -ly, 0, c)
        c = c + 1
      end
      q = q + 1
    end
  end
  for i = q, N_QUAD - 1 do
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_PLATE, i, false)
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_PIC, i, false)
  end
  for i = c, N_CAP - 1 do
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_TXT, i, false)
  end
  if not ol then
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_OL, 0, false)
  end
end

local function ApplyRows()
  if items_changed then
    items_changed = false
    funcLuaMenuCommand(C.ANIME, L_MID, 0, T_ACTIVE, 2, T_BUTTON)
    funcLuaMenuCommand(C.ANIME, L_MID, 0, T_FOCUS, 2, T_BUTTON)
    funcLuaMenuCommand(VRFW.commands.SET_FOCUS, L_MID, 0, false)
    funcLuaMenuCommand(C.ATTACH_TRACE, L_MID, 0, CUR, false)
    LAYOUT.nat = nil
  end
  funcLuaMenuCommand(VRFW.commands.FOCUS_COUNT, L_MID, N_MID)
  funcLuaMenuCommand(VRFW.commands.FOCUS_COUNT, L_SMALL, N_SMALL)
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_MID, 0, false)
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_CURSOR, 0, false)
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_MID, 1, false)
  funcLuaMenuCommand(ARC.HIT, L_MID, 0, false)            -- mouse: LAYOUT.pointer_step (zones on the quads)
  funcLuaMenuCommand(ARC.HIT, L_MID, 1, false)
  funcLuaMenuCommand(C.ATTACH_TRACE, L_MID, 1, CUR, false)
  for k = 0, N_SMALL_LAYER - 1 do
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_SMALL, k, false)
    funcLuaMenuCommand(ARC.HIT, L_SMALL, k, false)
    funcLuaMenuCommand(C.ATTACH_TRACE, L_SMALL, k, CUR, false)
  end
  for _, it in ipairs(ITEMS) do
    SetupItem(it)
  end
  PlaceRows()
  DrawButtons()
end

local function UpdateGuideLine()
  local it = ITEMS[cur + 1]
  if it ~= nil then
    funcLuaMenuCommand(C.TEXT, L_GUIDE_LINE, @crc:_text_guide01@, ItemGuide(it), 0)
  end
end

local function UpdateButtonGuide()
  local z = {0}
  funcLuaMenuCommand(VRFW.commands.GUIDE_TEXTS, MENU, L_BTN_GUIDE, {G_ACCEPT}, {I_ENTER}, z, z, z)
  funcLuaMenuCommand(VRFW.commands.GUIDE_KEYS, MENU, L_BTN_GUIDE, {K_ENTER})
end

local function DrawBg()
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_BG, 0, true)
  funcLuaMenuCommand(ARC.SCALE, L_BG, ARC.BG_W / 36, 1080 / 36, 1, 0)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_BG, ARC.BG_TEX, ARC.BG_SPRITE, ARC.NODE_QUAD, 0, 0)
  funcLuaMenuCommand(LAYOUT.POS, L_BG, 960, -540, 0, 0)
end

-- Refreshes the items when the run changed under the open menu (abandoned, lost, started from the dock).
local function RefreshItems()
  local changed
  BuildItems()
  changed = items_changed
  ApplyRows()
  UpdateGuideLine()
  if changed and SyncNativeFocus ~= nil and not LAYOUT.closed then
    SyncNativeFocus()
  end
end

-- Asks a yes / no question with this menu's input off; answers true for yes.
local function Ask(text)
  return VRFW.menu_input.while_off(MENU, VRFW.question.ask, text)
end

-- Shows an OK window with this menu's input off; `button` is its button text.
local function Message(text, button)
  VRFW.menu_input.while_off(MENU, VRFW.question.notice, text, {button = button})
end

--@lib vrfw_menu_kit.lua#Close
local KitClose = Close
-- Every close of this menu goes through here.
local function Close(result)
  LAYOUT.closed = true
  KitClose(result)
end

local OWN_LAYERS = {{L_HEADER, 0}, {L_LOC, 0}, {L_MID, 0}, {L_MID, 1}, {L_GUIDE_LINE, 0}, {L_CURSOR, 0},
                    {L_BTN_GUIDE, 0}, {L_RET, 0}, {L_BG, 0}, {L_OL, 0}}
for k = 0, N_SMALL_LAYER - 1 do
  table.insert(OWN_LAYERS, {L_SMALL, k})
end
for k = 0, 4 do
  table.insert(OWN_LAYERS, {L_BTN, k})
end
for k = 0, N_CAP - 1 do
  table.insert(OWN_LAYERS, {L_TXT, k})
end
for k = 0, N_QUAD - 1 do
  table.insert(OWN_LAYERS, {L_PLATE, k})
  table.insert(OWN_LAYERS, {L_PIC, k})
end

local function ShowOwnLayers(visible)
  for _, l in ipairs(OWN_LAYERS) do
    funcLuaMenuCommand(C.LAYER_VISIBLE, l[1], l[2], visible)
  end
end
VictoryRoadDeluxe.InaRogue.show_own_layers = ShowOwnLayers

-- Restores this menu's layers after a child menu or the VS preview.
local function RestoreOwnLayers()
  ShowOwnLayers(true)
  ApplyRows()                 -- the anchors invisible again, the quad buttons redrawn
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_CURSOR, 0, false)
end

local function OpenChild(menu, missing, stay_hidden)
  VRFW.menu_input.set(MENU, false)
  funcLuaCommand(C.OPEN_MENU, menu)
  coroutine.yield()
  coroutine.yield()
  if not funcLuaMenuCommand(C.EXIST_MENU, menu) then
    Log("child menu missing", menu)
    VRFW.menu_input.set(MENU, true)
    Message(missing)
    return
  end
  ShowOwnLayers(false)
  while funcLuaMenuCommand(C.EXIST_MENU, menu) do
    coroutine.yield()
  end
  if stay_hidden ~= nil and stay_hidden() then
    return
  end
  run = ReadRun()                            -- the map may have started / abandoned a run
  BuildItems()
  RestoreOwnLayers()
  UpdateGuideLine()
  UpdateButtonGuide()
  VRFW.menu_input.set(MENU, true)
  LAYOUT.guard = 12
end

local function OpenAlbum()
  OpenChild(ALBUM_MENU, T(TXT.NO_ALBUM))
end

local save_watch = nil

local function SlotBusy()
  local b = VRFW.host.command(SAVE.BUSY)
  local ok = b ~= nil
  if not ok then
    return nil
  end
  return b == true
end

local function SaveStep()
  local s = save_watch
  if s == nil then
    return
  end
  local busy = SlotBusy()
  if busy == nil then
    save_watch = nil
    return
  end
  if s.sent then
    if busy then
      s.seen = true
    elseif s.seen then
      Log("save done", s.tag, s.tries)
      save_watch = nil
      return
    end
    s.frames = s.frames + 1
    if not s.seen and s.frames >= SAVE.FRAMES then
      if s.tries >= SAVE.TRIES then
        Log("save gave up", s.tag, s.tries)
        save_watch = nil
        return
      end
      s.sent = false
    end
  elseif not busy then
    s.tries = s.tries + 1
    s.sent, s.seen, s.frames = true, false, 0
    funcLuaCommand(SAVE.AUTO)
    Log("save request", s.tag, s.tries)
  end
end

local function RequestSave(tag)
  if SlotBusy() == nil then   -- a loader without CMND_VRFW_SLOT_BUSY: the plain request
    Call(SAVE.AUTO)
    Log("save request (no slot busy command)", tag)
    return
  end
  save_watch = {tag = tag, sent = false, seen = false, frames = 0, tries = 0}
  SaveStep()
end

@IR_SQUAD@

@IR_PROGRESS@

@IR_RUN@

function IRM.FadeOut()
  VRFW.menu_input.set(MENU, false)
  funcLuaCommand(VRFW.commands.FADE, 1, 0.2)
  coroutine.yield()
  for _ = 1, 90 do
    if funcLuaCommand(VRFW.commands.FADE_DONE) then
      break
    end
    coroutine.yield()
  end
end

function IRM.ReadSlots()
  local rs, act, ret, has = Call(SL.CMD)
  SL.known = type(rs) == "number"
  SL.slot, SL.active, SL.ret, SL.has = Int(rs), Int(act), Int(ret), has == true
  SL.rogue = SL.known and SL.active == SL.slot
  Log("slots", "rogue slot", SL.slot, "active", SL.active, "return", SL.ret, "rogue has game", SL.has)
end

@IR_WELCOME@

function IRM.FirstEntry()
  local changed = IRM.UnlockProgress()
  changed = changed + IRM.MarkHelpsSeen()
  DK.dress(Int(Call(DK.GET_VS)))
  if not SL.has or changed > 0 then
    -- Progress written by story or Chronicle unlocks and help pages is saved too.
    Log("INAROGUE's slot: save", SL.has and "(progress written)" or "(first save of the new INAROGUE game)")
    Call(@crc:CMND_SYSTEM_AUTO_SAVE@)   -- CMND_SYSTEM_AUTO_SAVE
    SL.has = true
  end
  local _, _, gift = Call(RL_STARTER)
  if gift == true then
    VictoryRoadDeluxe.InaRogue.welcome.run()
  end
end

-- the «Game modes» card of INAROGUE (Modes/InaRogue/inarogue.toml): entered from there, Back leaves the mode
local MODE_KEY = "VictoryRoadDeluxe.inarogue"

function IRM.Leave()
  if type(VRFW.slots) ~= "table" then
    Log("leave: no VRFW.slots (framework too old)")
    return
  end
  if VRFW.mode ~= nil and VRFW.mode.active() == MODE_KEY then
    Log("leave: back to the player's slot and the Game modes scene")
    if VRFW.mode.leave(MODE_KEY) then
      return
    end
    Log("leave: the mode did not end: the slot screen")
  end
  VRFW.menu_input.set(MENU, false)
  Log("leave: the slot screen over INAROGUE")
  local how, why = VRFW.slots.screen({ shown = function() ShowOwnLayers(false) end,
    log = function(...) Log("leave:", ...) end })
  Log("leave: stays in INAROGUE (" .. tostring(how) .. ")")
  RestoreOwnLayers()
  UpdateGuideLine()
  UpdateButtonGuide()
  VRFW.menu_input.set(MENU, true)
  LAYOUT.guard = 12
  if how == false and type(why) == "string" and why ~= "" then
    Message(why)
  end
end

local function ShowHelp()
  for i, pg in ipairs(HELP) do
    Message(string.format("[CY]%s[C]   %d/%d\n%s", T(pg.t), i, #HELP, T(pg.b)))
  end
end

local function Dispatch(it)
  Log("decide", it.id, "rogue slot", SL.rogue)
  if not SL.rogue and it.id ~= "help" then
    Log("decide", it.id, "refused: the INAROGUE save is not the loaded game (enter from the slot screen)")
    return
  end
  if it.id == "help" then
    ShowHelp()
  elseif it.id == "shop" then
    local x = type(VictoryRoadDeluxe.InaRogue.shop_extra) == "table" and VictoryRoadDeluxe.InaRogue.shop_extra.shop or nil
    if x ~= nil and type(x.open) == "function" then
      x.open()
    else
      Log("shop: no VictoryRoadDeluxe.InaRogue.shop_extra.shop hook (graft rogue_avatars) yet")
    end
  elseif it.id == "new" then
    NewGame()
  elseif it.id == "team" then
    DK.edit()
  elseif it.id == "start" then
    StartOrContinue()
  elseif it.id == "album" then
    OpenAlbum()
  end
end

local function Decide(k)
  local it = ITEMS[k + 1]
  if it == nil then
    return
  end
  Dispatch(it)
  -- Back from a window (Ask «No», Message) or a child menu with this menu still open, the native focus follows the lit row again.
  if not LAYOUT.closed then
    SyncNativeFocus()
  end
end

--@lib vrfw_menu_kit.lua#StartCo

-- Moves the focus to item k (0-based).
local function MoveFocus(k)
  local new = ITEMS[k + 1]
  if new == nil then
    return
  end
  local old = ITEMS[cur + 1]
  if old ~= nil and k ~= cur and old.kind == "main" then
    funcLuaMenuCommand(C.ANIME, old.layer, old.idx, T_ACTIVE, 2, T_BUTTON)
    funcLuaMenuCommand(VRFW.commands.SET_FOCUS, old.layer, old.idx, false)
    funcLuaMenuCommand(C.ANIME, old.layer, old.idx, T_FOCUS, 2, T_BUTTON)
    funcLuaMenuCommand(C.ATTACH_TRACE, old.layer, old.idx, CUR, false)
  end
  if new.kind == "main" then
    funcLuaMenuCommand(C.ANIME, new.layer, new.idx, T_ACTIVE, 0, T_BUTTON)
    funcLuaMenuCommand(VRFW.commands.SET_FOCUS, new.layer, new.idx, true)
    funcLuaMenuCommand(C.ATTACH_TRACE, new.layer, new.idx, CUR, true)
    funcLuaMenuCommand(C.CURSOR_LOC, new.layer, CUR, new.idx, LayerCount(new.layer))
  end
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_CURSOR, 0, false)
  cur = k
  DrawButtons()               -- the quad buttons show the lit one (plate on + outline)
  UpdateGuideLine()
end

local dock_after = false

local function DockAfter()
  local r = DK.finish()
  Log("after the dock:", tostring(r))
  if r == "closed" then
    return                    -- the dock opens again (this menu is already closed)
  end
  run = ReadRun()
  RefreshItems()
  if r == "map" then
    funcLuaCommand(C.SE, SE_DECIDE)
    IRM.OpenMap()
  elseif r == "match" then
    IRM.LaunchMatch(true)
  end
end

local match_after = false

--- Internal: The loader finds this screen's VM by this global function (the `require` of the [[hooks]] of the stem inarogue_menu).
function VictoryRoadDeluxe_inarogue_menu_screen()
end

function OnInit()
  LAYOUT.frames = 0
  LAYOUT.closed = false
  LAYOUT.mouse = false
  IRM.ReadSlots()
  if SL.rogue then
    Log("no role: creation roles cleared", tostring(Call(RL_NO_ROLE_ALL)))
  end
  run = SL.rogue and ReadRun() or {active = false}
  ITEMS, cur = {}, 0
  BuildItems()
  items_changed = false
  VRFW.param.clear(KEY_RESULT)
  -- An earlier match (VictoryRoadDeluxe.InaRogue.state 2 means in flight) that left the node at stage 3 is resolved too (no result means played again).
  local played = DK.take_played()
  if not played then
    DK.drop_stale()
  end
  dock_after = not played and DK.pending() ~= 0
  match_after = false
  if SL.rogue and run.active and not dock_after then
    local stage = Int(Call(RL_RESUME))
    -- The run file's recorded result also counts.
    match_after = stage == 3 and (played or Int(Call(MT.GET_BYTE, MT.F_STATE)) == 2 or Int(Call(RL_RECORDED)) ~= 0)
  end
  Log("open", run.active, "match_after", match_after, "played", played)
end

function OnSetupLayer(a1, a2)
  if a1 == VictoryRoadDeluxe.InaRogue.welcome.TILE then          -- the welcome gacha's tiles: shown only by its summary
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, VictoryRoadDeluxe.InaRogue.welcome.open == true)
    return
  end
  if a1 == L_HEADER then
    SetupSoccerTopCommonHeaderLayerInfo(a1, 4153539961 --[[#/menu/100_mainmenu/mainmenu90/mainmenu90_01/<LG>/mainmenu90_01.g4tx]], @crc:_header_gtxt_title02_01@, @crc:icon_header_main_dmy01@, @crc:icon_header_sub_dmy01@, @crc:mode_base01@, @crc:_header_gtxt_title02_01@, @crc:_icon_header_main_dmy01@, @crc:_icon_header_sub_dmy01@, @crc:_mode_base_dmy01@)
    SwapSoccerTopCommonHeaderMenuModeIconTexture(@crc:mode_base02@)
    UpdateHeader(3586861540)
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, a1, 359090089 --[[#/menu/220_img/rogue/rogue_mode.g4tx]], 3611235591 --[[rogue_mode_plate: INAROGUE's phoenix plate]], @crc:mode_base01@, 0, 0)
    funcLuaMenuCommand(C.TEXT, a1, @crc:_text_sub_title02@, TXT.HEADER)
  elseif a1 == L_BG then
    DrawBg()
  elseif a1 == L_TXT or a1 == L_PLATE or a1 == L_PIC or a1 == L_OL then
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, false)
    DrawButtons()
  elseif a1 == L_MID or a1 == L_SMALL then
    local n = LayerCount(a1)
    if a2 == 0 then
      funcLuaMenuCommand(VRFW.commands.FOCUS_COUNT, a1, n)
    end
    local it = ItemOf(a1, a2)
    if it == nil or a2 >= n then
      funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, false)
      funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, CUR, false)
      funcLuaMenuCommand(ARC.HIT, a1, a2, false)
      return 1
    end
    SetupItem(it)
    if it.kind ~= "main" then
      funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, false)
    end
    PlaceRows()
    if a1 == L_MID then
      funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, SIGNAL_LABEL, false)
      if a2 == 0 then
        funcLuaMenuCommand(C.FOCUS_ENABLE, a1, true)
        funcLuaMenuCommand(VRFW.commands.SET_FOCUS, a1, 0, true)
      end
    end
  elseif a1 == L_GUIDE_LINE then
    UpdateGuideLine()
  end
end

function OnOpenLayer(a1, a2)
  if a1 == VictoryRoadDeluxe.InaRogue.welcome.TILE then
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, VictoryRoadDeluxe.InaRogue.welcome.open == true)
    return
  end
  if a1 == L_MID and a2 == 0 then
    funcLuaMenuCommand(C.OPEN_LAYER, L_CURSOR, 0)
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, 0, false)
    PlaceRows()
    funcLuaMenuCommand(VRFW.commands.FOCUS_MOVE, a1, 0)
    LAYOUT.nat = {layer = L_MID, idx = 0}
    MoveFocus(0)
    UpdateButtonGuide()
    if funcLuaCommand(VRFW.commands.FADE_DONE) then
      funcLuaCommand(VRFW.commands.FADE, 0, 0.3)
    end
    if dock_after then
      dock_after = false
      StartCo(DockAfter)
    elseif match_after then
      match_after = false
      StartCo(IRM.AfterMatchBoard)
    elseif SL.rogue then
      StartCo(IRM.FirstEntry)
    end
  elseif a1 == L_SMALL or (a1 == L_MID and a2 == 1) then
    funcLuaMenuCommand(C.ANIME, a1, a2, T_ACTIVE, 2, T_BUTTON)
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, false)
    PlaceRows()
  elseif a1 == L_BG then
    DrawBg()
  elseif a1 == L_TXT or a1 == L_PLATE or a1 == L_PIC or a1 == L_OL then
    DrawButtons()
  elseif a1 == L_GUIDE_LINE then
    UpdateGuideLine()
  end
end

-- Switches off every plate of an item (Active, Focus, mark, cursor trace).
local function Unlight(it)
  if it == nil then
    return
  end
  funcLuaMenuCommand(C.ANIME, it.layer, it.idx, T_ACTIVE, 2, T_BUTTON)
  funcLuaMenuCommand(C.ANIME, it.layer, it.idx, T_FOCUS, 2, T_BUTTON)
  funcLuaMenuCommand(VRFW.commands.SET_FOCUS, it.layer, it.idx, false)
  funcLuaMenuCommand(C.ATTACH_TRACE, it.layer, it.idx, CUR, false)
end

-- the native focus goes to item `want` (list switch when needed), then the cursor / plates (MoveFocus)
local function FocusItem(want, engine_lit)
  local target = ITEMS[want + 1]
  local nat = LAYOUT.nat
  if nat == nil or nat.layer ~= target.layer then
    funcLuaMenuCommand(C.FOCUS_ENABLE, target.layer == L_MID and L_SMALL or L_MID, false)
    funcLuaMenuCommand(C.FOCUS_ENABLE, target.layer, true)
  end
  if nat == nil or nat.layer ~= target.layer or nat.idx ~= target.idx then
    LAYOUT.busy = true
    funcLuaMenuCommand(VRFW.commands.FOCUS_MOVE, target.layer, target.idx)
    LAYOUT.busy = false
  end
  LAYOUT.nat = {layer = target.layer, idx = target.idx}
  if not engine_lit and target.kind == "main" then   -- a redirected step gets the big row's Focus plate here
    funcLuaMenuCommand(C.ANIME, target.layer, target.idx, T_FOCUS, 0, T_BUTTON)
  end
  MoveFocus(want)
end

SyncNativeFocus = function()
  if ITEMS[cur + 1] == nil then
    return
  end
  LAYOUT.nat = nil
  FocusItem(cur, true)
end

local function NavTarget(dir)
  local c = ITEMS[cur + 1]
  if c == nil then
    return nil
  end
  local best, bdy, bdx = nil, nil, nil
  for k, it in ipairs(ITEMS) do
    local dy, dx = it.cy - c.cy, it.cx - c.cx
    local ok
    if dir == "left" or dir == "right" then
      ok = math.abs(dy) < 1 and (dir == "left" and dx < -1 or dir == "right" and dx > 1)
    else
      ok = (dir == "up" and dy < -1) or (dir == "down" and dy > 1)
    end
    if ok then
      local ady, adx = math.abs(dy), math.abs(dx)
      if dir == "left" or dir == "right" then
        ady, adx = adx, 0
      end
      if best == nil or ady < bdy - 1 or (math.abs(ady - bdy) <= 1 and adx < bdx) then
        best, bdy, bdx = k - 1, ady, adx
      end
    end
  end
  if best ~= nil and (dir == "up" or dir == "down") then
    local row = ITEMS[best + 1].cy
    local id = LAYOUT.mem[math.floor(row + 0.5)]
    for k, it in ipairs(ITEMS) do
      if it.id == id and math.abs(it.cy - row) < 1 then
        best = k - 1
      end
    end
  end
  return best
end

local function Nav(dir)
  local want = NavTarget(dir)
  if want == nil or want == cur then
    return
  end
  local from = ITEMS[cur + 1]
  if dir == "up" or dir == "down" then
    LAYOUT.mem[math.floor(from.cy + 0.5)] = from.id
  end
  LAYOUT.mouse = false
  if LAYOUT.ptr ~= nil then
    LAYOUT.ptr.key_step()          -- the keys own the selection until the pointer really moves again
  end
  funcLuaCommand(C.SE, ARC.SE_MOVE)
  Unlight(from)
  FocusItem(want, false)
end

function LAYOUT.pointer_step()
  if vrfw_co ~= nil or LAYOUT.closed or LAYOUT.guard > 0 or VictoryRoadDeluxe.InaRogue.welcome.open then
    LAYOUT.ptr_idle = true
    return
  end
  local P = LAYOUT.ptr
  if P == nil then
    P = VRFW.pointer.new()
    LAYOUT.ptr = P
    LAYOUT.ptr_idle = true
  end
  if LAYOUT.ptr_idle then
    LAYOUT.ptr_idle = false
    P.reset()
  end
  P.begin()
  local q = 0
  for k, it in ipairs(ITEMS) do
    if it.kind == "quad" and q < N_QUAD then
      P.inst(L_PLATE, q, it.w / 2, it.h / 2, k - 1)
      q = q + 1
    end
  end
  local ev = P.poll()
  local k = ev.click or ev.hover
  if k == nil or ITEMS[k + 1] == nil then
    return
  end
  if k ~= cur then
    LAYOUT.mouse = true
    if ev.click == nil then
      funcLuaCommand(C.SE, ARC.SE_MOVE)
    end
    Unlight(ITEMS[cur + 1])
    FocusItem(k, false)
  end
  if ev.click ~= nil then
    if ITEMS[k + 1].layer == L_SMALL then
      funcLuaCommand(C.SE, SE_OK)
    end
    StartCo(Decide, k)
  end
end

function OnFunction(a1, a2)
  local id = a1
  if a1 ~= FN.UP and a1 ~= FN.DOWN and a1 ~= FN.LEFT and a1 ~= FN.RIGHT then
    id = a2
  end
  local dir = (id == FN.UP and "up") or (id == FN.DOWN and "down") or (id == FN.LEFT and "left")
              or (id == FN.RIGHT and "right") or nil
  if dir == nil then
    return
  end
  if vrfw_co == nil and not LAYOUT.closed then
    Nav(dir)
  end
  return 1
end

-- moved it (a window closing, the menu input coming back): then the native focus goes back to the lit row
function OnChangeFocus(a1, a2)
  if (a1 ~= L_MID and a1 ~= L_SMALL) or VictoryRoadDeluxe.InaRogue.welcome.open then
    return
  end
  if LAYOUT.busy or not funcLuaMenuCommand(C.FOCUS_ACTIVE, a1) then
    return
  end
  local ret = funcLuaMenuCommand(VRFW.commands.FOCUSED_INSTANCE, a1)
  if type(ret) ~= "number" or ret < 0 or ret >= LayerCount(a1) then
    return
  end
  local _, k = ItemOf(a1, ret)
  if k == nil then
    return
  end
  if funcLuaMenuCommand(VRFW.commands.POINTER_MOVED) == true then
    LAYOUT.mouse = true
  end
  if not LAYOUT.mouse or vrfw_co ~= nil then
    if k ~= cur then
      Unlight(ITEMS[k + 1])
      LAYOUT.nat = {layer = a1, idx = ret}
      FocusItem(cur, false)
    end
    return
  end
  if k ~= cur then
    Unlight(ITEMS[cur + 1])
  end
  LAYOUT.nat = {layer = a1, idx = ret}
  FocusItem(k, true)
end

local function DecideFocus(a1, a2)
  if VictoryRoadDeluxe.InaRogue.welcome.input() then           -- the welcome gacha's summary closes
    return
  end
  if vrfw_co ~= nil or LAYOUT.guard > 0 or (a1 ~= L_MID and a1 ~= L_SMALL) then
    return
  end
  if LAYOUT.ptr ~= nil and LAYOUT.ptr.owns() then
    return
  end
  local idx = a2
  if type(idx) ~= "number" or idx < 0 or idx >= LayerCount(a1) then
    idx = funcLuaMenuCommand(VRFW.commands.FOCUSED_INSTANCE, a1)
  end
  local _, k = ItemOf(a1, idx)
  if k == nil then
    return
  end
  -- Keys decide the lit row (cur, the one the guide line describes).
  if k ~= cur and not LAYOUT.mouse and ITEMS[cur + 1] ~= nil then
    Log("decide: engine row", k, "-> lit row", cur)
    k = cur
    a1 = ITEMS[cur + 1].layer
  end
  if a1 == L_SMALL then
    funcLuaCommand(C.SE, SE_OK)   -- the middle item plays its own sound (objbin CMenuSoundCmdProperty)
  end
  StartCo(Decide, k)
end
OnDecideFocus = DecideFocus

function OnEnter(a1, a2)
  if VictoryRoadDeluxe.InaRogue.welcome.input() then           -- the welcome gacha's summary closes
    return 1
  end
  if a1 == L_BTN or a1 == L_RET then
    return 1
  end
  if a1 == L_MID or a1 == L_SMALL then
    DecideFocus(a1, a2)
  end
end

function OnBack(a1)
  if VictoryRoadDeluxe.InaRogue.welcome.input() then           -- the welcome gacha's summary closes
    return 1
  end
  if vrfw_co ~= nil or LAYOUT.guard > 0 then
    return 1
  end
  funcLuaCommand(C.SE, SE_BACK)
  if SL.rogue then
    StartCo(IRM.Leave)            -- the scene's root: Back = the slot screen
    return 1
  end
  Close(0)
  return 1
end

-- frame-calls: own screen: polls the pointer each Step (no engine input event yet); rows are placed over the first
-- 60 Steps after the open only.
function Step()
  if LAYOUT.guard > 0 then
    LAYOUT.guard = LAYOUT.guard - 1
  end
  if funcLuaMenuCommand(VRFW.commands.POINTER_MOVED) == true then
    LAYOUT.mouse = true
  end
  if LAYOUT.frames < 60 then
    LAYOUT.frames = LAYOUT.frames + 1
    PlaceRows()
  end
  LAYOUT.pointer_step()
  if save_watch ~= nil then
    pcall(SaveStep)
  end
  if vrfw_co ~= nil then
    if coroutine.status(vrfw_co) == "dead" then
      vrfw_co = nil
    else
      local ok, err = coroutine.resume(vrfw_co)
      if not ok then
        PRINT("inarogue_menu: " .. tostring(err))
        Log("error", tostring(err))
        vrfw_co = nil
        VRFW.menu_input.set(MENU, true)
      elseif coroutine.status(vrfw_co) == "dead" then
        vrfw_co = nil
      end
    end
  end
end
