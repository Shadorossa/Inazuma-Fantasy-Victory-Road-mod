-- ability_list_menu: the move panel of the plain move card on the «Habilidades» move tabs and the skill board's move
-- pickers (owner 2026-12-07, approved 2-column sketch). From the top:
-- 1. The top row on the plain card's own place: on the left the move's preview picture (the preview.png of its folder,
--    CMND_VRFW_IMAGE_TECHNIQUE_PREVIEW) in a frame (the copy's dark plate under it, the plain atlas' white frame tinted
--    around it; «Sin imagen» without a picture), the preview key in its bottom-right corner while the move can be
--    previewed (the footer prompt of role [panel.glyph] role, VRFW.footer_prompts.shown_role); on the right the card's
--    own parts moved into a column ([panel.right]): the name band lower with the AT number in it, the type pill (shown
--    again after BasicQOL hides it), the TENSIÓN row and the description; the card's dark box hidden. A move of the
--    kinds [panel.frame] none_kinds (the Talents) has no frame: the column takes the whole width.
-- 2. The move's passive in a band with a purple border at full width (its buff icon and description, no name): an aura
--    move's effect row (VictoryRoadDeluxe.keshin_passive_box.passive_of), else the technique passive rules that name
--    the move (CMND_VICTORYROADDELUXE_MOVE_RULE_TEXTS, the generic buff icon).
-- 3. The level row (level_box.lua), its bottom at [card] bottom.
-- A move with a level row keeps a fixed structure: the band's slot stays without a passive. A move without one (talents,
-- skills) stacks the top row and its band only, the card going up so the stack ends at [card] bottom ([panel]: from
-- `top`, never over `min_top`).
-- The card's drawn scale and place are measured once per opening on the card itself (layer-local poses and global
-- positions of two of its joints and of the anchor's joint), so its parts are placed in its own px without a screen
-- constant. The measure runs at the frame after a card fill (VRFW.host.once): read inside the fill, the layout it
-- writes is not in yet. Until a measure holds ([panel.right.measure]), the frame goes under the card and the card stays
-- retail. Each new part is a copy of the box's card (Keshin/Menus/passive_box.toml, opened with
-- keshin_passive_box.open_copy) hung on the cards' anchor, so it follows the card (card_place.lua S.set_raise moves
-- the anchor).
-- Event-driven: the card fill places and fills the parts, the screen's guide call shows or hides the key, a tab focus,
-- a filter and Back hide the panel (the card's parts back at their retail place); a move's picture and passive are
-- read once per opening, a picture's atlas loaded once. No engine call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.skill_panel = VictoryRoadDeluxe.skill_panel or {}
do
  local P = VictoryRoadDeluxe.skill_panel
  local G = @PANEL@
  local CARD = @CARD@
  local LEVELS = @LEVELS@
  local C = {
    LIST = @crc:team05_03_ability_list@,
    TAB_ITEM = @crc:cmn06_20_list_tab_item@,
    VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,               -- (layer, instance, on)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,               -- (layer, text node, string, instance)
    POS = @crc:CMND_SET_LAYER_LOCAL_POS@,                 -- (layer, x, y, z, instance)
    PREVIEW = @crc:CMND_VRFW_IMAGE_TECHNIQUE_PREVIEW@,    -- (move) -> atlas path, atlas crc, sprite crc
    RULES = @crc:CMND_VICTORYROADDELUXE_MOVE_RULE_TEXTS@, -- (move) -> { count, [i] = sentence }
    POSE = @crc:CMND_GET_MESH_POSE@,                      -- (layer, instance, node) -> x, y, z, found (layer-local, y up)
    GLOBAL = @crc:CMND_GET_MESH_GLOBAL_POSITION@,         -- (layer, instance, node) -> x, y (screen px, y up)
    SKILL_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@,        -- (move, field) -> known, value
  }
  local PLATE = @crc:_fs_win_base01@
  local AXIS = { X = 0, Y = 1 }
  local PAINT = { IMAGE = "VictoryRoadDeluxe.skill_panel.image", BORDER = "VictoryRoadDeluxe.skill_panel.border",
    FRAME = "VictoryRoadDeluxe.skill_panel.frame" }
  local CARD_W, CARD_H = CARD.plain.size[1], CARD.plain.size[2]
  -- the plain card's retail top (screen px, y down)
  local RETAIL_TOP = CARD.centre[2] - CARD_H / 2
  -- the top row's top and left edge on the anchor (layout px, y up; the anchor joint at the plate's centre)
  local ROW_TOP, ROW_LEFT = CARD_H / 2, -CARD_W / 2
  -- the frame ([panel.frame]): the picture inside it at its aspect, the border around it
  local F = G.frame
  local IMAGE_W = F.width - 2 * F.border
  local IMAGE_H = math.floor(IMAGE_W * F.aspect[2] / F.aspect[1] + 0.5)
  local FRAME_H = IMAGE_H + 2 * F.border
  -- the move kinds without a frame ([panel.frame] none_kinds: the Talents)
  local NO_FRAME = {}
  for _, kind in ipairs(F.none_kinds) do
    NO_FRAME[kind] = true
  end
  local IMAGE = { LAYER = VRFW.crc32(G.image.layer), PAGE = VRFW.crc32(G.image.page), NODE = VRFW.crc32(G.image.node),
    SLOT = VRFW.crc32(G.image.slot) }
  local EMPTY = { TEXT = VRFW.crc32(G.image.empty.text), PAGE = VRFW.crc32(G.image.empty.page),
    STYLE = VRFW.crc32(G.image.empty.style) }
  local GLYPH = { TEXT = VRFW.crc32(G.glyph.text), PAGE = VRFW.crc32(G.glyph.page), STYLE = VRFW.crc32(G.glyph.style) }
  local BAND = { LAYER = VRFW.crc32(G.band.layer), ICON = VRFW.crc32(G.band.icon_node), BASE = VRFW.crc32(G.band.base),
    TEXT = VRFW.crc32(G.band.text.text), TEXT_PAGE = VRFW.crc32(G.band.text.page), PAGES = {} }
  for i, page in ipairs(G.band.pages) do
    BAND.PAGES[i] = VRFW.crc32(page)
  end
  local B_SPEC = G.band.border
  local BORDER = { LAYER = VRFW.crc32(B_SPEC.layer), PAGE = VRFW.crc32(B_SPEC.page), NODE = VRFW.crc32(B_SPEC.node),
    SLOT = VRFW.crc32(B_SPEC.slot), ATLAS = VRFW.crc32(B_SPEC.atlas), SPRITE = VRFW.crc32(B_SPEC.sprite),
    TINT = VRFW.crc32(B_SPEC.tint), FRAME = VRFW.crc32(F.layer) }
  -- the right column ([panel.right]): the card's nodes by crc, the ones measured by key
  local R = G.right
  local RIGHT = { CARD = VRFW.crc32(R.card), ANCHOR = VRFW.crc32(R.anchor.layer), ANCHOR_JOINT = VRFW.crc32(R.anchor.joint),
    ROOT = VRFW.crc32(R.root), NAME = VRFW.crc32(R.name.text), FLAVOR = VRFW.crc32(R.flavor.text),
    AT = VRFW.crc32(R.at.joint), AT_LABEL = VRFW.crc32(R.at.label), PILL_MESH = VRFW.crc32(R.pill.mesh),
    PILL_TEXT = VRFW.crc32(R.pill.text), BANDS = {}, HIDE = {} }
  RIGHT.POSED = { root = RIGHT.ROOT, root_parent = VRFW.crc32(R.root_parent), name = VRFW.crc32(R.name.mark),
    flavor = VRFW.crc32(R.flavor.mark), at = RIGHT.AT, at_number = VRFW.crc32(R.at.number), at_label = RIGHT.AT_LABEL }
  for i, node in ipairs(R.bands) do
    RIGHT.BANDS[i] = VRFW.crc32(node)
    RIGHT.POSED["band" .. i] = RIGHT.BANDS[i]
  end
  for i, node in ipairs(R.hide) do
    RIGHT.HIDE[i] = VRFW.crc32(node)
  end
  -- the measure's checks ([panel.right.measure]) and its frame task's owner
  local M = R.measure
  local MEASURE_TASK = "VictoryRoadDeluxe.skill_panel.measure"
  -- the column's left edge on the anchor: after the frame's width and the gap, else the card's left edge
  local COLUMN_LEFT = { [true] = ROW_LEFT + F.width + R.gap, [false] = ROW_LEFT }
  local COLUMN_RIGHT = CARD_W / 2
  -- the band's text: its left after the pad, the icon and the gap; its width to the right pad
  local TEXT_LEFT = G.band.pad + G.band.icon_base + G.band.icon_gap
  local BAND_FIT = { width = CARD_W - TEXT_LEFT - G.band.pad, lines = G.band.fit.lines, ellipsis = G.band.fit.ellipsis,
    styles = G.band.fit.styles }
  -- the key's centre on the picture's layer (its top left): its box `inset` px inside the picture's bottom-right corner
  local GLYPH_X = IMAGE_W - G.glyph.inset[1] - G.glyph.size[1] / 2
  local GLYPH_Y = -IMAGE_H + G.glyph.inset[2] + G.glyph.size[2] / 2
  -- the band's tallest height: its icon or its most lines, and its pads
  local BAND_MAX = 2 * G.band.pad
  do
    local line = 0
    for _, style in ipairs(G.band.fit.styles) do
      line = math.max(line, style.line)
    end
    BAND_MAX = BAND_MAX + math.max(G.band.icon_base, G.band.fit.lines * line)
  end

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe skill_panel")
    logger(...)
  end

  local function guarded(why, f, ...)
    local ok, err = pcall(f, ...)
    if not ok then
      log(why, "failed:", tostring(err))
    end
  end

  --- The panel's state on this opening: nil = not built, else { move = the move shown (nil: hidden), image = the move
  --- whose picture shows (nil: none), place = the frame shows, empty = it shows «Sin imagen», band = the band shows,
  --- glyph = the key shows, map = the card's measure (nil: not measured yet), measuring = a measure waits for the next
  --- frame, tries = measures run on this opening, column = where the card's parts are
  --- (false: retail, "frame": beside the frame, "wide": the whole width), row_bottom = the top row's bottom on the
  --- anchor, framed = move -> it shows the frame, pictures = move -> { path, atlas, sprite } or false, passives = move
  --- -> passive or false }.
  P.state = nil

  -- Opens the picture, the frame, the band and its border once per opening (hidden).
  local function build()
    if P.state ~= nil then
      return P.state
    end
    local B = VictoryRoadDeluxe.keshin_passive_box
    -- the picture on the copy's dark plate (the frame's backdrop), «Sin imagen» and the key on it
    B.open_copy(IMAGE.LAYER, 0, 0, { IMAGE.PAGE, GLYPH.PAGE, EMPTY.PAGE }, { GLYPH.TEXT, EMPTY.TEXT }, true)
    local e = G.image.empty
    menu(VRFW.commands.NODE_POSITION, IMAGE.LAYER, 0, PLATE, AXIS.X, 0)
    menu(VRFW.commands.NODE_POSITION, IMAGE.LAYER, 0, PLATE, AXIS.Y, 0)
    menu(VRFW.commands.NODE_SIZE, IMAGE.LAYER, 0, PLATE, IMAGE_W, IMAGE_H)
    menu(VRFW.commands.TEXT_STYLE, IMAGE.LAYER, 0, EMPTY.TEXT, EMPTY.STYLE)
    menu(C.TEXT, IMAGE.LAYER, EMPTY.TEXT, VRFW.host.text(e.key), 0)
    menu(VRFW.commands.NODE_POSITION, IMAGE.LAYER, 0, EMPTY.PAGE, AXIS.X, IMAGE_W / 2 - (e.at[1] + e.box[1] / 2))
    menu(VRFW.commands.NODE_POSITION, IMAGE.LAYER, 0, EMPTY.PAGE, AXIS.Y, -IMAGE_H / 2 - (e.at[2] - e.box[2] / 2))
    menu(VRFW.commands.TEXT_VISIBLE, IMAGE.LAYER, EMPTY.TEXT, false, 0)
    menu(VRFW.commands.NODE_POSITION, IMAGE.LAYER, 0, IMAGE.NODE, AXIS.X, 0)
    menu(VRFW.commands.NODE_POSITION, IMAGE.LAYER, 0, IMAGE.NODE, AXIS.Y, 0)
    menu(VRFW.commands.NODE_SIZE, IMAGE.LAYER, 0, IMAGE.NODE, IMAGE_W, IMAGE_H)
    menu(VRFW.commands.TEXT_STYLE, IMAGE.LAYER, 0, GLYPH.TEXT, GLYPH.STYLE)
    local g = G.glyph
    menu(VRFW.commands.NODE_POSITION, IMAGE.LAYER, 0, GLYPH.PAGE, AXIS.X, GLYPH_X - (g.at[1] + g.box[1] / 2))
    menu(VRFW.commands.NODE_POSITION, IMAGE.LAYER, 0, GLYPH.PAGE, AXIS.Y, GLYPH_Y - (g.at[2] - g.box[2] / 2))
    menu(VRFW.commands.TEXT_VISIBLE, IMAGE.LAYER, GLYPH.TEXT, false, 0)
    -- the borders (the band's, the frame's): only their page joint and their quad (tinted when shown, show_border)
    for _, layer in ipairs({ BORDER.LAYER, BORDER.FRAME }) do
      B.open_copy(layer, 0, 0, { BORDER.PAGE }, {}, false)
      menu(VRFW.commands.NODE_VISIBLE, layer, BORDER.NODE, true, 0)
      menu(VRFW.commands.NODE_POSITION, layer, 0, BORDER.NODE, AXIS.X, 0)
      menu(VRFW.commands.NODE_POSITION, layer, 0, BORDER.NODE, AXIS.Y, 0)
    end
    menu(VRFW.commands.NODE_SIZE, BORDER.FRAME, 0, BORDER.NODE, F.width, FRAME_H)
    B.open_copy(BAND.LAYER, 0, 0, BAND.PAGES, { BAND.TEXT }, true)
    menu(VRFW.commands.NODE_POSITION, BAND.LAYER, 0, PLATE, AXIS.X, 0)
    menu(VRFW.commands.NODE_POSITION, BAND.LAYER, 0, PLATE, AXIS.Y, 0)
    for node, side in pairs({ [BAND.BASE] = G.band.icon_base, [BAND.ICON] = G.band.icon }) do
      menu(VRFW.commands.NODE_VISIBLE, BAND.LAYER, node, true, 0)
      menu(VRFW.commands.NODE_SIZE, BAND.LAYER, 0, node, side, side)
      menu(VRFW.commands.NODE_POSITION, BAND.LAYER, 0, node, AXIS.X, G.band.pad + (G.band.icon_base - side) / 2)
    end
    P.state = { move = nil, image = nil, place = false, empty = false, band = false, glyph = false, map = nil,
      measuring = false, tries = 0, column = false, row_bottom = nil, framed = {}, pictures = {}, passives = {} }
    return P.state
  end

  -- The card's node `node` place in the card layer (px, y up), nil when the card does not answer.
  local function pose(node)
    local x, y, _, found = menu(C.POSE, RIGHT.CARD, 0, node)
    if found == false or type(x) ~= "number" or type(y) ~= "number" then
      return nil
    end
    return { x, y }
  end

  local function global(layer, node)
    local x, y = menu(C.GLOBAL, layer, 0, node)
    if type(x) ~= "number" or type(y) ~= "number" then
      return nil
    end
    return { x, y }
  end

  -- anchor px -> card px and back (map `m`)
  local function to_card(m, x, y)
    return (x - m.ox) / m.scale, (y - m.oy) / m.scale
  end

  local function to_anchor(m, x, y)
    return m.ox + m.scale * x, m.oy + m.scale * y
  end

  local function point(v)
    return v == nil and "none" or string.format("%.1f, %.1f", v[1], v[2])
  end

  -- The card's scale read on one axis: global distance `global_d` over layer-local distance `pose_d` (nil when the
  -- two marks are less than 1 px apart on it).
  local function axis_scale(global_d, pose_d)
    return math.abs(pose_d) >= 1 and global_d / pose_d or nil
  end

  -- Measures the card at its retail layout: { scale = screen px per card px, ox, oy = the card layer's origin on the
  -- anchor (anchor px), pose = retail layer-local place by [panel.right] key }, or nil and why not
  -- ([panel.right.measure] checks). Logs the values it read.
  local function measure()
    local poses = {}
    for key, node in pairs(RIGHT.POSED) do
      poses[key] = pose(node)
      if poses[key] == nil then
        return nil, "no pose of " .. key
      end
    end
    local a, r, n = global(RIGHT.ANCHOR, RIGHT.ANCHOR_JOINT), global(RIGHT.CARD, RIGHT.ROOT),
      global(RIGHT.CARD, RIGHT.POSED.name)
    log(string.format("skill panel measure: anchor global %s (the plain card's centre: %.1f, %.1f with the raise "
      .. "%.1f), root global %s pose %s, name global %s pose %s", point(a), CARD.centre[1], -CARD.centre[2]
      + VictoryRoadDeluxe.skill_card.raise(), VictoryRoadDeluxe.skill_card.raise(), point(r), point(poses.root),
      point(n), point(poses.name)))
    if a == nil or r == nil or n == nil then
      return nil, "no global position"
    end
    local dx, dy = poses.name[1] - poses.root[1], poses.name[2] - poses.root[2]
    local sx, sy = axis_scale(n[1] - r[1], dx), axis_scale(n[2] - r[2], dy)
    local scale = (sx ~= nil and (sy == nil or math.abs(dx) >= math.abs(dy))) and sx or sy
    if scale == nil or not (scale > 0) then
      return nil, string.format("no scale (x %s, y %s)", tostring(sx), tostring(sy))
    end
    if sx ~= nil and sy ~= nil and math.abs(sx - sy) > M.scale_tolerance * math.max(math.abs(sx), math.abs(sy)) then
      return nil, string.format("the scale on x (%.3f) and on y (%.3f) differ", sx, sy)
    end
    local m = { scale = scale, ox = r[1] - scale * poses.root[1] - a[1], oy = r[2] - scale * poses.root[2] - a[2],
      pose = poses }
    for _, key in ipairs({ "root", "name" }) do
      local x, y = to_anchor(m, poses[key][1], poses[key][2])
      if math.abs(x) > CARD_W / 2 + M.margin or math.abs(y) > CARD_H / 2 + M.margin then
        return nil, string.format("the card's %s maps to %.1f, %.1f on the anchor, off the plain card", key, x, y)
      end
    end
    log(string.format("skill panel measure: scale %.3f, the card layer's origin at %.1f, %.1f on the anchor", scale,
      m.ox, m.oy))
    return m
  end

  -- Measures the card at the next frame, once per call, at most [panel.right.measure] tries per opening; when the
  -- measure holds and a move still shows, lays the panel out again with the card's parts in the column.
  local function measure_next_frame(state)
    if state.map ~= nil or state.measuring or state.tries >= M.tries then
      return
    end
    state.measuring = true
    local ok, why = VRFW.host.once(MEASURE_TASK, function()
      state.measuring = false
      if P.state ~= state or state.map ~= nil then
        return
      end
      state.tries = state.tries + 1
      local m, failed = measure()
      if m == nil then
        log("skill panel measure " .. state.tries .. " of " .. M.tries .. " failed (" .. tostring(failed)
          .. "): the frame stays under the card")
        return
      end
      state.map = m
      if state.move ~= nil then
        guarded("measured card fill", P.focus, state.move)
      end
    end)
    if not ok then
      state.measuring = false
      state.tries = M.tries
      log("skill panel measure not scheduled (" .. tostring(why) .. "): the frame stays under the card")
    end
  end

  local function place(node, x, y)
    menu(VRFW.commands.NODE_POSITION, RIGHT.CARD, 0, node, AXIS.X, x)
    menu(VRFW.commands.NODE_POSITION, RIGHT.CARD, 0, node, AXIS.Y, y)
  end

  -- Moves the card's parts into the right column beside the frame (`framed`) or over the whole width (once per opening
  -- and place) and answers the top row's bottom on the anchor.
  local function column_on(state, framed)
    local m, mode = state.map, framed and "frame" or "wide"
    if state.column == mode then
      return state.row_bottom
    end
    state.column = mode
    local p, s, top, bh = m.pose, m.scale, ROW_TOP, R.band_height
    local left = COLUMN_LEFT[framed]
    -- the texts with the root: the name's top-left `pad` px into the band, centred in it
    local nx, ny = to_card(m, left + R.pad, top - (bh - R.name.box[2] * s) / 2)
    local dx, dy = nx - p.name[1], ny - p.name[2]
    local root = { p.root[1] + dx, p.root[2] + dy }
    place(RIGHT.ROOT, root[1] - p.root_parent[1], root[2] - p.root_parent[2])
    -- the band at the column's top-left, as wide as the column, `band_height` px high
    local bx, by = to_card(m, left, top)
    for _, band in ipairs(RIGHT.BANDS) do
      place(band, bx - root[1], by - root[2])
      menu(VRFW.commands.NODE_SIZE, RIGHT.CARD, 0, band, (COLUMN_RIGHT - left) / s, bh / s)
    end
    -- the AT number right-aligned `pad` px inside the band's right end, centred in it; the label left of it
    local at = R.at
    local ax, ay = to_card(m, COLUMN_RIGHT - R.pad, top - (bh - at.box[2] * s) / 2)
    local num = { p.at_number[1] - p.at[1], p.at_number[2] - p.at[2] }
    place(RIGHT.AT, ax - num[1] - root[1], ay - num[2] - root[2])
    place(RIGHT.AT_LABEL, num[1] - at.box[1] - at.label_gap - at.label_box[1],
      num[2] - (at.box[2] - at.label_box[2]) / 2)
    -- the name's box up to the label, the description's box up to the column's right pad
    local name_w = ax - at.box[1] - at.label_gap - at.label_box[1] - at.label_gap - nx
    menu(VRFW.commands.NODE_SIZE, RIGHT.CARD, 0, RIGHT.NAME, math.max(name_w, 0), R.name.box[2])
    local fx, fy = to_anchor(m, p.flavor[1] + dx, p.flavor[2] + dy)
    menu(VRFW.commands.NODE_SIZE, RIGHT.CARD, 0, RIGHT.FLAVOR, math.max((COLUMN_RIGHT - R.pad - fx) / s, 0),
      R.flavor.box[2])
    state.row_bottom = fy - R.flavor.box[2] * s
    if framed then
      state.row_bottom = math.min(top - FRAME_H, state.row_bottom)
    end
    return state.row_bottom
  end

  -- Puts the card's parts back at their retail place and size, its hidden meshes shown again.
  local function column_off(state)
    if not state.column then
      return
    end
    state.column = false
    local p = state.map.pose
    place(RIGHT.ROOT, p.root[1] - p.root_parent[1], p.root[2] - p.root_parent[2])
    for i, band in ipairs(RIGHT.BANDS) do
      local b = p["band" .. i]
      place(band, b[1] - p.root[1], b[2] - p.root[2])
      menu(VRFW.commands.NODE_SIZE, RIGHT.CARD, 0, band, R.retail_band[1], R.retail_band[2])
    end
    place(RIGHT.AT, p.at[1] - p.root[1], p.at[2] - p.root[2])
    place(RIGHT.AT_LABEL, p.at_label[1] - p.at[1], p.at_label[2] - p.at[2])
    menu(VRFW.commands.NODE_SIZE, RIGHT.CARD, 0, RIGHT.NAME, R.name.box[1], R.name.box[2])
    menu(VRFW.commands.NODE_SIZE, RIGHT.CARD, 0, RIGHT.FLAVOR, R.flavor.box[1], R.flavor.box[2])
    for _, mesh in ipairs(RIGHT.HIDE) do
      menu(VRFW.commands.SET_MESH_VISIBLE, RIGHT.CARD, mesh, true, 0)
    end
  end

  -- After each card fill while the parts are in the column: the dark box and the type icon hidden, the type pill shown
  -- (the fill and BasicQOL's pill graft set them).
  local function column_look()
    for _, mesh in ipairs(RIGHT.HIDE) do
      menu(VRFW.commands.SET_MESH_VISIBLE, RIGHT.CARD, mesh, false, 0)
    end
    menu(VRFW.commands.SET_MESH_VISIBLE, RIGHT.CARD, RIGHT.PILL_MESH, true, 0)
    menu(VRFW.commands.TEXT_VISIBLE, RIGHT.CARD, RIGHT.PILL_TEXT, true, 0)
  end

  -- True when move `move` shows the frame (its kind is not one of [panel.frame] none_kinds); asked once per opening
  -- and move.
  local function framed_of(state, move)
    local known = state.framed[move]
    if known == nil then
      local ok, value = VRFW.host.command(C.SKILL_INFO, move, F.kind_field)
      known = not (ok == true and NO_FRAME[value] == true)
      state.framed[move] = known
    end
    return known
  end

  -- The preview picture of move `move` ({ path, atlas, sprite }), nil without one; asked once per opening and move.
  local function picture_of(state, move)
    local known = state.pictures[move]
    if known == nil then
      local path, atlas, sprite = VRFW.host.command(C.PREVIEW, move)
      known = type(path) == "string" and path ~= "" and { path = path, atlas = atlas, sprite = sprite } or false
      state.pictures[move] = known
    end
    return known or nil
  end

  -- The texts of the technique passive rules that name move `move` as a passive ([panel.band.rule]), nil without one.
  local function rule_passive(move)
    local r = VRFW.host.command(C.RULES, move)
    if type(r) ~= "table" then
      return nil
    end
    local parts = {}
    for i = 1, tonumber(r.count) or 0 do
      if type(r[i]) == "string" and r[i] ~= "" then
        parts[#parts + 1] = r[i]
      end
    end
    if #parts == 0 then
      return nil
    end
    return { icon = G.band.rule.icon, kind = nil, columns = { table.concat(parts, G.band.rule.separator) } }
  end

  -- The passive of move `move`: its effect row (an aura move), else its rules; nil without one; read once per opening
  -- and move.
  local function passive_of(state, move)
    local known = state.passives[move]
    if known == nil then
      known = VictoryRoadDeluxe.keshin_passive_box.passive_of(move) or rule_passive(move) or false
      state.passives[move] = known
    end
    return known or nil
  end

  -- Paints shown border copy `layer` with the plain atlas' white frame and tints it `colour` once the atlas is in: the
  -- tint after the sprite on the shown layer (owner bug 2026-12-07: tinted at the copy's opening, both borders drew
  -- white).
  local function paint_border(layer, colour, id)
    VRFW.paint.texture(B_SPEC.atlas, id, function()
      menu(VRFW.commands.SET_SPRITE, layer, BORDER.ATLAS, BORDER.SPRITE, BORDER.SLOT, 0, 0)
      menu(VRFW.commands.MATERIAL_COLOR, layer, 0, BORDER.TINT, colour[1], colour[2], colour[3])
    end)
  end

  -- Shows «Sin imagen» on the frame (`on`) or not.
  local function show_empty(state, on)
    if state.empty == on then
      return
    end
    state.empty = on
    menu(VRFW.commands.TEXT_VISIBLE, IMAGE.LAYER, EMPTY.TEXT, on, 0)
  end

  -- Shows the frame of move `move` with its outer top-left at `left`, `top` on the anchor (nil `top` hides it):
  -- picture `pic`, its quad shown once its atlas is in and only while that move is still the one shown; without `pic`,
  -- «Sin imagen».
  local function show_image(state, move, pic, left, top)
    state.place = top ~= nil
    if top == nil then
      state.image = nil
      menu(C.VISIBLE, IMAGE.LAYER, 0, false)
      menu(C.VISIBLE, BORDER.FRAME, 0, false)
      return
    end
    menu(C.POS, BORDER.FRAME, left, top, 0, 0)
    menu(C.VISIBLE, BORDER.FRAME, 0, true)
    paint_border(BORDER.FRAME, F.colour, PAINT.FRAME)
    menu(C.POS, IMAGE.LAYER, left + F.border, top - F.border, 0, 0)
    menu(C.VISIBLE, IMAGE.LAYER, 0, true)
    show_empty(state, pic == nil)
    if pic == nil then
      state.image = nil
      menu(VRFW.commands.NODE_VISIBLE, IMAGE.LAYER, IMAGE.NODE, false, 0)
      return
    end
    if state.image == move then
      return
    end
    state.image = move
    menu(VRFW.commands.NODE_VISIBLE, IMAGE.LAYER, IMAGE.NODE, false, 0)
    VRFW.paint.texture(pic.path, PAINT.IMAGE, function()
      if P.state == state and state.image == move then
        menu(VRFW.commands.SET_SPRITE, IMAGE.LAYER, pic.atlas, pic.sprite, IMAGE.SLOT, 0, 0)
        menu(VRFW.commands.NODE_VISIBLE, IMAGE.LAYER, IMAGE.NODE, true, 0)
      end
    end)
  end

  -- Fills the band with passive `p` (its icon and description) and answers its height.
  local function fill_band(p)
    local B, t = VictoryRoadDeluxe.keshin_passive_box, G.band.text
    local style, count = B.set_lines(BAND.LAYER, BAND.TEXT, B.plain_text(p.columns[1]), BAND_FIT)
    local lines = count * style.line
    local height = math.max(G.band.icon_base, lines) + 2 * G.band.pad
    local middle = -height / 2
    menu(VRFW.commands.NODE_POSITION, BAND.LAYER, 0, BAND.TEXT_PAGE, AXIS.X, TEXT_LEFT - t.at[1])
    menu(VRFW.commands.NODE_POSITION, BAND.LAYER, 0, BAND.TEXT_PAGE, AXIS.Y, middle - (t.at[2] - t.box[2] / 2))
    for node, side in pairs({ [BAND.BASE] = G.band.icon_base, [BAND.ICON] = G.band.icon }) do
      menu(VRFW.commands.NODE_POSITION, BAND.LAYER, 0, node, AXIS.Y, middle + side / 2)
    end
    B.buff_icon(BAND.LAYER, p)
    menu(VRFW.commands.NODE_SIZE, BAND.LAYER, 0, PLATE, CARD_W, height)
    return height
  end

  -- Shows the band (and its border) of height `height` with its top at `top` on the anchor (nil hides them).
  local function show_band(state, top, height)
    local on = top ~= nil
    state.band = on
    if on then
      local w = B_SPEC.width
      menu(C.POS, BAND.LAYER, -CARD_W / 2, top, 0, 0)
      menu(C.POS, BORDER.LAYER, -CARD_W / 2 - w, top + w, 0, 0)
      menu(VRFW.commands.NODE_SIZE, BORDER.LAYER, 0, BORDER.NODE, CARD_W + 2 * w, height + 2 * w)
    end
    menu(C.VISIBLE, BORDER.LAYER, 0, on)
    menu(C.VISIBLE, BAND.LAYER, 0, on)
    if on then
      paint_border(BORDER.LAYER, B_SPEC.colour, PAINT.BORDER)
    end
  end

  --- Shows the preview key in the frame's corner while the screen's guide shows the prompt of role [panel.glyph] role
  --- (asked after the screen set its guide), else hides it.
  function P.glyph()
    local state = P.state
    if state == nil then
      return
    end
    local icon = state.place and VRFW.footer_prompts ~= nil
      and VRFW.footer_prompts.shown_role(VRFW.host.stem(), G.glyph.role) or nil
    local on = icon ~= nil
    if on then
      local glyph = VRFW.host.command(VRFW.commands.TEXT_GET, icon)
      menu(C.TEXT, IMAGE.LAYER, GLYPH.TEXT, type(glyph) == "string" and glyph or "", 0)
    end
    if on ~= state.glyph then
      state.glyph = on
      menu(VRFW.commands.TEXT_VISIBLE, IMAGE.LAYER, GLYPH.TEXT, on, 0)
    end
  end

  --- Hides the panel and puts the card back at its retail place and layout (an aura move, another tab, an empty list,
  --- Back).
  function P.hide()
    VictoryRoadDeluxe.level_box.hide()
    VictoryRoadDeluxe.skill_card.set_raise(0)
    local state = P.state
    if state == nil or state.move == nil then
      return
    end
    state.move = nil
    column_off(state)
    show_image(state, nil, nil, nil, nil)
    show_band(state, nil)
    P.glyph()
  end

  --- The card shows move `move`: on the plain move card its panel, the card raised over it; else no panel.
  function P.focus(move)
    if not VictoryRoadDeluxe.skill_card.plain(move) then
      return P.hide()
    end
    local state = build()
    state.move = move
    -- the card is measured at the next frame, never inside its fill (its layout and raise are not in yet)
    measure_next_frame(state)
    local framed = framed_of(state, move)
    local pic = framed and picture_of(state, move) or nil
    local passive = passive_of(state, move)
    local levels = VictoryRoadDeluxe.level_box.count(move)
    -- the top row on the anchor (layout px, y up, the card's centre at 0): the card's parts in the column beside the
    -- frame (a move without one: over the whole width); not measured, the frame under the retail card
    local frame_top, row_bottom
    if state.map ~= nil then
      frame_top, row_bottom = framed and ROW_TOP or nil, column_on(state, framed)
      column_look()
    elseif framed then
      frame_top = -CARD_H / 2 - G.gap
      row_bottom = frame_top - FRAME_H
    else
      row_bottom = -CARD_H / 2
    end
    local row_h = ROW_TOP - row_bottom
    local band_top, band_height, level_top, top
    if passive ~= nil then
      band_height = fill_band(passive)
      band_top = row_bottom - G.gap
    end
    if levels > 0 then
      -- the fixed structure: the stack with the tallest band ends at the bottom, the level row's bottom there
      top = math.max(G.min_top, CARD.bottom - (row_h + 2 * G.gap + BAND_MAX + LEVELS.height))
      level_top = -(CARD.bottom - LEVELS.height - (top + CARD_H / 2))
    else
      local stack = row_h + (band_height ~= nil and G.gap + band_height or 0)
      -- the card's top (screen px): `top` or higher so the stack ends at the bottom, never over `min_top`
      top = math.max(G.min_top, math.min(G.top, CARD.bottom - stack))
    end
    VictoryRoadDeluxe.skill_card.set_raise(RETAIL_TOP - top)
    show_image(state, move, pic, ROW_LEFT, frame_top)
    show_band(state, band_top, band_height)
    if level_top ~= nil then
      VictoryRoadDeluxe.level_box.focus(move, level_top)
    else
      VictoryRoadDeluxe.level_box.hide()
    end
    P.glyph()
  end

  -- a new opening builds its layers again and measures the card again; the old move card's passive page leaves out
  -- the rules this panel's band shows (MoveCard move_card.lua)
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      P.state = nil
      SKILL_CARD_RULES_SHOWN = true
      return game_init(...)
    end
  end)

  VRFW.host.wrap("UpdateSkillDetailWindow", function(game_detail)
    return function(move, ...)
      local r = table.pack(game_detail(move, ...))
      guarded("card fill", P.focus, move)
      return table.unpack(r, 1, r.n)
    end
  end)

  -- the screen sets its guide after the card fill: the preview prompt shows or not
  VRFW.host.wrap("UpdateButtonGuide", function(game_guide)
    return function(...)
      local r = table.pack(game_guide(...))
      guarded("guide", P.glyph)
      return table.unpack(r, 1, r.n)
    end
  end)

  -- another tab or filter: a list with rows fills the card again; an empty one fills no card, so the panel goes
  local function hide_when_empty()
    local rows = menu(VRFW.commands.LIST_COUNT, C.LIST)
    if type(rows) ~= "number" or rows <= 0 then
      P.hide()
    end
  end

  VRFW.host.wrap("OnChangeFocus", function(game_focus)
    return function(layer, ...)
      local r = table.pack(game_focus(layer, ...))
      if layer == C.TAB_ITEM then
        guarded("tab focus", hide_when_empty)
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("OnAfterReceiveFilterParam", function(game_filter)
    return function(...)
      local r = table.pack(game_filter(...))
      guarded("filter", hide_when_empty)
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("OnBack", function(game_back)
    return function(...)
      guarded("back", P.hide)
      return game_back(...)
    end
  end)
end
