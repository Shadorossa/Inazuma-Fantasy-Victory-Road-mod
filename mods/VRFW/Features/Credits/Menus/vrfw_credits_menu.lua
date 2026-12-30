-- vrfw_credits_menu: the credits screen (its [[VRFW.MenuScreen]] in Features/Credits/Menus/menu.toml;
-- docs/framework/credits-screen.md). The tabs and cards come from CMND_VRFW_CREDITS_MENU (Features/Credits/Scripts/
-- credits.lua): one tab per VRFW.Menu.CreditSection that holds cards, each card a VRFW.Menu.Credit of the active mods
-- with the badge of the tab's VRFW.Menu.CreditRole (a person with several roles is a card in each role's tab). Built from
-- the game's own pieces: its own full-screen background, the header («Credits · <tab>  n / N»), the tabs at the top
-- (each its role icon, owner 2026-12-11 «Pon las tarjetas por iconos»; L1 / R1 change the tab), the shown tab's cards as a
-- paged grid on the left (picture and the name under it, no box per person; a gold frame round the picture under the
-- cursor; the directions move, the grid pages by grid_cols x grid_rows; page dots and the page line under it), and on
-- the right the player of the card under the cursor as a 3D model from the waist up, arms crossed, filling the side from
-- under the header to the bottom (VRFW.model_card: one model per cursor change, the previous one freed first), with the
-- person's card over him at his hip: a dark see-through rounded box holding the picture, the name right of it and the
-- tab's role badge under the name (a box in the role's gradient with its icon and name, as wide as they are), the
-- description under them (owner 2026-12-13). Every box is a square with slightly rounded corners (VRFW.screen_art.round_box; owner 2026-12-13: no
-- circles). The mouse (VRFW.pointer): hovering a cell selects it, a click on a tab shows it,
-- the wheel moves a row, the right click is Back. While the screen is up the parent menu's header and button guide are
-- hidden (VRFW.menu_bars) and the menus below hear `cover_event` (they hide their layers and scene actors, so the
-- background-pass backdrop behind the 3D player shows alone); both are undone when the screen closes by any path
-- (FinalizeMenu). Everything is drawn at open and at each move, tab change or texture arrival; the pointer is read only
-- in frames with input news; the model card steps only while a model builds or is freed. Layout, sounds and names:
-- VRFW's options.toml [config.credits_menu].
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

-- The plain shape and tint of a picture while it has none (docs/framework/screen-art.md).
local FALLBACK = {pfp = {"square", {0.55, 0.6, 0.7}}}
-- The pool sizes of Features/Credits/Menus/menu.toml: flat quads (QuadPool); pictures (the cells', then the card's
-- picture); text lines (tab labels, then the cells' names, then the SCREEN_LINE lines, then the TAB_KEYS lines).
local POOL = {quad = 107, pfp = 29, text = 41}
-- The tabs and grid cells the pools hold.
local TABS, CELLS = 7, 28
-- The card's text lines and the page line, after the tab labels and the cells' names.
local SCREEN_LINE = {name = 0, description = 1, page = 2, badge = 3}
-- The tab keys' glyph lines (L1 left of the tabs, R1 right of them), after the SCREEN_LINE lines; their pointer zones.
local TAB_KEYS = {previous = 4, next = 5}
local WHITE = {1, 1, 1}
-- The name the screen hides the parent's bars under (VRFW.menu_bars).
local COVER_OWNER = "VRFW.credits_menu"
local TEXT = {title = "vrfw_credits_title", header = "vrfw_credits_header_section", page = "vrfw_credits_page",
  move = "vrfw_credits_key_move", category = "vrfw_credits_key_category", blank = "vrfw_credits_key_blank",
  previous = "vrfw_credits_glyph_l1", next = "vrfw_credits_glyph_r1"}
-- The button guide's entries: a label (TEXT), its glyph texts of at most two keys each (Texts/credits.toml; see
-- ButtonGuide) and the key command a click sends.
local GUIDE = {
  {text = "move", glyphs = {"vrfw_credits_glyph_up_down", "vrfw_credits_glyph_left_right"}, key = "down"},
  {text = "category", glyphs = {"vrfw_credits_glyph_l1r1"}, key = "tab"},
}

local S = {
  N = nil,                 -- the layer, node, command and key hashes, made in OnInit
  sections = {},           -- the tabs in screen order (CMND_VRFW_CREDITS_MENU): { key, text, icon_atlas, icon_sprite,
                           -- cards = { { name, role, description, pfp_atlas, pfp_sprite, card, uniform } } }
  tab = 1,                 -- the shown tab
  sel = 1,                 -- the card under the cursor in the shown tab
  ready = false,
  closing = false,         -- Back was pressed: the model is freed, then the screen closes
  close_frames = 0,        -- frames waited at Back for the model to be freed
  covered = nil,           -- the menus whose header and guide the screen hid while it is up (VRFW.menu_bars.hide)
  cover_sent = false,      -- the menus below were asked to hide (cover_event on)
  lost = false,            -- opened with no cards or no layout: it closes at its first step
  zones = {},              -- the pointer boxes: cells by card number, tabs by negative tab number, the tab keys by
                           -- TAB_KEYS name
  news = nil,              -- the input news version (VRFW.input_news) the pointer was last read at
  refused = {},            -- the pictures and icons whose sprite the game refused, by atlas: logged once, not drawn
  widths = {},             -- the measured width of a text at text scale 1, by text (one visit)
  model = nil,             -- the model card of the player (VRFW.model_card)
  model_busy = false,      -- the model card builds or frees a model: it steps until it stands or is free
  model_key = nil,         -- the player and kit the model card was last asked for ("" = none)
  finalize_wrapped = false,
}
local config = nil              -- [config.credits_menu] (CMND_VRFW_CREDITS_MENU)
local Kit, Ptr, Log = nil, nil, nil

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function Sound(name)
  VRFW.host.command(VRFW.commands.SND_PLAY_SE, VRFW.crc32(tostring(name)))
end

-- The text of key `key` (a name), "" for an empty key.
local function KeyText(key)
  if type(key) ~= "string" or key == "" then
    return ""
  end
  return Kit.text(VRFW.crc32(key))
end

-- Text key `key` with {1}, {2}... filled from the arguments.
local function Text(key, ...)
  return VRFW.text_fold.fill_template(KeyText(key), ...)
end

-- True when `c` is an [r, g, b] colour.
local function IsColour(c)
  return type(c) == "table" and #c == 3 and type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number"
end

-- A layout colour [r, g, b] (0 to 255) as a 0..1 tint.
local function Tint(c)
  return {c[1] / 255, c[2] / 255, c[3] / 255}
end

-- The layout numbers and names the screen draws with: a layout that lacks one is not shown.
local LAYOUT_NUMBERS = {"corner_radius", "tab_row_centre_x", "tab_key_gap", "tab_key_w", "tab_y", "tab_h", "tab_gap",
  "tab_icon_size", "tab_scale", "text_node_x", "char_w", "grid_left", "grid_top", "grid_cols", "grid_rows", "tile_w",
  "tile_h", "tile_gap", "tile_pfp_dy", "tile_pfp_size", "tile_name_dy", "tile_name_scale", "lit_frame_w", "dots_y",
  "dot_size", "dot_gap", "page_gap", "page_scale", "card_left", "card_w", "card_hip_y", "card_pad", "card_pfp_size",
  "card_text_gap", "card_name_dy", "card_role_dy", "card_name_scale", "card_description_gap",
  "card_description_h", "card_description_scale", "card_alpha", "fit_min_scale", "badge_h", "badge_pad",
  "badge_icon_size", "badge_icon_gap", "badge_text_scale", "badge_dark_above", "model_waist_part", "model_centre",
  "priority_panel", "priority_card", "priority_badge", "priority_pfp", "priority_text", "priority_background",
  "priority_chrome", "guide_offset", "close_frames"}
local LAYOUT_NAMES = {"menu", "header_mode_icon", "sound_move", "sound_tab", "sound_back", "cover_event", "model_clips"}
local LAYOUT_COLOURS = {"tab_colour", "tab_lit_colour", "lit_frame_colour", "dot_colour", "dot_lit_colour",
  "card_colour", "badge_text_colour", "badge_text_dark_colour"}

-- The names of the layout values `layout` lacks (and a grid too big for the pools), comma separated; nil when it has
-- them all.
local function MissingLayout(layout)
  local missing = {}
  for _, key in ipairs(LAYOUT_NUMBERS) do
    if type(layout[key]) ~= "number" then
      missing[#missing + 1] = key
    end
  end
  for _, key in ipairs(LAYOUT_NAMES) do
    if type(layout[key]) ~= "string" then
      missing[#missing + 1] = key
    end
  end
  for _, key in ipairs(LAYOUT_COLOURS) do
    if not IsColour(layout[key]) then
      missing[#missing + 1] = key .. " ([r, g, b])"
    end
  end
  if type(layout.cover_layers) ~= "table" then
    missing[#missing + 1] = "cover_layers"
  end
  local box = layout.model_box
  if type(box) ~= "table" or #box ~= 4 then
    missing[#missing + 1] = "model_box (x, y, w, h)"
  end
  local waist = layout.model_waist_part
  if type(waist) == "number" and (waist <= 0 or waist >= 1) then
    missing[#missing + 1] = "model_waist_part between 0 and 1"
  end
  local cells = (tonumber(layout.grid_cols) or 0) * (tonumber(layout.grid_rows) or 0)
  if cells < 1 or cells > CELLS or cells >= POOL.pfp then
    missing[#missing + 1] = "grid_cols x grid_rows that fit the pools of menu.toml"
  end
  return #missing > 0 and table.concat(missing, ", ") or nil
end

-- The cells of a page.
local function PageSize()
  return config.grid_cols * config.grid_rows
end

-- The flat quad pool's parts in order and the first quad of each, made in OnInit (VRFW.screen_art is there then): the
-- tabs' rounded boxes, the lit frame, the page dots, the card's see-through box, the badge's rounded box and its fade,
-- the badge's icon, the tabs' icons.
local QUAD_PARTS = {"tab_boxes", "frame", "dots", "card", "badge", "fade", "icon", "tab_icons"}
local QUAD, QUAD_FIRST = nil, nil

-- Lays the parts out (QUAD, QUAD_FIRST); false when they do not fit the quad pool of menu.toml.
local function QuadPool()
  local box = VRFW.screen_art.ROUND_BOX_QUADS
  QUAD = {tab_boxes = TABS * box, frame = box, dots = 8, card = box, badge = box, fade = 1, icon = 1, tab_icons = TABS}
  QUAD_FIRST = {}
  local next_quad = 0
  for _, part in ipairs(QUAD_PARTS) do
    QUAD_FIRST[part] = next_quad
    next_quad = next_quad + QUAD[part]
  end
  return next_quad <= POOL.quad
end

-- The text line of a cell's name (0-based cell) and of a SCREEN_LINE line: after the tab labels.
local function CellLine(t)
  return TABS + t
end

local function ScreenLine(line)
  return TABS + CELLS + line
end

-- Every hash the screen sends, from its names.
local function Names()
  local crc = VRFW.crc32
  local line = VRFW.screen_kit.TEXT_LINE
  local meshes = {}
  for i, name in ipairs(line.ROW_MESHES) do
    meshes[i] = crc(name)
  end
  local cover = {}
  for i, name in ipairs(config.cover_layers) do
    cover[i] = crc(tostring(name))
  end
  return {
    menu = crc(config.menu),
    anchor = crc("save01_02_list_item"), header = crc("mainmenu90_01_header"),
    background = crc("mainmenu90_00_background"), backdrop = crc("vrfw_credits_backdrop"),
    model = crc("vrfw_credits_model"), cover = cover,
    guide_line = crc("mainmenu90_05_content_guide_line01"), cursor = crc("cmn05_01_cursor"),
    button_guide = crc("mainmenu01_06_base_button_guide"), button = crc("mainmenu01_07_button_guide"),
    back_arrow = crc("mainmenu01_10_return_arrow_button_guide"),
    quad = crc("vrfw_credits_quad"), pfp = crc("vrfw_credits_pfp"), text = crc("vrfw_credits_text"),
    text_on = crc(line.TEXT_ON), text_off = crc(line.TEXT_OFF), row_meshes = meshes,
    sub_title = crc("_text_sub_title02"),
    up = crc("VRFW.credits_menu_up"), down = crc("VRFW.credits_menu_down"),
    left = crc("VRFW.credits_menu_left"), right = crc("VRFW.credits_menu_right"),
    tab_previous = crc("VRFW.credits_menu_tab_previous"), tab_next = crc("VRFW.credits_menu_tab_next"),
    keys = {down = crc("CMD_DOWN"), tab = crc("CMD_FUNCR1")},
  }
end

-- Reads the layout and the tabs; false when one is missing (the screen then closes).
local function Load()
  local served = VRFW.host.command(VRFW.commands.VRFW_CREDITS_MENU)
  config = type(served) == "table" and served.layout or nil
  if type(config) ~= "table" or type(config.menu) ~= "string" then
    Log("open: [config.credits_menu] is not served: closing")
    return false
  end
  local missing = MissingLayout(config)
  if missing ~= nil then
    Log("open: [config.credits_menu] lacks", missing, ": closing")
    return false
  end
  S.N = Names()
  S.sections = type(served.sections) == "table" and served.sections or {}
  if #S.sections == 0 then
    Log("open: no VRFW.Menu.Credit of a known tab declared by an active mod: closing")
    return false
  end
  if not QuadPool() then
    Log("open: the quad pool of menu.toml holds", POOL.quad, "quads, fewer than the screen draws: closing")
    return false
  end
  if #S.sections > TABS then
    Log("open:", #S.sections, "tabs, the screen shows the first", TABS, "(menu.toml pools)")
  end
  S.tab, S.sel = 1, 1
  return true
end

-- The cards of the shown tab.
local function Cards()
  return S.sections[S.tab].cards
end

-- The shown page (1-based) and the tab's pages.
local function Page()
  return math.floor((S.sel - 1) / PageSize()) + 1, math.max(1, math.ceil(#Cards() / PageSize()))
end

-- Sets the draw priority of (layer, idx).
local function Priority(layer, idx, priority)
  Kit.set(layer, idx, "prio", VRFW.screen_kit.C.SET_PRIO, layer, idx, priority, true)
end

-- The drawn width of `text` at text scale 1 (measured on text line `idx` once a visit; the layout's char_w per text unit
-- when the game does not measure it).
local function Width(idx, text)
  local w = S.widths[text]
  if w == nil then
    Kit.scale(S.N.text, idx, 1, 1)
    w = VRFW.text_fold.measure(S.N.text, idx, S.N.text_on, text) or VRFW.text_fold.units(text) * config.char_w
    S.widths[text] = w
  end
  return w
end

-- `text` on text line `idx` fitted to `room` px at `scale`: the scale shrunk down to `min_scale` (fit_min_scale when
-- nil; 0 = shrunk as far as it takes, never cut), then the text cut with an ellipsis to the longest cut whose measured
-- width fits; answers the text, its scale and its drawn width.
local function Fit(idx, text, scale, room, min_scale)
  room = math.max(room, config.char_w)
  local w = Width(idx, text)
  if w * scale <= room then
    return text, scale, w * scale
  end
  local fitted = math.max(min_scale or config.fit_min_scale, room / w)
  if w * fitted <= room then
    return text, fitted, w * fitted
  end
  -- the cut measured, not guessed from char_w (a guess let «GalaxyDivini…» run past its cell, owner 2026-12-11)
  local units = math.floor(room / (config.char_w * fitted))
  local cut = VRFW.text_fold.cut(text, units)
  while units > 1 and Width(idx, cut) * fitted > room do
    units = units - 1
    cut = VRFW.text_fold.cut(text, units)
  end
  return cut, fitted, Width(idx, cut) * fitted
end

-- Text line `idx`: `text` at `scale` with its left edge at x and its middle at y, in the lit row's ink when `lit`, else
-- in the plain ink (the interface theme colours both), or in `colour` (a 0..255 [r, g, b]) when given.
local function Line(idx, text, x, y, scale, lit, colour)
  local N = S.N
  Kit.show(N.text, idx)
  Kit.scale(N.text, idx, scale, scale)
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, N.text, lit and N.text_on or N.text_off, text, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, N.text, N.text_on, lit, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, N.text, N.text_off, not lit, idx)
  if colour ~= nil then
    local rgb = math.floor(colour[1]) * 65536 + math.floor(colour[2]) * 256 + math.floor(colour[3])
    Kit.set(N.text, idx, "colour", VRFW.commands.TEXT_COLOUR, N.text, idx, N.text_on, true, VRFW.text_colour(rgb))
  end
  Priority(N.text, idx, config.priority_text)
  Kit.place(N.text, idx, x - config.text_node_x * scale, y)
end

-- Text line `idx` with `text` centred across on cx, fitted to `room` px (Fit, down to `min_scale`); hidden when the
-- text is empty.
local function CentredLine(idx, text, cx, y, scale, room, lit, min_scale)
  if text == "" then
    Kit.hide_off_screen(S.N.text, idx)
    return
  end
  local shown, fitted, w = Fit(idx, text, scale, room, min_scale)
  Line(idx, shown, cx - w / 2, y, fitted, lit)
end

-- A flat quad of the plain art `shape` (vrfw_plain_<shape>) on quad slot `slot`: w x h centred on (cx, cy), in `tint`
-- (0..1), at `priority`.
local function Flat(slot, shape, cx, cy, w, h, tint, priority)
  local N = S.N
  local tex_crc, sprite_crc = VRFW.screen_art.plain(shape)
  Kit.textured_quad(N.quad, slot, tex_crc, sprite_crc, cx, cy, w, h)
  Kit.colour(N.quad, slot, tint)
  Priority(N.quad, slot, priority)
end

-- Hides `count` quads from quad slot `first`.
local function HideQuads(first, count)
  for slot = first, first + count - 1 do
    Kit.hide_off_screen(S.N.quad, slot)
  end
end

-- A rounded box (VRFW.screen_art.round_box) on the quads from slot `first`: w x h with its top-left corner at (x, y),
-- corners of radius r, in `tint` at `priority`; `tint_of(piece)` (optional) gives a piece its own tint; `alpha`
-- (optional, 0..1) makes it see-through.
local function RoundBox(first, x, y, w, h, r, tint, priority, tint_of, alpha)
  VRFW.screen_art.round_box(x, y, w, h, r, function(q, i)
    local slot = first + i - 1
    Flat(slot, q.shape, q.cx, q.cy, q.w, q.h, tint_of and tint_of(q) or tint, priority)
    if alpha ~= nil then
      Kit.set(S.N.quad, slot, "a", VRFW.screen_kit.C.ALPHA, S.N.quad, slot, 0, alpha)
    end
  end)
end

-- Draws a picture of `atlas` / `sprite` on (layer, slot), `size` px square centred on (x, y): its own sprite once its
-- atlas is in; while the atlas loads (the kit draws again once it is in) or when the game refused the sprite, the plain
-- placeholder when `placeholder`, else nothing. False when nothing is drawn.
local function Picture(layer, slot, atlas, sprite, x, y, size, priority, placeholder)
  local tex_crc = atlas ~= "" and not S.refused[atlas] and Kit.texture(atlas) or nil
  if tex_crc and Kit.textured_quad(layer, slot, tex_crc, VRFW.crc32(sprite or ""), x, y, size, size) ~= false then
    Priority(layer, slot, priority)
    return true
  end
  if tex_crc then
    S.refused[atlas] = true
    Log("picture: sprite", sprite, "refused in", atlas, placeholder and ": the placeholder is drawn" or ": not drawn")
  end
  if not placeholder then
    Kit.hide_off_screen(layer, slot)
    return false
  end
  Kit.art_quad(layer, slot, "pfp", x, y, size, size)
  Priority(layer, slot, priority)
  return true
end

-- `card`'s profile picture on picture slot `slot`.
local function Pfp(card, slot, x, y, size)
  Picture(S.N.pfp, slot, card.pfp_atlas or "", card.pfp_sprite, x, y, size, config.priority_pfp, true)
end

-- The width of tab t: its role icon (tab_icon_size) with half a tab height of box on each side, or, for a tab with no
-- icon (no role naming it has one, logged by credits.lua) or whose icon the game refused, its name as wide as its
-- measured text; answers the width, whether it shows its icon, and its name ("" with an icon).
local function TabSize(t)
  local section = S.sections[t]
  local atlas = section.icon_atlas or ""
  local has_icon = atlas ~= "" and not S.refused[atlas]
  local name = has_icon and "" or KeyText(section.text)
  local inner = has_icon and config.tab_icon_size or Width(t - 1, name) * config.tab_scale
  return inner + config.tab_h, has_icon, name
end

-- A tab key's glyph (TAB_KEYS `side`: the game's button tag of L1 / R1, drawn as the pad's own button) with its left
-- edge at x, at tab_scale, tab_key_w wide at scale 1 (the game measures a glyph tag narrower than it draws); its
-- pointer zone in zones[side]. Answers its width.
local function DrawTabKey(zones, side, x)
  local w = config.tab_key_w * config.tab_scale
  Line(ScreenLine(TAB_KEYS[side]), KeyText(TEXT[side]), x, config.tab_y, config.tab_scale, false)
  zones[side] = {x = x + w / 2, y = config.tab_y, hw = w / 2, hh = config.tab_h / 2}
  return w
end

-- The tab bar: one rounded box per tab that fits, tab_gap apart, the shown one lit, holding its role icon (the tab's
-- name is in the header) or its name; the L1 glyph tab_key_gap left of the first tab and the R1 glyph tab_key_gap
-- right of the last; the whole row centred across on tab_row_centre_x, whatever the number of tabs. The slots past the
-- last tab hidden.
local function DrawTabs(zones)
  local N = S.N
  local count = math.min(#S.sections, TABS)
  local sizes, row = {}, 0
  for t = 1, count do
    sizes[t] = {TabSize(t)}
    row = row + sizes[t][1] + (t > 1 and config.tab_gap or 0)
  end
  local left = config.tab_row_centre_x - (2 * (config.tab_key_w * config.tab_scale + config.tab_key_gap) + row) / 2
  local x, y = left + DrawTabKey(zones, "previous", left) + config.tab_key_gap, config.tab_y
  local tab_tint, lit_tint = Tint(config.tab_colour), Tint(config.tab_lit_colour)
  local box = VRFW.screen_art.ROUND_BOX_QUADS
  for t = 1, TABS do
    local first, icon = QUAD_FIRST.tab_boxes + (t - 1) * box, QUAD_FIRST.tab_icons + t - 1
    if t > count then
      HideQuads(first, box)
      Kit.hide_off_screen(N.text, t - 1)
      Kit.hide_off_screen(N.quad, icon)
    else
      local section = S.sections[t]
      local w, has_icon, name = sizes[t][1], sizes[t][2], sizes[t][3]
      local lit = t == S.tab
      RoundBox(first, x, y - config.tab_h / 2, w, config.tab_h, config.corner_radius, lit and lit_tint or tab_tint, config.priority_card)
      if has_icon then
        -- while its atlas loads nothing shows in the box (the kit draws again once it is in); a refused sprite is
        -- logged by Picture and the next drawing shows the name
        if Picture(N.quad, icon, section.icon_atlas, section.icon_sprite, x + w / 2, y, config.tab_icon_size,
          config.priority_pfp, false) then
          Kit.colour(N.quad, icon, WHITE)
        end
        Kit.hide_off_screen(N.text, t - 1)
      else
        Kit.hide_off_screen(N.quad, icon)
        Line(t - 1, name, x + config.tab_h / 2, y, config.tab_scale, lit)
      end
      zones[-t] = {x = x + w / 2, y = y, hw = w / 2, hh = config.tab_h / 2}
      x = x + w + config.tab_gap
    end
  end
  DrawTabKey(zones, "next", x - config.tab_gap + config.tab_key_gap)
end

-- The gold frame round the picture of the card under the cursor (centred on (cx, cy), `size` px): a rounded box
-- lit_frame_w px wider on every side under the picture; nil hides it.
local function DrawFrame(cx, cy, size)
  local first, box = QUAD_FIRST.frame, VRFW.screen_art.ROUND_BOX_QUADS
  if cx == nil then
    HideQuads(first, box)
    return
  end
  local b = config.lit_frame_w
  RoundBox(first, cx - size / 2 - b, cy - size / 2 - b, size + 2 * b, size + 2 * b, config.corner_radius + b,
    Tint(config.lit_frame_colour), config.priority_card)
end

-- The grid: the shown page's cards, one cell each: the picture and the name under it (cut with «…» to the cell, never
-- over the next picture), a gold frame round the picture under the cursor; the cells past the last card hidden.
local function DrawGrid(zones)
  local N, cards = S.N, Cards()
  local top = (Page() - 1) * PageSize()
  local framed = false
  for t = 0, CELLS - 1 do
    local i = top + t + 1
    local card = t < PageSize() and cards[i] or nil
    if card == nil then
      Kit.hide_off_screen(N.pfp, t)
      Kit.hide_off_screen(N.text, CellLine(t))
    else
      local col, row = t % config.grid_cols, math.floor(t / config.grid_cols)
      local x = config.grid_left + col * (config.tile_w + config.tile_gap)
      local y = config.grid_top + row * (config.tile_h + config.tile_gap)
      local cx, lit = x + config.tile_w / 2, i == S.sel
      Pfp(card, t, cx, y + config.tile_pfp_dy, config.tile_pfp_size)
      if lit then
        DrawFrame(cx, y + config.tile_pfp_dy, config.tile_pfp_size)
        framed = true
      end
      -- the name keeps its size and is cut with «…» to its cell (owner 2026-12-13)
      CentredLine(CellLine(t), card.name, cx, y + config.tile_name_dy, config.tile_name_scale, config.tile_w, lit, config.tile_name_scale)
      zones[i] = {x = cx, y = y + config.tile_h / 2, hw = config.tile_w / 2, hh = config.tile_h / 2}
    end
  end
  if not framed then
    DrawFrame(nil)
  end
end

-- Under the grid: one dot per page (the shown one lit; none past QUAD.dots pages or with one page) and the page line.
local function DrawPages()
  local N = S.N
  local page, pages = Page()
  local cx = config.grid_left + (config.grid_cols * (config.tile_w + config.tile_gap) - config.tile_gap) / 2
  local dots = (pages > 1 and pages <= QUAD.dots) and pages or 0
  local dots_w = dots > 0 and dots * config.dot_size + (dots - 1) * config.dot_gap or 0
  local line = pages > 1 and Text(TEXT.page, page, pages) or ""
  local idx = ScreenLine(SCREEN_LINE.page)
  local line_w = line ~= "" and Width(idx, line) * config.page_scale or 0
  local gap = (dots > 0 and line ~= "") and config.page_gap or 0
  local x = cx - (dots_w + gap + line_w) / 2
  local dot_tint, lit_tint = Tint(config.dot_colour), Tint(config.dot_lit_colour)
  for d = 1, QUAD.dots do
    local slot = QUAD_FIRST.dots + d - 1
    if d > dots then
      Kit.hide_off_screen(N.quad, slot)
    else
      local dx = x + (d - 1) * (config.dot_size + config.dot_gap) + config.dot_size / 2
      Flat(slot, "square", dx, config.dots_y, config.dot_size, config.dot_size, d == page and lit_tint or dot_tint, config.priority_card)
    end
  end
  if line == "" then
    Kit.hide_off_screen(N.text, idx)
  else
    Line(idx, line, x + dots_w + gap, config.dots_y, config.page_scale, false)
  end
end

-- The ink of a badge's name: badge_text_dark_colour on a light gradient (the mean luminance of its two ends above
-- badge_dark_above), else badge_text_colour.
local function BadgeInk(role)
  local function luminance(c)
    return 0.2126 * c[1] + 0.7152 * c[2] + 0.0722 * c[3]
  end
  if (luminance(role.start) + luminance(role.finish)) / 2 > config.badge_dark_above then
    return config.badge_text_dark_colour
  end
  return config.badge_text_colour
end

-- Whether the role's icon is drawn on its badge.
local function BadgeHasIcon(role)
  return (role.icon_atlas or "") ~= "" and not S.refused[role.icon_atlas]
end

-- The width of the badge for `role` with its name `name`: what it holds, measured: badge_pad, the icon and its gap
-- when it has one, the name's measured width, badge_pad again (never fitted: the name is never cut; owner 2026-12-13).
local function BadgeWidth(role, name)
  local icon = BadgeHasIcon(role) and config.badge_icon_size + config.badge_icon_gap or 0
  return 2 * config.badge_pad + icon + Width(ScreenLine(SCREEN_LINE.badge), name) * config.badge_text_scale
end

-- The badge of the card: `role` (a VRFW.Menu.CreditRole served by credits.lua) named `name`, with its left
-- edge at x and its middle at y: a rounded box in the role's gradient (its left side and middle in `start`, its right
-- side in `finish`, the plain fade in `finish` over its middle), the role icon and the role's name (BadgeInk); nil
-- `role` hides it.
local function DrawBadge(role, name, x, y)
  local N, h = S.N, config.badge_h
  local first, box = QUAD_FIRST.badge, VRFW.screen_art.ROUND_BOX_QUADS
  local fade, icon = QUAD_FIRST.fade, QUAD_FIRST.icon
  local line = ScreenLine(SCREEN_LINE.badge)
  if role == nil then
    HideQuads(first, box)
    Kit.hide_off_screen(N.quad, fade)
    Kit.hide_off_screen(N.quad, icon)
    Kit.hide_off_screen(N.text, line)
    return
  end
  local w, r = BadgeWidth(role, name), config.corner_radius
  local right_side = x + w - r
  RoundBox(first, x, y - h / 2, w, h, r, role.start, config.priority_card,
    function(q) return q.cx >= right_side and role.finish or role.start end)
  Flat(fade, "fade", x + w / 2, y, math.max(0, w - 2 * r), h, role.finish, config.priority_badge)
  local text_x = x + config.badge_pad
  if BadgeHasIcon(role) and Picture(N.quad, icon, role.icon_atlas, role.icon_sprite,
      text_x + config.badge_icon_size / 2, y, config.badge_icon_size, config.priority_pfp, false) then
    Kit.colour(N.quad, icon, WHITE)
    text_x = text_x + config.badge_icon_size + config.badge_icon_gap
  else
    Kit.hide_off_screen(N.quad, icon)
  end
  Line(line, name, text_x, y, config.badge_text_scale, true, BadgeInk(role))
end

-- The model the screen wants for `card`: from the waist up inside model_box (his height from the waist part
-- model_waist_part of a player of the model card's [camera] player_height: the box holds his upper part, his feet
-- under its bottom by as much again), in his outfit (nil = his own kit), crossing his arms (model_clips); nil when the
-- card has no player.
local function ModelWant(card)
  if (tonumber(card.card) or 0) == 0 then
    return nil
  end
  local box = config.model_box
  local tall = 1 / (1 - config.model_waist_part)
  return {card = card.card, team = 0, uniform = card.uniform, clips = config.model_clips, centre = config.model_centre,
    height = tall, feet = tall, box = {x = box[1], y = box[2], w = box[3], h = box[4]}}
end

-- The card of the person under the cursor, over the player at his hip (its middle at card_hip_y): a see-through rounded
-- box in card_colour (card_alpha) holding the picture, right of it the name and, under the name, the badge of the shown
-- tab's role (the card's `role`; none without one), and the description under them when there is one (the box grows
-- by its line). Then its player (the model card changes only when the wanted model does: VRFW.model_card compares the
-- want).
local function DrawCard()
  local card = Cards()[S.sel]
  local pad, size = config.card_pad, config.card_pfp_size
  local description = KeyText(card.description)
  local h = 2 * pad + size + (description ~= "" and config.card_description_gap + config.card_description_h or 0)
  local left, top = config.card_left, config.card_hip_y - h / 2
  RoundBox(QUAD_FIRST.card, left, top, config.card_w, h, config.corner_radius, Tint(config.card_colour), config.priority_panel, nil,
    config.card_alpha)
  Pfp(card, CELLS, left + pad + size / 2, top + pad + size / 2, size)
  local text_x = left + pad + size + config.card_text_gap
  local name_y = top + pad + config.card_name_dy
  local idx = ScreenLine(SCREEN_LINE.name)
  local name, scale = Fit(idx, card.name, config.card_name_scale, left + config.card_w - pad - text_x)
  Line(idx, name, text_x, name_y, scale, true)
  local role = type(card.role) == "table" and card.role or nil
  DrawBadge(role, role ~= nil and KeyText(role.text) or "", text_x, name_y + config.card_role_dy)
  CentredLine(ScreenLine(SCREEN_LINE.description), description, left + config.card_w / 2,
    top + pad + size + config.card_description_gap + config.card_description_h / 2, config.card_description_scale,
    config.card_w - 2 * pad, false)
  local want = ModelWant(card)
  local key = want and string.format("%s:%s", tostring(want.card), tostring(want.uniform)) or ""
  if key ~= S.model_key then
    S.model_key = key
    S.model.set_want(want)
    S.model_busy = true
  end
end

-- The header's title: «Credits · <tab>  n / N», the card under the cursor counted in the shown tab.
local function Header()
  local section = S.sections[S.tab]
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, S.N.header, S.N.sub_title,
    Text(TEXT.header, KeyText(section.text), S.sel, #section.cards))
end

local function DrawNow()
  Kit.begin()
  local zones = {}
  DrawTabs(zones)
  DrawGrid(zones)
  DrawPages()
  DrawCard()
  S.zones = zones
  Header()
end

-- Draws the screen; a draw that fails is logged and closes the screen on the next frame, so a fault never leaves it
-- up without input.
local function Draw()
  local ok, why = pcall(DrawNow)
  if not ok then
    Log("draw failed: closing:", tostring(why))
    S.ready, S.lost = false, true
  end
end

-- Draws again once the textures a drawing waited for are in (the screen kit's redraw), while the screen is up.
local function DrawWhenOpen()
  if S.ready and not S.lost and not S.closing then
    Draw()
  end
end

-- The footer: the game's button guide with «Move» (the four directions) and «L1/R1 Category»; Back is the game's return
-- arrow guide. The guide lays a label after the width it measures for the entry's glyph text, and with four keys that
-- width falls short (owner 2026-12-11: «W S A D Mover», A and D over «Mover»; two keys measure right: «Z C
-- Categoría»), so an entry with more keys is several guide entries of two keys (GUIDE.glyphs): the leading ones with a
-- blank label, the last with the label; guide_offset before each label's first entry.
local function ButtonGuide()
  local N, crc = S.N, VRFW.crc32
  local texts, glyphs, gaps, keys = {}, {}, {}, {}
  for _, entry in ipairs(GUIDE) do
    for c, glyph in ipairs(entry.glyphs) do
      texts[#texts + 1] = crc(c == #entry.glyphs and TEXT[entry.text] or TEXT.blank)
      glyphs[#glyphs + 1] = crc(glyph)
      gaps[#gaps + 1] = c == 1 and config.guide_offset or 0
      keys[#keys + 1] = N.keys[entry.key]
    end
  end
  Menu(VRFW.commands.GUIDE_TEXTS, N.menu, N.button_guide, texts, glyphs, gaps, {}, {})
  Menu(VRFW.commands.GUIDE_KEYS, N.menu, N.button_guide, keys)
end

-- The game's header: its look, no main or sub icon, the screen's title in the sub title line (retail UpdateHeader).
local function SetupHeader()
  VRFW.top_header.setup(S.N.header, config.header_mode_icon, VRFW.crc32(TEXT.title))
  Header()
end

-- Puts the cursor on card i of the shown tab (the grid shows its page).
local function Select(i)
  if Cards()[i] == nil or i == S.sel then
    return
  end
  S.sel = i
  Sound(config.sound_move)
  Draw()
end

-- Shows tab t (wrapping around), its first card under the cursor.
local function ShowTab(t)
  local count = math.min(#S.sections, TABS)
  t = (t - 1) % count + 1
  if t == S.tab then
    return
  end
  S.tab, S.sel = t, 1
  Sound(config.sound_tab)
  Draw()
end

-- Moves the cursor `step` rows of the grid down (up when negative): to the cell under (over) it, or to the tab's last
-- card when the row below is shorter; nothing past the first or last row.
local function MoveRow(step)
  local target = S.sel + step * config.grid_cols
  local last = #Cards()
  if target < 1 then
    return
  end
  if target > last then
    if math.ceil(S.sel / config.grid_cols) >= math.ceil(last / config.grid_cols) then
      return
    end
    target = last
  end
  Select(target)
end

-- Hides the parent menu's header and button guide (cover_layers) that show, once, when the screen comes up: the
-- screen's own title and guide take their place (VRFW.menu_bars). The parent is the game's top menu of the screens
-- (retail MENU_DEF.GetParentMenuID).
local function CoverParent()
  if S.covered ~= nil then
    return
  end
  if type(MENU_DEF) ~= "table" or type(MENU_DEF.GetParentMenuID) ~= "function" then
    Log("cover: no MENU_DEF.GetParentMenuID in this menu VM: the parent's header and guide stay")
    return
  end
  local count
  S.covered, count = VRFW.menu_bars.hide(COVER_OWNER, {MENU_DEF.GetParentMenuID()}, S.N.cover)
  Log("cover: hid", count, "layer(s) of the parent menu")
end

-- Asks the menus below to hide their layers and scene actors (on) or to show them back (off), once each way.
local function CoverBelow(on)
  if S.cover_sent == on or config == nil then
    return
  end
  S.cover_sent = on
  Log("cover below", on and "on" or "off", ":", VRFW.menu_event.emit(config.cover_event, on), "menu(s) heard it")
end

-- Undoes every cover, once: the parent's bars and the menus below (any way the screen closes).
local function Uncover()
  if S.covered ~= nil then
    VRFW.menu_bars.show(COVER_OWNER, S.covered)
    S.covered = nil
  end
  CoverBelow(false)
end

-- The background: over every layer of the menus below (the model card hides it and shows the backdrop while a player
-- shows).
local function SetupBackground(layer, idx)
  Priority(layer, idx, config.priority_background)
end

local function CloseNow()
  S.closing = false
  Uncover()
  VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, S.N.menu)
  Log("closed")
end

-- A screen opened with nothing to show closes itself at once (its name from the same [config.credits_menu] row).
local function CloseLost()
  S.lost = false
  Uncover()
  local name = VRFW.host.command(VRFW.commands.VRFW_CONFIG_GET, "VRFW", "credits_menu.menu")
  if type(name) == "string" then
    VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, VRFW.crc32(name))
  end
end

-- A row of the anchor or text layer: no text, no row look.
-- The game's own hover focus is off on these list items: the screen's pointer boxes decide what the mouse is over
-- (docs/framework/pointer.md).
local function BlankListItem(layer, idx)
  local N = S.N
  Menu(VRFW.commands.SET_ON_CHANGE_FOCUS_MOUSE, layer, idx or 0, false)
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, N.text_on, "", idx)
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, N.text_off, "", idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, N.text_on, false, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, N.text_off, false, idx)
  for _, mesh in ipairs(N.row_meshes) do
    Menu(VRFW.commands.SET_MESH_VISIBLE, layer, mesh, false, idx)
  end
  Menu(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, layer, idx, VRFW.screen_kit.CURSOR_LOCATOR, false)
  Kit.hide_off_screen(layer, idx)
end

-- The pool layers' instances are opened once the header layer opens (the screen's first layer of its group).
local function OpenPools()
  local N = S.N
  for i = 0, POOL.quad - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.quad, i)
  end
  for i = 0, POOL.pfp - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.pfp, i)
  end
  for i = 0, POOL.text - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.text, i)
  end
end

-- The game's finalize of this menu, wrapped once (from OnInit: VRFW's host is built then): every cover is undone however
-- the screen closes (Back, a shortcut, a menu change), so the menus below always get their layers and scene actors back.
local function WrapFinalize()
  if S.finalize_wrapped then
    return
  end
  S.finalize_wrapped = true
  local game_finalize = FinalizeMenu
  --- Retail override: undoes the screen's covers, then finalizes.
  function FinalizeMenu(...)
    Uncover()
    if type(game_finalize) == "function" then
      return game_finalize(...)
    end
  end
  VRFW.host.record_wrapper(FinalizeMenu, game_finalize)
end

function OnInit()
  Log = VRFW.logger.new("credits_menu")
  S.ready, S.closing, S.close_frames, config = false, false, 0, nil
  S.covered, S.cover_sent, S.news, S.refused, S.model_busy, S.model_key = nil, false, nil, {}, false, nil
  S.widths = {}
  WrapFinalize()
  if Kit ~= nil then
    Kit.reset()
  end
  Kit = VRFW.screen_kit.new({log = Log, fallback = FALLBACK, redraw = DrawWhenOpen})
  Ptr = Kit.pointer()
  if not Load() then
    S.N, S.lost, S.zones = nil, true, {}
    return
  end
  -- the menus below stay under the screen's background while it fades in: hidden from the start they left a bare grey
  -- band through it (install 224)
  S.model = VRFW.model_card.new({layer = S.N.model, backdrop = S.N.backdrop, hide = {S.N.background},
    on_cover = CoverBelow, log = function(...) Log(...) end})
  -- the model card opens its layer at its first step
  S.model_busy = true
  local cards = 0
  for _, section in ipairs(S.sections) do
    cards = cards + #section.cards
  end
  Log("open", cards, "card(s) in", #S.sections, "tab(s)")
end

function OnSetupLayer(layer, idx)
  local N = S.N
  if N == nil then
    return
  end
  Kit.forget()
  if layer == N.background then
    SetupBackground(layer, idx)
  elseif layer == N.header then
    Priority(layer, idx, config.priority_chrome)
    SetupHeader()
    OpenPools()
  elseif layer == N.anchor or layer == N.text then
    BlankListItem(layer, idx)
  elseif layer == N.pfp or layer == N.quad then
    Kit.hide_off_screen(layer, idx)
  elseif layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  elseif layer == N.button_guide then
    Priority(layer, idx, config.priority_chrome)
    ButtonGuide()
  elseif layer == N.button or layer == N.back_arrow then
    Priority(layer, idx, config.priority_chrome)
  end
end

function OnOpenLayer(layer, idx)
  local N = S.N
  if N == nil then
    return
  end
  Kit.forget()
  if layer == N.anchor or layer == N.text then
    Menu(VRFW.commands.SET_ON_CHANGE_FOCUS_MOUSE, layer, idx or 0, false)
  end
  if layer == N.anchor and idx == 0 then
    Kit.open_list_anchor(layer, N.cursor, VRFW.screen_kit.CURSOR_LOCATOR)
    CoverParent()
    ButtonGuide()
    Draw()
    Ptr.reset()                   -- the press that opened the screen is no click on a card
    S.ready = true
  elseif layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  end
end

-- One frame of the pointer: hovering or clicking a cell selects it, a click on a tab shows it, a click on the L1 / R1
-- glyph shows the tab before / after, the wheel moves a row of the grid.
local function PollPointer()
  local ev = Kit.poll_pointer(S.zones)
  if type(ev.hover) == "number" and ev.hover > 0 then
    Select(ev.hover)
  end
  if ev.click == "previous" then
    ShowTab(S.tab - 1)
  elseif ev.click == "next" then
    ShowTab(S.tab + 1)
  elseif type(ev.click) == "number" then
    if ev.click < 0 then
      ShowTab(-ev.click)
    else
      Select(ev.click)
    end
  end
  if ev.wheel == 1 then
    MoveRow(1)
  elseif ev.wheel == -1 then
    MoveRow(-1)
  end
end

-- Accept and the game's click: a card has no action.
function OnDecideFocus()
  return 1
end

function OnEnter()
  return 1
end

function OnFunction(a1, a2)
  local N = S.N
  if N == nil or not S.ready then
    return 1
  end
  local mine = {[N.up] = true, [N.down] = true, [N.left] = true, [N.right] = true, [N.tab_previous] = true,
    [N.tab_next] = true}
  local id = mine[a1] and a1 or a2
  Ptr.key_step()
  if id == N.up then
    MoveRow(-1)
  elseif id == N.down then
    MoveRow(1)
  elseif id == N.left then
    Select(S.sel - 1)
  elseif id == N.right then
    Select(S.sel + 1)
  elseif id == N.tab_previous then
    ShowTab(S.tab - 1)
  elseif id == N.tab_next then
    ShowTab(S.tab + 1)
  end
  return 1
end

function OnBack()
  if S.ready then
    Sound(config.sound_back)
    S.ready, S.closing, S.close_frames = false, true, 0
    S.model.hide()
    S.model_busy = true
  end
  return 1
end

-- One step of the model card while it builds or frees a model; it rests once the wanted model stands or none is held.
local function StepModel()
  S.model.step()
  local M = S.model
  if (M.want ~= nil and M.ready()) or (M.want == nil and M.released()) then
    S.model_busy = false
  end
end

-- frame-calls: own screen: the model card steps only while a model builds or is freed (model_busy), the pointer is read
-- only in a frame with input news (VRFW.input_news); the drawing follows events (open, a move, a tab, a texture in).
function Step()
  if S.lost then
    CloseLost()
    return
  end
  if S.model_busy then
    StepModel()
  end
  if S.closing then
    S.close_frames = S.close_frames + 1
    if S.model.released() or S.close_frames >= config.close_frames then
      if not S.model.released() then
        Log("close: the model was not freed after", S.close_frames, "frames: closing anyway")
      end
      CloseNow()
    end
  elseif S.ready then
    local news = VRFW.input_news.version()
    if news ~= S.news then
      S.news = news
      PollPointer()
    end
  end
end
