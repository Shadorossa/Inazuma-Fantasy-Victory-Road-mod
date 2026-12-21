-- BasicQOL title info card (title_info_card.toml): the «X Información» pill's word goes (its plate is now the key
-- square beside the card), and a mouse click on that square opens what X opens. The «Roadmap» card left of it gets its
-- picture and the update news' star and car before each setup, its Select square (the X square's mirror on its left
-- edge) its picture likewise, and a click on the card or that square or Select opens the same screen showing the roadmap
-- (VRFW.news_list, the side list of Features/Roadmap/roadmap.toml). While the roadmap is closed (roadmap_opens = false)
-- the card and the square wear their grey twins and the Select glyph is dimmed (VRFW's disabled look). The click and
-- Select reach the title only as command rows (inputs CMD_VRFW_MOUSE_LEFT and CMD_FUNC2 on the layers where the game
-- takes X), so nothing runs between presses and the title's own input switch keeps them off while another screen is
-- over the title.
BasicQOL = BasicQOL or {}
if BasicQOL.info_card == nil then
  local C = VRFW.commands
  local I = {
    PILL = VRFW.crc32("title02_06_information_banner"),
    WORD = VRFW.crc32("_text_info01"),
    CLICK = VRFW.crc32("basicqol_title_info_click"),
    ROADMAP_KEY = VRFW.crc32("basicqol_title_roadmap_key"),
    -- The game's X on the title (title cfg CMD_FUNC4 rows -> CMD_FUNCTION 0x29791883): its OnFunction opens the
    -- information.
    INFO = 695801987,
    CARD = VRFW.crc32("info01_03_banner_list_item"),
    -- the roadmap card's picture, star and icon quads (their own texture slots) and their pictures, in colour and as
    -- grey twins (title_roadmap_card.image.toml)
    ROADMAP_SLOT = VRFW.crc32("basicqol_title_roadmap_slot"),
    ROADMAP_BADGE_SLOT = VRFW.crc32("basicqol_title_roadmap_badge_slot"),
    ROADMAP_ICON_SLOT = VRFW.crc32("basicqol_title_roadmap_icon_slot"),
    ROADMAP_ATLAS = VRFW.crc32("#/menu/55_information/info01/basicqol_title_info_card/basicqol_title_roadmap_card.g4tx"),
    -- the roadmap's Select square quad in the pill's layer (its own texture slot), its mirrored picture and grey twin
    -- (title_info_key.image.toml, on the pill's atlas), and its key glyph (title_info_card.toml)
    ROADMAP_KEY_SLOT = VRFW.crc32("basicqol_title_roadmap_key_slot"),
    PILL_ATLAS = VRFW.crc32("#/menu/50_title/title02/title02_06/title02_06.g4tx"),
    ROADMAP_GLYPH = VRFW.crc32("_text_btn01_roadmap"),
    -- the grey twins' sprite names: the colour sprite's name and this ending (the image files)
    OFF = "_off",
    key = nil,      -- the X square's body in the pill's layer: { x, y, half }, read once from [config.title_info_card]
    roadmap = nil,  -- the roadmap card from [config.title_info_card]: { x, y, half_w, half_h, key_x, list, title, opens }
                    -- (body and Select square centre in the pill's layer, its list, whether it opens)
  }
  BasicQOL.info_card = I
  local log = VRFW.logger.new("BasicQOL info_card")

  VRFW.host.on("title_menu_2", "OnOpenLayer", {
    id = "BasicQOL.info_card.word",
    phase = "after",
    fn = function(_, layer, index)
      if layer == I.PILL then
        VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, I.PILL, I.WORD, " ", index or 0)   -- a blank: the retail never sets an empty text
      end
    end,
  })

  --- Internal: the X square's centre and half side (layout px, y up) of [config.title_info_card] (an error names a missing one).
  local function key()
    if I.key == nil then
      I.key = { x = VRFW.host.config("BasicQOL", "title_info_card.key_x", "number"),
        y = VRFW.host.config("BasicQOL", "title_info_card.key_y", "number"),
        half = VRFW.host.config("BasicQOL", "title_info_card.key_half", "number") }
    end
    return I.key
  end

  --- Internal: the roadmap card's body, look and list, from [config.title_info_card] (an error names a missing one).
  local function roadmap()
    if I.roadmap == nil then
      local function read(name, kind)
        return VRFW.host.config("BasicQOL", "title_info_card.roadmap_" .. name, kind)
      end
      I.roadmap = { x = read("x", "number"), y = read("y", "number"), half_w = read("half_w", "number"),
        half_h = read("half_h", "number"), key_x = read("key_x", "number"), list = read("list", "string"),
        title = read("title", "string"), opens = read("opens", "boolean") }
    end
    return I.roadmap
  end

  -- True when the pointer is within half_w across and half_h up and down of (x, y) of the pill's layer (the pointer in
  -- screen px, y down; the layer's place y up).
  local function pointer_on(x, y, half_w, half_h)
    local px, py = VRFW.host.menu_command(C.POINTER_POSITION)
    local gx, gy = VRFW.host.menu_command(C.LAYER_GLOBAL_POSITION, I.PILL, 0)
    if type(px) ~= "number" or type(py) ~= "number" or type(gx) ~= "number" or type(gy) ~= "number"
      or type(x) ~= "number" or type(y) ~= "number" or type(half_w) ~= "number" or type(half_h) ~= "number" then
      return false
    end
    return math.abs(px - (gx + x)) <= half_w and math.abs(-py - (gy + y)) <= half_h
  end

  --- Internal: the crc of sprite `name`, or of its grey twin while the roadmap is closed.
  local function look(name)
    return VRFW.crc32(roadmap().opens and name or name .. I.OFF)
  end

  -- The roadmap card's picture, star and icon quads and its Select square get their sprites before their layer's setup
  -- draws (a texture slot left without one closes the game when the instance is drawn, docs/framework/paint.md §2): the
  -- colour ones, or the grey twins while the roadmap is closed.
  VRFW.paint.before_setup("BasicQOL.info_card.roadmap", function(layer, instance)
    if layer == I.PILL then
      VRFW.host.menu_command(C.SET_SPRITE, layer, I.PILL_ATLAS, look("basicqol_title_roadmap_key_picture"),
        I.ROADMAP_KEY_SLOT, 0, instance)
    elseif layer == I.CARD then
      local function put(name, slot)
        VRFW.host.menu_command(C.SET_SPRITE, layer, I.ROADMAP_ATLAS, look(name), slot, 0, instance)
      end
      put("basicqol_title_roadmap_card_picture", I.ROADMAP_SLOT)
      put("basicqol_title_roadmap_card_badge", I.ROADMAP_BADGE_SLOT)
      put("basicqol_title_roadmap_card_icon", I.ROADMAP_ICON_SLOT)
    end
  end)

  -- The Select glyph in VRFW's disabled text shade while the roadmap is closed, set when the pill's layer opens.
  VRFW.host.on("title_menu_2", "OnOpenLayer", {
    id = "BasicQOL.info_card.roadmap_glyph",
    phase = "after",
    fn = function(_, layer, index)
      if layer == I.PILL and not roadmap().opens then
        VRFW.disabled_rows.dim_text(I.PILL, index or 0, I.ROADMAP_GLYPH, true)
      end
    end,
  })

  --- Internal: opens «Información» on the roadmap (the game's X with the roadmap's side list on).
  local function open_roadmap(nxt, ...)
    local r = roadmap()
    if not r.opens then
      log("the roadmap is closed (title_info_card.roadmap_opens = false): nothing opens")
      return
    end
    VRFW.news_list.open(r.list, r.title)
    return nxt(I.INFO, ...)
  end

  -- The roadmap's flag is save data: off after every game the title loads (only «Información» opened from the card
  -- turns it on, and its close turns it off).
  VRFW.flag_watch.watch(function()
    return { [roadmap().list] = false }
  end)

  VRFW.host.on("title_menu_2", "OnFunction", {
    id = "BasicQOL.info_card.click",
    phase = "around",
    fn = function(nxt, a1, ...)
      if a1 == I.ROADMAP_KEY then
        log("Select: the information opens on the roadmap")
        return open_roadmap(nxt, ...)
      end
      if a1 ~= I.CLICK then
        return nxt(a1, ...)
      end
      local k = key()
      if pointer_on(k.x, k.y, k.half, k.half) then
        log("click on the key square: the information opens")
        return nxt(I.INFO, ...)
      end
      local r = roadmap()
      if pointer_on(r.x, r.y, r.half_w, r.half_h) then
        log("click on the roadmap card: the information opens on the roadmap")
        return open_roadmap(nxt, ...)
      end
      if pointer_on(r.key_x, k.y, k.half, k.half) then
        log("click on the roadmap's Select square: the information opens on the roadmap")
        return open_roadmap(nxt, ...)
      end
    end,
  })
end
