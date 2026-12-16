
local Crc = VRFW.ids.crc32

local Draw, StartCo, ProfileFlow, Toggle, Order, RunExtra, PadDecide

local MENU = Crc("vrfw_mods_menu")
-- the base mod (vrfw_base::mods::BASE_MOD): kept for dependency labels, hidden from the player's mod lists
-- the screen's fixed values in one table (the chunk's main function keeps room under Lua's 200-local limit)
local Fixed = {}
Fixed.BASE = "VRFW"
Fixed.DEBOUNCE = 20

local M = {
  COUNT = Crc("CMND_VRFW_LOADER_MODS_COUNT"),
  GET = Crc("CMND_VRFW_LOADER_MODS_GET"),
                                               -- deltas, applied, pending, pos, size, preview, warnings, level, live
  GET_TEXT = Crc("CMND_VRFW_LOADER_MODS_GET_TEXT"),
                                               -- / 8 tags / 9 date
  SET_ENABLED = Crc("CMND_VRFW_LOADER_MODS_SET_ENABLED"),
  MOVE = Crc("CMND_VRFW_LOADER_MODS_MOVE"),
  PROFILE_NAME = Crc("CMND_VRFW_LOADER_MODS_PROFILE_NAME"),
  PROFILE_SWITCH = Crc("CMND_VRFW_LOADER_MODS_PROFILE_SWITCH"),
  PROFILE_NEW = Crc("CMND_VRFW_LOADER_MODS_PROFILE_NEW"),
  RESCAN = Crc("CMND_VRFW_LOADER_MODS_RESCAN"),
  -- the mods_menu plugin (crates/plugins/mods_menu/src/rt.rs)
  TEXT = Crc("CMND_VRFW_MM_TEXT"),              -- (name, language code) -> text
  STATE = Crc("CMND_VRFW_MM_STATE"),            -- () -> title, screen, version, menu (crc32), ...
  THUMB = Crc("CMND_VRFW_MM_THUMB"),
  ICON = Crc("CMND_VRFW_MM_ICON"),
  TEXT_ID = Crc("CMND_VRFW_TEXT_ID"),           -- text_engine: (key) -> id of a new text
  -- the VRFW core's report of this start (<data dir>\cache\report.json)
  REPORT_COUNT = Crc("CMND_VRFW_REPORT_COUNT"), -- (mod) -> entries
  REPORT_ROW = Crc("CMND_VRFW_REPORT_ROW"),
  REPORT_RELOAD = Crc("CMND_VRFW_REPORT_RELOAD"), -- (mod) -> "type=live|next_load|restart;..."
  REPORT_WHO = Crc("CMND_VRFW_REPORT_WHO"),
  REPORT_WHO_ROW = Crc("CMND_VRFW_REPORT_WHO_ROW"),
  -- what the audio engine said at boot about a mod (its page): (mod id) -> "<1|0>|<text>" lines
  AU_NOTES = Crc("CMND_VRFW_MM_AU_NOTES"),
  -- the text widths measured in this session: (set) -> "piece US width RS"...; (set, piece, width) keeps one
  WIDTHS = Crc("CMND_VRFW_MM_WIDTHS"),
  WIDTH_KEEP = Crc("CMND_VRFW_MM_WIDTH_KEEP"),
  PROVIDES = Crc("CMND_VRFW_MM_PROVIDES"),
  KEY_ID = Crc("CMND_VRFW_MM_KEY_ID"),
  TAG_DEFS = Crc("CMND_VRFW_MM_TAG_DEFS"),      -- () -> how many mod tags the mods declare ([[VRFW.ModTag]])
  TAG_DEF = Crc("CMND_VRFW_MM_TAG_DEF"),        -- (i) -> id, text key
  MOD_TAGS = Crc("CMND_VRFW_MM_MOD_TAGS"),      -- (mod id) -> its tag ids, one per line
  PERMS = Crc("CMND_VRFW_MM_PERMS"),
  MODULE = Crc("CMND_VRFW_MM_MODULE"),
  FOLDER = Crc("CMND_VRFW_MM_FOLDER"),
  NOTES = Crc("CMND_VRFW_MM_NOTES"),
}
local BG = {LAYER = 367379312 --[[mainmenu90_00_background]], on = nil, page = nil}
local CE = {}
-- what a mod says about itself (110_mod_data.lua)
local INFO = {}
-- the options, their values and the boot report (110_mod_data.lua, 120_options.lua); cache: what was read of them this visit
local RV = {cache = {}, MAX = 400, ORDER = {dependency = 1, error = 2, skipped = 3, warning = 4}}
-- what this file shares with the screen's other files (VRFW.mods_screen, filled at the end of this file)
local Screen = {}
-- the game's keyboard (the same calls as the avatar name screen): open (…), busy, typed text, close
local KB = {OPEN = 962493425, BUSY = 422535539, RESULT = 1487869455, CLOSE = 3351189333}
-- the retail keyboard title "Search" when this mod's is not in menu_text
Fixed.RT_SEARCH = 1354833040

-- retail layers of the frame
Fixed.L_BASE = Crc("save01_01_list_attach_base")
Fixed.L_ROW = Crc("save01_02_list_item")          -- the input anchor (1 instance, off screen)
Fixed.L_HEADER = Crc("mainmenu90_01_header")
Fixed.L_CURSOR = Crc("cmn05_01_cursor")
Fixed.L_BTN_GUIDE = Crc("mainmenu01_06_base_button_guide")
Fixed.L_BTN = Crc("mainmenu01_07_button_guide")
Fixed.L_RET = Crc("mainmenu01_10_return_arrow_button_guide")
-- free layers (screen.rs FREE): name -> instances, bottom to top. Two quads of one layer have no fixed order, so a piece
-- that lies over another goes on a layer above it: Q0 the cover and the panels, Q2 the plates, Q1 what lies on a plate,
-- Q3 what lies on that; the texts are above them all.
local FREE = {
  Q0 = {Crc("vrfw_mm_q0"), 16}, Q2 = {Crc("vrfw_mm_q2"), 56}, Q1 = {Crc("vrfw_mm_q1"), 144}, Q3 = {Crc("vrfw_mm_q3"), 96},
  TL = {Crc("vrfw_mm_tl"), 112}, TC = {Crc("vrfw_mm_tc"), 144}, TR = {Crc("vrfw_mm_tr"), 48},
}
-- the layers of THIS menu (set up with it, counted by the reveal, hidden by Finish)
Fixed.FREE_ORDER = {"Q0", "Q2", "Q1", "Q3", "TL", "TC", "TR"}
local N = {
  ROW_ON = Crc("_text_list01_on"), ROW_OFF = Crc("_text_list01_off"),
  ROW_MESHES = {Crc("_list_icon_dmy_s01_on"), Crc("_list_icon_dmy_s01_off"), Crc("_list_icon_dmy_s01_ok"), Crc("_list_base_s01_ok"),
                Crc("_list_base_s01_on"), Crc("_list_base_s01_off"), Crc("_list_base_s01_ol")},
  BASE_TIME = Crc("_text_time01"), BASE_MESHES = {Crc("_system_line01"), Crc("_comma01"), Crc("_comma02")},
  SUB_TITLE = 1220590795,          -- _text_sub_title02 of the header
  CURSOR = Crc("cursor"),
  QUAD = Crc("icon_new01"),        -- the cmn01_10 quad's sprite (the name its material uses)
  QUAD_TINT = VRFW.name_ids.vrfw_quad_tint,   -- the quad's colour preset (Features/MenuEngine/Menus/quad_tint.toml)
  TEXT = Crc("_text_guide01"),     -- the text node of the text layers
  BAND = Crc("_vs_top_guide_base01_line01"),   -- the retail band of the text layers (hidden)
}
N.BASE_PRIMS = {1162845628, 3567142029, 3057999962}

-- the screen's atlas (crates/plugins/mods_menu/src/atlas.rs) and its sprites
Fixed.ATLAS = Crc("#/menu/vrfw_mods/vrfw_mm_ui.g4tx")
local function SP(name)
  return Crc("vrfw_mm_" .. name)
end

local C = {
  TEXT = VRFW.commands.SET_MENU_TEXT_STRING,          -- CMND_SET_MENU_TEXT_STRING (layer, node, string, idx)
  TEXT_COLOUR = VRFW.commands.TEXT_COLOUR,            -- (layer, idx, text node, on, VRFW.text_colour(0xRRGGBB)): a text's own colour when on is false
  TEXT_GET = VRFW.commands.TEXT_GET,      -- CMND_TEXT_GET (id) -> string
  LANG = VRFW.commands.GET_LANGUAGE_CODE,           -- CMND_GET_LANGUAGE_CODE
  MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE,  -- (layer, mesh, bool, idx)
  PRIM_VISIBLE = 1233047821,  -- (layer, idx, prim, bool)
  LAYER_VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,  -- (layer, idx, bool)
  POS = VRFW.commands.SET_LAYER_LOCAL_POS,
  SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE,         -- CMND_SET_LAYER_LOCAL_SCALE (layer, sx, sy, sz, idx)
  SPRITE = 558735651,         -- (layer, texture crc, sprite crc, sprite slot crc, 0, idx)
  ALPHA = VRFW.commands.SET_LAYER_MODEL_ALPHA,         -- CMND_SET_LAYER_MODEL_ALPHA (layer, idx, 0, alpha)
  COLOUR = VRFW.commands.MATERIAL_COLOR,               -- (layer, idx, colour preset, r, g, b)
  ATTACH_TRACE = VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE,  -- (layer, idx, locator, bool)
  OPEN_LAYER = VRFW.commands.OPEN_LAYER,
  CTRL = VRFW.commands.SET_ENABLE_CTRL_FOCUS,          -- CMND_SET_ENABLE_CTRL_FOCUS (layer, bool)
  FOCUS_SET = VRFW.commands.FOCUS_MOVE,-- (layer, idx)
  LIST_NUM = VRFW.commands.FOCUS_COUNT,-- (layer, count)
  GUIDE_SET = 2209673388,     -- button guide (menu, layer, texts, icons, offsets, {}, {})
  GUIDE_CMD = 452337289,      -- button guide inputs (menu, layer, inputs)
  SE = VRFW.commands.SND_PLAY_SE,
  MENU_ACTIVE = 1558704558,   -- (menu, bool)
  CLOSE_MENU = VRFW.commands.CLOSE_MENU_OBJECT,     -- CMND_CLOSE_MENU_OBJECT
  FADE = VRFW.commands.FADE, FADE_DONE = 2259183189,
  -- the mouse, read here (the engine does not send hover to free layers)
  MOVED = 3272825600,
  POINTER = 558229292,        -- funcLuaMenuCommand () -> x, y (screen px, y down)
  CHECK_INPUT = VRFW.commands.CHECK_INPUT_CMD, MENU_CTRL = 1332654303, CLICK = 1651523701,
  ENTER = 1981080283,         -- CMD_ENTER (A / Enter) for the same poll
  LEFT = 749879980,
  W_UP = 2649361876, W_DOWN = 1098743808,   -- CMD_VRFW_WHEEL_UP / _DOWN
}
local FN = {UP = Crc("vrfw_mm_up"), DOWN = Crc("vrfw_mm_down"), LEFT = Crc("vrfw_mm_left"), RIGHT = Crc("vrfw_mm_right"),
            ORDER_UP = Crc("vrfw_mm_order_up"), ORDER_DOWN = Crc("vrfw_mm_order_down"),
            TAB_PREV = Crc("vrfw_mm_tab_prev"), TAB_NEXT = Crc("vrfw_mm_tab_next"), DETAILS = Crc("vrfw_mm_details"),
            SORT = Crc("vrfw_mm_sort"), FILTER = Crc("vrfw_mm_filter"), SEARCH = Crc("vrfw_mm_search"),
            DEFAULT = Crc("vrfw_mm_default")}
Fixed.SE_OK, Fixed.SE_BACK, Fixed.SE_NG, Fixed.SE_MOVE = VRFW.name_ids.sy0000, VRFW.name_ids.sy0006, VRFW.name_ids.sy0003, VRFW.name_ids.sy0005
-- button guide: the key glyphs (retail menu_text ids) and the text of a guide whose label is missing from menu_text
Fixed.I_ENTER, Fixed.I_L1, Fixed.I_R1, Fixed.I_Y = VRFW.menu_keys.GLYPH_ENTER, VRFW.menu_keys.GLYPH_FUNCL1,
                                                   VRFW.menu_keys.GLYPH_FUNCR1, VRFW.menu_keys.GLYPH_FUNC3
Fixed.G_ACCEPT = 1847312674 --[[Accept]]
-- key glyphs inside the mod's texts (the game draws them like in its own strings)
local K = {A = "<CMD_ENTER>", B = "<CMD_BACK>", L1 = "<CMD_FUNCL1>", R1 = "<CMD_FUNCR1>", L2 = "<CMD_FUNCL2>",
           R2 = "<CMD_FUNCR2>", START = "<CMD_FUNC1>", SELECT = "<CMD_FUNC2>", Y = "<CMD_FUNC3>", X = "<CMD_FUNC4>",
           L3 = "<CMD_FUNC5>", R3 = "<CMD_FUNC6>", LEFT = "<CMD_LEFT>", RIGHT = "<CMD_RIGHT>"}

local G = {
  Q = 36,                    -- the cmn01_10 quad side
  TXT_X = 48, TXT_W = 800, TXT_MID = 949,   -- the text node of the text layers (mainmenu90_05): left, retail box width, middle
  PX = 14.5,                -- width of one Latin character at text scale 1 (28 px font): the estimate when the game measures no text
}

local have = false          -- the ModLoader answers CMND_VRFW_LOADER_MODS_COUNT
local mods = {}
local base_mod = nil        -- the framework: always on, no place in the load order
local cnt = {installed = 0, mods = 0, active = 0, changes = 0, profiles = 1, profile = 0}
local profiles = {}
local ui = {}               -- see Reset()
local changed = false
local co = nil
local frame, last_act = 0, -1000
local lang = nil
local extras = nil
local text_ids = {}
local tex_asked = {}   -- Texture path -> true while the texture is still loading, 2 once it has loaded.
local tex_loading = {} -- Texture crc -> true while it is still loading: a quad of it stays hidden (Quad).
local TextureIn        -- (path): a mod picture came in (set beside the sent cache it clears)
local mouse = {on = false, x = -1, y = -1, logs = 0}
local dirty = false
local decided = false
local hits = {}              -- mouse zones of the last drawing: {x0, y0, x1, y1, id, act}
Fixed.DEBUG_EVENTS = 60
local dbg = 0

Fixed.FILTERS = {"all", "on", "off", "warn", "pending"}
Fixed.SORTS = {"order", "name", "size", "date"}
Fixed.TOAST_FRAMES = 150

-- a state table filled again in place (the screen's other files hold the same table)
local function Refill(t, values)
  for k in pairs(t) do
    t[k] = nil
  end
  for k, v in pairs(values) do
    t[k] = v
  end
end

local function Reset()
  Refill(ui, {
    mod = nil,               -- the mod on screen (its id), nil = every mod together, RV.ADDONS = the addons
    first_tab = 1,           -- the first mod of the header's row while they do not all fit
    sec = nil,               -- the open section of the left column (130_layout.lua), nil = the first with options
    zone = "list",           -- what the arrows move: "list" | "cover" (the cover's buttons)
    crow = 1, cbtn = 1,      -- the cover's button with the keys
    view = nil,              -- a page in the list's place (150_views.lua): {kind = …, id = …, back = the one under it}
    list = {sel = 1, top = 0},                  -- the options list: the focused row, how many rows are scrolled past
    query = "",              -- the options search
    order_query = "", filter = 1, sort = 1,     -- the load order page's search, filter and sort
    page = nil,              -- the colour picker while it is open
    toast = nil, toast_t = 0,
  })
end
Reset()

local Call = VRFW.host.command

local logger = VRFW.logger.new("mods_menu")
local Log = logger.debug

local function Trace(...)
  if dbg < Fixed.DEBUG_EVENTS then
    dbg = dbg + 1
    Log("input", ...)
  end
end

local function Int(v)
  return type(v) == "number" and math.floor(v + 0.5) or 0
end

local function Str(v)
  return type(v) == "string" and v or ""
end

-- text `name` of the mod's text.toml in the game's language, {1}, {2}... filled from the arguments
local function T(name, ...)
  if lang == nil then
    lang = Call(C.LANG) or 1
  end
  local s = Str(Call(M.TEXT, name, lang))
  if s == "" then
    s = name
  end
  return VRFW.text_fold.fill_template(s, ...)
end

local function TextIdKey(key)
  if text_ids[key] ~= nil then
    return text_ids[key] or nil
  end
  local id = Call(M.TEXT_ID, key)
  if type(id) ~= "number" or id == 0 then
    id = Crc(key)
  end
  local s = Call(C.TEXT_GET, id)
  if type(s) == "string" and s ~= "" then
    text_ids[key] = id
    return id
  end
  text_ids[key] = false
  return nil
end

local function TextId(name)
  return TextIdKey("mods_menu." .. name)
end

local function Extras()
  if extras == nil then
    extras = {}
    if type(VRFW.mods_menu_changelog) == "table" then
      for _, e in ipairs(VRFW.mods_menu_changelog) do
        local ok, avail = pcall(function() return e.available == nil or e.available() end)
        if type(e) == "table" and type(e.flow) == "function" and ok and avail then
          extras[#extras + 1] = e
        end
      end
    end
  end
  return extras
end

-- the game's colour tag ([CB] … [C]): it draws nothing
Fixed.COLOUR_MARK = "%[C%u*%]"

-- UTF-8 characters with width units (1 Latin, 2 CJK); an inline icon tag [$gaiji_...] or a button glyph <CMD_...> is one
-- unit-2 piece and a colour tag [C…] one unit-0 piece (never cut), as Units counts them.
local function Chars(s)
  local out, i, n = {}, 1, string.len(s)
  while i <= n do
    local tag = string.match(s, "^" .. Fixed.COLOUR_MARK, i)
    local g = tag or string.match(s, "^%[%$[%w_]+%]", i) or string.match(s, "^<[%u%d_]+>", i)
    if g then
      out[#out + 1] = {ch = g, w = tag ~= nil and 0 or 2}
      i = i + string.len(g)
      goto continue
    end
    local b = string.byte(s, i)
    local len = b >= 0xF0 and 4 or (b >= 0xE0 and 3 or (b >= 0xC0 and 2 or 1))
    out[#out + 1] = {ch = string.sub(s, i, i + len - 1), w = (len >= 3) and 2 or 1}
    i = i + len
    ::continue::
  end
  return out
end

-- width units of a text without its markup ([CN] … [C], <CMD_…> = 2 units)
local function Units(s) return VRFW.text_fold.units(s) end

-- Internal: untrusted text (problem messages, paths, mod names) as written, never read as markup
function Screen.literal(s) return VRFW.text_fold.literal(s) end

local layout_values = {}
-- the number at dotted path `key` of VRFW's [config], read once; nil (logged once) when it is missing
local function LayoutValue(key)
  local v = layout_values[key]
  if v == nil then
    v = VRFW.host.config_or_warn(Fixed.BASE, key, "number") or false
    layout_values[key] = v
  end
  return v or nil
end

-- Measured text. The game measures a text (GET_MENU_TEXT_RECT_SIZE) on the last instance of the MEASURE layer, which
-- Slot never hands out, so it keeps text scale 1. A text wider than the node's box is answered with the width of the
-- lines the game breaks it into, so only pieces (a word, a Japanese / Chinese character) are measured and summed,
-- each kept for the session in the mods_menu plugin by measuring set (the language and the node's box: the first
-- measure of a visit asks them all at once). Until 2026-12-11 each visit measured every word again with the game (964
-- measures in the three frames of a Settings tab opening, owner log 21:40:44). OnInit forgets the visit's copy.
Fixed.MEASURE = "TL"
Fixed.ELLIPSIS = "…"
Fixed.WIDTH_FIELD, Fixed.WIDTH_RECORD = "\31", "\30"
local measured = {widths = nil, set = nil, space = nil, scaled = false}

-- The widest text one node draws at text scale 1 without breaking it again: the node's box G.TXT_W less
-- [config.mods_screen.layout] text_box_margin (summed piece widths come out a little under what the game draws).
local function BoxW()
  return G.TXT_W - (LayoutValue("mods_screen.layout.text_box_margin") or 0)
end

local PieceWidth

-- The widths measured in this session for the visit's measuring set (the game's language and the node's box).
local function Widths()
  if measured.widths == nil then
    measured.set = string.format("%s|%s", tostring(Call(C.LANG) or 1), tostring(BoxW()))
    measured.widths = {}
    local kept = Call(M.WIDTHS, measured.set)
    if type(kept) == "string" then
      for piece, w in string.gmatch(kept, "([^" .. Fixed.WIDTH_FIELD .. "]*)" .. Fixed.WIDTH_FIELD .. "([^" ..
          Fixed.WIDTH_RECORD .. "]*)" .. Fixed.WIDTH_RECORD) do
        measured.widths[piece] = tonumber(w)
      end
    end
  end
  return measured.widths
end

-- The width at text scale 1 of a space between two words (measured once a session).
local function SpaceWidth()
  if measured.space == nil then
    measured.space = math.max(1, PieceWidth("x x") - PieceWidth("xx"))
  end
  return measured.space
end

-- The width at text scale 1 of one character of Chars (a space, a colour tag, a glyph or a letter).
local function CharWidth(c)
  if c.w == 0 then
    return 0
  end
  return c.ch == " " and SpaceWidth() or PieceWidth(c.ch)
end

-- The width at text scale 1 of a piece of text without spaces (colour tags draw nothing), measured once a visit; a
-- piece as wide as the node's box is measured character by character; its units x G.PX when the game answers nothing
-- (an estimate, kept for the visit only).
function PieceWidth(s)
  local widths = Widths()
  local w = widths[s]
  if w ~= nil then
    return w
  end
  local estimated = false
  local plain = string.gsub(s, Fixed.COLOUR_MARK, "")
  if plain == "" then
    w = 0
  else
    local L = FREE[Fixed.MEASURE]
    local idx = L[2] - 1
    if not measured.scaled then
      funcLuaMenuCommand(C.SCALE, L[1], 1, 1, 1, idx)
      measured.scaled = true
    end
    w = VRFW.text_fold.measure(L[1], idx, N.TEXT, plain)
    if w == nil then
      logger.once("measure", "the game measured no text width: widths estimated from the text's units")
      w = Units(plain) * G.PX
      estimated = true
    elseif w >= BoxW() then
      local chars = Chars(plain)
      if #chars > 1 then
        w = 0
        for _, c in ipairs(chars) do
          w = w + CharWidth(c)
        end
      end
    end
  end
  widths[s] = w
  if not estimated and not string.find(s, "[" .. Fixed.WIDTH_FIELD .. Fixed.WIDTH_RECORD .. "]") then
    Call(M.WIDTH_KEEP, measured.set, s, w)
  end
  return w
end

-- The drawn width of a one-line text s at text scale sc (1 when nil): its words and every space, measured.
local function Width(s, sc)
  local w = 0
  for word in string.gmatch(s, "%S+") do
    w = w + PieceWidth(word)
  end
  local _, spaces = string.gsub(s, " ", " ")
  return (w + spaces * SpaceWidth()) * (sc or 1)
end

-- s broken into measured lines (VRFW.text_fold.measured_lines) at most `room` wide at text scale 1.
local function Measured(s, room)
  return VRFW.text_fold.measured_lines(s, room, {width = PieceWidth, space = SpaceWidth(), box = BoxW()})
end

-- The room for a text drawn at scale sc: px wide, never more than one node draws (BoxW at that scale) unless `wide`
-- (Txt draws a longer line in several nodes). Cut, Wrap and Fits take it.
local function Room(px, sc, wide)
  sc = sc or 1
  return {px = wide and px or math.min(px, BoxW() * sc), sc = sc}
end

-- the room of a text one node draws: px wide at scale sc (Room, never wider than the node's box)
local function Fit(px, sc)
  return Room(px, sc, false)
end

-- true when s fits `room` whole
local function Fits(s, room)
  return Width(s, room.sc) <= room.px
end

-- s cut to `room` (Fit / Room) at its measured width with an ellipsis (`always`: the ellipsis even when s fits), or,
-- when `room` is a number, to that many units (a length cap of a short field such as a version).
local function Cut(s, room, always)
  if type(room) == "number" then
    return VRFW.text_fold.cut(s, room)
  end
  if not always and Fits(s, room) then
    return s
  end
  local limit = room.px / room.sc - PieceWidth(Fixed.ELLIPSIS)
  local out, w = {}, 0
  for _, c in ipairs(Chars(s)) do
    local cw = CharWidth(c)
    if w + cw > limit then
      break
    end
    out[#out + 1] = c.ch
    w = w + cw
  end
  while #out > 0 and string.match(out[#out], "^[%s%p]$") do
    out[#out] = nil
  end
  return table.concat(out) .. Fixed.ELLIPSIS
end

-- s word-wrapped into lines at most `room` (Fit / Room) wide at their measured widths, a paragraph per "\n", at most
-- `maxl` lines (the last one cut with an ellipsis when the text goes on).
local function Wrap(s, room, maxl)
  local lines = {}
  for para in string.gmatch(string.gsub(s, "\r", "") .. "\n", "(.-)\n") do
    local got = Measured(para, room.px / room.sc)
    if #got == 0 then
      lines[#lines + 1] = ""
    end
    for _, l in ipairs(got) do
      lines[#lines + 1] = VRFW.text_fold.line_text(l)
    end
  end
  while #lines > 0 and lines[#lines] == "" do
    lines[#lines] = nil
  end
  if #lines > maxl then
    lines = {table.unpack(lines, 1, maxl)}
    lines[maxl] = Cut(lines[maxl], room, true)
  end
  return lines
end

-- The parts of a one-line text s one node each draws (none wider than BoxW at text scale 1): {text, x, w} at scale 1,
-- x from the text's left edge; a colour tag still open at a part's end is closed there and opened on the next part.
-- The runs are grouped by their summed widths, then each part is measured whole (it fits one node, so the game answers
-- the width it draws) and the next part starts that width plus a space further: a part placed at the sum of its
-- words' widths drifted by the error of every word measured apart (the gaps of a long help line, 2026-12-08).
local function NodeParts(s)
  local parts, cur = {}, nil
  for _, line in ipairs(Measured(s, math.huge)) do
    for _, r in ipairs(line.runs) do
      local gap = r.space and SpaceWidth() or 0
      if cur ~= nil and cur.w + gap + r.w <= BoxW() then
        cur.text = cur.text .. (r.space and " " or "") .. r.text
        cur.w = cur.w + gap + r.w
      else
        cur = {text = r.text, w = r.w, space = r.space}
        parts[#parts + 1] = cur
      end
    end
  end
  local x = 0
  for _, p in ipairs(parts) do
    x = x + (p.space and SpaceWidth() or 0)
    p.x = x
    if #parts > 1 then
      p.w = PieceWidth(p.text)
    end
    x = x + p.w
  end
  local open = nil
  for _, p in ipairs(parts) do
    local text = (open or "") .. p.text
    for tag in string.gmatch(p.text, Fixed.COLOUR_MARK) do
      open = tag ~= "[C]" and tag or nil
    end
    p.text = text .. (open ~= nil and "[C]" or "")
  end
  return parts
end

local function Size(bytes)
  if type(bytes) ~= "number" or bytes <= 0 then
    return ""
  end
  if bytes >= 1048576 then
    return string.format("%.1f MB", bytes / 1048576)
  end
  return string.format("%d KB", math.max(1, math.floor(bytes / 1024 + 0.5)))
end

local key_names = {}

local function KeyOf(name)
  if name == nil or name == "" then
    return name
  end
  local k = key_names[name]
  if k == nil then
    k = Str(Call(M.KEY_ID, name))
    if k == "" then
      k = name
    end
    key_names[name] = k
  end
  return k
end

local function ReadAll()
  base_mod = nil
  key_names = {}
  mods = {}
  local installed, active, _skipped, _conflicts, _dirty, changes, np, p = Call(M.COUNT)
  have = type(installed) == "number"
  if not have then
    Refill(cnt, {installed = 0, mods = 0, active = 0, changes = 0, profiles = 1, profile = 0})
    return
  end
  Refill(cnt, {installed = Int(installed), active = Int(active), changes = Int(changes), profiles = math.max(1, Int(np)), profile = Int(p)})
  for i = 0, cnt.installed - 1 do
    local ok, id, name, version, author, _prio, enabled, state, _lua, _files, _deltas, _applied, pending, pos, size, preview,
          nwarn, level, live = Call(M.GET, i)
    if ok == true then
      local m = {idx = i, id = Str(id), name = Str(name), version = Str(version), author = Str(author),
                 enabled = enabled == true, state = Int(state), pending = pending == true, pos = Int(pos),
                 size = type(size) == "number" and size or 0, preview = preview == true, nwarn = Int(nwarn),
                 level = Int(level), live = live == true}
      local nid = TextIdKey(m.id .. ".mod_name")
      local ln = nid ~= nil and Str(Call(C.TEXT_GET, nid)) or ""
      if ln ~= "" then
        m.name = ln
      end
      local par, ord, nkey, internal = Call(M.MODULE, m.id)
      m.parent, m.morder, m.internal = Str(par), Int(ord), {}
      if Str(nkey) ~= "" then
        local kid = TextIdKey(m.id .. "." .. Str(nkey))
        local s = kid ~= nil and Str(Call(C.TEXT_GET, kid)) or ""
        m.mname = s ~= "" and s or nil
      end
      for o in string.gmatch(Str(internal), "[^\n]+") do
        m.internal[#m.internal + 1] = m.id .. "." .. o
      end
      if m.id == Fixed.BASE then
        if base_mod == nil then base_mod = m end
      else
        m.order = #mods + 1
        mods[#mods + 1] = m
      end
    end
  end
  local byid = {}
  for _, m in ipairs(mods) do
    byid[m.id] = m
    m.modules = {}
  end
  for _, m in ipairs(mods) do
    m.family = m.parent ~= "" and m.parent ~= m.id and byid[m.parent] or nil
    if m.family ~= nil then
      m.family.modules[#m.family.modules + 1] = m
    end
  end
  for _, m in ipairs(mods) do
    table.sort(m.modules, function(a, b)
      if a.morder ~= b.morder then return a.morder < b.morder end
      return string.lower(a.mname or a.name) < string.lower(b.mname or b.name)
    end)
  end
  if base_mod ~= nil and base_mod.enabled then
    if base_mod.state == 0 then cnt.active = math.max(0, cnt.active - 1) end
    for _, m in ipairs(mods) do
      if m.pos > 0 then m.pos = m.pos - 1 end
    end
  end
  if base_mod ~= nil then
    base_mod.pos = 0   -- the framework always loads first: no load-order number, never moved
  end
  local top_mods, place = 0, 0
  for _, m in ipairs(mods) do
    if m.family == nil then
      top_mods = top_mods + 1
      if m.enabled and m.pos > 0 then
        place = place + 1
        m.pos = place
      else
        m.pos = 0
      end
    end
  end
  for _, m in ipairs(mods) do
    if m.family ~= nil then
      m.pos = (m.enabled and m.pos > 0) and m.family.pos or 0
    end
  end
  cnt.mods, cnt.active = top_mods, place
  profiles = {}
  for k = 0, cnt.profiles - 1 do
    profiles[k + 1] = Str(Call(M.PROFILE_NAME, k))
  end
end

local function Text(m, what)
  m.texts = m.texts or {}
  if m.texts[what] == nil then
    m.texts[what] = Str(Call(M.GET_TEXT, m.idx, what))
  end
  return m.texts[what]
end

local function NameOf(id)
  id = KeyOf(id)
  if id == Fixed.BASE and base_mod ~= nil then return base_mod.name end
  for _, m in ipairs(mods) do
    if m.id == id then
      return m.name
    end
  end
  return id
end

local function ModById(id)
  id = KeyOf(id)
  if id == Fixed.BASE then return base_mod end
  for _, m in ipairs(mods) do
    if m.id == id then
      return m
    end
  end
  return nil
end

-- accent / case folded search key (the framework's folding, VRFW.text_fold)
local function Fold(s)
  return VRFW.text_fold.fold(s)
end

-- warnings of a mod in plain words: {red, text}
local function Warnings(m)
  local out = {}
  for line in string.gmatch(Text(m, 7), "[^\n]+") do
    local kind, other, count, wins, detail = string.match(line, "^(%a+)|([^|]*)|(%d+)|(%d)|(.*)$")
    local o = NameOf(other or "")
    if kind == "missing" then
      out[#out + 1] = {true, T("w_missing", o)}
    elseif kind == "disabled" then
      out[#out + 1] = {m.enabled, T("w_disabled", o)}
    elseif kind == "version" then
      local c, v = string.match(detail or "", "^(.-)|(.*)$")
      out[#out + 1] = {true, T("w_version", o, c or "", v or "")}
    elseif kind == "incompatible" then
      out[#out + 1] = {m.enabled, T("w_incompat", o)}
    elseif kind == "shared" then
      out[#out + 1] = {false, T(wins == "1" and "w_win" or "w_lose", count, o)}
    elseif kind == "duplicate" then
      out[#out + 1] = {true, T("w_dup")}
    end
  end
  return out
end

-- true when mod m passes the load order page's search q (folded) and filter f
local function Passes(m, q, f)
  local ok = true
  if q ~= "" then
    local hay = m.name .. " " .. m.id .. " " .. m.author .. " " .. Text(m, 8)
    for _, mm in ipairs(m.modules or {}) do
      hay = hay .. " " .. mm.name .. " " .. mm.id .. " " .. (mm.mname or "")
    end
    ok = string.find(Fold(hay), q, 1, true) ~= nil
  end
  if ok and f == "on" then
    ok = m.enabled
  elseif ok and f == "off" then
    ok = not m.enabled
  elseif ok and f == "warn" then
    ok = m.level > 0 or m.nwarn > 0 or (m.enabled and m.state == 1)
  elseif ok and f == "pending" then
    ok = m.pending
  end
  return ok
end

-- the mods the load order page lists: search, filter, sort
local function Shown()
  local q = Fold(ui.order_query)
  local f = Fixed.FILTERS[ui.filter]
  local out = {}
  for _, m in ipairs(mods) do
    -- a module mod loads with its parent: an option of it, no row here
    if m.family == nil and Passes(m, q, f) then
      out[#out + 1] = m
    end
  end
  local s = Fixed.SORTS[ui.sort]
  if s == "order" then
    -- the load order: the numbered (switched-on) mods by their number, then the others (greyed, no number)
    table.sort(out, function(a, b)
      local pa, pb = a.pos > 0 and a.pos or math.huge, b.pos > 0 and b.pos or math.huge
      if pa ~= pb then return pa < pb end
      return a.order < b.order
    end)
  elseif s == "name" then
    table.sort(out, function(a, b)
      local fa, fb = Fold(a.name), Fold(b.name)
      if fa == fb then return a.order < b.order end
      return fa < fb
    end)
  elseif s == "size" then
    table.sort(out, function(a, b)
      if a.size == b.size then return a.order < b.order end
      return a.size > b.size
    end)
  elseif s == "date" then
    table.sort(out, function(a, b)
      local da, db = Text(a, 9), Text(b, 9)
      if da == db then return a.order < b.order end
      return da > db
    end)
  end
  if base_mod ~= nil and Passes(base_mod, q, f) then
    -- the framework stays first in every sort
    table.insert(out, 1, base_mod)
  end
  return out
end

-- The hash of texture `path`, asked from the game the first time it is named.
function CE.texture(path)
  if not tex_asked[path] then
    if VRFW.paint.texture_in(path) then
      tex_asked[path] = 2
    else
      tex_asked[path] = true
      tex_loading[Crc(path)] = true
      VRFW.paint.texture(path, "VRFW.mods_screen", function(p) TextureIn(p) end)
    end
  end
  return Crc(path)
end

-- the cover banner of mod m, the framework's for a mod without one (and for every mod together, m = nil): {texture crc,
-- sprite crc, path} or nil while nothing is served
local thumbs = {}
function CE.cover(m)
  for _, o in ipairs({m or false, base_mod or false}) do
    if o then
      if thumbs[o.id] == nil then
        local path, sprite = Call(M.THUMB, o.id)
        thumbs[o.id] = (type(path) == "string" and path ~= "") and {Crc(path), Crc(sprite), path} or false
      end
      if thumbs[o.id] then
        CE.texture(thumbs[o.id][3])
        return thumbs[o.id]
      end
    end
  end
  return nil
end

local function Initials(m)
  local s = m.name ~= "" and m.name or m.id
  local words = {}
  for w in string.gmatch(s, "[^%s%-_]+") do
    words[#words + 1] = Chars(w)
  end
  local out = {}
  if #words >= 2 then
    out = {words[1][1].ch, words[2][1].ch}
  elseif #words == 1 then
    out = {words[1][1].ch, words[1][2] and words[1][2].ch or nil}
  end
  local t = string.upper(table.concat(out))
  return t ~= "" and t or "?"
end

-- the icon of a mod's mod.toml (`icon`): (texture crc, sprite crc) or nil (the screen writes its initials)
local icons = {}
local function IconOf(m)
  if icons[m.id] == nil then
    local path, sprite, game = Call(M.ICON, m.id)
    icons[m.id] = (type(path) == "string" and path ~= "") and {Crc(path), Crc(Str(sprite)), path, game == true} or false
  end
  local t = icons[m.id]
  if t then
    CE.texture(t[3])
  end
  return t or nil
end

local used, was, sent = {}, {}, {}

local function Slot(key)
  local L = FREE[key]
  if L == nil then
    return nil
  end
  local i = used[key] or 0
  if i >= L[2] - (key == Fixed.MEASURE and 1 or 0) then   -- the MEASURE layer's last instance only measures
    logger.once("full " .. key, "no free instance left on a layer: a part is not drawn", key)
    return nil
  end
  used[key] = i + 1
  return i
end

-- The mods' pictures load asynchronously: once every one asked for is in, their sprites are sent again and the
-- screen is drawn again.
TextureIn = function(path)
  if tex_asked[path] ~= true then
    return
  end
  tex_asked[path] = 2
  tex_loading[Crc(path)] = nil
  for _, st in pairs(tex_asked) do
    if st == true then
      return
    end
  end
  for k in pairs(sent) do
    if string.sub(k, -3) == ":sp" then
      sent[k] = nil
    end
  end
  Draw()
end

-- funcLuaMenuCommand for one instance, skipped when it repeats the last one sent for that property
local function Set(layer, idx, prop, cmd, ...)
  local k = layer .. ":" .. idx .. ":" .. prop
  local args = table.pack(...)
  local sig = {}
  for i = 1, args.n do
    sig[#sig + 1] = tostring(args[i])
  end
  sig = table.concat(sig, ",")
  if sent[k] == sig then
    return
  end
  sent[k] = sig
  funcLuaMenuCommand(cmd, ...)
end

local function Show(key, i)
  local L = FREE[key][1]
  Set(L, i, "vis", C.LAYER_VISIBLE, L, i, true)
end

Fixed.WHITE = {1, 1, 1}
-- A quad of the atlas (or of a texture asked through CE.texture): top-left x, y, w x h, in colour rgb ({r, g, b} 0..1;
-- white when nil). A quad of a texture still loading takes its instance hidden: the game draws its missing-sprite mark
-- for a sprite of a texture not in yet, and the drawing TextureIn runs once it is in shows it.
local function Quad(key, sprite, x, y, w, h, rgb, alpha, tex)
  local i = Slot(key)
  if i == nil then
    return nil
  end
  local L = FREE[key][1]
  rgb = rgb or Fixed.WHITE
  Set(L, i, "vis", C.LAYER_VISIBLE, L, i, not tex_loading[tex])
  Set(L, i, "sc", C.SCALE, L, w / G.Q, h / G.Q, 1, i)
  Set(L, i, "sp", C.SPRITE, L, tex or Fixed.ATLAS, sprite, N.QUAD, 0, i)
  Set(L, i, "col", C.COLOUR, L, i, N.QUAD_TINT, rgb[1], rgb[2], rgb[3])
  Set(L, i, "pos", C.POS, L, x + w / 2, -(y + h / 2), 0, i)
  Set(L, i, "a", C.ALPHA, L, i, 0, alpha or 1)
  return i
end

-- The aspect of a game picture icon.
Fixed.ICON_ASPECT = 3 / 2

-- Mod m's icon on layer q, h tall and centred on (cx, cy), in colour rgb: a game picture at its own aspect (tinted: the
-- game's icons are white), a PNG icon in a square with its own colours. Its initials when it has none.
function CE.draw_icon(q, m, cx, cy, h, rgb, alpha)
  local ic = IconOf(m)
  if ic == nil then
    Screen.txt("TC", Screen.initials(m), cx, cy, h / 44, rgb, alpha)
    return
  end
  local w = ic[4] and h * Fixed.ICON_ASPECT or h
  Quad(q, ic[2], cx - w / 2, cy - h / 2, w, h, ic[4] and rgb or nil, alpha, ic[1])
end

-- The colours of the screen by role (`mods_<role>` of [config.ui_palette]): {rgb = {r, g, b} 0..1 for a quad, hex =
-- 0xRRGGBB for a text}; read again after CE.forget_colours (a stored option may be the theme itself).
local colours = {}
function CE.colour(role)
  local c = colours[role]
  if c == nil then
    local r, g, b = VRFW.ui_palette.rgb255("mods_" .. role)
    if r == nil then
      r, g, b = 255, 255, 255
    end
    c = {rgb = {r / 255, g / 255, b / 255}, hex = r * 65536 + g * 256 + b}
    colours[role] = c
  end
  return c
end

function CE.forget_colours()
  colours = {}
end

-- a text anchored at x (left / centre / right edge by the layer: TL / TC / TR), vertical middle y, at scale sc, in colour
-- rgb (0xRRGGBB; its own style colours when nil), opacity alpha (1 when nil)
Fixed.ALIGN = {TL = 0, TC = 1, TR = 2}
-- One text node of layer `key` drawing s (never wider than its box) anchored at x by the layer's alignment.
local function TextNode(key, s, x, y, sc, rgb, alpha)
  local i = Slot(key)
  if i == nil then
    return nil
  end
  local L = FREE[key][1]
  local a = Fixed.ALIGN[key]
  local ox = a == 0 and G.TXT_X or (a == 1 and (G.TXT_X + G.TXT_W / 2) or (G.TXT_X + G.TXT_W))
  Show(key, i)
  Set(L, i, "band", C.MESH_VISIBLE, L, N.BAND, false, i)
  Set(L, i, "txt", C.TEXT, L, N.TEXT, s, i)
  Set(L, i, "col", C.TEXT_COLOUR, L, i, N.TEXT, rgb ~= nil, rgb ~= nil and VRFW.text_colour(rgb) or 0)
  Set(L, i, "sc", C.SCALE, L, sc, sc, 1, i)
  Set(L, i, "pos", C.POS, L, x - ox * sc, G.TXT_MID * sc - y, 0, i)
  Set(L, i, "a", C.ALPHA, L, i, 0, alpha or 1)
  return i
end

-- A one-line text: one node when its measured width fits the node's box (BoxW), else one node per part (NodeParts)
-- placed side by side, so the game never breaks a line again inside a box. Returns the first node's instance.
local function Txt(key, s, x, y, sc, rgb, alpha)
  if s == nil or s == "" then
    return nil
  end
  sc = sc or 1
  if Width(s) <= BoxW() then
    return TextNode(key, s, x, y, sc, rgb, alpha)
  end
  local parts = NodeParts(s)
  local last = parts[#parts]
  local total = last.x + last.w
  local a = Fixed.ALIGN[key]
  local left = a == 0 and x or (a == 1 and x - total * sc / 2 or x - total * sc)
  local first = nil
  for _, p in ipairs(parts) do
    local px = left + p.x * sc
    local i = TextNode(key, p.text, a == 0 and px or (a == 1 and px + p.w * sc / 2 or px + p.w * sc), y, sc, rgb, alpha)
    first = first or i
  end
  return first
end

local function Hit(x0, y0, w, h, id, act)
  hits[#hits + 1] = {x0, y0, x0 + w, y0 + h, id, act}
end

local function Begin()
  used, hits = {}, {}
end

-- hide what the last drawing used and this one did not
local function Finish()
  for _, key in ipairs(Fixed.FREE_ORDER) do
    local L = FREE[key][1]
    local n = used[key] or 0
    for i = n, (was[key] or FREE[key][2]) - 1 do
      Set(L, i, "vis", C.LAYER_VISIBLE, L, i, false)
    end
    was[key] = n
  end
end

local function ProfileName()
  local name = profiles[cnt.profile + 1] or ""
  if name == "" or name == "Principal" then
    name = T("profile_main")
  end
  return name
end

local function DrawHeader()
  local s = T("header")
  funcLuaMenuCommand(C.TEXT, Fixed.L_HEADER, N.SUB_TITLE, s)
end

-- The bottom button guide: {text id, glyph id, command, offset} in order; CE.guide answers what the keys do now.
local function UpdateButtonGuide()
  local texts, icons, offs, cmds = {}, {}, {}, {}
  local list = ui.page ~= nil and {{Fixed.G_ACCEPT, Fixed.I_ENTER, Crc("CMD_ENTER")}} or CE.guide()
  for i, e in ipairs(list) do
    texts[i], icons[i], cmds[i], offs[i] = e[1], e[2], e[3], i == 1 and 0 or (e[4] or 18)
  end
  -- sent only when it changes (it is rebuilt by the engine: a flicker at every key otherwise)
  local sig = table.concat(texts, ",") .. "|" .. table.concat(icons, ",") .. "|" .. table.concat(cmds, ",")
  if sent.guide ~= sig then
    sent.guide = sig
    funcLuaMenuCommand(C.GUIDE_SET, MENU, Fixed.L_BTN_GUIDE, texts, icons, offs, {}, {})
    funcLuaMenuCommand(C.GUIDE_CMD, MENU, Fixed.L_BTN_GUIDE, cmds)
  end
end

local function DrawScreen()
  if not CE.ready() then
    return
  end
  Begin()
  DrawHeader()
  CE.draw_frame()
  if ui.page ~= nil then
    hits = {}                -- the picker holds the mouse: nothing of the screen under it answers
    Screen.draw_page()
  else
    CE.draw_body()
  end
  Finish()
  CE.background()
  UpdateButtonGuide()
end

-- Draws the whole screen. A drawing that fails is a warning (an `[issues]` line in loader.log) and stops every later drawing;
-- Step then tells the player and closes the screen (CE.draw_failed_step), never leaving a half-drawn page.
function Draw()
  if CE.draw_error ~= nil then
    return
  end
  local ok, err = pcall(DrawScreen)
  if not ok then
    CE.draw_error = tostring(err)
    logger.warn("the Mods screen could not be drawn and closes", CE.draw_error)
  end
end

local function Toast(s)
  ui.toast, ui.toast_t = s, Fixed.TOAST_FRAMES
end

local function Message(text)
  funcLuaMenuCommand(C.MENU_ACTIVE, MENU, false)
  VRFW.question.notice(text)
  funcLuaMenuCommand(C.MENU_ACTIVE, MENU, true)
  CE.bg_dirty = true       -- a window / keyboard closed: the background again
end

-- yes / no window: true = yes, then the button chosen (VRFW.question.ask: 0 the first, 1 the second, -1 closed);
-- opts.buttons = {first, second} relabels the buttons (a choice of two actions)
local function Ask(text, opts)
  funcLuaMenuCommand(C.MENU_ACTIVE, MENU, false)
  local yes, chosen = VRFW.question.ask(text, opts)
  funcLuaMenuCommand(C.MENU_ACTIVE, MENU, true)
  CE.bg_dirty = true       -- a window / keyboard closed: the background again
  return yes, chosen
end

function StartCo(fn)
  if co ~= nil then
    return
  end
  co = coroutine.create(fn)
  local ok, err = coroutine.resume(co)
  if not ok then
    logger("error", tostring(err))
    co = nil
    funcLuaMenuCommand(C.MENU_ACTIVE, MENU, true)
    CE.bg_dirty = true       -- a window / keyboard closed: the background again
  elseif coroutine.status(co) == "dead" then
    co = nil
  end
end

-- the game's keyboard; nil = nothing typed (B)
local function Keyboard(initial, title_name, fallback_title, max)
  funcLuaMenuCommand(C.MENU_ACTIVE, MENU, false)
  if funcLuaCommand(KB.BUSY) then
    funcLuaCommand(KB.CLOSE, "")
  end
  local title = TextId(title_name) or fallback_title
  funcLuaCommand(KB.OPEN, 0, initial or "", title, 0, max, 1, 0, 0, "", 0, 0, true, true, 1, "", 0, false)
  local n = 0
  while not funcLuaCommand(KB.BUSY) and n < 30 do    -- until the keyboard is up
    coroutine.yield()
    n = n + 1
  end
  while funcLuaCommand(KB.BUSY) do
    coroutine.yield()
  end
  local s = funcLuaCommand(KB.RESULT)
  funcLuaMenuCommand(C.MENU_ACTIVE, MENU, true)
  CE.bg_dirty = true       -- a window / keyboard closed: the background again
  if type(s) ~= "string" then
    return nil
  end
  return (string.gsub(string.gsub(s, "^%s+", ""), "%s+$", ""))
end

-- Mod m switched on / off (inside a coroutine: a family asks first), with its notice.
function Toggle(m)
  if not have or m == nil or m == base_mod then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    if not have then
      Message(T("noloader"))
    end
    return
  end
  local active_modules = RV.active_modules(m)
  if m.enabled and active_modules > 0 and not Ask(T("confirm_family_off", NameOf(m.id), active_modules)) then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    return
  end
  RV.toggle(m)
end

-- The module mods of family parent `m` that are on.
function RV.active_modules(m)
  local n = 0
  for _, mm in ipairs(m.modules or {}) do
    if mm.enabled then n = n + 1 end
  end
  return n
end

function RV.switch_mod(m, on)
  local ok = Call(M.SET_ENABLED, m.idx, on and 1 or 0)
  Log("toggle", m.id, on and "ON" or "OFF", "ok", tostring(ok))
  if ok ~= true then
    ReadAll()
    return false
  end
  local id, nmods, parent = m.id, RV.active_modules(m), nil
  if on and m.family ~= nil and not m.family.enabled then
    parent = m.family.id
  end
  ReadAll()
  local now, again = ModById(id), false
  if now ~= nil and not on then
    for _, mm in ipairs(now.modules) do
      if mm.enabled then
        Call(M.SET_ENABLED, mm.idx, 0)
        again = true
      end
    end
  elseif now ~= nil and parent ~= nil then
    local p = ModById(parent)
    if p ~= nil and not p.enabled then
      Call(M.SET_ENABLED, p.idx, 1)
      again = true
    end
  end
  if again then
    ReadAll()
    now = ModById(id)
  end
  local n = NameOf(id)
  local restored = (on and now ~= nil) and RV.active_modules(now) or 0
  -- Back to how the game started (off -> on): nothing to restart for.
  if now ~= nil and now.live and not now.pending then
    return true, T(on and "toast_live_on" or "toast_live_off", n)
  elseif now ~= nil and not now.pending then
    return true, T("toast_same", n)
  elseif not on and nmods > 0 then
    return true, T("toast_family_off", n, nmods)
  elseif parent ~= nil then
    return true, T("toast_parent_on", n, NameOf(parent))
  elseif restored > 0 then
    return true, T("toast_family_on", n, restored)
  end
  return true, T(on and "toast_on" or "toast_off", n)
end

-- Mod m switched (with the family rules of RV.switch_mod), the sound and its notice.
function RV.toggle(m)
  local ok, msg = RV.switch_mod(m, not m.enabled)
  funcLuaCommand(C.SE, ok and Fixed.SE_OK or Fixed.SE_NG)
  if ok then
    changed = true
    RV.cache = {}
  end
  Toast(ok and msg or T("fail"))
  Draw()
end

-- Mod m one place earlier / later in the load order.
function Order(m, delta)
  -- a module mod has no place of its own: it moves with its parent
  if not have or m == nil or not m.enabled or m.family ~= nil or m.pos == 0 then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    return
  end
  if Fixed.SORTS[ui.sort] ~= "order" then
    -- another sort lists the mods out of load order: it returns to load order first, the move happens on the next press
    ui.sort = 1
    funcLuaCommand(C.SE, Fixed.SE_MOVE)
    Toast(T("sort", T("sort_order")))
    CE.focus_mod(m.id)
    Draw()
    return
  end
  if delta < 0 and m.pos <= 1 then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    return
  end
  local ok, moved = Call(M.MOVE, m.idx, delta)
  if ok ~= true or moved ~= true then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    if ok ~= true then
      ReadAll()
      RV.cache = {}
      Draw()
    end
    return
  end
  funcLuaCommand(C.SE, Fixed.SE_MOVE)
  changed = true
  local id = m.id
  ReadAll()
  RV.cache = {}
  CE.focus_mod(id)
  local n = ModById(id)
  Toast(T("toast_order", NameOf(id), n and n.pos or 0, cnt.active))
  Draw()
end

function ProfileFlow()
  if not have then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    return
  end
  local k = cnt.profile + 1
  if k >= cnt.profiles then
    funcLuaCommand(C.SE, Fixed.SE_OK)
    if Ask(T("profile_ask_new")) then
      local ok, nk = Call(M.PROFILE_NEW, T("profile_prefix"))
      if ok ~= true then
        Message(T("fail"))
        return
      end
      changed = true
      ReadAll()
      Draw()
      Message(T("profile_new_done", profiles[Int(nk) + 1] or ""))
      return
    end
    if cnt.profiles <= 1 then
      return
    end
    k = 0
  end
  if Call(M.PROFILE_SWITCH, k) ~= true then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    ReadAll()
    Draw()
    return
  end
  funcLuaCommand(C.SE, Fixed.SE_OK)
  changed = true
  Log("profile", k)
  ReadAll()
  RV.cache = {}
  Toast(T("toast_profile", ProfileName()))
  Draw()
end

function RunExtra(e)
  funcLuaCommand(C.SE, Fixed.SE_OK)
  StartCo(function()
    if e.flow(MENU) ~= true then
      funcLuaCommand(C.SE, Fixed.SE_NG)
    end
    funcLuaMenuCommand(C.MENU_ACTIVE, MENU, true)
    CE.bg_dirty = true       -- a window / keyboard closed: the background again
    Draw()
  end)
end

CE.REVEAL_MAX = 30
function CE.reveal_reset()
  local need = 0
  for _, key in ipairs(Fixed.FREE_ORDER) do
    need = need + FREE[key][2]
  end
  CE.rv = {need = need, got = {}, n = 0, ready = false, opened = nil, done = false, init = frame, per = {}, stuck = false}
end

CE.STUCK_FRAMES = 300
function CE.reveal_stuck()
  local rv = CE.rv
  if rv.stuck or rv.opened ~= nil or frame - (rv.init or 0) < CE.STUCK_FRAMES then
    return
  end
  rv.stuck = true
  local parts = {}
  for _, key in ipairs(Fixed.FREE_ORDER) do
    parts[#parts + 1] = key .. " " .. (rv.per[key] or 0) .. "/" .. FREE[key][2]
  end
  Log("reveal", "STUCK: the input anchor never opened", "frames", frame - (rv.init or 0), "free layers set up",
      rv.n .. "/" .. rv.need, table.concat(parts, ", "))
end

-- every free layer set up (or the wait is over): the screen may draw
function CE.ready()
  local rv = CE.rv
  if rv == nil or rv.ready then
    return true
  end
  if rv.n >= rv.need or (rv.opened ~= nil and frame - rv.opened >= CE.REVEAL_MAX) then
    rv.ready = true
    Log("reveal", "free layers", rv.n .. "/" .. rv.need, "frames", rv.opened and (frame - rv.opened) or -1)
  end
  return rv.ready
end

-- Step: draw once ready (the anchor opened); until then, the "STUCK" line when it never opens
function CE.reveal_step()
  local rv = CE.rv
  if rv == nil or rv.done then
    return
  end
  CE.reveal_stuck()
  if not rv.ready and rv.opened ~= nil and CE.ready() then
    Draw()
  end
  rv.done = rv.ready and rv.opened ~= nil
end

function CE.background()
  if BG.on ~= true or BG.page ~= ui.page or CE.bg_dirty then
    BG.on, BG.page, CE.bg_dirty = true, ui.page, false
    funcLuaMenuCommand(C.LAYER_VISIBLE, BG.LAYER, 0, true)
  end
end

local function Close()
  Call(Crc("CMND_VRFW_NO_PHOTO"), "mods_menu", 0)   -- the game's photos again outside the Mods panel
  funcLuaMenuCommand(C.MENU_ACTIVE, MENU, false)
  funcLuaCommand(C.CLOSE_MENU, MENU)
end

local function CloseFlow()
  if changed then
    ReadAll()
    if cnt.changes > 0 then
      Message(T("restart_msg"))
    end
  end
  Close()
end

-- Step after a failed drawing: the flow on screen is dropped, the player is told and the screen closes (once).
function CE.draw_failed_step()
  if CE.draw_error == nil or CE.draw_closing then
    return
  end
  CE.draw_closing = true
  co = nil
  StartCo(function()
    Message(T("draw_failed"))
    Close()
  end)
end

local function HitAt(x, y)
  for i = #hits, 1, -1 do         -- the last drawn (the popup, a card's button) wins
    local h = hits[i]
    if x >= h[1] and x < h[3] and y >= h[2] and y < h[4] then
      return h
    end
  end
  return nil
end

-- the zone under the pointer lights up (a row keeps the focus where the keys left it: the open row would move the list)
local function Hover(h)
  local id = h and h[5] or nil
  if id ~= mouse.hot then
    mouse.hot = id
    Draw()
  end
end

local function Click()
  local h = HitAt(mouse.x, mouse.y)
  if h == nil then
    return false
  end
  Log("click", h[5])
  last_act = frame
  decided = true
  h[6]()
  return true
end

local function PollMouse()
  -- CMD_ENTER of the last frame (mouse.enter): the poll acts on the press, not while A is held
  local enter_now = Call(C.CHECK_INPUT, C.MENU_CTRL, C.ENTER) == true
  local enter_edge = enter_now and not mouse.enter
  mouse.enter = enter_now
  -- a pointer click: the mouse's left button, or Accept / the free cursor's A while the pointer leads
  local click_now = Call(C.CHECK_INPUT, C.MENU_CTRL, C.LEFT) == true or (mouse.on and Call(C.CHECK_INPUT, C.MENU_CTRL, C.CLICK) == true)
  local click_edge = click_now and not mouse.click
  mouse.click = click_now
  local waiting_page = ui.page ~= nil and co ~= nil and ui.page.pick == nil and not ui.page.back and ui.page.act == nil
  local x, y = funcLuaMenuCommand(C.POINTER)
  local moved = false
  if type(x) == "number" and type(y) == "number" then
    moved = funcLuaMenuCommand(C.MOVED) == true
    if not moved and mouse.px ~= nil and (math.abs(x - mouse.px) > 1 or math.abs(y - mouse.py) > 1) then
      moved = true
    end
    mouse.px, mouse.py = x, y
  end
  if co ~= nil and not waiting_page then
    return
  end
  if moved then
    mouse.on, mouse.x, mouse.y = true, x, y
    if mouse.logs < 6 then
      mouse.logs = mouse.logs + 1
      Log("mouse", x, y)
    end
    Hover(HitAt(x, y))
  end
  if mouse.drag ~= nil then
    -- a scrollbar held (DrawScrollbar): it follows the pointer until the button is let go
    if click_now then
      if moved then
        CE.drag_to(y)
      end
      return
    end
    mouse.drag = nil
  end
  if decided or frame - last_act < 4 then
    return
  end
  if click_edge then
    mouse.on = true
    Click()                 -- on no zone: nothing
  elseif enter_edge then
    PadDecide("poll")       -- A / Enter when the anchor gave no callback this frame
  elseif mouse.on then
    -- the wheel moves what the arrows move; the pointer keeps the lead
    local d = (Call(C.CHECK_INPUT, C.MENU_CTRL, C.W_DOWN) == true and 1) or (Call(C.CHECK_INPUT, C.MENU_CTRL, C.W_UP) == true and -1) or 0
    if d ~= 0 then
      OnFunction(0, d > 0 and FN.DOWN or FN.UP)
      mouse.on = true
    end
  end
end

function OnInit()
  local _, _, _, menu = Call(M.STATE)
  if type(menu) == "number" and menu ~= 0 then
    MENU = menu
  end
  CE.forget_colours()
  Call(M.RESCAN)            -- the app may have changed mods\ while the game runs
  Reset()
  RV.cache = {}             -- the mods were read again: their options too
  changed, co, frame, last_act, lang, text_ids = false, nil, 0, -1000, nil, {}
  sent, used, was, hits = {}, {}, {}, {}
  tex_asked, tex_loading, thumbs, icons = {}, {}, {}, {}
  Refill(mouse, {on = false, x = -1, y = -1, logs = 0})
  dbg, extras, decided = 0, nil, false
  BG.on, BG.page = nil, nil  -- the background asserted again at the first drawing
  CE.reveal_reset()
  CE.draw_error, CE.draw_closing = nil, nil
  measured.widths, measured.set, measured.space, measured.scaled = nil, nil, nil, false   -- read again from the session's
                                                                                      -- widths at the first measure
  Call(Crc("CMND_VRFW_NO_PHOTO"), "mods_menu", 1)
  ReadAll()
  Log("open", "loader", tostring(have), "installed", cnt.installed, "changes", cnt.changes, "profiles", cnt.profiles)
end

function OnSetupLayer(a1, a2)
  if a1 == Fixed.L_HEADER then
    VRFW.top_header.setup(a1, "mode_base07", VRFW.top_header.SAVE_SCREEN_TITLE)
    DrawHeader()
  elseif a1 == Fixed.L_BASE then
    -- the retail "total play time" line of the save list: not used
    funcLuaMenuCommand(C.TEXT, a1, N.BASE_TIME, "", a2)
    for _, mesh in ipairs(N.BASE_MESHES) do
      funcLuaMenuCommand(C.MESH_VISIBLE, a1, mesh, false, a2)
    end
    for _, p in ipairs(N.BASE_PRIMS) do
      funcLuaMenuCommand(C.PRIM_VISIBLE, a1, a2, p, false)
    end
  elseif a1 == BG.LAYER then
    -- the Guardar background: hidden until the first full drawing shows it with the content (CE.ready)
    if BG.on ~= true then
      funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, false)
    end
  elseif a1 == Fixed.L_ROW then
    -- the input anchor: nothing of it shows
    funcLuaMenuCommand(C.TEXT, a1, N.ROW_ON, "", a2)
    funcLuaMenuCommand(C.TEXT, a1, N.ROW_OFF, "", a2)
    for _, mesh in ipairs(N.ROW_MESHES) do
      funcLuaMenuCommand(C.MESH_VISIBLE, a1, mesh, false, a2)
    end
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, N.CURSOR, false)
  else
    for _, key in ipairs(Fixed.FREE_ORDER) do
      if a1 == FREE[key][1] then
        local prefix = a1 .. ":" .. a2 .. ":"
        if CE.rv ~= nil and not CE.rv.got[prefix] then
          CE.rv.got[prefix] = true
          CE.rv.n = CE.rv.n + 1
          CE.rv.per[key] = (CE.rv.per[key] or 0) + 1
        end
        for k in pairs(sent) do
          if string.sub(k, 1, #prefix) == prefix then
            sent[k] = nil
          end
        end
        funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, false)
        sent[prefix .. "vis"] = a1 .. "," .. a2 .. ",false"
        dirty = true
      end
    end
  end
end

function OnOpenLayer(a1, a2)
  if a1 == Fixed.L_ROW and a2 == 0 then
    funcLuaMenuCommand(C.OPEN_LAYER, Fixed.L_CURSOR, 0)
    funcLuaMenuCommand(C.CTRL, Fixed.L_ROW, true)
    funcLuaMenuCommand(C.LIST_NUM, Fixed.L_ROW, 1)
    funcLuaMenuCommand(C.FOCUS_SET, Fixed.L_ROW, 0)
    funcLuaMenuCommand(C.ATTACH_TRACE, Fixed.L_ROW, 0, N.CURSOR, false)
    funcLuaMenuCommand(C.POS, Fixed.L_ROW, -4000, 4000, 0, 0)       -- the anchor: off screen, still holding the focus
    -- every free instance starts hidden (a layout may open with its own pose)
    for _, key in ipairs(Fixed.FREE_ORDER) do
      was[key] = FREE[key][2]
    end
    if CE.rv ~= nil and CE.rv.opened == nil then
      CE.rv.opened = frame
    end
    Draw()
    if funcLuaCommand(C.FADE_DONE) then
      funcLuaCommand(C.FADE, 0, 0.3)
    end
  end
end

-- the anchor holds the focus; nothing moves with it (the mouse is read in Step)
function OnChangeFocus(a1, a2)
  Trace("focus", tostring(a1), tostring(a2))
end

function PadDecide(src)
  if frame - last_act < Fixed.DEBOUNCE or decided then
    return false
  end
  local waiting_page = ui.page ~= nil and ui.page.pick == nil and not ui.page.back and ui.page.act == nil
  if co ~= nil and not waiting_page then
    return false
  end
  last_act = frame
  decided = true
  if Call(C.CHECK_INPUT, C.MENU_CTRL, C.LEFT) == true or (mouse.on and Call(C.CHECK_INPUT, C.MENU_CTRL, C.CLICK) == true) then
    mouse.on, mouse.click = true, true
    Click()
    return true
  end
  mouse.on = false            -- the keys lead again
  Trace("decide", src)
  if ui.page ~= nil then
    funcLuaCommand(C.SE, Fixed.SE_OK)
    ui.page.pick = ui.page.sel
    return true
  end
  CE.decide()
  return true
end
function OnDecideFocus(a1, a2)
  Trace("decide-event", tostring(a1), tostring(a2))
  if a1 == Fixed.L_ROW then
    PadDecide("decide")
  end
end

function OnFunction(a1, a2)
  Trace("function", tostring(a1), tostring(a2))
  local id = a1
  for _, v in pairs(FN) do
    if a2 == v then
      id = a2
    end
  end
  local waiting_page = ui.page ~= nil and co ~= nil and ui.page.pick == nil and not ui.page.back and ui.page.act == nil
  if co ~= nil and not waiting_page then
    return 1
  end
  mouse.on = false          -- the keys lead again
  if ui.page ~= nil then
    if not Screen.page_key(id) then
      funcLuaCommand(C.SE, Fixed.SE_NG)
    end
    return 1
  end
  if id == FN.UP or id == FN.DOWN or id == FN.LEFT or id == FN.RIGHT then
    CE.arrow((id == FN.LEFT and -1) or (id == FN.RIGHT and 1) or 0, (id == FN.UP and -1) or (id == FN.DOWN and 1) or 0)
  elseif id == FN.TAB_PREV or id == FN.TAB_NEXT then
    CE.step_mod(id == FN.TAB_PREV and -1 or 1)
  elseif id == FN.ORDER_UP or id == FN.ORDER_DOWN then
    if frame - last_act >= 4 then
      last_act = frame
      CE.shoulder(id == FN.ORDER_UP and -1 or 1)
    end
  elseif id == FN.DETAILS then
    CE.cover_key()
  elseif id == FN.DEFAULT then
    CE.default_key()
  elseif id == FN.FILTER then
    CE.filter_key()
  elseif id == FN.SORT then
    CE.sort_key()
  elseif id == FN.SEARCH then
    CE.search_key()
  else
    return
  end
  return 1
end

function OnEnter(a1, a2)
  if a1 == Fixed.L_BTN or a1 == Fixed.L_RET then
    return 1
  end
  if a1 == Fixed.L_ROW then
    PadDecide("enter")
    return 1
  end
end

function OnBack(a1)
  if ui.page ~= nil and co ~= nil then
    funcLuaCommand(C.SE, Fixed.SE_BACK)
    ui.page.back = true         -- the page's flow goes one step back
    return 1
  end
  if co ~= nil then
    return 1
  end
  if CE.back() then
    funcLuaCommand(C.SE, Fixed.SE_BACK)
    Draw()
    return 1
  end
  funcLuaCommand(C.SE, Fixed.SE_BACK)
  StartCo(CloseFlow)
  return 1
end

-- frame-calls: the Mods screen's own Step polls the keys and the pointer each frame (PollMouse): no engine input event
-- yet (native input event follow-up); draws, reveals and the flow coroutine run only on a change or while one runs
function Step()
  frame = frame + 1
  CE.draw_failed_step()
  CE.reveal_step()
  if co ~= nil then
    if coroutine.status(co) == "dead" then
      co = nil
    else
      local ok, err = coroutine.resume(co)
      if not ok then
        logger("error", tostring(err))
        co = nil
        ui.page = nil
        funcLuaMenuCommand(C.MENU_ACTIVE, MENU, true)
        CE.bg_dirty = true       -- a window / keyboard closed: the background again
        Draw()
      elseif coroutine.status(co) == "dead" then
        co = nil
        last_act = frame
      end
    end
  end
  if dirty and (co == nil or (ui.page ~= nil and ui.page.pick == nil and not ui.page.back and ui.page.act == nil)) then
    dirty = false
    Draw()
  end
  PollMouse()
  decided = false
  if ui.toast ~= nil then
    ui.toast_t = ui.toast_t - 1
    if ui.toast_t <= 0 then
      ui.toast = nil
      Draw()
    end
  end
end

VRFW.mods_menu = {
  --- Advanced: Where piece `name` of the screen stands: "mods" (the header's row of mods), "cover", "sections" (the left
  --- column) or "options" (the list): left, top, width, height (px of the 1920x1080 screen, y down); nothing for another
  --- name. A guide stop's `find` (docs/framework/guide.md).
  place = function(name)
    local p = CE.places()[name]
    if p == nil then
      return nil
    end
    return p[1], p[2], p[3], p[4]
  end,
}

for name, value in pairs({
  ask = Ask, BASE = Fixed.BASE, C = C, CE = CE, call = Call, crc = Crc, cut = Cut, draw = Draw, extras = Extras, FILTERS = Fixed.FILTERS,
  FN = FN, fit = Fit, fold = Fold, hit = Hit, I = Fixed, INFO = INFO, initials = Initials, int = Int, K = K,
  key_of = KeyOf, keyboard = Keyboard, log = Log, M = M, mod_by_id = ModById, name_of = NameOf, order = Order,
  profile_flow = ProfileFlow, profile_name = ProfileName, quad = Quad, room = Room, RT_SEARCH = Fixed.RT_SEARCH, run_extra = RunExtra,
  RV = RV, SE_MOVE = Fixed.SE_MOVE, SE_NG = Fixed.SE_NG, SE_OK = Fixed.SE_OK, shown = Shown, SORTS = Fixed.SORTS, SP = SP, size = Size,
  start_co = StartCo, str = Str, T = T, text = Text, text_id = TextId, text_id_key = TextIdKey, toast = Toast, toggle = Toggle,
  txt = Txt, warnings = Warnings, width = Width, wrap = Wrap, cnt = cnt, mouse = mouse, ui = ui,
}) do
  Screen[name] = value
end
--- Internal: answers the list of mods the screen shows.
function Screen.mods()
  return mods
end
--- Internal: answers the base mod of the screen.
function Screen.base_mod()
  return base_mod
end
--- Internal: whether the ModLoader answers for the installed mods.
function Screen.have()
  return have
end
--- Internal: answers the current language of the screen.
function Screen.lang()
  return lang
end
--- Internal: sets the current language of the screen (value).
function Screen.set_lang(value)
  lang = value
end
--- Internal: answers the text ids table of the screen.
function Screen.text_ids()
  return text_ids
end
--- Internal: Namespace of the mods screen: its mod list, language and text ids.
VRFW.mods_screen = Screen
