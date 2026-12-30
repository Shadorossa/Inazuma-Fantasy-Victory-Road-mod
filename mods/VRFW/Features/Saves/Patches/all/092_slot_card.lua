-- lua_patch.scope: lazy
-- VRFW slot card: the card of the slot screen as parts any screen can draw (docs/framework/save-slots.md §2): its title
-- band (an instance of save01_02_list_item) and its window (an instance of save01_04_savedata_detail_window).
-- The slot screen and the «Game modes» scene share these names and primitives. Defines data and functions only: no
-- engine call at load time.
if VRFW.slot_card == nil then
  local K = {}
  --- Advanced: The slot card's parts: layers, node names and the primitives that draw them.
  VRFW.slot_card = K

  --- Advanced: The band layer (the card's title; also the screen's chips, marks and arrows).
  K.BAND_LAYER = VRFW.crc32("save01_02_list_item")
  --- Advanced: The window layer (the card's body).
  K.WINDOW_LAYER = VRFW.crc32("save01_04_savedata_detail_window")
  --- Advanced: The atlas of the framework's own card art (the plain and the locked card bodies).
  K.ATLAS = "#/menu/220_img/vrfw_slot/vrfw_slot_base.g4tx"

  --- Advanced: Nodes and meshes of the window.
  K.NODES = {
    TITLE = 3034079643,
    CAT = {VRFW.name_ids._text_category_title01, VRFW.name_ids._text_category_title02, VRFW.name_ids._text_category_title03, VRFW.name_ids._text_category_title04, VRFW.name_ids._text_category_title05, VRFW.name_ids._text_category_title06},
    SUB = {VRFW.name_ids._text_category_sub01, VRFW.name_ids._text_category_sub02, VRFW.name_ids._text_category_sub03},
    TIME = 3482937866,           -- _text_category_sub04: the value of the play-time row (row 4, as the other rows' values)
    DATE = 1259583259,
    STORY_IMG = 3518571570,
    STORY_IMG_NODE = 2597729045, -- savedata_story_img01_dmy (sprite target)
    CH_IMG = 2041544085,
    CH_IMG_NODE = 799111224,     -- savedata_ch_img01_dmy (texture slot)
    STORY_STAR = 4023127831,
    CH_STARS = {VRFW.name_ids._clear_ch_star01, VRFW.name_ids._clear_ch_star02, VRFW.name_ids._clear_ch_star03, VRFW.name_ids._clear_ch_star04, VRFW.name_ids._clear_ch_star05, VRFW.name_ids._clear_ch_star06, VRFW.name_ids._clear_ch_star07, 2862636, VRFW.name_ids._clear_ch_star09},
    FACES = {VRFW.name_ids._icon_face01, VRFW.name_ids._icon_face02, VRFW.name_ids._icon_face03, VRFW.name_ids._icon_face04, VRFW.name_ids._icon_face05, VRFW.name_ids._icon_face06, VRFW.name_ids._icon_face07, VRFW.name_ids._icon_face08, VRFW.name_ids._icon_face09, VRFW.name_ids._icon_face10},
    PLATFORM = {VRFW.name_ids._save_info_platform_dmy01, VRFW.name_ids._save_info_platform_sub_dmy01, VRFW.name_ids._save_info_platform_sub_dmy02, VRFW.name_ids._save_info_platform_sub_dmy03, VRFW.name_ids._save_info_platform_sub_dmy04},
    PLATFORM_NODES = {VRFW.name_ids.save_info_platform_dmy01, VRFW.name_ids.save_info_platform_sub_dmy01, VRFW.name_ids.save_info_platform_sub_dmy02, VRFW.name_ids.save_info_platform_sub_dmy03, VRFW.name_ids.save_info_platform_sub_dmy04},
    MODE_PLATES = {VRFW.name_ids._save_mode_base01, VRFW.name_ids._save_mode_base02},
    COLONS = {VRFW.name_ids._save_info_totaltime_colon01_r, VRFW.name_ids._save_info_totaltime_colon01_l},
    VICTORY_MESH = {VRFW.name_ids._count_v_base02, VRFW.name_ids._gtxt_victory01},
    BASE_NODE = 3786803635,      -- save_info_base01 (the body sprite target)
  }
  --- Advanced: Number primitives of the window.
  K.PRIMS = {
    H = 973998683, M = 1292450509, S = 3556797303,              -- retail total play time (off screen, hidden)
    H2 = 683386293, M2 = 1606194467, S2 = 3333801113,           -- compare copy (hidden)
    MAX = 4178101926, MAX2 = 1610716956,                        -- MAX: row 3 count (victories / fragments); MAX2 hidden
    AVG = 2856230673, AVG2 = 859295403,                         -- retail players (off screen, hidden)
    VIC = 3602710871, VIC_BIG = 1337217261,                     -- retail victories (off screen, hidden)
  }
  local N, P = K.NODES, K.PRIMS
  --- Advanced: The number primitives no card shows.
  K.HIDDEN_PRIMS = {P.H, P.M, P.S, P.H2, P.M2, P.S2, P.MAX2, P.AVG, P.AVG2, P.VIC, P.VIC_BIG}

  --- Advanced: Nodes and meshes of the band (save01_02): the two texts, the plates, the icon dummies.
  K.BAND = {
    text_on = 931545948, text_off = 3705682548,               -- _text_list01_on / _text_list01_off
    plate_on = 496140502, plate_off = 3517400201,             -- list_base_s01_on / list_base_s01_off (node and sprite names)
    icon_on = 2880627768, icon_ok = 3688370359, icon_off = 2527308690,   -- list_icon_dmy_s01_on / _ok / _off (nodes)
    icon_meshes = {VRFW.name_ids._list_icon_dmy_s01_on, VRFW.name_ids._list_icon_dmy_s01_ok, VRFW.name_ids._list_icon_dmy_s01_off},        -- _list_icon_dmy_s01_on / _ok / _off (meshes)
    -- the colour presets of every plate and of every icon dummy (Menus/save_slots.toml vrfw_save01_02_tab:
    -- MATERIAL_COLOR names a preset, never a material)
    plate_tint = VRFW.crc32("vrfw_slot_band_plate_tint"),
    icon_tint = VRFW.crc32("vrfw_slot_band_icon_tint"),
  }
  --- Advanced: The retail row icons of the «Save» list (save01_02.g4tx), used unchanged on the bands.
  K.RETAIL_ICONS = {
    row_tex = 1253411383, row_on = 3989988929, row_off = 3208381064,   -- save_icon_list_s01_on / _off
  }
  --- Advanced: The band's «current» mark (a mesh).
  K.CURRENT_MARK = 3292070381

  local C = VRFW.commands
  local function Menu(...)
    return VRFW.host.menu_command(...)
  end

  -- [config.slot_card] values, read once per VM: the config does not change while the game runs, and the modes hub
  -- asks the geometry in its frame work (611,400 CONFIG_GET calls in the session of 2026-11-29).
  local SIZES = {}
  local function CardSize(key)
    local size = SIZES[key]
    if size == nil then
      size = VRFW.host.config("VRFW", "slot_card." .. key, "number")
      SIZES[key] = size
    end
    return size
  end

  --- Advanced: The card's geometry from VRFW's [config.slot_card] (px, y up; call it when the screen opens):
  --- `band_pivot` / `window_pivot` (each part's origin from the card's centre, for VRFW.layer_carousel), `centre_y`
  --- (the card's centre) and `marks_y` (the position marks under the card), both from the band's origin, and
  --- `body_top` (the top of the window's picture above the window's origin) and `title_bottom` (the bottom of the
  --- window's title box above the window's origin: a text node keeps its layout box, so a card laid out again at
  --- runtime places its picture around it).
  function K.geometry()
    local height, band, window_top, marks_gap = CardSize("height"), CardSize("band_height"), CardSize("window_top"), CardSize("marks_gap")
    local centre_below_band = height / 2 - band / 2
    return {
      band_pivot = {x = 0, y = centre_below_band},
      window_pivot = {x = 0, y = height / 2 - band - window_top},
      centre_y = -centre_below_band,
      marks_y = -(height - band / 2 + marks_gap),
      body_top = window_top,
      title_bottom = window_top - CardSize("title_bottom"),
    }
  end

  local function WindowText(i, node, text)
    Menu(C.SET_MENU_TEXT_STRING, K.WINDOW_LAYER, node, text, i)
  end

  local function WindowMesh(i, mesh, visible)
    Menu(C.SET_MESH_VISIBLE, K.WINDOW_LAYER, mesh, visible, i)
  end

  local function HidePrim(i, name)
    local prim = Menu(C.SEARCH_PRIM_INDEX, K.WINDOW_LAYER, i, name)
    if prim ~= nil then
      Menu(C.PRIM_VALUE, K.WINDOW_LAYER, i, prim, 0)
    end
    Menu(C.PRIM_VISIBLE, K.WINDOW_LAYER, i, name, false)
  end

  local function Each(list, act, i, ...)
    for _, name in ipairs(list) do
      act(i, name, ...)
    end
  end

  --- Advanced: Turns off everything window `i` can show: texts, pictures, stars, faces, numbers and row icons.
  function K.blank_window(i)
    WindowText(i, N.TITLE, "")
    Each(N.CAT, WindowText, i, "")
    Each(N.SUB, WindowText, i, "")
    WindowText(i, N.TIME, "")
    WindowText(i, N.DATE, "")
    Each(N.CH_STARS, WindowMesh, i, false)
    Each(N.FACES, WindowMesh, i, false)
    Each(N.VICTORY_MESH, WindowMesh, i, false)
    WindowMesh(i, N.STORY_IMG, false)
    WindowMesh(i, N.CH_IMG, false)
    WindowMesh(i, N.STORY_STAR, false)
    Each(K.HIDDEN_PRIMS, HidePrim, i)
    HidePrim(i, P.MAX)
    Each(N.COLONS, WindowMesh, i, false)
    Each(N.MODE_PLATES, WindowMesh, i, false)
    Each(N.PLATFORM, WindowMesh, i, false)
  end

  --- Advanced: Draws sprite `sprite` of texture `texture` (hashes) as the body of window `i`.
  function K.window_body(i, texture, sprite)
    Menu(C.SET_SPRITE, K.WINDOW_LAYER, texture, sprite, N.BASE_NODE, 0, i)
  end

  --- Advanced: Writes `text` as the title of window `i`.
  function K.window_title(i, text)
    WindowText(i, N.TITLE, text)
  end

  --- Advanced: Writes `text` as the title of band `i` (both focus states).
  function K.band_text(i, text)
    Menu(C.SET_MENU_TEXT_STRING, K.BAND_LAYER, K.BAND.text_on, text, i)
    Menu(C.SET_MENU_TEXT_STRING, K.BAND_LAYER, K.BAND.text_off, text, i)
  end

  --- Advanced: Shows or hides the three icon meshes of band `i`.
  function K.band_icons_visible(i, visible)
    for _, mesh in ipairs(K.BAND.icon_meshes) do
      Menu(C.SET_MESH_VISIBLE, K.BAND_LAYER, mesh, visible, i)
    end
  end

  --- Advanced: Draws sprites `on` / `off` of texture `texture` (hashes) as the icon of band `i`.
  function K.band_icon(i, texture, on, off)
    Menu(C.SET_SPRITE, K.BAND_LAYER, texture, on, K.BAND.icon_on, 0, i)
    Menu(C.SET_SPRITE, K.BAND_LAYER, texture, on, K.BAND.icon_ok, 0, i)
    Menu(C.SET_SPRITE, K.BAND_LAYER, texture, off, K.BAND.icon_off, 0, i)
  end

  --- Advanced: Makes band `i` a bare plate (a mark, an arrow): no title, no icon, no «current» mark.
  function K.bare_band(i)
    K.band_text(i, "")
    Menu(C.SET_MESH_VISIBLE, K.BAND_LAYER, K.CURRENT_MARK, false, i)
    K.band_icons_visible(i, false)
  end
end
