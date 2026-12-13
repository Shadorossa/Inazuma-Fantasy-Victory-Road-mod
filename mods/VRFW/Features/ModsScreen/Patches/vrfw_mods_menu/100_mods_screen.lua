
local Crc = VRFW.ids.crc32

local Draw, StartCo, SwitchTab, ProfileFlow, SearchFlow, CycleFilter, CycleSort, SelectMod, OpenDetails, Toggle
local Order, ClosePopup, RunExtra, PadDecide

local MENU = Crc("vrfw_mods_menu")
local INK = "[CB]"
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
-- the mod info block (110_info_panel.lua).
local INFO = {MAIN = {q = "Q1", l = "TL", c = "TC"}, POPUP = {q = "P1", l = "PL", c = "PC"},
              LABEL_W = 196, STEP = 36, DASH = "—"}
-- a mod's page (120_record_viewer.lua … 123_settings.lua): its caches and sizes
local RV = {cache = {}, MAX = 400, ROWS = 13, ORDER = {dependency = 1, error = 2, skipped = 3, warning = 4}}
RV.NEWS_ROWS, RV.MOD_ROWS, RV.FULL_ROWS = 13, 9, 14
RV.MOD_STEP, RV.MOD_HEAD_H = 48, 38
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
-- free layers (screen.rs FREE): name -> instances
local FREE = {
  Q0 = {Crc("vrfw_mm_q0"), 80}, CARD = {Crc("vrfw_mm_card"), 16}, Q2 = {Crc("vrfw_mm_q2"), 48}, Q1 = {Crc("vrfw_mm_q1"), 128},
  Q3 = {Crc("vrfw_mm_q3"), 16},
  TL = {Crc("vrfw_mm_tl"), 128}, TC = {Crc("vrfw_mm_tc"), 96}, TR = {Crc("vrfw_mm_tr"), 24},
  P0 = {Crc("vrfw_mm_p0"), 24}, P1 = {Crc("vrfw_mm_p1"), 96}, P2 = {Crc("vrfw_mm_p2"), 12},
  PL = {Crc("vrfw_mm_pl"), 48}, PC = {Crc("vrfw_mm_pc"), 28}, PR = {Crc("vrfw_mm_pr"), 8},
}
-- the layers of THIS menu (set up with it, counted by the reveal, hidden by Finish)
Fixed.FREE_ORDER = {"Q0", "CARD", "Q2", "Q1", "Q3", "TL", "TC", "TR", "P0", "P1", "P2", "PL", "PC", "PR"}
local N = {
  ROW_ON = Crc("_text_list01_on"), ROW_OFF = Crc("_text_list01_off"),
  ROW_MESHES = {Crc("_list_icon_dmy_s01_on"), Crc("_list_icon_dmy_s01_off"), Crc("_list_icon_dmy_s01_ok"), Crc("_list_base_s01_ok"),
                Crc("_list_base_s01_on"), Crc("_list_base_s01_off"), Crc("_list_base_s01_ol")},
  BASE_TIME = Crc("_text_time01"), BASE_MESHES = {Crc("_system_line01"), Crc("_comma01"), Crc("_comma02")},
  SUB_TITLE = 1220590795,          -- _text_sub_title02 of the header
  CURSOR = Crc("cursor"), FOCUS = Crc("Focus"), ACTIVE = Crc("Active"), BUTTON = Crc("button"),
  QUAD = Crc("icon_new01"),        -- the cmn01_10 quad's sprite (the name its material uses)
  PHOTO = Crc("img_photo_dmy01"),  -- the photo frame's picture sprite
  PHOTO_RING = Crc("_photo_focus01"), PHOTO_PIN = Crc("_icon_photo_pin01"), PHOTO_FAV = Crc("_icon_photo_favorite01"),
  PHOTO_OK = Crc("_photo_frame_s01_ok"),
  TEXT = Crc("_text_guide01"),     -- the text node of the text layers
  BAND = Crc("_vs_top_guide_base01_line01"),   -- the retail band of the text layers (hidden)
}
N.BASE_PRIMS = {1162845628, 3567142029, 3057999962}

-- the screen's atlas (crates/plugins/mods_menu/src/atlas.rs) and its sprites
Fixed.ATLAS = Crc("#/menu/vrfw_mods/vrfw_mm_ui.g4tx")
local function SP(name)
  return Crc("vrfw_mm_" .. name)
end
Fixed.NTILES = 8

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
  ATTACH_TRACE = VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE,  -- (layer, idx, locator, bool)
  OPEN_LAYER = VRFW.commands.OPEN_LAYER,
  ANIME = VRFW.commands.PLAY_ANIME_TYPE,         -- CMND_PLAY_ANIME_TYPE (layer, idx, type, 0 in / 2 out, set)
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
            PROFILE = Crc("vrfw_mm_profile"),
            EXTRA3 = Crc("vrfw_mm_extra3")}
Fixed.SE_OK, Fixed.SE_BACK, Fixed.SE_NG, Fixed.SE_MOVE = 3848881948 --[[sy0000]], 202039849, 2086672038 --[[sy0003]], 2500047763 --[[sy0005]]
-- button guide icons (retail menu_text ids of the key glyphs) and inputs
Fixed.I_ENTER, Fixed.I_L1, Fixed.I_R1, Fixed.I_F4, Fixed.I_F1 = 2750714971 --[[<CMD_ENTER>]], 3020352056 --[[<CMD_FUNCL1>]], 1596629152 --[[<CMD_FUNCR1>]],
                                        1097287577 --[[<CMD_FUNC4>]], 203473330 --[[<CMD_FUNC1>]]
-- retail texts used when this mod's guide labels are not in menu_text (no text_engine): "ON" / "OFF", "Move"
Fixed.RT_ON, Fixed.RT_OFF, Fixed.RT_MOVE = 2951736153, 3639139279, 875903600
Fixed.G_ACCEPT = 1847312674 --[[Accept]]
-- key glyphs inside the mod's texts (the game draws them like in its own strings)
local K = {A = "<CMD_ENTER>", B = "<CMD_BACK>", L1 = "<CMD_FUNCL1>", R1 = "<CMD_FUNCR1>", L2 = "<CMD_FUNCL2>",
           R2 = "<CMD_FUNCR2>", START = "<CMD_FUNC1>", SELECT = "<CMD_FUNC2>", Y = "<CMD_FUNC3>", X = "<CMD_FUNC4>",
           L3 = "<CMD_FUNC5>", R3 = "<CMD_FUNC6>", LEFT = "<CMD_LEFT>", RIGHT = "<CMD_RIGHT>"}

local G = {
  -- The icon tab bar at the top left, right under the header: the Q key, one icon tab per section, the E key.
  TABBAR_X = 0, TAB_Y = 126, TAB_H = 48, TAB_KEY_W = 52, TAB_STEP = 100, TAB_SLANT = 9, TAB_ICON_H = 40,
  -- A tab's count badge: its height, and its centre from the tab's left edge and from the bar's top.
  TAB_BADGE_H = 22, TAB_BADGE_DX = 92, TAB_BADGE_DY = 8,
  -- The gaps from the tab bar to the tools row and from the tools row to the list box (the rows under the bar follow it).
  ROW_GAP = 6, BOX_GAP = 7,
  TOOLS_H = 42,
  ROW_SEARCH_X = 25, ROW_SEARCH_W = 300, ROW_FILTER_X = 335, ROW_FILTER_W = 150, ROW_SORT_X = 495, ROW_SORT_W = 160,
  PROF_X = 828, PROF_W = 204, PROF_H = 42,
  NOTICE_X = 1260, NOTICE_Y = 104, NOTICE_W = 620, NOTICE_H = 40,
  BOX_X = 0, BOX_W = 1000, BOX_BOTTOM = 1003, BOX_PAD = 15, BOX_R = 14,
  LIST_X = 22, ROW_W = 950, ROW_H = 46, ROW_STEP = 50, LIST_ROWS = 14,
  -- the Mods tab: the list pane at the left (its box, rows, scroll bar), the selected mod's page docked at the right
  LIST_PANE_W = 660, LIST_ROW_W = 610, LIST_SB_X = 640,
  BACKDROP_ALPHA = 0.92,     -- opacity of the panes' backdrop (the list box, the page body)
  COLS = 1,                  -- "Instalados" is one column (ui.sel / ui.top count rows)
  SB_X = 980, SB_W = 6,
  -- the info panel of the selected mod: its header bar (stripes, name, version), the white body under it
  PANEL_X = 1040, PANEL_W = 864, PANEL_HEAD = 54, PANEL_BODY_H = 612, PANEL_H = 686,
  PANEL_R = 14,
  PANEL_DY = -109,           -- the info panel's top above the list box's top (its body starts under its header bar)
  WIN_X = 690, WIN_W = 1210,   -- the docked page: the list box's top to its bottom
  COVER_W = 142, COVER_H = 80,
  BAND_H = 96, VTABS_H = 56, FOOT_H = 64,   -- a mod's page: header band, view tabs, shortcut bar
  INFO_TEXT_W = 620,         -- the page's information view: width of the description column
  MOD_LIST_W = 650, MOD_PANE_X = 1410, MOD_PANE_W = 460, MOD_PANE_HEAD = 48,
  MOD_VER_W = 150, MOD_NOTES = 3, MOD_CHIPS = 3,   -- the version column, the sheet's points and requirement chips
  Q = 36,                    -- the cmn01_10 quad side
  TXT_X = 48, TXT_Y = 915, TXT_W = 800, TXT_MID = 949,   -- the text node of the text layers (mainmenu90_05): left, top, retail box width, middle
  PX = 14.5,                -- width of one Latin character at text scale 1 (28 px font): the estimate when the game measures no text
  -- the top-anchored y keys a header mod's top_dy moves (CE.apply_layout); TXT_Y stays
  SHIFT_Y = {"TAB_Y", "TOOLS_Y", "PROF_Y", "NOTICE_Y", "BOX_Y", "LIST_Y", "PANEL_Y", "PANEL_BODY_Y", "WIN_Y"},
}
-- The rows under the tab bar follow it: the tools row, the list box and its first row, the docked page and the info panel.
G.TOOLS_Y = G.TAB_Y + G.TAB_H + G.ROW_GAP
G.PROF_Y = G.TOOLS_Y
G.BOX_Y = G.TOOLS_Y + G.TOOLS_H + G.BOX_GAP
G.LIST_Y = G.BOX_Y + G.BOX_PAD
G.WIN_Y = G.BOX_Y
G.WIN_H = G.BOX_BOTTOM - G.WIN_Y
G.PANEL_Y = G.BOX_Y + G.PANEL_DY
G.PANEL_BODY_Y = G.PANEL_Y + G.PANEL_HEAD + 20

-- the tabs in their order on the bar
local TAB = {INSTALLED = 1, SETTINGS = 2, PROBLEMS = 3, ABOUT = 4, CREDITS = 5}

local have = false          -- the ModLoader answers CMND_VRFW_LOADER_MODS_COUNT
local mods = {}
local base_mod = nil        -- framework metadata, never a card or load-order row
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
    tab = TAB.INSTALLED,     -- TAB: installed mods, every active mod's settings, problems, about, credits
    zone = "grid",           -- Instalados: "grid" | "bar" (search, filter, sort)
    bar = 1,                 -- 1 search, 2 filter, 3 sort
    sel = 1, top = 0,
    osel = 1, otop = 1,      -- load order list
    psel = 0, ptop = 0, pfilter = 1,
    ctop = 0,                -- the Credits tab's first row shown
    all_settings = {srow = 1, szone = "rows", btn = 1},   -- the Settings tab's focused row
    query = "", filter = 1, sort = 1,
    popup = nil,             -- the docked page of the selected mod: {kind = "mod", id = …, btn = 1, view = …}
    pane = "list",           -- the Mods tab's pane the keys go to: "list" | "page"
    page = nil,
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

local function ExtraFor(id)
  for _, e in ipairs(Extras()) do
    if e.fn == id then
      return e
    end
  end
  return nil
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

-- the mods the grid shows: search, filter, sort
-- true when mod m passes the list's search q (folded) and view filter f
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

local function Shown()
  local q = Fold(ui.query)
  local f = Fixed.FILTERS[ui.filter]
  local out = {}
  for _, m in ipairs(mods) do
    -- a module mod is a row of its parent's page, not a card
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
    -- the framework's row stays first in every sort: its page holds its information, problems and settings
    table.insert(out, 1, base_mod)
  end
  return out
end

-- the load order list: switched-on mods (top = highest priority), then a header, then the others
local function OrderRows()
  local on, off = {}, {}
  for _, m in ipairs(mods) do
    -- a module mod is not a row of its own: it loads with its parent and moves with it
    if m.family == nil then
      if m.enabled then on[#on + 1] = m else off[#off + 1] = m end
    end
  end
  local rows = {{head = true, first = true, text = T("order_on", #on)}}
  for _, m in ipairs(on) do rows[#rows + 1] = {m = m} end
  rows[#rows + 1] = {head = true, text = T("order_off", #off)}
  for _, m in ipairs(off) do rows[#rows + 1] = {m = m} end
  return rows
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

-- the picture of a mod: (texture crc, card sprite crc, large sprite crc) or nil (placeholder)
local thumbs = {}
local function Thumb(m)
  if thumbs[m.id] == nil then
    local path, card, large = Call(M.THUMB, m.id)
    if type(path) == "string" and path ~= "" then
      thumbs[m.id] = {Crc(path), Crc(card), Crc(large), path}
    elseif m.preview then
      -- a preview.g4tx the ModLoader serves (built by the app): vrfw_mods/preview/<id>.g4tx, 16:9 sprites _t / _l
      local p = "#/menu/vrfw_mods/preview/" .. m.id .. ".g4tx"
      thumbs[m.id] = {Crc(p), Crc("vrfw_mp_" .. m.id .. "_t"), Crc("vrfw_mp_" .. m.id .. "_l"), p}
    else
      thumbs[m.id] = false
    end
  end
  local t = thumbs[m.id]
  if t then
    CE.texture(t[4])
  end
  return t or nil
end

local function TileOf(id)
  return Crc(id) % Fixed.NTILES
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

-- the icon of a mod's mod.toml (`icon`): (texture crc, sprite crc) or nil (the initials in the grey frame)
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

local overflow = 0
local function Slot(key)
  local L = FREE[key]
  if L == nil then
    return nil
  end
  local i = used[key] or 0
  if i >= L[2] - (key == Fixed.MEASURE and 1 or 0) then   -- the MEASURE layer's last instance only measures
    overflow = overflow + 1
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

-- A quad of the atlas (or of a texture asked through CE.texture): top-left x, y, w x h. A quad of a texture still loading
-- takes its instance hidden: the game draws its missing-sprite mark for a sprite of a texture not in yet (the list tab
-- icons on the Mods screen's first frames), and the drawing TextureIn runs once it is in shows it.
local function Quad(key, sprite, x, y, w, h, alpha, tex)
  local i = Slot(key)
  if i == nil then
    return nil
  end
  local L = FREE[key][1]
  Set(L, i, "vis", C.LAYER_VISIBLE, L, i, not tex_loading[tex])
  Set(L, i, "sc", C.SCALE, L, w / G.Q, h / G.Q, 1, i)
  Set(L, i, "sp", C.SPRITE, L, tex or Fixed.ATLAS, sprite, N.QUAD, 0, i)
  Set(L, i, "pos", C.POS, L, x + w / 2, -(y + h / 2), 0, i)
  Set(L, i, "a", C.ALPHA, L, i, 0, alpha or 1)
  return i
end

-- The retail plate a game picture icon sits on (the list tabs' icon base), its size and the icon's inset and aspect.
-- OVER: the layer drawn above each base layer, where the picture goes (two quads of one layer have no fixed order).
Fixed.ICON_BASE = {atlas = "#/menu/20_cmn/cmn06/cmn06_20/cmn06_20.g4tx", sprite = Crc("icon_base01"), W = 92, H = 52, INSET = 2,
                   ICON_ASPECT = 3 / 2, OVER = {Q1 = "Q3", P1 = "P2"}}

-- Mod m's icon in the square slot (x, y, s) of layer q: a game picture on the retail icon base as wide as the slot, a PNG
-- icon filling the slot. False when the mod has no icon (the caller draws its initials).
function CE.draw_icon(q, m, x, y, s, alpha)
  local ic = m ~= nil and IconOf(m) or nil
  if ic == nil then
    return false
  end
  if not ic[4] then
    Quad(q, ic[2], x, y, s, s, alpha, ic[1])
    return true
  end
  local over = Fixed.ICON_BASE.OVER[q]
  if over == nil then
    logger.once("icon_layer:" .. q, "game picture icons are not drawn on layer", q, "(no layer above it): initials instead")
    return false
  end
  local bh = s * Fixed.ICON_BASE.H / Fixed.ICON_BASE.W
  local by = y + (s - bh) / 2
  local ih = bh - 2 * Fixed.ICON_BASE.INSET
  local iw = ih * Fixed.ICON_BASE.ICON_ASPECT
  if Quad(over, ic[2], x + (s - iw) / 2, by + Fixed.ICON_BASE.INSET, iw, ih, alpha, ic[1]) == nil then
    logger.once("icon_slot:" .. over, "layer", over, "has no free instance for a game picture icon: initials instead")
    return false
  end
  Quad(q, Fixed.ICON_BASE.sprite, x, by, s, bh, alpha, CE.texture(Fixed.ICON_BASE.atlas))
  return true
end

-- a text anchored at x (left / centre / right edge by the layer: TL / TC / TR, PL / PC / PR), vertical middle y, opacity
-- alpha (1 when nil), drawn in colour rgb (0xRRGGBB; its own style colours when nil)
Fixed.ALIGN = {TL = 0, TC = 1, TR = 2, PL = 0, PC = 1, PR = 2}
-- One text node of layer `key` drawing s (never wider than its box) anchored at x by the layer's alignment.
local function TextNode(key, s, x, y, sc, alpha, rgb)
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
local function Txt(key, s, x, y, sc, alpha, rgb)
  if s == nil or s == "" then
    return nil
  end
  sc = sc or 1
  if INK ~= "[CB]" then
    s = (string.gsub(s, "%[CB%]", INK))
  end
  if Width(s) <= BoxW() then
    return TextNode(key, s, x, y, sc, alpha, rgb)
  end
  local parts = NodeParts(s)
  local last = parts[#parts]
  local total = last.x + last.w
  local a = Fixed.ALIGN[key]
  local left = a == 0 and x or (a == 1 and x - total * sc / 2 or x - total * sc)
  local first = nil
  for _, p in ipairs(parts) do
    local px = left + p.x * sc
    local i = TextNode(key, p.text, a == 0 and px or (a == 1 and px + p.w * sc / 2 or px + p.w * sc), y, sc, alpha, rgb)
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

-- The game's list tab icons (the box of the «Installed» tab), drawn like the retail tab bar draws them: lit / off sprites.
Fixed.TAB_ICON_ATLAS = VRFW.atlases.LIST_TAB_ICONS

-- Each tab declares its icon (lit and off sprites, of the game's tab icon atlas or of the screen's atlas when atlas is
-- nil), its count badge (alert = the red badge) and whether it can be opened; a tab with enabled = false is drawn dimmed and skipped.
local TABS = {
  [TAB.INSTALLED] = {enabled = true, atlas = Fixed.TAB_ICON_ATLAS, lit = Crc("icon_list_tab_battle01"), off = Crc("icon_list_tab_battle01_off"),
                     count = function() return cnt.mods or #mods end},
  [TAB.SETTINGS] = {enabled = true, lit = SP("tab_gear"), off = SP("tab_gear_off"), count = function() return CE.all_settings_count() end},
  [TAB.PROBLEMS] = {enabled = true, lit = SP("tab_warn"), off = SP("tab_warn_off"), alert = true,
                    count = function() return CE.problem_count() end},
  -- the framework's version and the third-party attribution, then everyone credited (160_about_tabs.lua)
  [TAB.ABOUT] = {enabled = true, atlas = Fixed.TAB_ICON_ATLAS, lit = Crc("icon_list_tab_datafile05"), off = Crc("icon_list_tab_datafile05_off"),
                 count = function() return 0 end},
  [TAB.CREDITS] = {enabled = true, atlas = Fixed.TAB_ICON_ATLAS, lit = Crc("icon_list_tab_bookmark01"), off = Crc("icon_list_tab_bookmark01_off"),
                   count = function() return 0 end},
}

-- Tab k's count badge at the top right of its cell (none at 0): layer q, the selected tab's colour when sel.
local function DrawTabBadge(q, k, x, sel)
  local n = Int(TABS[k].count())
  if n <= 0 then
    return
  end
  local s = n > 999 and "999+" or tostring(n)
  local h = G.TAB_BADGE_H
  local w = math.max(h, Width(s, 0.56) + 14)
  local cx, cy = x + G.TAB_BADGE_DX, G.TAB_Y + G.TAB_BADGE_DY
  local sprite = TABS[k].alert and "tab_badge_alert" or (sel and "tab_badge_sel" or "tab_badge")
  Quad(q, SP(sprite), cx - w / 2, cy - h / 2, w, h)
  Txt("TC", "[CW]" .. s .. "[C]", cx, cy, 0.56)
end

-- The icon tab bar at the top left (the retail list tab bar): the Q key, one icon tab per section with its count, the E key.
-- Layers: the dark bar on Q0, its gold middle on Q2, the selected tab's blue plate and the other tabs' icons on Q1, the
-- selected tab's icon and badge above its plate on Q3 (two quads of one layer have no fixed order).
local function DrawTabs()
  local y, h, slant, step = G.TAB_Y, G.TAB_H, G.TAB_SLANT, G.TAB_STEP
  local gold_x = G.TABBAR_X + G.TAB_KEY_W
  local gold_end = gold_x + #TABS * step
  local bar_end = gold_end + G.TAB_KEY_W
  Quad("Q0", SP("tab_dark"), G.TABBAR_X, y, bar_end - G.TABBAR_X, h)
  Quad("Q0", SP("tab_dark_end"), bar_end, y, slant, h)
  Quad("Q2", SP("tab_gold_start"), gold_x, y, slant, h)
  Quad("Q2", SP("tab_gold"), gold_x + slant, y, gold_end - gold_x - slant, h)
  Quad("Q2", SP("tab_gold_end"), gold_end, y, slant, h)
  local plate = CE.texture(Fixed.ICON_BASE.atlas)
  for k = 1, #TABS do
    local tab = TABS[k]
    local x = gold_x + (k - 1) * step
    local sel = ui.tab == k
    local hot = mouse.on and mouse.hot == "tab" .. k and not sel and tab.enabled
    local icon_tex = tab.atlas ~= nil and CE.texture(tab.atlas) or nil
    local ih = G.TAB_ICON_H
    local iw = ih * Fixed.ICON_BASE.ICON_ASPECT
    local ix, iy = x + (step + slant - iw) / 2, y + (h - ih) / 2
    if sel then
      -- the retail selected tab: the blue plate (dimmed while a page holds the keys), the lit icon over it
      Quad("Q1", Fixed.ICON_BASE.sprite, x, y, step + slant, h, ui.page ~= nil and 0.45 or 1, plate)
      Quad("Q3", tab.lit, ix, iy, iw, ih, nil, icon_tex)
      DrawTabBadge("Q3", k, x, true)
    else
      -- a tab on the gold: its off icon, lit while the pointer is on it
      Quad("Q1", hot and tab.lit or tab.off, ix, iy, iw, ih, tab.enabled and 1 or 0.45, icon_tex)
      DrawTabBadge("Q1", k, x, false)
    end
    if ui.page == nil and tab.enabled then
      Hit(x, y, step, h, "tab" .. k, function() SwitchTab(k) end)
    end
  end
  if ui.page == nil and #TABS > 1 then
    Txt("TC", K.L2, G.TABBAR_X + G.TAB_KEY_W / 2, y + h / 2, 0.8)
    Txt("TC", K.R2, gold_end + slant / 2 + G.TAB_KEY_W / 2, y + h / 2, 0.8)
  end
  -- the profile (the last button of the row under the tabs)
  if have then
    local s = T("profile", ProfileName())
    if cnt.profiles > 1 then
      s = s .. " (" .. (cnt.profile + 1) .. "/" .. cnt.profiles .. ")"
    end
    local pfoc = mouse.hot == "profile" or (ui.tab == TAB.INSTALLED and ui.zone == "bar" and ui.bar == 4 and not CE.page_focused() and ui.page == nil)
    CE.row_tool(G.PROF_X, {id = "profile", key = K.X, text = s, value = ProfileName(), w = G.PROF_W,
                          act = function() StartCo(ProfileFlow) end}, ui.page == nil, pfoc)
  end
end

local function FilterLabel()
  return T("filter_" .. Fixed.FILTERS[ui.filter])
end

local function SortLabel()
  return T("sort_" .. Fixed.SORTS[ui.sort])
end

-- same places, the count inside the search box -------------------------------------------------------------------------

-- the search box: s = {query, hint (text key), count (nil = none), foc, on, id (hit id), act (click)}
function CE.row_search(s)
  local x, y, w, h = s.x or G.ROW_SEARCH_X, G.TOOLS_Y, G.ROW_SEARCH_W, G.TOOLS_H
  local cy = y + h / 2
  Quad("Q0", SP(s.foc and "search2_sel" or "search2"), x, y, w, h, s.on and 1 or 0.45)
  -- the typed text or the hint ends left of the count (right-aligned before the key), so the two never overlap
  local count = s.on and s.count ~= nil and Cut(s.count, Fit(w / 2 - 30, 0.56)) or nil
  local right = s.on and (x + w - 50) or (x + w - 12)
  local room = right - (x + 20) - (count ~= nil and (Width(count, 0.56) + 12) or 0)
  local q = (s.query or "") ~= "" and ("[CB]" .. Cut(s.query, Fit(room, 0.72)) .. "[C]") or ("[CWG]" .. Cut(T(s.hint), Fit(room, 0.72)) .. "[C]")
  Txt("TL", q, x + 20, cy, 0.72)
  if not s.on then
    return
  end
  Txt("TR", "[CWG]" .. K.R3 .. "[C]", x + w - 12, cy, 0.66)
  if count ~= nil then
    -- the count, small, inside the box
    Txt("TR", "[CWG]" .. count .. "[C]", x + w - 50, cy, 0.56)
  end
  Hit(x, y, w, h, s.id or "search", s.act)
end

function CE.row_tool(x, t, live, foc)
  local y, h, tw = G.TOOLS_Y, G.TOOLS_H, t.w or G.ROW_FILTER_W
  local cy = y + h / 2
  Quad("Q0", SP(foc and "tool2_sel" or "tool2"), x, y, tw, h, live and 1 or 0.45)
  Txt("TL", (live and "" or "[CWG]") .. t.key .. (live and "" or "[C]"), x + 16, cy, 0.68)
  -- "View: All" when it fits, else the value alone after its key (the key is the control's icon)
  local label = Fits(t.text, Fit(tw - 64, 0.66)) and t.text or t.value
  Txt("TL", (live and "" or "[CWG]") .. Cut(label, Fit(tw - 64, 0.66)) .. (live and "" or "[C]"), x + 50, cy, 0.66)
  if live then
    Hit(x, y, tw, h, t.id, t.act)
  end
end

-- the row under the tabs: search | Ver | Orden (| Perfil, DrawTabs), in the same places on both tabs.
local function DrawToolbar(shown)
  if have and cnt.changes > 0 then
    -- the restart notice: above the row, right of the header
    Quad("Q0", SP("notice"), G.NOTICE_X, G.NOTICE_Y, G.NOTICE_W, G.NOTICE_H)
    local s = cnt.changes == 1 and T("band1") or T("band", cnt.changes)
    Txt("TL", "[CB]" .. Cut(s, Fit(G.NOTICE_W - 60, 0.66)) .. "[C]", G.NOTICE_X + 46, G.NOTICE_Y + G.NOTICE_H / 2, 0.66)
  end
  if ui.page ~= nil then
    CE.draw_page_row(ui.page)
    return
  end
  if ui.tab == TAB.PROBLEMS then
    CE.draw_problem_filters()
    return
  end
  if ui.tab == TAB.ABOUT or ui.tab == TAB.CREDITS then
    return
  end
  local tab = ui.tab
  local focus = tab == TAB.INSTALLED and ui.zone == "bar"
  CE.row_search({on = tab == TAB.INSTALLED, query = ui.query, hint = "search_hint", foc = (focus and ui.bar == 1) or mouse.hot == "search",
             count = (tab == TAB.INSTALLED and have) and T("count_short", #shown - ((shown[1] ~= nil and shown[1] == base_mod) and 1 or 0), cnt.mods or #mods, cnt.active) or nil,
             act = function() StartCo(SearchFlow) end})
  -- View / Order: "Installed" only (drawn off elsewhere: the row never moves)
  local tools = {{x = G.ROW_FILTER_X, w = G.ROW_FILTER_W, id = "filter", key = K.L3, text = T("filter", FilterLabel()), value = FilterLabel(), bar = 2, act = function() CycleFilter(1) end},
                 {x = G.ROW_SORT_X, w = G.ROW_SORT_W, id = "sort", key = K.SELECT, text = T("sort", SortLabel()), value = SortLabel(), bar = 3, act = function() CycleSort(1) end}}
  for _, t in ipairs(tools) do
    local live = tab == TAB.INSTALLED
    CE.row_tool(t.x, t, live, live and ((focus and ui.bar == t.bar) or mouse.hot == t.id))
  end
end

-- state badge of a mod (the list row's tag and the page's pill): sprite, text
local function Badge(m)
  if m.enabled and m.state == 1 then
    return "pill_red", T("badge_skip")
  elseif m.pending then
    return "pill_amber", T(m.enabled and "badge_will_on" or "badge_will_off")
  elseif m.enabled then
    return "pill_green", T("card_on")
  end
  return "pill_grey", T("card_off")
end

local function DrawScrollbar(total_rows, first, visible, x, y0, h, set)
  if total_rows <= visible then
    return
  end
  Quad("Q2", SP("track"), x, y0, G.SB_W, h)
  local th = math.max(40, h * visible / total_rows)
  local ty = y0 + (h - th) * first / math.max(1, total_rows - visible)
  Quad("Q1", SP("thumb"), x, ty, G.SB_W, th)
  if set ~= nil then
    local n = total_rows - visible
    Hit(x - 10, y0, G.SB_W + 20, h, "sbar", function()
      mouse.drag = {y0 = y0, h = h, th = th, n = n, set = set}
      CE.drag_to(mouse.y)
    end)
  end
end

local function DrawGrid()
  local shown = Shown()
  CE.list_box(G.LIST_PANE_W)
  if not have or #shown == 0 then
    -- one white plate with the reason, the panel empty
    local title = (not have) and "" or (#mods == 0 and T("empty_title") or T("no_match_title"))
    local desc = (not have) and T("noloader") or (#mods == 0 and T("empty_desc") or T("no_match_desc"))
    Quad("Q2", SP("white"), G.LIST_X, G.LIST_Y, G.LIST_ROW_W - 12, 200)
    local y = G.LIST_Y + 44
    if title ~= "" then
      Txt("TL", "[CN]" .. Cut(title, Fit(G.LIST_ROW_W - 80, 1.0)) .. "[C]", G.LIST_X + 30, y, 1.0)
      y = y + 46
    end
    for i, l in ipairs(Wrap(desc, Fit(G.LIST_ROW_W - 80, 0.78), 3)) do
      Txt("TL", "[CB]" .. l .. "[C]", G.LIST_X + 30, y + (i - 1) * 34, 0.78)
    end
    return shown
  end
  for k = 0, G.LIST_ROWS - 1 do
    local n = ui.top + k + 1
    local m = shown[n]
    if m ~= nil then
      local cur = ui.zone == "grid" and n == ui.sel
      CE.list_row(k, m, cur and not CE.page_focused(), "card" .. m.id, "btn" .. m.id, function() SelectMod(m.id) Draw() end, nil, cur)
    end
  end
  DrawScrollbar(#shown, ui.top, G.LIST_ROWS, G.LIST_SB_X, G.LIST_Y, G.LIST_ROWS * G.ROW_STEP - (G.ROW_STEP - G.ROW_H), function(f)
    ui.top = f
    ui.sel = math.max(ui.top + 1, math.min(ui.sel, ui.top + G.LIST_ROWS))
    ui.zone = "grid"
  end)
  return shown
end

-- right-hand information panel of the list pages: title bar + lines {text, scale}
local function DrawPanel(title, lines)
  CE.panel_frame()
  Txt("TL", Cut(title, Fit(G.PANEL_W - 160, 1.0)), G.PANEL_X + 96, G.PANEL_Y + G.PANEL_HEAD / 2, 1.0)
  local x, w = G.PANEL_X + 30, G.PANEL_W - 60
  local y = G.PANEL_BODY_Y + 36
  for _, l in ipairs(lines) do
    if l.gap then
      y = y + l.gap
    else
      local sc = l.sc or 0.78
      for _, t in ipairs(Wrap(l.t, Fit(w, sc), l.max or 3)) do
        if y < G.PANEL_BODY_Y + G.PANEL_BODY_H - 24 then
          Txt("TL", (l.c or "[CB]") .. t .. "[C]", x, y, sc)
        end
        y = y + math.floor(34 * sc / 0.78)
      end
    end
  end
end

local function UpdateButtonGuide()
  local texts, icons, offs, cmds = {}, {}, {}, {}
  local function add(text, icon, cmd, off)
    if text ~= nil then
      texts[#texts + 1], icons[#icons + 1], offs[#offs + 1], cmds[#cmds + 1] = text, icon, off or 18, cmd
    end
  end
  local m = nil
  if CE.page_focused() then
    m = ModById(ui.popup.id)
  elseif ui.page == nil and ui.tab == TAB.INSTALLED and ui.zone == "grid" then
    m = Shown()[ui.sel]
  elseif ui.page == nil and ui.tab == TAB.PROBLEMS then
    -- "Problems": A opens the page of the focused problem's mod
    if CE.problem_mod() ~= nil then
      add(TextId("g_open_mod") or TextId("g_details"), Fixed.I_ENTER, Crc("CMD_ENTER"))
    end
  end
  if ui.page ~= nil or (ui.tab == TAB.INSTALLED and ui.zone == "bar") then
    -- a list page or the top row: A (a text the game lacks: "Accept")
    add(Fixed.G_ACCEPT, Fixed.I_ENTER, Crc("CMD_ENTER"), 0)
  elseif CE.page_focused() then
    -- the page's own buttons show their keys (A, Y, L1 / R1): no second copy at the bottom
  elseif have and m ~= nil then
    if m.enabled and m.family == nil and m.pos > 0 and ui.tab == TAB.INSTALLED and ui.zone == "grid" then
      texts, icons, offs, cmds = {0, TextId("g_order") or Fixed.RT_MOVE}, {Fixed.I_L1, Fixed.I_R1}, {0, 54}, {Crc("CMD_FUNCL1"), Crc("CMD_FUNCR1")}
    end
    if m ~= base_mod then
      add(TextId("g_toggle") or (m.enabled and Fixed.RT_OFF or Fixed.RT_ON), Fixed.I_ENTER, Crc("CMD_ENTER"))
    end
    if not CE.page_focused() then
      add(TextId("g_details"), Fixed.I_F1, Crc("CMD_FUNC1"))
    end
  end
  if have and ui.page == nil and not CE.page_focused() then
    add(TextId("g_profile"), Fixed.I_F4, Crc("CMD_FUNC4"))
  end
  if ui.page == nil and not CE.page_focused() then
    for _, e in ipairs(Extras()) do
      local id = type(e.key) == "string" and TextIdKey(e.key) or nil
      if id ~= nil and type(e.icon) == "number" and type(e.cmd) == "number" then
        add(id, e.icon, e.cmd)
      end
    end
  end
  -- sent only when it changes (it is rebuilt by the engine: a flicker at every key otherwise)
  local sig = table.concat(texts, ",") .. "|" .. table.concat(icons, ",") .. "|" .. table.concat(cmds, ",")
  if sent.guide ~= sig then
    sent.guide = sig
    funcLuaMenuCommand(C.GUIDE_SET, MENU, Fixed.L_BTN_GUIDE, texts, icons, offs, {}, {})
    funcLuaMenuCommand(C.GUIDE_CMD, MENU, Fixed.L_BTN_GUIDE, cmds)
  end
end

local function ClampGrid(shown)
  local n = #shown
  if n == 0 then
    ui.sel, ui.top = 1, 0
    return
  end
  ui.sel = math.max(1, math.min(ui.sel, n))
  local row = math.floor((ui.sel - 1) / G.COLS)
  if row < ui.top then
    ui.top = row
  elseif row >= ui.top + G.LIST_ROWS then
    ui.top = row - G.LIST_ROWS + 1
  end
  ui.top = math.max(0, math.min(ui.top, math.max(0, math.ceil(n / G.COLS) - G.LIST_ROWS)))
end

local function DrawToast()
  if ui.toast ~= nil and ui.popup == nil then
    -- under the info panel (the top rows are full)
    local y = G.PANEL_BODY_Y + G.PANEL_BODY_H + 14
    Quad("Q0", SP("night"), G.PANEL_X, y, G.PANEL_W, 44)
    Txt("TC", Cut(ui.toast, Fit(G.PANEL_W - 30, 0.64)), G.PANEL_X + G.PANEL_W / 2, y + 22, 0.64)
  end
end

local function DrawScreen()
  if not CE.ready() then
    return
  end
  CE.dock_sync()
  Begin()
  DrawHeader()
  DrawTabs()
  DrawToolbar(ui.page == nil and ui.tab == TAB.INSTALLED and Shown() or {})
  if ui.page ~= nil then
    Screen.draw_page()
  elseif ui.tab == TAB.INSTALLED then
    ClampGrid(Shown())
    DrawGrid()
  elseif ui.tab == TAB.SETTINGS then
    CE.draw_all_settings()
  elseif ui.tab == TAB.PROBLEMS then
    CE.draw_problems()
  elseif ui.tab == TAB.ABOUT then
    CE.draw_about()
  else
    CE.draw_credits()
  end
  if ui.popup ~= nil then
    Screen.draw_details()
  end
  DrawToast()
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
  ui.toast, ui.toast_t = s, 150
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

-- the mod the keys act on: the popup's, the grid's selected card, the load order's row
local function Focused()
  if CE.page_focused() then
    return ModById(ui.popup.id)
  end
  if ui.page ~= nil then
    return nil
  end
  if ui.tab == TAB.INSTALLED and ui.zone == "grid" then
    return Shown()[ui.sel]
  elseif ui.tab == TAB.PROBLEMS then
    return CE.problem_mod()
  end
  return nil
end

-- keep the selection on mod `id` (grid and load order)
function SelectMod(id)
  local shown = Shown()
  for k, m in ipairs(shown) do
    if m.id == id then
      ui.sel = k
      ui.zone = "grid"
    end
  end
  for k, r in ipairs(OrderRows()) do
    if r.m ~= nil and r.m.id == id then
      ui.osel = k
    end
  end
end

function Toggle()
  local m = Focused()
  if not have or m == nil or m == base_mod then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    if not have then
      Message(T("noloader"))
    end
    return
  end
  local id = m.id
  local active_modules = RV.active_modules(m)
  if m.enabled and active_modules > 0 and not Ask(T("confirm_family_off", NameOf(id), active_modules)) then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    return
  end
  local ok, msg = RV.switch_mod(m, not m.enabled)
  if ok ~= true then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    Message(T("fail"))
    Draw()
    return
  end
  funcLuaCommand(C.SE, Fixed.SE_OK)
  changed = true
  SelectMod(id)
  Toast(msg)
  Draw()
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

-- a "Modules" row of a mod's page: its module mod switched on / off (with the family rules of RV.switch_mod)
function RV.toggle_module(mm)
  local ok, msg = RV.switch_mod(mm, not mm.enabled)
  funcLuaCommand(C.SE, ok and Fixed.SE_OK or Fixed.SE_NG)
  if ok then
    changed = true
    RV.cache = {}
  end
  Toast(ok and msg or T("fail"))
  Draw()
end

function Order(delta)
  -- the load order is edited from the mods list (its rows or a mod's page), not from the top row or a list page
  if ui.page ~= nil or ui.tab ~= TAB.INSTALLED or ui.zone ~= "grid" then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    return
  end

  local m = Focused()
  -- a module mod has no place of its own: it moves with its parent
  if not have or m == nil or not m.enabled or m.family ~= nil or m.pos == 0 then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    return
  end
  if Fixed.SORTS[ui.sort] ~= "order" then
    -- another sort shows the list out of load order: it returns to load order first, the move happens on the next press
    ui.sort = 1
    SelectMod(m.id)
    funcLuaCommand(C.SE, Fixed.SE_MOVE)
    Toast(T("sort", SortLabel()))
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
      Draw()
    end
    return
  end
  funcLuaCommand(C.SE, Fixed.SE_MOVE)
  changed = true
  local id = m.id
  ReadAll()
  SelectMod(id)
  local n = ModById(id)
  Toast(T("toast_order", NameOf(id), n and n.pos or 0, cnt.active))
  Draw()
end

function OpenDetails()
  local m = Focused()
  if m == nil then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    return
  end
  funcLuaCommand(C.SE, Fixed.SE_OK)
  RV.cache = {}
  local view, srow = nil, 1
  if ui.tab == TAB.PROBLEMS then
    -- from "Problems": the page opens on the view that lists the focused problem
    view = CE.problem_view()
  end
  if ui.tab ~= TAB.INSTALLED then
    -- the page lives in the Mods tab: go there with the mod selected (the search and the filter cleared when they hide it)
    ui.tab, ui.zone = TAB.INSTALLED, "grid"
    SelectMod(m.id)
    local s = Shown()[ui.sel]
    if s == nil or s.id ~= m.id then
      ui.query, ui.filter, ui.sel, ui.top = "", 1, 1, 0
      SelectMod(m.id)
    end
  end
  if view ~= nil or ui.popup == nil or ui.popup.id ~= m.id then
    ui.popup = CE.new_page(m, view, srow)
  end
  ui.pane = "page"
  Draw()
end

-- B on the page: the page it was opened from, else the focus back to the list (the page stays docked)
function ClosePopup()
  funcLuaCommand(C.SE, Fixed.SE_BACK)
  local p = ui.popup
  if p ~= nil and p.back ~= nil then
    ui.popup = p.back
    SelectMod(ui.popup.id)
  else
    ui.pane = "list"
    if p ~= nil then
      SelectMod(p.id)
    end
  end
  Draw()
end

-- The keys go to the docked page.
function CE.page_focused()
  return ui.popup ~= nil and ui.pane == "page"
end

-- A fresh page of mod m on view `view` (its default when m has no such view: the modules of a mod with modules, else the information).
function CE.new_page(m, view, srow)
  local known = false
  for _, v in ipairs(RV.views(m)) do
    known = known or v == view
  end
  if not known then
    view = RV.has_modules(m) and "modules" or "info"
  end
  return {kind = "mod", id = m.id, btn = 1, view = view, top = 0, srow = srow or 1, stop = 0, szone = "rows", mrow = 1}
end

-- The docked page follows the list: the selected mod's page (on the same view) while the list has the keys; none outside the Mods tab.
function CE.dock_sync()
  if ui.page ~= nil then
    return
  end
  if ui.tab ~= TAB.INSTALLED then
    ui.popup, ui.pane = nil, "list"
    return
  end
  if CE.page_focused() then
    return
  end
  local m = Shown()[ui.sel]
  if m == nil then
    ui.popup, ui.pane = nil, "list"
  elseif ui.popup == nil or ui.popup.id ~= m.id or ui.popup.back ~= nil then
    ui.popup = CE.new_page(m, ui.popup and ui.popup.view or nil)
  end
end

-- The mod page's tabs: L2 / R2 move to the previous / next view of RV.views (the full description closes first)
function RV.switch(d)
  local p = ui.popup
  local m = p and ModById(p.id)
  if m == nil then
    return
  end
  local views = RV.views(m)
  local k = 1
  for i, v in ipairs(views) do
    if v == p.view then
      k = i
    end
  end
  RV.go(views[(k - 1 + d) % #views + 1])
end

function RV.open_child(id, view)
  local o = ModById(id)
  if o == nil or ui.popup == nil or o.id == ui.popup.id then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    return
  end
  funcLuaCommand(C.SE, Fixed.SE_OK)
  ui.popup = {kind = "mod", id = o.id, btn = 1, view = view or "info", top = 0, srow = 1, stop = 0, szone = "rows", mrow = 1,
              back = ui.popup}
  ui.pane = "page"
  SelectMod(o.id)
  Draw()
end

function RV.module_toggle(m, n)
  local r = RV.module_rows(m)[n]
  if r == nil then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    return
  end
  if r.mod == nil then
    RV.change(m, 1, r.opt)
    return
  end
  local need = RV.module_need(r.mod)
  if need ~= nil and not r.mod.enabled then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    Toast(T("module_needs", need))
    Draw()
    return
  end
  RV.toggle_module(r.mod)
end

function RV.modules_move(m, id)
  local p, n = ui.popup, #RV.module_rows(m)
  local d = (id == FN.UP and -1) or (id == FN.DOWN and 1) or (id == FN.LEFT and -RV.MOD_ROWS) or RV.MOD_ROWS
  local k = math.max(1, math.min(n, (p.mrow or 1) + d))
  funcLuaCommand(C.SE, k ~= p.mrow and Fixed.SE_MOVE or Fixed.SE_NG)
  p.mrow = k
  Draw()
end

function RV.module_open(m)
  local r = RV.module_rows(m)[ui.popup.mrow or 1]
  if r == nil or r.mod == nil then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    return
  end
  RV.open_child(r.mod.id)
end

function RV.decide()
  local p = ui.popup
  local m = ModById(p.id)
  local v = RV.view()
  if m == nil or p.full then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    return
  end
  if v == "info" then
    local t = RV.info_target(m)
    if t.kind == "chip" then
      RV.open_child(t.id)
    elseif t.kind == "desc" then
      RV.open_full()
    else
      StartCo(Toggle)
    end
  elseif v == "modules" then
    RV.module_toggle(m, p.mrow or 1)
  elseif v == "settings" and #RV.set_rows(m) > 0 and p.szone ~= "buttons" then
    RV.activate(m, p.srow or 1)
  else
    StartCo(Toggle)
  end
end

function RV.key(id)
  local p = ui.popup
  local m = ModById(p.id)
  if m == nil then
    return
  end
  local v = RV.view()
  local arrow = id == FN.UP or id == FN.DOWN or id == FN.LEFT or id == FN.RIGHT
  if id == FN.TAB_PREV or id == FN.TAB_NEXT then
    RV.switch(id == FN.TAB_PREV and -1 or 1)
  elseif id == FN.DETAILS then
    ClosePopup()
  elseif id == FN.ORDER_UP or id == FN.ORDER_DOWN then
    if frame - last_act >= 4 then
      last_act = frame
      Order(id == FN.ORDER_UP and -1 or 1)
    end
  elseif p.full then
    if arrow then
      local d = (id == FN.UP and -1) or (id == FN.DOWN and 1) or (id == FN.LEFT and -RV.FULL_ROWS) or RV.FULL_ROWS
      local n = #RV.full_lines(m)
      local t = math.max(1, math.min((p.ftop or 1) + d, math.max(1, n - RV.FULL_ROWS + 1)))
      funcLuaCommand(C.SE, t ~= p.ftop and Fixed.SE_MOVE or Fixed.SE_NG)
      p.ftop = t
      Draw()
    else
      funcLuaCommand(C.SE, Fixed.SE_NG)
    end
  elseif arrow and v == "info" then
    RV.info_move(m, (id == FN.LEFT or id == FN.UP) and -1 or 1)
  elseif id == FN.PROFILE and v == "info" then
    RV.open_full()
  elseif arrow and v == "modules" then
    RV.modules_move(m, id)
  elseif id == FN.EXTRA3 and v == "modules" then
    RV.module_open(m)
  elseif id == FN.SEARCH and v == "modules" then
    RV.module_settings(m)
  elseif id == FN.PROFILE and v == "modules" then
    StartCo(Toggle)
  elseif id == FN.EXTRA3 and v == "settings" then
    RV.restore_default(m)
  elseif id == FN.FILTER and v == "settings" then
    StartCo(function() RV.restore_section(m) end)
  elseif id == FN.PROFILE and v == "settings" then
    StartCo(function() RV.restore_mod(m) end)
  elseif arrow and v == "settings" and RV.settings_key(id, m) then
    -- "Settings": the keys went to the setting rows
  elseif (id == FN.UP or id == FN.DOWN) and (v == "problems" or v == "conflicts" or v == "news") then
    local n, rows = 0, RV.ROWS
    if v == "news" then
      n, rows = #RV.news_lines(m), RV.NEWS_ROWS
    else
      local r = RV.of(m.id)
      n = #(v == "problems" and r.problems or r.conflicts)
    end
    local t = math.max(0, math.min((p.top or 0) + (id == FN.UP and -1 or 1), n - rows))
    funcLuaCommand(C.SE, t ~= p.top and Fixed.SE_MOVE or Fixed.SE_NG)
    p.top = t
    Draw()
  elseif id == FN.SEARCH and v == "conflicts" then
    -- "Conflicts": R3 = who touches the first conflict's id on the page (the search box takes another)
    local e = RV.of(m.id).conflicts[(p.top or 0) + 1]
    RV.open_who(e and RV.who_id(e) or "")
  elseif id == FN.EXTRA3 and v ~= "news" and #RV.notes(m).notes > 0 then
    RV.go("news")
  else
    funcLuaCommand(C.SE, Fixed.SE_NG)
  end
end

function SwitchTab(k, d)
  if ui.page ~= nil or CE.page_focused() then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    return
  end
  -- With a direction d the switch steps past disabled tabs; a direct pick of a disabled tab does nothing.
  for _ = 1, #TABS do
    k = ((k - 1) % #TABS) + 1
    if TABS[k].enabled or d == nil then break end
    k = k + d
  end
  if k == ui.tab or not TABS[k].enabled then
    return
  end
  funcLuaCommand(C.SE, Fixed.SE_MOVE)
  ui.tab = k
  if k == TAB.INSTALLED then
    ui.zone = "grid"
  end
  Draw()
end

function CycleFilter(d)
  ui.filter = ((ui.filter - 1 + d) % #Fixed.FILTERS) + 1
  ui.sel, ui.top = 1, 0
  funcLuaCommand(C.SE, Fixed.SE_MOVE)
  Draw()
end

function CycleSort(d)
  ui.sort = ((ui.sort - 1 + d) % #Fixed.SORTS) + 1
  ui.sel, ui.top = 1, 0
  funcLuaCommand(C.SE, Fixed.SE_MOVE)
  Draw()
end

-- R3 / the search bar: type part of a name (empty = no search)
function SearchFlow()
  if ui.tab ~= TAB.INSTALLED then
    ui.tab = TAB.INSTALLED
  end
  local q = Keyboard(ui.query, "kb_search", Fixed.RT_SEARCH, 24)
  if q ~= nil then
    ui.query = q
    ui.sel, ui.top, ui.zone = 1, 0, "grid"
    Log("search", q, "shown", #Shown())
  end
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

-- the cursor of every picker (dropdowns, grids): a cyan frame of four edges around a cell.
function CE.focus(layer, x, y, w, h, t)
  t = t or 5
  Quad(layer, SP("cyan"), x - t, y - t, w + 2 * t, t)
  Quad(layer, SP("cyan"), x - t, y + h, w + 2 * t, t)
  Quad(layer, SP("cyan"), x - t, y, t, h)
  Quad(layer, SP("cyan"), x + w, y, t, h)
end

local function MoveGrid(dx, dy)
  if ui.zone == "grid" and dx > 0 and ui.popup ~= nil then
    -- right from the list: the keys go to the docked page
    OpenDetails()
    return
  end
  local shown = Shown()
  local n = #shown
  if ui.zone == "bar" then
    if dy > 0 then
      if n > 0 then
        ui.zone = "grid"
        funcLuaCommand(C.SE, Fixed.SE_MOVE)
      else
        funcLuaCommand(C.SE, Fixed.SE_NG)
      end
    elseif dx ~= 0 then
      local b = math.max(1, math.min(4, ui.bar + dx))
      funcLuaCommand(C.SE, b ~= ui.bar and Fixed.SE_MOVE or Fixed.SE_NG)
      ui.bar = b
    else
      funcLuaCommand(C.SE, Fixed.SE_NG)
    end
    Draw()
    return
  end
  if n == 0 then
    if dy < 0 then
      ui.zone = "bar"
      funcLuaCommand(C.SE, Fixed.SE_MOVE)
      Draw()
    else
      funcLuaCommand(C.SE, Fixed.SE_NG)
    end
    return
  end
  local s = ui.sel
  if dx ~= 0 then
    s = math.max(1, math.min(n, s + dx * G.LIST_ROWS))
  else
    s = s + dy * G.COLS
  end
  if dy < 0 and s < 1 then
    ui.zone = "bar"
    ui.bar = math.min(3, ((ui.sel - 1) % G.COLS) + 1)
    funcLuaCommand(C.SE, Fixed.SE_MOVE)
    Draw()
    return
  end
  if dy > 0 and s > n then
    -- the last row: go to the last card if it is on a lower row
    if math.floor((n - 1) / G.COLS) > math.floor((ui.sel - 1) / G.COLS) then
      s = n
    else
      s = ui.sel
    end
  end
  s = math.max(1, math.min(n, s))
  if s == ui.sel then
    funcLuaCommand(C.SE, Fixed.SE_NG)
    return
  end
  funcLuaCommand(C.SE, Fixed.SE_MOVE)
  ui.sel = s
  Draw()
end

-- A on a list row: the framework and a mod with modules open their page instead of switching
local function DecideRow()
  local m = Focused()
  if m ~= nil and (m == base_mod or RV.has_modules(m)) then
    OpenDetails()
  else
    StartCo(Toggle)
  end
end

-- A / Enter / a click without the mouse: the selected thing
local function Decide()
  if CE.page_focused() then
    RV.decide()
  elseif ui.tab == TAB.INSTALLED then
    if ui.zone == "bar" then
      if ui.bar == 1 then
        StartCo(SearchFlow)
      elseif ui.bar == 2 then
        CycleFilter(1)
      elseif ui.bar == 3 then
        CycleSort(1)
      else
        funcLuaCommand(C.SE, Fixed.SE_OK)
        StartCo(ProfileFlow)
      end
    else
      DecideRow()
    end
  elseif ui.tab == TAB.SETTINGS then
    CE.all_settings_decide()
  elseif ui.tab == TAB.PROBLEMS then
    CE.problem_open()
  else
    funcLuaCommand(C.SE, Fixed.SE_NG)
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

-- hover: cards / rows follow the pointer; buttons light up
local function Hover(h)
  local id = h and h[5] or nil
  local redraw = id ~= mouse.hot
  mouse.hot = id
  if id ~= nil then
    -- a module / setting row under the pointer becomes the focused row (the one the keys move on from)
    local p = RV.set_state()
    local mr = ui.popup ~= nil and tonumber(string.match(id, "^mrow(%d+)$") or string.match(id, "^mtog(%d+)$") or "") or nil
    local sr = tonumber(string.match(id, "^set(%d+)$") or "")
    if mr ~= nil and mr ~= p.mrow then
      p.mrow, redraw = mr, true
    elseif sr ~= nil and (sr ~= p.srow or p.szone ~= "rows") then
      p.srow, p.szone, redraw = sr, "rows", true
    end
  end
  if id ~= nil and not CE.page_focused() then
    local cid = string.match(id, "^card(.+)$") or string.match(id, "^btn(.+)$")
    if cid ~= nil and ui.page == nil and ui.tab == TAB.INSTALLED then
      local before = ui.sel
      SelectMod(cid)
      redraw = redraw or before ~= ui.sel or ui.zone ~= "grid"
      ui.zone = "grid"
    end
    if ui.tab == TAB.PROBLEMS and ui.page == nil and CE.problem_hover(id) then
      redraw = true
    end
    local on = tonumber(string.match(id, "^orow(%d+)$") or string.match(id, "^otag(%d+)$") or "")
    if on ~= nil and on ~= ui.osel then
      ui.osel, redraw = on, true
    end
    local pr = tonumber(string.match(id, "^prow(%d+)$") or "")
    if pr ~= nil and ui.page ~= nil and ui.page.kind == "list" and pr ~= ui.page.sel then
      ui.page.sel, ui.page.zone, redraw = pr, "list", true
    end
  end
  if redraw then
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
  if ui.tab == TAB.INSTALLED and ui.page == nil and ui.popup ~= nil then
    -- A click gives the keys to the pane it lands in.
    ui.pane = mouse.x >= G.WIN_X and "page" or "list"
  end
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
  elseif mouse.on and (not CE.page_focused() or ui.popup.full or ui.popup.view ~= "info") then
    -- the wheel scrolls what the arrows scroll (lists, the grid, report views); the pointer keeps the lead
    local d = (Call(C.CHECK_INPUT, C.MENU_CTRL, C.W_DOWN) == true and 1) or (Call(C.CHECK_INPUT, C.MENU_CTRL, C.W_UP) == true and -1) or 0
    if d ~= 0 then
      OnFunction(0, d > 0 and FN.DOWN or FN.UP)
      mouse.on = true
    end
  end
end

function OnInit()
  local _, _, _, menu, _, _, _, _, _, _, _, _, _, ink = Call(M.STATE)
  if type(menu) == "number" and menu ~= 0 then
    MENU = menu
  end
  INK = (type(ink) == "string" and ink ~= "") and ink or "[CB]"
  CE.apply_layout()
  Call(M.RESCAN)            -- the app may have changed mods\ while the game runs
  Reset()
  RV.cache = {}             -- the mods were read again: their pages' and the Settings tab's rows too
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
  Log("open", "loader", tostring(have), "installed", cnt.installed, "changes", cnt.changes, "profiles", cnt.profiles, "top_dy", G.TOP_DY)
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
        if key == "CARD" then
          funcLuaMenuCommand(C.ANIME, a1, a2, N.FOCUS, 2, N.BUTTON)
        end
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
    local p = ui.page
    funcLuaCommand(C.SE, Fixed.SE_OK)
    if p.zone == "search" then
      p.act = "search"
    else
      p.pick = p.sel
    end
    return true
  end
  Decide()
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
  if CE.page_focused() then
    RV.key(id)
    return 1
  end
  if id == FN.UP or id == FN.DOWN or id == FN.LEFT or id == FN.RIGHT then
    local dx = (id == FN.LEFT and -1) or (id == FN.RIGHT and 1) or 0
    local dy = (id == FN.UP and -1) or (id == FN.DOWN and 1) or 0
    if ui.tab == TAB.INSTALLED then
      MoveGrid(dx, dy)
    elseif ui.tab == TAB.SETTINGS then
      CE.all_settings_key(id)
    elseif ui.tab == TAB.PROBLEMS then
      CE.problem_move(dy ~= 0 and dy or dx * CE.problem_rows())
    elseif ui.tab == TAB.CREDITS then
      CE.credits_move(dy ~= 0 and dy or dx * CE.credits_page())
    else
      funcLuaCommand(C.SE, Fixed.SE_NG)
    end
  elseif id == FN.TAB_PREV or id == FN.TAB_NEXT then
    local d = id == FN.TAB_PREV and -1 or 1
    SwitchTab(ui.tab + d, d)
  elseif (id == FN.ORDER_UP or id == FN.ORDER_DOWN) and ui.tab == TAB.SETTINGS then
    CE.all_settings_step(id == FN.ORDER_UP and -1 or 1)
  elseif id == FN.ORDER_UP or id == FN.ORDER_DOWN then
    if frame - last_act >= 4 then
      last_act = frame
      Order(id == FN.ORDER_UP and -1 or 1)
    end
  elseif id == FN.DETAILS then
    OpenDetails()
  elseif id == FN.SORT then
    if ui.tab == TAB.INSTALLED then
      CycleSort(1)
    end
  elseif id == FN.FILTER then
    if ui.tab == TAB.SETTINGS then
      CE.all_settings_reset_section()
    elseif ui.tab == TAB.PROBLEMS then
      CE.problem_filter(1)
    elseif ui.tab == TAB.INSTALLED then
      CycleFilter(1)
    end
  elseif id == FN.SEARCH then
    funcLuaCommand(C.SE, Fixed.SE_OK)
    StartCo(SearchFlow)
  elseif id == FN.PROFILE then
    StartCo(ProfileFlow)
  elseif ExtraFor(id) ~= nil then
    RunExtra(ExtraFor(id))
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
  if CE.page_focused() then
    if ui.popup.full then
      funcLuaCommand(C.SE, Fixed.SE_BACK)
      ui.popup.full = nil
      Draw()
    else
      ClosePopup()
    end
    return 1
  end
  if ui.tab == TAB.INSTALLED and (ui.query ~= "" or ui.filter ~= 1) and ui.zone == "grid" then
    -- B first clears the search and the filter
    funcLuaCommand(C.SE, Fixed.SE_BACK)
    ui.query, ui.filter, ui.sel, ui.top = "", 1, 1, 0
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

-- Internal: for the tests / other mods: the state as drawn
VRFW.mods_menu = {
  wrap = Wrap, units = Units, crc = Crc, hits = function() return hits end,
  -- the free layers this script draws on: layer crc -> instances (the plugin's setting must have as many)
  capacity = function()
    local o = {}
    for _, v in pairs(FREE) do o[#o + 1] = {v[1], v[2]} end
    return o
  end,
  -- the page on screen (tests)
  page = function()
    return ui.page
  end,
  -- the items of the list page (tests)
  page_items = function()
    return ui.page and ui.page.items or {}
  end,
  state = function()
    local shown = Shown()
    local ids = {}
    for _, m in ipairs(shown) do ids[#ids + 1] = m.id end
    return {tab = ui.tab, zone = ui.zone, bar = ui.bar, sel = ui.sel, top = ui.top, osel = ui.osel,
            query = ui.query, filter = Fixed.FILTERS[ui.filter], sort = Fixed.SORTS[ui.sort], shown = ids,
            selected = shown[ui.sel] and shown[ui.sel].id or "", popup = ui.popup and ui.popup.id or "",
            popup_btn = ui.popup and ui.popup.btn or 0,
            popup_view = ui.popup and RV.view_index() or 0, popup_view_key = ui.popup and ui.popup.view or "",
            popup_top = ui.popup and ui.popup.top or 0,
            page = ui.page and ui.page.kind or "", page_sel = ui.page and ui.page.sel or 0, page_zone = ui.page and ui.page.zone or "",
            page_items = ui.page and ui.page.items and #ui.page.items or 0, page_title = ui.page and ui.page.title or "",
            toast = ui.toast or "", overflow = overflow}
  end,
}

for name, value in pairs({
  ask = Ask, BASE = Fixed.BASE, badge = Badge, C = C, CE = CE, call = Call, close_popup = ClosePopup, crc = Crc, cut = Cut, draw = Draw,
  draw_panel = DrawPanel, draw_scrollbar = DrawScrollbar, FN = FN, fit = Fit, fits = Fits, G = G, hit = Hit, INFO = INFO,
  icon_of = IconOf, initials = Initials, int = Int, K = K, key_of = KeyOf, keyboard = Keyboard, layout_value = LayoutValue, log = Log, M = M,
  mod_by_id = ModById, name_of = NameOf, open_details = OpenDetails, order_rows = OrderRows, quad = Quad,
  room = Room, RT_SEARCH = Fixed.RT_SEARCH, RV = RV, SE_MOVE = Fixed.SE_MOVE, SE_NG = Fixed.SE_NG, SE_OK = Fixed.SE_OK, SP = SP, select_mod = SelectMod,
  size = Size, start_co = StartCo, str = Str, T = T, text = Text, text_id_key = TextIdKey, thumb = Thumb,
  tile_of = TileOf, toggle = Toggle, txt = Txt, warnings = Warnings, width = Width, wrap = Wrap, cnt = cnt,
  mouse = mouse, ui = ui,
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
-- Internal: the instances layer `key` still has in this drawing
function Screen.free(key)
  return FREE[key][2] - (used[key] or 0)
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
