-- The shop's move card with the move's banner on top (owner 2026-12-08, approved mockup; docs/mods/basicqol.md B9
-- «Shop move banner»). On a move manual's card (team02_02) the card grows upward: its box (a rounded box of the VRFW UI
-- palette) from the banner's top down to the card's bottom, the card's own plate hidden and its parts `shift` px lower;
-- the banner (the move's technique_banner picture: a band of its preview.png, faded at the bottom) on top, under the
-- card's red name band; a move without a preview.png shows its element icon there. Box and banner are one layer
-- (basicqol_shop_card_banner: its plate under its quad): two copies of one object tie in draw priority, so a box on a
-- layer of its own drew over the banner.
-- The full-screen preview key with «Ver a pantalla completa» sits in the banner's corner while BasicQOL's technique
-- preview would play on this screen. Event-driven: the card fill (UpdateSelectItemInfo) picks the move, a show or hide
-- of the card shows or hides the parts, and the banner copy or the card done loading (OnOpenEndLayer) draws the
-- focused row's parts anew (the first row at the screen's opening is filled while they still load); a picture's atlas is loaded once, the config read once per opening. Values:
-- options.toml [config.shop_preview]; layers: shop_preview.toml.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.shop_preview == nil and VRFW.host ~= nil then
  local STEM = VRFW.host.stem()
  local ID = "BasicQOL.ShopPreview."
  local MOD, SECTION = "BasicQOL", "shop_preview."
  local name = VRFW.name_ids
  local CARD = name.team02_02_skill_detail_info
  local CARD_PLATE = name._sp_win_base01
  local ANCHOR = name.item01_20_detail_win_attach_locator
  local BANNER = name.basicqol_shop_card_banner
  -- the copy's parts (team00_30): the plate, the quad on page02 (drawn over the plate), the text node on page03
  local PART = {
    PLATE = name._fs_win_base01, PLATE_SLOT = name.sp_win_base01, TINT = name.basicqol_shop_card_plate_tint,
    QUAD = name._passive_teambuff_icon_dmy01, QUAD_SLOT = name.passive_teambuff_icon_dmy01,
    QUAD_PAGE = name._pos_page02, TEXT = name._text_flavor02, TEXT_PAGE = name._pos_page03,
  }
  -- every page joint, the nodes and meshes a copy never shows, every text node (team00_30)
  local ALL_PAGES = { name._pos_page01, name._pos_page02, name._pos_page03, name._pos_page04, name._pos_page05 }
  local HIDE_NODES = { name._pos_list01, name._pos_list02, name._pos_fsp01, name._pos_area01, name._pos_power01,
    name._pos_page_title02, name._pos_page04, name._pos_page_title05, name._passive_teambuff_base01 }
  local HIDE_MESHES = { name._icon_fs_area_dmy01, name._icon_fs_dmy01, name._icon_chr_dmy01, name._gtxt_armed01,
    name._ai_use01, name._win_pw_cube01, name._fs_win_line01_02, name._fs_base01, name._fs_win_line02 }
  local ALL_TEXTS = { name._text_fs01, name._text_fsp01, name._text_area01, name._text_power01,
    name._text_page_title01, name._text_page_title02, name._text_page_title04, name._text_page_title05,
    name._text_scr_btn01, name._text_flavor01, name._text_flavor02, name._text_flavor05 }
  local KEY_GLYPH = "basicqol_tech_preview_key"          -- the preview key's tag text row (tech_preview.toml)
  local LABEL = "basicqol_shop_preview_fullscreen"
  local AXIS = { X = 0, Y = 1 }
  local SKILL_ELEMENT = 7                                  -- CMND_GET_SOCCER_SKILL_INFO field: the move's element
  local C = {
    OPEN = VRFW.commands.OPEN_LAYER,                       -- (layer, instance)
    TRACE = VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE,  -- (parent layer, instance, layer, on)
    POS = VRFW.commands.SET_LAYER_LOCAL_POS,               -- (layer, x, y, z, instance)
    GET_POS = VRFW.commands.GET_LAYER_LOCAL_POS,           -- (layer, instance) -> x, y, z
    VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,             -- (layer, instance, on)
    MESH = VRFW.commands.SET_MESH_VISIBLE,                 -- (layer, mesh, on, instance)
    TEXT = VRFW.commands.SET_MENU_TEXT_STRING,             -- (layer, text node, string, instance)
  }
  local PAINT = { BOX = ID .. "box", BANNER = ID .. "banner", ICON = ID .. "icon" }

  local S = { cfg = nil, built = false, move = nil, shown = false, retail = nil, pictures = {}, banner = nil, hint = nil }
  --- Internal: Namespace: the shop move card's banner state (cfg, built, move, shown, retail card place, pictures, hint text).
  BasicQOL.shop_preview = S

  local Log = VRFW.logger.new("BasicQOL shop_preview")

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  -- [config.shop_preview], read once per opening (nil and logged once when a key is missing)
  local function config()
    if S.cfg ~= nil then
      return S.cfg or nil
    end
    local keys = { "card_width", "card_height", "band_top", "shift", "banner_height", "overlap", "icon_size",
      "icon_atlas", "box_role", "hint_x", "hint_y", "hint_style", "text_box_x", "text_box_y", "text_box_width",
      "text_box_height" }
    local cfg = {}
    for _, key in ipairs(keys) do
      cfg[key] = VRFW.host.command(VRFW.commands.VRFW_CONFIG_GET, MOD, SECTION .. key)
      if cfg[key] == nil then
        Log.once("config " .. key, "no", SECTION .. key, "in BasicQOL options.toml [config.shop_preview]")
        S.cfg = false
        return nil
      end
    end
    -- the place of every part (card px on the anchor, y up): the band and the banner, the box from the banner's top to
    -- the moved card's bottom
    local top = cfg.card_height / 2
    cfg.left = -cfg.card_width / 2
    cfg.banner_top = top - cfg.band_top - cfg.shift - cfg.overlap + cfg.banner_height
    cfg.box_height = cfg.banner_top - (-top - cfg.shift)
    S.cfg = cfg
    return cfg
  end

  -- Sets copy `layer` up hidden on the anchor, showing only its plate, page joints `pages` and text nodes `texts`.
  local function set_up_copy(layer, pages, texts)
    menu(C.TRACE, ANCHOR, 0, layer, true)
    local shown_pages, kept = {}, {}
    for _, p in ipairs(pages) do shown_pages[p] = true end
    for _, t in ipairs(texts) do kept[t] = true end
    for _, page in ipairs(ALL_PAGES) do
      menu(VRFW.commands.NODE_VISIBLE, layer, page, shown_pages[page] == true, 0)
    end
    for _, node in ipairs(HIDE_NODES) do
      menu(VRFW.commands.NODE_VISIBLE, layer, node, false, 0)
    end
    for _, mesh in ipairs(HIDE_MESHES) do
      menu(C.MESH, layer, mesh, false, 0)
    end
    menu(C.MESH, layer, PART.PLATE, true, 0)
    for _, text in ipairs(ALL_TEXTS) do
      menu(VRFW.commands.TEXT_VISIBLE, layer, text, kept[text] == true, 0)
    end
    menu(C.VISIBLE, layer, 0, false)
  end

  -- The copy's set-up: the box (its plate), the banner (its quad) and the hint's text node, on the anchor.
  local function set_up(cfg)
    set_up_copy(BANNER, { PART.QUAD_PAGE, PART.TEXT_PAGE }, { PART.TEXT })
    menu(C.POS, BANNER, cfg.left, cfg.banner_top, 0, 0)
    menu(VRFW.commands.TEXT_STYLE, BANNER, 0, PART.TEXT, VRFW.crc32(cfg.hint_style))
  end

  -- The copy opened once per opening. The first card fill comes while it still loads, when its commands do not
  -- stick: its open end (OnOpenEndLayer, below) sets it up again and draws the focused row's parts.
  local function build(cfg)
    if S.built then
      return
    end
    S.built = true
    menu(C.OPEN, BANNER, 0)
    set_up(cfg)
  end

  -- The box: the palette's rounded shape on the copy's nine-slice plate, round the whole grown card (its margin
  -- outside), tinted its role's colour once the atlas is in.
  local function paint_box(cfg)
    local margin = VRFW.ui_palette.ROUND_MARGIN
    menu(VRFW.commands.NODE_POSITION, BANNER, 0, PART.PLATE, AXIS.X, -margin)
    menu(VRFW.commands.NODE_POSITION, BANNER, 0, PART.PLATE, AXIS.Y, margin)
    menu(VRFW.commands.NODE_SIZE, BANNER, 0, PART.PLATE, cfg.card_width + 2 * margin, cfg.box_height + 2 * margin)
    local r, g, b = VRFW.ui_palette.rgb(cfg.box_role)
    VRFW.paint.texture(VRFW.ui_palette.ATLAS, PAINT.BOX, function()
      menu(VRFW.commands.SET_SPRITE, BANNER, VRFW.crc32(VRFW.ui_palette.ATLAS), VRFW.crc32(VRFW.ui_palette.ROUND),
        PART.PLATE_SLOT, 0, 0)
      if r ~= nil then
        menu(VRFW.commands.MATERIAL_COLOR, BANNER, 0, PART.TINT, r, g, b)
      end
    end)
  end

  -- The banner of move `move` ({ path, atlas, sprite }), nil without one; asked once per opening and move.
  local function banner_of(move)
    local known = S.pictures[move]
    if known == nil then
      local path, atlas, sprite = VRFW.host.command(VRFW.commands.VRFW_IMAGE_TECHNIQUE_PREVIEW, move, "banner")
      known = type(path) == "string" and path ~= "" and { path = path, atlas = atlas, sprite = sprite } or false
      S.pictures[move] = known
    end
    return known or nil
  end

  -- The quad: `w` x `h` with its top left `x`, `y` px inside the banner's top left corner (y down).
  local function place_quad(x, y, w, h)
    menu(VRFW.commands.NODE_POSITION, BANNER, 0, PART.QUAD, AXIS.X, x)
    menu(VRFW.commands.NODE_POSITION, BANNER, 0, PART.QUAD, AXIS.Y, -y)
    menu(VRFW.commands.NODE_SIZE, BANNER, 0, PART.QUAD, w, h)
  end

  -- Paints move `move`'s banner on the quad once its atlas is in (and the move is still the one shown); without a
  -- banner, its element icon in the middle of the banner's place.
  local function paint_banner(cfg, move)
    if S.banner == move then
      return
    end
    S.banner = move
    menu(VRFW.commands.NODE_VISIBLE, BANNER, PART.QUAD, false, 0)
    local pic = banner_of(move)
    local atlas_path, atlas, sprite
    if pic ~= nil then
      place_quad(0, 0, cfg.card_width, cfg.banner_height)
      atlas_path, atlas, sprite = pic.path, pic.atlas, pic.sprite
    else
      local ok, element = VRFW.host.command(VRFW.commands.GET_SOCCER_SKILL_INFO, move, SKILL_ELEMENT)
      sprite = ok and type(GetElementIconTexture) == "function" and GetElementIconTexture(element) or nil
      if sprite == nil then
        return
      end
      place_quad((cfg.card_width - cfg.icon_size) / 2, (cfg.banner_height - cfg.icon_size) / 2, cfg.icon_size,
        cfg.icon_size)
      atlas_path, atlas = cfg.icon_atlas, VRFW.crc32(cfg.icon_atlas)
    end
    VRFW.paint.texture(atlas_path, pic ~= nil and PAINT.BANNER or PAINT.ICON, function()
      if S.banner == move and S.move == move then
        menu(VRFW.commands.SET_SPRITE, BANNER, atlas, sprite, PART.QUAD_SLOT, 0, 0)
        menu(VRFW.commands.NODE_VISIBLE, BANNER, PART.QUAD, true, 0)
      end
    end)
  end

  -- The preview key and its label in the banner's corner while BasicQOL's technique preview would play here; written
  -- only when it changes (the card fill runs once per list row as the list builds).
  local function show_hint(cfg)
    local T = BasicQOL.tech_preview
    local on = type(T) == "table" and type(T.want) == "function" and T.want() == true
    local text = on and VRFW.host.text(KEY_GLYPH) .. " " .. VRFW.host.text(LABEL) or false
    if text == S.hint then
      return
    end
    S.hint = text
    if on then
      menu(C.TEXT, BANNER, PART.TEXT, text, 0)
      local wide = tonumber((menu(VRFW.commands.GET_MENU_TEXT_RECT_SIZE, BANNER, 0, PART.TEXT, text))) or 0
      -- the text draws centred on its box: the box's centre at the text's middle
      menu(VRFW.commands.NODE_POSITION, BANNER, 0, PART.TEXT_PAGE, AXIS.X,
        cfg.hint_x + wide / 2 - (cfg.text_box_x + cfg.text_box_width / 2))
      menu(VRFW.commands.NODE_POSITION, BANNER, 0, PART.TEXT_PAGE, AXIS.Y,
        -cfg.hint_y - (cfg.text_box_y - cfg.text_box_height / 2))
    end
    menu(VRFW.commands.TEXT_VISIBLE, BANNER, PART.TEXT, on, 0)
  end

  -- The retail card at its place (`grown` false) or `shift` px lower without its plate (`grown` true).
  local function place_card(cfg, grown)
    if S.retail == nil then
      if not grown then
        return
      end
      local x, y, z = menu(C.GET_POS, CARD, 0)
      S.retail = { tonumber(x) or 0, tonumber(y) or 0, tonumber(z) or 0 }
    end
    local r = S.retail
    menu(C.POS, CARD, r[1], grown and r[2] - cfg.shift or r[2], r[3], 0)
    menu(C.MESH, CARD, CARD_PLATE, not grown, 0)
  end

  -- Shows the parts for the card's move while the card shows (`card_on`, else asked), else hides them and puts the
  -- card back.
  local function refresh(card_on)
    local cfg = config()
    if cfg == nil then
      return
    end
    if card_on == nil then
      card_on = VRFW.host.layers.shown(CARD, 0) == true
    end
    local on = S.move ~= nil and card_on
    if on then
      build(cfg)
      place_card(cfg, true)
      if not S.shown then
        menu(C.VISIBLE, BANNER, 0, true)
        paint_box(cfg)
      end
      paint_banner(cfg, S.move)
      show_hint(cfg)
    elseif S.shown then
      menu(C.VISIBLE, BANNER, 0, false)
      place_card(cfg, false)
    end
    S.shown = on
  end

  -- The focus settled: draws the focused row's parts anew, whatever was sent before (sent while a layer loaded, it
  -- did not stick). The one path for a layer's open end; every other entry point (open, tab, search, filter, purchase)
  -- refills the card through UpdateSelectItemInfo.
  local function settle()
    local cfg = config()
    if cfg == nil then
      return
    end
    if S.built then
      set_up(cfg)
    end
    S.shown, S.banner, S.hint = false, nil, nil
    refresh()
  end

  local function guarded(why, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
      Log(why, "failed:", tostring(err))
    end
  end

  -- a full-screen takeover of the screen (BasicQOL's technique preview) hides these too (VRFW.paint.overlays)
  VRFW.paint.overlay({ BANNER })

  VRFW.host.on(STEM, "OnInit", { id = ID .. "OnInit", phase = "before", fn = function()
    S.cfg, S.built, S.move, S.shown, S.retail, S.pictures, S.banner, S.hint = nil, false, nil, false, nil, {}, nil, nil
  end })

  -- the focused row's card: a move manual's move (its item's move; 0 = not a manual), then the parts follow the card
  -- Retail's arguments are (row, item, category, …), as in VRFW's shop patches.
  VRFW.host.on(STEM, "UpdateSelectItemInfo", { id = ID .. "UpdateSelectItemInfo", phase = "after",
    fn = function(_, _, item)
      local move = type(item) == "number" and VRFW.host.command(VRFW.commands.ITEM_TO_SKILL, item) or nil
      S.move = type(move) == "number" and move ~= 0 and move or nil
      guarded("card fill", refresh)
    end })

  -- the banner copy or the card done loading: the focused row's parts drawn on the loaded layers
  VRFW.host.on(STEM, "OnOpenEndLayer", { id = ID .. "OnOpenEndLayer", phase = "after", fn = function(_, layer)
    if layer == BANNER or layer == CARD then
      guarded("open end", settle)
    end
  end })

  -- a show or hide of the card after its fill (a locked row hides it, VRFW shop_locks; another kind of item)
  VRFW.host.hook_command(C.VISIBLE, function(nxt, id, layer, instance, on, ...)
    local r = table.pack(nxt(id, layer, instance, on, ...))
    if layer == CARD and (instance or 0) == 0 and (S.move ~= nil or S.shown) then
      guarded("card shown", refresh, on == true)
    end
    return table.unpack(r, 1, r.n)
  end, ID .. "card_visible", { menu = true })
end
