INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")   -- header helpers (soccer top inc) + general window inc

--@lib victoryroaddeluxe_inarogue_art.lua#Art
local TXT = {
  -- Atlas sprites (DrawTitle).
  EVENT_PENDING = {@crc:VictoryRoadDeluxe.InaRogue.map.event_pending@},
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
  RESERVE = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_RESERVE@,
  CLEAR = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_CLEAR@,     -- () -> code, isBoss
  NEXT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_NEXT_PHASE@, -- () -> code, phase
  ABANDON = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_ABANDON@, -- () -> code
  RECRUIT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_RECRUIT@,
  SET_HDL = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_SET_HDL@, -- (slot, hdl) -> code
  SLOT_ROGUE = @crc:CMND_VICTORYROADDELUXE_INAROGUE_SLOT@,  -- () -> rogueSlot, active, returnSlot, hasGame
  -- Offer command returns ok and the closing text.
  OFFER = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_OFFER@,
  EMBLEM = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_EMBLEM@,
  KIND = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_MAP_KIND@,     -- (-1) -> kinds, lines; (i) -> the node kind i
  LINE = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_MAP_LINE@,     -- (i) -> the line event i
  SCREEN = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_MAP_SCREEN@, -- () -> the screen's layout
}
local PL = {
  GET_VS = @crc:CMND_GET_VS_USE_TEAM_SET@,
  -- 193693077 places and keeps the 11v11 and 5v5 teams of the dock linked (the recruit joins both)
  IDX_HDL = @crc:CMND_REJECT_ALIGN_HUMAN@,   -- the position lookup is VRFW.commands.TEAM_POSITION_MEMBER, read where it runs
}
local CMD_CHARA_INFO = @crc:CMND_GET_CHARA_INFO@   -- (param, 0) -> ok, name
local ST_ARRIVED, ST_NODE, ST_MATCH = 1, 2, 3   -- stages of the node in progress (run file; audit A19)
local ST_LOCKED, ST_NEXT, ST_CLEAR, ST_CUR, ST_VISITED = 0, 1, 2, 3, 4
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
local L_BG = @crc:inarogue_map_bg@
local L_LINE = @crc:inarogue_map_line@
local L_PLAT = @crc:inarogue_map_plat@
local L_PIECE = @crc:inarogue_map_piece@
local L_TAG = @crc:inarogue_map_tag@
local L_HERE = @crc:inarogue_map_here@
local L_LEV = @crc:inarogue_map_lev@         -- line-event icons (Tienda / Gacha / Tragaperras)
local L_EMB = @crc:inarogue_map_emb@
local N_LEV = 24
local L_HINT = @crc:inarogue_map_hint@       -- 2 instances: "more map" arrows (0 left, 1 right)
local L_RUNNER = @crc:inarogue_map_runner@     -- inarogue_map_runner: 0 shadow, 1 the runner sprite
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
local FN = {QUIT = 251892872, UP = 2864407055, DOWN = 1347867430,
            LEFT = 919512181, RIGHT = 3615535246}
local G_ACCEPT, G_QUIT = 1847312674 --[[Aceptar]], 1330251112 --[[Abandonar]]
local I_ENTER, I_FUNC2 = 2750714971 --[[<CMD_ENTER>]], 2387151820 --[[<CMD_FUNC2>]]
local K_ENTER, K_FUNC2 = @crc:CMD_ENTER@, @crc:CMD_FUNC2@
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
  SALT_COFRE = 1,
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
local resume_at_open = false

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
  if n.state == ST_CLEAR or n.state == ST_CUR or n.state == ST_VISITED then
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
    local ok, id, code, match, always, plat, tag, icon, title, action = Call(RL.KIND, i)
    if ok == true then
      KIND_OF[Int(code)] = {id = id, match = match == true, always = always == true, plat = plat or "", tag = tag or "",
                            icon = icon or "", title = title, action = action}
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
  local exists, phase, cols, nn, ne, cur, curCol, seed, _, budget, _, stage, _, _, _, fog, rboss = Call(RL.INFO)
  if exists ~= true then
    local code, s = Call(RL.START, 0)
    Log("no run: new run, code", Int(code), "seed", tostring(s))
    exists, phase, cols, nn, ne, cur, curCol, seed, _, budget, _, stage, _, _, _, fog, rboss = Call(RL.INFO)
    if exists ~= true then
      return
    end
  end
  run = {phase = Int(phase), cols = Int(cols), cur = Int(cur), curCol = Int(curCol), seed = seed, budget = Int(budget)}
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
      if Int(state) == ST_NEXT then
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

-- A rival emblem's texture came in.
local function EmblemIn()
  emblems_in = true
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
      if not VRFW.paint.texture_in(path) then
        VRFW.paint.texture(path, "VictoryRoadDeluxe.inarogue_map.emblem", EmblemIn)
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
  return n ~= nil and not alive[i] and n.kind ~= K.start and n.state ~= ST_CLEAR and n.state ~= ST_CUR and
      n.state ~= ST_VISITED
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
  Quad(L_BG, 0, "rogue_map_bg", 960, 540, 1920, 1080)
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
      Kit.hide_off_screen(L_HINT, TITLE_I0 + i)
    end
    return
  end
  local total = G.TWA + G.TGAP
  for _, d in ipairs(digits) do
    total = total + TITLE_ADV[d + 1]
  end
  local x = G.SW / 2 - total / 2
  Quad(L_HINT, TITLE_I0, "rogue_map_title_word", x + G.TWA / 2, G.TY, G.TWW, G.TH)
  x = x + G.TWA + G.TGAP
  for i = 1, TITLE_DIGITS do
    local d = digits[i]
    if d ~= nil then
      Quad(L_HINT, TITLE_I0 + i, "rogue_map_title_d" .. d, x + TITLE_ADV[d + 1] / 2, G.TY, G.TDW, G.TH)
      x = x + TITLE_ADV[d + 1]
    else
      Kit.hide_off_screen(L_HINT, TITLE_I0 + i)
    end
  end
end

local function DrawHints()
  DrawTitle()
  if run == nil or (run.cols - 1) * G.DX + 2 * G.X0 <= G.SW then
    Kit.hide_off_screen(L_HINT, 0)
    Kit.hide_off_screen(L_HINT, 1)
    return
  end
  if cam > 1 then
    Quad(L_HINT, 0, "rogue_map_hint_l", 8 + G.HW / 2, G.CY, G.HW, G.HH)
  else
    Kit.hide_off_screen(L_HINT, 0)
  end
  if cam < MaxCam() - 1 then
    Quad(L_HINT, 1, "rogue_map_hint_r", G.SW - 8 - G.HW / 2, G.CY, G.HW, G.HH)
  else
    Kit.hide_off_screen(L_HINT, 1)
  end
end

local function DrawLine(li)
  local e = edges[line_edge[li] or -1]
  if run == nil or e == nil then
    Kit.hide_off_screen(L_LINE, li)
    return
  end
  local a, b = nodes[e.from], nodes[e.to]
  local xa, ya = XY(a)
  local xb, yb = XY(b)
  local d = b.slot - a.slot
  local blue = e.walked or (pending == 0 and run ~= nil and e.from == run.cur and e.to == reach[focus])
  local name = string.format("rogue_map_line_p_%s%d", d < 0 and "u" or "d", math.abs(d))
  Quad(L_LINE, li, name, (xa + xb) / 2, (ya + yb) / 2, G.DX, math.abs(d) * G.DY + 2 * G.PAD)
  local c = blue and FX.BLUE or (DeadEdge(e) and FX.DEAD or FX.WALK)
  Kit.colour(L_LINE, li, c)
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
    Kit.hide_off_screen(L_LEV, li)
    return
  end
  local xa, ya = XY(nodes[e.from])
  local xb, yb = XY(nodes[e.to])
  local sprite = "rogue_map_lev_" .. line.sprite
  if e.ev == LINE.gacha and GACHA[e.coin] ~= nil then
    sprite = string.format("rogue_map_coin_%02d", e.coin)      -- the constellation's coin
  end
  Quad(L_LEV, li, sprite, (xa + xb) / 2, (ya + yb) / 2, G.LEV, G.LEV)
  local c = DeadEdge(e) and FX.DEAD or FX.WALK
  Kit.colour(L_LEV, li, c)
end

local function InProgress(n)
  return n.state == ST_CUR and pending > 0
end

-- The node's own art word (Rogue/map_nodes.toml `plat` / `tag` / `icon`; "" = none).
local function Art(n, field)
  local x = KIND_OF ~= nil and KIND_OF[n.kind] or nil
  return x ~= nil and x[field] or ""
end

local function PlatSprite(n)
  local own = Art(n, "plat")
  local done = n.state == ST_CLEAR or n.state == ST_VISITED
  if own ~= "" and (n.kind == K.start or n.kind == K.boss) then
    return "rogue_map_plat_" .. own
  elseif own ~= "" and (n.kind == K.epic or n.kind == K.gate) and not done then
    return "rogue_map_plat_" .. own
  elseif InProgress(n) then
    return n.kind == K.elite and own ~= "" and "rogue_map_plat_" .. own or "rogue_map_plat_next"
  elseif done or n.state == ST_CUR then
    return "rogue_map_plat_clear"
  elseif Fogged(n) then
    return "rogue_map_plat_fog"
  elseif n.kind == K.elite and own ~= "" then
    return "rogue_map_plat_" .. own
  elseif n.state == ST_NEXT then
    return "rogue_map_plat_next"
  end
  return "rogue_map_plat_normal"
end

local function TagSprite(n)
  local own = Art(n, "tag")
  if n.kind == K.start then
    return own ~= "" and "rogue_map_tag_" .. own or nil
  elseif n.state == ST_CLEAR or (n.state == ST_CUR and not InProgress(n)) then
    return "rogue_map_tag_clear"
  elseif own ~= "" and (AlwaysShown(n.kind) or not Fogged(n)) then
    return "rogue_map_tag_" .. own
  end
  return nil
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
  funcLuaMenuCommand(MS.HIT, L_PLAT, k, on)
  funcLuaMenuCommand(MS.HOVER, L_PLAT, k, on)
end

-- Syncs the focus after keys moved the cursor.
local function SyncFocus()
  local k = reach[focus] ~= nil and node_inst[reach[focus]] or nil
  if k ~= nil and funcLuaMenuCommand(MS.FOCUS_ACTIVE, L_PLAT) then
    funcLuaMenuCommand(VRFW.commands.FOCUS_MOVE, L_PLAT, k)
  end
end

-- draw piece / plat / tag instance k
local function DrawNode(k)
  plat_box[k] = nil
  local i = inst_node[k]
  local n = i ~= nil and nodes[i] or nil
  SetHit(k, run ~= nil and n ~= nil and ReachOf(k) ~= nil)
  if run == nil or n == nil then
    Kit.hide_off_screen(L_PLAT, k)
    Kit.hide_off_screen(L_EMB, k)
    Kit.hide_off_screen(L_PIECE, k)
    Kit.hide_off_screen(L_TAG, k)
    funcLuaMenuCommand(C.ATTACH_TRACE, L_PIECE, k, PIECE_HERE, false)
    funcLuaMenuCommand(C.ATTACH_TRACE, L_PIECE, k, PIECE_CURSOR, false)
    return
  end
  local x, y = XY(n)
  Quad(L_PLAT, k, PlatSprite(n), x, y + G.PDY, G.PW, G.PH)
  local walk = ReachOf(k) ~= nil or InProgress(n)
  local tint = walk and FX.WALK or ((n.state == ST_CLEAR or n.state == ST_CUR or n.state == ST_VISITED or
      n.kind == K.start) and FX.CLEARED or (Dead(i) and FX.DEAD or FX.LOCKED))
  Kit.colour(L_PLAT, k, tint)
  Kit.colour(L_EMB, k, tint)
  -- What the platform shows is drawn on the mod's quad layer in the normal pass, because the backdrop quad covered the retail piece (emblem, INICIO, focus ring).
  local hid = Hidden(i)
  if n.kind ~= K.start and (hid or AlwaysShown(n.kind) or not Fogged(n)) then
    local ex, ey = x, y + G.EMB_DY
    if hid then
      Kit.textured_quad(L_EMB, k, CRC32(ART.marker), RN.UNKNOWN, ex, ey, G.EMB, G.EMB)
    elseif Art(n, "icon") ~= "" then
      Quad(L_EMB, k, "rogue_map_icon_" .. Art(n, "icon"), ex, ey, G.EMB, G.EMB)
    else
      local etex, esprite = Emblem(n)
      if etex ~= nil then
        Kit.textured_quad(L_EMB, k, etex, esprite, ex, ey, G.EMB, G.EMB)
      else
        Kit.hide_off_screen(L_EMB, k)
      end
    end
  else
    Kit.hide_off_screen(L_EMB, k)
  end
  -- Shows the retail piece at 80 %.
  Kit.show(L_PIECE, k)
  funcLuaMenuCommand(C.SCALE, L_PIECE, G.PS, G.PS, 1, k)
  Kit.place(L_PIECE, k, x, y)
  funcLuaMenuCommand(C.MESH_VISIBLE, L_PIECE, MESH_BASE, false, k)
  for _, m in ipairs(PIECE_HIDE) do
    funcLuaMenuCommand(C.MESH_VISIBLE, L_PIECE, m, false, k)
  end
  funcLuaMenuCommand(C.MESH_VISIBLE, L_PIECE, MESH_RING, n.state == ST_NEXT or InProgress(n), k)
  -- The piece is drawn in the normal pass.
  if n.kind == K.start then
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_PIECE, CRC32(TEX_PIECE), SPR_START, NODE_EMBLEM, 0, k)
    funcLuaMenuCommand(C.MESH_VISIBLE, L_PIECE, MESH_EMBLEM, true, k)
  elseif Fogged(n) and not hid and not AlwaysShown(n.kind) then
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_PIECE, CRC32(TEX_PIECE), SPR_FOG, NODE_EMBLEM, 0, k)
    funcLuaMenuCommand(C.MESH_VISIBLE, L_PIECE, MESH_EMBLEM, true, k)
  else
    funcLuaMenuCommand(C.MESH_VISIBLE, L_PIECE, MESH_EMBLEM, false, k)
  end
  funcLuaMenuCommand(C.ATTACH_TRACE, L_PIECE, k, PIECE_HERE, i == run.cur)
  local tag = TagSprite(n)
  if tag ~= nil then
    Quad(L_TAG, k, tag, x, y + G.TAG_DY, G.TW, G.TH)
  else
    Kit.hide_off_screen(L_TAG, k)
  end
end

local function ShowCursor()
  local node = reach[focus]
  local k = node ~= nil and node_inst[node] or nil
  if shown >= 0 and shown ~= k then
    funcLuaMenuCommand(C.ATTACH_TRACE, L_PIECE, shown, PIECE_CURSOR, false)
  end
  if k == nil then
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_CURSOR, 0, false)
    shown = -1
    return
  end
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_CURSOR, 0, true)
  funcLuaMenuCommand(C.ATTACH_TRACE, L_PIECE, k, PIECE_CURSOR, true)
  funcLuaMenuCommand(C.CURSOR_LOC, L_PIECE, PIECE_CURSOR, k, N_PIECES)
  shown = k
end

--@lib victoryroaddeluxe_inarogue_screen.lua#GuideLine

local function UpdateMapHeader()
  funcLuaMenuCommand(C.TEXT, L_HEADER, @crc:_text_sub_title02@, "", 0)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_HEADER, 359090089 --[[#/menu/220_img/rogue/rogue_mode.g4tx]], 3611235591 --[[rogue_mode_plate: INAROGUE's phoenix plate]], MODE_ICON_NODE, 0, 0)
end

local function UpdateButtonGuide()
  local texts, icons, offs, cmds = {G_ACCEPT}, {I_ENTER}, {0}, {K_ENTER}
  if run ~= nil then
    local act = G_ACCEPT
    local n = nodes[run.cur]
    if pending > 0 and n ~= nil then
      local x = KIND_OF ~= nil and KIND_OF[n.kind] or nil
      act = (x ~= nil and type(x.action) == "number" and x.action ~= 0) and x.action or G_ACCEPT
    end
    texts, icons, offs, cmds = {G_QUIT, act}, {I_FUNC2, I_ENTER}, {0, 18}, {K_FUNC2, K_ENTER}
  end
  funcLuaMenuCommand(VRFW.commands.GUIDE_TEXTS, MENU, L_BTN_GUIDE, texts, icons, offs, {}, {})
  funcLuaMenuCommand(VRFW.commands.GUIDE_KEYS, MENU, L_BTN_GUIDE, cmds)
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
  Kit.set(L_PLAT, k, "sc", C.SCALE, L_PLAT, G.PW * s / G.Q, G.PH * s / G.Q, 1, k)   -- the scale the kit's quads use
  local c = 0.86 + 0.14 * (0.5 + 0.5 * w)
  Kit.colour(L_PLAT, k, {c, c, 1})
  if n.kind ~= K.start and (Hidden(node) or AlwaysShown(n.kind) or not Fogged(n)) then
    Kit.place(L_EMB, k, x, y + G.EMB_DY - FX.BOB * w)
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
  Kit.hide_off_screen(L_RUNNER, 0)
  Kit.hide_off_screen(L_RUNNER, 1)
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
  Kit.textured_quad(L_RUNNER, 0, CRC32(ART.marker), RN.SHADOW, x, y, RN.SHADOW_W, RN.SHADOW_H)
  Kit.textured_quad(L_RUNNER, 1, CRC32(rn.tex), CRC32(rn.prefix .. suffix), x, y - RN.FOOT + RN.BOX / 2, RN.BOX, RN.BOX)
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

local function Cofre()
  local kind, id, tier, name, owned, total = Call(LOOT.CMD, run.cur, LOOT.SALT_COFRE)
  kind = Int(kind)
  Log("cofre", run.cur, "kind", kind, "id", tostring(id), "tier", Int(tier), "name", tostring(name))
  Message(RTx(RT.CHEST))
  if kind == 3 then
    funcLuaCommand(C.SE, SE_OK)
    Message(RTx(RT.FORM, tostring(name), Int(tier), Int(owned), Int(total)))
  elseif (kind == 1 or kind == 2) and type(id) == "number" and id ~= 0 then
    if Call(VRFW.commands.ITEM_FITS, id, 1) == false then
      Message(RTx(RT.FULL))
      return
    end
    Call(LOOT.ADD, id, 1)
    save_watch = SaveWatch("chest item", Log)   -- the item is in the INAROGUE save before the node counts as cleared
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
local OFFER_SHOP, OFFER_SLOT, OFFER_EVENT, OFFER_CHEST = 1, 2, 3, 4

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
  elseif (ev == LINE.shop and OpenOffer(OFFER_SHOP)) or (ev == LINE.slot_machine and OpenOffer(OFFER_SLOT)) then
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
    local code, text, action, p2, slot = Call(RL.OFFER, 2, pick)
    Log("offer pick", pick, "code", Int(code), "action", Int(action))
    if Int(code) == 0 then
      funcLuaCommand(C.SE, SE_OK)
    end
    if Int(action) == 1 and type(p2) == "number" and Int(slot) >= 0 then
      CreatePlayer(p2, Int(slot))
    end
    if type(text) == "string" and text ~= "" then
      Message(text)
    end
    if exclusive == true and Int(code) == 0 then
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
        if can == true and Ask(type(q) == "string" and q or "") then
          local code, text, action, p2, slot = Call(RL.OFFER, 2, i)
          Log("offer choice", i, "code", Int(code), "action", Int(action))
          if Int(code) == 0 then
            funcLuaCommand(C.SE, SE_OK)
          end
          if Int(action) == 1 and type(p2) == "number" and Int(slot) >= 0 then
            CreatePlayer(p2, Int(slot))
          end
          if type(text) == "string" and text ~= "" then
            Message(text)
          end
          if exclusive == true and Int(code) == 0 then
            break
          end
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
  local done = run.phase
  local c3, phase = Call(RL.NEXT)
  Log("next phase code", Int(c3), "phase", Int(phase))
  if Int(c3) == 0 then
    Message(RTx(TXT.BOSS_DONE, done, Int(phase)))
    focus = 1
    ReadRun()
    DrawAll()
  else
    Message(RTx(TXT.ERROR, Int(c3)))
  end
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
  Close(4)
  return true
end

-- Applies the node's own effect (stage 2).
local function NodeEffect(n)
  local k = n.kind
  if IsMatchKind(k) then
    return PlayMatch(n)
  end
  if k == K.recruit then
    Recruit()
  elseif k == K.chest then
    if not OpenOffer(OFFER_CHEST) then        -- a relic to choose; else the loot table
      Cofre()
    end
  elseif k == K.event and OpenOffer(OFFER_EVENT) then
    Log("event node done")
  elseif k == K.event then
    Message(RTx(TXT.EVENT_PENDING))
  else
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
  if stage == ST_ARRIVED then
    LineEvent(Int(ev), Int(coin))
    local c = Int(Call(RL.STAGE, ST_NODE))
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
  local c = Int(Call(RL.STAGE, ST_NODE))
  if c ~= 0 then
    Message(RTx(TXT.ERROR, c))
    return
  end
  -- Sets the pending stage to NodeEffect.
  pending = ST_NODE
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
  local gx, gy = funcLuaMenuCommand(VRFW.commands.LAYER_GLOBAL_POSITION, L_PLAT, k)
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
  ReadScreen()
  focus, shown = 1, -1
  rn, rn_ready = nil, false
  ReadRun()
  Layout()
  resume_at_open = false
  Log("open", has_loader, run ~= nil, "pending stage", pending)
end

local function OpenMapLayers()
  funcLuaMenuCommand(C.OPEN_LAYER, L_BG, 0)
  funcLuaMenuCommand(C.OPEN_LAYER, L_HERE, 0)
  funcLuaMenuCommand(C.OPEN_LAYER, L_RUNNER, 0)
  funcLuaMenuCommand(C.OPEN_LAYER, L_RUNNER, 1)
  for i = 0, TITLE_I0 + TITLE_DIGITS - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_HINT, i)
  end
  for i = 0, N_LEV - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_LEV, i)
  end
  for i = 0, N_LINES - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_LINE, i)
  end
  for i = 0, N_PIECES - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_PLAT, i)
    funcLuaMenuCommand(C.OPEN_LAYER, L_PIECE, i)
    funcLuaMenuCommand(C.OPEN_LAYER, L_EMB, i)
    funcLuaMenuCommand(C.OPEN_LAYER, L_TAG, i)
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
  elseif a1 == L_PIECE then
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, PIECE_CURSOR, false)
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, PIECE_HERE, false)
    DrawNode(a2)
  elseif a1 == L_LINE then
    DrawLine(a2)
  elseif a1 == L_EMB then
    if inst_node[a2] == nil then
      Kit.hide_off_screen(a1, a2)
    else
      DrawNode(a2)
    end
  elseif a1 == L_PLAT or a1 == L_TAG then
    if inst_node[a2] == nil then
      Kit.hide_off_screen(a1, a2)
      if a1 == L_PLAT then
        SetHit(a2, false)
      end
    end
  elseif a1 == L_HINT then
    DrawHints()
  elseif a1 == L_LEV then
    DrawLev(a2)
  elseif a1 == L_BG then
    DrawBg()
  elseif a1 == L_RUNNER then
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
    funcLuaMenuCommand(MS.FOCUS_ENABLE, L_PLAT, true)   -- mouse: the platforms take hover / click (MOUSE_LAYERS)
    Kit.open_list_anchor(a1)
    DrawAll()
    Ptr.reset()
    rn_ready = true
    if funcLuaCommand(C.FADE_DONE) then
      funcLuaCommand(VRFW.commands.FADE, 0, 0.3)
    end
    if resume_at_open then
      resume_at_open = false
      StartCo(Resume)
    end
  elseif a1 == L_PIECE then
    DrawNode(a2)
    if reach[focus] ~= nil and node_inst[reach[focus]] == a2 then
      shown = -1
      ShowCursor()
    end
  elseif a1 == L_LINE then
    DrawLine(a2)
  elseif a1 == L_GUIDE_LINE then
    UpdateGuideLine()
  end
end

-- Handles mouse hover when the engine focus moved onto a platform.
function OnChangeFocus(a1, a2)
  if a1 ~= L_PLAT or vrfw_co ~= nil then
    return
  end
  HoverFocus(VRFW.focus.get(L_PLAT) or a2)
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
  StartCo(Go)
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
  elseif a1 == L_PLAT then
    DecideAt(ReachOf(a2) ~= nil and a2 or VRFW.focus.get(L_PLAT))
  end
end

function OnFunction(a1, a2)
  if vrfw_co ~= nil then
    return 1
  end
  local id = a1
  if a1 ~= FN.QUIT and a1 ~= FN.UP and a1 ~= FN.DOWN and a1 ~= FN.LEFT and a1 ~= FN.RIGHT then
    id = a2
  end
  if id == FN.UP or id == FN.LEFT then
    MoveFocus(-1)
  elseif id == FN.DOWN or id == FN.RIGHT then
    MoveFocus(1)
  elseif id == FN.QUIT then
    StartCo(Quit)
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
  elseif a1 == L_PLAT then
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

-- frame-calls: own screen: the pointer is read on input news (VRFW.pointer); loop left: the focused platform's pulse and the runner's walk are drawn frame by frame. The platform pulses scale, prim colour and the emblem's place together: VRFW.layer_pulse writes only the scale, and the prim colour goes through the CMenuCreatePrimitiveComponent getter 0xAE7B0, one of ~110 identical template getters with no unique pattern, so the pulse stays here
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
