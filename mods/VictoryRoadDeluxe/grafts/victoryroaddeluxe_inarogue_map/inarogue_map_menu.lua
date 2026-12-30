INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")   -- header helpers (soccer top inc) + general window inc

--@lib victoryroaddeluxe_inarogue_art.lua#Art
local TXT = {
  -- Atlas sprites (DrawTitle).
  NO_MATCH = {@crc:VictoryRoadDeluxe.InaRogue.map.no_match@},
  RECRUIT_ASK_ONE = {@crc:VictoryRoadDeluxe.InaRogue.map.recruit_ask_one@},
  RECRUIT_ASK = {@crc:VictoryRoadDeluxe.InaRogue.map.recruit_ask@},
  RECRUIT_ASK_BANK_ONE = {@crc:VictoryRoadDeluxe.InaRogue.map.recruit_ask_bank_one@},
  RECRUIT_ASK_BANK = {@crc:VictoryRoadDeluxe.InaRogue.map.recruit_ask_bank@},
  RECRUIT_JOIN = {@crc:VictoryRoadDeluxe.InaRogue.map.recruit_join@},
  RECRUIT_BANK = {@crc:VictoryRoadDeluxe.InaRogue.map.recruit_bank@},
  RECRUIT_DECLINED = {@crc:VictoryRoadDeluxe.InaRogue.map.recruit_declined@},
  RECRUIT_NONE = {@crc:VictoryRoadDeluxe.InaRogue.map.recruit_none@},
  RECRUIT_WHATIF_ONE = {@crc:VictoryRoadDeluxe.InaRogue.map.whatif_ask_one@},
  RECRUIT_WHATIF = {@crc:VictoryRoadDeluxe.InaRogue.map.whatif_ask@},
  RECRUIT_WHATIF_BANK_ONE = {@crc:VictoryRoadDeluxe.InaRogue.map.whatif_ask_bank_one@},
  RECRUIT_WHATIF_BANK = {@crc:VictoryRoadDeluxe.InaRogue.map.whatif_ask_bank@},
  GACHA_NEW = {@crc:VictoryRoadDeluxe.InaRogue.map.gacha_new@},
  GACHA_DUPE = {@crc:VictoryRoadDeluxe.InaRogue.map.gacha_dupe@},
  GACHA_NONE = {@crc:VictoryRoadDeluxe.InaRogue.map.gacha_none@},
  PENDING = {@crc:VictoryRoadDeluxe.InaRogue.map.pending@},
  SIGN_CLEAR = {@crc:VictoryRoadDeluxe.InaRogue.map.sign_clear@},
  BOSS_DONE = {@crc:VictoryRoadDeluxe.InaRogue.map.boss_done@},
  ASK_QUIT = {@crc:VictoryRoadDeluxe.InaRogue.map.ask_quit@},
  ERROR = {@crc:VictoryRoadDeluxe.InaRogue.map.error@},
  NO_LOADER = {@crc:VictoryRoadDeluxe.InaRogue.map.no_loader@},
}

local MENU = @crc:inarogue_map_menu@
local KEY_RESULT = @crc:evt_rogue_map_result@

local RL = {
  VERSION = @crc:CMND_VRFW_LOADER_VERSION@,
  INFO = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_INFO@,
  START = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_START@,     -- (seed) -> code, seed
  NODE = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_NODE@,
  EDGE = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_EDGE@,
  MOVE = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_MOVE@,       -- (to) -> code (the node becomes the one in progress, stage 1)
  STAGE = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_STAGE@,     -- (stage) -> code (2 = the line event is done)
  RESUME = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_RESUME@,
  MATCH = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_MATCH@,     -- (node) -> ok, game, diff, stadium, kind, level, rival, emblem
  CLEAR = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_CLEAR@,     -- () -> code, isBoss
  NEXT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_NEXT_PHASE@, -- () -> code, phase
  ABANDON = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_ABANDON@, -- () -> code
  RECRUIT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_RECRUIT@,
  SET_HDL = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_SET_HDL@, -- (slot, hdl) -> code
  SLOT_ROGUE = @crc:CMND_VICTORYROADDELUXE_INAROGUE_SLOT@,  -- () -> rogueSlot, active, returnSlot, hasGame
  -- (0) -> the offer in progress; (1, i) -> its question i; (2, i) -> takes it; (3) -> closes it; (4, what) -> opens one;
  -- (5) -> its cards
  OFFER = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_OFFER@,
  EMBLEM = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_EMBLEM@,
  KIND = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_MAP_KIND@,     -- (-1) -> kinds, lines; (i) -> the node kind i
  LINE = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_MAP_LINE@,     -- (i) -> the line event i
  SCREEN = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_MAP_SCREEN@, -- () -> the screen's layout
  ITEMS = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_ITEM_BOARD@,  -- (0) -> {coins, slots, items, incoming = the one with no slot}
}
local PL = {
  GET_VS = @crc:CMND_GET_VS_USE_TEAM_SET@,
  -- 193693077 places and keeps the 11v11 and 5v5 teams of the dock linked (the recruit joins both)
  IDX_HDL = @crc:CMND_REJECT_ALIGN_HUMAN@,   -- the position lookup is VRFW.commands.TEAM_POSITION_MEMBER, read where it runs
}
local CMD_CHARA_INFO = @crc:CMND_GET_CHARA_INFO@   -- (param, 0) -> ok, name
-- the stages of the node in progress (run file), and the states of a node on the map (0: locked)
local ST = {ARRIVED = 1, NODE = 2, NEXT = 1, CLEAR = 2, CUR = 3, VISITED = 4}
-- The node kinds and line events of Rogue/map_nodes.toml (RL.KIND / RL.LINE), read once when the map first opens:
-- KIND_OF[number] = the kind's row, K.<id> = its number; LINE_OF[road number] = the line event, LINE.<id> = its number.
local KIND_OF, K, LINE_OF, LINE = nil, {}, {}, {}
local function IsMatchKind(k)
  local x = KIND_OF ~= nil and KIND_OF[k] or nil
  return x ~= nil and x.match
end
local function AlwaysShown(k)
  local x = KIND_OF ~= nil and KIND_OF[k] or nil
  return x ~= nil and x.always
end

local L_ROW = @crc:save01_02_list_item@        -- save01_02_list_item (1 instance: the input anchor, off screen)
local L_HEADER = @crc:mainmenu90_01_header@      -- mainmenu90_01_header
local L_GUIDE_LINE = @crc:mainmenu90_05_content_guide_line01@ -- mainmenu90_05_content_guide_line01
local L_CURSOR = @crc:cmn05_01_cursor@     -- cmn05_01_cursor
local L_BTN_GUIDE = @crc:mainmenu01_06_base_button_guide@  -- mainmenu01_06_base_button_guide
local L_BTN = @crc:mainmenu01_07_button_guide@           -- mainmenu01_07_button_guide
local L_RET = @crc:mainmenu01_10_return_arrow_button_guide@        -- mainmenu01_10_return_arrow_button_guide
-- the map's own layers
local LY = {
  BG = @crc:inarogue_map_bg@,
  LINE = @crc:inarogue_map_line@,
  PLAT = @crc:inarogue_map_plat@,
  PIECE = @crc:inarogue_map_piece@,
  TAG = @crc:inarogue_map_tag@,  -- the plates of the signs
  HERE = @crc:inarogue_map_here@,
  LEV = @crc:inarogue_map_lev@,  -- line-event icons (Tienda / Gacha / Tragaperras)
  EMB = @crc:inarogue_map_emb@,
  HINT = @crc:inarogue_map_hint@,  -- 2 instances: "more map" arrows (0 left, 1 right)
  RUNNER = @crc:inarogue_map_runner@,  -- inarogue_map_runner: 0 shadow, 1 the runner sprite
}
local N_LEV = 24
local N_PIECES, N_LINES = 50, 90

local C = {
  TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@, LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
  LOAD_TEX = @crc:CMND_LOAD_MENU_RES_TEXTURE@,
  SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,         -- (layer, sx, sy, sz, idx)
  ATTACH_TRACE = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@,  -- (layer, idx, label, bool)
  OPEN_LAYER = @crc:CMND_OPEN_LAYER@,
  CURSOR_LOC = @crc:CMND_SET_CURSOR_LOCATOR@,     -- (layer, label, idx, count)
  GUIDE_OPT = 1432240275,   -- the footer's texts and keys are VRFW.commands.GUIDE_TEXTS / GUIDE_KEYS, read where they are sent
  SE = @crc:CMND_SND_PLAY_SE@, CLOSE_MENU = @crc:CMND_CLOSE_MENU_OBJECT@,
  FADE_DONE = @crc:CMND_BRIGHT_IS_CLOSED@,   -- the fade itself is VRFW.commands.FADE, read where it runs
  TEXT_VISIBLE = @crc:CMND_SET_MENU_TEXT_VISIBLE@,
  OPEN_MENU = @crc:CMND_OPEN_MENU_OBJECT@, EXIST_MENU = @crc:CMND_IS_EXIST_MENU_OBJECT@,
}
local CUR = @crc:cursor@                          -- crc32("cursor"): the anchor row's cursor label
local PIECE_CURSOR = 3673682654                 -- piece objbin label: cmn05_01_cursor on _pos_atc_cur01
local PIECE_HERE = 3760256869                   -- piece objbin label: the destination bubble on _pos_base01
local FN = {QUIT = @crc:rogue_map_quit@, UP = @crc:rogue_map_up@, DOWN = @crc:rogue_map_down@,
            LEFT = @crc:rogue_map_left@, RIGHT = @crc:rogue_map_right@, ITEMS = @crc:VictoryRoadDeluxe.InaRogue.map_items@}
local G_QUIT = 1330251112 --[[Abandonar]]
-- the items screen over the map (Menus/items): its menu, what it is told and answers, its texts
local ITEMS = {MENU = @crc:inarogue_items_menu@, CHOICE = "VictoryRoadDeluxe.InaRogue.Items.Choice",
               TAKEN = "VictoryRoadDeluxe.InaRogue.Items.Taken", KEY = @crc:VictoryRoadDeluxe.InaRogue.items_title@,
               COINS = {@crc:VictoryRoadDeluxe.InaRogue.items_coins_shown@}, LIVES = {@crc:VictoryRoadDeluxe.InaRogue.run_lives@}}
local SE_OK, SE_DECIDE, SE_BACK = @crc:sy0000@, @crc:sy0010@, @crc:sy0006@
local ROW_MESHES = {@crc:_list_base_s01_on@, @crc:_list_base_s01_off@, @crc:_list_icon_dmy_s01_on@, @crc:_list_icon_dmy_s01_off@, @crc:_list_base_s01_ol@, @crc:_list_base_s01_ok@, @crc:_list_icon_dmy_s01_ok@}

-- art
local TEX_PIECE = "#/menu/30_vsroute/vsroute00/vsroute00_05/<LG>/vsroute00_05.g4tx"
-- Texture of the runner (rogue_map_marker_build.py).
local NODE_EMBLEM, MESH_EMBLEM = @crc:icon_em_dmy01@, @crc:_icon_em_dmy01@
local MESH_BASE = @crc:_route_base01@
local MESH_RING = @crc:_vsroute_focus_ring01@    -- the piece's «next node» ring mesh (name not known)
-- the piece's effect meshes the map hides; the numbers are meshes of vsroute00_05_town_map_piece whose names are not known
local PIECE_HIDE = {@crc:_vsroute_focus_shadow01@, @crc:_eff_close_add01@, @crc:_icon_em_dmy01_add@, @crc:_eff_ring01@,
                    @crc:_eff_ring02@, @crc:_eff_line01@, @crc:_eff_par01@, @crc:_eff_par02@, @crc:_eff_light01@}
local SPR_START, SPR_FOG = @crc:icon_vsroute_start01@, @crc:icon_vsroute_unknown02@
-- Uses the atlas sprite when the board has that emblem, else the team's own small emblem texture.
local crest_of = {}
local seeded_of = {}            -- pick -> seeded board sprite name ("" none)
local emblems_in = false   -- a rival emblem came in: the map is drawn again once no screen coroutine runs
local RT = {
  BOSS_PRIZE = {@crc:inarogue_ir_loot_boss@},
  RIVAL = {@crc:inarogue_rmap_rival@},
  CHEST = {@crc:inarogue_rmap_cofre@},
  FORM = {@crc:inarogue_rmap_form@},
  FULL = {@crc:inarogue_rmap_full@},
  EMPTY = {@crc:inarogue_rmap_empty@},
  USE_GEAR = {@crc:inarogue_rmap_use_gear@},
  USE_MOVE = {@crc:inarogue_rmap_use_move@},
}
local LOOT = {
  CMD = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_LOOT@,
  ADD = @crc:CMND_ADD_ITEM_ONLY@,                   -- CMND_ADD_ITEM_ONLY (item, n)
  SALT_COFRE = 1, SALT_BOSS = 2,
}
local G = {}                     -- the screen's layout ([config.inarogue.map_screen], names in capitals; ReadScreen)
local TITLE_ADV = {}            -- the advance of the title's digits 0 .. 9
local TITLE_I0, TITLE_DIGITS = 2, 3
local MODE_ICON_NODE = @crc:mode_base01@
local GACHA = {
  [1] = {3470114373, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_01@}},
  [2] = {2306196629, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_02@}},
  [3] = {3021335845, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_03@}},
  [4] = {104149301, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_04@}},
  [5] = {995432581, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_05@}},
  [6] = {2096456277, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_06@}},
  [7] = {1100303333, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_07@}},
  [8] = {3284524084, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_08@}},
  [9] = {4272289156, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_09@}},
  [10] = {954811472, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_10@}},
  [11] = {92892640, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_11@}},
  [12] = {1109989168, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_12@}},
  [13] = {2135506560, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_13@}},
  [14] = {3446268560, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_14@}},
  [15] = {4027173664, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_15@}},
  [16] = {3081351664, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_16@}},
  [17] = {2328467520, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_17@}},
  [18] = {144248721, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_18@}},
  [19] = {905520673, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_19@}},
  [20] = {3195877118, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_20@}},
  [21] = {2199723854, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_21@}},
  [22] = {3300746654, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_22@}},
  [23] = {4192029742, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_23@}},
  [24] = {1274908734, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_24@}},
  [25] = {1990048142, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_25@}},
  [26] = {826131294, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_26@}},
  [27] = {207481582, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_27@}},
  [28] = {2383248703, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_28@}},
  [29] = {3010286735, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_29@}},
  [30] = {1965155675, {@crc:VictoryRoadDeluxe.InaRogue.map.constellation_30@}},
}
local PU = {DRAW = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_GACHA_DRAW@,
            RESULT_MENU = @crc:chara_pack_result_menu@, COUNT_KEY = 1872993680, PRE_RESULT = 2490454692,
            GRANT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_GACHA_GRANT@, TRIES = 20}

local has_loader = false
local run = nil
-- The signs under the nodes: the layer of their words (a list item used as a text line), the widths of the
-- rogue_sign_<width> plates, and what each text id writes ({its words in capitals, their width at text scale 1}).
local SIGN = {LAYER = @crc:inarogue_map_sign@, PLATES = {80, 104, 128, 152, 176, 200, 224}, known = {}}
local nodes = {}       -- 0-based: {col, slot, kind, pick, state}
local edges = {}       -- 0-based: {from, to, walked}
local n_nodes, n_edges = 0, 0
local reach = {}       -- 1-based list of reachable node indices (top to bottom)
local focus = 1        -- index into reach
local shown = -1       -- piece INSTANCE that has the cursor
local cam = 0
local inst_node = {}   -- piece / plat / tag instance -> node index (this layout)
local node_inst = {}   -- node index -> instance (visible nodes only)
local line_edge = {}   -- line instance -> edge index
local lev_edge = {}    -- line-event instance -> edge index
local vrfw_co = nil
local Kit, Ptr, Call, Log       -- set in OnInit
local pending = 0
local leaving = false   -- the map is closing: nothing opens over it any more

local MS = {
  HIT = @crc:CMND_SET_MENU_COLLISION_HIT_ALL@,
  HOVER = @crc:CMND_SET_ON_CHANGE_FOCUS_MOUSE@,
  FOCUS_ENABLE = @crc:CMND_SET_ENABLE_CTRL_FOCUS@, FOCUS_ACTIVE = @crc:CMND_IS_CTRL_FOCUS_ACTIVE@,   -- the focus move is VRFW.commands.FOCUS_MOVE, read where it runs
  CHECK_INPUT = @crc:CMND_CHECK_INPUT_CMD@, MENU_CTRL = @crc:MENU_CTRL@,        -- CMND_CHECK_INPUT_CMD (ctrl, cmd) -> bool
  WHEEL_UP = @crc:CMD_VRFW_WHEEL_UP@, WHEEL_DOWN = @crc:CMD_VRFW_WHEEL_DOWN@,
  HIT_W = 84, HIT_UP = 88, HIT_DOWN = 48,               -- hit box around the platform centre (layout units, y up)
}
local decided = false
local pan = 0
--@lib vrfw_menu_kit.lua#Pointer
local FX = {
  BOB = 5, PULSE = 0.045, PERIOD = 72,                  -- px up / down, scale +-4.5 %, frames per cycle
  LOCKED = {0.55, 0.55, 0.62}, CLEARED = {0.9, 0.9, 0.9}, WALK = {1, 1, 1},
  DEAD = {0.3, 0.3, 0.36},
  BLUE = {0.28, 0.6, 1.0},
}
local anim_k, anim_t = -1, 0   -- platform instance being animated, frame counter
-- platform instance -> its pointer box {x, y, w, h, sure}: asked of the game when the platform is drawn and once more the
-- frame after (sure = the two answers matched), never again until it is drawn anew (DrawNode, Layout)
local plat_box = {}
-- Platform text constants.
local RN = {
  BOX = 96, FOOT = 93,          -- cell box (3x of 32) and its feet line
  SPEED = 9,                    -- px per frame while running
  OFF_X = -66, OFF_Y = 22,      -- feet: left of the platform centre, on its surface
  SHADOW = @crc:mk_shadow@, SHADOW_W = 60, SHADOW_H = 20,
  UNKNOWN = 2783535388,
  DEFAULT = "mk_mark_raimon",
  AVATAR_GET = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_AVATAR_GET@,
  IDLE_DIR = 4,
  MIRROR = {[1] = true, [2] = true, [3] = true},
  TAN = 0.41421356,             -- tan(22.5 deg): the 8 direction sectors
}
local RN_ANIM = {
  idle = {[4] = {{1, 16}, {2, 2}, {53, 16}, {3, 2}}},
  run = {
    [0] = {{37, 2}, {36, 6}, {37, 2}, {18, 4}, {38, 2}, {39, 6}, {38, 2}, {18, 4}},
    [1] = {{33, 2}, {32, 6}, {33, 2}, {14, 4}, {34, 2}, {35, 6}, {34, 2}, {14, 4}},
    [2] = {{29, 2}, {28, 6}, {29, 2}, {10, 4}, {30, 2}, {31, 6}, {30, 2}, {10, 4}},
    [3] = {{25, 2}, {24, 6}, {25, 2}, {6, 4}, {26, 2}, {27, 6}, {26, 2}, {6, 4}},
    [4] = {{21, 2}, {20, 6}, {21, 2}, {0, 4}, {22, 2}, {23, 6}, {22, 2}, {0, 4}},
    [5] = {{25, 2}, {24, 6}, {25, 2}, {6, 4}, {26, 2}, {27, 6}, {26, 2}, {6, 4}},
    [6] = {{29, 2}, {28, 6}, {29, 2}, {10, 4}, {30, 2}, {31, 6}, {30, 2}, {10, 4}},
    [7] = {{33, 2}, {32, 6}, {33, 2}, {14, 4}, {34, 2}, {35, 6}, {34, 2}, {14, 4}},
  },
}
local rn = nil
local rn_ready = false -- the map layers are open (the runner draws from then on)

--@lib vrfw_menu_kit.lua#Int

local function WorldX(col)
  return G.X0 + col * G.DX
end

local function XY(n)
  return WorldX(n.col) - cam, G.CY + n.slot * G.DY
end

local board = {fog = true, reveal_boss = true}

-- Returns whether the node is fogged: with the fog of war the node keeps showing its kind and only who is there is hidden.
local function Fogged(n)
  return not board.fog and run ~= nil and n.col > run.curCol + G.REVEAL
end

-- Returns whether the platform has no rival.
local function Hidden(i)
  local n = nodes[i]
  if n == nil or n.kind == K.start or not IsMatchKind(n.kind) then
    return false
  end
  if not board.fog then
    return Fogged(n) and not AlwaysShown(n.kind)
  end
  if n.state == ST.CLEAR or n.state == ST.CUR or n.state == ST.VISITED then
    return false
  end
  if n.kind == K.boss and board.reveal_boss then
    return false
  end
  if pending == 0 then
    for _, r in ipairs(reach) do
      if r == i then
        return false
      end
    end
  end
  return true
end

local function MaxCam()
  return WorldX(run.cols - 1) + G.X0 - G.SW
end

local function UpdateCamera()
  local span = (run.cols - 1) * G.DX
  if span + 2 * G.X0 <= G.SW then
    cam = G.X0 - (G.SW - span) / 2
    return
  end
  local col = run.curCol
  if reach[focus] ~= nil then
    col = nodes[reach[focus]].col
  end
  cam = math.max(0, math.min(WorldX(col) - G.FOCUS_X + pan * G.DX, MaxCam()))
end


local function Quad(layer, idx, sprite, x, y, w, h)
  Kit.textured_quad(layer, idx, CRC32(ART.map), CRC32(sprite), x, y, w, h)
end

-- Reads the screen's layout once (the mod's data: it does not change while the game runs).
local function ReadScreen()
  if next(G) ~= nil then
    return
  end
  local s = Call(RL.SCREEN)
  if type(s) ~= "table" or type(s.g) ~= "table" or type(s.title_advance) ~= "table" then
    Log("no map screen layout")
    return
  end
  for k, v in pairs(s.g) do
    G[string.upper(k)] = v
  end
  TITLE_ADV = s.title_advance
end

-- Reads the node kinds and line events once (they come from the mod's data and do not change while the game runs).
local function ReadKinds()
  if KIND_OF ~= nil then
    return
  end
  KIND_OF = {}
  local nk, nl = Call(RL.KIND, -1)
  for i = 0, Int(nk) - 1 do
    local ok, id, code, match, always, plat, icon, colour, sign, title, action = Call(RL.KIND, i)
    if ok == true then
      KIND_OF[Int(code)] = {id = id, match = match == true, always = always == true, plat = plat or "",
                            icon = icon or "", colour = colour, sign = sign, title = title, action = action}
      K[id] = Int(code)
    end
  end
  for i = 0, Int(nl) - 1 do
    local ok, id, road, sprite, title = Call(RL.LINE, i)
    if ok == true then
      LINE_OF[Int(road)] = {sprite = sprite or "", title = title}
      LINE[id] = Int(road)
    end
  end
  Log("map nodes", Int(nk), "kinds", Int(nl), "line events")
end

local function ReadRun()
  run, nodes, edges, reach, n_nodes, n_edges = nil, {}, {}, {}, 0, 0
  local api, mods = Call(RL.VERSION)
  has_loader = type(api) == "number" and type(mods) == "number" and math.floor(mods / 32768) % 2 == 1
  if not has_loader then
    return
  end
  ReadKinds()
  local exists, phase, cols, nn, ne, cur, curCol, seed, _, budget, _, stage, _, _, _, fog, rboss, coins, rules, lives = Call(RL.INFO)
  if exists ~= true then
    local code, s = Call(RL.START, 0)
    Log("no run: new run, code", Int(code), "seed", tostring(s))
    exists, phase, cols, nn, ne, cur, curCol, seed, _, budget, _, stage, _, _, _, fog, rboss, coins, rules, lives = Call(RL.INFO)
    if exists ~= true then
      return
    end
  end
  run = {phase = Int(phase), cols = Int(cols), cur = Int(cur), curCol = Int(curCol), seed = seed, budget = Int(budget),
         coins = Int(coins), lives = Int(lives), rules = type(rules) == "string" and rules or ""}
  board.fog = type(fog) ~= "number" or fog ~= 0
  board.reveal_boss = type(rboss) ~= "number" or rboss ~= 0
  n_nodes, n_edges = Int(nn), Int(ne)
  pending = Int(stage)
  for i = 0, n_nodes - 1 do
    local ok, col, slot, kind, pick, state = Call(RL.NODE, i)
    if ok == true then
      nodes[i] = {col = Int(col), slot = Int(slot), kind = Int(kind), pick = pick, state = Int(state), idx = i}
      local k = Int(kind)
      if IsMatchKind(k) then
        local okm, _, _, _, _, level, rival, emblem = Call(RL.MATCH, i)
        if okm == true then
          nodes[i].rival = type(rival) == "string" and rival or nil
          nodes[i].level = Int(level)
          nodes[i].emblem = VRFW.ids.unsigned(emblem)
        end
      end
      if Int(state) == ST.NEXT then
        table.insert(reach, i)
      end
    end
  end
  for i = 0, n_edges - 1 do
    local ok, a, b, walked, ev, coin = Call(RL.EDGE, i)
    if ok == true then
      edges[i] = {from = Int(a), to = Int(b), walked = walked == true, ev = Int(ev), coin = Int(coin)}
    end
  end
  if pending > 0 and nodes[run.cur] ~= nil then
    reach = {run.cur}              -- the node in progress: Aceptar continues it (audit A19)
  end
  table.sort(reach, function(a, b) return nodes[a].slot < nodes[b].slot end)
  focus = math.max(1, math.min(focus, #reach))
  Log("run phase", run.phase, "cols", run.cols, "nodes", n_nodes, "edges", n_edges, "cur", run.cur, "reach", #reach,
      "seed", tostring(seed))
end

local function EmbLog(n, src, name)
  if n.emb_src ~= src then
    n.emb_src = src
    Log("emblem", n.idx, n.kind, src, tostring(name))
  end
end

-- A texture the platforms show came in.
local function EmblemIn()
  emblems_in = true
end

-- Whether the texture `path` is in; one that is not is loaded, and the platforms are drawn again when it comes.
local function TextureIn(path)
  if VRFW.paint.texture_in(path) then
    return true
  end
  VRFW.paint.texture(path, "VictoryRoadDeluxe.inarogue_map.emblem", EmblemIn)
  return false
end

local function Emblem(n)
  if type(n.emblem) == "number" and n.emblem ~= 0 then
    local c = crest_of[n.emblem]
    if c == nil then
      local board, own = Call(RL.EMBLEM, n.emblem)
      c = {board = type(board) == "string" and board or "", own = type(own) == "string" and own or ""}
      crest_of[n.emblem] = c
    end
    if c.board ~= "" then
      EmbLog(n, "board", c.board)
      return CRC32(VRFW.atlases.VS_ROUTE_EMBLEMS), CRC32(c.board)
    end
    local name = c.own ~= "" and c.own or nil
    if name ~= nil then
      local path = VRFW.atlases.EMBLEM_FOLDER .. name .. "_s.g4tx"
      if not TextureIn(path) then
        EmbLog(n, "loading", name)
        return nil
      end
      EmbLog(n, "own", name .. "_s01")
      return CRC32(path), CRC32(name .. "_s01")
    end
  end
  -- No rival emblem is known (a node kind without a match, or an emblem with no texture).
  if type(n.pick) ~= "number" then
    return nil
  end
  local s = seeded_of[n.pick]
  if s == nil then
    local _, _, seeded = Call(RL.EMBLEM, 0, n.pick)
    s = type(seeded) == "string" and seeded or ""
    seeded_of[n.pick] = s
  end
  if s == "" then
    return nil
  end
  EmbLog(n, "seeded", s)
  return CRC32(VRFW.atlases.VS_ROUTE_EMBLEMS), CRC32(s)
end

local alive = {}
local function UpdateAlive()
  alive = {}
  if run == nil then
    return
  end
  alive[run.cur] = true
  local todo = {run.cur}
  while #todo > 0 do
    local a = table.remove(todo)
    for i = 0, n_edges - 1 do
      local e = edges[i]
      if e ~= nil and e.from == a and not alive[e.to] then
        alive[e.to] = true
        todo[#todo + 1] = e.to
      end
    end
  end
end

local function Dead(i)
  local n = nodes[i]
  return n ~= nil and not alive[i] and n.kind ~= K.start and n.state ~= ST.CLEAR and n.state ~= ST.CUR and
      n.state ~= ST.VISITED
end

-- Returns whether a road can no longer be walked.
local function DeadEdge(e)
  return not e.walked and (Dead(e.to) or not alive[e.from])
end

local function Layout()
  inst_node, node_inst, line_edge, lev_edge = {}, {}, {}, {}
  plat_box = {}
  if run == nil then
    return
  end
  UpdateAlive()
  UpdateCamera()
  local k = 0
  for i = 0, n_nodes - 1 do
    local n = nodes[i]
    if n ~= nil and k < N_PIECES then
      local x = XY(n)
      if x > -G.DX and x < G.SW + G.DX then
        inst_node[k], node_inst[i] = i, k
        k = k + 1
      end
    end
  end
  local l = 0
  for i = 0, n_edges - 1 do
    local e = edges[i]
    if e ~= nil and l < N_LINES and nodes[e.from] ~= nil and nodes[e.to] ~= nil then
      local xa, xb = XY(nodes[e.from]), XY(nodes[e.to])
      if math.max(xa, xb) > -G.DX and math.min(xa, xb) < G.SW + G.DX then
        line_edge[l] = i
        l = l + 1
        local v = 0
        while lev_edge[v] ~= nil do
          v = v + 1
        end
        if e.ev > 0 and not e.walked and not Fogged(nodes[e.to]) and v < N_LEV then
          lev_edge[v] = i
        end
      end
    end
  end
end

local function DrawBg()
  Quad(LY.BG, 0, "rogue_map_bg", 960, 540, VRFW.screen_space.cover())
end

-- Draws "Phase N" centred under the header: the word and up to 3 digit sprites on the hint layer (instances 2..5); the ribbon behind them is part of the backdrop.
local function DrawTitle()
  local digits = {}
  if run ~= nil then
    for c in tostring(run.phase):gmatch("%d") do
      digits[#digits + 1] = tonumber(c)
    end
  end
  if #digits == 0 or #digits > TITLE_DIGITS then
    for i = 0, TITLE_DIGITS do
      Kit.hide_off_screen(LY.HINT, TITLE_I0 + i)
    end
    return
  end
  local total = G.TWA + G.TGAP
  for _, d in ipairs(digits) do
    total = total + TITLE_ADV[d + 1]
  end
  local x = G.SW / 2 - total / 2
  Quad(LY.HINT, TITLE_I0, "rogue_map_title_word", x + G.TWA / 2, G.TY, G.TWW, G.TH)
  x = x + G.TWA + G.TGAP
  for i = 1, TITLE_DIGITS do
    local d = digits[i]
    if d ~= nil then
      Quad(LY.HINT, TITLE_I0 + i, "rogue_map_title_d" .. d, x + TITLE_ADV[d + 1] / 2, G.TY, G.TDW, G.TH)
      x = x + TITLE_ADV[d + 1]
    else
      Kit.hide_off_screen(LY.HINT, TITLE_I0 + i)
    end
  end
end

local function DrawHints()
  DrawTitle()
  if run == nil or (run.cols - 1) * G.DX + 2 * G.X0 <= G.SW then
    Kit.hide_off_screen(LY.HINT, 0)
    Kit.hide_off_screen(LY.HINT, 1)
    return
  end
  if cam > 1 then
    Quad(LY.HINT, 0, "rogue_map_hint_l", 8 + G.HW / 2, G.CY, G.HW, G.HH)
  else
    Kit.hide_off_screen(LY.HINT, 0)
  end
  if cam < MaxCam() - 1 then
    Quad(LY.HINT, 1, "rogue_map_hint_r", G.SW - 8 - G.HW / 2, G.CY, G.HW, G.HH)
  else
    Kit.hide_off_screen(LY.HINT, 1)
  end
end

local function DrawLine(li)
  local e = edges[line_edge[li] or -1]
  if run == nil or e == nil then
    Kit.hide_off_screen(LY.LINE, li)
    return
  end
  local a, b = nodes[e.from], nodes[e.to]
  local xa, ya = XY(a)
  local xb, yb = XY(b)
  local d = b.slot - a.slot
  local blue = e.walked or (pending == 0 and run ~= nil and e.from == run.cur and e.to == reach[focus])
  local name = string.format("rogue_map_line_p_%s%d", d < 0 and "u" or "d", math.abs(d))
  Quad(LY.LINE, li, name, (xa + xb) / 2, (ya + yb) / 2, G.DX, math.abs(d) * G.DY + 2 * G.PAD)
  local c = blue and FX.BLUE or (DeadEdge(e) and FX.DEAD or FX.WALK)
  Kit.colour(LY.LINE, li, c)
end

local function DrawPathLines()
  if run == nil then
    return
  end
  for li = 0, N_LINES - 1 do
    local e = edges[line_edge[li] or -1]
    if e ~= nil and e.from == run.cur then
      DrawLine(li)
    end
  end
end

local function DrawLev(li)
  local e = edges[lev_edge[li] or -1]
  local line = e ~= nil and LINE_OF[e.ev] or nil
  if run == nil or line == nil or line.sprite == "" then
    Kit.hide_off_screen(LY.LEV, li)
    return
  end
  local xa, ya = XY(nodes[e.from])
  local xb, yb = XY(nodes[e.to])
  local sprite = "rogue_map_lev_" .. line.sprite
  if e.ev == LINE.gacha and GACHA[e.coin] ~= nil then
    sprite = string.format("rogue_map_coin_%02d", e.coin)      -- the constellation's coin
  end
  Quad(LY.LEV, li, sprite, (xa + xb) / 2, (ya + yb) / 2, G.LEV, G.LEV)
  local c = DeadEdge(e) and FX.DEAD or FX.WALK
  Kit.colour(LY.LEV, li, c)
end

local function InProgress(n)
  return n.state == ST.CUR and pending > 0
end

-- The node's own picture (Rogue/map_nodes.toml `plat` / `icon`, "<texture>:<sprite>"; "" = none).
local function Art(n, field)
  local x = KIND_OF ~= nil and KIND_OF[n.kind] or nil
  return x ~= nil and x[field] or ""
end

-- Draws picture `art` ("<texture>:<sprite>", of the mod or of the game) on instance k of `layer`; hidden until its
-- texture is in.
local function DrawArt(layer, k, art, x, y, w, h)
  local path, sprite = string.match(art, "^(.+):([^:]+)$")
  if path ~= nil and (path == ART.map or path == ART.spaces or TextureIn(path)) then
    Kit.textured_quad(layer, k, CRC32(path), CRC32(sprite), x, y, w, h)
  else
    Kit.hide_off_screen(layer, k)
  end
end

-- The node's platform: its own picture, or the one of its state.
local function PlatArt(n)
  local own = Art(n, "plat")
  local state = ART.map .. ":rogue_map_plat_"
  local done = n.state == ST.CLEAR or n.state == ST.VISITED
  if own ~= "" and (n.kind == K.start or n.kind == K.boss) then
    return own
  elseif own ~= "" and (n.kind == K.epic or n.kind == K.gate) and not done then
    return own
  elseif InProgress(n) then
    return own ~= "" and own or state .. "next"
  elseif done or n.state == ST.CUR then
    return state .. "clear"
  elseif Fogged(n) then
    return state .. "fog"
  elseif own ~= "" then
    return own
  elseif n.state == ST.NEXT then
    return state .. "next"
  end
  return state .. "normal"
end

-- The text id and the colour of the node's sign; nil when it has none.
function SIGN.of(n)
  if n.kind ~= K.start and (n.state == ST.CLEAR or (n.state == ST.CUR and not InProgress(n))) then
    return TXT.SIGN_CLEAR[1], G.SIGN_CLEAR
  end
  local x = KIND_OF ~= nil and KIND_OF[n.kind] or nil
  if x ~= nil and x.colour ~= nil and (n.kind == K.start or AlwaysShown(n.kind) or not Fogged(n)) then
    return x.sign, x.colour
  end
  return nil
end

-- Writes text `id` in `colour` on sign k, centred on (x, y): the words in capitals on the narrowest plate they fit, and
-- smaller when they do not fit the widest one. The game measures each text once; the kit sends only what changed.
function SIGN.draw(k, id, colour, x, y)
  local line = VRFW.screen_kit.TEXT_LINE
  local text_on = CRC32(line.TEXT_ON)
  local known = SIGN.known[id] or {VRFW.text_fold.upper(Kit.text(id))}
  SIGN.known[id] = known
  local words = known[1]
  if known[2] == nil then
    Kit.scale(SIGN.LAYER, k, 1, 1)
    known[2] = VRFW.text_fold.measure(SIGN.LAYER, k, text_on, words)
  end
  local full = known[2] or VRFW.text_fold.units(words) * 18       -- the game did not answer yet: about a capital's width
  local widest = SIGN.PLATES[#SIGN.PLATES]
  local scale = math.min(G.SIGN_SCALE, (widest - 2 * G.SIGN_PAD) / math.max(full, 1))
  local plate = widest
  for i = #SIGN.PLATES, 1, -1 do
    if SIGN.PLATES[i] >= full * scale + 2 * G.SIGN_PAD then
      plate = SIGN.PLATES[i]
    end
  end
  Kit.textured_quad(LY.TAG, k, CRC32(ART.spaces), CRC32("rogue_sign_" .. plate), x, y, plate, G.SIGN_H)
  Kit.show(SIGN.LAYER, k)
  Kit.scale(SIGN.LAYER, k, scale, scale)
  Kit.set(SIGN.LAYER, k, "text", C.TEXT, SIGN.LAYER, text_on, words, k)
  Kit.set(SIGN.LAYER, k, "text_on", C.TEXT_VISIBLE, SIGN.LAYER, text_on, true, k)
  Kit.set(SIGN.LAYER, k, "ink", VRFW.commands.TEXT_COLOUR, SIGN.LAYER, k, text_on, true, VRFW.text_colour(colour))
  Kit.place(SIGN.LAYER, k, x - full * scale / 2 - G.SIGN_NODE_X * scale, y)
end

function SIGN.hide(k)
  Kit.hide_off_screen(LY.TAG, k)
  Kit.hide_off_screen(SIGN.LAYER, k)
end

-- Returns what the mouse can reach.
local function ReachOf(k)
  local i = type(k) == "number" and inst_node[k] or nil
  if i == nil then
    return nil
  end
  for j, r in ipairs(reach) do
    if r == i then
      return j
    end
  end
  return nil
end

-- Sets the mouse hit zone.
local function SetHit(k, on)
  funcLuaMenuCommand(MS.HIT, LY.PLAT, k, on)
  funcLuaMenuCommand(MS.HOVER, LY.PLAT, k, on)
end

-- Syncs the focus after keys moved the cursor.
local function SyncFocus()
  local k = reach[focus] ~= nil and node_inst[reach[focus]] or nil
  if k ~= nil and funcLuaMenuCommand(MS.FOCUS_ACTIVE, LY.PLAT) then
    funcLuaMenuCommand(VRFW.commands.FOCUS_MOVE, LY.PLAT, k)
  end
end

-- draw piece / plat / sign instance k
local function DrawNode(k)
  plat_box[k] = nil
  local i = inst_node[k]
  local n = i ~= nil and nodes[i] or nil
  SetHit(k, run ~= nil and n ~= nil and ReachOf(k) ~= nil)
  if run == nil or n == nil then
    Kit.hide_off_screen(LY.PLAT, k)
    Kit.hide_off_screen(LY.EMB, k)
    Kit.hide_off_screen(LY.PIECE, k)
    SIGN.hide(k)
    funcLuaMenuCommand(C.ATTACH_TRACE, LY.PIECE, k, PIECE_HERE, false)
    funcLuaMenuCommand(C.ATTACH_TRACE, LY.PIECE, k, PIECE_CURSOR, false)
    return
  end
  local x, y = XY(n)
  DrawArt(LY.PLAT, k, PlatArt(n), x, y + G.PDY, G.PW, G.PH)
  local walk = ReachOf(k) ~= nil or InProgress(n)
  local tint = walk and FX.WALK or ((n.state == ST.CLEAR or n.state == ST.CUR or n.state == ST.VISITED or
      n.kind == K.start) and FX.CLEARED or (Dead(i) and FX.DEAD or FX.LOCKED))
  Kit.colour(LY.PLAT, k, tint)
  Kit.colour(LY.EMB, k, tint)
  -- What the platform shows is drawn on the mod's quad layer in the normal pass, because the backdrop quad covered the retail piece (emblem, INICIO, focus ring).
  local hid = Hidden(i)
  if n.kind ~= K.start and (hid or AlwaysShown(n.kind) or not Fogged(n)) then
    local ex, ey = x, y + G.EMB_DY
    local icon = Art(n, "icon")
    if hid and (icon == "" or Fogged(n)) then
      Kit.textured_quad(LY.EMB, k, CRC32(ART.marker), RN.UNKNOWN, ex, ey, G.EMB, G.EMB)
    elseif icon ~= "" then
      DrawArt(LY.EMB, k, icon, ex, ey, G.EMB, G.EMB)
    else
      local etex, esprite = Emblem(n)
      if etex ~= nil then
        Kit.textured_quad(LY.EMB, k, etex, esprite, ex, ey, G.EMB, G.EMB)
      else
        Kit.hide_off_screen(LY.EMB, k)
      end
    end
  else
    Kit.hide_off_screen(LY.EMB, k)
  end
  -- Shows the retail piece at 80 %.
  Kit.show(LY.PIECE, k)
  funcLuaMenuCommand(C.SCALE, LY.PIECE, G.PS, G.PS, 1, k)
  Kit.place(LY.PIECE, k, x, y)
  funcLuaMenuCommand(C.MESH_VISIBLE, LY.PIECE, MESH_BASE, false, k)
  for _, m in ipairs(PIECE_HIDE) do
    funcLuaMenuCommand(C.MESH_VISIBLE, LY.PIECE, m, false, k)
  end
  funcLuaMenuCommand(C.MESH_VISIBLE, LY.PIECE, MESH_RING, n.state == ST.NEXT or InProgress(n), k)
  -- The piece is drawn in the normal pass.
  if n.kind == K.start then
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, LY.PIECE, CRC32(TEX_PIECE), SPR_START, NODE_EMBLEM, 0, k)
    funcLuaMenuCommand(C.MESH_VISIBLE, LY.PIECE, MESH_EMBLEM, true, k)
  elseif Fogged(n) and not hid and not AlwaysShown(n.kind) then
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, LY.PIECE, CRC32(TEX_PIECE), SPR_FOG, NODE_EMBLEM, 0, k)
    funcLuaMenuCommand(C.MESH_VISIBLE, LY.PIECE, MESH_EMBLEM, true, k)
  else
    funcLuaMenuCommand(C.MESH_VISIBLE, LY.PIECE, MESH_EMBLEM, false, k)
  end
  funcLuaMenuCommand(C.ATTACH_TRACE, LY.PIECE, k, PIECE_HERE, i == run.cur)
  local sign, colour = SIGN.of(n)
  if sign ~= nil then
    SIGN.draw(k, sign, colour, x, y + G.TAG_DY)
  else
    SIGN.hide(k)
  end
end

local function ShowCursor()
  local node = reach[focus]
  local k = node ~= nil and node_inst[node] or nil
  if shown >= 0 and shown ~= k then
    funcLuaMenuCommand(C.ATTACH_TRACE, LY.PIECE, shown, PIECE_CURSOR, false)
  end
  if k == nil then
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_CURSOR, 0, false)
    shown = -1
    return
  end
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_CURSOR, 0, true)
  funcLuaMenuCommand(C.ATTACH_TRACE, LY.PIECE, k, PIECE_CURSOR, true)
  funcLuaMenuCommand(C.CURSOR_LOC, LY.PIECE, PIECE_CURSOR, k, N_PIECES)
  shown = k
end

--@lib victoryroaddeluxe_inarogue_screen.lua#GuideLine

-- The header: the mode's plate, the coins of the run, and the theme and the trial it is in.
local function UpdateMapHeader()
  local coins = run ~= nil and VRFW.text_fold.fill_template(Kit.text(ITEMS.COINS[1]), run.coins) or ""
  if run ~= nil then
    coins = coins .. "  ·  " .. VRFW.text_fold.fill_template(Kit.text(ITEMS.LIVES[1]), run.lives)
  end
  if run ~= nil and run.rules ~= "" then
    coins = coins .. "  ·  " .. run.rules
  end
  funcLuaMenuCommand(C.TEXT, L_HEADER, @crc:_text_sub_title02@, coins, 0)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_HEADER, VRFW.crc32("#/menu/220_img/rogue/rogue_mode.g4tx"), @crc:rogue_mode_plate@ --[[INAROGUE's phoenix plate]], MODE_ICON_NODE, 0, 0)
end

local function UpdateButtonGuide()
  local keys, accept = VRFW.menu_keys, {text = VRFW.menu_keys.TEXT_ACCEPT, icon = VRFW.menu_keys.GLYPH_ENTER, command = @crc:CMD_ENTER@}
  local entries = {accept}
  if run ~= nil then
    local n = nodes[run.cur]
    if pending > 0 and n ~= nil then
      local x = KIND_OF ~= nil and KIND_OF[n.kind] or nil
      if x ~= nil and type(x.action) == "number" and x.action ~= 0 then
        accept.text = x.action
      end
    end
    entries = {{text = G_QUIT, icon = keys.GLYPH_FUNC2, command = @crc:CMD_FUNC2@},
               {text = ITEMS.KEY, icon = keys.GLYPH_FUNC4, command = @crc:CMD_FUNC4@}, accept}
  end
  VRFW.footer_prompts.set("inarogue_map_menu", MENU, entries, {guide = L_BTN_GUIDE})
  funcLuaMenuCommand(C.GUIDE_OPT, MENU, L_BTN_GUIDE, false)
end

local function DrawAll()
  Layout()
  DrawBg()
  DrawHints()
  for i = 0, N_LINES - 1 do
    DrawLine(i)
  end
  for i = 0, N_LEV - 1 do
    DrawLev(i)
  end
  for k = 0, N_PIECES - 1 do
    DrawNode(k)
  end
  shown = -1
  ShowCursor()
  UpdateMapHeader()
  UpdateGuideLine()
  UpdateButtonGuide()
  anim_k = -1
  if rn ~= nil then
    rn.drawn = nil
  end
end

-- Animates the platform (scale and a cool light pulse).
local function Animate()
  if run == nil then
    return
  end
  local node = reach[focus]
  local k = node ~= nil and node_inst[node] or nil
  if k ~= anim_k then
    if anim_k >= 0 and inst_node[anim_k] ~= nil then
      DrawNode(anim_k)
    end
    anim_k, anim_t = k or -1, 0
  end
  if k == nil then
    return
  end
  anim_t = anim_t + 1
  local n = nodes[node]
  local x, y = XY(n)
  local w = math.sin(anim_t * 2 * math.pi / FX.PERIOD)
  local s = 1 + FX.PULSE * (0.5 + 0.5 * w)
  Kit.set(LY.PLAT, k, "sc", C.SCALE, LY.PLAT, G.PW * s / G.Q, G.PH * s / G.Q, 1, k)   -- the scale the kit's quads use
  local c = 0.86 + 0.14 * (0.5 + 0.5 * w)
  Kit.colour(LY.PLAT, k, {c, c, 1})
  if n.kind ~= K.start and (Hidden(node) or AlwaysShown(n.kind) or not Fogged(n)) then
    Kit.place(LY.EMB, k, x, y + G.EMB_DY - FX.BOB * w)
  end
end

local function RunnerSource()
  if has_loader then
    local tex, prefix = Call(RN.AVATAR_GET)
    if type(tex) == "string" and tex ~= "" and type(prefix) == "string" and prefix ~= "" then
      return tex, prefix
    end
  end
  return ART.marker, RN.DEFAULT
end

local function RunnerAt(i)
  local n = i ~= nil and nodes[i] or nil
  if n == nil then
    return nil
  end
  return WorldX(n.col) + RN.OFF_X, G.CY + n.slot * G.DY + RN.OFF_Y
end

local function RunnerHide()
  Kit.hide_off_screen(LY.RUNNER, 0)
  Kit.hide_off_screen(LY.RUNNER, 1)
  if rn ~= nil then
    rn.drawn = nil
  end
end

local function RunnerSet(kind, dir)
  if rn.kind ~= kind or rn.dir ~= dir then
    rn.kind, rn.dir, rn.fi, rn.ft = kind, dir, 1, 0
  end
end

-- Converts a screen move (y down) to an IE3 direction.
local function RunnerDir(dx, dy)
  local ax, ay = math.abs(dx), math.abs(dy)
  if ay <= RN.TAN * ax then
    return dx > 0 and 2 or 6
  elseif ax <= RN.TAN * ay then
    return dy < 0 and 0 or 4
  elseif dx > 0 then
    return dy < 0 and 1 or 3
  end
  return dy < 0 and 7 or 5
end

-- Returns the route from node a to node b.
local function RunnerRoute(a, b)
  if a == b then
    return {}
  end
  return {b}
end

-- Runs one game frame of the runner.
local function RunnerStep()
  if not rn_ready or run == nil then
    return
  end
  local target = run.cur
  if RunnerAt(target) == nil then
    RunnerHide()
    return
  end
  local map = tostring(run.seed) .. ":" .. tostring(run.phase)
  if rn == nil or rn.map ~= map then              -- opening the map / a new map: from the current platform
    local tex, prefix = RunnerSource()
    if tex ~= ART.marker then
      funcLuaMenuCommand(C.LOAD_TEX, tex)
    end
    local sx, sy = RunnerAt(run.cur)
    rn = {tex = tex, prefix = prefix, map = map, x = sx, y = sy, at = run.cur, goal = run.cur, way = {},
          kind = "idle", dir = RN.IDLE_DIR, fi = 1, ft = 0}
    Log("runner", tex, prefix)
  end
  if target ~= rn.goal then
    rn.way, rn.goal = RunnerRoute(rn.at, target), target
  end
  local step = RN.SPEED
  while step > 0 and #rn.way > 0 do
    local wx, wy = RunnerAt(rn.way[1])
    local dx, dy = wx - rn.x, wy - rn.y
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist <= step then
      rn.x, rn.y, rn.at = wx, wy, rn.way[1]
      table.remove(rn.way, 1)
      step = 0
    else
      RunnerSet("run", RunnerDir(dx, dy))
      rn.x, rn.y = rn.x + dx * step / dist, rn.y + dy * step / dist
      step = 0
    end
  end
  if #rn.way == 0 then
    RunnerSet("idle", RN.IDLE_DIR)                -- arrived: the IE3 idle loop facing the camera
  end
  local fr = RN_ANIM[rn.kind][rn.dir]
  rn.ft = rn.ft + 1
  if rn.ft >= fr[rn.fi][2] then
    rn.ft, rn.fi = 0, rn.fi % #fr + 1
  end
  local cell = fr[rn.fi][1]
  local suffix = string.format("_c%02d", cell)
  if rn.kind == "run" and RN.MIRROR[rn.dir] then
    suffix = suffix .. "_m"
  end
  local x, y = math.floor(rn.x - cam + 0.5), math.floor(rn.y + 0.5)
  local key = x .. " " .. y .. suffix
  if key == rn.drawn then
    return
  end
  if x < -RN.BOX or x > G.SW + RN.BOX then
    RunnerHide()
    return
  end
  rn.drawn = key
  Kit.textured_quad(LY.RUNNER, 0, CRC32(ART.marker), RN.SHADOW, x, y, RN.SHADOW_W, RN.SHADOW_H)
  Kit.textured_quad(LY.RUNNER, 1, CRC32(rn.tex), CRC32(rn.prefix .. suffix), x, y - RN.FOOT + RN.BOX / 2, RN.BOX, RN.BOX)
end

--@lib victoryroaddeluxe_inarogue_screen.lua#Ask

--@lib victoryroaddeluxe_inarogue_screen.lua#Message

-- Returns a text row of RT / TXT in the game's language ("" when missing).
local function RTx(t, ...)
  return VRFW.text_fold.fill_template(Kit.text(t[1]), ...)
end

local function ItemGet(id)
  VRFW.menu_input.set(MENU, false)
  VRFW.question.item_get(id)
  VRFW.menu_input.set(MENU, true)
end

--@lib victoryroaddeluxe_inarogue_screen.lua#SaveWatch

local save_watch = nil   -- the pending save of INAROGUE's slot (SaveWatch), run by Step

--@lib victoryroaddeluxe_inarogue_screen.lua#FormationName

-- What the loot table gives at the node in progress for `salt`, told with the text `title`.
local function GiveLoot(salt, title)
  local kind, id, tier, name, owned, total = Call(LOOT.CMD, run.cur, salt)
  kind = Int(kind)
  Log("loot", run.cur, "salt", salt, "kind", kind, "id", tostring(id), "tier", Int(tier), "name", tostring(name))
  if kind == 0 and salt == LOOT.SALT_BOSS then
    return
  end
  Message(RTx(title))
  if kind == 3 then
    funcLuaCommand(C.SE, SE_OK)
    Message(RTx(RT.FORM, FormationName(id), Int(tier), Int(owned), Int(total)))
  elseif (kind == 1 or kind == 2) and type(id) == "number" and id ~= 0 then
    if Call(VRFW.commands.ITEM_FITS, id, 1) == false then
      Message(RTx(RT.FULL))
      return
    end
    Call(LOOT.ADD, id, 1)
    save_watch = SaveWatch("loot item", Log)   -- the item is in the INAROGUE save before the node counts as cleared
    save_watch.step()
    funcLuaCommand(C.SE, SE_OK)
    ItemGet(id)
    Message(RTx(kind == 1 and RT.USE_GEAR or RT.USE_MOVE))
  else
    Message(RTx(RT.EMPTY))
  end
end

--@lib vrfw_menu_kit.lua#Close

local Offers                                   -- the offers loop (below CreatePlayer)
local OFFER = {SHOP = 1, SLOT = 2, EVENT = 3, CHEST = 4, OK = 0, FULL = 5}   -- what is offered; the codes of a choice

local function OpenOffer(what)
  local ok, text = Call(RL.OFFER, 4, what)
  if ok ~= true then
    return false
  end
  if type(text) == "string" and text ~= "" then
    Message(text)
  end
  Offers()
  return true
end

local function LineEvent(ev, coin)
  local line = LINE_OF[ev]
  if ev == LINE.gacha and GACHA[coin] ~= nil then
    GachaPull(coin)
  elseif (ev == LINE.shop and OpenOffer(OFFER.SHOP)) or (ev == LINE.slot_machine and OpenOffer(OFFER.SLOT)) then
    Log("line event", ev, "offer done")
  elseif line ~= nil and type(line.title) == "number" and line.title ~= 0 then
    Log("line event", ev)
    Message(RTx({line.title}))
  end
end

local function InRogueSlot()
  local rs, act = Call(RL.SLOT_ROGUE)
  return type(rs) == "number" and act == rs
end

-- Creates the player from the handle stored in the run file, placed in the VS dock (team 0, position = slot).
local function CreatePlayer(param, slot)
  if not InRogueSlot() then
    return 0
  end
  local hdl, answer = VictoryRoadDeluxe.InaRogue.RunPlayers.create(param)
  if hdl == 0 then
    Log("create player FAILED", param, "slot", slot, tostring(answer))
    return 0
  end
  Call(RL.SET_HDL, slot, hdl)
  local vs = Int(Call(PL.GET_VS))
  local ok, code = Call(VRFW.commands.TEAM_PLACE_CHECK, hdl, vs, slot, 16, 0)
  local placed = false
  if ok == true then
    Call(VRFW.commands.TEAM_PLACE, vs, slot, 16, hdl, 0)
    local oki, idx = Call(VRFW.commands.TEAM_POSITION_MEMBER, vs, 0, slot)
    local okh, h = Call(PL.IDX_HDL, vs, 0, oki == true and idx or slot, 0)
    placed = okh == true and h == hdl
  end
  Log("create player", param, "hdl", hdl, "slot", slot, "vs set", vs, "check", tostring(ok), tostring(code), "placed",
      tostring(placed))
  return hdl
end

-- Opens the items screen over the map and waits until it closes: to look at the items (nil), or to sell one for the
-- item that waits for a slot (0) or for the offer's choice `choice`. Answers whether that choice was taken.
local function ItemsPanel(choice)
  VRFW.param.clear(ITEMS.CHOICE)
  VRFW.param.clear(ITEMS.TAKEN)
  if choice ~= nil then
    VRFW.param.set(ITEMS.CHOICE, choice + 1)
  end
  VRFW.menu_input.set(MENU, false)
  local bars = VRFW.bottom_bars.hide(VRFW.bottom_bars.guides())
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_HEADER, 0, false)
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_CURSOR, 0, false)
  local opened = VRFW.opened_menu.open(ITEMS.MENU, VRFW.host.config("VictoryRoadDeluxe", "inarogue.items_screen.open_wait", "number"))
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_HEADER, 0, true)
  VRFW.bottom_bars.show(bars)
  VRFW.menu_input.set(MENU, true)
  Ptr.reset()
  ReadRun()
  DrawAll()
  Log("items screen", opened and "closed" or "never shown", "for", tostring(choice))
  return VRFW.param.take(ITEMS.TAKEN) ~= nil
end

-- After what may have given coins or items: the header shows the coins, and for an item that waits for a slot the player
-- sells one or leaves it. Not on a map that is closing.
local function SettleItems()
  if leaving or run == nil then
    return
  end
  local items = Call(RL.ITEMS, 0)
  if type(items) ~= "table" then
    return
  end
  run.coins = Int(items.coins)
  UpdateMapHeader()
  if items.incoming ~= nil then
    ItemsPanel(0)
  end
end

-- Takes choice `i` of the offer: its sound, its text, and for a player his place in the team. An item with no slot left
-- opens the items screen to sell one for it. Answers whether it was taken.
local function TakeChoice(i)
  local code, text, action, param, slot = Call(RL.OFFER, 2, i)
  code = Int(code)
  Log("offer choice", i, "code", code, "action", Int(action))
  if code == OFFER.FULL then
    return ItemsPanel(i)
  end
  if code == OFFER.OK then
    funcLuaCommand(C.SE, SE_OK)
  end
  if Int(action) == 1 and type(param) == "number" and Int(slot) >= 0 then
    CreatePlayer(param, Int(slot))
  end
  if type(text) == "string" and text ~= "" then
    Message(text)
  end
  SettleItems()
  return code == OFFER.OK
end

local function OfferPicks(exclusive)
  if VRFW.pick_cards == nil then
    return false
  end
  local shown = false
  for _ = 1, 12 do
    if Call(RL.OFFER, 5) ~= true then
      return shown
    end
    local pick = VRFW.pick_cards.show()
    if pick == nil then
      return shown
    end
    shown = true
    if pick <= 0 then
      return true
    end
    if TakeChoice(pick) and exclusive == true then
      return true
    end
  end
  return shown
end

-- Handles the offers waiting in the run.
Offers = function()
  for _ = 1, 8 do
    local ok, kind, intro, n, exclusive = Call(RL.OFFER, 0)
    if ok ~= true then
      return
    end
    Log("offer", tostring(kind), "choices", Int(n))
    if Int(n) == 0 or kind == "slot" or not OfferPicks(exclusive) then
      if type(intro) == "string" and intro ~= "" then
        Message(intro)
      end
      for i = 1, Int(n) do
        local can, q = Call(RL.OFFER, 1, i)
        if can == true and Ask(type(q) == "string" and q or "") and TakeChoice(i) and exclusive == true then
          break
        end
      end
    end
    local _, closing = Call(RL.OFFER, 3)
    if type(closing) == "string" and closing ~= "" then
      Message(closing)
    end
  end
end

local function Recruit()
  local ok, param, tier, cost, slot, whatif = Call(RL.RECRUIT, 0)
  if ok ~= true then
    Message(RTx(TXT.RECRUIT_NONE))
    return
  end
  local _, name = Call(CMD_CHARA_INFO, param, 0)
  name = type(name) == "string" and name or "?"
  tier, cost, slot = Int(tier), Int(cost), Int(slot)
  local one = tier == 1
  local q = slot >= 0 and (one and TXT.RECRUIT_ASK_ONE or TXT.RECRUIT_ASK)
            or (one and TXT.RECRUIT_ASK_BANK_ONE or TXT.RECRUIT_ASK_BANK)
  if whatif == true then
    q = slot >= 0 and (one and TXT.RECRUIT_WHATIF_ONE or TXT.RECRUIT_WHATIF)
        or (one and TXT.RECRUIT_WHATIF_BANK_ONE or TXT.RECRUIT_WHATIF_BANK)
    Log("fichaje what-if offer", param)
  end
  if not Ask(RTx(q, name, tier, cost)) then
    Log("fichaje declined", param)
    Message(RTx(TXT.RECRUIT_DECLINED, name))
    return
  end
  local code, uid, s = Call(RL.RECRUIT, 1, param)
  code, uid, s = Int(code), Int(uid), Int(s)
  Log("fichaje", param, "code", code, "uid", uid, "slot", s)
  if code ~= 0 and code ~= 3 then
    Message(RTx(TXT.ERROR, code))
    return
  end
  if s >= 0 then
    CreatePlayer(param, s)
    Message(RTx(TXT.RECRUIT_JOIN, name))
  else
    Message(RTx(TXT.RECRUIT_BANK, name))
  end
end

local function AfterClear(boss)
  ReadRun()
  DrawAll()
  if not boss then
    return
  end
  GiveLoot(LOOT.SALT_BOSS, RT.BOSS_PRIZE)
  local done = run.phase
  local c3, phase, theme = Call(RL.NEXT)
  Log("next phase code", Int(c3), "phase", Int(phase))
  if Int(c3) == 0 then
    Message(RTx(TXT.BOSS_DONE, done, Int(phase)))
    focus = 1
    ReadRun()
    DrawAll()
    if type(theme) == "string" and theme ~= "" then
      Message(theme)
    end
  else
    Message(RTx(TXT.ERROR, Int(c3)))
  end
end

-- What a won match left, also after a restart: a beaten boss's prize and the next phase, then the offers and the items
-- that wait for a slot.
local function AfterWin()
  if run ~= nil and pending == 0 and nodes[run.cur] ~= nil and nodes[run.cur].kind == K.boss then
    AfterClear(true)
  end
  if run ~= nil then
    Offers()
  end
  SettleItems()
end

-- Writes the match to the run file (RESERVE) and the dock launches it.
local function PlayMatch(n)
  local ok, game, diff, stadium, kind, level, rival = Call(RL.MATCH, run.cur)
  if ok ~= true then
    Message(RTx(TXT.NO_MATCH))
    return false
  end
  Log("match node", run.cur, "kind", Int(n.kind), "game", tostring(game), "rival", tostring(rival), "level",
      Int(level), "-> the VS preview")
  funcLuaCommand(C.SE, SE_DECIDE)
  leaving = true
  Close(4)
  return true
end

-- Applies the node's own effect (stage 2).
local function NodeEffect(n)
  local k = n.kind
  if IsMatchKind(k) then
    if OpenOffer(OFFER.EVENT) then            -- the trial the match may be played under
      ReadRun()
      UpdateMapHeader()
    end
    return PlayMatch(n)
  end
  if k == K.recruit then
    Recruit()
  elseif k == K.chest then
    if not OpenOffer(OFFER.CHEST) then        -- a relic to choose; else the loot table
      GiveLoot(LOOT.SALT_COFRE, RT.CHEST)
    end
  elseif not OpenOffer(OFFER.EVENT) then
    local x = KIND_OF ~= nil and KIND_OF[k] or nil
    Message(RTx(TXT.PENDING, (x ~= nil and type(x.title) == "number" and x.title ~= 0) and RTx({x.title}) or "?"))
  end
  local c2, boss = Call(RL.CLEAR)
  Log("clear", run.cur, "code", Int(c2), "boss", tostring(boss))
  if Int(c2) ~= 0 then
    Message(RTx(TXT.ERROR, Int(c2)))
  end
  AfterClear(boss == true and Int(c2) == 0)
  return false
end

-- continue the node in progress from its stage (map open, or Aceptar on the platform)
local function Resume()
  local stage, node, kind, ev, coin = Call(RL.RESUME)
  stage = Int(stage)
  if stage == 0 or run == nil or Int(node) ~= run.cur or nodes[run.cur] == nil then
    return false
  end
  Log("resume node", run.cur, "stage", stage, "kind", Int(kind), "event", Int(ev))
  if stage == ST.ARRIVED then
    LineEvent(Int(ev), Int(coin))
    local c = Int(Call(RL.STAGE, ST.NODE))
    if c ~= 0 then
      Message(RTx(TXT.ERROR, c))
      return true
    end
  end
  NodeEffect(nodes[run.cur])
  return true
end

local function Go()
  if not has_loader or run == nil then
    Message(RTx(TXT.NO_LOADER))
    return
  end
  if pending > 0 then
    Resume()
    return
  end
  local to = reach[focus]
  if to == nil then
    return
  end
  local n = nodes[to]
  local ev, coin = 0, 0
  for i = 0, n_edges - 1 do
    local e = edges[i]
    if e ~= nil and e.from == run.cur and e.to == to then
      ev, coin = e.ev, e.coin
    end
  end
  funcLuaCommand(C.SE, SE_DECIDE)
  local code = Int(Call(RL.MOVE, to))
  Log("move", run.cur, "->", to, "kind", n.kind, "code", code)
  if code ~= 0 then
    Message(RTx(TXT.ERROR, code))
    return
  end
  focus = 1
  ReadRun()
  DrawAll()                                   -- the bubble is on the new platform
  local t = 0
  repeat
    coroutine.yield()
    t = t + 1
  until t > 180 or (rn ~= nil and rn.goal == run.cur and #rn.way == 0)
  LineEvent(ev, coin)                         -- what he finds on the road (shop / gacha / slot machine)
  local c = Int(Call(RL.STAGE, ST.NODE))
  if c ~= 0 then
    Message(RTx(TXT.ERROR, c))
    return
  end
  -- Sets the pending stage to NodeEffect.
  pending = ST.NODE
  UpdateButtonGuide()
end

-- Pulls the gacha, which gives fragments.
function GachaPull(no)
  local g = GACHA[no]
  local res, want = {}, 1
  local dupe = nil
  local tries = 0
  while #res < want and tries < PU.TRIES * want do
    tries = tries + 1
    local ok, param, rarity, bucket = Call(PU.DRAW, g[1])
    if ok == true and type(param) == "number" and param ~= 0 then
      local code, uid, _, n = Call(PU.GRANT, param, 0)
      want = math.max(1, Int(n))
      code = Int(code)
      if code == 0 then
        table.insert(res, {param, bucket, rarity, true})
      elseif code == 3 and dupe == nil then
        dupe = {param, bucket, rarity, false}
      end
    end
  end
  if #res < want and dupe ~= nil then
    Call(PU.GRANT, dupe[1], 1)
    table.insert(res, dupe)
  end
  Log("gacha coin", no, "sign", g[1], "results", #res)
  if #res == 0 then
    Message(RTx(TXT.GACHA_NONE, RTx(g[2])))
    return
  end
  local keys = {PU.COUNT_KEY}
  funcLuaCommand(PU.PRE_RESULT, #res)
  VRFW.param.clear(PU.COUNT_KEY)
  VRFW.param.set(PU.COUNT_KEY, #res)
  for i, r in ipairs(res) do
    for k, v in ipairs({{"cpr_chara_param_id_", r[1]}, {"cpr_pack_rarity_type_", r[2]}, {"cpr_pack_chara_rarity_", r[3]}}) do
      local key = CRC32(v[1] .. i)
      VRFW.param.clear(key)
      VRFW.param.set(key, v[2])
      table.insert(keys, key)
    end
  end
  VRFW.menu_input.set(MENU, false)
  funcLuaCommand(C.OPEN_MENU, PU.RESULT_MENU)
  coroutine.yield()
  coroutine.yield()
  while funcLuaMenuCommand(C.EXIST_MENU, PU.RESULT_MENU) do
    coroutine.yield()
  end
  for _, k in ipairs(keys) do
    VRFW.param.clear(k)
  end
  VRFW.menu_input.set(MENU, true)
  for _, r in ipairs(res) do
    local _, name = Call(@crc:CMND_GET_CHARA_INFO@, r[1], 0)
    Message(RTx(r[4] and TXT.GACHA_NEW or TXT.GACHA_DUPE, type(name) == "string" and name or "?", RTx(g[2])))
  end
end

local function Quit()
  if run == nil or not Ask(RTx(TXT.ASK_QUIT)) then
    return
  end
  local code = Int(Call(RL.ABANDON))
  Log("abandon code", code)
  if code ~= 0 then
    Message(RTx(TXT.ERROR, code))
    return
  end
  funcLuaCommand(C.SE, SE_BACK)
  leaving = true
  Close(2)
end

local function MoveFocus(delta)
  local old = cam
  pan = 0                     -- keys bring a camera the wheel moved back to the cursor
  Ptr.key_step()
  if #reach < 2 then
    UpdateCamera()
    if cam ~= old then
      DrawAll()
      SyncFocus()
    end
    return
  end
  focus = ((focus - 1 + delta) % #reach) + 1
  funcLuaCommand(C.SE, SE_OK)
  UpdateCamera()
  if cam ~= old then
    DrawAll()                 -- the camera follows the cursor on long maps
  else
    ShowCursor()
    UpdateGuideLine()
    DrawPathLines()
  end
  SyncFocus()
end

-- Handles mouse hover focus.
local function HoverFocus(k)
  local j = ReachOf(k)
  if j == nil or j == focus then
    return
  end
  focus = j
  funcLuaCommand(C.SE, SE_OK)
  ShowCursor()
  UpdateGuideLine()
  DrawPathLines()
end

-- the pointer box of platform instance k: kept once two frames answered the same place
local function PlatformBox(k)
  local box = plat_box[k]
  if box ~= nil and box.sure then
    return box
  end
  local gx, gy = funcLuaMenuCommand(VRFW.commands.LAYER_GLOBAL_POSITION, LY.PLAT, k)
  if type(gx) ~= "number" or type(gy) ~= "number" then
    plat_box[k] = nil
    return nil
  end
  local x, y = gx - MS.HIT_W, -gy - MS.HIT_UP
  plat_box[k] = {x = x, y = y, sure = box ~= nil and box.x == x and box.y == y}
  return plat_box[k]
end

local function DeclarePlatforms()
  Ptr.begin()
  if run == nil then
    return
  end
  for _, i in ipairs(reach) do
    local k = node_inst[i]
    local box = k ~= nil and PlatformBox(k) or nil
    if box ~= nil then
      Ptr.rect(box.x, box.y, 2 * MS.HIT_W, MS.HIT_UP + MS.HIT_DOWN, k)
    end
  end
end


-- Handles the mouse wheel.
local function Pan(d)
  if run == nil or (run.cols - 1) * G.DX + 2 * G.X0 <= G.SW then
    return                    -- the map fits the screen
  end
  local old = cam
  pan = pan + d
  UpdateCamera()
  if cam == old then
    pan = pan - d             -- already at that edge
    return
  end
  funcLuaCommand(C.SE, SE_OK)
  DrawAll()
  SyncFocus()
  Ptr.key_step()
end

--@lib vrfw_menu_kit.lua#StartCo

function OnInit()
  Log = VRFW.logger.new("rogue_map")
  Call = VRFW.host.command
  Kit = VRFW.screen_kit.new({log = Log})
  Ptr = Kit.pointer()
  VRFW.param.clear(KEY_RESULT)
  funcLuaMenuCommand(C.LOAD_TEX, ART.map)
  funcLuaMenuCommand(C.LOAD_TEX, ART.marker)
  funcLuaMenuCommand(C.LOAD_TEX, ART.spaces)
  ReadScreen()
  focus, shown = 1, -1
  rn, rn_ready = nil, false
  ReadRun()
  Layout()
  leaving = false
  Log("open", has_loader, run ~= nil, "pending stage", pending)
end

local function OpenMapLayers()
  funcLuaMenuCommand(C.OPEN_LAYER, LY.BG, 0)
  funcLuaMenuCommand(C.OPEN_LAYER, LY.HERE, 0)
  funcLuaMenuCommand(C.OPEN_LAYER, LY.RUNNER, 0)
  funcLuaMenuCommand(C.OPEN_LAYER, LY.RUNNER, 1)
  for i = 0, TITLE_I0 + TITLE_DIGITS - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, LY.HINT, i)
  end
  for i = 0, N_LEV - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, LY.LEV, i)
  end
  for i = 0, N_LINES - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, LY.LINE, i)
  end
  for i = 0, N_PIECES - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, LY.PLAT, i)
    funcLuaMenuCommand(C.OPEN_LAYER, LY.PIECE, i)
    funcLuaMenuCommand(C.OPEN_LAYER, LY.EMB, i)
    funcLuaMenuCommand(C.OPEN_LAYER, LY.TAG, i)
    funcLuaMenuCommand(C.OPEN_LAYER, SIGN.LAYER, i)
  end
end

--@lib victoryroaddeluxe_inarogue_screen.lua#Header
--@lib victoryroaddeluxe_inarogue_screen.lua#RowAnchor
--@lib victoryroaddeluxe_inarogue_screen.lua#Coroutine

function OnSetupLayer(a1, a2)
  Kit.forget()                  -- a layer that (re)opens has none of the commands sent so far
  if a1 == L_HEADER then
    SetupRogueHeader(a1)
    UpdateMapHeader()
    OpenMapLayers()
  elseif a1 == L_ROW then
    BlankRowAnchor(a1, a2)
  elseif a1 == LY.PIECE then
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, PIECE_CURSOR, false)
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, PIECE_HERE, false)
    DrawNode(a2)
  elseif a1 == LY.LINE then
    DrawLine(a2)
  elseif a1 == LY.EMB then
    if inst_node[a2] == nil then
      Kit.hide_off_screen(a1, a2)
    else
      DrawNode(a2)
    end
  elseif a1 == SIGN.LAYER then
    BlankRowAnchor(a1, a2)
    if inst_node[a2] == nil then
      Kit.hide_off_screen(a1, a2)
    else
      DrawNode(a2)
    end
  elseif a1 == LY.PLAT or a1 == LY.TAG then
    if inst_node[a2] == nil then
      Kit.hide_off_screen(a1, a2)
      if a1 == LY.PLAT then
        SetHit(a2, false)
      end
    end
  elseif a1 == LY.HINT then
    DrawHints()
  elseif a1 == LY.LEV then
    DrawLev(a2)
  elseif a1 == LY.BG then
    DrawBg()
  elseif a1 == LY.RUNNER then
    Kit.hide_off_screen(a1, a2)
    if rn ~= nil then
      rn.drawn = nil
    end
  elseif a1 == L_GUIDE_LINE then
    UpdateGuideLine()
  end
end

function OnOpenLayer(a1, a2)
  Kit.forget()                  -- a layer that (re)opens has none of the commands sent so far
  if a1 == L_ROW and a2 == 0 then
    funcLuaMenuCommand(C.OPEN_LAYER, L_CURSOR, 0)
    funcLuaMenuCommand(MS.FOCUS_ENABLE, LY.PLAT, true)   -- mouse: the platforms take hover / click (MOUSE_LAYERS)
    Kit.open_list_anchor(a1)
    DrawAll()
    Ptr.reset()
    rn_ready = true
    if funcLuaCommand(C.FADE_DONE) then
      funcLuaCommand(VRFW.commands.FADE, 0, 0.3)
    end
    StartCo(AfterWin)
  elseif a1 == LY.PIECE then
    DrawNode(a2)
    if reach[focus] ~= nil and node_inst[reach[focus]] == a2 then
      shown = -1
      ShowCursor()
    end
  elseif a1 == LY.LINE then
    DrawLine(a2)
  elseif a1 == L_GUIDE_LINE then
    UpdateGuideLine()
  end
end

-- Handles mouse hover when the engine focus moved onto a platform.
function OnChangeFocus(a1, a2)
  if a1 ~= LY.PLAT or vrfw_co ~= nil then
    return
  end
  HoverFocus(VRFW.focus.get(LY.PLAT) or a2)
end

-- Handles decide.
local function DecideAt(k)
  if vrfw_co ~= nil or decided then
    return
  end
  if k ~= nil then
    local j = ReachOf(k)
    if j == nil then
      return
    end
    focus = j
    ShowCursor()
  end
  decided = true
  StartCo(function()
    Go()
    SettleItems()
  end)
end

-- Reads the pointer (VRFW.pointer asks the game only in a frame with input news); the platform boxes are kept between draws.
local function PollPointer()
  DeclarePlatforms()
  local ev = Ptr.poll()
  if vrfw_co ~= nil or run == nil then
    return
  end
  if ev.hover ~= nil then
    HoverFocus(ev.hover)
  end
  if ev.click ~= nil and not decided then
    Log("pointer click on platform", ev.click)
    DecideAt(ev.click)
  end
  if ev.wheel ~= nil then
    Pan(ev.wheel)
  end
end

function OnDecideFocus(a1, a2)
  if a1 == L_ROW then
    if Ptr.owns() then
      return
    end
    DecideAt(nil)
  elseif a1 == LY.PLAT then
    DecideAt(ReachOf(a2) ~= nil and a2 or VRFW.focus.get(LY.PLAT))
  end
end

function OnFunction(a1, a2)
  if vrfw_co ~= nil then
    return 1
  end
  local id = a1
  if a1 ~= FN.QUIT and a1 ~= FN.UP and a1 ~= FN.DOWN and a1 ~= FN.LEFT and a1 ~= FN.RIGHT and a1 ~= FN.ITEMS then
    id = a2
  end
  if id == FN.UP or id == FN.LEFT then
    MoveFocus(-1)
  elseif id == FN.DOWN or id == FN.RIGHT then
    MoveFocus(1)
  elseif id == FN.QUIT then
    StartCo(Quit)
  elseif id == FN.ITEMS then
    if run ~= nil then
      funcLuaCommand(C.SE, SE_OK)
      StartCo(ItemsPanel)
    end
  else
    return
  end
  return 1
end

function OnEnter(a1, a2)
  if a1 == L_BTN or a1 == L_RET then
    return 1
  end
  if a1 == L_ROW then
    OnDecideFocus(a1, a2)
  elseif a1 == LY.PLAT then
    DecideAt(ReachOf(a2) ~= nil and a2 or nil)   -- Enter after the mouse left the engine focus on a platform
  end
end

function OnBack(a1)
  if vrfw_co ~= nil then
    return 1
  end
  funcLuaCommand(C.SE, SE_BACK)
  Close(0)
  return 1
end

-- frame-calls: own screen: the pointer is read on input news (VRFW.pointer); loop left: the focused platform's pulse and the runner's walk are drawn frame by frame. The platform pulses scale, prim colour and the emblem's place together: VRFW.layer_pulse writes only the scale, and the prim colour goes through the CMenuCreatePrimitiveComponent getter 0xAE890, one of ~110 identical template getters with no unique pattern, so the pulse stays here
function Step()
  ResumeCo("inarogue_map_menu")
  if save_watch ~= nil and save_watch.step() ~= "waiting" then
    save_watch = nil
  end
  PollPointer()
  decided = false
  if vrfw_co == nil then
    Animate()
  end
  RunnerStep()
  if emblems_in and vrfw_co == nil then
    emblems_in = false
    Log("rival emblems in, redraw")
    DrawAll()
  end
end
