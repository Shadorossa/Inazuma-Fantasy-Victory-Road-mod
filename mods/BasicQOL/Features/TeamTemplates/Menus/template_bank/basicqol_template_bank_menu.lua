-- basicqol_template_bank_menu: the team template bank (its [[VRFW.MenuScreen]] in menu.toml beside this file;
-- docs/mods/basicqol.md B4), a large window over the team dock. Left: pages of template cells (VRFW.emblem_grid: the
-- crest with its number left of it and its name under it, on two lines when long; the active template ticked with its
-- label in the active colour, an empty one bare). The pages are those the saved templates need, the last one with a
-- free cell to save into. Right: the preview of the focused template (its crest with «formation · level · players»
-- beside it and the team dock's own lineup at the panel's
-- scale: the pitch in perspective with the starters' dock cards, VRFW.lineup), drawn again on every focus move. The look is the game's: a dark slate window with a gold edge, a title bar with the page and a
-- gold rule, the player bank's list base under the list and the preview, the active cell on a gold plate, the gold ring
-- on the focused cell (the cursor: it moves with the selection, the active mark stays). Arrows / stick move
-- over the grid, Q / E (L2 / R2) and L1 / R1 turn the page («Página N / M»), Accept loads the focused template on the
-- team dock, Back leaves. X (CMD_FUNC4) copies the focused template and Y (CMD_FUNC3) pastes the copy into the focused
-- cell as a new team (its own stable id, the members' team loadouts with it); Select (CMD_FUNC2) opens the «File» window:
-- export the focused template to a team file (.vrtm) or import one into it (BasicQOL.team_file_flow). Alt (CMD_FUNC1)
-- deletes the focused template's team after a yes / no window (never the team in use); R3 (CMD_FUNC6) picks the focused
-- team up to move it: the cursor goes to any cell of any page, Accept puts it there (an empty cell) or swaps the two
-- teams, Back leaves it where it was. The footer draws over the window's veil while it is open. Opened to pick only
-- (the free match's team list), it has Accept and the pages alone: X, Y, Select, Alt and R3 do nothing. The opener
-- (BasicQOL.template_bank.open) leaves the shown and the active template and the pick-only mark in menu parameters
-- and reads the pick (and whether a template changed) back from others; layout, sounds and parameter names:
-- BasicQOL's options.toml [config.template_bank]; pictures: the screen art roles of screen `template_bank`.
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")
INCLUDE("LUA_SOCCER_COMMON")
INCLUDE("LUA_SOCCER_FORMATION_MENU_INC")   -- the team dock's lineup drawing (VRFW.lineup)

-- The mod whose [config] holds the layout and the table that does.
local MOD, CONFIG = "BasicQOL", "template_bank."

-- The layout numbers the screen draws with: a layout that lacks one is not shown (a draw would stop half way).
local LAYOUT_NUMBERS = {"screen_w", "screen_h", "dim", "window_x", "window_y", "window_w", "window_h", "edge", "bar_h",
  "rule", "title_x", "title_y", "page_x", "page_y", "list_x", "list_y", "list_w", "list_h", "grid_cols", "grid_rows",
  "grid_x", "grid_y", "grid_dx", "grid_dy", "tile_scale", "name_h", "active_w", "active_h", "active_dy", "active_alpha",
  "panel_x", "panel_y", "panel_w", "panel_h", "header_margin", "header_gap", "crest_scale",
  "pitch_x", "pitch_y", "pitch_scale", "card_scale", "page_glyph_spaces", "number_gap", "number_dy", "number_scale", "active_colour", "empty_colour",
  "priority_dim", "priority_guide", "moving_alpha",
  "priority_edge", "priority_window", "priority_bar", "priority_panel", "priority_active", "priority_pitch",
  "priority_tile", "priority_text", "plate_pool", "text_pool",
  "text_scale", "text_node_x", "guide_offset", "open_wait"}
local LAYOUT_TEXTS = {"menu", "art", "page_glyph_prev", "page_glyph_next", "shown_param", "active_param", "result_param",
  "changed_param", "pick_only_param", "sound_pick",
  "sound_back", "sound_page", "sound_refused"}

-- The text rows the screen reads (Features/TeamTemplates/team_templates_texts.toml).
local T = {
  TITLE = "basicqol_template_bank_title", PAGE = "basicqol_template_bank_page",
  EMPTY = "basicqol_template_bank_empty", UNNAMED = "basicqol_template_bank_unnamed",
  FORMATION = "basicqol_template_bank_formation",
  KEY_LOAD = "basicqol_template_bank_key_load", KEY_PICK = "basicqol_template_bank_key_pick", KEY_PAGE = "basicqol_template_bank_key_page",
  KEY_COPY = "basicqol_template_bank_key_copy", KEY_PASTE = "basicqol_template_bank_key_paste",
  KEY_FILE = "basicqol_template_bank_key_file", PASTE_OVERWRITE = "basicqol_template_bank_paste_overwrite",
  PASTE_FAIL = "basicqol_template_bank_paste_fail", PASTE_REPEATED = "basicqol_template_bank_paste_repeated",
  IMPORT_PICK = "basicqol_template_bank_import_pick", FILE_QUESTION = "basicqol_template_bank_file_question",
  KEY_DELETE = "basicqol_template_bank_key_delete", KEY_MOVE = "basicqol_template_bank_key_move",
  KEY_MOVE_HERE = "basicqol_template_bank_key_move_here", KEY_CANCEL = "basicqol_template_bank_key_cancel",
  GLYPH_MOVE = "basicqol_template_bank_glyph_move", DELETE_QUESTION = "basicqol_template_bank_delete_question",
  DELETE_IN_USE = "basicqol_template_bank_delete_in_use", DELETE_FAIL = "basicqol_template_bank_delete_fail",
  MOVE_FAIL = "basicqol_template_bank_move_fail",
  EXPORT = "basicqol_team_file_export_row", IMPORT = "basicqol_team_file_import_row",
}

-- The «File» window's buttons as VRFW.question.ask answers them (0 the first, 1 the second).
local FILE_BUTTON = {EXPORT = 0, IMPORT = 1}

-- CMND_GET_SOCCER_FORMATION_INFO kind: the formation name's text id.
local FORMATION_NAME = 7

local S = {
  N = nil,                 -- the layer, node, command and sound hashes, made in OnInit
  L = nil,                 -- the layout ([config.template_bank])
  count = 0,               -- the templates of the save
  listed = 0,              -- the templates the grid lists: whole pages up to the last saved one and a free cell
  shown = 1, active = 0,   -- the template on the team dock and the active team's template (0 = none)
  pick_only = false,       -- opened to pick a template only: Accept and the pages, no copy, file, delete or move
  cards = {},              -- template -> its card (BasicQOL.template_cards), false when empty
  texts = {},
  grid = nil, crest = nil, -- the cells (VRFW.emblem_grid) and the preview's crest (a grid of one tile)
  focus = nil,             -- the template the preview shows
  copied = nil,            -- the template X copied, while the screen is open
  moving = nil,            -- the template R3 picked up to move, while its new place is picked
  changed = false,         -- a template was written (a paste, an import, a delete or a move): the dock draws its team again
  job = nil,               -- the running paste or «File» window (a coroutine: its windows wait), resumed each frame
  press = nil,             -- the X / Select / Alt / R3 key presses (VRFW.input_news, asked on input news only)
  owner = nil,             -- the menu whose button guide this screen writes (the game's GUIDE_OWNER parameter); nil = its own
  guide = nil,             -- the footer layers raised over the veil and the draw priority each one had: {layer, priority}
  used = {plate = 0, text = 0, plate_was = 0, text_was = 0},
  ready = false, closing = nil, lost = false,
  lineup_open = false,     -- the lineup's frame or cards have opened: the window's group opens them after the anchor
                           -- that draws first, and their open puts them back where the layout has them (owner
                           -- 2026-12-08: the first preview's cards sat right of and under the pitch), so the lineup
                           -- is drawn only once they are open, and again after every open of theirs (Repair)
  setup = {},              -- layer -> { [instance] = true } set up again since the last frame: their looks went back to
                           -- the layout's, so only they are drawn again (a window opening over the bank changes no cell)
}
local Kit, Log = nil, nil

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function Command(cmd, ...)
  return VRFW.host.command(cmd, ...)
end

local function Sound(id)
  Command(VRFW.commands.SND_PLAY_SE, id)
end

-- Text row `id` with {1}, {2}... filled from the arguments.
local function Text(id, ...)
  local s = S.texts[id]
  if s == nil then
    s = Command(VRFW.commands.TEXT_GET, VRFW.crc32(id))
    s = type(s) == "string" and s or id
    S.texts[id] = s
  end
  return VRFW.text_fold.fill_template(s, ...)
end

-- The layout of [config.template_bank] (an error names a missing value).
local function ReadLayout()
  local L = {}
  local function read(keys, kind)
    for _, key in ipairs(keys) do
      L[key] = VRFW.host.config(MOD, CONFIG .. key, kind)
    end
  end
  read(LAYOUT_NUMBERS, "number")
  read(LAYOUT_TEXTS, "string")
  return L
end

local function Names()
  local crc, L = VRFW.crc32, S.L
  local line = VRFW.screen_kit.TEXT_LINE   -- the save list item's text nodes and row meshes
  local mesh = {}
  for i, name in ipairs(line.ROW_MESHES) do
    mesh[i] = crc(name)
  end
  return {
    menu = crc(L.menu), shown = crc(L.shown_param), active = crc(L.active_param), result = crc(L.result_param),
    changed = crc(L.changed_param), pick_only = crc(L.pick_only_param), copy_key = crc("CMD_FUNC4"), paste_key = crc("CMD_FUNC3"), file_key = crc("CMD_FUNC2"),
    delete_key = crc("CMD_FUNC1"), move_key = crc("CMD_FUNC6"), back_key = crc("CMD_BACK"),
    anchor = crc("save01_02_list_item"), header = crc("mainmenu90_01_header"),
    guide_line = crc("mainmenu90_05_content_guide_line01"), cursor = crc("cmn05_01_cursor"),
    button_guide = crc("mainmenu01_06_base_button_guide"), background = crc("mainmenu90_00_background"),
    button = crc("mainmenu01_07_button_guide"), back_arrow = crc("mainmenu01_10_return_arrow_button_guide"),
    plate = crc("basicqol_template_bank_plate"), tile = crc("basicqol_template_bank_tile"),
    label = crc("basicqol_template_bank_label"), crest = crc("basicqol_template_bank_crest"),
    text = crc("basicqol_template_bank_text"), text_on = crc(line.TEXT_ON), text_off = crc(line.TEXT_OFF),
    row_meshes = mesh, enter = crc("CMD_ENTER"), page_key = crc("CMD_FUNCL1"),
    sound_pick = crc(L.sound_pick), sound_back = crc(L.sound_back), sound_page = crc(L.sound_page),
    sound_refused = crc(L.sound_refused),
  }
end

-- The card of `template` (read once per opening); false when it is empty.
local function CardOf(template)
  local card = S.cards[template]
  if card == nil then
    card = BasicQOL.template_cards.read(template) or false
    if card ~= false and #card.members == 0 then
      card = false
    end
    S.cards[template] = card
  end
  return card
end

-- Team field `field` (a BasicQOL.template_cards.FIELD name) of a card, its dock's or its stored one; `missing` when unread.
local function Field(card, missing, field, extra)
  local cards = BasicQOL.template_cards
  return cards.field(card, missing, cards.FIELD[field], extra)
end

-- The name a template shows: its team name, «Plantilla N» when it has none.
local function NameOf(template, card)
  local name = Field(card, "", "NAME")
  if type(name) ~= "string" or name == "" then
    return Text(T.UNNAMED, template)
  end
  return name
end

-- The cell of template `template` for the emblem grid: its name alone under the crest (two lines at most, fitted to the
-- cell, name_h), its number left of the crest (the grid's side text, [config.template_bank] number_*; owner 2026-12-06:
-- «N · Name» under the crest before); an
-- empty template is the bare tile (no crest, not greyed: the grey-out tint drew a grey square in the hexagon, owner).
local function CellOf(template)
  local card = CardOf(template)
  local number = string.format("%d", template)
  if card == false then
    return {name = Text(T.EMPTY), side = number, count = "", emblem = 0, generic = false, empty = true}
  end
  return {name = NameOf(template, card), side = number, count = "", emblem = Field(card, 0, "EMBLEM", 0),
    full = template == S.active}
end

-- Every listed template as a cell, each one read the first time the grid draws it.
local function Cells()
  return setmetatable({}, {
    __index = function(cells, index)
      if type(index) ~= "number" or index < 1 or index > S.listed then
        return nil
      end
      local cell = CellOf(index)
      rawset(cells, index, cell)
      return cell
    end,
    __len = function() return S.listed end,
  })
end

-- How many templates the grid lists: the whole pages of `per` cells up to the last saved template (or the shown or
-- active one), so the last page always has a free cell; never more than the save's `count`.
local function ListedCount(count, per)
  local last = math.max(S.shown, S.active)
  local numbers = Command(BasicQOL.template_numbers.LIST)
  for number in tostring(numbers or ""):gmatch("%d+") do
    last = math.max(last, tonumber(number))
  end
  return math.min(count, (math.floor(last / per) + 1) * per)
end

-- Draws the next plate of the pool: picture role `role` centred on (x, y), w x h, at draw priority `priority`.
local function Plate(role, x, y, w, h, priority, alpha)
  local N, L = S.N, S.L
  local idx = S.used.plate
  if idx >= L.plate_pool then
    return
  end
  S.used.plate = idx + 1
  Kit.art_quad(N.plate, idx, role, x, y, w, h)
  Kit.set(N.plate, idx, "prio", VRFW.screen_kit.C.SET_PRIO, N.plate, idx, priority, true)
  Kit.set(N.plate, idx, "a", VRFW.screen_kit.C.ALPHA, N.plate, idx, 0, alpha or 1)
end

-- Draws the next text line of the pool, its left edge at x and its middle at y.
local function Line(text, x, y)
  local N, L = S.N, S.L
  local idx = S.used.text
  if idx >= L.text_pool then
    return
  end
  S.used.text = idx + 1
  Kit.show(N.text, idx)
  Kit.scale(N.text, idx, L.text_scale, L.text_scale)
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, N.text, N.text_on, text, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, N.text, N.text_on, true, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, N.text, N.text_off, false, idx)
  Kit.set(N.text, idx, "prio", VRFW.screen_kit.C.SET_PRIO, N.text, idx, L.priority_text, true)
  Kit.place(N.text, idx, x - L.text_node_x * L.text_scale, y)
end

-- Hides the pool instances the last drawing used and this one did not.
local function HideRest()
  local N, U = S.N, S.used
  for i = U.plate, U.plate_was - 1 do
    Kit.hide_off_screen(N.plate, i)
  end
  for i = U.text, U.text_was - 1 do
    Kit.hide_off_screen(N.text, i)
  end
  U.plate_was, U.text_was = U.plate, U.text
end

-- The starters of a template: every member in a starter place, his level and whether he is the captain.
local function Starters(card)
  local starters, slots = {}, VRFW.team_slots()
  for _, member in ipairs(card.members) do
    if member.position < slots.STARTER_COUNT and member.handle ~= 0 then
      local level = VRFW.host.real_command(VRFW.commands.CHARA_STATUS, member.handle, 0)
      starters[#starters + 1] = {handle = member.handle, position = member.position,
        level = type(level) == "number" and level or 1, captain = member.handle == card.captain}
    end
  end
  return starters
end

-- The preview's header: its crest's centre (screen px, y down) and half size, header_margin px in from the panel's top
-- left corner both ways (owner 2026-12-06: the header sat on the panel's top edge), and the left edge of its
-- «formation · level · players» line, header_gap px right of the crest.
local function Header()
  local L = S.L
  local half = VRFW.emblem_grid.TILE_HALF * L.crest_scale
  local x = L.panel_x - L.panel_w / 2 + L.header_margin + half
  local y = L.panel_y - L.panel_h / 2 + L.header_margin + half
  return x, y, half, x + half + L.header_gap
end

-- The team dock's lineup of a template at the panel's scale: the pitch in perspective with its starters' dock cards,
-- larger than the pitch's scale by card_scale (VRFW.lineup; BasicQOL's card spread keeps them apart at that size). The
-- pitch is fixed at pitch_scale round (pitch_x, pitch_y), never fitted to the starters: a template of 11, 8 or 1
-- starters (or an empty one) shows the same pitch at the same size and place, a missing starter's slot left empty.
local function DrawLineup(card)
  local L = S.L
  local o = {formation = 0, uniform = 0, starters = {}, x = L.pitch_x, y = -L.pitch_y, scale = L.pitch_scale,
    card_scale = L.card_scale, priority = L.priority_pitch}
  if card ~= false then
    o.formation, o.uniform, o.starters = Field(card, 0, "FORMATION"), Field(card, 0, "UNIFORM"), Starters(card)
  end
  if not VRFW.lineup.show(o) then
    Log("lineup: the screen lacks the dock's lineup layers or the formation INCLUDE")
  end
end

-- The formation's name; "" when the game has none for it.
local function FormationName(card)
  local formation = Field(card, 0, "FORMATION")
  local ok, text_id = Command(VRFW.commands.GET_SOCCER_FORMATION_INFO, FORMATION_NAME, formation)
  if ok ~= true or text_id == nil then
    return ""
  end
  local name = Command(VRFW.commands.TEXT_OF_ID, text_id)
  return type(name) == "string" and name or ""
end

-- How many players a template has (the managers and the coach left out, as the team level counts them).
local function Players(card)
  local slots, n = VRFW.team_slots(), 0
  for _, member in ipairs(card.members) do
    if member.position < slots.FIRST_MANAGER_SLOT or member.position > slots.COACH_SLOT then
      n = n + 1
    end
  end
  return n
end

-- The preview of the focused template: its crest with «formation · level · players» beside it, centred on the crest
-- (owner 2026-12-06: the «N · Name» line above it is gone, the grid's cell shows both), and the pitch with its starters;
-- an empty template shows its bare crest with «Vacía» in the info line's place (owner 2026-12-06) and the pitch alone.
local function DrawPreview()
  local L, template = S.L, S.focus
  local cell, card = S.grid.items[template], CardOf(template)
  Plate("panel", L.panel_x, L.panel_y, L.panel_w, L.panel_h, L.priority_panel)
  S.crest:set(1, {emblem = cell.emblem, generic = cell.generic, dim = cell.dim})
  VRFW.emblem_grid.highlight_tile(S.N.crest, 0, false)
  if S.lineup_open then
    DrawLineup(card)
  end
  local _, crest_y, _, text_x = Header()
  if card == false then
    Line(Text(T.EMPTY), text_x, crest_y)
    return
  end
  Line(Text(T.FORMATION, FormationName(card), Field(card, 0, "LEVEL"), Players(card)), text_x, crest_y)
end

-- The page cell of template `template`, or nil when it is not on the page shown.
local function CellOnPage(template)
  local grid = S.grid
  local k = template - 1 - grid:page() * grid.per
  if template < 1 or k < 0 or k >= grid.per or template > S.listed then
    return nil
  end
  return k
end

-- The active template's cell, when it is on the page shown: a see-through gold plate behind its crest and name (the
-- tile's own tick marks it too).
local function DrawActive()
  local L, k = S.L, CellOnPage(S.active)
  if k == nil then
    return
  end
  local x, y = S.grid:cell(k)   -- layer space, y up
  Plate("active", x, -y + L.active_dy, L.active_w, L.active_h, L.priority_active, L.active_alpha)
end

-- The cursor: the gold ring round the focused cell, so the selection is always where the ring is (owner 2026-12-06:
-- the ring sat on the active template and read as the cursor while the preview showed another one).
local function DrawFocusRing()
  local L, k = S.L, CellOnPage(S.focus)
  if k == nil then
    return
  end
  local x, y = S.grid:cell(k)
  Plate("active_ring", x, -y + L.active_dy, L.active_w, L.active_h, L.priority_active + 1)
end

-- The template being moved, when it is on the page shown: a brighter gold plate behind its crest and name.
local function DrawMoving()
  local L, k = S.L, S.moving ~= nil and CellOnPage(S.moving) or nil
  if k == nil then
    return
  end
  local x, y = S.grid:cell(k)
  Plate("active", x, -y + L.active_dy, L.active_w, L.active_h, L.priority_active, L.moving_alpha)
end

-- The labels of page cell `k`: the active template's in the active colour, an empty template's dim, the others their
-- own colour.
local function ColourCell(k)
  local N, L, grid = S.N, S.L, S.grid
  local cell = grid.items[grid:page() * grid.per + k + 1]
  local colour = nil
  if cell ~= nil and cell.full then
    colour = L.active_colour
  elseif cell ~= nil and cell.empty then
    colour = L.empty_colour
  end
  local first, last = grid:labels(k)
  for j = first, last do
    Kit.set(N.label, j, "colour", VRFW.commands.TEXT_COLOUR, N.label, j, VRFW.emblem_grid.LABEL_TEXT, colour ~= nil,
      colour ~= nil and VRFW.text_colour(colour) or 0)
  end
end

-- The labels of every cell of the page.
local function ColourLabels()
  for k = 0, S.grid.per - 1 do
    ColourCell(k)
  end
end

-- The window in the game's look: the veil over the dock, the gold edge, the dark slate window, its title bar with the
-- title, the page «N / M» and a gold rule under it, and the template list's panel.
local function DrawWindow()
  local L = S.L
  local top = L.window_y - L.window_h / 2
  Plate("shade", L.screen_w / 2, L.screen_h / 2, L.screen_w, L.screen_h, L.priority_dim, L.dim)
  Plate("edge", L.window_x, L.window_y, L.window_w + 2 * L.edge, L.window_h + 2 * L.edge, L.priority_edge)
  Plate("window", L.window_x, L.window_y, L.window_w, L.window_h, L.priority_window)
  Plate("bar", L.window_x, top + L.bar_h / 2, L.window_w, L.bar_h, L.priority_bar)
  Plate("edge", L.window_x, top + L.bar_h + L.rule / 2, L.window_w, L.rule, L.priority_bar)
  Plate("panel", L.list_x, L.list_y, L.list_w, L.list_h, L.priority_panel)
  Line(Text(T.TITLE), L.title_x, L.title_y)
  local page, pages = S.grid:page()
  -- «<L1> Página N / M <R1>»: the game's input markup draws the page keys' glyphs for the device in use, as the footer
  local gap = string.rep(" ", L.page_glyph_spaces)
  Line("<" .. L.page_glyph_prev .. ">" .. gap .. Text(T.PAGE, page + 1, pages) .. gap .. "<" .. L.page_glyph_next .. ">",
    L.page_x, L.page_y)
end

local function DrawNow()
  Kit.begin()
  S.used.plate, S.used.text = 0, 0
  S.focus = S.grid:selected_index()
  DrawWindow()
  DrawActive()
  DrawMoving()
  DrawFocusRing()
  DrawPreview()
  ColourLabels()
  HideRest()
  Menu(VRFW.commands.SET_LAYER_VISIBLE, S.N.cursor, 0, false)
  Menu(VRFW.commands.SET_LAYER_VISIBLE, S.N.guide_line, 0, false)
end

-- Draws the window; a draw that fails is logged and closes the screen on the next frame (Step), so a fault never leaves
-- it on screen without input.
local function Draw()
  local ok, why = pcall(DrawNow)
  if not ok then
    Log("draw failed: closing:", tostring(why))
    S.ready, S.lost = false, true
  end
end

-- The footer: the game's button guide with Load (Accept), Page (L1 / R1, Z / C), Copy (X), Paste (Y, while a template
-- is copied), File (Select), Delete (Alt) and Move (R3); while a team is being moved only «Move here» (Accept), Page
-- and Cancel (Back); opened to pick only, Choose (Accept) and Page. Written into the top menu's guide when the team dock handed it over (as «Banco» writes it: one
-- footer on screen), else into this screen's own; Back is the game's return arrow guide. Written again when the copy
-- or the move changes.
local function UpdateButtonGuide()
  local N, L, K = S.N, S.L, VRFW.menu_keys
  local menu = S.owner or N.menu
  local ids, glyphs, keys, offsets = {}, {}, {}, {}
  local function add(text, glyph, key)
    ids[#ids + 1], glyphs[#glyphs + 1], keys[#keys + 1], offsets[#offsets + 1] = VRFW.crc32(text), glyph, key,
      L.guide_offset
  end
  if S.pick_only then
    add(T.KEY_PICK, K.GLYPH_ENTER, N.enter)
    add(T.KEY_PAGE, K.GLYPH_FUNCL1, N.page_key)
  elseif S.moving ~= nil then
    add(T.KEY_MOVE_HERE, K.GLYPH_ENTER, N.enter)
    add(T.KEY_PAGE, K.GLYPH_FUNCL1, N.page_key)
    add(T.KEY_CANCEL, K.GLYPH_BACK, N.back_key)
  else
    add(T.KEY_LOAD, K.GLYPH_ENTER, N.enter)
    add(T.KEY_PAGE, K.GLYPH_FUNCL1, N.page_key)
    add(T.KEY_COPY, K.GLYPH_FUNC4, N.copy_key)
    if S.copied ~= nil then
      add(T.KEY_PASTE, K.GLYPH_FUNC3, N.paste_key)
    end
    add(T.KEY_FILE, K.GLYPH_FUNC2, N.file_key)
    add(T.KEY_DELETE, K.GLYPH_FUNC1, N.delete_key)
    add(T.KEY_MOVE, VRFW.crc32(T.GLYPH_MOVE), N.move_key)
  end
  Menu(VRFW.commands.GUIDE_TEXTS, menu, N.button_guide, ids, glyphs, offsets, {}, {})
  Menu(VRFW.commands.GUIDE_KEYS, menu, N.button_guide, keys)
end

-- The footer layers over the window's veil: the window's plates draw at priority_dim and up in the one draw order of
-- every open menu, so the top menu's button guide and return arrow (or this screen's own) are raised to priority_guide
-- while it is open, as the game's team build window raises the guide it opens over; GiveGuideBack restores them.
local function RaiseGuide()
  local N, L = S.N, S.L
  local menu = S.owner or N.menu
  S.guide = {}
  for _, layer in ipairs({N.button_guide, N.button, N.back_arrow}) do
    local priority = Menu(VRFW.commands.GET_DRAW_PRIORITY, layer, 0, menu)
    if type(priority) == "number" then
      S.guide[#S.guide + 1] = {layer = layer, priority = priority}
      Menu(VRFW.commands.SET_DRAW_PRIORITY, layer, 0, L.priority_guide, true, menu)
    else
      Log("footer: no draw priority of layer", layer, "in menu", menu, ": left under the veil")
    end
  end
end

-- Gives the footer layers RaiseGuide raised their own draw priority back.
local function GiveGuideBack()
  local menu = S.owner or S.N.menu
  for _, raised in ipairs(S.guide or {}) do
    Menu(VRFW.commands.SET_DRAW_PRIORITY, raised.layer, 0, raised.priority, true, menu)
  end
  S.guide = nil
end

-- The layers of this screen never drawn (the header, the background, the guide line), and those the top menu stands
-- in for while it owns the button guide (the button guides and the return arrow).
local function NeverShown(layer)
  local N = S.N
  if layer == N.header or layer == N.background or layer == N.guide_line then
    return true
  end
  return S.owner ~= nil and (layer == N.button_guide or layer == N.button or layer == N.back_arrow)
end

-- Shows the page `direction` pages away (the last page leads to the first), the focus on the same cell or on the
-- page's last template.
local function Turn(direction)
  local grid = S.grid
  local page, pages = grid:page()
  if pages < 2 then
    return
  end
  local place = grid.sel - page * grid.per
  local first = ((page + direction) % pages) * grid.per
  grid.sel = math.min(first + place, S.listed - 1)
  grid:draw()
  Sound(S.N.sound_page)
end

local function Leave(pick)
  S.ready, S.closing = false, pick
end

-- The grid lists template `n`'s page and a free cell after it (a team written into the last listed page's cell).
local function ListUpTo(n)
  local per = S.grid.per
  S.listed = math.min(S.count, math.max(S.listed, (math.floor(n / per) + 1) * per))
end

-- Draws the cells of the templates `...` (only those on the page shown draw) and the window again after a write (a
-- paste, an import, a delete or a move): their cards are read anew; the team dock draws its shown team again when the
-- screen closes.
local function Rewritten(...)
  S.changed = true
  for _, n in ipairs({...}) do
    S.cards[n] = nil
    ListUpTo(n)
  end
  for _, n in ipairs({...}) do
    S.grid:set(n, CellOf(n))
  end
  Draw()
end

-- Resumes the running job; once it ends the keys still held (the Accept that closed its last window) are no press.
local function ResumeJob()
  local ok, why = coroutine.resume(S.job)
  if not ok then
    Log("job failed:", tostring(why))
  end
  if not ok or coroutine.status(S.job) == "dead" then
    S.job = nil
    S.grid:keys_reset()
    S.press.reset()
  end
end

-- Runs `body(...)` as the screen's job: its windows wait inside it while the grid takes no input.
local function StartJob(body, ...)
  local args = table.pack(...)
  S.job = coroutine.create(function()
    body(table.unpack(args, 1, args.n))
  end)
  ResumeJob()
end

-- Keeps template `template` as the copy Y pastes (an empty one is refused); the footer gains «Paste».
local function Copy(template)
  if CardOf(template) == false then
    Sound(S.N.sound_refused)
    return
  end
  S.copied = template
  Sound(S.N.sound_pick)
  Log("copy", template)
  UpdateButtonGuide()
end

-- Pastes template `from` into template `to` (a job), asking first when `to` has a team: `to` gets `from`'s team as a new
-- team with its own stable id, and each member who plays in it gets the team loadout he carries in `from`.
local function PasteJob(from, to)
  local card = CardOf(to)
  if card ~= false and not VRFW.question.ask(Text(T.PASTE_OVERWRITE, to, NameOf(to, card), from)) then
    return
  end
  local records = BasicQOL.team_file_flow.records({template = from})
  local ok, key, emptied = Command(VRFW.crc32("CMND_BASICQOL_TEMPLATE_COPY"), from, to)
  if ok ~= true then
    Log("paste", from, "->", to, "refused:", tostring(key))
    VRFW.question.notice(Text(T.PASTE_FAIL))
    return
  end
  -- the records of the members who play in the pasted team, written in one store write
  local TL, kept, wanted = VRFW.team_loadout, 0, {}
  local pasted = BasicQOL.template_cards.read(to)
  if TL ~= nil and type(key) == "string" and pasted ~= nil then
    for _, member in ipairs(pasted.members) do
      wanted[member.handle] = records[member.handle]
    end
    kept = TL.keep_all(key, wanted)
  end
  Log("paste", from, "->", to, "as", tostring(key), "with", kept, "team loadout record(s)")
  Rewritten(to)
  if type(emptied) == "number" and emptied > 0 then
    VRFW.question.notice(Text(T.PASTE_REPEATED, emptied))
  end
end

-- Y: pastes the copy into the focused cell; nothing on the copied cell itself, a refusal sound with nothing copied.
local function Paste(to)
  if S.copied == nil then
    Sound(S.N.sound_refused)
  elseif S.copied ~= to then
    StartJob(PasteJob, S.copied, to)
  end
end

-- The team file the player picks for template `template` in the game's message window (newest first, «name · date»,
-- in pages of the window's rows); nil on Back or when the team area has none.
local function ChooseFile(template)
  local Flow = BasicQOL.team_file_flow
  local files, folder = Flow.files()
  if #files == 0 then
    VRFW.question.notice(Flow.text("import_none", folder))
    return nil
  end
  local rows = {}
  for k, file in ipairs(files) do
    rows[k] = {label = file.label}
  end
  local pick = VRFW.list_panel.show({frame = "message", title = Text(T.IMPORT_PICK, template), rows = rows, focus = 1,
    marked = 0, buttons = {T.IMPORT, VRFW.menu_keys.TEXT_BACK}})
  return pick ~= nil and files[pick].index or nil
end

-- Select: the «File» window of the focused template (a job), the game's own message window with the buttons «Export» /
-- «Import»: export it to a team file, or import one into it; Back closes it with nothing done.
local function FileJob(template)
  local Flow = BasicQOL.team_file_flow
  local _, pick = VRFW.question.ask(Text(T.FILE_QUESTION, template), {buttons = {T.EXPORT, T.IMPORT}})
  if pick == FILE_BUTTON.EXPORT then
    Flow.export({template = template}, false)
  elseif pick == FILE_BUTTON.IMPORT then
    local chosen = ChooseFile(template)
    if chosen ~= nil and Flow.import({template = template}, chosen) then
      Rewritten(template)
    end
  end
end

-- Shows notice `text` in the game's message window (a job: the window waits inside it).
local function NoticeJob(text)
  VRFW.question.notice(text)
end

-- Deletes template `n`'s team (a job) once the player says yes: its cell shows «Vacía» and its team loadout records
-- go; the focus and the page stay.
local function DeleteJob(n)
  if not VRFW.question.ask(Text(T.DELETE_QUESTION, n, NameOf(n, CardOf(n)))) then
    return
  end
  local ok, key = Command(VRFW.crc32("CMND_BASICQOL_TEMPLATE_CLEAR"), n)
  if ok ~= true then
    Log("delete", n, "refused:", tostring(key))
    VRFW.question.notice(Text(key == "in use" and T.DELETE_IN_USE or T.DELETE_FAIL, n))
    return
  end
  local TL = VRFW.team_loadout
  local dropped = (TL ~= nil and type(key) == "string") and TL.forget(key) or 0
  Log("delete", n, "had", tostring(key), "with", dropped, "team loadout record(s)")
  if S.copied == n then
    S.copied = nil
    UpdateButtonGuide()
  end
  Rewritten(n)
end

-- Alt: deletes the focused template's team; nothing on an empty cell (the refused sound), a notice on the team in use.
local function Delete(n)
  if CardOf(n) == false then
    Sound(S.N.sound_refused)
  elseif n == S.active then
    Sound(S.N.sound_refused)
    StartJob(NoticeJob, Text(T.DELETE_IN_USE, n))
  else
    StartJob(DeleteJob, n)
  end
end

-- R3: picks template `n`'s team up to move it (an empty cell is refused); the footer shows «Move here» and «Cancel».
local function PickUp(n)
  if CardOf(n) == false then
    Sound(S.N.sound_refused)
    return
  end
  S.moving = n
  Sound(S.N.sound_pick)
  Log("move", n, "picked up")
  UpdateButtonGuide()
  Draw()
end

-- Ends the move with nothing more done: the mark and the move footer go.
local function PutDown()
  S.moving = nil
  UpdateButtonGuide()
  Draw()
end

-- A template's number after the move of `from` to `to`: the two swap, the others keep theirs.
local function Swapped(n, from, to)
  if n == from then
    return to
  elseif n == to then
    return from
  end
  return n
end

-- Accept while moving: the picked team takes template `to` (an empty one) or swaps with its team; only those two
-- templates are written. The active mark, the copy and the dock's shown template follow their teams.
local function MoveTo(to)
  local from = S.moving
  if to == from then
    Sound(S.N.sound_back)
    PutDown()
    return
  end
  local ok, why = Command(VRFW.crc32("CMND_BASICQOL_TEMPLATE_MOVE"), from, to)
  if ok ~= true then
    Log("move", from, "->", to, "refused:", tostring(why))
    Sound(S.N.sound_refused)
    PutDown()
    StartJob(NoticeJob, Text(T.MOVE_FAIL))
    return
  end
  Log("move", from, "->", to)
  Sound(S.N.sound_pick)
  S.active = S.active > 0 and Swapped(S.active, from, to) or S.active
  S.shown = Swapped(S.shown, from, to)
  S.copied = S.copied ~= nil and Swapped(S.copied, from, to) or nil
  S.moving = nil
  UpdateButtonGuide()
  Rewritten(from, to)
end

-- One frame of the grid while a team is being moved: the cursor and the pages move as ever, Accept or R3 puts the team
-- on the focused cell, Back leaves it where it was.
local function StepMoving(act, move)
  if move or (act ~= nil and act.act == "decide") then
    MoveTo(S.grid.sel + 1)
    return true
  elseif act ~= nil and act.act == "back" then
    Sound(S.N.sound_back)
    Log("move", S.moving, "cancelled")
    PutDown()
    return true
  end
  return false
end

-- One frame of the grid's keys and pointer: a move or a page turn redraws the preview; X copies, Y pastes, Select opens
-- the «File» window, Alt deletes, R3 moves (none of them when the screen only picks).
local function StepGrid()
  local before = S.grid.sel
  local act = S.grid:step()
  if S.pick_only and act ~= nil and act.act == "all" then
    act = nil
  end
  -- every key is read every frame, so no press is seen late
  local P, N = S.press, S.N
  local copy, file, delete, move = P.pressed(N.copy_key), P.pressed(N.file_key), P.pressed(N.delete_key),
    P.pressed(N.move_key)
  if S.pick_only then
    copy, file, delete, move = false, false, false, false
  end
  if S.moving ~= nil then
    if StepMoving(act, move) then
      return
    end
    if act ~= nil and act.act == "series" then
      Turn(act.dir)
    end
    if S.grid.sel ~= before then
      Draw()
    end
    return
  end
  if act ~= nil and act.act == "all" then
    Paste(S.grid.sel + 1)
    return
  elseif copy then
    Copy(S.grid.sel + 1)
    return
  elseif file then
    StartJob(FileJob, S.grid.sel + 1)
    return
  elseif delete then
    Delete(S.grid.sel + 1)
    return
  elseif move then
    PickUp(S.grid.sel + 1)
    return
  elseif act ~= nil and act.act == "decide" then
    Sound(S.N.sound_pick)
    Log("pick", act.index)
    Leave(act.index)
    return
  elseif act ~= nil and act.act == "back" then
    Sound(S.N.sound_back)
    Log("back")
    Leave(0)
    return
  elseif act ~= nil and act.act == "series" then
    Turn(act.dir)
  end
  if S.grid.sel ~= before then
    Draw()
  end
end

-- Draws again only the instances set up (or, for the lineup's frame and cards, opened) since the last frame (S.setup):
-- a cell's tile or label redraws that cell, the preview's crest the crest, a pool plate or text line or a lineup layer
-- the window (its plates and lines are handed out in drawing order); a setup of any other layer needs nothing. A whole
-- page is never drawn again here.
local function Repair()
  local N, setup, grid = S.N, S.setup, S.grid
  S.setup = {}
  local seen = {}
  for layer, instances in pairs(setup) do
    local n = 0
    for _ in pairs(instances) do n = n + 1 end
    seen[#seen + 1] = string.format("%s x%d", tostring(layer), n)
  end
  Log("set up or opened again:", table.concat(seen, ", "))
  local cells, page = {}, grid:page()
  for idx in pairs(setup[N.tile] or {}) do
    cells[idx] = true
  end
  for idx in pairs(setup[N.label] or {}) do
    cells[math.floor(idx / VRFW.emblem_grid.LABELS)] = true
  end
  for k in pairs(cells) do
    if k >= 0 and k < grid.per then
      local d = page * grid.per + k + 1
      grid:draw_tile(k, d <= S.listed and d or nil)
      ColourCell(k)
    end
  end
  if setup[N.crest] ~= nil then
    S.crest:draw_tile(0, 1)
  end
  if setup[N.plate] ~= nil or setup[N.text] ~= nil or setup[VRFW.lineup.FRAME] ~= nil
      or setup[VRFW.lineup.CARD] ~= nil then
    Draw()
  end
end

local function CloseNow()
  local N, pick = S.N, S.closing
  S.closing = nil
  Menu(VRFW.commands.SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE, true, false, true)
  VRFW.param.clear(N.result)
  VRFW.param.set(N.result, pick)
  VRFW.param.clear(N.changed)
  VRFW.param.set(N.changed, S.changed and 1 or 0)
  GiveGuideBack()
  S.grid:close()
  S.crest:close()
  Command(VRFW.commands.CLOSE_MENU_OBJECT, N.menu)
  Log("closed, pick", pick)
end

-- A screen opened with no layout or no templates closes itself at once (its name from the same config row).
local function CloseLost()
  S.lost = false
  Command(VRFW.commands.CLOSE_MENU_OBJECT, VRFW.crc32(VRFW.host.config(MOD, CONFIG .. "menu", "string")))
end

-- Draws again once the textures a drawing waited for are in (the screen kit's redraw), while the screen is open.
local function DrawWhenOpen()
  if S.ready and not S.lost and S.closing == nil then
    Draw()
  end
end

-- A text line of the pool, or the input anchor: no text, no row look, no cursor trace.
local function BlankListItem(layer, idx)
  local N = S.N
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, N.text_on, "", idx)
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, N.text_off, "", idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, N.text_on, false, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, N.text_off, false, idx)
  for _, mesh in ipairs(N.row_meshes) do
    Menu(VRFW.commands.SET_MESH_VISIBLE, layer, mesh, false, idx)
  end
end

-- The cells and the preview's crest, on their layers once the window is up. The window's layer group opens and closes
-- the tile, label and crest layers (menu.toml): the grids only show and hide their instances (VRFW.paint.show).
local function MakeGrids()
  local N, L = S.N, S.L
  S.grid = VRFW.emblem_grid.new({tile = N.tile, label = N.label, cols = L.grid_cols, rows = L.grid_rows,
    px = L.grid_dx, py = L.grid_dy, cx = L.grid_x, cy = L.grid_y, scale = L.tile_scale, prio = L.priority_tile,
    fixed = true, log = Log, screen_opens = true, name_h = L.name_h,
    side = {gap = L.number_gap, dy = L.number_dy, scale = L.number_scale}})
  local crest_x, crest_y = Header()
  S.crest = VRFW.emblem_grid.new({tile = N.crest, cols = 1, rows = 1, cx = crest_x, cy = crest_y,
    scale = L.crest_scale / VRFW.emblem_grid.FOCUS_SCALE, prio = L.priority_tile, log = Log, screen_opens = true})
  if not S.grid.ok or not S.crest.ok then
    return false
  end
  S.grid:open(Cells(), S.shown)
  S.crest:open({{emblem = 0, generic = false}}, 1)
  return true
end

-- The template the team dock left in parameter `key`; `default` when it left none.
local function TakeParam(key, default)
  local value = tonumber(VRFW.param.take(key))
  return value ~= nil and math.floor(value) or default
end

function OnInit()
  Log = VRFW.logger.new("BasicQOL template bank")
  S.ready, S.closing, S.lost, S.cards, S.texts, S.grid, S.crest, S.owner = false, nil, false, {}, {}, nil, nil, nil
  S.copied, S.moving, S.changed, S.job, S.guide, S.setup = nil, nil, false, nil, nil, {}
  S.lineup_open = false
  S.press = VRFW.input_news.new_press()
  S.press.reset()
  local layout = ReadLayout()
  local usable, count = Command(BasicQOL.template_numbers.INFO)
  if usable ~= true or type(count) ~= "number" or count < 1 then
    Log("open: no templates (", tostring(usable), tostring(count), "): closing")
    S.N, S.lost = nil, true
    return
  end
  S.L, S.count = layout, count
  S.N = Names()
  -- the window opens every cell, label and crest instance with its group: each is hidden at its setup until a grid
  -- shows it (a layer opened by hand stays outside the window's close and holds it closing, docs/framework/paint.md §5)
  VRFW.paint.hidden({S.N.tile, S.N.label, S.N.crest, VRFW.lineup.FRAME, VRFW.lineup.CARD})
  S.shown = math.max(1, math.min(count, TakeParam(S.N.shown, 1)))
  S.active = TakeParam(S.N.active, 0)
  S.pick_only = TakeParam(S.N.pick_only, 0) == 1
  S.owner = TakeParam(VRFW.menu_keys.GUIDE_OWNER, nil)
  S.listed = ListedCount(count, layout.grid_cols * layout.grid_rows)
  VRFW.param.clear(S.N.result)
  if Kit ~= nil then
    Kit.reset()
  end
  Kit = VRFW.screen_kit.new({log = Log, art = VRFW.screen_art.get(S.L.art), redraw = DrawWhenOpen})
  for _, path in ipairs(VRFW.screen_art.atlases(S.L.art)) do
    Kit.texture(path)
  end
  S.used = {plate = 0, text = 0, plate_was = S.L.plate_pool, text_was = S.L.text_pool}
  Log("open", count, "template(s),", S.listed, "listed, shown", S.shown, "active", S.active,
    S.pick_only and "to pick only," or "",
    S.owner ~= nil and "in the top menu's footer" or "with its own footer")
end

function OnSetupLayer(layer, idx)
  local N = S.N
  if N == nil then
    return
  end
  Kit.forget()
  if S.ready then
    S.setup[layer] = S.setup[layer] or {}
    S.setup[layer][idx or 0] = true
  end
  if NeverShown(layer) then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, idx or 0, false)
  elseif layer == N.anchor or layer == N.text then
    BlankListItem(layer, idx)
    Menu(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, layer, idx, VRFW.screen_kit.CURSOR_LOCATOR, false)
    if layer == N.text then
      Kit.hide_off_screen(layer, idx)
    end
  elseif layer == N.plate then
    Kit.hide_off_screen(layer, idx)
  elseif VRFW.lineup.setup(layer, idx) then
    return
  elseif layer == N.button_guide then
    UpdateButtonGuide()
  end
end

function OnOpenLayer(layer, idx)
  local N = S.N
  if N == nil then
    return
  end
  Kit.forget()
  if layer == N.anchor and idx == 0 then
    Kit.open_list_anchor(layer, N.cursor, VRFW.screen_kit.CURSOR_LOCATOR)
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.background, 0, false)
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    if not MakeGrids() then
      Log("open: the cell layers are not in the screen: closing")
      S.lost = true
      return
    end
    UpdateButtonGuide()
    RaiseGuide()
    Draw()
    Menu(VRFW.commands.SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE, true, false, true)
    S.ready = true
  elseif layer == VRFW.lineup.FRAME or layer == VRFW.lineup.CARD then
    -- their open undoes a placement made before it: the lineup is drawn on the next Step (Repair), as a focus move
    -- draws it, never from inside the open
    S.lineup_open = true
    if S.ready then
      S.setup[layer] = S.setup[layer] or {}
      S.setup[layer][idx or 0] = true
    end
  elseif NeverShown(layer) then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, idx or 0, false)
  end
end

function Step()
  if S.lost then
    CloseLost()
    return
  end
  if S.closing ~= nil then
    CloseNow()
    return
  end
  if not S.ready then
    return
  end
  if next(S.setup) ~= nil then
    Repair()
  end
  if S.job ~= nil then
    ResumeJob()
    return
  end
  StepGrid()
end
