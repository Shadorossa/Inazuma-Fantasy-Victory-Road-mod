INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")   -- header helpers (soccer top inc) + general window inc
INCLUDE("LUA_LISTVIEW_INC")

--@lib victoryroaddeluxe_inarogue_art.lua#Art
local TXT = {
  TITLE = {@crc:inarogue_ir_shop_label@},
  ASK_UNLOCK = {@crc:VictoryRoadDeluxe.InaRogue.shop.ask_unlock@},
  NO_POINTS = {@crc:VictoryRoadDeluxe.InaRogue.shop.no_points@},
  NO_PHASE = {@crc:VictoryRoadDeluxe.InaRogue.shop.no_phase@},
  UNLOCKED = {@crc:VictoryRoadDeluxe.InaRogue.shop.unlocked@},
  ERROR = {@crc:VictoryRoadDeluxe.InaRogue.shop.error@},
  NOT_HERE = {@crc:VictoryRoadDeluxe.InaRogue.shop.not_here@},
  NO_ITEM = {@crc:VictoryRoadDeluxe.InaRogue.shop.no_item@},
  GOT = {@crc:VictoryRoadDeluxe.InaRogue.shop.got@},
}

-- The shops this screen has a page for, by the tab id of content/rogue/shop_tabs.toml.
local PAGE_AVATARS = "avatars"
local PAGES = {[PAGE_AVATARS] = true}

local MENU = @crc:inarogue_shop_menu@
local KEY_RESULT = 3345670152     -- crc32("Tienda"): 0 back

local RL = {
  LIST = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_AVATAR_LIST@,
  UNLOCK = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_AVATAR_UNLOCK@,
  SELECT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_AVATAR_SELECT@,
  TEAM = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_AVATAR_TEAM@,
                             -- Points command returns memberCount and ownedCount.
  POINTS = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_POINTS@,
  GIVEN = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_POINTS_GIVEN@,
  REG_FIND = @crc:CMND_VRFW_REG_FIND@,     -- CMND_VRFW_REG_FIND ("item", key) -> id (-1)
  ITEM_NUM = @crc:CMND_GET_ITEM_NUM@,     -- CMND_GET_ITEM_NUM (item, false) -> count
  ADD_ITEM = @crc:CMND_ADD_ITEM_ONLY@,     -- CMND_ADD_ITEM_ONLY (item, n, window)
  DEL_ITEM = @crc:CMND_DELETE_ITEM@,      -- CMND_DELETE_ITEM (item, n)
  SAVE = @crc:CMND_SYSTEM_AUTO_SAVE@,         -- CMND_SYSTEM_AUTO_SAVE
  SAVE_BUSY = @crc:CMND_VRFW_SLOT_BUSY@,    -- CMND_VRFW_SLOT_BUSY
  SHOP_TAB = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_SHOP_TAB@,
}


local L_ROW = @crc:save01_02_list_item@        -- save01_02_list_item (1 instance: the input anchor, off screen)
local L_HEADER = @crc:mainmenu90_01_header@      -- mainmenu90_01_header
local L_GUIDE_LINE = @crc:mainmenu90_05_content_guide_line01@ -- mainmenu90_05_content_guide_line01
local L_CURSOR = @crc:cmn05_01_cursor@     -- cmn05_01_cursor (hidden: the hex ring is the cursor)
local L_BTN_GUIDE = @crc:mainmenu01_06_base_button_guide@  -- mainmenu01_06_base_button_guide
local L_BTN = @crc:mainmenu01_07_button_guide@           -- mainmenu01_07_button_guide
local L_RET = @crc:mainmenu01_10_return_arrow_button_guide@        -- mainmenu01_10_return_arrow_button_guide
local L_TABBAR = @crc:cmn06_01_list_tab_attach@
local L_PILL = @crc:shop01_04d_token_item_5dig@       -- shop01_04d_token_item_5dig  x1 (retail currency pill of shop_menu)
local L_TABITEM = @crc:cmn06_20_list_tab_item@
local TAB_SLOTS = 9
local L_HEX = @crc:inarogue_map_plat@        -- inarogue_map_plat   x per       (455) hexagons
local L_SHADOW = @crc:inarogue_map_emb@      -- inarogue_map_emb    x per       (457) shadows
local L_PRICE = @crc:inarogue_map_tag@
                                -- Counter layer, 7.
local L_UI = @crc:inarogue_map_hint@
local L_AV = @crc:inarogue_map_runner@         -- inarogue_map_runner x per       (460) the avatars
local N_PER_HEX = 8
local CREST_K = N_PER_HEX - 1    -- the crest's instance in a hex's block
local UI_ARROW_L, UI_ARROW_R, UI_DOT0 = 1, 2, 3
local TB = {
  TEXT = @crc:_text_list_tab01@,
  BTN_L = @crc:_text_btn_l01@,
  BTN_R = @crc:_text_btn_r01@,
  BTN = @crc:_text_btn01@,
  SORT = @crc:_icon_sort01@,
  BASE = @crc:list_tab_base01@,   -- list_tab_base01 (node)
  TEX = "#/menu/20_cmn/cmn06/cmn06_01/cmn06_01.g4tx",   -- the tab plate atlas (hashed where it is drawn)
  SPR = @crc:list_tab_base02@,   -- shop_menu's plate
  STYLE = 2896964141,  -- shop_menu's tab text style
  GAIJI_L = 3734986708, GAIJI_R = 613442231,   -- system texts: the L1 / R1 key glyphs of the active device (Z / C)
  -- The page keys.
  KEY_L2 = "<CMD_FUNCL2>", KEY_R2 = "<CMD_FUNCR2>",
  ICON_BASE = @crc:_icon_base01@,
  PLAY_ANIM = @crc:CMND_PLAY_ANIME_TYPE@, ANIM_FOCUS = @crc:Focus@, ANIM_SET_BUTTON = @crc:button@, ANIM_IN = 0, ANIM_OUT = 2,
  PLATE_MESH = 4025857287,
  GLYPH_L = {181, 246}, GLYPH_R = {699, 246},    -- centres of _text_btn_l01 / _r01 (38 px boxes) in the layout
}
local PILL = {
  ICON_TEX = 3352331282 --[[#/menu/200_icon/02_icon_item/icon_item10.g4tx]],  -- #/menu/200_icon/02_icon_item/icon_item10.g4tx
  ICON = 4269249000,      -- tk_rg000001 (the Rogue points icon, items\rogue_points.toml)
  ICON_NODE = @crc:icon_token_dmy01@, -- icon_token_dmy01
  NUM_PRIM = 112229990,   -- the pill's number primitive
}

local C = {
  TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@, LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
  LOAD_TEX = @crc:CMND_LOAD_MENU_RES_TEXTURE@,
  ATTACH_TRACE = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@,
  OPEN_LAYER = @crc:CMND_OPEN_LAYER@,
  GUIDE_SET = 2209673388, GUIDE_CMD = 452337289, GUIDE_OPT = 1432240275,
  SE = @crc:CMND_SND_PLAY_SE@, CLOSE_MENU = @crc:CMND_CLOSE_MENU_OBJECT@,
  FADE = 609722083, FADE_DONE = 2259183189,
  TEXT_VISIBLE = @crc:CMND_SET_MENU_TEXT_VISIBLE@,
  PRIM_INDEX = @crc:CMND_SEARCH_PRIM_INDEX@,    -- CMND_SEARCH_PRIM_INDEX (layer, idx, primCrc)
}
-- The mouse state, in the route map's way (inarogue_map_menu.lua MS).
local MS = {
  HIT_ARROW = 50, HIT_DOT = 16,
  HIT_TAB_W = 46, HIT_TAB_H = 26,   -- half the tab item's 92 x 52 plate
}
local CUR = @crc:cursor@
local FN = {UP = 2864407055, DOWN = 1347867430, LEFT = 919512181, RIGHT = 3615535246,
            TAB_PREV = @crc:inarogue_shop_tab_prev@, TAB_NEXT = @crc:inarogue_shop_tab_next@,
            PAGE_PREV = @crc:inarogue_shop_page_prev@, PAGE_NEXT = @crc:inarogue_shop_page_next@}
local K_ENTER = @crc:CMD_ENTER@
local SE_OK, SE_DECIDE, SE_BACK = @crc:sy0000@, @crc:sy0010@, @crc:sy0006@
local SE_NG = SE_BACK
local ROW_MESHES = {3025401186, 486732393, @crc:_list_icon_dmy_s01_on@, @crc:_list_icon_dmy_s01_off@, 1516082254, 3292070381, @crc:_list_icon_dmy_s01_ok@}
local MODE_ICON_NODE = @crc:mode_base01@

local TEX_UI = "#/menu/220_img/rogue/rogue_shop.g4tx"
-- Geometry from rogue_shop_build.py GEOM (screen pixels, y down).
local G = {HEX_W = 144, HEX_H = 166, DX = 150, DY = 127, AREA_X = 90, AREA_Y = 276, AREA_W = 1740,
           AREA_H = 674, PAGE_W = 1920, SPR_SCALE = 4 / 3, FEET = 50, PRICE_Y = 64, DIGIT_W = 15, DIGIT_H = 24,
           COIN = 28, LOCK_W = 24, LOCK_H = 30, FASE_W = 50, FASE_H = 26, BADGE_W = 88, BADGE_H = 30, RING_W = 162,
           RING_H = 186, ARROW_W = 48, ARROW_H = 84, ARROW_X = 40, DOT = 20, DOT_DX = 30, DOT_Y = 985, MAX_DOTS = 24,
           GLYPH_GAP = 46, TAB_DX = 520, TAB_CX = 440, TAB_CY = 194, PILL_X = 1700, PILL_Y = 168, CREST = 118, CREST_DY = -16, CREST_PER = 200,
           SLASH_W = 10, BOX = 96, FOOT = 93, SHADOW_W = 60, SHADOW_H = 20}
-- Team crests (rogue_shop_build.py build_crests).
local CREST_TEX = "#/menu/220_img/rogue/crests/rogue_crest_%d.g4tx"
local function ShopTex(tex)
  local t, n = string.gsub(tex, "/avatars/rogue_av_(%d+)%.g4tx$", "/avatars_x4/rogue_avx_%1.g4tx")
  return n == 1 and t or tex
end
-- the runner's front idle (rogue_map_marker_build.py RN_ANIM idle, g0 direction 4)
local IDLE = {{1, 16}, {2, 2}, {53, 16}, {3, 2}}
local DARK = {0.22, 0.22, 0.28}
local LIGHT = {1, 1, 1}

local list = {}
local level = "teams"
local cur_team = nil   -- 0-based team index of the open sub-shop
local cur_tid = 0
local cur_crest = true
local back = nil
local cache = {}
local tex_asked = {}
local pos = {}
local grid_cell = {}
local row_items = {}
local crest_left = {}
local CREST_RETRIES = 24
local per, pages = 1, 1
local tabs = {}
local tab = 1
local focus = 1
local cam, cam_to = 0, 0
local shown = {}
local balance = 0
local item_id = nil
local rogue_active = false
local ready = false
local open_guard = 20           -- frames (reset to 20 in OnInit)
-- The same guard after a level change (team grid to sub-shop).
local LEVEL_GUARD = 30
local CLICK_GUARD = 30
local click_guard = 0
local anim = {}
local save_req = nil
local vrfw_co = nil
local Kit, Ptr, Call, Log       -- set in OnInit

--@lib vrfw_menu_kit.lua#Int

-- Returns a text row in the game's language with {1}.. replaced.
local function Text(key, ...)
  return VRFW.text_fold.fill_template(Kit.text(key[1]), ...)
end


local function UI(layer, idx, sprite, x, y, w, h)
  Kit.textured_quad(layer, idx, CRC32(TEX_UI), CRC32(sprite), x, y, w, h)
end

local function ReadItemId()
  if item_id ~= nil then
    return item_id
  end
  local _, _, _, _, key, guess = Call(RL.POINTS)
  if type(key) ~= "string" or key == "" then
    return nil
  end
  local id = Call(RL.REG_FIND, "item", key)
  if type(id) == "number" and id > 0 then
    item_id = id
  elseif type(guess) == "number" and guess > 0 then
    item_id = guess
  end
  Log("points item", key, tostring(item_id))
  return item_id
end

local function ReadBalance()
  local id = ReadItemId()
  balance = id ~= nil and Int(Call(RL.ITEM_NUM, id, false)) or 0
  return balance
end

local function Layout()
  local cols = math.max(1, math.floor((G.AREA_W - G.HEX_W) / G.DX) + 1)
  local rows = math.max(1, math.floor((G.AREA_H - G.HEX_H) / G.DY) + 1)
  local function RowLen(r)
    return cols > 1 and cols - r % 2 or cols
  end
  per = 0
  for r = 0, rows - 1 do
    per = per + RowLen(r)
  end
  pages = math.max(1, math.ceil(#list / per))
  local used_h = (rows - 1) * G.DY + G.HEX_H
  local y0 = G.AREA_Y + (G.AREA_H - used_h) / 2 + G.HEX_H / 2
  local cx = G.AREA_X + G.AREA_W / 2
  pos, grid_cell, row_items = {}, {}, {}
  for i = 1, #list do
    local p, k = math.floor((i - 1) / per), (i - 1) % per
    local r = 0
    while k >= RowLen(r) do
      k = k - RowLen(r)
      r = r + 1
    end
    pos[i] = {p * G.PAGE_W + cx + (k - (RowLen(r) - 1) / 2) * G.DX, y0 + r * G.DY}
    grid_cell[i] = {p, r, k}
    row_items[p] = row_items[p] or {}
    row_items[p][r] = row_items[p][r] or {}
    table.insert(row_items[p][r], i)
  end
  Log("layout", cols, "cols", rows, "rows", per, "per page", pages, "pages")
end

local function PageOf(i)
  return math.floor((i - 1) / per)
end

local function SlotOf(i)
  return (i - 1) % per
end

-- Returns the neighbour of item i in a direction (keys).
local function Neighbour(i, dx, dy)
  local c = grid_cell[i]
  if c == nil then
    return nil
  end
  local p, r, k = c[1], c[2], c[3]
  if dx ~= 0 then
    local row = row_items[p][r]
    if row[k + 1 + dx] ~= nil then
      return row[k + 1 + dx]
    end
    local q = row_items[p + dx]
    if q == nil then
      return nil
    end
    local other = q[r]
    if other == nil then
      local last = nil
      for _, items in pairs(q) do
        for _, j in ipairs(items) do
          if last == nil or j > last then last = j end
        end
      end
      return last
    end
    return dx > 0 and other[1] or other[#other]
  end
  local row = row_items[p][r + dy]
  if row == nil then
    return nil
  end
  local best, bd = nil, nil
  for _, j in ipairs(row) do
    local d = math.abs(pos[j][1] - pos[i][1])
    if bd == nil or d < bd - 0.5 then
      best, bd = j, d
    end
  end
  return best
end

local function Avatar(i)
  if cache[i] == nil then
    local ok, id, name, team, tex, prefix, tier, price, owned, current, avail, phase = Call(RL.LIST, i)
    if ok ~= true then
      return nil
    end
    cache[i] = {i = i, id = id, name = name, team = team, tex = tex, prefix = prefix, tier = Int(tier),
                price = Int(price), owned = owned == true, current = current == true, avail = avail == true,
                phase = Int(phase)}
  end
  return cache[i]
end

-- the items of the current level
local function ReadList()
  list = {}
  if level == "teams" then
    for t = 0, Int(Call(RL.TEAM, -1)) - 1 do
      local ok, tid, tname, _, cap, n, owned, crest = Call(RL.TEAM, t, -1)
      local a = ok == true and Avatar(Int(cap)) or nil
      if a ~= nil then
        local it = {}
        for k, v in pairs(a) do
          it[k] = v
        end
        it.kind, it.t, it.tname, it.nTotal, it.nOwned = "team", t, tname, Int(n), Int(owned)
        it.tid = Int(tid)
        it.crest = crest ~= false            -- a catalogue without the field: every team shows its crest sprite
        it.free = it.tid == 0
        list[#list + 1] = it
      end
    end
    for _, it in ipairs(list) do
      if it.crest and it.tid > 0 then
        local tex = string.format(CREST_TEX, math.floor(it.tid / G.CREST_PER))
        if not tex_asked[tex] then
          tex_asked[tex] = true
          funcLuaMenuCommand(C.LOAD_TEX, tex)
        end
      end
    end
  else
    local _, tid, _, _, _, n, _, crest = Call(RL.TEAM, cur_team, -1)
    cur_tid = Int(tid)
    cur_crest = crest ~= false
    for j = 0, Int(n) - 1 do
      local ok, i = Call(RL.TEAM, cur_team, j)
      local a = ok == true and Avatar(Int(i)) or nil
      if a ~= nil then
        list[#list + 1] = a
      end
    end
  end
  Layout()
end

local function RequestSave()
  save_req = {frames = 0, sent = false}
end

local function FlushPoints()
  local pending, _, _, _, _, _, _, active = Call(RL.POINTS)
  rogue_active = active == true
  pending = Int(pending)
  if pending <= 0 or not rogue_active then
    return 0
  end
  local id = ReadItemId()
  if id == nil then
    return 0
  end
  local before = Int(Call(RL.ITEM_NUM, id, false))
  Call(RL.ADD_ITEM, id, pending, false)
  local added = math.max(0, Int(Call(RL.ITEM_NUM, id, false)) - before)
  if added > 0 then
    Call(RL.GIVEN, added)
    RequestSave()
  end
  Log("points handed over", added, "of", pending)
  return added
end

local function HexSprite(a)
  if a.kind == "team" and a.free then
    return "sh_hex_free"
  elseif a.kind == "team" then
    return a.nOwned >= a.nTotal and "sh_hex_eq" or a.nOwned > 0 and "sh_hex_lit" or "sh_hex_buy"
  elseif a.current then
    return "sh_hex_eq"
  elseif a.owned then
    return "sh_hex_lit"
  elseif a.avail then
    return "sh_hex_buy"
  end
  return "sh_hex_dark"
end

-- Draws the digits of n on instances first..last of a layer, from x (left) on the line y.
local function Digits(layer, first, last, n, x, y)
  local k = first
  for c in tostring(n):gmatch("%d") do
    if k > last then
      break
    end
    UI(layer, k, "sh_d" .. c, x + G.DIGIT_W / 2, y, G.DIGIT_W, G.DIGIT_H)
    x = x + G.DIGIT_W
    k = k + 1
  end
  return k
end

local function HideSlot(s)
  Kit.hide_off_screen(L_HEX, s)
  Kit.hide_off_screen(L_SHADOW, s)
  Kit.hide_off_screen(L_AV, s)
  for i = s * N_PER_HEX, s * N_PER_HEX + N_PER_HEX - 1 do
    Kit.hide_off_screen(L_PRICE, i)
  end
  shown[s] = nil
end

local function DrawPrice(s, a, x, y)
  local base = s * N_PER_HEX
  local used = base
  local py = y + G.PRICE_Y
  if a.kind == "team" then
    local w = (#tostring(a.nOwned) + #tostring(a.nTotal)) * G.DIGIT_W + G.SLASH_W
    local x0 = x - w / 2
    used = Digits(L_PRICE, base, base + 2, a.nOwned, x0, py)
    UI(L_PRICE, used, "sh_slash", x0 + #tostring(a.nOwned) * G.DIGIT_W + G.SLASH_W / 2, py, G.SLASH_W, G.DIGIT_H)
    used = Digits(L_PRICE, used + 1, base + CREST_K - 1, a.nTotal,
                  x0 + #tostring(a.nOwned) * G.DIGIT_W + G.SLASH_W, py)
  elseif a.current then
    UI(L_PRICE, base, "sh_badge", x, py, G.BADGE_W, G.BADGE_H)
    used = base + 1
  elseif not a.owned then
    if not a.avail then
      local w = G.LOCK_W + 2 + G.FASE_W + 2 + #tostring(a.phase) * G.DIGIT_W
      local x0 = x - w / 2
      UI(L_PRICE, base, "sh_lock", x0 + G.LOCK_W / 2, py, G.LOCK_W, G.LOCK_H)
      UI(L_PRICE, base + 1, "sh_fase", x0 + G.LOCK_W + 2 + G.FASE_W / 2, py, G.FASE_W, G.FASE_H)
      used = Digits(L_PRICE, base + 2, base + CREST_K - 1, a.phase, x0 + G.LOCK_W + G.FASE_W + 4, py)
    else
      local w = G.COIN + 4 + #tostring(a.price) * G.DIGIT_W
      local x0 = x - w / 2
      UI(L_PRICE, base, "sh_coin", x0 + G.COIN / 2, py, G.COIN, G.COIN)
      used = Digits(L_PRICE, base + 1, base + CREST_K - 1, a.price, x0 + G.COIN + 4, py)
    end
  end
  for i = used, base + CREST_K - 1 do
    Kit.hide_off_screen(L_PRICE, i)
  end
end

local CREST_LIT, CREST_DARK = {1, 1, 1}, {0.45, 0.45, 0.52}
local function DrawCrest(s, a, x, y, lit)
  local k = s * N_PER_HEX + CREST_K
  local tid = a.kind == "team" and a.tid or cur_tid
  local own = a.kind == "team" and a.crest or (a.kind ~= "team" and cur_crest)
  if tid == nil or tid <= 0 or not own then        -- no crest of its own: none (no neutral shield)
    Kit.hide_off_screen(L_PRICE, k)
    crest_left[s] = 0
    return
  end
  local tex = string.format(CREST_TEX, math.floor(tid / G.CREST_PER))
  if not tex_asked[tex] then
    tex_asked[tex] = true
    funcLuaMenuCommand(C.LOAD_TEX, tex)
  end
  Kit.textured_quad(L_PRICE, k, CRC32(tex), CRC32(string.format("cr_t%03d", tid)), x, y + G.CREST_DY, G.CREST, G.CREST)
  Kit.colour(L_PRICE, k, lit and CREST_LIT or CREST_DARK)
end

local function DrawSprite(i, force)
  local a, st = list[i], anim[i]
  local s = SlotOf(i)
  if a == nil or st == nil or shown[s] ~= i then
    return
  end
  local cell = IDLE[st.fi][1]
  if not force and cell == st.drawn then
    return
  end
  st.drawn = cell
  if not force and (crest_left[s] or 0) > 0 then
    crest_left[s] = crest_left[s] - 1
    local lit = a.owned
    if a.kind == "team" then
      lit = a.free or a.nOwned > 0 or a.avail
    end
    DrawCrest(s, a, pos[i][1] - cam, pos[i][2], lit)
  end
  local box = G.BOX * G.SPR_SCALE
  local x, y = pos[i][1] - cam, pos[i][2]
  Kit.textured_quad(L_AV, s, CRC32(ShopTex(a.tex)), CRC32(string.format("%s_c%02d", a.prefix, cell)), x,
          y + G.FEET - G.FOOT * G.SPR_SCALE + box / 2, box, box)
end

local function DrawItem(i)
  local a = list[i]
  local s = SlotOf(i)
  local x, y = pos[i][1] - cam, pos[i][2]
  shown[s] = i
  anim[i] = anim[i] or {fi = (i * 5) % 4 + 1, ft = (i * 7) % 16}
  UI(L_HEX, s, HexSprite(a), x, y, G.HEX_W, G.HEX_H)
  Kit.textured_quad(L_SHADOW, s, CRC32(ART.marker), CRC32("mk_shadow"), x, y + G.FEET, G.SHADOW_W * G.SPR_SCALE,
          G.SHADOW_H * G.SPR_SCALE)
  local lit = a.owned
  if a.kind == "team" then
    lit = a.free or a.nOwned > 0 or a.avail
  end
  Kit.colour(L_AV, s, lit and LIGHT or DARK)
  local stex = ShopTex(a.tex)
  if stex ~= ART.marker and not tex_asked[stex] then         -- the avatar atlases load on demand
    tex_asked[stex] = true
    funcLuaMenuCommand(C.LOAD_TEX, stex)
  end
  crest_left[s] = CREST_RETRIES
  DrawCrest(s, a, x, y, lit)
  DrawPrice(s, a, x, y)
  DrawSprite(i, true)
end

local function DrawCursor()
  local p = pos[focus]
  if p == nil then
    Kit.hide_off_screen(L_UI, 0)
    return
  end
  UI(L_UI, 0, "sh_hex_cur", p[1] - cam, p[2], G.RING_W, G.RING_H)
end

-- Draws every item of the page the camera shows.
local function DrawGrid()
  local p0 = math.max(0, math.min(pages - 1, math.floor(cam / G.PAGE_W + 0.5)))
  local want = {}
  for i = p0 * per + 1, math.min(#list, (p0 + 1) * per) do
    want[SlotOf(i)] = i
  end
  for s = 0, per - 1 do
    if want[s] ~= nil then
      DrawItem(want[s])
    else
      HideSlot(s)
    end
  end
  DrawCursor()
end

local function DotStart()
  return math.max(0, math.min(PageOf(focus) - math.floor(G.MAX_DOTS / 2), pages - G.MAX_DOTS))
end

-- Draws the page key glyph next to the dots.
local function DrawGlyph(idx, show, left, x, y)
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_TABBAR, idx, show)
  if not show then
    return
  end
  local o = left and TB.GLYPH_L or TB.GLYPH_R
  Kit.place(L_TABBAR, idx, x - o[1], y - o[2])
  funcLuaMenuCommand(C.MESH_VISIBLE, L_TABBAR, TB.PLATE_MESH, false, idx)
  funcLuaMenuCommand(C.MESH_VISIBLE, L_TABBAR, TB.SORT, false, idx)
  funcLuaMenuCommand(C.TEXT_VISIBLE, L_TABBAR, TB.TEXT, false, idx)
  funcLuaMenuCommand(C.TEXT_VISIBLE, L_TABBAR, TB.BTN, false, idx)
  funcLuaMenuCommand(C.TEXT_VISIBLE, L_TABBAR, left and TB.BTN_R or TB.BTN_L, false, idx)
  local node = left and TB.BTN_L or TB.BTN_R
  funcLuaMenuCommand(C.TEXT, L_TABBAR, node, left and TB.KEY_L2 or TB.KEY_R2, idx)
  funcLuaMenuCommand(C.TEXT_VISIBLE, L_TABBAR, node, true, idx)
end

local function DrawPager()
  local page = PageOf(focus)
  local n = pages > 1 and math.min(pages, G.MAX_DOTS) or 0
  local x0 = 960 - (n - 1) * G.DOT_DX / 2
  local first = DotStart()
  for d = 0, G.MAX_DOTS - 1 do
    if d < n then
      UI(L_UI, UI_DOT0 + d, first + d == page and "sh_dot_on" or "sh_dot_off", x0 + d * G.DOT_DX, G.DOT_Y, G.DOT,
         G.DOT)
    else
      Kit.hide_off_screen(L_UI, UI_DOT0 + d)
    end
  end
  DrawGlyph(1, n > 0, true, x0 - G.GLYPH_GAP, G.DOT_Y)
  DrawGlyph(2, n > 0, false, x0 + (n - 1) * G.DOT_DX + G.GLYPH_GAP, G.DOT_Y)
  local ay = G.AREA_Y + G.AREA_H / 2
  if pages > 1 and page > 0 then
    UI(L_UI, UI_ARROW_L, "sh_arrow_l", G.ARROW_X, ay, G.ARROW_W, G.ARROW_H)
  else
    Kit.hide_off_screen(L_UI, UI_ARROW_L)
  end
  if pages > 1 and page < pages - 1 then
    UI(L_UI, UI_ARROW_R, "sh_arrow_r", G.PAGE_W - G.ARROW_X, ay, G.ARROW_W, G.ARROW_H)
  else
    Kit.hide_off_screen(L_UI, UI_ARROW_R)
  end
end

local placed_log = false
local lit_tab = nil

-- the tab's name from its text row (content/rogue/shop_tabs.toml `text`)
local function TabName(t)
  if t == nil or type(t.text) ~= "number" or t.text == 0 then
    return ""
  end
  return Kit.text(t.text)
end

local function PlayTabFocus(k, lit)
  if tabs[k] == nil or tabs[k].icon == nil then
    return
  end
  funcLuaMenuCommand(TB.PLAY_ANIM, L_TABITEM, k - 1, TB.ANIM_FOCUS, lit and TB.ANIM_IN or TB.ANIM_OUT,
                     TB.ANIM_SET_BUTTON)
end

-- Sets up the shops' tabs on the bar, as retail shop_menu_buy SetupSlotInfo.
local function SetupTabBar()
  for i = 1, 2 do
    funcLuaMenuCommand(VRFW.commands.ATTACH_CLEAR, L_TABBAR, i, false)
  end
  local shown_tabs = 0
  for _, t in ipairs(tabs) do
    if t.icon ~= nil then
      shown_tabs = shown_tabs + 1
    end
  end
  if shown_tabs > 0 then
    LISTVIEW.UpdateAttachTabNum(shown_tabs, L_TABBAR)
  else
    funcLuaMenuCommand(VRFW.commands.ATTACH_CLEAR, L_TABBAR, 0, false)
  end
  for k = 1, TAB_SLOTS do
    local t = tabs[k]
    local show = t ~= nil and t.icon ~= nil
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_TABITEM, k - 1, show)
    if show then
      LISTVIEW.SetupTabIcon(L_TABITEM, k - 1, t.icon, true)
      PlayTabFocus(k, k == tab)
      if shown_tabs < 2 then
        funcLuaMenuCommand(C.MESH_VISIBLE, L_TABITEM, TB.ICON_BASE, false, k - 1)
      end
    end
  end
  lit_tab = tab
end

local function DrawTabs()
  local t = tabs[tab]
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_TABBAR, 0, t ~= nil)
  if t == nil then
    return
  end
  Kit.place(L_TABBAR, 0, G.TAB_DX, 0)
  funcLuaMenuCommand(C.TEXT, L_TABBAR, TB.TEXT, TabName(t), 0)
  if lit_tab ~= tab then
    if lit_tab ~= nil then
      PlayTabFocus(lit_tab, false)
    end
    PlayTabFocus(tab, true)
    lit_tab = tab
  end
  local keys = #tabs >= 2
  if keys then
    funcLuaMenuCommand(C.TEXT, L_TABBAR, TB.BTN_L, Kit.text(TB.GAIJI_L), 0)
    funcLuaMenuCommand(C.TEXT, L_TABBAR, TB.BTN_R, Kit.text(TB.GAIJI_R), 0)
  end
  funcLuaMenuCommand(C.TEXT_VISIBLE, L_TABBAR, TB.BTN_L, keys, 0)
  funcLuaMenuCommand(C.TEXT_VISIBLE, L_TABBAR, TB.BTN_R, keys, 0)
end

-- Draws the retail currency pill (shop_menu's shop01_04d_token_item_5dig).
local function DrawBalance()
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_PILL, 0, true)
  Kit.place(L_PILL, 0, G.PILL_X, G.PILL_Y)
  local prim = funcLuaMenuCommand(C.PRIM_INDEX, L_PILL, 0, PILL.NUM_PRIM)
  funcLuaMenuCommand(VRFW.commands.PRIM_VALUE, L_PILL, 0, prim, math.min(balance, 99999))
  if not placed_log then
    placed_log = true
    local tx, ty = funcLuaMenuCommand(VRFW.commands.LAYER_GLOBAL_POSITION, L_TABBAR, 0)
    local px, py = funcLuaMenuCommand(VRFW.commands.LAYER_GLOBAL_POSITION, L_PILL, 0)
    Log("retail top row: tab bar at", tostring(tx), tostring(ty), "pill at", tostring(px), tostring(py))
  end
end

local function UpdateGuideLine()
  funcLuaMenuCommand(C.TEXT, L_GUIDE_LINE, @crc:_text_guide01@, "", 0)
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_GUIDE_LINE, 0, false)
end

local function UpdateTitle()
  local title = Text(TXT.TITLE)
  if level == "members" and list[1] ~= nil then
    title = title .. " · " .. (list[1].team or "")
  end
  funcLuaMenuCommand(C.TEXT, L_HEADER, @crc:_text_sub_title02@, title, 0)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_HEADER, 359090089 --[[#/menu/220_img/rogue/rogue_mode.g4tx]], 3611235591 --[[rogue_mode_plate: INAROGUE's phoenix plate]], MODE_ICON_NODE, 0, 0)
end

local function UpdateButtonGuide()
  funcLuaMenuCommand(C.GUIDE_SET, MENU, L_BTN_GUIDE, {VRFW.menu_keys.TEXT_ACCEPT}, {VRFW.menu_keys.GLYPH_ENTER}, {0}, {}, {})
  funcLuaMenuCommand(C.GUIDE_CMD, MENU, L_BTN_GUIDE, {K_ENTER})
  funcLuaMenuCommand(C.GUIDE_OPT, MENU, L_BTN_GUIDE, false)
end

local function DrawAll()
  DrawTabs()
  DrawBalance()
  DrawPager()
  DrawGrid()
  UpdateGuideLine()
end

-- The menu stays off while the general window is up.
local function Ask(text)
  VRFW.menu_input.set(MENU, false)
  local yes = VRFW.question.ask(text)
  VRFW.menu_input.set(MENU, true)
  return yes
end

-- The menu stays off while the general window is up.
local function Message(text)
  VRFW.menu_input.set(MENU, false)
  VRFW.question.notice(text)
  VRFW.menu_input.set(MENU, true)
end

--@lib vrfw_menu_kit.lua#Close

local function Equip(a)
  local code = Int(Call(RL.SELECT, a.i))
  Log("select", a.id, "code", code)
  funcLuaCommand(C.SE, code == 0 and SE_DECIDE or SE_NG)
  return code == 0
end

local function Refresh()
  cache = {}
  ReadList()
  ReadBalance()
  DrawAll()
end

-- the team grid <-> a team's sub-shop
local function OpenTeam(it)
  back = {focus = focus, cam = cam_to}
  level, cur_team = "members", it.t
  ReadList()
  focus = 1
  for k, a in ipairs(list) do
    if a.current then
      focus = k
    end
  end
  cam = PageOf(focus) * G.PAGE_W
  cam_to = cam
  anim, shown = {}, {}
  open_guard = LEVEL_GUARD
  funcLuaCommand(C.SE, SE_DECIDE)
  UpdateTitle()
  DrawAll()
  Log("team", it.t, it.tname, #list, "members")
end

local function BackToTeams()
  level, cur_team = "teams", nil
  cache = {}
  ReadList()
  focus = math.min(#list, back ~= nil and back.focus or 1)
  cam = back ~= nil and back.cam or 0
  cam_to = cam
  anim, shown = {}, {}
  open_guard = LEVEL_GUARD
  funcLuaCommand(C.SE, SE_BACK)
  UpdateTitle()
  DrawAll()
end

local function Unlock(a)
  if not rogue_active then
    Message(Text(TXT.NOT_HERE))
    return
  end
  if not a.avail then
    funcLuaCommand(C.SE, SE_NG)
    Message(Text(TXT.NO_PHASE, a.name, a.phase))
    return
  end
  local id = ReadItemId()
  if id == nil then
    Message(Text(TXT.NO_ITEM))
    return
  end
  ReadBalance()
  if balance < a.price then
    funcLuaCommand(C.SE, SE_NG)
    Message(Text(TXT.NO_POINTS, a.name, a.price, balance))
    return
  end
  if not Ask(Text(TXT.ASK_UNLOCK, a.name, a.team, a.price, balance)) then
    return
  end
  local before = balance
  if a.price > 0 then
    Call(RL.DEL_ITEM, id, a.price)
  end
  local after = ReadBalance()
  if before - after ~= a.price then
    Log("delete did not take the price", before, after, a.price)
    if before > after then
      Call(RL.ADD_ITEM, id, before - after, false)
    end
    ReadBalance()
    Message(Text(TXT.ERROR, -1))
    return
  end
  local code = Int(Call(RL.UNLOCK, a.i, a.price))
  Log("unlock", a.id, "paid", a.price, "code", code)
  if code ~= 0 then
    if a.price > 0 then
      Call(RL.ADD_ITEM, id, a.price, false)  -- refund
    end
    ReadBalance()
    Message(Text(TXT.ERROR, code))
    return
  end
  Equip(a)
  RequestSave()
  Refresh()
  Message(Text(TXT.UNLOCKED, a.name))
end

local function Decide(src)
  local a = list[focus]
  if a == nil or tabs[tab] == nil or tabs[tab].id ~= PAGE_AVATARS then
    return
  end
  if a.kind == "team" then
    Log("decide " .. tostring(src), focus, "page", PageOf(focus), "slot", SlotOf(focus), a.t)
    Log("decide team", a.t, a.tid, a.tname, a.name)
  else
    Log("decide member " .. tostring(src), focus, "page", PageOf(focus), a.id, a.name)
  end
  if a.kind == "team" then
    OpenTeam(a)
    return
  end
  if a.owned then
    if not a.current and Equip(a) then
      RequestSave()
      Refresh()
    end
    return
  end
  Unlock(a)
end

local function SetFocus(i, sound)
  if i == nil or i < 1 or i > #list or i == focus then
    return
  end
  local old_page = PageOf(focus)
  focus = i
  if sound then
    funcLuaCommand(C.SE, SE_OK)
  end
  cam_to = PageOf(i) * G.PAGE_W
  if PageOf(i) ~= old_page then
    cam = cam_to                -- one page of instances: the page switches at once
    DrawGrid()
    DrawPager()
  end
  DrawCursor()
  UpdateGuideLine()
end

local function MoveFocus(dx, dy)
  if #list == 0 then
    return
  end
  SetFocus(Neighbour(focus, dx, dy), true)
  Log("cursor", focus, "page", PageOf(focus), "slot", SlotOf(focus))
end

-- Goes to the page d pages away (wheel, arrows, dots).
local function GoPage(p)
  p = math.max(0, math.min(pages - 1, p))
  if p == PageOf(focus) then
    return
  end
  SetFocus(math.min(#list, p * per + (focus - 1) % per + 1), true)
end

local function SwitchTab(d)
  if #tabs < 2 then
    funcLuaCommand(C.SE, SE_NG)
    return
  end
  tab = (tab - 1 + d) % #tabs + 1
  funcLuaCommand(C.SE, SE_OK)
  DrawAll()
end

-- a click on a tab of the bar
local function SelectTab(k)
  if tabs[k] == nil or k == tab then
    return
  end
  tab = k
  funcLuaCommand(C.SE, SE_OK)
  DrawAll()
end

--@lib vrfw_menu_kit.lua#Pointer
local ZONE_PREV, ZONE_NEXT, ZONE_DOT, ZONE_TAB = "page_prev", "page_next", "dot", "tab"

local function DeclareZones()
  Ptr.begin()
  for s, i in pairs(shown) do
    Ptr.inst(L_HEX, s, G.DX / 2, G.DY / 2, i)
  end
  if #tabs >= 2 then
    for k, t in ipairs(tabs) do
      if t.icon ~= nil then
        Ptr.inst(L_TABITEM, k - 1, MS.HIT_TAB_W, MS.HIT_TAB_H, ZONE_TAB .. k)
      end
    end
  end
  if pages <= 1 then
    return
  end
  local page, n = PageOf(focus), math.min(pages, G.MAX_DOTS)
  local x0 = 960 - (n - 1) * G.DOT_DX / 2
  for d = 0, n - 1 do
    Ptr.inst(L_UI, UI_DOT0 + d, MS.HIT_DOT, MS.HIT_DOT, ZONE_DOT .. d)
  end
  Ptr.box(x0 - G.GLYPH_GAP, G.DOT_Y, MS.HIT_DOT, MS.HIT_DOT, ZONE_PREV)
  Ptr.box(x0 + (n - 1) * G.DOT_DX + G.GLYPH_GAP, G.DOT_Y, MS.HIT_DOT, MS.HIT_DOT, ZONE_NEXT)
  if page > 0 then
    Ptr.inst(L_UI, UI_ARROW_L, MS.HIT_ARROW, MS.HIT_ARROW, ZONE_PREV)
  end
  if page < pages - 1 then
    Ptr.inst(L_UI, UI_ARROW_R, MS.HIT_ARROW, MS.HIT_ARROW, ZONE_NEXT)
  end
end

--@lib vrfw_menu_kit.lua#StartCo

local function PollMouse()
  DeclareZones()
  local ev = Ptr.poll()
  if vrfw_co ~= nil or not ready or open_guard > 0 then
    return
  end
  if ev.wheel ~= nil then
    GoPage(PageOf(focus) + ev.wheel)
    return
  end
  if type(ev.hover) == "number" and cam == cam_to then
    SetFocus(ev.hover, true)
  end
  local z = ev.click
  if z == nil then
    return
  end
  if z == ZONE_PREV then
    GoPage(PageOf(focus) - 1)
  elseif z == ZONE_NEXT then
    GoPage(PageOf(focus) + 1)
  elseif type(z) == "string" and z:sub(1, #ZONE_TAB) == ZONE_TAB then
    SelectTab(tonumber(z:sub(#ZONE_TAB + 1)))
  elseif type(z) == "string" and z:sub(1, #ZONE_DOT) == ZONE_DOT then
    GoPage(DotStart() + tonumber(z:sub(#ZONE_DOT + 1)))
  elseif type(z) == "number" then
    SetFocus(z, false)
    click_guard = CLICK_GUARD
    StartCo(Decide, "click")
  end
end

local function OpenFlow()
  local got = FlushPoints()
  ReadBalance()
  DrawBalance()
  UpdateGuideLine()
  if got > 0 then
    Message(Text(TXT.GOT, got))
  end
end

local function ReadTabs()
  tabs = {}
  for i = 0, Int(Call(RL.SHOP_TAB, -1)) - 1 do
    local ok, id, text, icon = Call(RL.SHOP_TAB, i)
    if ok == true and type(id) == "string" then
      if PAGES[id] and #tabs < TAB_SLOTS then
        tabs[#tabs + 1] = {id = id, text = text, icon = type(icon) == "number" and icon or nil}
      else
        Log("shop tab without a page here", id)
      end
    end
  end
  if #tabs == 0 then
    tabs[1] = {id = PAGE_AVATARS, text = 0}
    Log("no shop tab declared: the avatars page alone")
  end
end

function OnInit()
  Log = VRFW.logger.new("rogue_shop")
  Call = VRFW.host.command
  Kit = VRFW.screen_kit.new({log = Log})
  Ptr = Kit.pointer()
  VRFW.param.clear(KEY_RESULT)
  funcLuaMenuCommand(C.LOAD_TEX, TEX_UI)
  funcLuaMenuCommand(C.LOAD_TEX, ART.map)
  funcLuaMenuCommand(C.LOAD_TEX, ART.marker)
  funcLuaMenuCommand(C.LOAD_TEX, "#/menu/200_icon/02_icon_item/icon_item10.g4tx")   -- the pill's icon
  funcLuaMenuCommand(C.LOAD_TEX, "#/menu/200_icon/16_icon_list_tab/<LG>/icon_list_tab.g4tx")   -- the tab icons
  ReadTabs()
  lit_tab = nil
  tab, focus, anim, shown, ready = 1, 1, {}, {}, false
  open_guard = 20
  level, cur_team, back, cache, tex_asked = "teams", nil, nil, {}, {}
  ReadList()
  cam = PageOf(focus) * G.PAGE_W
  cam_to = cam
  Log("open", #list, "avatars, focus", focus, "tabs", #tabs)
end

local function OpenOwnLayers()
  for i = 0, 2 do                 -- 0 the section header, 1 / 2 the Q / E page glyphs
    funcLuaMenuCommand(C.OPEN_LAYER, L_TABBAR, i)
  end
  for k = 0, TAB_SLOTS - 1 do      -- the shops' tabs (SetupTabBar shows the declared ones)
    funcLuaMenuCommand(C.OPEN_LAYER, L_TABITEM, k)
  end
  funcLuaMenuCommand(C.OPEN_LAYER, L_PILL, 0)
  for i = 0, UI_DOT0 + G.MAX_DOTS - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_UI, i)
  end
  for s = 0, per - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_HEX, s)
    funcLuaMenuCommand(C.OPEN_LAYER, L_SHADOW, s)
    funcLuaMenuCommand(C.OPEN_LAYER, L_AV, s)
  end
  for i = 0, per * N_PER_HEX - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_PRICE, i)
  end
end

function OnSetupLayer(a1, a2)
  Kit.forget()                  -- a layer that (re)opens has none of the commands sent so far
  if a1 == L_HEADER then
    SetupSoccerTopCommonHeaderLayerInfo(a1, 4153539961 --[[#/menu/100_mainmenu/mainmenu90/mainmenu90_01/<LG>/mainmenu90_01.g4tx]], @crc:_header_gtxt_title02_01@, @crc:icon_header_main_dmy01@, @crc:icon_header_sub_dmy01@, @crc:mode_base01@, @crc:_header_gtxt_title02_01@, @crc:_icon_header_main_dmy01@, @crc:_icon_header_sub_dmy01@, @crc:_mode_base_dmy01@)
    SwapSoccerTopCommonHeaderMenuModeIconTexture(@crc:mode_base02@)
    UpdateHeader(3586861540)
    UpdateTitle()
    OpenOwnLayers()
  elseif a1 == L_ROW then
    funcLuaMenuCommand(C.TEXT, a1, @crc:_text_list01_on@, "", a2)
    funcLuaMenuCommand(C.TEXT, a1, @crc:_text_list01_off@, "", a2)
    funcLuaMenuCommand(C.TEXT_VISIBLE, a1, @crc:_text_list01_on@, false, a2)
    funcLuaMenuCommand(C.TEXT_VISIBLE, a1, @crc:_text_list01_off@, false, a2)
    for _, m in ipairs(ROW_MESHES) do
      funcLuaMenuCommand(C.MESH_VISIBLE, a1, m, false, a2)
    end
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, CUR, false)
  elseif a1 == L_HEX or a1 == L_SHADOW or a1 == L_AV or a1 == L_PRICE or a1 == L_UI then
    Kit.hide_off_screen(a1, a2)                -- DrawAll draws what is used when the anchor opens
  elseif a1 == L_TABBAR then
    funcLuaMenuCommand(VRFW.commands.TEXT_STYLE, a1, a2, TB.TEXT, TB.STYLE)
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, a1, VRFW.crc32(TB.TEX), TB.SPR, TB.BASE, 0, a2)
    funcLuaMenuCommand(C.MESH_VISIBLE, a1, TB.SORT, false, a2)
    funcLuaMenuCommand(C.TEXT_VISIBLE, a1, TB.BTN, false, a2)
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, CUR, false)
    Kit.hide_off_screen(a1, a2)
  elseif a1 == L_TABITEM then   -- the section's tab (DrawTabs fills it)
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, CUR, false)
    Kit.hide_off_screen(a1, a2)
  elseif a1 == L_PILL then
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, CUR, false)
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, a1, PILL.ICON_TEX, PILL.ICON, PILL.ICON_NODE, 0, a2)
    Kit.hide_off_screen(a1, a2)
  elseif a1 == L_GUIDE_LINE then
    UpdateGuideLine()
  elseif a1 == L_BTN_GUIDE then
    UpdateButtonGuide()
  end
end

function OnOpenLayer(a1, a2)
  Kit.forget()                  -- a layer that (re)opens has none of the commands sent so far
  if a1 == L_ROW and a2 == 0 then
    Kit.open_list_anchor(a1, L_CURSOR)
    ReadBalance()
    SetupTabBar()
    DrawAll()
    UpdateButtonGuide()
    ready = true
    Ptr.reset()
    if funcLuaCommand(C.FADE_DONE) then
      funcLuaCommand(C.FADE, 0, 0.3)
    end
    StartCo(OpenFlow)
  elseif a1 == L_GUIDE_LINE then
    UpdateGuideLine()
  end
end

local function DecideFocus(a1, a2)
  if vrfw_co ~= nil or not ready or open_guard > 0 then
    return
  end
  -- The engine's decide (pad A or Enter, and the CMD_ENTER of a clicked hex) always decides the mod's cursor (focus).
  if click_guard > 0 or Ptr.owns() then     -- a pointer click is decided by PollMouse, on the hex under it
    Log("decide ignored (click)", a1, a2)
    return
  end
  StartCo(Decide, "key")
end
OnDecideFocus = DecideFocus

function OnFunction(a1, a2)
  if vrfw_co ~= nil then
    return 1
  end
  local id = a1
  if a1 ~= FN.UP and a1 ~= FN.DOWN and a1 ~= FN.LEFT and a1 ~= FN.RIGHT and a1 ~= FN.TAB_PREV and a1 ~= FN.TAB_NEXT
     and a1 ~= FN.PAGE_PREV and a1 ~= FN.PAGE_NEXT then
    id = a2
  end
  if id == FN.UP then
    MoveFocus(0, -1)
  elseif id == FN.DOWN then
    MoveFocus(0, 1)
  elseif id == FN.LEFT then
    MoveFocus(-1, 0)
  elseif id == FN.RIGHT then
    MoveFocus(1, 0)
  elseif id == FN.TAB_PREV then
    SwitchTab(-1)
  elseif id == FN.TAB_NEXT then
    SwitchTab(1)
  elseif id == FN.PAGE_PREV then         -- L2 / R2 (Q / E): the page keys shown next to the dots
    GoPage(PageOf(focus) - 1)
  elseif id == FN.PAGE_NEXT then
    GoPage(PageOf(focus) + 1)
  else
    return
  end
  Ptr.key_step()                        -- the pad / keys own the cursor until the pointer really moves again
  return 1
end

function OnEnter(a1, a2)
  if a1 == L_BTN or a1 == L_RET then
    return 1
  end
  DecideFocus(a1, a2)
end

function OnBack(a1)
  if vrfw_co ~= nil or not ready or open_guard > 0 then
    Log("back ignored", ready, open_guard)
    return 1
  end
  if level == "members" then
    BackToTeams()
    return 1
  end
  funcLuaCommand(C.SE, SE_BACK)
  if save_req ~= nil and not save_req.sent then
    Call(RL.SAVE)
  end
  Close(0)
  return 1
end

local function SaveStep()
  local s = save_req
  if s == nil or s.sent then
    return
  end
  s.frames = s.frames + 1
  if Call(RL.SAVE_BUSY) == true and s.frames < 300 then
    return
  end
  s.sent = true
  Call(RL.SAVE)
  Log("save request")
end

-- frame-calls: own screen: polls the mouse each frame (no engine input event yet); loop left: the breathing idle of the shown sprites is drawn frame by frame (no layer animation plays it yet); the save and the draws run only when due
function Step()
  if vrfw_co ~= nil then
    if coroutine.status(vrfw_co) == "dead" then
      vrfw_co = nil
    else
      local ok, err = coroutine.resume(vrfw_co)
      if not ok then
        PRINT("inarogue_shop_menu: " .. tostring(err))
        Log("error", tostring(err))
        vrfw_co = nil
        VRFW.menu_input.set(MENU, true)
      elseif coroutine.status(vrfw_co) == "dead" then
        vrfw_co = nil
      end
    end
  end
  if ready and open_guard > 0 then
    open_guard = open_guard - 1
  end
  if click_guard > 0 then
    click_guard = click_guard - 1
  end
  PollMouse()
  if vrfw_co == nil then
    SaveStep()
  end
  if not ready then
    return
  end
  if cam ~= cam_to then        -- a page change not made by SetFocus: switch at once
    cam = cam_to
    DrawGrid()
  end
  for _, i in pairs(shown) do   -- the breathing idle
    local st = anim[i]
    st.ft = st.ft + 1
    if st.ft >= IDLE[st.fi][2] then
      st.ft, st.fi = 0, st.fi % #IDLE + 1
      DrawSprite(i, false)
    end
  end
end
