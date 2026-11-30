-- vrfw_pose_row_menu (plain Lua 5.2 source)
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")   -- header helpers (soccer top inc)

local MENU = @crc:vrfw_pose_row_menu@
local KEY_ROW = @crc:vrfw_pose_row@         -- crc32("vrfw_pose_row"): parameter in, the declaration's key crc
local KEY_CTX = @crc:vrfw_pose_row_context@         -- crc32("vrfw_pose_row_context"): parameter in, the context
local KEY_RESULT = @crc:vrfw_pose_row_pick@      -- crc32("vrfw_pose_row_pick"): parameter out, the picked entry
local KEY_FOCUS = @crc:vrfw_pose_row_focus@      -- crc32("vrfw_pose_row_focus"): parameter in / out, the focused entry

local L_ROW = @crc:save01_02_list_item@        -- save01_02_list_item (1 instance: the input anchor, off screen)
local L_HEADER = @crc:mainmenu90_01_header@      
local L_GUIDE_LINE = @crc:mainmenu90_05_content_guide_line01@ 
local L_CURSOR = @crc:cmn05_01_cursor@     
local L_BTN_GUIDE = @crc:mainmenu01_06_base_button_guide@  
local L_BTN = @crc:mainmenu01_07_button_guide@           
local L_RET = @crc:mainmenu01_10_return_arrow_button_guide@        
local L_GROUND = 2627859723     -- vrfw_pr_ground x24 (454, background pass) the panel's ground (the carousel: N.GROUND)
local L_PLATE = 1103658107      -- vrfw_pr_plate  x48 (457) list rows, cards, badges, pills
local L_TEXT = 3638521384       -- vrfw_pr_text   x52 (save01_02_list_item) every text line
local L_MODEL = 3888372217      -- vrfw_pr_model  x1  the models (10 slots of one component)
local L_SHADOW = @crc:mainmenu01_08_chara_3d_shadow@      -- mainmenu01_08_chara_3d_shadow x10 (one per model slot, as the retail shop)
local L_RETAIL_BG = @crc:mainmenu90_00_background@
local L_PITCH = 399054329
local L_CARD = 4114633020
-- SLOTS: the lineup's places; MODELS: the model slots; GROUND: the background pass grounds (the carousel: 4 and a
-- border and a fill for each of up to 10 cells)
local N = {PLATE = 64, TEXT = 84, SLOTS = 5, MODELS = 31, GROUND = 24}

local C = {
  DRAW_PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@, PLATE_PRIORITY = 457,   -- (layer, instance, priority, children); the plates object's own
  TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@, LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
  ATTACH_TRACE = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, OPEN_LAYER = @crc:CMND_OPEN_LAYER@,
  GUIDE_SET = 2209673388, GUIDE_CMD = 452337289, GUIDE_OPT = 1432240275,
  SE = @crc:CMND_SND_PLAY_SE@, CLOSE_MENU = @crc:CMND_CLOSE_MENU_OBJECT@, FADE = 609722083, FADE_DONE = 2259183189,
  TEXT_VISIBLE = @crc:CMND_SET_MENU_TEXT_VISIBLE@,
  TEXT_SIZE = @crc:CMND_GET_MENU_TEXT_RECT_SIZE@,   -- (layer, instance, node, text) -> its width in px at scale 1
  LANG = @crc:CMND_GET_LANGUAGE_CODE@,           -- CMND_GET_LANGUAGE_CODE
  ROW_DECL = @crc:CMND_VRFW_POSE_ROW@,      -- CMND_VRFW_POSE_ROW (key crc)
  ROW_CARDS = @crc:CMND_VRFW_POSE_ROW_CARDS@,
  POSE_BODIES = @crc:CMND_VRFW_MODEL_POSE_BODIES@,   -- CMND_VRFW_MODEL_POSE_BODIES (pose)
  TEAM_KIT = @crc:CMND_VRFW_TEAM_KIT@,      -- CMND_VRFW_TEAM_KIT (team) -> its kit (uniform id; 0 = none)
  MODEL_POS = @crc:CMND_SET_CHARA_MODEL_POS@,     -- CMND_SET_CHARA_MODEL_POS (layer, inst, x, y, z, slot)
  MODEL_TURN = 1195674914,
  MSG_BUSY = 898725220,
  FREE_CURSOR = @crc:CMND_SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE@,
}
local T = {POS = {1453968399, 3483409845, 3097996579, 650328192}}   -- vrfw_pr_pos_1..4 (GK FW MF DF)
local MARK_ON = "[$gaiji_check01_on] "  -- the game's check mark
local CUR = @crc:cursor@
local FN = {UP = 1498584731, DOWN = 4289419732, LEFT = 2570268295, RIGHT = 2224873012,
            PREV = 2214675278, NEXT = 1020058407, EXTRA = 2104075845}   -- vrfw_pr_page_prev / _page_next / _extra
local G_ACCEPT = 1847312674 --[[Accept]]
local I_ENTER, K_ENTER = 2750714971 --[[<CMD_ENTER>]], 1981080283
local I_FUNC3, K_FUNC3 = 3794706590 --[[<CMD_FUNC3>]], 3421673595 --[[CMD_FUNC3]]
local SE_OK, SE_DECIDE, SE_BACK, SE_NG = 3848881948, 4235359837, 202039849, 2086672038
local ROW_MESHES = {3025401186, 486732393, 376662541, 3232607807, 1516082254, 3292070381, 1712955010}
local TEXT_ON, TEXT_OFF = 931545948 --[[_text_list01_on: light]], 3705682548 --[[_text_list01_off: dark]]
local TEXT_DX = 226             -- the list item's text node starts this far right of its origin
local CHAR_W = 15               -- the width of one letter at scale 1 (placing a line)
local WRAP_W = 21
local CLOSE_WAIT_MAX = 120      -- frames a close waits at most for its models to be freed

-- The screen's pictures by ROLE.
local ART_SCREEN = "pose_row"
local FALLBACK = {
  panel_ground = {"square", {0.03, 0.08, 0.18}},
  list_row = {"square", {0.93, 0.95, 0.98}},
  list_row_focus = {"square", {1, 0.84, 0.25}},
  place = {"square", {0.93, 0.95, 0.98}},         -- a shelf's place plate under its model (and the focused one)
  place_focus = {"square", {1, 0.84, 0.25}},
  list_badge = {"square", {0.12, 0.27, 0.55}},
  card = {"square", {0.91, 0.93, 0.97}},
  tag_owned = {"square", {0.20, 0.62, 0.33}},
  tag_new = {"square", {0.80, 0.83, 0.89}},
  position_1 = {"square", {0.91, 0.70, 0.16}},   -- the game's position colours: GK, FW, MF, DF
  position_2 = {"square", {0.86, 0.24, 0.24}},
  position_3 = {"square", {0.24, 0.69, 0.35}},
  position_4 = {"square", {0.24, 0.47, 0.90}},
  title_band = {"square", {0.08, 0.20, 0.63}},          -- the node panel style
  banner = {"square", {0.12, 0.43, 0.78}},
  row = {"square", {0.08, 0.24, 0.55}},
  row_focus = {"square", {0, 0.59, 1}},
  level_circle = {"circle", {1, 1, 1}},
  lineup_ground = {"square", {0.12, 0.43, 0.24}},
  dot_1 = {"circle", {0.91, 0.70, 0.16}},
  dot_2 = {"circle", {0.86, 0.24, 0.24}},
  dot_3 = {"circle", {0.24, 0.69, 0.35}},
  dot_4 = {"circle", {0.24, 0.47, 0.90}},
  side_panel = {"square", {0.10, 0.27, 0.78}},
  check = {"circle", {1, 0.55, 0.1}},
  label_plate = {"square", {0.08, 0.13, 0.25}},
  arrow_up = {"square", {0, 0.59, 1}},
  arrow_down = {"square", {0, 0.59, 1}},
  progress_track = {"square", {0.10, 0.17, 0.32}},   -- a shelf place's progress bar: its track and its filled part
  progress_fill = {"square", {1, 0.78, 0.22}},
  band_divider = {"square", {0.22, 0.33, 0.55}},     -- the line between the band's name column and its description
  backdrop = {"square", {0.02, 0.05, 0.12}},         -- the carousel style: the screen's ground, its cards, band, cells, lock
  card_focus = {"square", {1, 0.84, 0.25}},
  info_ground = {"square", {0.03, 0.08, 0.18}},
  cell = {"square", {0.12, 0.27, 0.55}},
  cell_filled = {"square", {0.18, 0.36, 0.70}},
  cell_border = {"square", {0.30, 0.48, 0.85}},
  cell_glow = {"square", {0.55, 0.85, 1}},
  cell_name = {"square", {0.05, 0.13, 0.34}},
  lock = {"circle", {0.55, 0.60, 0.70}},
  action_border = {"square", {1, 0.77, 0.18}},       -- a place with an `action`: its cell border and its mark's plates
  action_plate = {"square", {1, 0.77, 0.18}},
}
local FALLBACK_ANY = {"square", {1, 1, 1}}
local art = {}

local DECL = nil
local CTX = 0           -- the opener's context
local HEAD = nil        -- the source's header (context, 0)
local rows = {}
local cards = {}        -- card -> {name, position}
local focus, count, lang = 1, 0, 0
local place = 1         -- the focused place of a shelf entry (entry.places)
local pos = {}          -- entry -> {x, y, hw, hh} (hit areas)
local used = {plate = 0, text = 0, plate_was = 0, text_was = 0}
local ready, open_guard, vrfw_co = false, 20, nil
local models = {}       -- slot -> VRFW.chara_model.new
local shown = {}        -- slot -> card wanted there
local settle = nil      -- frames until every slot follows the focus (layout `settle_frames`)
local band_settle = nil -- frames until the carousel band's slots follow the focused place (layout `info.settle_frames`)
local placed = {}       -- slot -> the build placed
local wanted = {}       -- slot -> the entry's model shown there ({card} or {chara, slot, lift})
local turntable = nil   -- the declaration's turntable (turn = true)
local closing = nil
local NP = {page = 1}   -- the node panel style: the side panel's page
-- the shelf style: each entry a row of the shelf (rows go down); first = the first row built, centre / shown = the
-- view's height on the shelf (metres): wanted and drawn
-- cam_kept = the camera offset a shelf put back to 0
local SH = {first = 1, centre = 0, shown = 0, zoom = {k = 0, want = 0, x = 0, y = 0, z = 0}, turn = nil, cam_kept = nil}
-- the carousel style: col0 = the first figure column the panel shows, shown = the card row's scroll drawn (px),
-- rotated = text pool lines drawn turned (their rotation is put back when a plain line reuses them)
local CA = {col0 = 1, shown = 0, rotated = {}}
local scene = false     -- the screen is the root of its own menu scene (KEY_SCENE): Back fades out and goes to the title

local Log                       -- set in OnInit

--@lib vrfw_menu_kit.lua#Call,Int

--@lib vrfw_menu_kit.lua#Pointer,Keys
local Kit, Ptr                  -- set in OnInit

--@lib vrfw_menu_kit.lua#CharaModel

--@lib vrfw_model_view.lua#ModelView,Turntable

local function Str(v)
  if type(v) == "string" then
    return v
  elseif type(v) == "number" then
    return v ~= 0 and Kit.text(v) or ""
  elseif type(v) == "table" then
    local s = type(v.id) == "number" and Kit.text(v.id) or tostring(v.text or "")
    if type(v.args) == "table" and #v.args > 0 then
      local ok, f = pcall(string.format, s, table.unpack(v.args))
      if ok then s = f end
    end
    if type(v.vars) == "table" then
      for k, x in pairs(v.vars) do
        s = s:gsub("{" .. tostring(k) .. "}", (tostring(x):gsub("%%", "%%%%")))
      end
    end
    return s
  end
  return ""
end

-- Draws the next plate of the pool.
local function Plate(role, x, y, w, h, priority)
  if used.plate >= N.PLATE then
    return
  end
  Kit.art_quad(L_PLATE, used.plate, role, x + w / 2, y + h / 2, w, h)
  VRFW.host.menu_command(C.DRAW_PRIORITY, L_PLATE, used.plate, priority or C.PLATE_PRIORITY, true)
  used.plate = used.plate + 1
end

-- Draws the next text line of the pool.
local function Line(s, x, y, scale, dark)
  if s == nil or s == "" or used.text >= N.TEXT then
    return
  end
  local idx = used.text
  used.text = used.text + 1
  local node, other = dark and TEXT_OFF or TEXT_ON, dark and TEXT_ON or TEXT_OFF
  Kit.show(L_TEXT, idx)
  Kit.scale(L_TEXT, idx, scale, scale)
  funcLuaMenuCommand(C.TEXT, L_TEXT, node, s, idx)
  funcLuaMenuCommand(C.TEXT_VISIBLE, L_TEXT, node, true, idx)
  funcLuaMenuCommand(C.TEXT_VISIBLE, L_TEXT, other, false, idx)
  -- CA.turn: the turn (radians) of the line drawn (a carousel card's name); a pool line drawn turned before is put
  -- straight again when a plain line reuses it
  if (CA.rotated[idx] or 0) ~= (CA.turn or 0) then
    Kit.set(L_TEXT, idx, "rot", VRFW.commands.LAYER_ROTATE, L_TEXT, 0, 0, CA.turn or 0, idx)
    CA.rotated[idx] = CA.turn
  end
  Kit.place(L_TEXT, idx, x - TEXT_DX * scale, y)
end

-- `s` cut into lines of at most `w` px at `scale` (by words)
local function Wrap(s, w, scale)
  local max = math.max(4, math.floor(w / (WRAP_W * scale)))
  local out, cur = {}, ""
  for word in string.gmatch(s, "%S+") do
    local next = cur == "" and word or (cur .. " " .. word)
    if #next > max and cur ~= "" then
      out[#out + 1] = cur
      cur = word
    else
      cur = next
    end
  end
  if cur ~= "" then
    out[#out + 1] = cur
  end
  return out
end

local function Row(i)
  if rows[i] == nil then
    local r = Call(DECL.source, CTX, i)
    rows[i] = type(r) == "table" and r or false
  end
  return rows[i] or nil
end

local function ModelsOf(r)
  local out = {}
  for _, m in ipairs(type(r) == "table" and type(r.models) == "table" and r.models or {}) do
    -- a player card, or a body of its own (chara: a chara_base id, e.g. a figure or a pedestal)
    if type(m) == "table" and ((type(m.card) == "number" and m.card ~= 0) or (type(m.chara) == "number" and m.chara ~= 0)) then
      out[#out + 1] = m
    end
  end
  return out
end

-- A shelf entry's places: {title, info, sub} per model place (docs/framework/pose-row.md §2); {} for a plain entry.
local function PlacesOf(r)
  return type(r) == "table" and type(r.places) == "table" and r.places or {}
end

-- the models of the page shown (DECL.models a page) and the page count
function NP.page_rows(r)
  local all = ModelsOf(r)
  local per = DECL.models
  local pages = math.max(1, math.ceil(#all / per))
  NP.page = math.max(1, math.min(NP.page, pages))
  local out = {}
  for k = (NP.page - 1) * per + 1, math.min(#all, NP.page * per) do
    out[#out + 1] = all[k]
  end
  return out, pages
end

-- the layout of the declaration's style (content\defaults\pose_row.toml [layout] / [layout.<style>])
function NP.layout()
  local L = DECL and DECL.layout or {}
  if DECL and DECL.style == "node_panel" and type(L.node_panel) == "table" then
    return L.node_panel
  end
  if DECL and DECL.style == "shelf" and type(L.shelf) == "table" then
    return L.shelf
  end
  if DECL and DECL.style == "carousel" and type(L.carousel) == "table" then
    return L.carousel
  end
  return L
end

-- name and position of the entry's cards (asked once per card)
local function CardsOf(list)
  local need = {}
  for _, m in ipairs(list) do
    if m.card ~= nil and cards[m.card] == nil then
      need[#need + 1] = m.card
    end
  end
  if #need > 0 then
    local r = Call(C.ROW_CARDS, lang, table.unpack(need))
    for k, c in ipairs(need) do
      local v = type(r) == "table" and r[k] or nil
      cards[c] = type(v) == "table" and v or {name = "", position = 0}
    end
  end
end

local function Owned(card)
  return VRFW.recruit ~= nil and VRFW.recruit.owned(card) > 0
end

local function SlotX(Lo, k)
  return (Lo.slot_x or {})[k] or 960
end

-- Returns a slot's world place from the layout: the model's own `slot` (several models may share one place) raised
-- by its `lift` (metres, e.g. a figure standing on its pedestal).
local function SlotWorld(k)
  local m = wanted[k] or {}
  if DECL.style == "shelf" then
    return SH.world(m)
  end
  if DECL.style == "carousel" then
    return CA.world(m)
  end
  k = Int(m.slot) > 0 and Int(m.slot) or k
  local lift = tonumber(m.lift) or 0
  local Lo, Ca = NP.layout(), DECL.camera or {}
  local mz = Lo.model_z or Ca.model_z or -2.35
  local d = (Ca.eye_z or 12.5) - mz
  local ppm = (Ca.px_per_m_at_1m or 3060) / d
  local sx = SlotX(Lo, k)
  local look = (Ca.look_y or 1.6) + ((Ca.eye_y or 2.25) - (Ca.look_y or 1.6)) * mz / (Ca.eye_z or 12.5)
  return (sx - 960) / ppm, look - ((Lo.feet_y or 668) - 540) / ppm + lift, mz
end

-- The frames the focus rests before the models follow it (layout `settle_frames`; at least the next frame): moving
-- fast past entries builds only the one the focus stops on.
local function Settle()
  return math.max(1, Int((DECL and DECL.layout or {}).settle_frames))
end

-- Shows the focused entry's models in slots first..last (default every slot): a slot whose body changes is released
-- and rebuilt, a body that stays is moved.
local function ApplyModels(first, last)
  local list = (DECL.style == "shelf" and SH.list()) or (DECL.style == "carousel" and CA.list()) or NP.page_rows(Row(focus))
  local moves = DECL.style == "shelf" or DECL.style == "carousel"   -- the same body at another place: moved
  for k = first or 1, last or DECL.models do
    local M = models[k]
    local m = list[k]
    local card = m and (m.card or ("body" .. m.chara)) or nil
    if M ~= nil and shown[k] == card and m ~= nil and moves then
      wanted[k], placed[k] = m, nil   -- the same body at another place of the shelf: moved, not rebuilt
    elseif M ~= nil and shown[k] ~= card then
      if shown[k] ~= nil then
        M.release()
      end
      placed[k] = nil
      shown[k], wanted[k] = card, m
      if m ~= nil and m.card ~= nil then
        M.show(m.card)
      elseif m ~= nil then
        M.show_chara(m.chara)
      end
    end
  end
end

-- Steps every slot shown.
local function ModelStep()
  for k, M in pairs(models) do
    M.step()
    local B = M.build
    if B ~= nil and B.done and M.pend == nil and M.pid ~= nil and placed[k] ~= B then
      placed[k] = B
      local x, y, z = SlotWorld(k)
      VRFW.host.menu_command(C.MODEL_POS, L_MODEL, 0, x, y, z, k - 1)
      VRFW.host.menu_command(C.MODEL_TURN, L_MODEL, 0, false)
      if DECL.style == "shelf" or DECL.style == "carousel" then
        funcLuaMenuCommand(C.LAYER_VISIBLE, L_SHADOW, k - 1, false)   -- no floor shadow on a shelf or a carousel
      end
      Log("slot", k, "card", M.pid, "at", string.format("%.2f %.2f %.2f", x, y, z),
        DECL.style == "shelf" and string.format("(%s col %s h %.3f)", wanted[k] and wanted[k].base and "module" or "place",
          tostring(wanted[k] and wanted[k].col), tonumber(wanted[k] and wanted[k].h) or 0) or "")
    end
  end
end

local function ReleaseModels()
  for k, M in pairs(models) do
    M.release()
    shown[k], placed[k], wanted[k] = nil, nil, nil
  end
end

local function UpdateTitle()
  if DECL ~= nil and DECL.style == "node_panel" then
    -- Over the board the header is off and the title is the title band's (NP.draw).
    funcLuaMenuCommand(C.TEXT, L_HEADER, 1220590795 --[[_text_sub_title02]], "", 0)
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_HEADER, 0, false)
    return
  end
  local title = Kit.text(DECL and DECL.title or 0)
  local sub = HEAD and Str(HEAD.title) or ""
  if DECL ~= nil and (DECL.style == "shelf" or DECL.style == "carousel") then
    sub = Str((Row(focus) or {}).label)   -- the focused place's category
  end
  if sub ~= "" then
    title = title ~= "" and (title .. " · " .. sub) or sub
  end
  if DECL ~= nil and DECL.style == "carousel" and (NP.layout().header or {}).title == false then
    title = ""                             -- layout header.title = false: no title (the top bar's row has the header)
  end
  funcLuaMenuCommand(C.TEXT, L_HEADER, 1220590795 --[[_text_sub_title02]], title, 0)
end

local function UpdateButtonGuide()
  local accept = (DECL ~= nil and DECL.decide ~= 0) and DECL.decide or G_ACCEPT
  local texts, icons, offs, keys = {accept}, {I_ENTER}, {18}, {K_ENTER}
  if DECL ~= nil and DECL.style == "carousel" then
    -- the focused place's `action` takes Accept's label; the header's `action_all` adds Y (docs pose-row.md §3.3)
    local a, all = CA.action(), CA.action_all()
    if a ~= nil and Int(a.label) ~= 0 then
      texts[1] = Int(a.label)
    end
    if all ~= nil and Int(all.label) ~= 0 then
      texts[2], icons[2], offs[2], keys[2] = Int(all.label), I_FUNC3, 36, K_FUNC3
    end
  elseif DECL ~= nil and DECL.team ~= 0 then
    texts[2], icons[2], offs[2], keys[2] = DECL.team, I_FUNC3, 36, K_FUNC3
  end
  CA.guide_shown = CA.guide_key()
  funcLuaMenuCommand(C.GUIDE_SET, MENU, L_BTN_GUIDE, texts, icons, offs, {}, {})
  funcLuaMenuCommand(C.GUIDE_CMD, MENU, L_BTN_GUIDE, keys)
  funcLuaMenuCommand(C.GUIDE_OPT, MENU, L_BTN_GUIDE, false)
end

local function DrawList(Lo)
  local L = Lo.list or {}
  local per = Lo.rows or 10
  local first = math.max(1, math.min(focus - math.floor(per / 2), count - per + 1))
  for k = 0, per - 1 do
    local i = first + k
    local r = i <= count and Row(i) or nil
    if r ~= nil then
      local x, y, w, h = L.x or 60, (L.y or 160) + k * ((L.h or 74) + (L.gap or 8)), L.w or 560, L.h or 74
      local on = i == focus
      Plate(on and "list_row_focus" or "list_row", x, y, w, h)
      local badge = Str(r.tag)
      if badge ~= "" then
        Plate("list_badge", x + 10, y + 12, 50, h - 24)
        Line(badge, x + 16, y + h / 2, 0.55, false)
      end
      Line(Str(r.label), x + 78, y + h * 0.36, 0.95, true)
      Line(Str(r.sub), x + 78, y + h * 0.72, 0.62, true)
      pos[i] = {x = x + w / 2, y = y + h / 2, hw = w / 2, hh = h / 2}
    end
  end
end

-- Draws the entry's panel.
local function DrawPanel(Lo)
  local P = Lo.panel or {}
  Kit.art_quad(L_GROUND, 0, "panel_ground", (P.x or 650) + (P.w or 1220) / 2, (P.y or 160) + (P.h or 800) / 2, P.w or 1220,
    P.h or 800)
  local r = Row(focus)
  if r == nil then
    return
  end
  local ti, inf, hi = Lo.title or {}, Lo.info or {}, Lo.hint or {}
  local p = PlacesOf(r)[place] or r   -- a shelf: the focused place's name and text
  Line(Str(p.title or p.label), ti.x or 686, ti.y or 196, ti.scale or 1.25, false)
  Line(Str(p.info), inf.x or 686, inf.y or 246, inf.scale or 0.8, false)
  Line(Kit.text(DECL.hint), hi.x or 686, hi.y or 928, hi.scale or 0.75, false)
  NP.cards(Lo, (NP.page_rows(r)))
  NP.places(Lo, r)
end

-- A shelf's place plates under the models (layout `place`), the focused one marked, each with its short line.
function NP.places(Lo, r)
  local K = Lo.place or {}
  local w, h, y, scale = K.w or 200, K.h or 44, K.y or 700, K.scale or 0.6
  for k, p in ipairs(PlacesOf(r)) do
    local cx = SlotX(Lo, k)
    Plate(k == place and "place_focus" or "place", cx - w / 2, y, w, h)
    local s = Str(p.sub)
    Line(s, cx - #s * CHAR_W * scale / 2, y + h / 2, scale, true)
  end
end

-- a card under each model of the page shown
function NP.cards(Lo, list)
  CardsOf(list)
  local K = Lo.card or {}
  local cw, ch, cy, bar = K.w or 230, K.h or 196, K.y or 700, K.bar or 6
  for k, m in ipairs(list) do
    if m.card ~= nil then   -- a body of its own has no card
      local cx = SlotX(Lo, k)
      local x = cx - cw / 2
      local c = cards[m.card] or {}
      local p = Int(c.position)
      Plate("card", x, cy, cw, ch)
      Plate("position_" .. (p >= 1 and p <= 4 and p or 1), x, cy, cw, bar)
      Line(c.name or "", x + 12, cy + 26, 0.68, true)
      Plate("position_" .. (p >= 1 and p <= 4 and p or 1), x + 10, cy + 46, 46, 26)
      Line(Kit.text(T.POS[p] or 0), x + 16, cy + 59, 0.5, false)
      local owned = Owned(m.card)
      Plate(owned and "tag_owned" or "tag_new", x + 62, cy + 46, cw - 72, 26)
      Line(owned and (MARK_ON .. Kit.text(DECL.owned)) or Kit.text(DECL.new), x + 72, cy + 59, 0.5, not owned)
      local text = Str(m.text)
      if m.done == true and text ~= "" then
        text = MARK_ON .. text
      end
      local label = text ~= "" and Kit.text(DECL.label or 0) or ""
      local top = cy + 96
      if label ~= "" then
        Line(label, x + 12, top, 0.55, true)
        top = top + 26
      end
      local lines = Wrap(text, cw - 24, 0.55)
      for n = 1, math.min(label ~= "" and 3 or 4, #lines) do
        Line(lines[n], x + 12, top + (n - 1) * 26, 0.55, true)
      end
    end
  end
end

function NP.draw(Lo)
  local function box(t, d) return t or d end
  local r = Row(focus)
  local Ti = box(Lo.title, {})
  Plate("title_band", Ti.x or 40, Ti.y or 42, Ti.w or 890, Ti.h or 70)
  local title = Kit.text(DECL.title)
  local sub = HEAD and Str(HEAD.title) or ""
  if sub ~= "" then title = title ~= "" and (title .. " · " .. sub) or sub end
  Line(title, (Ti.x or 40) + 50, (Ti.y or 42) + (Ti.h or 70) / 2, Ti.scale or 1.15, false)
  local Bn = box(Lo.banner, {})
  Plate("banner", Bn.x or 90, Bn.y or 190, Bn.w or 530, Bn.h or 160)
  Line(Kit.text(DECL.banner), (Bn.x or 90) + 30, (Bn.y or 190) + (Bn.h or 160) - 40, Bn.scale or 1, false)
  if DECL.icon_atlas ~= "" and used.plate < N.PLATE then
    local Ic = box(Bn.icon, {})
    Kit.textured_quad(L_PLATE, used.plate, CRC32(DECL.icon_atlas), CRC32(DECL.icon_sprite), Ic.x or 515, Ic.y or 265, Ic.size or 150,
      Ic.size or 150)
    used.plate = used.plate + 1
  end
  -- Draws the rows.
  local Rw = box(Lo.rows, {})
  local shown, step = Rw.shown or 5, Rw.step or 70
  local first = NP.first or 1
  if focus < first then first = focus end
  if focus > first + shown - 1 then first = focus - shown + 1 end
  first = math.max(1, math.min(first, math.max(1, count - shown + 1)))
  NP.first = first
  for k = 0, shown - 1 do
    local i = first + k
    local e = i <= count and Row(i) or nil
    if e ~= nil then
      local x, y, w, h = Rw.x or 90, (Rw.y or 380) + k * step, Rw.w or 540, Rw.h or 52
      Plate(i == focus and "row_focus" or "row", x, y, w, h)
      Plate("level_circle", x + 12, y + 4, h - 8, h - 8)
      local lv = tostring(Int(e.level))
      Line(lv, x + 12 + (h - 8) / 2 - #lv * CHAR_W * 0.55 / 2, y + h / 2, 0.55, true)
      Line(Str(e.label), x + h + 24, y + h / 2, Rw.scale or 0.85, i ~= focus)
      if e.done == true then
        if art.check ~= nil then
          Plate("check", x + w - 64, y + (h - 44) / 2, 44, 44)
        else
          Line(MARK_ON, x + w - 60, y + h / 2, 0.8, i ~= focus)
        end
      end
      pos[i] = {x = x + w / 2, y = y + h / 2, hw = w / 2, hh = h / 2}
    end
  end
  -- Draws the list's scroll arrows (art roles arrow_up and arrow_down).
  local Ar = box(Lo.arrows, {})
  local aw, ah = Ar.w or 44, Ar.h or 32
  local ax = Ar.x or ((Rw.x or 90) + (Rw.w or 540) - aw - 18)
  if first > 1 then
    Plate("arrow_up", ax, Ar.up_y or ((Rw.y or 380) - ah - 2), aw, ah, C.PLATE_PRIORITY + 1)
  end
  if first + shown - 1 < count then
    Plate("arrow_down", ax, Ar.down_y or ((Rw.y or 380) + (shown - 1) * step + (Rw.h or 52) + 4), aw, ah,
      C.PLATE_PRIORITY + 1)
  end
  local Mo = box(Lo.more, {})
  local more_text = HEAD and Str(HEAD.info) or ""
  if more_text ~= "" then
    Plate("label_plate", (Mo.x or 300) - 20, (Mo.y or 745) - 20, #more_text * CHAR_W * (Mo.scale or 0.6) + 40, 40)
    Line(more_text, Mo.x or 300, Mo.y or 745, Mo.scale or 0.6, false)
  end
  if r == nil then
    return
  end
  -- Draws the lineup of the selected entry.
  NP.lineup(Lo, r)
  if DECL.team ~= 0 then
    local Tm = box(Lo.team, {})
    local tt = Kit.text(DECL.team)
    local tw = #tt * CHAR_W * (Tm.scale or 0.7)
    Plate("button_plate", (Tm.x or 360) - tw / 2 - 30, (Tm.y or 976) - 22, tw + 60, 44)
    Line(tt, (Tm.x or 360) - tw / 2, Tm.y or 976, Tm.scale or 0.7, false)
  end
  -- Draws the side panel.
  local P = box(Lo.panel, {})
  Kit.art_quad(L_GROUND, 0, "side_panel", (P.x or 700) + (P.w or 1130) / 2, (P.y or 165) + (P.h or 770) / 2, P.w or 1130, P.h or 770)
  local Pt, Pi, Pg = box(Lo.panel_title, {}), box(Lo.panel_info, {}), box(Lo.page, {})
  Line(Kit.text(DECL.panel_title), Pt.x or 710, Pt.y or 130, Pt.scale or 1.1, false)
  local info = Str(r.title or r.label)
  local more = Str(r.info)
  Line(more ~= "" and (info .. "   ·   " .. more) or info, Pi.x or 730, Pi.y or 205, Pi.scale or 0.8, false)
  local list, pages = NP.page_rows(r)
  if pages > 1 then
    local ok, ptxt = pcall(string.format, Kit.text(DECL.page), NP.page, pages)
    Line(ok and ptxt or (NP.page .. " / " .. pages), Pg.x or 1650, Pg.y or 205, Pg.scale or 0.7, false)
  end
  NP.player_rows(Lo, list)
end

-- Draws one row per player of the page under the models.
function NP.player_rows(Lo, list)
  CardsOf(list)
  local R = Lo.player_rows or {}
  local x, y0, w, h, step = R.x or 740, R.y or 648, R.w or 1050, R.h or 46, R.step or 54
  local ns, ts, tx = R.name_scale or 0.62, R.text_scale or 0.55, R.text_x or 340
  for k, m in ipairs(list) do
    local y = y0 + (k - 1) * step
    -- A model with no_check = true is only shown.
    local owned = m.no_check ~= true and Owned(m.card)
    Plate(owned and "player_row_off" or "player_row", x, y, w, h)
    if m.no_check ~= true then
      Plate("check_box", x + 14, y + (h - 32) / 2, 32, 32, C.PLATE_PRIORITY + 1)
      if owned or m.done == true then
        Plate("check_mark", x + 10, y + (h - 40) / 2 - 4, 40, 40, C.PLATE_PRIORITY + 2)
      end
    end
    local c = cards[m.card] or {}
    Line(c.name or "", x + 64, y + h / 2, ns, not owned)
    local text = Str(m.text)
    local max = math.max(4, math.floor((w - tx - 20) / (WRAP_W * ts)))
    if #text > max then
      text = string.sub(text, 1, max - 3) .. "..."
    end
    Line(text, x + tx, y + h / 2, ts, not owned)
  end
end

NP.LU = {
  PITCH = {CENTRE_X = 1394, CENTRE_Y = -533, TOP_Y = -296, BOTTOM_Y = -856, TOP_WIDTH = 428, BOTTOM_WIDTH = 588,
    FIELD_TOP_Y = -294, FIELD_HEIGHT = 564},
  FORM = {WIDTH_UNITS = 60, DEPTH_UNITS = 90, BASE_SET = 2, OFFSET_SET = 10, OFFSET_SCALE = 0.85, KEEPER_LIFT = 20},
  FORMATION_INFO = @crc:CMND_GET_SOCCER_FORMATION_INFO@, TEAM_PARAM = 2151743654, TEXT_OF_ID = 297699480, FILL = 2339877830,
  DRAW_PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@, NODE_VISIBLE = 2158717427,
  CHARA_OF_PARAM = 347353059, SPRITE = 558735651,
  PRIORITY_PITCH = 458, PRIORITY_CARD = 459,
  -- The card's pieces that are never shown here.
  HIDE = {2635558741, 69091055, 814224422, 2843821468, 3345942320, 3491095421},
  -- A card drawn from its own sprites when the game's fill refuses it.
  SPRITE_CARD = {TEXTURE = 4225297828, PLATE = 3124533534, PLATE_SLOT = 627420056, FACE = 3220507922,
    FACE_SLOT = 372537510, PLATES = {{16, 570978177}, {32, 3161258530}, {64, 627420056}, {128, 3137420859}},
    -- the large card, the leader frames and the other small pieces off (the template's coach plate among them)
    NODES_OFF = {1517329426, 1387831794, 3417436232, 3662440288, 1260240154, 2423840957, 158445831},
    MESHES_OFF = {2494321055, 775876763, 2197319787, 3491095421, 1910176454, 4283246729, 378264806, 1054577830,
      430313174, 670064111, 1198450632, 3690620419, 3364549413, 55677738, 1107078292, 3639999790, 3899116140,
      3397635553, 570644301, 3137996535}},
  named = {}, logged = {},
}
NP.LU.NAMES = {
  {"text_charaname", "_text_chr01"}, {"locator_base_pos_L", "_pos_base01"}, {"locator_base_pos_S", "_pos_base02"},
  {"numprim_level_L", "num_chr_l01"}, {"numprim_level_S", "num_chr_s01"},
  {"numprim_level_q_L", "num_chr_l01_q"}, {"numprim_level_q_S", "num_chr_s01_q"},
  {"numprim_level_gray_L", "num_chr_l01_gray"}, {"numprim_level_gray_S", "num_chr_s01_gray"},
  {"numprim_level_cap_L", "num_chr_l01_cup"}, {"numprim_level_cap_S", "num_chr_s01_cup"},
  {"numprim_level_basara_L", "num_chr_l01_basara"}, {"numprim_level_basara_S", "num_chr_s01_basara"},
  {"rate_anim_exp", "exp_gauge01"}, {"rate_group_exp", "bar"},
  {"locator_gp_gauge_L", "_pos_gauge_gp_l01"}, {"locator_gp_gauge_S", "_pos_gauge_gp_s01"},
  {"rate_anim_gp", "gp_gauge01"}, {"rate_group_gp", "bar"},
  {"locator_kp_gauge_L", "_pos_gauge_kp_l01"}, {"locator_kp_gauge_S", "_pos_gauge_kp_s01"},
  {"rate_anim_kp", "kp_gauge01"}, {"rate_group_kp", "bar"},
  {"tex_chara_face_L", "icon_chr_dmy_l01"}, {"tex_chara_face_S", "icon_chr_dmy_s01"},
  {"mesh_chara_face_L", "_icon_chr_dmy_l01"}, {"mesh_chara_face_S", "_icon_chr_dmy_s01"},
  {"mesh_icon_element_L", "_icon_chr_type_dmy_l01"}, {"mesh_icon_element_S", "_icon_chr_type_dmy_s01"},
  {"mesh_base_element_L", "_icon_base_l01"}, {"mesh_base_element_S", "_icon_base_s01"},
  {"tex_element_L", "icon_chr_type_dmy_l01"}, {"tex_element_S", "icon_chr_type_dmy_s01"},
  {"tex_file_element", "#/menu/200_icon/15_icon_common/icon_common.g4tx"},
  {"mesh_icon_position_L", "_icon_chr_position_dmy_l01"}, {"mesh_icon_position_S", "_icon_chr_position_dmy_s01"},
  {"tex_position_L", "icon_chr_position_dmy_l01"}, {"tex_position_S", "icon_chr_position_dmy_s01"},
  {"tex_file_position", "#/menu/200_icon/15_icon_common2/<LG>/icon_common2.g4tx"},
  {"tex_file_rarity", "#/menu/102_team/team00/team00_01/<LG>/team00_01.g4tx"},
  {"mesh_base_rarity_L", "_icon_chr_base_l01"}, {"mesh_base_rarity_S", "_icon_chr_base_s01"},
  {"tex_base_rarity_L", "icon_chr_base01_l01"}, {"tex_base_rarity_S", "icon_chr_base01_s01"},
  {"mesh_color_rarity_L", "_icon_chr_dmy_l01"}, {"mesh_color_rarity_S", "_icon_chr_dmy_s01"},
  {"tex_color_rarity_L", "icon_chr_color01_l01"}, {"tex_color_rarity_S", "icon_chr_color01_s01"},
  {"tex_gradation_rarity_L", "icon_chr_gradation_l01"}, {"tex_gradation_rarity_S", "icon_chr_gradation_s01"},
  {"mesh_captain_L", "_icon_captain01"}, {"mesh_captain_S", "_icon_captain02"},
  {"mesh_seasonal_flame_L", "_seasonal_frame_l01"}, {"mesh_seasonal_flame_S", "_seasonal_frame_s01"},
  {"mesh_ai_role_setting_icon_L", "_icon_ai_role_dmy01"}, {"mesh_ai_role_setting_icon_S", "_icon_ai_role_dmy02"},
  {"tex_ai_role_setting_icon_L", "icon_ai_role_dmy01"}, {"tex_ai_role_setting_icon_S", "icon_ai_role_dmy01"},
  {"tex_file_ai_role", "#/menu/200_icon/15_icon_common/<LG>/icon_common.g4tx"},
  {"pos_leader_L", "_pos_leader01"}, {"pos_leader_S", "_pos_leader02"},
  {"pos_gauge_exp_L", "_pos_gauge_exp_l01"}, {"pos_gauge_exp_S", "_pos_gauge_exp_s01"},
  {"hidden_exp_gauge", "true"}, {"material_rarity_color", "rarity_color"},
}

function NP.name_card(slot)
  local U = NP.LU
  if U.named[slot] or MENU_DEF == nil or MENU_DEF.NameSettingBegin == nil then
    return
  end
  U.named[slot] = true
  pcall(function()
    MENU_DEF.NameSettingBegin(L_CARD, slot)
    for _, e in ipairs(U.NAMES) do
      MENU_DEF.AddName(e[1], e[2])
    end
    MENU_DEF.NameSettingEnd()
  end)
end

-- Returns a formation slot's place from the pitch's centre (pitch pixels, y up).
function NP.slot_offset(formation, slot)
  local U = NP.LU
  local G, R = U.PITCH, U.FORM
  local ok, x, _, y = Call(U.FORMATION_INFO, 4, formation, slot, R.BASE_SET)
  if ok ~= true then x, y = 0, 0 end
  x, y = x or 0, y or 0
  local total, above, below = math.abs(G.TOP_Y - G.BOTTOM_Y), math.abs(G.CENTRE_Y - G.TOP_Y), math.abs(G.CENTRE_Y - G.BOTTOM_Y)
  local depth = y / R.DEPTH_UNITS
  local height_here = -y * (total / R.DEPTH_UNITS) + total * 0.5
  local width_here = (G.TOP_WIDTH - G.BOTTOM_WIDTH) * (height_here / total) + G.BOTTOM_WIDTH
  local px, py = x * (width_here / R.WIDTH_UNITS), below - y * (G.BOTTOM_WIDTH / R.WIDTH_UNITS)
  if depth < 0 then
    py = py + total * depth * above / below
  elseif depth > 0 then
    py = py + above * depth * below / (total * 0.5)
  end
  local okO, dx, dy = Call(U.FORMATION_INFO, 4, formation, slot, R.OFFSET_SET)
  if okO == true then
    px, py = px + (dx or 0) * R.OFFSET_SCALE, py + (dy or 0) * R.OFFSET_SCALE
  end
  py = py - below
  local okK, kind = Call(U.FORMATION_INFO, 5, formation, slot)
  if okK == true and kind == 0 then
    py = py + R.KEEPER_LIFT
  end
  return px, py
end

-- Draws a card from its own sprites (the game's fill refused it).
function NP.sprite_card(slot, card, position)
  local S = NP.LU.SPRITE_CARD
  for _, node in ipairs(S.NODES_OFF) do
    funcLuaMenuCommand(NP.LU.NODE_VISIBLE, L_CARD, node, false, slot)
  end
  for _, mesh in ipairs(S.MESHES_OFF) do
    funcLuaMenuCommand(C.MESH_VISIBLE, L_CARD, mesh, false, slot)
  end
  local plate = S.PLATE_SLOT
  for _, e in ipairs(S.PLATES) do
    if math.floor((position or 0) / e[1]) % 2 == 1 then
      plate = e[2]
      break
    end
  end
  funcLuaMenuCommand(NP.LU.SPRITE, L_CARD, S.TEXTURE, plate, S.PLATE_SLOT, 0, slot)
  funcLuaMenuCommand(C.MESH_VISIBLE, L_CARD, S.PLATE, true, slot)
  local chara = Call(NP.LU.CHARA_OF_PARAM, card)
  VRFW.face_icon.request(L_CARD, slot, Int(chara) ~= 0 and chara or card, S.FACE, S.FACE_SLOT,
    { kit = 0, keeper = false, use_args = true })
  funcLuaMenuCommand(C.MESH_VISIBLE, L_CARD, S.FACE, true, slot)
end

function NP.hide_lineup()
  Kit.hide_off_screen(L_PITCH, 0)
  for slot = 0, N.SLOTS - 1 do
    Kit.hide_off_screen(L_CARD, slot)
  end
end

function NP.lineup(Lo, r)
  local U, Lb = NP.LU, Lo.lineup or {}
  local lx, ly, lw, lh = Lb.x or 90, Lb.y or 740, Lb.w or 540, Lb.h or 210
  Plate("lineup_panel", lx, ly, lw, lh)
  local team = Int(r.team)
  local okF, formation = Call(U.TEAM_PARAM, team, 3)
  if team == 0 or okF ~= true or Int(formation) == 0 then
    NP.hide_lineup()
    return
  end
  local okN, name_id = Call(U.FORMATION_INFO, 7, formation)
  local name = okN == true and Call(U.TEXT_OF_ID, name_id) or ""
  name = type(name) == "string" and name or ""
  local ns = Lb.name_scale or 0.7
  local cx = lx + lw / 2
  Line(name, cx - #name * CHAR_W * ns / 2, ly + (Lb.name_y or 20), ns, false)
  -- Draws the pitch.
  local G, sx, sy = U.PITCH, Lb.pitch_scale_x or 0.62, Lb.pitch_scale_y or 0.3
  local pitch_top = ly + (Lb.pitch_top or 42)
  local cy = pitch_top + (G.FIELD_TOP_Y - G.CENTRE_Y) * sy
  Kit.show(L_PITCH, 0)
  Kit.scale(L_PITCH, 0, sx, sy)
  VRFW.host.menu_command(U.DRAW_PRIORITY, L_PITCH, 0, U.PRIORITY_PITCH, true)
  Kit.place(L_PITCH, 0, cx - G.CENTRE_X * sx, cy + G.CENTRE_Y * sy)
  local all = ModelsOf(r)
  local n = math.min(#all, N.SLOTS, Int(r.lineup) > 0 and Int(r.lineup) or DECL.models)
  local cs = Lb.card_scale or 0.36
  local kit = NP.kits and NP.kits[team] or Int(Call(C.TEAM_KIT, team))
  for slot = 0, N.SLOTS - 1 do
    local m = all[slot + 1]
    if slot < n and m ~= nil then
      local okP, position = Call(U.FORMATION_INFO, 6, formation, slot)
      position = okP == true and Int(position) or 0
      NP.name_card(slot)
      Kit.show(L_CARD, slot)
      pcall(SetDisableForceCharaInvalidUseTarget)
      local okF2, filled = VRFW.host.try_menu_command(U.FILL, L_CARD, slot, m.card, true, false, position, 0,
        Int(r.level), false, false, 0, kit)
      if okF2 ~= true or filled ~= true then
        NP.sprite_card(slot, m.card, position)
      end
      if not U.logged[slot .. ":" .. m.card] then
        U.logged[slot .. ":" .. m.card] = true
        Log("lineup card", slot, m.card, "fill", tostring(okF2), tostring(filled), "position", position)
      end
      pcall(SetEnableForceCharaInvalidUseTarget)
      for _, mesh in ipairs(U.HIDE) do
        funcLuaMenuCommand(C.MESH_VISIBLE, L_CARD, mesh, false, slot)
      end
      local rx, ry = NP.slot_offset(formation, slot)
      Kit.scale(L_CARD, slot, cs, cs)
      VRFW.host.menu_command(U.DRAW_PRIORITY, L_CARD, slot, U.PRIORITY_CARD, true)
      Kit.place(L_CARD, slot, cx + rx * sx, cy - ry * sy)
    else
      Kit.hide_off_screen(L_CARD, slot)
    end
  end
end

-- Handles L1 and R1.
function NP.turn(d)
  local _, pages = NP.page_rows(Row(focus))
  local p = NP.page + d
  if p < 1 or p > pages then
    funcLuaCommand(C.SE, SE_NG)
    return
  end
  NP.page = p
  funcLuaCommand(C.SE, SE_OK)
  settle = Settle()
  NP.draw_all()                    -- the cards, the page line and the models of that page together
end

local function HideRest()
  for i = used.plate, used.plate_was - 1 do
    Kit.hide_off_screen(L_PLATE, i)
  end
  for i = used.text, used.text_was - 1 do
    Kit.hide_off_screen(L_TEXT, i)
  end
  used.plate_was, used.text_was = math.max(used.plate, 0), math.max(used.text, 0)
end

local function DrawAll()
  if DECL == nil then
    return
  end
  if DECL.style ~= "node_panel" then
    NP.hide_lineup()
  end
  Kit.begin()
  pos = {}
  used.plate, used.text = 0, 0
  local Lo = NP.layout()
  if DECL.style == "node_panel" then
    NP.draw(Lo)
  elseif DECL.style == "shelf" then
    SH.draw(Lo)
    SH.cursor(Lo)               -- a plate of the pool: drawn before the unused plates are hidden
  elseif DECL.style == "carousel" then
    CA.draw(Lo)
  else
    DrawList(Lo)
    DrawPanel(Lo)
    local cnt = HEAD and Str(HEAD.info) or ""
    local P = Lo.panel or {}
    Line(cnt, (P.x or 650) + (P.w or 1220) - #cnt * CHAR_W * 0.7, 50, 0.7, false)   -- the header's right end
  end
  HideRest()
  if DECL.style ~= "shelf" then
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_CURSOR, 0, false)
  end
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_GUIDE_LINE, 0, false)
end

NP.draw_all = DrawAll

-- The shelf style (docs/framework/pose-row.md §3.2): each entry is a row of one tall shelf, its places side by side
-- across the row; the declaration's `module` (`module_rows` open rows `module_row_height` apart, `module_width` metres
-- wide, `module_places` places a row) stands around the rows built (layout `rows`), which follow the focus.

-- the metres between two places of a row
function SH.pitch()
  return DECL.module_width / math.max(1, DECL.module_places)
end

-- the rows built at once
function SH.rows()
  return math.max(1, math.min(Int(NP.layout().rows), Int(DECL.module_rows)))
end

-- the models each place may use: the slots left after the module, shared by the places of the rows built
function SH.per()
  return math.max(1, math.floor((DECL.models - 1) / (SH.rows() * math.max(1, DECL.module_places))))
end

-- the height on the shelf of row r's floor (row 1 at 0, the next rows below)
function SH.floor(r)
  return -(r - 1) * DECL.module_row_height
end

-- The rows built around the focused row r (as many above as below, kept inside the shelf) and the view's centre on
-- row r itself: the view and the scroll do not depend on how many rows are built.
function SH.frame(r)
  local n = SH.rows()
  SH.first = math.max(1, math.min(r - math.floor((n - 1) / 2), count - n + 1))
  SH.centre = SH.floor(r)
end

-- slot -> model shown: slot 1 the module, the rows built in its middle rows; then each place of the rows built on its
-- own slots (a row keeps its slots while it stays built)
function SH.list()
  local n, per, places = SH.rows(), SH.per(), math.max(1, DECL.module_places)
  local top = math.floor((Int(DECL.module_rows) - n) / 2) + 1    -- the module's row (from its top) of the first row built
  local out = {{chara = DECL.module, base = true,
                h = SH.floor(SH.first) - DECL.module_floor - (Int(DECL.module_rows) - top) * DECL.module_row_height}}
  for r = SH.first, math.min(count, SH.first + n - 1) do
    local all = ModelsOf(Row(r))
    for p = 1, math.min(places, #PlacesOf(Row(r))) do
      local j = 0
      for _, m in ipairs(all) do
        if Int(m.slot) == p and j < per then
          j = j + 1
          out[1 + (((r - 1) % n) * places + p - 1) * per + j] = {chara = m.chara, card = m.card, lift = m.lift,
            col = p, h = SH.floor(r)}
        end
      end
    end
  end
  return out
end

-- the camera's pixels per metre at the shelf's depth and the height its view line has there
function SH.scale()
  local Lo, Ca = NP.layout(), DECL.camera or {}
  local mz = Lo.model_z or Ca.model_z or -2.35
  local ppm = (Ca.px_per_m_at_1m or 3060) / ((Ca.eye_z or 12.5) - mz)
  local look = (Ca.look_y or 1.6) + ((Ca.eye_y or 2.25) - (Ca.look_y or 1.6)) * mz / (Ca.eye_z or 12.5)
  return ppm, look, mz
end

-- the screen x of place p of a row
function SH.place_x(p)
  return (NP.layout().x or 960) + ((p - 0.5) * SH.pitch() - DECL.module_width / 2) * SH.scale()
end

-- the screen y of row r's floor (at the wanted view)
function SH.floor_y(r)
  return (NP.layout().floor_y or 610) - (SH.floor(r) - SH.centre) * SH.scale()
end

-- a shelf model's world place without the inspect offset: the module by its bottom, a place's model on its row's
-- floor (`lift` on top)
function SH.base_world(m)
  local Lo = NP.layout()
  local ppm, look, mz = SH.scale()
  local x = ((Lo.x or 960) - 960) / ppm
  if not m.base then
    x = x + ((tonumber(m.col) or 1) - 0.5) * SH.pitch() - DECL.module_width / 2
  end
  local y = look - ((Lo.floor_y or 610) - 540) / ppm + (tonumber(m.h) or 0) - SH.shown + (tonumber(m.lift) or 0)
  return x, y, mz
end

-- a shelf model's world place: its base place moved by the inspect offset (every model alike: a camera move)
function SH.world(m)
  local x, y, z = SH.base_world(m)
  local Z = SH.zoom
  return x + Z.x * Z.k, y + Z.y * Z.k, z + Z.z * Z.k
end

-- Moves the shown view towards its centre (layout `glide`, the share of the way per frame) and the inspect zoom
-- towards its aim (`inspect.glide`), every placed model with them; turns the inspected place.
function SH.step()
  if SH.turn ~= nil then
    SH.turn.step()
  end
  local Z = SH.zoom
  local d, dk = SH.centre - SH.shown, Z.want - Z.k
  if d == 0 and dk == 0 then
    return
  end
  if d ~= 0 then
    SH.shown = math.abs(d) < 0.002 and SH.centre or SH.shown + d * (NP.layout().glide or 1)
  end
  if dk ~= 0 then
    Z.k = math.abs(dk) < 0.002 and Z.want or Z.k + dk * ((NP.layout().inspect or {}).glide or 1)
  end
  for k in pairs(placed) do
    local x, y, z = SH.world(wanted[k] or {})
    VRFW.host.menu_command(C.MODEL_POS, L_MODEL, 0, x, y, z, k - 1)
  end
end

-- Draws the band under the shelf: its ground (a plate of the normal 2D pass: the background pass of L_GROUND is drawn
-- before the 3D pass, so the shelf's wall would cover it), the focused row's entry label and sub (its category and
-- count), the focused place's name and text, the hint when declared; the hit areas of the focused row's places.
function SH.draw(Lo)
  local P = Lo.panel or {}
  Plate("panel_ground", P.x or 0, P.y or 780, P.w or 1920, P.h or 230)
  local r = Row(focus)
  if r == nil then
    return
  end
  local cur = PlacesOf(r)[place] or {}
  local ca, ti, inf, hi = Lo.category or {}, Lo.title or {}, Lo.info or {}, Lo.hint or {}
  Line(Str(r.label), ca.x or 80, ca.y or 812, ca.scale or 0.7, false)
  Line(Str(cur.title), ti.x or 80, ti.y or 862, ti.scale or 1.25, false)
  SH.progress(Lo, cur.progress)
  local dv = Lo.divider
  if type(dv) == "table" then
    Plate("band_divider", dv.x or 860, dv.y or 800, dv.w or 2, dv.h or 190, C.PLATE_PRIORITY + 1)
  end
  SH.info(inf, Str(cur.info))
  if DECL.hint ~= 0 then
    Line(Kit.text(DECL.hint), hi.x or 80, hi.y or 970, hi.scale or 0.7, false)
  end
  local fy = SH.floor_y(focus)
  local half = SH.pitch() * SH.scale() / 2
  for p = 1, #PlacesOf(r) do
    pos[p] = {x = SH.place_x(p), y = fy - half, hw = half, hh = half}
  end
  local cnt = HEAD and Str(HEAD.info) or ""
  Line(cnt, (P.x or 0) + (P.w or 1920) - 60 - #cnt * CHAR_W * 0.7, 50, 0.7, false)   -- the header's right end
end

-- The focused place's progress (`progress = { label, done, goal }`): its label and «done / goal» (layout `progress`)
-- and a bar under them filled done / goal of its width (layout `bar`); nothing for a place without one.
function SH.progress(Lo, pr)
  if type(pr) ~= "table" or (tonumber(pr.goal) or 0) <= 0 then
    return
  end
  local done, goal = math.max(0, math.floor(tonumber(pr.done) or 0)), math.floor(tonumber(pr.goal))
  local L, B = Lo.progress or {}, Lo.bar or {}
  local label = Str(pr.label)
  local count = string.format("%d / %d", math.min(done, goal), goal)
  Line(label ~= "" and (label .. "   " .. count) or count, L.x or 80, L.y or 925, L.scale or 0.8, false)
  local x, y, w, h = B.x or 80, B.y or 955, B.w or 600, B.h or 10
  Plate("progress_track", x, y, w, h, C.PLATE_PRIORITY + 1)   -- over the band ground
  local fill = math.floor(w * math.min(done, goal) / goal + 0.5)
  if fill > 0 then
    Plate("progress_fill", x, y, fill, h, C.PLATE_PRIORITY + 2)
  end
end

-- The width in px at scale 1 of `s` as the text pool's next line node sets it (the game measures it), else estimated.
function SH.text_width(s)
  if s == "" then
    return 0
  end
  local idx = math.min(used.text, N.TEXT - 1)
  Kit.scale(L_TEXT, idx, 1, 1)
  local ok, w = pcall(funcLuaMenuCommand, C.TEXT_SIZE, L_TEXT, idx, TEXT_ON, s)
  if ok and type(w) == "number" and w > 0 then
    return w
  end
  return #string.gsub(s, "[\128-\191]", "") * CHAR_W
end

-- The focused place's description over the panel's width (layout `info`: from `x`, `width` px wide, `lines` lines
-- `line` px apart at `scale`). One text node squeezes a text wider than its box (`box` px at scale 1), so each line is
-- made of word runs of at most one box, drawn side by side at their measured widths.
function SH.info(inf, text)
  local scale, box = inf.scale or 0.8, (inf.box or 560) * 0.98
  local room = (inf.width or 960) / scale
  local space = math.max(1, SH.text_width("x x") - SH.text_width("xx"))
  local lines, line, run, used_w = {}, {}, "", 0     -- used_w: the line's width without the open run
  local function close_run()
    if run ~= "" then
      local w = SH.text_width(run)
      line[#line + 1] = {text = run, w = w}
      used_w = used_w + w + space
      run = ""
    end
  end
  local function close_line()
    close_run()
    if #line > 0 then
      lines[#lines + 1] = line
    end
    line, used_w = {}, 0
  end
  for word in string.gmatch(text, "%S+") do
    local joined = run == "" and word or (run .. " " .. word)
    local w = SH.text_width(joined)
    if w > box then                        -- the run is full: the word opens the next run of the line
      close_run()
      joined, w = word, SH.text_width(word)
    end
    if used_w + w > room and (run ~= "" or #line > 0) then   -- the line is full: the word opens the next line
      close_line()
      joined = word
    end
    run = joined
  end
  close_line()
  for k, runs in ipairs(lines) do
    if k > (inf.lines or 6) then
      break
    end
    local x, y = inf.x or 900, (inf.y or 812) + (k - 1) * (inf.line or 30)
    for _, r in ipairs(runs) do
      Line(r.text, x, y, scale, false)
      x = x + (r.w + space) * scale
    end
  end
end

-- Shows the game's menu cursor left of the focused place (layout `cursor`: dx px left of the place's centre, dy px
-- above its floor).
function SH.cursor(Lo)
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_CURSOR, 0, false)   -- the cursor layer follows the list's off-screen anchor
  if SH.zoom.want ~= 0 then                -- inspecting: no cursor
    return
  end
  local K = Lo.cursor or {}
  local w, h = K.w or 73, K.h or 82
  local x, y = SH.place_x(place) - (K.dx or 135), SH.floor_y(focus) - (K.dy or 130)
  local idx = used.plate
  Plate("cursor", x - w / 2, y - h / 2, w, h)
  if SH.cursor_logged ~= place * 1000 + focus then
    SH.cursor_logged = place * 1000 + focus
    Log("shelf cursor", string.format("row %d place %d at %.0f %.0f art %s plate %d", focus, place, x, y,
      art.cursor ~= nil and "cur01" or "fallback", idx))
  end
end

-- The shared menu camera's offset at 0 while the shelf is up (on; the place math assumes the plain camera, as the
-- retail shop resets it on open), the offset found put back when it closes (off).
function SH.camera(on)
  if on then
    local oke, has_eye, ex, ey, ez = pcall(VRFW.host.command, VRFW.commands.CAMERA_EYE, MV.CAM)
    local oko, has, ox, oy, oz = pcall(VRFW.host.command, MV.CAM_GET, MV.CAM)
    local moved = oko and has == true
      and ((tonumber(ox) or 0) ~= 0 or (tonumber(oy) or 0) ~= 0 or (tonumber(oz) or 0) ~= 0)
    if moved then
      SH.cam_kept = {ox, oy, oz}
      VRFW.host.command(MV.CAM_OFS, MV.CAM, 0, 0, 0)
    end
    -- One string, since the log keeps only the first eight arguments of a call.
    Log("shelf camera", string.format("eye %s %s %s %s offset %s %s %s %s %s", tostring(oke and has_eye), tostring(ex),
      tostring(ey), tostring(ez), tostring(oko and has), tostring(ox), tostring(oy), tostring(oz),
      moved and "put to 0" or "kept"))
  elseif SH.cam_kept ~= nil then
    local k = SH.cam_kept
    VRFW.host.command(MV.CAM_OFS, MV.CAM, k[1], k[2], k[3])
    Log("shelf camera", "offset put back", tostring(k[1]), tostring(k[2]), tostring(k[3]))
    SH.cam_kept = nil
  end
end

-- Focuses row r of the shelf (no wrap), keeping the place column; the view follows.
function SH.select(r)
  if r < 1 or r > count or r == focus then
    return false
  end
  focus = r
  place = math.max(1, math.min(place, #PlacesOf(Row(r))))
  local first = SH.first
  SH.frame(r)
  if SH.first ~= first then
    settle = Settle()               -- the rows that entered are built once the focus rests
    local list = SH.list()        -- the module (one body) follows at once: the glide moves it
    if wanted[1] ~= nil and list[1] ~= nil then
      wanted[1] = list[1]
    end
  end
  funcLuaCommand(C.SE, SE_OK)
  UpdateTitle()
  DrawAll()
  return true
end

-- The first row of the next (d = 1) or of this / the previous (d = -1) category (a run of rows with the same `label`).
function SH.category(d)
  local function label(i)
    return (Row(i) or {}).label
  end
  local function start(i)
    while i > 1 and label(i - 1) == label(i) do
      i = i - 1
    end
    return i
  end
  local i = focus
  if d > 0 then
    while i <= count and label(i) == label(focus) do
      i = i + 1
    end
  else
    i = start(i)
    if i == focus and i > 1 then
      i = start(i - 1)
    end
  end
  if not SH.select(i) then
    funcLuaCommand(C.SE, SE_NG)
  end
end

-- The engine slots of the focused place's models (its pedestal and figure).
function SH.place_slots()
  local out = {}
  for k, m in pairs(wanted) do
    if not m.base and tonumber(m.col) == place and m.h == SH.floor(focus) then
      out[#out + 1] = k - 1
    end
  end
  table.sort(out)
  return out
end

-- Starts (on) or ends inspecting the focused place: the view moves so the place stands at layout `inspect`
-- (`distance` metres from the camera, its point `height` metres over the floor at screen `x` / `y`) and LEFT / RIGHT /
-- the right stick turn its models (`inspect.turn`); refused (false) for a `locked` place or one not built yet.
function SH.inspect(on)
  local Z = SH.zoom
  if not on then
    funcLuaCommand(C.SE, SE_BACK)
    if SH.turn ~= nil then
      SH.turn.reset()
      SH.turn = nil
    end
    Z.want = 0
    DrawAll()
    return true
  end
  local cur = PlacesOf(Row(focus))[place]
  local slots = SH.place_slots()
  if cur == nil or cur.locked == true or #slots == 0 then
    return false
  end
  local I, Ca = NP.layout().inspect or {}, DECL.camera or {}
  local eye_y, eye_z, look_y = Ca.eye_y or 2.25, Ca.eye_z or 12.5, Ca.look_y or 1.6
  local dist = I.distance or 2.0
  local z2 = eye_z - dist
  local ppm2 = (Ca.px_per_m_at_1m or 3060) / dist
  local y2 = look_y + (eye_y - look_y) * z2 / eye_z - ((I.y or 450) - 540) / ppm2 - (I.height or 0.14)
  local x, y, z = SH.base_world({col = place, h = SH.floor(focus)})
  Z.x, Z.y, Z.z, Z.want = ((I.x or 960) - 960) / ppm2 - x, y2 - y, z2 - z, 1
  local T = I.turn or {}
  SH.turn = VRFW.model_turntable.new(L_MODEL, 0, {speed = T.speed, stick = T.stick, dead = T.dead,
    left = VRFW.keys.LEFT, right = VRFW.keys.RIGHT, slots = slots})
  funcLuaCommand(C.SE, SE_DECIDE)
  Log("inspect", DECL.key, focus, place)
  DrawAll()
  return true
end

-- Opens the shelf on row `focus`.
function SH.open()
  SH.first = focus
  SH.frame(focus)
  SH.shown = SH.centre
  local Lo, Ca = NP.layout(), DECL.camera or {}
  local ppm, look, mz = SH.scale()
  Log("shelf open", string.format("module body %d width %.3f rows %d x %.3f floor %.3f places %d slots %d",
    Int(DECL.module), DECL.module_width, Int(DECL.module_rows),
    DECL.module_row_height, DECL.module_floor, Int(DECL.module_places), Int(DECL.models)))
  Log("shelf view", string.format("model_z %.2f px/m %.1f look %.2f eye %.2f %.2f x %d floor_y %d rows built %d",
    mz, ppm, look, Ca.eye_y or 2.25, Ca.eye_z or 12.5, Lo.x or 960, Lo.floor_y or 610, SH.rows()))
  SH.camera(true)
end

-- The carousel style (docs/framework/pose-row.md §3.3): each entry is a tall card of one row of cards scrolled
-- sideways (its `label` written up the card, its icon `icon_atlas` / `icon_sprite`, its `sub` count); the focused card
-- opens a panel at its right with the entry's places in `grid.rows` rows of figures, more columns scrolled inside; a
-- band under them shows the focused place. Layout `[defaults.pose_row.layout.carousel]` of mods/VRFW/options.toml.

-- the grid of the panel: columns shown, rows, and the columns the focused entry fills
function CA.grid()
  local G = NP.layout().grid or {}
  local cols, rows = math.max(1, Int(G.columns or 5)), math.max(1, Int(G.rows or 2))
  return cols, rows, math.max(1, math.ceil(#PlacesOf(Row(focus)) / rows)), G
end

-- place p's column and row (the places fill each column top to bottom, the columns left to right)
function CA.cell(p)
  local _, rows = CA.grid()
  return math.floor((p - 1) / rows) + 1, (p - 1) % rows + 1
end

-- the card row's scroll (px) that keeps `lead` cards before the focused one, never past the row's end
function CA.want()
  local K, P = NP.layout().cards or {}, NP.layout().panel or {}
  local step = (K.w or 130) + (K.gap or 14)
  local want = math.max(0, (focus - 1 - Int(K.lead or 1)) * step)
  local row = count * step + (P.w or 1140) + (K.gap or 14)
  local room = 1920 - 2 * (K.x or 60)
  return math.min(want, math.max(0, row - room))
end

-- the screen x of card k at scroll `scroll`: the cards after the focused one stand past its panel
function CA.card_x(k, scroll)
  local K, P = NP.layout().cards or {}, NP.layout().panel or {}
  local x = (K.x or 60) + (k - 1) * ((K.w or 130) + (K.gap or 14)) - scroll
  if k > focus then
    x = x + (P.w or 1140) + (K.gap or 14)
  end
  return x
end

-- the top-left screen px of place p's cell at scroll `scroll` (its column inside the panel's window)
function CA.cell_xy(p, scroll)
  local K = NP.layout().cards or {}
  local col, row = CA.cell(p)
  local cw, ch, gap = CA.cell_size()
  local x = CA.card_x(focus, scroll) + (K.w or 130) + gap + (col - CA.col0) * (cw + gap)
  local y = (K.y or 140) + gap + (row - 1) * (ch + gap)
  return x, y
end

-- a cell's width and height and the gap: `grid.gap` between the cells and around them, the cells sharing the rest of
-- the panel (its width, the cards' height) evenly
function CA.cell_size()
  local K, P = NP.layout().cards or {}, NP.layout().panel or {}
  local cols, rows, _, G = CA.grid()
  local gap = G.gap or 16
  return ((P.w or 1140) - (cols + 1) * gap) / cols, ((K.h or 560) - (rows + 1) * gap) / rows, gap
end

-- slot -> model shown: each place of the panel's window on its own slots (a column keeps its slots while it stays
-- shown), then the focused place's models in the band (layout info `models`, the last slots)
-- The band's slot count (layout info `models`, the last slots).
function CA.band_slots()
  return math.max(0, Int((NP.layout().info or {}).models or 2))
end

function CA.list()
  local cols, rows, _, G = CA.grid()
  local I = NP.layout().info or {}
  local reserve = CA.band_slots()
  local per = math.max(1, math.floor((DECL.models - reserve) / (cols * rows)))
  local all = ModelsOf(Row(focus))
  local out = {}
  local scroll = CA.want()
  for p = 1, #PlacesOf(Row(focus)) do
    local col, row = CA.cell(p)
    if col >= CA.col0 and col < CA.col0 + cols then
      local x, y = CA.cell_xy(p, scroll)
      local j = 0
      for _, m in ipairs(all) do
        if Int(m.slot) == p and j < per then
          j = j + 1
          out[(((col - 1) % cols) * rows + row - 1) * per + j] = {chara = m.chara, card = m.card, lift = m.lift,
            sx = x + CA.cell_size() / 2, fy = y + (G.floor_dy or 232), col = col, z = G.model_z}
        end
      end
    end
  end
  local F = I.figure or {}
  local j = 0
  for _, m in ipairs(all) do
    if Int(m.slot) == place and j < reserve then
      j = j + 1
      out[DECL.models - reserve + j] = {chara = m.chara, card = m.card, lift = m.lift, sx = F.x or 200,
        fy = F.floor_y or 1000, col = 0}
    end
  end
  return out
end

-- a carousel model's world place: its screen px (`sx`, the floor `fy`) at its depth (`z`: a cell's figures stand at
-- layout grid `model_z`, smaller on screen; else the layout's `model_z`), `lift` on top
function CA.world(m)
  local ppm, look, mz = CA.scale_at(tonumber(m.z))
  return ((tonumber(m.sx) or 960) - 960) / ppm, look - ((tonumber(m.fy) or 540) - 540) / ppm + (tonumber(m.lift) or 0), mz
end

-- the camera's pixels per metre at depth `z` (nil: the layout's `model_z`) and the height its view line has there
function CA.scale_at(z)
  if z == nil then
    return SH.scale()
  end
  local Ca = DECL.camera or {}
  local ppm = (Ca.px_per_m_at_1m or 3060) / ((Ca.eye_z or 12.5) - z)
  local look = (Ca.look_y or 1.6) + ((Ca.eye_y or 2.25) - (Ca.look_y or 1.6)) * z / (Ca.eye_z or 12.5)
  return ppm, look, z
end

-- One of the background pass grounds (under the models): instance i of art `role` at priority `priority`.
function CA.ground(i, role, x, y, w, h, priority)
  Kit.art_quad(L_GROUND, i, role, x + w / 2, y + h / 2, w, h)
  VRFW.host.menu_command(C.DRAW_PRIORITY, L_GROUND, i, priority, true)
end

-- A text line centred on x.
function CA.centred(s, x, y, scale, dark)
  if s ~= "" then
    Line(s, x - SH.text_width(s) * scale / 2, y, scale, dark)
  end
end

-- A text line turned by layout `angle` degrees (a card's name written along the card), its start at x, y: the line
-- node starts TEXT_DX px right of its origin, so the origin goes back along the turned line.
function CA.turned(s, x, y, scale, angle, dark)
  if s == "" then
    return
  end
  local a = math.rad(angle or -90)
  local d = TEXT_DX * scale
  CA.turn = a
  -- Line puts its origin TEXT_DX * scale left of the x it gets: hand it the turned origin moved back by that much
  Line(s, x - d * math.cos(a) + d, y + d * math.sin(a), scale, dark)
  CA.turn = nil
end

-- The art role of entry k's icon (its atlas loaded on demand), nil for an entry without one.
function CA.icon_role(k, r)
  if type(r.icon_atlas) ~= "string" or r.icon_atlas == "" or type(r.icon_sprite) ~= "string" or r.icon_sprite == "" then
    return nil
  end
  local role = "carousel_icon_" .. k
  if art[role] == nil then
    art[role] = {atlas = r.icon_atlas, crc = CRC32(r.icon_sprite), res = false}
    Kit.texture(r.icon_atlas)
  end
  return role
end

-- The cards, the focused card's panel with its figures (a locked place: the lock and «???»), the band.
function CA.draw(Lo)
  local K, P, G = Lo.cards or {}, Lo.panel or {}, Lo.grid or {}
  local B = Lo.backdrop or {}
  CA.ground(0, "backdrop", B.x or 0, B.y or 0, B.w or 1920, B.h or 1080, B.priority or 452)
  local w, h, y = K.w or 130, K.h or 560, K.y or 140
  local Ic, Na, Co, Ky = K.icon or {}, K.name or {}, K.count or {}, K.keys
  for k = 1, count do
    local x = CA.card_x(k, CA.shown)
    local r = Row(k)
    if r ~= nil and x + w > 0 and x < 1920 then
      local on = k == focus
      Plate(on and "card_focus" or "card", x, y, w, h)
      local role = CA.icon_role(k, r)
      if role ~= nil then                  -- `width` of the card's width, centred, `dy` px under its top
        local size = math.floor(w * (Ic.width or 0.6))
        Plate(role, x + (w - size) / 2, y + (Ic.dy or 30), size, size, C.PLATE_PRIORITY + 1)
      end
      CA.turned(Str(r.label), x + w / 2, y + (Na.dy or 150), Na.scale or 0.85, Na.angle, K.dark_text == true)
      CA.centred(Str(r.sub), x + w / 2, y + (Co.dy or 455), Co.scale or 0.7, K.dark_text == true)
      if Ky ~= nil and (k == focus - 1 or k == focus + 1) then   -- the card L1 / R1 goes to: its key
        CA.centred(Str(k < focus and Ky.previous or Ky.next), x + w / 2, y + (Ky.dy or 532), Ky.scale or 0.9, false)
      end
    end
  end
  local r = Row(focus)
  if r == nil then
    return
  end
  local px = CA.card_x(focus, CA.shown) + w
  CA.ground(1, "panel_ground", px, y, P.w or 1140, h, P.priority or 453)
  local cols, _, ncols = CA.grid()
  local places = PlacesOf(r)
  CA.cells(Lo, places)
  local A = Lo.arrows or {}
  if CA.col0 > 1 then
    Line(A.left or "<", px + (A.dx or 6), y + h / 2, A.scale or 1.0, false)
  end
  if CA.col0 + cols - 1 < ncols then
    Line(A.right or ">", px + (P.w or 1140) - (A.dx or 6) - 20, y + h / 2, A.scale or 1.0, false)
  end
  CA.band(Lo, places[place] or {})
  local cnt = HEAD and (Lo.header or {}).count ~= false and Str(HEAD.info) or ""
  Line(cnt, 1860 - SH.text_width(cnt) * 0.7, 50, 0.7, false)   -- the header's right end: earned / total of all
end

-- The cells of the panel's window, every slot alike (layout `grid`): a ground of the border's colour (`cell_border`)
-- with the fill inset `border` px over it (`cell`, a slot with a place `cell_filled`); the focused place's cell gets
-- an outline `glow` px wide under it (`cell_glow`) and the game's cursor; an earned place its name under its figure, a
-- locked one the lock (`grid.lock`) and «???» (`grid.unknown`) only when the layout declares them.
function CA.cells(Lo, places)
  local G = Lo.grid or {}
  local cols, rows = CA.grid()
  local cw, ch = CA.cell_size()
  local b, glow = G.border or 2, G.glow or 4
  local Lk, Un, Nm = G.lock, G.unknown, G.name or {}
  local ground = 4
  for c = CA.col0, CA.col0 + cols - 1 do
    for row = 1, rows do
      local p = (c - 1) * rows + row
      local pl = places[p]
      local cx, cy = CA.cell_xy(p, CA.shown)
      local act = pl ~= nil and type(pl.action) == "table" and pl.action or nil
      if ground + 1 < N.GROUND then
        CA.ground(ground, act ~= nil and "action_border" or "cell_border", cx, cy, cw, ch, G.priority or 455)
        CA.ground(ground + 1, pl ~= nil and "cell_filled" or "cell", cx + b, cy + b, cw - 2 * b, ch - 2 * b,
          (G.priority or 455) + 1)
        ground = ground + 2
      end
      if pl ~= nil then
        pos[p] = {x = cx + cw / 2, y = cy + ch / 2, hw = cw / 2, hh = ch / 2}
        if pl.locked == true then          -- a locked place's marks, only when the layout declares them
          if type(Lk) == "table" then
            local size = Lk.size or 84
            Plate("lock", cx + (cw - size) / 2, cy + (Lk.dy or 70), size, size)
          end
          if type(Un) == "table" then
            CA.centred("???", cx + cw / 2, cy + (Un.dy or 190), Un.scale or 0.8, false)
          end
        elseif act ~= nil and Int(act.badge) ~= 0 then   -- its action's mark on the plate (art `action_plate`, dark text)
          CA.name_plate(Str(act.badge), cx + b, cy + ch - b, cw - 2 * b, Nm, "action_plate", true)
        else
          CA.name_plate(Str(pl.title), cx + b, cy + ch - b, cw - 2 * b, Nm)
        end
        if p == place then
          CA.ground(2, "cell_glow", cx - glow, cy - glow, cw + 2 * glow, ch + 2 * glow, (G.priority or 455) - 1)
          CA.cursor(Lo.cursor or {}, cx, cy + ch / 2)
        end
      end
    end
  end
end

-- The game's menu cursor left of the focused cell, outside it as the retail list cursors (layout `cursor`: its right
-- edge `dx` px left of the cell's left edge `x`, its centre `dy` px under the cell's centre `y`, w x h px).
function CA.cursor(U, x, y)
  local w, h = U.w or 40, U.h or 46
  Plate("cursor", x - (U.dx or 0) - w, y + (U.dy or 0) - h / 2, w, h)
end

-- `s` with its last UTF-8 letter taken off
local function DropLast(s)
  return (s:gsub("[%z\1-\127\194-\244][\128-\191]*$", ""))
end

-- An earned place's name on its plate (art `cell_name`) along the cell's bottom inside its border: the plate `w` px
-- wide from `x`, its bottom at `bottom`, layout grid `name.band` px tall; the name centred on it, `pad` px from its
-- ends, at `scale` or shrunk to fit down to `min_scale`, past that cut and ended with `ellipsis`. `role` / `dark`: another
-- plate (a place's action mark) and dark text.
function CA.name_plate(s, x, bottom, w, Nm, role, dark)
  if s == "" then
    return
  end
  local band, pad = Nm.band or 38, Nm.pad or 10
  local room = math.max(1, w - 2 * pad)
  Plate(role or "cell_name", x, bottom - band, w, band)
  local w1 = SH.text_width(s)
  local scale = math.min(Nm.scale or 0.55, room / math.max(1, w1))
  local least = Nm.min_scale or scale
  if scale < least then
    scale = least
    local tail = Nm.ellipsis or "..."
    local cut = s
    while cut ~= "" and SH.text_width(cut .. tail) * scale > room do
      cut = DropLast(cut)
    end
    s = cut .. tail
  end
  CA.centred(s, x + w / 2, bottom - band / 2, scale, dark == true)
end

-- The band under the cards: the focused place's figure (its models, CA.list) or the lock, its grade, name, text, progress
-- bar, reward and the day it was earned.
function CA.band(Lo, cur)
  local I = Lo.info or {}
  CA.ground(3, "info_ground", I.x or 60, I.y or 730, I.w or 1800, I.h or 300, I.priority or 453)
  if cur.locked == true and type(I.lock) == "table" then   -- the lock only when the layout declares it
    local L = I.lock
    local size = L.size or 120
    Plate("lock", (L.x or 200) - size / 2, (L.y or 880) - size / 2, size, size)
  end
  local Ti, Eo = I.title or {}, I.earned_on or {}
  if type(I.grade) == "table" then           -- the grade letter, only when the layout declares it
    Line(Str(cur.grade), I.grade.x or 360, I.grade.y or 765, I.grade.scale or 1.4, false)
  end
  Line(Str(cur.title), Ti.x or 360, Ti.y or 765, Ti.scale or 1.2, false)
  SH.info(I.description or {}, Str(cur.info))
  SH.progress(I, cur.progress)
  CA.rewards(I.rewards or {}, cur)
  CA.action_badge((Lo.action or {}).badge, cur)
  Line(Str(cur.earned_on), Eo.x or 1260, Eo.y or 960, Eo.scale or 0.8, false)
end

-- The focused place's action mark in the band (layout `action.badge = { x, y, w, h, scale }`, only when declared): a
-- plate of art `action_plate`, the place's `action.badge` text dark and centred on it.
function CA.action_badge(Bd, cur)
  local a = type(cur.action) == "table" and cur.action or nil
  if type(Bd) ~= "table" or a == nil or Int(a.badge) == 0 then
    return
  end
  local x, y, w, h = Bd.x or 1500, Bd.y or 750, Bd.w or 300, Bd.h or 40
  Plate("action_plate", x, y, w, h)
  CA.centred(Str(a.badge), x + w / 2, y + h / 2, Bd.scale or 0.7, true)
end

-- The focused place's `action` ({ command, arg, label, badge }), nil when it has none.
function CA.action()
  local a = (PlacesOf(Row(focus))[place] or {}).action
  return type(a) == "table" and type(a.command) == "number" and a or nil
end

-- The header's `action_all` ({ command, label }: Y), nil when it has none.
function CA.action_all()
  local a = type(HEAD) == "table" and HEAD.action_all or nil
  return type(a) == "table" and type(a.command) == "number" and a or nil
end

-- What the button guide shows for the carousel's actions (UpdateButtonGuide resends the guide when it changes).
function CA.guide_key()
  if DECL == nil or DECL.style ~= "carousel" then
    return ""
  end
  local a, all = CA.action(), CA.action_all()
  return tostring(a and Int(a.label) or 0) .. ":" .. tostring(all and Int(all.label) or 0)
end

-- Resends the button guide when the focused place's action or the header's changed.
function CA.guide()
  if CA.guide_key() ~= CA.guide_shown then
    UpdateButtonGuide()
  end
end

-- Runs action `a` (`command` with its `arg`): done (true or a count above 0) plays the layout's `action.sound`, reads
-- the source again (the entries and the header) and redraws; refused plays the buzzer.
function CA.run(a, what)
  if a == nil then
    return false
  end
  local done
  if a.arg ~= nil then
    done = Call(a.command, a.arg)
  else
    done = Call(a.command)
  end
  if done ~= true and not (type(done) == "number" and done > 0) then
    funcLuaCommand(C.SE, SE_NG)
    Log("action refused", DECL.key, what, tostring(a.arg or ""))
    return false
  end
  local sound = (NP.layout().action or {}).sound
  funcLuaCommand(C.SE, type(sound) == "string" and CRC32(sound) or SE_DECIDE)
  Log("action", DECL.key, what, tostring(a.arg or ""), tostring(done))
  CA.refresh()
  return true
end

-- Reads the source again after an action: every entry and the header (their count kept), then the guide and the screen.
function CA.refresh()
  rows = {}
  local head = Call(DECL.source, CTX, 0)
  if type(head) == "table" then
    HEAD = head
  end
  UpdateButtonGuide()
  DrawAll()
end

-- What the focused place gives (`rewards = { label, { item = <name>, count }, … }`) as a grid (layout info
-- `rewards`): the label, then `columns` cells `cell_w` x `cell_h` px, each an `icon` px picture centred in it (an item's
-- own icon, the texture named like the item in `atlas`) and «x<amount>» centred `amount.dy` px under the icon's top.
function CA.rewards(Rw, cur)
  local list = type(cur.rewards) == "table" and cur.rewards or {}
  if #list == 0 or type(Rw.atlas) ~= "string" then
    return
  end
  local x0, y0 = Rw.x or 1260, Rw.y or 770
  local L, Am = Rw.label or {}, Rw.amount or {}
  Line(Str(list.label), x0, y0, L.scale or 0.8, false)
  local cols, cw, ch, size = math.max(1, Int(Rw.columns or 4)), Rw.cell_w or 120, Rw.cell_h or 110, Rw.icon or 64
  for k, r in ipairs(list) do
    if type(r.item) == "string" then
      local x = x0 + ((k - 1) % cols) * cw
      local y = y0 + (L.dy or 34) + math.floor((k - 1) / cols) * ch
      local role = "reward_item_" .. r.item
      if art[role] == nil then
        art[role] = {atlas = Rw.atlas, crc = CRC32(r.item), res = false}
        Kit.texture(Rw.atlas)
      end
      Plate(role, x + (cw - size) / 2, y, size, size)
      CA.centred("x" .. tostring(Int(r.count)), x + cw / 2, y + (Am.dy or size + 18), Am.scale or 0.7, false)
    end
  end
end

-- Glides the card row towards its scroll (layout cards `glide`, the share of the way per frame), redrawn while it moves.
function CA.step()
  local d = CA.want() - CA.shown
  if d == 0 then
    return
  end
  CA.shown = math.abs(d) < 1 and CA.want() or CA.shown + d * ((NP.layout().cards or {}).glide or 1)
  DrawAll()
end

-- The band's slots follow the focused place: at once, or once it rests layout `info.settle_frames` frames (the
-- panel's cells keep their bodies; only the band's pedestal and figure change).
function CA.follow_band()
  local wait = Int((NP.layout().info or {}).settle_frames)
  if wait > 0 then
    band_settle = wait
    return
  end
  band_settle = nil
  ApplyModels(DECL.models - CA.band_slots() + 1, DECL.models)
end

-- Focuses place p of the focused entry (no wrap), the panel's window scrolled to its column; the band follows at once
-- (CA.follow_band), the columns that scrolled in once the focus rests.
function CA.focus_place(p)
  if p < 1 or p > #PlacesOf(Row(focus)) or p == place then
    return false
  end
  place = p
  local cols = CA.grid()
  local col = CA.cell(p)
  local col0 = CA.col0
  if col < CA.col0 then
    CA.col0 = col
  elseif col >= CA.col0 + cols then
    CA.col0 = col - cols + 1
  end
  if CA.col0 ~= col0 then
    settle = Settle()
  end
  CA.follow_band()
  funcLuaCommand(C.SE, SE_OK)
  DrawAll()
  CA.guide()
  return true
end

-- Focuses entry `i`, on its first place (`last`: its last one); the card row glides there.
function CA.select(i, last)
  if i < 1 or i > count or i == focus then
    funcLuaCommand(C.SE, SE_NG)
    return false
  end
  focus = i
  local n = #PlacesOf(Row(i))
  place = last and math.max(1, n) or 1
  local cols, _, ncols = CA.grid()
  CA.col0 = last and math.max(1, ncols - cols + 1) or 1
  settle = Settle()
  funcLuaCommand(C.SE, SE_OK)
  UpdateTitle()
  DrawAll()
  CA.guide()
  return true
end

-- The previous (d = -1) or next (d = 1) entry (L1 / R1, the wheel).
function CA.category(d)
  return CA.select(focus + (d < 0 and -1 or 1), false)
end

-- LEFT / RIGHT (dx) along the columns, UP / DOWN (dy) along the rows of the column: the d-pad and the left stick stay
-- in the focused entry (past its first / last column or row: the buzzer; columns past the panel's window scroll it, the
-- panel's pages). The entries change with L1 / R1 only (CA.category).
function CA.move(dx, dy)
  local _, rows, ncols = CA.grid()
  local col, row = CA.cell(place)
  local n = #PlacesOf(Row(focus))
  if dy ~= 0 then
    local r = row + dy
    if r < 1 or r > rows or (col - 1) * rows + r > n then
      funcLuaCommand(C.SE, SE_NG)
      return false
    end
    return CA.focus_place((col - 1) * rows + r)
  end
  local c = col + dx
  if c < 1 or c > ncols then
    funcLuaCommand(C.SE, SE_NG)
    return false
  end
  return CA.focus_place(math.min(n, (c - 1) * rows + row))
end

-- Opens the carousel on entry `focus`, the row already at its scroll.
function CA.open()
  CA.col0 = 1
  CA.shown = CA.want()
  local Lo = NP.layout()
  local ppm, look, mz = SH.scale()
  local cols, rows = CA.grid()
  Log("carousel open", string.format("entries %d model_z %.2f px/m %.1f look %.2f grid %d x %d slots %d", count, mz, ppm,
    look, cols, rows, Int(DECL.models)))
  if Lo.grid == nil then
    Log("carousel", "no [layout.carousel] grid: defaults used")
  end
  SH.camera(true)
end

local function Select(i)
  if i < 1 or i > count or i == focus then
    return false
  end
  focus = i
  NP.page = 1
  place = math.max(1, math.min(place, #PlacesOf(Row(i))))
  funcLuaCommand(C.SE, SE_OK)
  settle = Settle()
  DrawAll()
  return true
end

-- Moves the focus `d` places along a shelf entry (no wrap); the models stay, only the panel and the marker change.
local function SelectPlace(d)
  local p = place + d
  if p < 1 or p > #PlacesOf(Row(focus)) then
    return false
  end
  place = p
  funcLuaCommand(C.SE, SE_OK)
  DrawAll()
  return true
end

-- every model freed (a load under way finishes first) and the renderer past their last frames
local function ModelsReleased()
  for _, M in pairs(models) do
    if not M.released() then
      return false
    end
  end
  return true
end

-- Closes the screen with `result` once its models are freed (CloseStep).
local function Leave(result)
  ready = false
  ReleaseModels()
  closing = {result = result, frames = 0}
  Log("close", DECL and DECL.key or "", "result", result, "models freed", tostring(ModelsReleased()))
end

-- A screen that is its own scene leaves to the title: the screen fades to black once its models are freed, then the
-- game resets to the title, which focuses the button that opened the scene again.
local function LeaveScene(c, freed)
  if not c.fading then
    if not freed then
      Log("close", "models still held after", c.frames, "frames: leaving anyway")
    end
    SH.camera(false)
    VRFW.host.menu_command(C.FREE_CURSOR, true, false, true)   -- as the retail market leaves it
    c.fading = true
    VRFW.reset.fade(true)
    return
  end
  if funcLuaCommand(C.FADE_DONE) ~= true then
    return
  end
  closing = nil
  Log("closed", DECL and DECL.key or "", "scene left after", c.frames, "frames: back to the title")
  VRFW.reset.to_title()
end

local function CloseStep()
  local c = closing
  for _, M in pairs(models) do
    M.step()
  end
  local freed = ModelsReleased()
  if not freed and c.frames < CLOSE_WAIT_MAX then
    c.frames = c.frames + 1
    return
  end
  if scene then
    LeaveScene(c, freed)
    return
  end
  closing = nil
  if not freed then
    Log("close", "models still held after", c.frames, "frames: closing anyway")
  end
  VRFW.host.menu_command(C.FREE_CURSOR, true, false, true)
  SH.camera(false)
  VRFW.param.clear(KEY_RESULT)
  VRFW.param.set(KEY_RESULT, c.result)
  VRFW.param.clear(KEY_FOCUS)
  VRFW.param.set(KEY_FOCUS, focus)
  funcLuaCommand(C.CLOSE_MENU, MENU)
  Log("closed", DECL and DECL.key or "", "after", c.frames, "frames")
end

local function Decide()
  if DECL.style == "carousel" then       -- a carousel: Accept runs the focused place's `action`, else does nothing
    CA.run(CA.action(), "place")
    return
  end
  if DECL.style == "shelf" then          -- a shelf: A inspects the focused place (nothing while inspecting)
    if SH.zoom.want == 0 and not SH.inspect(true) then
      funcLuaCommand(C.SE, SE_NG)
    end
    return
  end
  local r = Row(focus)
  if r == nil or r.locked == true then
    funcLuaCommand(C.SE, SE_NG)
    return
  end
  funcLuaCommand(C.SE, SE_DECIDE)
  Log("pick", DECL.key, focus)
  Leave(focus)
end

local function Back()
  if DECL ~= nil and DECL.style == "shelf" and SH.zoom.want ~= 0 then   -- inspecting: back to the shelf
    SH.inspect(false)
    return
  end
  funcLuaCommand(C.SE, SE_BACK)
  Log("back", DECL and DECL.key or "")
  Leave(0)
end

-- The keys read from the polled pad for a press that no callback reported.
-- Filled on the first poll: the menu chunk never reads VRFW while it loads.
local NAV_KEYS = nil
local REPEATING_KEYS = {UP = true, DOWN = true}

local function Act(name)
  if DECL ~= nil and DECL.style == "carousel" and (name == "UP" or name == "DOWN") then
    Ptr.key_step()
    CA.move(0, name == "UP" and -1 or 1)
  elseif DECL ~= nil and DECL.style == "shelf" and (name == "UP" or name == "DOWN") then
    if SH.zoom.want ~= 0 then
      return
    end
    Ptr.key_step()
    SH.select(focus + (name == "UP" and -1 or 1))
  elseif name == "UP" then
    Ptr.key_step()
    Select(focus - 1)
  elseif name == "DOWN" then
    Ptr.key_step()
    Select(focus + 1)
  elseif name == "ENTER" then
    Decide()
  elseif name == "BACK" then
    Back()
  end
end

local function PollPointer()
  local ev = Kit.poll_pointer(pos)
  if vrfw_co ~= nil or not ready or open_guard > 0 then
    return
  end
  -- a shelf or a carousel: the hit areas are the focused entry's places
  local shelf = DECL ~= nil and (DECL.style == "shelf" or DECL.style == "carousel")
  if shelf and SH.zoom.want ~= 0 then
    return
  end
  local at = shelf and place or focus
  local function pick(i)
    if DECL.style == "carousel" then
      return CA.focus_place(i)
    end
    if shelf then
      return SelectPlace(i - place)
    end
    return Select(i)
  end
  if type(ev.hover) == "number" and ev.hover ~= at then
    pick(ev.hover)
  end
  if type(ev.click) == "number" then
    Kit.key_reported("ENTER")
    pick(ev.click)
    Decide()
  elseif type(ev.wheel) == "number" then
    if DECL.style == "carousel" then
      CA.category(ev.wheel)
    elseif shelf then
      SH.select(focus + ev.wheel)
    else
      Select(focus + ev.wheel)
    end
  end
end

-- The top bar's gate on this screen (the host rule `gate` a mod declares for vrfw_pose_row_menu, BasicQOL's
-- Interface/Menus/top_bar.toml; docs/framework/top-bar.md §3): the shortcut row shows while a declaration whose style's layout
-- says `top_bar = true` is open (the carousel), not on the board's node panel or a child list. OnInit sets it as
-- VRFW.pose_row.top_bar_shown.
local function TopBarShown()
  return DECL ~= nil and ready and closing == nil and NP.layout().top_bar == true
end

function OnInit()
  Log = VRFW.logger.new("pose_row")
  VRFW.pose_row.top_bar_shown = TopBarShown
  art = VRFW.screen_art.get(ART_SCREEN)
  Kit = VRFW.screen_kit.new({log = Log, art = art, fallback = FALLBACK, fallback_any = FALLBACK_ANY})
  Ptr = Kit.pointer()
  VRFW.param.clear(KEY_RESULT)
  for _, path in ipairs(VRFW.screen_art.atlases(ART_SCREEN)) do
    Kit.texture(path)
  end
  ready, open_guard, DECL, HEAD, rows, cards, focus, count, place = false, 20, nil, nil, {}, {}, 1, 0, 1
  SH.first, SH.centre, SH.shown, SH.cam_kept = 1, 0, 0, nil
  CA.col0, CA.shown, CA.rotated, CA.turn, CA.guide_shown = 1, 0, {}, nil, nil
  NP.first, NP.kits, NP.LU.named, NP.LU.logged = nil, {}, {}, {}
  used = {plate = 0, text = 0, plate_was = N.PLATE, text_was = N.TEXT}
  models, shown, placed, settle, band_settle, closing = {}, {}, {}, nil, nil, nil
  local key = 0
  if VRFW.param.has(KEY_ROW) then
    key = Int(VRFW.param.get(KEY_ROW))
    VRFW.param.clear(KEY_ROW)
  end
  CTX = 0
  if VRFW.param.has(KEY_CTX) then
    CTX = Int(VRFW.param.get(KEY_CTX))
    VRFW.param.clear(KEY_CTX)
  end
  -- VRFW.pose_row.KEY_SCENE: the parameter that says the screen is the root of its own menu scene
  scene = VRFW.param.has(VRFW.pose_row.KEY_SCENE) == true
  VRFW.param.clear(VRFW.pose_row.KEY_SCENE)
  -- a root menu (KEY_SCENE) stays under the black fade of the straight reset until its first draw (OnOpenLayer)
  local start = 0
  if VRFW.param.has(KEY_FOCUS) then
    start = Int(VRFW.param.get(KEY_FOCUS))
    VRFW.param.clear(KEY_FOCUS)
  end
  local d = Call(C.ROW_DECL, key)
  if type(d) ~= "table" or type(d.source) ~= "number" then
    Log("open", "pose row", key, "not declared: closing")
    return
  end
  DECL = d
  DECL.models = math.max(1, math.min(N.MODELS, Int(DECL.models)))
  DECL.team, DECL.icon_atlas, DECL.icon_sprite = Int(DECL.team), DECL.icon_atlas or "", DECL.icon_sprite or ""
  NP.page = 1
  -- a shelf and a carousel draw with the list's art where their own has no role
  local base = (DECL.style == "shelf" or DECL.style == "carousel") and (DECL.layout or {}).art or {}
  local seen = {}   -- roles the style's own art set: the list's art does not replace them
  for _, roles in ipairs({NP.layout().art or {}, base}) do
    for role, a in pairs(roles) do
      if seen[role] then
        a = nil
      end
      seen[role] = true
      if art[role] == nil and type(a) == "table" and type(a[1]) == "string" and type(a[2]) == "string" then
        local h = string.match(a[2], "^0[xX](%x+)$")
        art[role] = {atlas = a[1], crc = h and tonumber(h, 16) or CRC32(a[2]), res = true}
      elseif art[role] == nil and type(a) == "table" and type(a.plain) == "string" and type(a.colour) == "table" then
        FALLBACK[role] = {a.plain, a.colour}   -- a flat plain shape of that colour (vrfw_plain), no sprite
      end
    end
  end
  if DECL.icon_atlas ~= "" then
    Kit.texture(DECL.icon_atlas)
  end
  lang = Int(Call(C.LANG))
  HEAD = Call(DECL.source, CTX, 0)
  count = type(HEAD) == "table" and Int(HEAD.count) or 0
  if count == 0 then
    Log("open", DECL.key, "context", CTX, "no entry: closing")
    DECL = nil
    return
  end
  -- the opener's focus (the entry it reopens on), else the source's
  if start <= 0 then
    start = Int(HEAD.focus)
  end
  focus = math.max(1, math.min(count, start > 0 and start or 1))
  if DECL.style == "shelf" then
    if Int(DECL.module) == 0 or (tonumber(DECL.module_width) or 0) <= 0 or (tonumber(DECL.module_row_height) or 0) <= 0 then
      Log("open", DECL.key, "shelf without module / module_width / module_row_height: closing")
      DECL = nil
      return
    end
    SH.open()
  elseif DECL.style == "carousel" then
    CA.open()
  end
  -- Reads the body types the pose has.
  local bodies = nil
  local list = Call(C.POSE_BODIES, DECL.pose)
  if type(list) == "table" and #list > 0 then
    bodies = {}
    for _, b in ipairs(list) do
      bodies[b] = true
    end
  end
  -- Gives each slot its own model key (crc32("vrfw_pose_row_slot<n>")).
  local function kit(pid)
    local r = Row(focus)
    local team = type(r) == "table" and Int(r.team) or 0
    if team == 0 then
      return 0, 0
    end
    NP.kits = NP.kits or {}
    if NP.kits[team] == nil then
      NP.kits[team] = Int(Call(C.TEAM_KIT, team))
    end
    if cards[pid] == nil then
      CardsOf({{card = pid}})
    end
    return NP.kits[team], Int((cards[pid] or {}).position) == 1 and 2 or 0
  end
  for k = 1, DECL.models do
    models[k] = VRFW.chara_model.new(L_MODEL, {slot = k - 1, key = CRC32("vrfw_pose_row_slot" .. (k - 1)),
      shadow = L_SHADOW, pose = DECL.pose, bodies = bodies, kit = kit,
      log = (k == 1 or DECL.style == "shelf" or DECL.style == "carousel") and Log or nil})
  end
  turntable = DECL.turn == true and VRFW.model_turntable.new(L_MODEL, 0, NP.layout().turn) or nil
  settle = 1
  Log("open", DECL.key, "context", CTX, "entries", count, "models", DECL.models, "pose bodies",
    type(list) == "table" and #list or -1)
end

local function OpenOwnLayers()
  for i = 0, N.GROUND - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_GROUND, i)
  end
  for i = 0, N.PLATE - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_PLATE, i)
  end
  for i = 0, N.TEXT - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_TEXT, i)
  end
  funcLuaMenuCommand(C.OPEN_LAYER, L_MODEL, 0)
  for i = 0, N.MODELS - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_SHADOW, i)
  end
  for i = 0, N.SLOTS - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_CARD, i)
  end
  funcLuaMenuCommand(C.OPEN_LAYER, L_PITCH, 0)
end

function OnSetupLayer(a1, a2)
  Kit.forget()                  -- a layer that (re)opens has none of the commands sent so far
  if a1 == L_HEADER then
    SetupSoccerTopCommonHeaderLayerInfo(a1, 4153539961, 253801632, 3969848060, 1144161661, 3293713115, 253801632, 1152304044, 305955024, 3007971317)
    if DECL ~= nil then
      UpdateTitle()
    end
    OpenOwnLayers()
  elseif a1 == L_ROW or a1 == L_TEXT then
    funcLuaMenuCommand(C.TEXT, a1, TEXT_ON, "", a2)
    funcLuaMenuCommand(C.TEXT, a1, TEXT_OFF, "", a2)
    funcLuaMenuCommand(C.TEXT_VISIBLE, a1, TEXT_ON, false, a2)
    funcLuaMenuCommand(C.TEXT_VISIBLE, a1, TEXT_OFF, false, a2)
    for _, m in ipairs(ROW_MESHES) do
      funcLuaMenuCommand(C.MESH_VISIBLE, a1, m, false, a2)
    end
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, CUR, false)
    if a1 ~= L_ROW then
      Kit.hide_off_screen(a1, a2)
    end
  elseif a1 == L_RETAIL_BG and DECL ~= nil and (DECL.style == "shelf" or DECL.style == "carousel") then
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, 0, false)   -- never drawn: the screen's own grounds are its background
  elseif a1 == L_GROUND or a1 == L_PLATE or a1 == L_PITCH then
    Kit.hide_off_screen(a1, a2)
  elseif a1 == L_CARD then
    NP.name_card(a2)
    Kit.hide_off_screen(a1, a2)
  elseif a1 == L_MODEL then
    for _, m in ipairs({"_scr_line01", "_scr_obj01", "_dmy01"}) do   -- shop01_01's scroll bar / dummy: not used here
      funcLuaMenuCommand(C.MESH_VISIBLE, a1, CRC32(m), false, a2)
    end
  elseif a1 == L_GUIDE_LINE then
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, 0, false)
  elseif a1 == L_BTN_GUIDE then
    UpdateButtonGuide()
  end
end

function OnOpenLayer(a1, a2)
  Kit.forget()                  -- a layer that (re)opens has none of the commands sent so far
  if a1 == L_ROW and a2 == 0 then
    Kit.open_list_anchor(a1, L_CURSOR, CUR)
    if DECL == nil then
      Leave(0)
      return
    end
    UpdateTitle()
    UpdateButtonGuide()
    local free = DECL.style ~= "carousel" or NP.layout().free_cursor == true
    if DECL.style == "node_panel" then     -- over the board: no menu background, no header
      funcLuaMenuCommand(C.LAYER_VISIBLE, L_RETAIL_BG, 0, false)
      funcLuaMenuCommand(C.LAYER_VISIBLE, L_HEADER, 0, false)
    elseif DECL.style == "shelf" then      -- the shelf's wall is the background: nothing drawn over or under the models
      funcLuaMenuCommand(C.LAYER_VISIBLE, L_RETAIL_BG, 0, false)
      Log("shelf", "menu background hidden", scene and "own scene" or "child screen")
    elseif DECL.style == "carousel" then   -- the normal pass background would cover the models: its own ground instead
      funcLuaMenuCommand(C.LAYER_VISIBLE, L_RETAIL_BG, 0, false)
      Log("carousel", "menu background hidden", scene and "own scene" or "child screen")
    end
    DrawAll()
    Ptr.reset()
    -- the engine's free cursor (the virtual mouse, its own pointer sprite): a carousel keeps it off unless its layout
    -- says `free_cursor = true` (it showed as a second cursor and took the pad's moves)
    VRFW.host.menu_command(C.FREE_CURSOR, free, false, true)
    Log("free cursor", tostring(free))
    ready = true
    if scene then
      VRFW.reset.fade(false)   -- a root menu fades in once its own grounds are drawn (no grey frame before)
    end
    if funcLuaCommand(C.FADE_DONE) then
      funcLuaCommand(C.FADE, 0, 0.3)
    end
  elseif a1 == L_HEADER and DECL ~= nil and DECL.style == "node_panel" then
    UpdateTitle()                          -- the header opened after the list: off again, no sub title
  elseif a1 == L_GUIDE_LINE then
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, 0, false)
  end
end

function OnDecideFocus(a1, a2)
  Kit.key_reported("ENTER")
  if vrfw_co ~= nil or not ready or open_guard > 0 or Ptr.owns() then
    return
  end
  Decide()
end

function OnEnter(a1, a2)
  Kit.key_reported("ENTER")
  if a1 == L_BTN or a1 == L_RET then
    return 1
  end
  OnDecideFocus(a1, a2)
end

function OnFunction(a1, a2)
  local id = a1
  if a1 ~= FN.UP and a1 ~= FN.DOWN and a1 ~= FN.LEFT and a1 ~= FN.RIGHT and a1 ~= FN.PREV and a1 ~= FN.NEXT
      and a1 ~= FN.EXTRA then
    id = a2
  end
  if DECL ~= nil and DECL.style == "carousel" then
    if id == FN.UP or id == FN.DOWN then
      Kit.key_reported(id == FN.UP and "UP" or "DOWN")
    end
    if vrfw_co == nil and ready and open_guard <= 0 then   -- LEFT / RIGHT columns, UP / DOWN rows, L1 / R1 categories
      Ptr.key_step()
      if id == FN.LEFT or id == FN.RIGHT then
        CA.move(id == FN.LEFT and -1 or 1, 0)
      elseif id == FN.UP or id == FN.DOWN then
        CA.move(0, id == FN.UP and -1 or 1)
      elseif id == FN.PREV or id == FN.NEXT then
        CA.category(id == FN.PREV and -1 or 1)
      elseif id == FN.EXTRA then         -- Y: the header's `action_all` (nothing when it has none)
        CA.run(CA.action_all(), "all")
      end
    end
    return 1
  end
  if DECL ~= nil and DECL.style == "shelf" then
    if id == FN.UP or id == FN.DOWN then
      Kit.key_reported(id == FN.UP and "UP" or "DOWN")
    end
    if vrfw_co == nil and ready and open_guard <= 0 and SH.zoom.want == 0 then   -- LEFT / RIGHT along a row, UP / DOWN rows, L1 / R1 categories
      Ptr.key_step()
      if id == FN.LEFT or id == FN.RIGHT then
        SelectPlace(id == FN.LEFT and -1 or 1)
      elseif id == FN.UP or id == FN.DOWN then
        SH.select(focus + (id == FN.UP and -1 or 1))
      elseif id == FN.PREV or id == FN.NEXT then
        SH.category(id == FN.PREV and -1 or 1)
      end
    end
    return 1
  end
  if id == FN.PREV or id == FN.NEXT or id == FN.EXTRA then
    if vrfw_co ~= nil or not ready or open_guard > 0 or DECL == nil then
      return 1
    end
    if id == FN.EXTRA then
      if DECL.team ~= 0 then
        funcLuaCommand(C.SE, SE_DECIDE)
        Log("extra", DECL.key)
        Leave(-1)
      end
    else
      NP.turn(id == FN.PREV and -1 or 1)
    end
    return 1
  end
  if (id == FN.LEFT or id == FN.RIGHT) and DECL ~= nil and #PlacesOf(Row(focus)) > 0 then
    if vrfw_co == nil and ready then   -- a shelf: LEFT / RIGHT move along the places, UP / DOWN between entries
      SelectPlace(id == FN.LEFT and -1 or 1)
    end
    return 1
  end
  if id == FN.UP or id == FN.LEFT then
    Kit.key_reported("UP")
  elseif id == FN.DOWN or id == FN.RIGHT then
    Kit.key_reported("DOWN")
  else
    return
  end
  if vrfw_co ~= nil or not ready then
    return 1
  end
  Ptr.key_step()
  Select(focus + ((id == FN.UP or id == FN.LEFT) and -1 or 1))
  return 1
end

function OnBack(a1)
  Kit.key_reported("BACK")
  if vrfw_co ~= nil or not ready or open_guard > 0 then
    return 1
  end
  Back()
  return 1
end

-- frame-calls: own screen: polls the pointer and the keys each frame (no engine input event yet); loop left: CMND_MSG_BUSY is asked each frame for the key gate; the models, the shelf / carousel and the turntable step only while they move
function Step()
  if vrfw_co ~= nil then
    if coroutine.status(vrfw_co) == "dead" then
      vrfw_co = nil
    else
      local ok, err = coroutine.resume(vrfw_co)
      if not ok then
        Log("error", tostring(err))
        vrfw_co = nil
      end
    end
  end
  if closing ~= nil then
    CloseStep()
    return
  end
  if not ready then
    return
  end
  if open_guard > 0 then
    open_guard = open_guard - 1
  end
  -- Redraws once every texture being waited for finished loading.
  if Kit.waiting then
    Kit.settle()
    if not Kit.pending() then
      DrawAll()
    end
  end
  if settle ~= nil then
    settle = settle - 1
    if settle <= 0 then
      settle, band_settle = nil, nil   -- every slot, the band's too
      ApplyModels()
    end
  end
  if band_settle ~= nil then
    band_settle = band_settle - 1
    if band_settle <= 0 then
      band_settle = nil
      ApplyModels(DECL.models - CA.band_slots() + 1, DECL.models)
    end
  end
  ModelStep()
  if DECL ~= nil and DECL.style == "shelf" then
    SH.step()
  elseif DECL ~= nil and DECL.style == "carousel" then
    CA.step()
  end
  if turntable ~= nil and vrfw_co == nil and open_guard <= 0 then
    turntable.step()
  end
  PollPointer()
  local free = vrfw_co == nil and open_guard <= 0 and funcLuaCommand(C.MSG_BUSY) ~= true
  NAV_KEYS = NAV_KEYS or {UP = VRFW.keys.UP, DOWN = VRFW.keys.DOWN, ENTER = VRFW.keys.ENTER, BACK = VRFW.keys.BACK}
  Kit.poll_keys(NAV_KEYS, Act, {enabled = free, repeat_keys = REPEATING_KEYS})
end
