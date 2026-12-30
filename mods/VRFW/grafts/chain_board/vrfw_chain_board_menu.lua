-- vrfw_chain_board_menu (plain Lua 5.2 source)
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")   -- header helpers (soccer top inc) + general window inc

local MENU = @crc:vrfw_chain_board_menu@
local KEY_CHAIN = @crc:vrfw_chain_board@        -- crc32("vrfw_chain_board"): parameter in, the chain index
local KEY_RESULT = @crc:vrfw_chain_pick@
-- Keys of a chain hub.
local KEY_HUB = @crc:vrfw_chain_hub@
local KEY_PICK_CHAIN = @crc:vrfw_chain_pick_chain@

-- texts (menu_text rows of the framework, crc32 of the row id)
local T = {
  HELP_BTN = 3827205774, MATCH = 1512699946,
  RANK = 2512483472, LOCKED = 1092847605,
  START = 3205195936, CHAIN_RANK = 2653903958, CHEST = 3677785752, CHEST_OPEN = 1469045648, ASK = 3261041561,
  CHEST_OPENED = 38741007, LOCKED_MSG = 1210977422, SCHEST = 2867057922, SLOT = 923124444,
  -- Keys of the chest rewards.
  CHEST_FULL = 2499750840, CHEST_BANK_FULL = 1861024750, MC_SUPPLIED = 1858888448, CHEST_PLAYER = 922777905,
  -- Keys of the team card.
  CARD_LEVEL = 2793446092, CARD_REQ = 594567671, CARD_REQ_NONE = 2976084942, CARD_UNKNOWN = 697218748,
  CARD_CHEST = 3849747250, CARD_SCHEST = 390217589, CARD_SCHEST_RULE = 4095379111,
  CARD_WINS = 3412778781,   -- vrfw_chain_card_wins: the wins against the tile's team
  -- Keys of a match tile's rewards box.
  REWARD_GOT = 3379297442, PRIZE_EMBLEM = 3984245770, PRIZE_KIT = 2896219202, PRIZE_ITEM = 2488379808,
  DROP_UNKNOWN = 1233052892, RANK_FULL = 1667156185,
  REWARD_HAD = 1090750069,     -- vrfw_chain_reward_had: «<item> (ya lo tenías)», a one-copy rank reward already held
  DROP_CHANCE = 1924606888,    -- vrfw_chain_drop_chance: «<item> <chance> %», a revealed chance drop
  -- Keys of a double chest.
  CARD_DCHEST = 160501078, DCHEST_RULE = 979975818, DCHEST_HALF = 2280379239, DCHEST_EMPTY = 4144261363,
  DCHEST_RULE_A = 1178752425, DCHEST_HALF_A = 1932131151, CARD_ACHEST_RULE = 42007469,
  -- Keys of a blocked tile.
  CARD_BLOCKED = 1593703163, BLOCKED_OPEN = 2346704855, BLOCKED_MSG = 2829757331,
  -- Keys of a path tile.
  CARD_PATH = 1659274539, PATH_RULE = 2922719517, PATH_OPEN = 1285359221,
  REQ = {win = 2489642486, chain = 3845247950, team_level = 4057630989, player = 2669710775, item = 4068935912,
         previous_rank = 2073778595},   -- crc32("vrfw_chain_req_previous_rank")
  -- Keys of the chain hub's list.
  HUB_TITLE = 1818676472, HUB_MATCHES = 2420571302, HUB_OPEN = 1175154506,
}

local L_ROW = @crc:save01_02_list_item@        -- save01_02_list_item (1 instance: the input anchor, off screen)
local L_HEADER = @crc:mainmenu90_01_header@      
local L_GUIDE_LINE = @crc:mainmenu90_05_content_guide_line01@ 
local L_CURSOR = @crc:cmn05_01_cursor@     -- cmn05_01_cursor (hidden: the ring is the cursor)
local L_BTN_GUIDE = @crc:mainmenu01_06_base_button_guide@  
local L_BTN = @crc:mainmenu01_07_button_guide@           
local L_RET = @crc:mainmenu01_10_return_arrow_button_guide@        
local L_BG = 1438174967         -- vrfw_chain_bg     x2    (draw priority 451) page panels
local L_LINE = 1243567693       -- vrfw_chain_line         (453) links
local L_TILE = 3984870335       -- vrfw_chain_tile         (455) tile plates (mouse hit areas)
local L_EMB = 2912079495        -- vrfw_chain_emb          (457) crest / icon
local L_TAG = 1823063107        -- vrfw_chain_tag          (458) rank badge / check
-- The overlay form's pieces (§11, the Chronicle board's look): road side bands / tops, pad side bands / tops under the
-- tiles (446-449), the orb pill (456) and the orbs (458) over them.
local NL = {RSIDE = @crc:vrfw_chain_rside@, RTOP = @crc:vrfw_chain_rtop@, PSIDE = @crc:vrfw_chain_pside@,
            PTOP = @crc:vrfw_chain_ptop@, PILL = @crc:vrfw_chain_pill@, ORB = @crc:vrfw_chain_orb@}
local L_UI = 3078842214
local L_TITLE = 1998461325
local L_BACK = 4140114828      -- vrfw_chain_back   x1    (445) background picture, under every board piece
local L_RETAIL_BG = @crc:mainmenu90_00_background@
local L_HELP = 938197549       -- vrfw_chain_helpwin x1    (460) the help window's panel
local L_CARD = 2367650408
-- Layer of vrfw_chain_cardtxt x11 (save01_02_list_item, 551).
local L_CARDTXT = 36395481
local TXT_REWARD0, TXT_DROP0 = 3, 5
-- Layer of vrfw_chain_icon x29 (461).
local L_ICON = 4271885152
local ICON_CREST, ICON_BADGE0, ICON_SEP0, ICON_HELP_END = 0, 1, 7, 12
local ICON_REWARD0, ICON_RULE, ICON_DROP0, ICON_TICK0 = 12, 16, 17, 23
-- LINE / TILE / MATCH / ROAD / ORB: the instances this opening uses, at most what the menu declaration creates
-- (Interface/Menus/chain_board.toml), set when the layers open (ReadPools). TILE: per tile (tile, emb, pside, ptop);
-- MATCH: per match tile (tag, pill; `orbs` orbs each)
local N = {BG = 2, LINE = 0, TILE = 0, MATCH = 0, UI = 12, TITLE = 8, HELP = 1, CARD = 2, CARDTXT = 11, ICON = 29,
           ARROW0 = 3, REWARD = 2, DROP = 4, TILE_DROP = 6, DROP_COLUMNS = 3, ROAD = 0, ORB = 0}

local C = {
  TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@, LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
  ATTACH_TRACE = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@,
  OPEN_LAYER = @crc:CMND_OPEN_LAYER@,
  HIT_ZONE = @crc:CMND_SET_MENU_COLLISION_HIT_ALL@,        -- (layer, idx, bool): the instance's engine mouse zone
  HOVER_FOCUS = @crc:CMND_SET_ON_CHANGE_FOCUS_MOUSE@,   -- (layer, idx, bool): CMND_SET_ON_CHANGE_FOCUS_MOUSE
  GUIDE_SET = 2209673388, GUIDE_CMD = 452337289, GUIDE_OPT = 1432240275,
  SE = @crc:CMND_SND_PLAY_SE@, MENU_ACTIVE = 1558704558, CLOSE_MENU = @crc:CMND_CLOSE_MENU_OBJECT@,
  FADE = 609722083, FADE_DONE = 2259183189,
  MSG_BUTTON_ACCEPT = 10, MSG_OPEN = 2289627655, MSG_KIND = 2351835063, MSG_RESULT = 1523741473, MSG_DONE = 682363669, MSG_BUSY = 898725220,
  TEXT_VISIBLE = @crc:CMND_SET_MENU_TEXT_VISIBLE@,
  ROTATE = 3476640154,
  DRAW_PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@,    -- (layer, instance, priority, children too)
  DROP_PREVIEW = @crc:CMND_VRFW_DROP_PREVIEW@,
  DROP_LIST_OF = @crc:CMND_VRFW_DROP_LIST_OF@,
  ITEM_PARAM = @crc:CMND_GET_ITEM_PARAM@,          -- (item, 0) -> the item's name
  LAYER_NUM = @crc:CMND_GET_CREATE_LAYER_NUM@,     -- (layer) -> the instances the menu declaration creates
}
local CUR = @crc:cursor@
local FN = {UP = 3555250086, DOWN = 2280944256, LEFT = 3781952979, RIGHT = 3907130610, HELP = 2475474455,
            PAGE_NEXT = 107610208 --[[vrfw_chain_page_next]], PAGE_PREV = 3198654473 --[[vrfw_chain_page_prev]]}
local G_ACCEPT = 1847312674 --[[Accept]]
local I_ENTER = 2750714971 --[[<CMD_ENTER>]]
local K_ENTER, K_FUNC2 = @crc:CMD_ENTER@, @crc:CMD_FUNC2@
local SE_OK, SE_DECIDE, SE_BACK = @crc:sy0000@, @crc:sy0010@, @crc:sy0006@
local SE_NG = 2086672038 --[[sy0003]]
local ROW_MESHES = {@crc:_list_base_s01_on@, @crc:_list_base_s01_off@, @crc:_list_icon_dmy_s01_on@, @crc:_list_icon_dmy_s01_off@, @crc:_list_base_s01_ol@, @crc:_list_base_s01_ok@, @crc:_list_icon_dmy_s01_ok@}
local TEXT_ON, TEXT_OFF = @crc:_text_list01_on@, @crc:_text_list01_off@

local ART_SCREEN = "chain_board"   -- VRFW.screen_art: the screen whose roles the mods declare
-- Fallback look for a role nobody declares.
local FALLBACK = {
  card = {"square", {0.34, 0.40, 0.63}}, help_panel = {"square", {0.25, 0.31, 0.53}}, line = {"square", {1, 1, 1}},
  ring = {"ring", {1, 0.78, 0.2}}, arrow_l = {"arrow_l", {1, 1, 1}}, arrow_r = {"arrow_r", {1, 1, 1}},
  tile_open = {"square", {0.38, 0.80, 0.90}}, tile_done = {"square", {0.38, 0.84, 0.55}},
  tile_hidden = {"square", {0.90, 0.42, 0.22}}, tile_start = {"square", {0.84, 0.29, 0.29}},
  tile_chest = {"square", {0.45, 0.42, 0.74}}, tile_locked = {"square", {0.60, 0.64, 0.72}},
  icon_chest = {"circle", {0.75, 0.78, 0.85}}, icon_chest_locked = {"circle", {0.45, 0.47, 0.52}},
  icon_chest_open = {"circle", {0.95, 0.95, 0.95}}, icon_schest = {"circle", {1, 0.77, 0}},
  icon_schest_locked = {"circle", {0.55, 0.45, 0.15}}, icon_schest_open = {"circle", {1, 0.9, 0.5}},
  icon_start = {"circle", {0.9, 0.3, 0.3}}, icon_blocked = {"circle", {0.85, 0.15, 0.15}},
  icon_unblocked = {"circle", {0.3, 0.75, 0.4}}, icon_unknown = {"circle", {0.2, 0.22, 0.3}},
  icon_lock = {"circle", {0.6, 0.62, 0.7}}, icon_check = {"circle", {0.3, 0.75, 0.4}},
  drop_tick = {"circle", {0.3, 0.75, 0.4}},   -- over a revealed one-copy drop the player already holds
  -- the overlay form's pieces (§11)
  node_base = {"circle", {0.62, 0.80, 1}}, node_ring = {"ring", {0.3, 1, 0.75}}, node_pill = {"square", {0.04, 0.10, 0.26}},
  node_orb_1 = {"circle", {0.3, 0.7, 1}}, node_orb_2 = {"circle", {1, 0.6, 0.25}}, node_rank_none = {"circle", {0.33, 0.33, 0.33}},
  node_start = {"circle", {0.2, 0.55, 0.85}}, node_chest = {"circle", {0.75, 0.78, 0.85}},
  node_chest_open = {"circle", {0.95, 0.95, 0.95}}, node_chest_locked = {"circle", {0.45, 0.47, 0.52}},
  node_blocked = {"circle", {0.85, 0.15, 0.15}}, node_unblocked = {"circle", {0.3, 0.55, 0.95}},
  node_unknown = {"circle", {0.2, 0.22, 0.3}},
}
-- Geometry from chain_board_art.py GEOM (screen pixels, y down).
local G = {CX = 960, BOARD_W = 1760, GRID_H = 540, GRID_CY = 680, CELL_MAX = 180, GAP = 0.45, TILE = 0.78,
           ICON = 0.62, CHEST = 0.96, BADGE = 0.3, RING = 1.18, LINE = 12, ARROW = 56,
           PICTURE_W = 2580 --[[a walk Picture: 1080 px high, as wide as a 3440 x 1440 screen (route-board.md §14)]], HEX_DX = 0.92, SLIDE_KEEP = 0.62, SLIDE_END = 2,
           POINT_REACH = 0.75 --[[the overlay form's pointer reach round a piece, in cells: the nearest piece within it]]}
-- Geometry of the team card (chain_board_art.py CARD).
local CARD = {CX = 960, BOARD_CX = 540, CY = 236, W = 860, H = 176, CREST = 144, CREST_DX = 88, TEXT_DX = 32,
              NAME_Y = 186, NAME_S = 1.35, LINE_S = 0.8, LINE1_Y = 242, LINE2_Y = 284}
CARD.HOME_CY = CARD.CY   -- the overlay form moves the card (and the rewards box beside it) by CardAt
-- Geometry of the rewards box, which has the same height as the card and sits 20 px right of it.
local BOX = {CX = 1400, W = 820, PAD = 20, ROW_Y = 40, BADGE = 34, ICON = 36, ICON_DX = 42, NAME_DX = 88, GAP = 16,
             NAME_S = 0.68, RULE_Y = 72, RULE = 2, RULE_COLOUR = {0.59, 0.67, 0.82}, DROP_Y = 104, DROP_PITCH = 42,
             DROP_ICON = 32, DROP_NAME_DX = 42, GLYPH_W = 17, PAID_TINT = {0.5, 0.5, 0.5}, TICK = 20, TICK_DX = 12, TICK_DY = -12}
-- Offset of the page title's text.
local TEXT_DX = 226
-- Link colours of IE3's link pieces.
local COLOUR = {DONE = {0.38, 0.84, 0.55}, OPEN = {0.32, 0.64, 1}, LOCKED = {0.8, 0.87, 0.93}, WHITE = {1, 1, 1}}

local board = nil          -- the board (VRFW.chain.board)
local focus = 1        -- focused tile (1-based)
local view = 0         -- first page on screen (0-based)
local slide = 0        -- the page turn's offset (layout units), eased to 0 frame by frame (Step)
local cell = 100
local pos = {}         -- tile -> {x, y} for the tiles on screen
local slot_of = {}     -- tile -> pool instance (tile / emb / pside / ptop) while on screen
local mslot_of = {}    -- match tile -> pool instance (tag / pill; orbs from mslot * orbs) while on screen
local page_arrows = {} -- the page arrows drawn: {x, y, tile beyond it}
local ready = false
-- the input that opened this screen (Accept on the board) must not reach it.
local open_guard              -- made by OnInit (VRFW.key_repeat.wait: VRFW is built after the chunk)
local vrfw_co = nil
local help_open = false
local pay_check = nil  -- the board whose late chest payouts were already looked for (Step)
-- State of a chain hub.
local HUB = nil
local mode = "board"
local hfocus, htop = 1, 1

local Log                       -- set in OnInit

--@lib vrfw_menu_kit.lua#Call,Int

--@lib vrfw_menu_kit.lua#Pointer
local Kit, Ptr                  -- set in OnInit

local function Pages()
  return math.max(1, #board.pages)
end

local function Shown(p)
  if Pages() == 1 then
    return p == 0 and 1 or nil
  end
  if p == view then
    return 1
  elseif p == view + 1 and board.layout ~= "hex" then
    return 2
  end
  return nil
end

-- Pages on screen: two square pages side by side; a hex page fills the screen (one at a time)
local function OnScreen()
  return (Pages() == 1 or board.layout == "hex") and 1 or 2
end

-- A hex page's width in layout units (cells)
local function HexWidth()
  return (board.cols - 1) * G.HEX_DX + 1
end

-- The screen x of a hex page's left / right edge (the page turn's slide included)
local function HexEdge(right)
  return G.CX + (right and 1 or -1) * HexWidth() * cell / 2 + slide
end

-- the left edge of the k-th page on screen (1 / 2)
local function PageLeft(k)
  local n = OnScreen()
  local w = (n * board.cols + (n - 1) * G.GAP) * cell
  return G.CX - w / 2 + (k - 1) * (board.cols + G.GAP) * cell + slide
end

local function HexLayout()
  cell = math.min(G.BOARD_W / HexWidth(), G.GRID_H / (board.rows + 0.5), G.CELL_MAX)
  local left = G.CX - (board.cols - 1) * G.HEX_DX * cell / 2 + slide
  local n = 0
  for t, tile in ipairs(board.tiles) do
    if Shown(tile.page) ~= nil and n < N.TILE then
      pos[t] = {left + tile.col * G.HEX_DX * cell, G.GRID_CY + (tile.row + (tile.col % 2) * 0.5 - board.rows / 2 + 0.25) * cell}
      slot_of[t] = n
      n = n + 1
    end
  end
end

-- A portal mini-map: every tile at its own screen point, one plate size.
local function MapLayout()
  cell = board.node_size / G.TILE
  local n = 0
  for t, tile in ipairs(board.tiles) do
    if n < N.TILE then
      pos[t] = {tile.col, tile.row}
      slot_of[t] = n
      n = n + 1
    end
  end
end

-- The overlay form (route-board.md §14, a walk with Board = "overhead"): the board over the walk map seen from above.
-- Each hex cell is laid on the map round the walk's point in the camera's ground frame (columns along the view's
-- right, rows toward the camera, `spacing` metres per column) and drawn at its screen point
-- (CMND_VRFW_FIELD_OVERHEAD_PROJECT); no background picture. Set by OnInit from the param vrfw_chain_overlay.
local OVERLAY = {P = 2339267890 --[[crc32 vrfw_chain_overlay: the walking node's index + 1]],
                 P_AUTO = 274178398 --[[crc32 vrfw_chain_autopick: a tile picked in the walk, played at once]],
                 WALK = @crc:CMND_VRFW_TEAM_ROUTE_NODE_WALK@, PROJECT = @crc:CMND_VRFW_FIELD_OVERHEAD_PROJECT@,
                 on = nil, auto = nil,
                 RING_PRIORITY = 456,   -- the focus ring: over the round bases (455), behind the crests (457)
                 -- [config.chain_overlay] of the chain's mod: the pieces' sizes in board px (the Chronicle board's own,
                 -- drawn at cell / board_cell); card_y: the team card's centre (the board takes the screen above
                 -- it); `badge` names the section of the orb pill
                 -- layout (pill_width, first_socket, rank_centre, rank_size, orb_scale). No section: the plain plates.
                 KEYS = {"board_cell", "crest", "crest_dy", "crest_box", "base_width", "base_height", "base_dy",
                         "pill_height", "pill_dy", "orb", "orbs",
                         "orb_spacing", "ring_width", "ring_height", "card_y"},
                 BADGE_KEYS = {"pill_width", "first_socket", "rank_centre", "rank_size", "orb_scale"}}

-- The overlay form's piece look of the board's mod ([config.chain_overlay], which a board's mod may leave out), or nil
-- (the plain plates).
local function OverlayLook()
  local mod = board ~= nil and board.mod or ""
  local function get(path, kind)
    return VRFW.host.config_optional(mod, path, kind or "number")
  end
  if mod == "" then
    return nil
  end
  local L = {}
  for _, k in ipairs(OVERLAY.KEYS) do
    L[k] = get("chain_overlay." .. k)
    if L[k] == nil then
      Log("overlay", mod, "chain_overlay." .. k, "missing: the plain plates")
      return nil
    end
  end
  -- the roads and pads as the board draws them at the walking node (its [route_map] measures, its pad's colours)
  local r = OVERLAY.on ~= nil and OVERLAY.on.road or {}
  if #r < 10 then
    Log("overlay", mod, "the walk gave no road measures: the plain plates")
    return nil
  end
  L.road_width, L.pad_width, L.pad_height, L.side_drop = r[1], r[2] * 2, r[3] * 2, r[4]
  L.road_top, L.road_side = {r[5] / 255, r[6] / 255, r[7] / 255}, {r[8] / 255, r[9] / 255, r[10] / 255}
  local badge = get("chain_overlay.badge", "string")
  if badge ~= nil and badge ~= "" then
    L.badge = {}
    for _, k in ipairs(OVERLAY.BADGE_KEYS) do
      L.badge[k] = get(badge .. "." .. k)
      if L.badge[k] == nil then
        Log("overlay", mod, badge .. "." .. k, "missing: no orb pill")
        L.badge = nil
        break
      end
    end
  end
  return L
end

-- The team card (and the rewards box beside it) centred at y (CARD.HOME_CY = its own place).
local function CardAt(y)
  local dy = y - CARD.CY
  CARD.CY, CARD.NAME_Y, CARD.LINE1_Y, CARD.LINE2_Y = CARD.CY + dy, CARD.NAME_Y + dy, CARD.LINE1_Y + dy, CARD.LINE2_Y + dy
end

local function OverlayLayout()
  local o = OVERLAY.on
  local yaw = math.rad(o.yaw)
  local fx, fz = math.sin(yaw), math.cos(yaw)    -- the view's ground forward
  local rx, rz = -fz, fx                         -- its ground right (the camera basis of the overhead view)
  local screen
  if o.picture ~= nil then
    -- the picture form: the view's own camera in Lua (route-board.md §14: `height` up, `pitch` down onto the point), as
    -- the picture was rendered; Hor+ (a fixed vertical fov), so the px are the same at 16:9, 16:10 and 21:9
    local back, t = o.height / math.tan(math.rad(o.pitch)), math.tan(math.rad(o.fov) / 2)
    local fl = math.sqrt(back * back + o.height * o.height)
    local f = {fx * back / fl, -o.height / fl, fz * back / fl}
    local up = {-fx * f[2], back / fl, -fz * f[2]}      -- right x forward, right = (rx, 0, rz)
    local ex, ez = o.px - fx * back, o.pz - fz * back
    screen = function(x, z)
      local vx, vy, vz = x - ex, -o.height, z - ez
      local d = (vx * f[1] + vy * f[2] + vz * f[3]) * t
      if d <= 0.001 then
        return nil
      end
      return {G.CX + 540 * (vx * rx + vz * rz) / d, 540 - 540 * (vx * up[1] + vy * up[2] + vz * up[3]) / d}
    end
  else
    screen = function(x, z)
      -- the camera's real aspect (Hor+: 21:9 sees more of the stadium sideways, the board keeps its size round the centre)
      local ok, sx, sy, aspect = funcLuaCommand(OVERLAY.PROJECT, x, 0, z)
      if ok ~= true then
        return nil
      end
      return {G.CX + sx * 540 * (tonumber(aspect) or 16 / 9), 540 - sy * 540}
    end
  end
  o.screen, o.ground = screen, {}
  -- in cells: a column step (a hex column HEX_DX), a page's width; the pages on screen as on the 2D board (two square
  -- pages side by side, GAP apart; a hex page alone), the page arrows turning them
  local hex = board.layout == "hex"
  local step = hex and G.HEX_DX or 1
  local page_w = (board.cols - 1) * step + 1
  local width = OnScreen() * page_w + (OnScreen() - 1) * G.GAP
  o.mpc = o.spacing / step   -- metres per cell (BoardSpacing = metres per column step)
  local c0, c1 = screen(o.px, o.pz), screen(o.px + rx * o.mpc, o.pz + rz * o.mpc)
  -- no cap: the walk's View and BoardSpacing size the board on screen
  cell = (c0 ~= nil and c1 ~= nil) and math.sqrt((c1[1] - c0[1]) ^ 2 + (c1[2] - c0[2]) ^ 2) or G.CELL_MAX / 2
  local n = 0
  for t, tile in ipairs(board.tiles) do
    local k = Shown(tile.page)
    if k ~= nil and n < N.TILE then
      local u = ((k - 1) * (page_w + G.GAP) + tile.col * step + 0.5 - width / 2) * o.mpc
      -- a row step on the ground longer by 1 / sin(pitch): on screen the plates keep the 2D board's proportions
      local rv = hex and (tile.row + (tile.col % 2) * 0.5 + 0.25) or (tile.row + 0.5)
      local v = (rv - board.rows / 2) * o.mpc / o.squash
      o.ground[t] = {o.px + rx * u - fx * v, o.pz + rz * u - fz * v}
      pos[t] = screen(o.ground[t][1], o.ground[t][2]) or {G.CX, 540}
      slot_of[t] = n
      n = n + 1
    end
  end
end

local function PlaceTiles()
  pos, slot_of = {}, {}
  if OVERLAY.on ~= nil then
    return OverlayLayout()
  end
  if board.layout == "hex" then
    return HexLayout()
  elseif board.layout == "map" then
    return MapLayout()
  end
  local ns = OnScreen()
  cell = math.min(G.BOARD_W / (ns * board.cols + (ns - 1) * G.GAP), G.GRID_H / board.rows, G.CELL_MAX)
  local n = 0
  for t, tile in ipairs(board.tiles) do
    local k = Shown(tile.page)
    if k ~= nil and n < N.TILE then
      pos[t] = {PageLeft(k) + (tile.col + 0.5) * cell, G.GRID_CY + (tile.row - (board.rows - 1) / 2) * cell}
      slot_of[t] = n
      n = n + 1
    end
  end
end

-- Places the tiles on screen, then gives each match tile on screen its match pool instance (tag, pill, orbs).
local function Layout()
  PlaceTiles()
  mslot_of = {}
  local m = 0
  for t, tile in ipairs(board.tiles) do
    if slot_of[t] ~= nil and tile.kind == "match" and m < N.MATCH then
      mslot_of[t] = m
      m = m + 1
    end
  end
end

-- Draws the background.
local function DrawBackground()
  local a = VRFW.screen_art.role(ART_SCREEN, "background")
  if board ~= nil and board.layout == "map" and board.image ~= "" then
    -- a map board brings its own picture ("#/<atlas>.g4tx:<sprite>")
    local atlas, sprite = string.match(board.image, "^(.-%.g4tx):(.+)$")
    if atlas ~= nil then
      a = {atlas = atlas, crc = CRC32(sprite)}
    end
  end
  local w, h = VRFW.screen_space.cover()
  if OVERLAY.on ~= nil then
    -- the overlay form: the walk map seen from above, live or its picture (1080 high, as wide as its own aspect, centred:
    -- a 16:9 screen cuts its sides, a 21:9 one shows it whole, a wider one draws it larger)
    local grow = math.max(1, w / G.PICTURE_W)
    a, w, h = OVERLAY.on.picture, G.PICTURE_W * grow, 1080 * grow
  end
  -- Kit.texture answers false while the atlas loads, so the and / or idiom (which turns false into nil) is not used.
  local tc = nil
  if a ~= nil then
    tc = Kit.texture(a.atlas)
  end
  local pic = OVERLAY.on ~= nil and OVERLAY.on.picture or nil
  if pic ~= nil and pic.state == nil and tc ~= false then
    -- The walk's picture is logged once per opening: set when its atlas came in, a warning when it never did.
    pic.state = tc and "set" or "missing"
    if tc then
      Log("board picture set for", board.key, ":", pic.atlas, "sprite crc", pic.crc)
    else
      Log.warn("board picture not set for", board.key, ": the atlas", pic.atlas, "did not load (not served by any image declaration?)")
    end
  end
  if tc then
    Kit.textured_quad(L_BACK, 0, tc, a.crc, G.CX, 540, w, h)
  else
    Kit.hide_off_screen(L_BACK, 0)
  end
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_RETAIL_BG, 0, OVERLAY.on == nil and (a == nil or not tc))
end

local function Emblem(tile)
  if tile.emblem == "" then
    return nil
  end
  local tc = Kit.texture(VRFW.atlases.EMBLEM_FOLDER .. tile.emblem .. "_s.g4tx")
  if not tc then
    return tc                     -- false: still loading; nil: never came in (the "?" icon)
  end
  return tc, CRC32(tile.emblem .. "_s01")
end

local function RankBadge(layer, idx, rdef, x, y, size)
  local tc = nil
  if rdef ~= nil and rdef.badge ~= "" and rdef.atlas ~= "" then
    tc = Kit.texture(rdef.atlas)
  end
  if tc then
    Kit.textured_quad(layer, idx, tc, CRC32(rdef.badge), x, y, size, size)
  else
    Kit.hide_off_screen(layer, idx)
  end
end

-- Returns a double chest's icon.
local function DChestIcon(t)
  local st = VRFW.chain.tile_state(board, t)
  if VRFW.chain.d_chest_empty(board, t) then
    return "icon_chest_locked"
  elseif st == "o" then
    return "icon_chest_open"
  elseif st == "h" or st == "a" then
    return VRFW.chain.d_chest_ready(board, t) and "icon_schest" or "icon_schest_locked"
  end
  return VRFW.chain.open(board, t) and "icon_chest" or "icon_chest_locked"
end

local function DrawTile(t)
  local tile, p, s = board.tiles[t], pos[t], slot_of[t]
  local x, y = p[1], p[2]
  local ts, ic, bd = cell * G.TILE, cell * G.ICON, cell * G.BADGE
  local open = VRFW.chain.open(board, t)
  local st = VRFW.chain.tile_state(board, t)
  local plate, icon
  if tile.kind == "start" then
    plate, icon = "tile_start", "icon_start"
  elseif tile.kind == "slot" then
    plate, icon = "tile_hidden", false   -- a placeholder (no team yet): always the "?" plate
  elseif tile.kind == "path" then
    plate, icon = st ~= "0" and "tile_done" or "tile_locked", false   -- a plain step: no rival, no icon
  elseif tile.kind == "blocked" then
    -- Uses the 3DS "prohibited" sign on the chests' lavender plate.
    plate = "tile_chest"
    icon = st ~= "0" and "icon_unblocked" or "icon_blocked"
  elseif tile.kind == "chest" or tile.kind == "schest" then
    -- A chest shows what it is from the start (IE3).
    local pre = tile.kind == "schest" and "icon_schest" or "icon_chest"
    plate = "tile_chest"
    icon = st == "o" and pre .. "_open" or (open and pre or pre .. "_locked")
  elseif tile.kind == "dchest" then
    -- Handles a double chest.
    plate = "tile_chest"
    icon = DChestIcon(t)
  elseif not open then
    plate, icon = "tile_hidden", false   -- a match not open yet: the "?" plate, no crest (IE3)
  else
    plate = st ~= "0" and "tile_done" or "tile_open"
  end
  Kit.art_quad(L_TILE, s, plate, x, y, ts, ts)
  Kit.colour(L_TILE, s, COLOUR.WHITE)   -- a hub's list tints its rows (the same pool)
  if icon == false then
    Kit.hide_off_screen(L_EMB, s)
  elseif icon == nil then
    local tc, sc = Emblem(tile)
    if tc == false then
      Kit.hide_off_screen(L_EMB, s)              -- still loading: Step draws it
    elseif tc == nil then
      Kit.art_quad(L_EMB, s, "icon_unknown", x, y, ic, ic)
    else
      Kit.textured_quad(L_EMB, s, tc, sc, x, y, ic, ic)
    end
  else
    local ics = (tile.kind == "chest" or tile.kind == "schest" or tile.kind == "dchest" or tile.kind == "blocked") and ts * G.CHEST or ic   -- chests / signs fill their plate
    Kit.art_quad(L_EMB, s, icon, x, y, ics, ics)
  end
  local ms = mslot_of[t]
  if ms ~= nil then
    local rid = VRFW.chain.rank_id(board, t)
    local rdef = rid ~= nil and VRFW.match_rank ~= nil and VRFW.match_rank.by_id(rid) or nil
    RankBadge(L_TAG, ms, rdef, x + ts * 0.33, y + ts * 0.33, bd)
  end
end

-- A plain shape of the screen kit, tinted (the overlay's pads and roads).
local function Plain(layer, idx, shape, rgb, x, y, w, h)
  local tc, sc = VRFW.screen_art.plain(shape)
  Kit.textured_quad(layer, idx, tc, sc, x, y, w, h)
  Kit.colour(layer, idx, rgb)
end

-- The board crest of a tile (`<emblem>_t01` of the VS route crest sheet), else its small crest in the same box.
local function BoardCrest(tile, s, x, y, size, box)
  local tc = tile.emblem ~= "" and Kit.texture(VRFW.atlases.VS_ROUTE_EMBLEMS) or nil
  if tc and Kit.textured_quad(L_EMB, s, tc, CRC32(tile.emblem .. "_t01"), x, y, size, size) ~= false then
    return
  end
  local etc, sc = Emblem(tile)
  if etc == false then
    Kit.hide_off_screen(L_EMB, s)              -- still loading: Step draws it
  elseif etc == nil then
    Kit.art_quad(L_EMB, s, "node_unknown", x, y, size, size)
  else
    Kit.textured_quad(L_EMB, s, etc, sc, x, y, box, box)   -- the crest box of a board crest (centred in its sprite)
  end
end

-- A tile of the overlay form drawn as a Chronicle board piece: its pad, its base, its crest or icon standing on it and,
-- under a match, the orb pill (the orbs lit once won, the rank hexagon of its best rank).
local function DrawNode(t)
  local L, tile, p, s = OVERLAY.on.look, board.tiles[t], pos[t], slot_of[t]
  local k = cell / L.board_cell
  local x, y = p[1], p[2]
  local st = VRFW.chain.tile_state(board, t)
  local open = VRFW.chain.open(board, t)
  Plain(NL.PSIDE, s, "circle", L.road_side, x, y + L.side_drop * k, L.pad_width * k, L.pad_height * k)
  Plain(NL.PTOP, s, "circle", L.road_top, x, y, L.pad_width * k, L.pad_height * k)
  Kit.art_quad(L_TILE, s, "node_base", x, y + L.base_dy * k, L.base_width * k, L.base_height * k)
  Kit.colour(L_TILE, s, COLOUR.WHITE)
  local icon = nil
  if tile.kind == "start" then
    icon = "node_start"
  elseif tile.kind == "path" then
    icon = false
  elseif tile.kind == "slot" then
    icon = "node_unknown"
  elseif tile.kind == "blocked" then
    icon = st ~= "0" and "node_unblocked" or "node_blocked"
  elseif tile.kind == "chest" or tile.kind == "schest" or tile.kind == "dchest" then
    icon = st == "o" and "node_chest_open" or (open and "node_chest" or "node_chest_locked")
  elseif not open then
    icon = "node_unknown"
  end
  local cy, cs = y + L.crest_dy * k, L.crest * k
  if icon == false then
    Kit.hide_off_screen(L_EMB, s)
  elseif icon == nil then
    BoardCrest(tile, s, x, cy, cs, L.crest_box * k)
  else
    Kit.art_quad(L_EMB, s, icon, x, cy, cs, cs)
  end
  local bd = L.badge
  -- a SingleRanked chain: one difficulty per tile, the ranked one, so the rank hexagon alone (no orb pill)
  local single = board.single_ranked
  local ms = mslot_of[t]          -- only a match tile has one (tag, pill, orbs)
  if ms == nil then
    return
  end
  if bd == nil or not open or single then
    Kit.hide_off_screen(NL.PILL, ms)
    for i = 0, math.min(L.orbs, N.ORB - ms * L.orbs) - 1 do
      Kit.hide_off_screen(NL.ORB, ms * L.orbs + i)
    end
  end
  if bd == nil or not open then
    Kit.hide_off_screen(L_TAG, ms)
    return
  end
  local py, left = y + L.pill_dy * k, -bd.pill_width / 2
  local rid = VRFW.chain.rank_id(board, t)
  local role = rid ~= nil and ("node_rank_" .. string.lower(rid)) or "node_rank_none"
  if single then
    Kit.art_quad(L_TAG, ms, role, x, py, bd.rank_size * k, bd.rank_size * k)
    return
  end
  Kit.art_quad(NL.PILL, ms, "node_pill", x, py, bd.pill_width * k, L.pill_height * k)
  local won = st ~= "0"
  for i = 0, L.orbs - 1 do
    local idx = ms * L.orbs + i
    if won and idx < N.ORB then
      local os = L.orb * bd.orb_scale * k
      Kit.art_quad(NL.ORB, idx, "node_orb_" .. (i + 1), x + (left + bd.first_socket + i * L.orb_spacing) * k, py, os, os)
    elseif idx < N.ORB then
      Kit.hide_off_screen(NL.ORB, idx)
    end
  end
  Kit.art_quad(L_TAG, ms, role, x + (left + bd.rank_centre) * k, py, bd.rank_size * k, bd.rank_size * k)
end

-- One road of the overlay form: its band (`rgb`) from (ax, ay) to (bx, by), `thick` px across, turned along it.
local function RoadBand(layer, i, rgb, ax, ay, bx, by, thick)
  local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
  Plain(layer, i, "square", rgb, (ax + bx) / 2, (ay + by) / 2, len, thick)
  funcLuaMenuCommand(C.ROTATE, layer, 0, 0, math.atan2(-(by - ay), bx - ax), i)
end

-- The links of the overlay form as the Chronicle board's roads: a band of the board's road width laid on the ground
-- between the two tiles (its screen width the projection of that ground width across the road), its side band pushed
-- down under it; the pads and the bases cover its ends.
local function DrawRoads()
  local o = OVERLAY.on
  local L = o.look
  local k = cell / L.board_cell
  local half = L.road_width * o.mpc / L.board_cell / 2   -- half the road's width on the ground (m)
  local i, ai = 0, N.ARROW0
  page_arrows = {}
  for a, tile in ipairs(board.tiles) do
    for _, b in ipairs(tile.links) do
      local ga, gb = o.ground[a], o.ground[b]
      if a < b and (pos[a] == nil) ~= (pos[b] == nil) and ai < N.UI then
        -- a link to a page not on screen: the page arrow beside the tile on screen, toward that page
        local u, v = a, b
        if pos[u] == nil then
          u, v = b, a
        end
        local right = board.tiles[v].page > board.tiles[u].page
        local x = pos[u][1] + (right and 1 or -1) * cell * 0.75
        Kit.art_quad(L_UI, ai, right and "arrow_r" or "arrow_l", x, pos[u][2], G.ARROW, G.ARROW)
        page_arrows[#page_arrows + 1] = {x, pos[u][2], v}
        ai = ai + 1
      end
      if a < b and pos[a] ~= nil and pos[b] ~= nil and ga ~= nil and gb ~= nil and i < N.ROAD then
        local ax, ay, bx, by = pos[a][1], pos[a][2], pos[b][1], pos[b][2]
        local dx, dz = gb[1] - ga[1], gb[2] - ga[2]
        local gl = math.max(math.sqrt(dx * dx + dz * dz), 0.001)
        local nx, nz = -dz / gl * half, dx / gl * half
        local mx, mz = (ga[1] + gb[1]) / 2, (ga[2] + gb[2]) / 2
        local p1, p2 = o.screen(mx + nx, mz + nz), o.screen(mx - nx, mz - nz)
        local sl = math.max(math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2), 0.001)
        local thick = L.road_width * k
        if p1 ~= nil and p2 ~= nil then
          thick = math.abs((p1[1] - p2[1]) * (ay - by) / sl + (p1[2] - p2[2]) * (bx - ax) / sl)
        end
        RoadBand(NL.RSIDE, i, L.road_side, ax, ay + L.side_drop * k, bx, by + L.side_drop * k, thick)
        RoadBand(NL.RTOP, i, L.road_top, ax, ay, bx, by, thick)
        i = i + 1
      end
    end
  end
  for j = i, N.ROAD - 1 do
    Kit.hide_off_screen(NL.RSIDE, j)
    Kit.hide_off_screen(NL.RTOP, j)
  end
  for j = 0, N.LINE - 1 do
    Kit.hide_off_screen(L_LINE, j)
  end
  for j = ai, N.UI - 1 do
    Kit.hide_off_screen(L_UI, j)
  end
end

local function LinkColour(a, b)
  if VRFW.chain.done(board, a) and VRFW.chain.done(board, b) then
    return COLOUR.DONE
  elseif VRFW.chain.open(board, a) and VRFW.chain.open(board, b) then
    return COLOUR.OPEN
  end
  return COLOUR.LOCKED
end

local function Bar(li, x1, x2, y1, y2, c)
  if li >= N.LINE then
    return li
  end
  funcLuaMenuCommand(C.ROTATE, L_LINE, 0, 0, 0, li)
  if math.abs(y1 - y2) < 1 then
    Kit.art_quad(L_LINE, li, "line", (x1 + x2) / 2, y1, math.abs(x2 - x1), G.LINE)
  else
    Kit.art_quad(L_LINE, li, "line", x1, (y1 + y2) / 2, G.LINE, math.abs(y2 - y1))
  end
  Kit.colour(L_LINE, li, c)
  return li + 1
end

-- Draws a link between two points.
local function Link(li, ax, ay, bx, by, c)
  if math.abs(ax - bx) >= 1 and math.abs(ay - by) >= 1 then
    if li >= N.LINE then
      return li
    end
    local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
    Kit.art_quad(L_LINE, li, "line", (ax + bx) / 2, (ay + by) / 2, len, G.LINE)
    -- Rotates by the layer's local z rotation (radians, y up as the layer positions).
    funcLuaMenuCommand(C.ROTATE, L_LINE, 0, 0, math.atan2(-(by - ay), bx - ax), li)
    Kit.colour(L_LINE, li, c)
    return li + 1
  end
  return Bar(li, ax, bx, ay, by, c)
end

local function DrawLinks()
  local li, ai = 0, N.ARROW0
  page_arrows = {}
  -- a map board whose roads are painted in its picture draws no bars
  local tiles = (board.layout == "map" and not board.lines) and {} or board.tiles
  for a, tile in ipairs(tiles) do
    for _, b in ipairs(tile.links) do
      if a < b and (pos[a] ~= nil or pos[b] ~= nil) then
        local c = LinkColour(a, b)
        if pos[a] ~= nil and pos[b] ~= nil then
          li = Link(li, pos[a][1], pos[a][2], pos[b][1], pos[b][2], c)
        else
          -- Routes the link towards a page that is not on screen (3 or more pages).
          local u, v = a, b
          if pos[u] == nil then
            u, v = b, a
          end
          local right = board.tiles[v].page > board.tiles[u].page
          local k = Shown(board.tiles[u].page)
          local edge = board.layout == "hex" and HexEdge(right) or PageLeft(k) + (right and board.cols * cell or 0)
          li = Bar(li, pos[u][1], edge, pos[u][2], pos[u][2], c)
          if ai < N.UI then
            Kit.art_quad(L_UI, ai, right and "arrow_r" or "arrow_l", edge + (right and 30 or -30), pos[u][2], G.ARROW, G.ARROW)
            page_arrows[#page_arrows + 1] = {edge + (right and 30 or -30), pos[u][2], v}
            ai = ai + 1
          end
        end
      end
    end
  end
  for i = li, N.LINE - 1 do
    Kit.hide_off_screen(L_LINE, i)
  end
  for i = ai, N.UI - 1 do
    Kit.hide_off_screen(L_UI, i)
  end
end

local function DrawPanels()
  -- no panels and no page titles (the board sits on the IE3 background, nothing above it)
  for k = 1, N.BG do
    Kit.hide_off_screen(L_BG, k - 1)
    Kit.hide_off_screen(L_UI, k)
  end
  if not help_open then
    for i = 0, N.TITLE - 1 do
      Kit.hide_off_screen(L_TITLE, i)
    end
  end
end

local HELP = {CX = 960, CY = 600, W = 860, LINE = 88, PAD = 20, BADGE = 64, BADGE_X = 56, TEXT_X = 642, SEP = 2,
              SEP_COLOUR = {0.192, 0.224, 0.451}}

local function DrawHelp()
  if not help_open then
    Kit.hide_off_screen(L_HELP, 0)
    for i = ICON_BADGE0, ICON_HELP_END - 1 do
      Kit.hide_off_screen(L_ICON, i)
    end
    for i = 0, N.TITLE - 1 do
      Kit.hide_off_screen(L_TITLE, i)
    end
    return
  end
  local list = VRFW.match_rank ~= nil and VRFW.match_rank.list_in(VRFW.match_rank.CHAIN) or {}
  local n = math.min(#list, N.TITLE, ICON_SEP0 - ICON_BADGE0)
  local left = HELP.CX - HELP.W / 2
  Kit.art_quad(L_HELP, 0, "help_panel", HELP.CX, HELP.CY, HELP.W, n * HELP.LINE + 2 * HELP.PAD)
  for i = 1, n do
    local r = list[i]
    local y = HELP.CY + (i - (n + 1) / 2) * HELP.LINE
    RankBadge(L_ICON, ICON_BADGE0 + i - 1, r, left + HELP.BADGE_X, y, HELP.BADGE)
    local si = ICON_SEP0 + i - 2   -- the separator above every row but the first
    if i > 1 and si < ICON_HELP_END then
      Kit.art_quad(L_ICON, si, "line", HELP.CX, y - HELP.LINE / 2, HELP.W - 32, HELP.SEP)
      Kit.colour(L_ICON, si, HELP.SEP_COLOUR)
    end
    Kit.show(L_TITLE, i - 1)
    funcLuaMenuCommand(C.TEXT, L_TITLE, TEXT_ON, r.text ~= "" and Kit.text(CRC32(r.text)) or VRFW.match_rank.label(r.id), i - 1)
    funcLuaMenuCommand(C.TEXT_VISIBLE, L_TITLE, TEXT_ON, true, i - 1)
    Kit.place(L_TITLE, i - 1, HELP.TEXT_X - TEXT_DX, y)
  end
  for i = ICON_BADGE0 + n, ICON_SEP0 - 1 do
    Kit.hide_off_screen(L_ICON, i)
  end
  for i = ICON_SEP0 + math.max(0, n - 1), ICON_HELP_END - 1 do
    Kit.hide_off_screen(L_ICON, i)
  end
  for i = n, N.TITLE - 1 do
    Kit.hide_off_screen(L_TITLE, i)
  end
end

local function SetHelp(on)
  help_open = on
  DrawHelp()
  Log(on and "help" or "help closed")
end

local function DrawCursor()
  local p = pos[focus]
  if Ptr.by_stick and mode == "board" then
    p = {Ptr.x, Ptr.y}                 -- the right stick drives the ring as a free pointer
  end
  if p == nil then
    Kit.hide_off_screen(L_UI, 0)
    return
  end
  local look = OVERLAY.on ~= nil and OVERLAY.on.look or nil
  if look ~= nil then
    local k = cell / look.board_cell
    Kit.art_quad(L_UI, 0, "node_ring", p[1], p[2], look.ring_width * k, look.ring_height * k)
    return
  end
  local r = cell * G.TILE * G.RING * 1.08
  Kit.art_quad(L_UI, 0, "ring", p[1], p[2], r, r)
end

-- Keeps the retail guide line (bottom left) hidden.
local function HideGuideLine()
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_GUIDE_LINE, 0, false)
end

-- Draws one line of the team card.
local function CardLine(i, s, x, y, scale)
  if s == nil or s == "" then
    Kit.hide_off_screen(L_CARDTXT, i)
    return
  end
  Kit.show(L_CARDTXT, i)
  Kit.scale(L_CARDTXT, i, scale, scale)
  funcLuaMenuCommand(C.TEXT, L_CARDTXT, TEXT_ON, s, i)
  funcLuaMenuCommand(C.TEXT_VISIBLE, L_CARDTXT, TEXT_ON, true, i)
  Kit.place(L_CARDTXT, i, x - TEXT_DX * scale, y)
end

-- the shown name of match rank Id `id`
local function RankLabel(id)
  return VRFW.match_rank ~= nil and VRFW.match_rank.label(id) or tostring(id)
end

local function ReqText(tile)
  local parts = {}
  for _, r in ipairs(tile.requires or {}) do
    local row = T.REQ[r.kind]
    if row ~= nil then
      if r.kind == "team_level" then
        parts[#parts + 1] = Kit.format(row, tonumber(r.value) or 0, VRFW.chain.req_have(r, board))
      elseif r.kind == "previous_rank" then
        parts[#parts + 1] = Kit.format(row, RankLabel(r.value), VRFW.chain.req_have(r, board), VRFW.chain.req_need(r))
      elseif r.kind == "item" then
        -- a pass: a mod's new item has no build-time name, the game names it
        local nm = r.name ~= "" and r.name or VRFW.chain.reward_name({kind = "item", id = tonumber(r.value) or 0})
        parts[#parts + 1] = Kit.format(row, nm or tostring(r.value))
      else
        parts[#parts + 1] = Kit.format(row, r.name ~= "" and r.name or tostring(r.value))
      end
    end
  end
  return table.concat(parts, "  ·  ")
end

local function RewardName(r)
  local what = r.name
  if (r.text or 0) ~= 0 and Kit.text(r.text) ~= "" then
    what = Kit.text(r.text)                 -- the declared label (`Text`: a menu_text row)
  elseif r.kind == "emblem" then
    what = Kit.text(T.PRIZE_EMBLEM)
  elseif r.kind == "kit" then
    what = Kit.text(T.PRIZE_KIT)
  elseif what == nil or what == "" then
    what = Kit.text(T.PRIZE_ITEM)
  end
  if r.had then
    what = Kit.format(T.REWARD_HAD, what)
  elseif r.paid then
    what = Kit.format(T.REWARD_GOT, what)
  end
  return what
end

-- match tile t's rank rewards in rank order (the lower rank first), at most N.REWARD
local function SortedRewards(t)
  local list = {}
  for k, r in ipairs(VRFW.chain.rank_rewards ~= nil and VRFW.chain.rank_rewards(board, t) or {}) do
    list[#list + 1] = {r = r, k = k, order = VRFW.match_rank ~= nil and VRFW.match_rank.order(r.rank) or 0}
  end
  table.sort(list, function(a, b)
    if a.order ~= b.order then
      return a.order < b.order
    end
    return a.k < b.k
  end)
  local out = {}
  for i = 1, math.min(#list, N.REWARD) do
    out[i] = list[i].r
  end
  return out
end

-- Collects the items a match drops (the game's drop tables after the build).
local drops_of = {}
local function MatchDrops(tile)
  local game, difficulty = tonumber(tile.game) or 0, tonumber(tile.difficulty) or 0
  local key = game .. ":" .. difficulty
  if drops_of[key] ~= nil then
    return drops_of[key]
  end
  local out, seen = {}, {}
  local function add(id)
    if type(id) == "number" and id ~= 0 and not seen[id] and #out < N.DROP then
      seen[id] = true
      out[#out + 1] = id
    end
  end
  if game ~= 0 then
    local r = table.pack(pcall(funcLuaCommand, C.DROP_PREVIEW, game, N.DROP, difficulty))
    if r[1] then
      for k = 2, r.n do
        add(r[k])
      end
    end
    if #out < N.DROP then
      local q = table.pack(pcall(funcLuaCommand, C.DROP_LIST_OF, game, difficulty, 0, 4 * N.DROP))
      if q[1] then
        for k = 3, q.n, 2 do      -- total, then item, percent per row
          add(q[k])
        end
      end
    end
  end
  drops_of[key] = out
  Log("drops of game", game, "difficulty", difficulty, #out)
  return out
end

-- An item's own name (CMND_GET_ITEM_PARAM field 0), read once per item; its id in hex when the game has none.
local item_names = {}
local function ItemName(id)
  if item_names[id] == nil then
    local ok, name = pcall(funcLuaCommand, C.ITEM_PARAM, id, 0)
    item_names[id] = ok and type(name) == "string" and name ~= "" and name or VRFW.ids.hex_text(id)
  end
  return item_names[id]
end

-- Returns a box line's width at text scale 1.
local function LineWidth(i, s)
  Kit.scale(L_CARDTXT, i, 1, 1)
  local w = VRFW.text_fold.measure(L_CARDTXT, i, TEXT_ON, s)
  if w ~= nil then
    return w
  end
  local chars = string.gsub(s, "[\128-\191]", "")
  return #chars * BOX.GLYPH_W
end

-- an item's own game icon on a transparent quad (the "?" icon when the game has none); the first request of this screen
-- is logged with its arguments and answer, to compare with the level-up dialog's (general_window/140_pick_overlay.lua)
-- The screen kit's item_icon asks it once per quad and item, after the quad's instance has loaded; then it is tinted.
local ItemIcon
do
local said = false
ItemIcon = function(idx, item, x, y, size, tint)
  Kit.item_icon(L_ICON, idx, item, x, y, size, size)
  if not said and Log ~= nil then
    said = true
    local hex = VRFW.ids.hex_text
    Log("item icon:", string.format("item %s on layer %s instance %d through the screen kit's item_icon",
      hex(item), hex(L_ICON), idx))
  end
  Kit.colour(L_ICON, idx, tint)
end
end

local function HideRewardsBox()
  Kit.hide_off_screen(L_CARD, 1)
  for i = ICON_REWARD0, N.ICON - 1 do
    Kit.hide_off_screen(L_ICON, i)
  end
  for i = TXT_REWARD0, N.CARDTXT - 1 do
    Kit.hide_off_screen(L_CARDTXT, i)
  end
end

-- Draws match tile t's rewards box centred on cx.
local function DrawRewardsBox(t, cx)
  local tile = board.tiles[t]
  local tile_drops = VRFW.chain.tile_drops ~= nil and VRFW.chain.tile_drops(board, t) or {}
  local rewards, drops = SortedRewards(t), tile_drops
  if #tile_drops == 0 then
    drops = {}
    for j, id in ipairs(MatchDrops(tile)) do
      drops[j] = {id = id}
    end
  end
  if #rewards == 0 and #drops == 0 then
    HideRewardsBox()
    return
  end
  Kit.art_quad(L_CARD, 1, "card", cx, CARD.CY, BOX.W, CARD.H)
  local left, top, row_w = cx - BOX.W / 2 + BOX.PAD, CARD.CY - CARD.H / 2, BOX.W - 2 * BOX.PAD
  local n = #rewards
  local names, widths, total = {}, {}, 0
  for i = 1, n do
    names[i] = RewardName(rewards[i])
    widths[i] = LineWidth(TXT_REWARD0 + i - 1, names[i]) * BOX.NAME_S
    total = total + widths[i]
  end
  local room = row_w - n * BOX.NAME_DX - math.max(0, n - 1) * BOX.GAP
  local k = (total > room and total > 0) and room / total or 1
  local x, y = left, top + BOX.ROW_Y
  for i = 1, N.REWARD do
    local r = rewards[i]
    local badge, icon = ICON_REWARD0 + 2 * (i - 1), ICON_REWARD0 + 2 * (i - 1) + 1
    if r == nil then
      Kit.hide_off_screen(L_ICON, badge)
      Kit.hide_off_screen(L_ICON, icon)
      CardLine(TXT_REWARD0 + i - 1, nil)
    else
      if k == 1 then
        local rest = (n - i) * BOX.GAP
        for j = i, n do
          rest = rest + BOX.NAME_DX + widths[j]
        end
        x = math.max(x, math.min(left + (i - 1) * row_w / n, left + row_w - rest))
      end
      local tint = r.paid and BOX.PAID_TINT or COLOUR.WHITE
      local rdef = VRFW.match_rank ~= nil and VRFW.match_rank.by_id(r.rank) or nil
      RankBadge(L_ICON, badge, rdef, x + BOX.BADGE / 2, y, BOX.BADGE)
      Kit.colour(L_ICON, badge, tint)
      ItemIcon(icon, r.id, x + BOX.ICON_DX + BOX.ICON / 2, y, BOX.ICON, tint)
      CardLine(TXT_REWARD0 + i - 1, names[i], x + BOX.NAME_DX, y, BOX.NAME_S * k)
      x = x + BOX.NAME_DX + widths[i] * k + BOX.GAP
    end
  end
  -- the line between the two parts, only when both have something
  if n > 0 and #drops > 0 then
    Kit.art_quad(L_ICON, ICON_RULE, "line", cx, top + BOX.RULE_Y, row_w, BOX.RULE)
    Kit.colour(L_ICON, ICON_RULE, BOX.RULE_COLOUR)
  else
    Kit.hide_off_screen(L_ICON, ICON_RULE)
  end
  -- Draws the drops: the tile's chance drops in 2 rows of 3 (hidden until the tile is won), else the game's in 2 x 2.
  local own = #tile_drops > 0
  local columns = own and N.DROP_COLUMNS or 2
  for j = 1, N.TILE_DROP do
    local icon, tick, line = ICON_DROP0 + j - 1, ICON_TICK0 + j - 1, TXT_DROP0 + j - 1
    local d = drops[j]
    Kit.hide_off_screen(L_ICON, tick)
    if d == nil then
      Kit.hide_off_screen(L_ICON, icon)
      CardLine(line, nil)
    else
      local column_w = row_w / columns
      local dx = left + ((j - 1) % columns) * column_w
      local dy = top + BOX.DROP_Y + math.floor((j - 1) / columns) * BOX.DROP_PITCH
      local ix = dx + BOX.DROP_ICON / 2
      if own and d.revealed then
        Kit.item_icon(L_ICON, icon, d.id, ix, dy, BOX.DROP_ICON, BOX.DROP_ICON)
        if d.owned then
          Kit.art_quad(L_ICON, tick, "drop_tick", ix + BOX.TICK_DX, dy + BOX.TICK_DY, BOX.TICK, BOX.TICK)
        end
        local text = Kit.format(T.DROP_CHANCE, ItemName(d.id), d.chance)
        local room = column_w - BOX.DROP_NAME_DX - BOX.GAP / 2
        local w = LineWidth(line, text) * BOX.NAME_S
        CardLine(line, text, dx + BOX.DROP_NAME_DX, dy, w > room and BOX.NAME_S * room / w or BOX.NAME_S)
      else
        Kit.art_quad(L_ICON, icon, "icon_unknown", ix, dy, BOX.DROP_ICON, BOX.DROP_ICON)
        CardLine(line, Kit.text(T.DROP_UNKNOWN), dx + BOX.DROP_NAME_DX, dy, BOX.NAME_S)
      end
    end
  end
end

-- Draws the focused tile's card above the board.
local function DrawCard()
  local tile = board and board.tiles[focus]
  if tile == nil then
    Kit.hide_off_screen(L_CARD, 0)
    Kit.hide_off_screen(L_ICON, ICON_CREST)
    for i = 0, N.CARDTXT - 1 do
      Kit.hide_off_screen(L_CARDTXT, i)
    end
    HideRewardsBox()
    return
  end
  local cx = CARD.BOARD_CX
  Kit.art_quad(L_CARD, 0, "card", cx, CARD.CY, CARD.W, CARD.H)
  local open = VRFW.chain.open(board, focus)
  local st = VRFW.chain.tile_state(board, focus)
  local lines, icon = {}, "icon_unknown"
  if tile.kind == "match" and open then
    lines = {tile.rival, Kit.format(T.CARD_LEVEL, VRFW.chain.rival_level(board, focus))}
    local r = VRFW.chain.rank_id(board, focus)
    if r ~= nil then
      lines[2] = lines[2] .. "  ·  " .. Kit.format(T.RANK, VRFW.match_rank.label(r))
    end
    -- Adds the tile's match challenge ([[VRFW.MatchChallenge]]).
    local mc = VRFW.match_challenge and VRFW.match_challenge.title_of(tile.game, tile.difficulty, VRFW.chain.done(board, focus))
    lines[2] = lines[2] .. "  |  " .. (mc ~= nil and Kit.format(T.CARD_REQ, mc) or Kit.text(T.CARD_REQ_NONE))
    -- the save's wins of this tile on this board alone (at least 1 once the tile is won)
    lines[3] = Kit.format(T.CARD_WINS, VRFW.chain.wins_against(board, focus))
    icon = nil
  elseif tile.kind == "match" then
    lines = {Kit.text(T.CARD_UNKNOWN), Kit.format(T.CARD_LEVEL, VRFW.chain.rival_level(board, focus)), Kit.text(T.LOCKED)}
  elseif tile.kind == "slot" then
    lines = {Kit.text(T.SLOT)}
  elseif tile.kind == "path" then
    lines = {Kit.text(T.CARD_PATH), Kit.text(st ~= "0" and T.PATH_OPEN or T.PATH_RULE)}
    icon = "icon_unblocked"
  elseif tile.kind == "blocked" then
    -- what opens it, and a second line only once that is met
    lines = {Kit.text(T.CARD_BLOCKED), ReqText(tile)}
    if st ~= "0" then
      lines[3] = Kit.text(T.BLOCKED_OPEN)
    elseif VRFW.chain.unblocked(board, focus) then
      lines[3] = Kit.text(T.LOCKED)                    -- it opens once a tile joined to it is won
    end
    icon = st ~= "0" and "icon_unblocked" or "icon_blocked"
  elseif tile.kind == "schest" then
    lines = {Kit.text(T.CARD_SCHEST), st == "o" and Kit.text(T.CHEST_OPEN) or Kit.text(T.CARD_SCHEST_RULE)}
    icon = st == "o" and "icon_schest_open" or (open and "icon_schest" or "icon_schest_locked")
  elseif tile.kind == "dchest" then
    local status
    if VRFW.chain.d_chest_empty(board, focus) then
      status = Kit.text(T.DCHEST_EMPTY)
    elseif st == "o" then
      status = Kit.text(T.CHEST_OPEN)
    elseif VRFW.chain.d_chest_ready(board, focus) then
      status = Kit.text(T.CARD_CHEST)
    elseif st == "h" or st == "a" then
      status = Kit.text(VRFW.chain.d_chest_waits(board, focus) == "a" and T.DCHEST_HALF_A or T.DCHEST_HALF)
    elseif open then
      -- Handles a chest with no base reward.
      status = Kit.text(VRFW.chain.d_chest_waits(board, focus) == "a" and T.CARD_ACHEST_RULE or T.CARD_SCHEST_RULE)
    else
      status = Kit.text(T.LOCKED)
    end
    lines = {Kit.text(T.CARD_DCHEST), status}
    if not VRFW.chain.d_chest_empty(board, focus) and st ~= "o" then
      lines[3] = Kit.text((tile.areward or "") ~= "" and T.DCHEST_RULE_A or T.DCHEST_RULE)
    end
    icon = DChestIcon(focus)
  elseif tile.kind == "chest" then
    lines = {Kit.text(T.CHEST), st == "o" and Kit.text(T.CHEST_OPEN) or Kit.text(open and T.CARD_CHEST or T.LOCKED)}
    icon = st == "o" and "icon_chest_open" or (open and "icon_chest" or "icon_chest_locked")
  else
    lines = {Kit.text(T.START)}
    local avg = VRFW.chain.average(board)
    if avg ~= nil then
      lines[2] = Kit.format(T.CHAIN_RANK, VRFW.match_rank.label(avg))
    end
    icon = "icon_start"
  end
  -- Keeps the first line in the plate's lighter upper band.
  local ys = {CARD.NAME_Y, CARD.LINE1_Y, CARD.LINE2_Y}
  if #lines == 2 then
    ys = {CARD.NAME_Y, (CARD.LINE1_Y + CARD.LINE2_Y) / 2}
  end
  local x = cx - CARD.W / 2 + CARD.TEXT_DX
  for i = 0, TXT_REWARD0 - 1 do
    CardLine(i, lines[i + 1], x, ys[i + 1] or CARD.CY, i == 0 and CARD.NAME_S or CARD.LINE_S)
  end
  -- Handles an open match tile.
  if tile.kind == "match" and open then
    DrawRewardsBox(focus, BOX.CX)
  else
    HideRewardsBox()
  end
  local ix = cx + CARD.W / 2 - CARD.CREST_DX
  if icon == nil then
    local tc, sc = Emblem(tile)
    if tc == false then
      Kit.hide_off_screen(L_ICON, ICON_CREST)     -- still loading: Step redraws
    elseif tc == nil then
      Kit.art_quad(L_ICON, ICON_CREST, "icon_unknown", ix, CARD.CY, CARD.CREST, CARD.CREST)
    else
      Kit.textured_quad(L_ICON, ICON_CREST, tc, sc, ix, CARD.CY, CARD.CREST, CARD.CREST)
    end
  else
    Kit.art_quad(L_ICON, ICON_CREST, icon, ix, CARD.CY, CARD.CREST, CARD.CREST)
  end
end

local function UpdateTitle()
  local title = board and board.title or ""
  if mode == "list" then
    title = Kit.text(T.HUB_TITLE)
  end
  funcLuaMenuCommand(C.TEXT, L_HEADER, @crc:_text_sub_title02@, title, 0)
end

local function UpdateButtonGuide()
  if mode == "list" then
    funcLuaMenuCommand(C.GUIDE_SET, MENU, L_BTN_GUIDE, {G_ACCEPT}, {I_ENTER}, {18}, {}, {})
    funcLuaMenuCommand(C.GUIDE_CMD, MENU, L_BTN_GUIDE, {K_ENTER})
  else
    funcLuaMenuCommand(C.GUIDE_SET, MENU, L_BTN_GUIDE, {T.HELP_BTN, G_ACCEPT}, {VRFW.menu_keys.GLYPH_FUNC2, I_ENTER}, {0, 18}, {}, {})
    funcLuaMenuCommand(C.GUIDE_CMD, MENU, L_BTN_GUIDE, {K_FUNC2, K_ENTER})
  end
  funcLuaMenuCommand(C.GUIDE_OPT, MENU, L_BTN_GUIDE, false)
end

local LIST = {CX = 960, TOP = 380, ROW = 86, W = 1040, H = 74, ROWS = 7, CREST = 62, CREST_DX = 52, TEXT_DX = 104,
              BADGE = 48, BADGE_DX = 52}
local LIST_TINT = {FOCUS = {1, 1, 1}, DONE = {0.62, 0.85, 0.66}, PLAIN = {0.72, 0.74, 0.82}}   -- the focused row the brightest

local function ListRows()
  return math.min(LIST.ROWS, N.TITLE, N.TILE, N.MATCH)   -- a row: plate and crest (tile pools), rank badge (tag)
end

-- Returns the crest of a chain in the list.
local function ChainCrestTile(b)
  for t = #b.tiles, 1, -1 do
    if b.tiles[t].kind == "match" then
      return b.tiles[t]
    end
  end
  return nil
end

local function DrawCrest(layer, idx, tile, x, y, size)
  local tc, sc = nil, nil
  if tile ~= nil then
    tc, sc = Emblem(tile)
  end
  if tc == false then
    Kit.hide_off_screen(layer, idx)                -- still loading: Step redraws
  elseif tc == nil then
    Kit.art_quad(layer, idx, "icon_unknown", x, y, size, size)
  else
    Kit.textured_quad(layer, idx, tc, sc, x, y, size, size)
  end
end

local function DrawHubCard()
  local b = HUB[hfocus]
  Kit.art_quad(L_CARD, 0, "card", CARD.CX, CARD.CY, CARD.W, CARD.H)
  local line2 = Kit.format(T.HUB_MATCHES, VRFW.chain.won(b), b.matches)
  local avg = VRFW.chain.average(b)
  if avg ~= nil then
    line2 = Kit.format(T.CHAIN_RANK, VRFW.match_rank.label(avg))
  end
  local lines = {b.title, line2, Kit.text(T.HUB_OPEN)}
  local ys = {CARD.NAME_Y, CARD.LINE1_Y, CARD.LINE2_Y}
  for i = 0, TXT_REWARD0 - 1 do
    CardLine(i, lines[i + 1], CARD.CX - CARD.W / 2 + CARD.TEXT_DX, ys[i + 1], i == 0 and CARD.NAME_S or CARD.LINE_S)
  end
  HideRewardsBox()
  DrawCrest(L_ICON, ICON_CREST, ChainCrestTile(b), CARD.CX + CARD.W / 2 - CARD.CREST_DX, CARD.CY, CARD.CREST)
end

local function DeclareZones()
  Ptr.begin()
  if mode == "list" then
    for i, p in pairs(pos) do
      Ptr.box(p[1], p[2], LIST.W / 2, LIST.ROW / 2, i)
    end
  elseif board ~= nil then
    local hw, hh = cell / 2, cell / 2
    if board.layout == "hex" then
      hw = cell * G.HEX_DX / 2
    elseif board.layout == "map" then
      hw, hh = board.node_size / 2, board.node_size / 2   -- free points: the plate itself (tiles may sit closer than a cell)
    end
    for t, p in pairs(pos) do
      if OVERLAY.on ~= nil then
        -- the pieces stand on a board seen in perspective: the pointer takes the nearest piece, not a square round it
        Ptr.point(p[1], p[2], cell * G.POINT_REACH, t)
      else
        Ptr.box(p[1], p[2], hw, hh, t)
      end
    end
    for _, a in ipairs(page_arrows) do
      Ptr.box(a[1], a[2], G.ARROW / 2, G.ARROW / 2, {arrow = a[3]})
    end
  end
  Ptr.forget()
end

local function DrawList()
  Kit.begin()
  pos, slot_of, mslot_of = {}, {}, {}
  DrawBackground()
  for s = 0, N.TILE - 1 do
    Kit.hide_off_screen(L_TILE, s)
    Kit.hide_off_screen(L_EMB, s)
  end
  for s = 0, N.MATCH - 1 do
    Kit.hide_off_screen(L_TAG, s)
  end
  for i = 0, N.LINE - 1 do
    Kit.hide_off_screen(L_LINE, i)
  end
  for i = 0, N.UI - 1 do
    Kit.hide_off_screen(L_UI, i)
  end
  for i = 0, N.BG - 1 do
    Kit.hide_off_screen(L_BG, i)
  end
  Kit.hide_off_screen(L_HELP, 0)
  for i = ICON_BADGE0, N.ICON - 1 do
    Kit.hide_off_screen(L_ICON, i)
  end
  local left = LIST.CX - LIST.W / 2
  local rows = ListRows()
  for k = 0, rows - 1 do
    local i = htop + k
    local b = HUB[i]
    if b == nil then
      Kit.hide_off_screen(L_TITLE, k)
    else
      local y = LIST.TOP + k * LIST.ROW
      Kit.art_quad(L_TILE, k, "card", LIST.CX, y, LIST.W, LIST.H)
      Kit.colour(L_TILE, k, i == hfocus and LIST_TINT.FOCUS or (VRFW.chain.complete(b) and LIST_TINT.DONE or LIST_TINT.PLAIN))
      DrawCrest(L_EMB, k, ChainCrestTile(b), left + LIST.CREST_DX, y, LIST.CREST)
      Kit.show(L_TITLE, k)
      Kit.scale(L_TITLE, k, 1, 1)
      funcLuaMenuCommand(C.TEXT, L_TITLE, TEXT_ON, b.title .. "   " .. VRFW.chain.won(b) .. " / " .. b.matches, k)
      funcLuaMenuCommand(C.TEXT_VISIBLE, L_TITLE, TEXT_ON, true, k)
      Kit.place(L_TITLE, k, left + LIST.TEXT_DX - TEXT_DX, y)
      local avg = VRFW.chain.average(b)
      local rdef = avg ~= nil and VRFW.match_rank ~= nil and VRFW.match_rank.by_id(avg) or nil
      RankBadge(L_TAG, k, rdef, left + LIST.W - LIST.BADGE_DX, y, LIST.BADGE)
      pos[i] = {LIST.CX, y}
    end
  end
  for k = rows, N.TITLE - 1 do
    Kit.hide_off_screen(L_TITLE, k)
  end
  -- Draws the arrows for more chains above or below.
  local ai = N.ARROW0
  if htop > 1 then
    Kit.art_quad(L_UI, ai, "arrow_r", LIST.CX, LIST.TOP - LIST.ROW * 0.62, G.ARROW, G.ARROW)
    funcLuaMenuCommand(C.ROTATE, L_UI, 0, 0, math.pi / 2, ai)
    ai = ai + 1
  end
  if htop + rows - 1 < #HUB then
    Kit.art_quad(L_UI, ai, "arrow_r", LIST.CX, LIST.TOP + (rows - 0.38) * LIST.ROW, G.ARROW, G.ARROW)
    funcLuaMenuCommand(C.ROTATE, L_UI, 0, 0, -math.pi / 2, ai)
  end
  HideGuideLine()
  DrawHubCard()
  DeclareZones()
end

local function SetHubFocus(i, sound)
  if HUB == nil or i == nil or i < 1 or i > #HUB or i == hfocus then
    return
  end
  hfocus = i
  local rows = ListRows()
  if hfocus < htop then
    htop = hfocus
  elseif hfocus > htop + rows - 1 then
    htop = hfocus - rows + 1
  end
  if sound then
    funcLuaCommand(C.SE, SE_OK)
  end
  DrawList()
end

local function FirstFocus()
  for _, t in ipairs(VRFW.chain.sync(board)) do
    Log("unblocked", board.key, board.tiles[t].id)
  end
  focus = board.start
  for t, tile in ipairs(board.tiles) do
    if tile.kind == "match" and VRFW.chain.open(board, t) and not VRFW.chain.done(board, t) then
      focus = t
      break
    end
  end
  view = math.max(0, math.min(board.tiles[focus].page, Pages() - OnScreen()))
end

local DrawAll   -- defined below (ShowBoard / ShowList call it)

-- The right stick as a free pointer on a board ([pointer] of VRFW's options.toml, docs/framework/pointer.md): it starts
-- at the focused piece; the list takes no stick pointer.
local stick_config = nil
local function UseStick(on)
  if not on then
    Ptr.use_stick(nil)
    return
  end
  if stick_config == nil then
    local function get(key)
      return VRFW.host.config_or_warn("VRFW", "pointer." .. key, "number")
    end
    stick_config = {speed = get("stick_speed"), dead = get("stick_dead"), margin = get("stick_margin")}
    if stick_config.speed == nil or stick_config.dead == nil then
      Log("pointer", "pointer.stick_speed / pointer.stick_dead missing: no right stick pointer")
    end
  end
  Ptr.use_stick(stick_config.speed, stick_config.dead, stick_config.margin, function()
    local p = pos[focus]
    if p ~= nil then
      return p[1], p[2]
    end
  end)
end

-- Shows the board of a hub.
local function ShowBoard(b)
  board = b
  mode = "board"
  help_open = false
  FirstFocus()
  UseStick(true)
  for k = 0, N.TITLE - 1 do
    Kit.hide_off_screen(L_TITLE, k)
  end
  for i = 0, N.UI - 1 do
    funcLuaMenuCommand(C.ROTATE, L_UI, 0, 0, 0, i)   -- the list's turned arrows back straight
  end
  UpdateTitle()
  UpdateButtonGuide()
  DrawAll()
  Log("hub board", board.key, "state", VRFW.chain.state(board))
end

local function ShowList()
  mode = "list"
  help_open = false
  UseStick(false)
  UpdateTitle()
  UpdateButtonGuide()
  DrawAll()
end

DrawAll = function()
  if mode == "list" then
    return DrawList()
  end
  if board == nil then
    return
  end
  Kit.begin()
  DrawBackground()
  Layout()
  DrawPanels()
  for s = 0, N.TILE - 1 do
    Kit.hide_off_screen(L_TILE, s)
    Kit.hide_off_screen(L_EMB, s)
    Kit.hide_off_screen(NL.PSIDE, s)
    Kit.hide_off_screen(NL.PTOP, s)
  end
  for s = 0, N.MATCH - 1 do
    Kit.hide_off_screen(L_TAG, s)
    Kit.hide_off_screen(NL.PILL, s)
  end
  for i = 0, N.ORB - 1 do
    Kit.hide_off_screen(NL.ORB, i)
  end
  local pieces = OVERLAY.on ~= nil and OVERLAY.on.look ~= nil
  for t in pairs(pos) do
    if pieces then
      DrawNode(t)
    else
      DrawTile(t)
    end
  end
  if pieces then
    DrawRoads()
  else
    for j = 0, N.ROAD - 1 do
      Kit.hide_off_screen(NL.RSIDE, j)
      Kit.hide_off_screen(NL.RTOP, j)
    end
    DrawLinks()
  end
  DrawCursor()
  HideGuideLine()
  DrawCard()
  DrawHelp()
  DeclareZones()
end

--@lib vrfw_menu_kit.lua#Ask,Message,ItemGet,Close

-- Pays a chest that is declared or already paid.
local function PayChest(t)
  local given, why, skipped = VRFW.chain.pay(board, t)
  if given == nil then
    if why == "full" or why == "bank_full" then
      funcLuaCommand(C.SE, SE_NG)
      Message(Kit.text(why == "full" and T.CHEST_FULL or T.CHEST_BANK_FULL), C.MSG_BUTTON_ACCEPT)
      return "waits"
    end
    return false
  end
  for _, r in ipairs(given) do
    funcLuaCommand(C.SE, SE_DECIDE)
    if r.kind == "item" then
      ItemGet(r.id)
    else
      Message(Kit.text(T.CHEST_PLAYER), C.MSG_BUTTON_ACCEPT)
    end
  end
  return #given > 0 or (skipped or 0) > 0  -- a chest of already owned rewards is not an empty one
end

local function PayPending()
  for _, t in ipairs(VRFW.chain.unpaid(board)) do
    Log("chest pays late", board.key, board.tiles[t].id)
    if PayChest(t) == "waits" then
      break
    end
  end
  if VRFW.chain.news == nil then
    return
  end
  for _, t in ipairs(VRFW.chain.rank_unpaid(board)) do
    Log("rank reward pays late", board.key, board.tiles[t].id)
    local given, why = VRFW.chain.pay_rank(board, t, true)
    if given == nil then
      if why == "full" then
        funcLuaCommand(C.SE, SE_NG)
        Message(Kit.text(T.RANK_FULL), C.MSG_BUTTON_ACCEPT)
      end
      break
    end
  end
  local news = VRFW.chain.news(board)
  VRFW.chain.clear_news(board)
  for _, r in ipairs(news) do
    funcLuaCommand(C.SE, SE_DECIDE)
    ItemGet(r.id)
  end
  if #news > 0 then
    DrawCard()
  end
end

local function Decide()
  local tile = board and board.tiles[focus]
  if tile == nil or tile.kind == "start" then
    funcLuaCommand(C.SE, SE_OK)
    return
  end
  if tile.kind == "slot" then
    funcLuaCommand(C.SE, SE_NG)
    Message(Kit.text(T.SLOT), C.MSG_BUTTON_ACCEPT)
    return
  end
  if tile.kind == "path" then
    funcLuaCommand(C.SE, VRFW.chain.done(board, focus) and SE_OK or SE_NG)
    return
  end
  if tile.kind == "blocked" then
    if VRFW.chain.done(board, focus) then
      funcLuaCommand(C.SE, SE_OK)
      return
    end
    funcLuaCommand(C.SE, SE_NG)
    Log("blocked", tile.id)
    Message(Kit.format(T.BLOCKED_MSG, ReqText(tile)), C.MSG_BUTTON_ACCEPT)
    return
  end
  if tile.kind == "dchest" and VRFW.chain.d_chest_empty(board, focus) then
    funcLuaCommand(C.SE, SE_NG)
    Log("dchest disabled", tile.id)
    Message(Kit.text(T.DCHEST_EMPTY), C.MSG_BUTTON_ACCEPT)
    return
  end
  if not VRFW.chain.open(board, focus) then
    funcLuaCommand(C.SE, SE_NG)
    Log("locked", tile.id)
    Message(Kit.text(tile.kind == "schest" and T.SCHEST or T.LOCKED_MSG), C.MSG_BUTTON_ACCEPT)
    return
  end
  if tile.kind == "dchest" then
    local st = VRFW.chain.tile_state(board, focus)
    if st == "o" then
      funcLuaCommand(C.SE, SE_OK)
      return
    end
    if not VRFW.chain.d_chest_ready(board, focus) then
      funcLuaCommand(C.SE, SE_NG)
      local waits = VRFW.chain.d_chest_waits(board, focus)
      Log("dchest waits for", waits, tile.id, st)
      if st == "h" or st == "a" then
        Message(Kit.text(waits == "a" and T.DCHEST_HALF_A or T.DCHEST_HALF), C.MSG_BUTTON_ACCEPT)
      else
        Message(Kit.text(waits == "a" and T.CARD_ACHEST_RULE or T.SCHEST), C.MSG_BUTTON_ACCEPT)
      end
      return
    end
    funcLuaCommand(C.SE, SE_DECIDE)
    VRFW.chain.open_chest(board, focus)
    DrawAll()
    if not PayChest(focus) then
      Message(Kit.text(T.CHEST_OPENED), C.MSG_BUTTON_ACCEPT)
    end
    return
  end
  if tile.kind == "chest" or tile.kind == "schest" then
    if VRFW.chain.done(board, focus) then
      funcLuaCommand(C.SE, SE_OK)
      return
    end
    funcLuaCommand(C.SE, SE_DECIDE)
    VRFW.chain.open_chest(board, focus)
    DrawAll()
    if not PayChest(focus) then
      Message(Kit.text(T.CHEST_OPENED), C.MSG_BUTTON_ACCEPT)
    end
    return
  end
  -- Checks the tile's match challenge.
  local challenge = VRFW.match_challenge
  local beaten = VRFW.chain.done(board, focus)
  local route = board and board.title or nil
  local warning = challenge and challenge.warning(tile.game, 0, tile.difficulty, beaten, route)
  local supplied = false
  if warning ~= nil then
    if challenge.supply_row(tile.game, tile.difficulty) ~= nil and not challenge.club_can_field(challenge.of(tile.game, tile.difficulty), 0) then
      supplied = true
      Log("challenge: the club cannot field it, supplied squad", tile.id)
      Message(Kit.text(T.MC_SUPPLIED), C.MSG_BUTTON_ACCEPT)
    else
      funcLuaCommand(C.SE, SE_NG)
      Log("challenge refused", tile.id)
      warning.wait = true
      VRFW.team_warning.show(warning)
      -- the window can switch the team: one that meets the challenge now goes on to the match
      if challenge.warning(tile.game, 0, tile.difficulty, beaten, route) ~= nil then
        return
      end
      Log("challenge met after a team change", tile.id)
    end
  end
  funcLuaCommand(C.SE, SE_DECIDE)
  if not Ask(Kit.format(T.ASK, tile.rival, (VRFW.chain.rival_level(board, focus)))) then
    Log("match declined", tile.id)
    return
  end
  Log("match", board.key, tile.id, "game", tile.game, "difficulty", tile.difficulty, "level", tile.level)
  if challenge ~= nil then
    -- the in-match half of the challenge: its aura and move rules (the supplied squad's row keeps only the auras the challenge always refuses)
    challenge.arm_auras(tile.game, supplied and challenge.SUPPLY_ROW or tile.difficulty, beaten, tile.difficulty)
  end
  VRFW.param.clear(VRFW.chain.P_SUPPLIED)
  if supplied then
    VRFW.param.set(VRFW.chain.P_SUPPLIED, 1)
  end
  VRFW.param.clear(KEY_PICK_CHAIN)
  if HUB ~= nil then
    VRFW.param.set(KEY_PICK_CHAIN, board.i + 1)   -- the opener plays the tile of THIS chain
  end
  Close(focus)
end

local function SetFocus(t, sound)
  if board == nil or t == nil or t < 1 or t > #board.tiles or t == focus then
    return
  end
  focus = t
  if sound then
    funcLuaCommand(C.SE, SE_OK)
  end
  local p = board.tiles[t].page
  if Shown(p) == nil then
    view = p < view and p or math.max(0, p - OnScreen() + 1)
    DrawAll()
    return
  end
  DrawCursor()
  DrawCard()
end

local function BoardPlace(t)
  local tile = board.tiles[t]
  if board.layout == "map" then
    return tile.col, tile.row   -- screen points: only the direction between two tiles counts
  elseif board.layout == "hex" then
    return tile.col * G.HEX_DX, tile.row + (tile.col % 2) * 0.5   -- the honeycomb's half rows
  end
  return tile.page * (board.cols + G.GAP) + tile.col, tile.row
end

-- two directions closer than this (as cosines) are a tie
local SAME_FIT = 0.000001

-- Moves the focus the way an arrow follows the lines.
local function MoveFocus(dx, dy)
  if board == nil then
    return
  end
  local x, y = BoardPlace(focus)
  local min_fit = math.cos(board.direction_tolerance_degrees * math.pi / 180) - SAME_FIT
  local best, best_fit, best_side = nil, nil, nil
  for _, j in ipairs(board.tiles[focus].links) do
    local jx, jy = BoardPlace(j)
    local fit = ((jx - x) * dx + (jy - y) * dy) / math.sqrt((jx - x) ^ 2 + (jy - y) ^ 2)
    local side = dx ~= 0 and jy or jx
    if fit >= min_fit and (best == nil or fit > best_fit + SAME_FIT or (fit >= best_fit - SAME_FIT and side < best_side)) then
      best, best_fit, best_side = j, fit, side
    end
  end
  SetFocus(best, true)
end

--@lib vrfw_menu_kit.lua#StartCo

-- Handles the wheel on a board of 3 or more pages.
local function PageStep(d)
  if board == nil or Pages() <= OnScreen() then
    return
  end
  local v = math.max(0, math.min(view + d, Pages() - OnScreen()))
  if v == view then
    return
  end
  view = v
  -- the new pages come in from the side they were turned to (Step eases the offset to 0)
  slide = d * ((board.layout == "hex" and HexWidth() or board.cols) + G.GAP) * cell
  if Shown(board.tiles[focus].page) == nil then
    local into = d > 0 and view + 1 or view
    local row, best, bd = board.tiles[focus].row, nil, nil
    for t, tile in ipairs(board.tiles) do
      if tile.page == into then
        local dist = math.abs(tile.row - row) * 100 + (d > 0 and tile.col or board.cols - tile.col)
        if bd == nil or dist < bd then
          best, bd = t, dist
        end
      end
    end
    focus = best or focus
  end
  funcLuaCommand(C.SE, SE_OK)
  DrawAll()
end

-- Polls the pointer (zones declared by DeclareZones on each redraw).
local function PollPointer()
  local ev = Ptr.poll()
  if vrfw_co ~= nil or not ready or not open_guard:over() then
    return
  end
  if mode == "list" then
    if type(ev.hover) == "number" and ev.hover ~= hfocus then
      SetHubFocus(ev.hover, true)
    end
    if type(ev.click) == "number" then
      SetHubFocus(ev.click, false)
      funcLuaCommand(C.SE, SE_DECIDE)
      ShowBoard(HUB[hfocus])
    elseif ev.wheel ~= nil then
      SetHubFocus(hfocus + ev.wheel, true)
    end
    return
  end
  if help_open then
    if ev.click ~= nil or ev.miss then
      funcLuaCommand(C.SE, SE_BACK)
      SetHelp(false)
    end
    return
  end
  if type(ev.hover) == "number" and ev.hover ~= focus then
    SetFocus(ev.hover, true)
  end
  if ev.stick then
    DrawCursor()
  end
  if type(ev.click) == "number" then
    SetFocus(ev.click, false)
    StartCo(Decide)
  elseif type(ev.click) == "table" then
    SetFocus(ev.click.arrow, true)
  elseif ev.wheel ~= nil then
    PageStep(ev.wheel)
  end
end

-- A texture the screen waited for came in: the board is drawn again once it is open.
-- Every texture the last draw skipped is in (the screen kit's `redraw`): one draw for all of them. A draw per texture
-- that came in drew the whole board again for each of the frame's textures (owner log 2026-11-26: VRFW.paint on
-- main_frame up to 98 ms, 1100 layer commands a draw).
local function RedrawWhenIn()
  if ready then
    DrawAll()
  end
end

function OnInit()
  Log = VRFW.logger.new("chain_board")
  Kit = VRFW.screen_kit.new({log = Log, redraw = RedrawWhenIn, art = VRFW.screen_art.get(ART_SCREEN), fallback = FALLBACK})
  Ptr = Kit.pointer()
  VRFW.param.clear(KEY_RESULT)
  VRFW.param.clear(KEY_PICK_CHAIN)
  for _, path in ipairs(VRFW.screen_art.atlases(ART_SCREEN)) do
    Kit.texture(path)
  end
  ready = false
  open_guard = VRFW.key_repeat.wait(20)
  board = nil
  pay_check = nil
  local i = -1
  if VRFW.param.has(KEY_CHAIN) then
    i = Int(VRFW.param.get(KEY_CHAIN))
    VRFW.param.clear(KEY_CHAIN)
  end
  HUB, mode, hfocus, htop = nil, "board", 1, 1
  local hub_slot = nil
  if VRFW.param.has(KEY_HUB) then
    hub_slot = Int(VRFW.param.get(KEY_HUB))
    VRFW.param.clear(KEY_HUB)
  end
  if VRFW.chain == nil then
    Log("error", "VRFW.chain missing (the menu part's lua\\_all\\030_chain.lua did not run in this VM)")
  else
    board = VRFW.chain.board(i)
    if hub_slot ~= nil and VRFW.chain.hub ~= nil then
      HUB = VRFW.chain.hub(hub_slot)
    end
  end
  if HUB ~= nil then
    -- Shows a chain hub.
    mode = "list"
    for k, b in ipairs(HUB) do
      if not VRFW.chain.complete(b) then
        hfocus = k
        break
      end
    end
    htop = math.max(1, math.min(hfocus, #HUB - ListRows() + 1))
    board = HUB[hfocus]
    Log("open hub", hub_slot, "chains", #HUB, "focus", board.key)
    return
  end
  if board == nil then
    Log("open", "chain", i, "no board: closing")
    return
  end
  FirstFocus()
  OVERLAY.on, OVERLAY.auto = nil, nil
  CardAt(CARD.HOME_CY)
  -- the walking node (param), else the node whose overhead walk has a picture of this board's view: the same form
  local walking = VRFW.param.has(OVERLAY.P)
  local node = walking and Int(VRFW.param.get(OVERLAY.P)) - 1 or (board.walk_node or -1)
  VRFW.param.clear(OVERLAY.P)
  if node >= 0 then
    local map, _, point, _, _, _, _, _, _, spacing, view, road, picture = funcLuaCommand(OVERLAY.WALK, node)
    local px, pz = string.match(tostring(point), "^([^,]+),([^,]+),")
    local pitch, yaw, fov, height = string.match(tostring(view), "^([^,]+),([^,]+),([^,]+),([^,]+)$")
    local atlas, sprite = string.match(tostring(picture or ""), "^(.-%.g4tx):(.+)$")
    if type(map) == "number" and map ~= 0 and tonumber(px) and tonumber(yaw) and tonumber(spacing) and (atlas ~= nil or walking) then
      OVERLAY.on = {px = tonumber(px), pz = tonumber(pz), yaw = tonumber(yaw), spacing = tonumber(spacing),
                    pitch = tonumber(pitch) or 90, fov = tonumber(fov) or 20, height = tonumber(height) or 60,
                    squash = math.max(math.sin(math.rad(tonumber(pitch) or 90)), 0.2), road = {},
                    picture = atlas ~= nil and {atlas = atlas, crc = CRC32(sprite)} or nil}
      for v in string.gmatch(tostring(road or ""), "[^,]+") do
        OVERLAY.on.road[#OVERLAY.on.road + 1] = tonumber(v)
      end
      OVERLAY.on.look = OverlayLook()
      if OVERLAY.on.look ~= nil then
        CardAt(OVERLAY.on.look.card_y)
      end
      Log("overlay form over the", atlas ~= nil and "picture of the walk map of node" or "walk map of node", node, "spacing", spacing, "yaw", yaw,
        OVERLAY.on.look ~= nil and "as board pieces" or "with the plain plates")
    else
      -- The board has an overhead walk but its picture cannot be used, so the reason is logged as a warning once per opening.
      local reason
      if type(map) ~= "number" or map == 0 then
        reason = "the walk command answered no walk map for this node"
      elseif atlas == nil then
        reason = "the walk's Picture `" .. tostring(picture or "") .. "` is not \"#/<atlas>.g4tx:<sprite>\""
      else
        reason = "the walk's point, view or board spacing does not read as numbers"
      end
      Log.warn("board picture not set for", board.key, "node", node, ":", reason, "(the default background shows)")
    end
  end
  if VRFW.param.has(OVERLAY.P_AUTO) then
    OVERLAY.auto = Int(VRFW.param.get(OVERLAY.P_AUTO))
    VRFW.param.clear(OVERLAY.P_AUTO)
    Log("auto-pick of tile", OVERLAY.auto, "(picked in the walk)")
  end
  Log("open", board.key, "tiles", #board.tiles, "pages", Pages(), "state", VRFW.chain.state(board), "focus", board.tiles[focus].id, "rank", VRFW.chain.average(board))
end

-- The tile plates keep no engine mouse zone.
local function DropEngineZone(layer, idx)
  pcall(funcLuaMenuCommand, C.HIT_ZONE, layer, idx, false)
  pcall(funcLuaMenuCommand, C.HOVER_FOCUS, layer, idx, false)
end

-- The pool instances the boards of this opening use: tiles, match tiles, roads, lines, orbs. Tiles: the largest board's
-- tiles; match tiles: its most matches (each draws a rank badge, a pill and orbs); a hub's list rows take one of each.
-- Links are roads in the overlay form with board pieces (DrawRoads), else lines (DrawLinks: one each, a link to another
-- page one bar); orbs: `orbs` per match tile with board pieces (DrawNode), none otherwise.
local function PoolsUsed()
  local boards = HUB or {board}
  local rows = HUB ~= nil and LIST.ROWS or 0
  local tiles, matches, links = rows, rows, 0
  for _, b in ipairs(boards) do
    local n, m = 0, 0
    for a, tile in ipairs(b.tiles) do
      if tile.kind == "match" then
        m = m + 1
      end
      for _, j in ipairs(tile.links) do
        if a < j then
          n = n + 1
        end
      end
    end
    tiles, matches, links = math.max(tiles, #b.tiles), math.max(matches, m), math.max(links, n)
  end
  local look = HUB == nil and OVERLAY.on ~= nil and OVERLAY.on.look or nil
  if look ~= nil then
    return tiles, matches, links, 0, matches * look.orbs
  end
  return tiles, matches, 0, links, 0
end

-- Sizes the pools: the instances the boards of this opening use (PoolsUsed), at most what the menu declaration created
-- (read back). Only those are opened (OpenOwnLayers). The declaration itself stays within the engine's layer instance
-- stop (chain_board.toml: past it the anchor row never opens, nothing is drawn and every input is swallowed; owner logs
-- 2026-12-01 18:55 and 2026-12-02 02:17, ie2_rika).
local function ReadPools()
  local function created(layer)
    local n = funcLuaMenuCommand(C.LAYER_NUM, layer)
    if type(n) ~= "number" then
      Log("pool", layer, "no instance count: nothing of this layer is drawn")
      return 0
    end
    return n
  end
  local tiles, matches, roads, lines, orbs = 0, 0, 0, 0, 0
  if board ~= nil then
    tiles, matches, roads, lines, orbs = PoolsUsed()
  end
  N.TILE = math.min(tiles, created(L_TILE), created(L_EMB), created(NL.PSIDE), created(NL.PTOP))
  N.MATCH = math.min(matches, created(L_TAG), created(NL.PILL))
  N.ROAD = math.min(roads, created(NL.RSIDE), created(NL.RTOP))
  N.LINE = math.min(lines, created(L_LINE))
  N.ORB = math.min(orbs, created(NL.ORB))
  Log("pools opened: tiles", N.TILE, "of", tiles, "matches", N.MATCH, "of", matches, "roads", N.ROAD, "of", roads,
    "lines", N.LINE, "of", lines, "orbs", N.ORB, "of", orbs)
end

local function OpenOwnLayers()
  ReadPools()
  for i = 0, N.BG - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_BG, i)
  end
  for i = 0, N.LINE - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_LINE, i)
  end
  for i = 0, N.TILE - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_TILE, i)
    DropEngineZone(L_TILE, i)
    funcLuaMenuCommand(C.OPEN_LAYER, L_EMB, i)
    funcLuaMenuCommand(C.OPEN_LAYER, NL.PSIDE, i)
    funcLuaMenuCommand(C.OPEN_LAYER, NL.PTOP, i)
  end
  for i = 0, N.MATCH - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_TAG, i)
    funcLuaMenuCommand(C.OPEN_LAYER, NL.PILL, i)
  end
  for i = 0, N.ROAD - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, NL.RSIDE, i)
    funcLuaMenuCommand(C.OPEN_LAYER, NL.RTOP, i)
  end
  for i = 0, N.ORB - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, NL.ORB, i)
  end
  for i = 0, N.UI - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_UI, i)
  end
  for i = 0, N.TITLE - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_TITLE, i)
  end
  funcLuaMenuCommand(C.OPEN_LAYER, L_BACK, 0)
  for i = 0, N.HELP - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_HELP, i)
  end
  for i = 0, N.CARD - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_CARD, i)
  end
  for i = 0, N.CARDTXT - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_CARDTXT, i)
  end
  for i = 0, N.ICON - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_ICON, i)
  end
end

function OnSetupLayer(a1, a2)
  Kit.forget()                  -- a layer that (re)opens has none of the commands sent so far
  if a1 == L_HEADER then
    VRFW.top_header.setup(a1, nil, VRFW.top_header.SAVE_SCREEN_TITLE)
    UpdateTitle()
    OpenOwnLayers()
  elseif a1 == L_ROW or a1 == L_TITLE or a1 == L_CARDTXT then
    -- Sets the list item.
    funcLuaMenuCommand(C.TEXT, a1, TEXT_ON, "", a2)
    funcLuaMenuCommand(C.TEXT, a1, TEXT_OFF, "", a2)
    funcLuaMenuCommand(C.TEXT_VISIBLE, a1, TEXT_ON, a1 ~= L_ROW, a2)
    funcLuaMenuCommand(C.TEXT_VISIBLE, a1, TEXT_OFF, false, a2)
    for _, m in ipairs(ROW_MESHES) do
      funcLuaMenuCommand(C.MESH_VISIBLE, a1, m, false, a2)
    end
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, CUR, false)
    if a1 ~= L_ROW then
      Kit.hide_off_screen(a1, a2)
    end
  elseif a1 == L_RETAIL_BG then
    -- Hides the layer when a mod declares the background (role background, DrawBackground).
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, VRFW.screen_art.role(ART_SCREEN, "background") == nil)
  elseif a1 == L_BG or a1 == L_LINE or a1 == L_TILE or a1 == L_EMB or a1 == L_TAG or a1 == L_UI or a1 == L_BACK or a1 == L_HELP
      or a1 == L_CARD or a1 == L_ICON or a1 == NL.RSIDE or a1 == NL.RTOP or a1 == NL.PSIDE or a1 == NL.PTOP
      or a1 == NL.PILL or a1 == NL.ORB then
    Kit.hide_off_screen(a1, a2)                -- DrawAll draws what is used when the anchor opens
    if a1 == L_TILE then
      DropEngineZone(a1, a2)
    elseif a1 == L_UI and a2 == 0 and OVERLAY.on ~= nil and OVERLAY.on.look ~= nil then
      funcLuaMenuCommand(C.DRAW_PRIORITY, a1, a2, OVERLAY.RING_PRIORITY, true)
    end
  elseif a1 == L_GUIDE_LINE then
    HideGuideLine()
  elseif a1 == L_BTN_GUIDE then
    UpdateButtonGuide()
  end
end

function OnOpenLayer(a1, a2)
  Kit.forget()                  -- a layer that (re)opens has none of the commands sent so far
  if a1 == L_ROW and a2 == 0 then
    Kit.open_list_anchor(a1, L_CURSOR, CUR)
    if board == nil then
      Close(0)
      return
    end
    DrawAll()
    UpdateButtonGuide()
    Ptr.reset()
    UseStick(mode == "board")
    DeclareZones()              -- Reset forgot the zones DrawAll declared
    ready = true
    if funcLuaCommand(C.FADE_DONE) then
      funcLuaCommand(C.FADE, 0, 0.3)
    end
  elseif a1 == L_GUIDE_LINE then
    HideGuideLine()
  end
end

function OnDecideFocus(a1, a2)
  if vrfw_co ~= nil or not ready or not open_guard:over() or Ptr.owns() then
    return                      -- a pointer click is the pointer's (PollPointer)
  end
  if Ptr.by_stick and mode == "board" and not help_open and Ptr.at() == nil then
    return                      -- the stick's ring rests off every piece: Accept picks nothing
  end
  if help_open then
    funcLuaCommand(C.SE, SE_BACK)
    SetHelp(false)
    return
  end
  if mode == "list" then
    funcLuaCommand(C.SE, SE_DECIDE)
    ShowBoard(HUB[hfocus])
    return
  end
  StartCo(Decide)
end

function OnFunction(a1, a2)
  if vrfw_co ~= nil or not ready then
    return 1
  end
  local id = a1
  if a1 ~= FN.UP and a1 ~= FN.DOWN and a1 ~= FN.LEFT and a1 ~= FN.RIGHT and a1 ~= FN.HELP and a1 ~= FN.PAGE_NEXT
      and a1 ~= FN.PAGE_PREV then
    id = a2
  end
  if help_open then
    if id == FN.HELP then
      funcLuaCommand(C.SE, SE_BACK)
      SetHelp(false)
    end
    return 1                    -- the help window is open: arrows do nothing
  end
  if id ~= FN.HELP then
    Ptr.key_step()               -- a key move: the pad owns the focus until the pointer moves again
  end
  if mode == "list" then
    local rows = ListRows()
    if id == FN.UP then
      SetHubFocus(hfocus - 1, true)
    elseif id == FN.DOWN then
      SetHubFocus(hfocus + 1, true)
    elseif id == FN.LEFT then
      SetHubFocus(math.max(1, hfocus - rows), true)
    elseif id == FN.RIGHT then
      SetHubFocus(math.min(#HUB, hfocus + rows), true)
    elseif id ~= FN.HELP then
      return
    end
    return 1                    -- no help window on the list
  end
  if id == FN.UP then
    MoveFocus(0, -1)
  elseif id == FN.DOWN then
    MoveFocus(0, 1)
  elseif id == FN.LEFT then
    MoveFocus(-1, 0)
  elseif id == FN.RIGHT then
    MoveFocus(1, 0)
  elseif id == FN.PAGE_NEXT or id == FN.PAGE_PREV then
    PageStep(id == FN.PAGE_NEXT and 1 or -1)
  elseif id == FN.HELP then
    if open_guard:over() then
      funcLuaCommand(C.SE, SE_DECIDE)
      SetHelp(true)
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
  OnDecideFocus(a1, a2)
end

function OnBack(a1)
  if vrfw_co ~= nil or not ready or not open_guard:over() then
    return 1
  end
  funcLuaCommand(C.SE, SE_BACK)
  if help_open then
    SetHelp(false)
    return 1
  end
  if HUB ~= nil and mode == "board" then
    Log("hub list")
    ShowList()                  -- a hub's board: back to its list
    return 1
  end
  Log("back")
  Close(0)
  return 1
end

-- frame-calls: own screen: polls the pointer each Step (no engine input event yet); draws only while a page slide
-- eases or after an event, pays pending chests once per board.
function Step()
  if OVERLAY.auto ~= nil and board ~= nil then
    local t = OVERLAY.auto
    OVERLAY.auto = nil
    Close(board.tiles[t] ~= nil and t or 0) -- a tile picked in the walk: the opener plays it as if picked here
    return
  end
  if vrfw_co ~= nil then
    if coroutine.status(vrfw_co) == "dead" then
      vrfw_co = nil
    else
      local ok, err = coroutine.resume(vrfw_co)
      if not ok then
        PRINT("vrfw_chain_board_menu: " .. tostring(err))
        Log("error", tostring(err))
        vrfw_co = nil
        funcLuaMenuCommand(C.MENU_ACTIVE, MENU, true)
      elseif coroutine.status(vrfw_co) == "dead" then
        vrfw_co = nil
      end
    end
  end
  if ready then
    open_guard:start()
  end
  -- Pays chests that were opened but never paid (VRFW.chain.unpaid).
  if ready and open_guard:over() and vrfw_co == nil and mode == "board" and board ~= nil and pay_check ~= board then
    pay_check = board
    local rank_due = VRFW.chain.news ~= nil and (#VRFW.chain.news(board) > 0 or #VRFW.chain.rank_unpaid(board) > 0)
    if (VRFW.chain.unpaid ~= nil and #VRFW.chain.unpaid(board) > 0) or rank_due then
      StartCo(PayPending)
    end
  end
  if ready then
    PollPointer()
  end
  -- Eases a page turn's slide.
  if ready and slide ~= 0 and board ~= nil then
    slide = slide * G.SLIDE_KEEP
    if math.abs(slide) < G.SLIDE_END then
      slide = 0
    end
    DrawAll()
  end
end
