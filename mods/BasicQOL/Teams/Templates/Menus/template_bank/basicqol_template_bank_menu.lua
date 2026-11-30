-- basicqol_template_bank_menu: the team template bank (its [[VRFW.MenuScreen]] in menu.toml beside this file;
-- docs/mods/basicqol.md B4), a large window over the team dock. Left: pages of template cells (VRFW.emblem_grid: the
-- crest, «N · Name», «Nv. level»; the active template's labels green, an empty one dim with «+»). Right: the preview of
-- the focused template (its crest, name, formation and level, a pitch with its players' places, kit and player count),
-- drawn again on every focus move. Arrows / stick move over the grid, Q / E (L2 / R2) and L1 / R1 turn the page
-- («Página N / M»), Accept loads the focused template on the team dock, Back leaves. The team dock leaves the shown and
-- the active template in menu parameters and reads the pick back from another; layout, sounds and parameter names:
-- BasicQOL's options.toml [config.template_bank]; pictures: the screen art roles of screen `template_bank`.
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

-- The mod whose [config] holds the layout and the table that does.
local MOD, CONFIG = "BasicQOL", "template_bank."

-- The layout numbers the screen draws with: a layout that lacks one is not shown (a draw would stop half way).
local LAYOUT_NUMBERS = {"screen_w", "screen_h", "dim", "window_x", "window_y", "window_w", "window_h", "edge", "title_x",
  "title_y", "page_x", "page_y", "grid_cols", "grid_rows", "grid_x", "grid_y", "grid_dx", "grid_dy", "tile_scale",
  "panel_x", "panel_y", "panel_w", "panel_h", "crest_x", "crest_y", "crest_scale", "name_x", "name_y", "formation_x",
  "formation_y", "pitch_x", "pitch_y", "pitch_w", "pitch_h", "pitch_line", "pitch_units_x", "pitch_units_y",
  "formation_set", "box_w", "box_h", "circle", "dot", "keeper_dot", "details_x", "details_y", "active_colour",
  "empty_colour", "priority_dim", "priority_window", "priority_panel", "priority_pitch", "priority_dot",
  "priority_tile", "priority_text", "plate_pool", "text_pool", "text_scale", "text_node_x", "guide_offset", "open_wait"}
local LAYOUT_TEXTS = {"menu", "art", "shown_param", "active_param", "result_param", "sound_pick", "sound_back",
  "sound_page"}

-- The text rows the screen reads (Teams/Templates/team_templates_texts.toml).
local T = {
  TITLE = "basicqol_template_bank_title", PAGE = "basicqol_template_bank_page", CELL = "basicqol_template_bank_cell",
  LEVEL = "basicqol_template_bank_level", EMPTY = "basicqol_template_bank_empty", ADD = "basicqol_template_bank_add",
  UNNAMED = "basicqol_template_bank_unnamed", FORMATION = "basicqol_template_bank_formation",
  DETAILS = "basicqol_template_bank_details", PLAYERS = "basicqol_template_bank_players",
  KEY_PAGE = "basicqol_template_bank_key_page",
}

-- CMND_GET_SOCCER_FORMATION_INFO kinds: a place's offset, a place's kind (0 = the keeper) and the name's text id.
local FORMATION_PLACE, FORMATION_KIND, FORMATION_NAME, KEEPER_KIND = 4, 5, 7, 0

local S = {
  N = nil,                 -- the layer, node, command and sound hashes, made in OnInit
  L = nil,                 -- the layout ([config.template_bank])
  count = 0,               -- the templates of the save
  shown = 1, active = 0,   -- the template on the team dock and the active team's template (0 = none)
  cards = {},              -- template -> its card (BasicQOL.template_cards), false when empty
  texts = {},
  grid = nil, crest = nil, -- the cells (VRFW.emblem_grid) and the preview's crest (a grid of one tile)
  focus = nil,             -- the template the preview shows
  used = {plate = 0, text = 0, plate_was = 0, text_was = 0},
  ready = false, closing = nil, lost = false,
  dirty = false,           -- a cell or pool instance was set up again: its looks went back to the layout's, draw again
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

-- Text row `id` with its {key} slots filled from `values`.
local function Text(id, values)
  local s = S.texts[id]
  if s == nil then
    s = Command(VRFW.commands.TEXT_GET, VRFW.crc32(id))
    s = type(s) == "string" and s or id
    S.texts[id] = s
  end
  for key, value in pairs(values or {}) do
    s = s:gsub("{" .. key .. "}", function() return tostring(value) end)
  end
  return s
end

-- The layout of [config.template_bank]; nil and the keys it lacks.
local function ReadLayout()
  local L, missing = {}, {}
  local function read(keys, kind)
    for _, key in ipairs(keys) do
      local value = Command(VRFW.commands.VRFW_CONFIG_GET, MOD, CONFIG .. key)
      if type(value) == kind then
        L[key] = value
      else
        missing[#missing + 1] = key
      end
    end
  end
  read(LAYOUT_NUMBERS, "number")
  read(LAYOUT_TEXTS, "string")
  if #missing > 0 then
    return nil, table.concat(missing, ", ")
  end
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
    anchor = crc("save01_02_list_item"), header = crc("mainmenu90_01_header"),
    guide_line = crc("mainmenu90_05_content_guide_line01"), cursor = crc("cmn05_01_cursor"),
    button_guide = crc("mainmenu01_06_base_button_guide"), background = crc("mainmenu90_00_background"),
    plate = crc("basicqol_template_bank_plate"), tile = crc("basicqol_template_bank_tile"),
    label = crc("basicqol_template_bank_label"), crest = crc("basicqol_template_bank_crest"),
    text = crc("basicqol_template_bank_text"), text_on = crc(line.TEXT_ON), text_off = crc(line.TEXT_OFF),
    row_meshes = mesh, enter = crc("CMD_ENTER"), page_key = crc("CMD_FUNCL2"),
    sound_pick = crc(L.sound_pick), sound_back = crc(L.sound_back), sound_page = crc(L.sound_page),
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
    return Text(T.UNNAMED, {n = template})
  end
  return name
end

-- The cell of template `template` for the emblem grid.
local function CellOf(template)
  local card = CardOf(template)
  if card == false then
    return {name = Text(T.CELL, {n = template, name = Text(T.EMPTY)}), count = Text(T.ADD), emblem = 0, generic = false,
      dim = true, empty = true}
  end
  return {name = Text(T.CELL, {n = template, name = NameOf(template, card)}),
    count = Text(T.LEVEL, {level = Field(card, 0, "LEVEL")}), emblem = Field(card, 0, "EMBLEM", 0),
    full = template == S.active}
end

-- Every template as a cell, each one read the first time the grid draws it.
local function Cells()
  return setmetatable({}, {
    __index = function(cells, index)
      if type(index) ~= "number" or index < 1 or index > S.count then
        return nil
      end
      local cell = CellOf(index)
      rawset(cells, index, cell)
      return cell
    end,
    __len = function() return S.count end,
  })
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

-- A line of the pitch's markings: `w` x `h` centred on (x, y).
local function Marking(x, y, w, h)
  Plate("line", x, y, w, h, S.L.priority_pitch + 1)
end

-- The pitch, upright (the own goal at the bottom): its ground, edge, halfway line, centre circle and penalty boxes.
local function DrawPitch()
  local L = S.L
  local x, y, w, h, t = L.pitch_x, L.pitch_y, L.pitch_w, L.pitch_h, L.pitch_line
  Plate("line", x, y, w + 2 * t, h + 2 * t, L.priority_pitch)
  Plate("pitch", x, y, w, h, L.priority_pitch)
  Marking(x, y, w, t)
  Plate("circle", x, y, L.circle, L.circle, L.priority_pitch + 1)
  for _, side in ipairs({-1, 1}) do
    local goal = y + side * h / 2
    local inner = goal - side * L.box_h
    Marking(x, inner, L.box_w, t)
    Marking(x - L.box_w / 2, (goal + inner) / 2, t, L.box_h)
    Marking(x + L.box_w / 2, (goal + inner) / 2, t, L.box_h)
  end
end

-- The places of a template's formation on the pitch: a dot per place, the keeper's own; a place no player holds hollow.
local function DrawPlaces(card)
  local L, formation = S.L, Field(card, 0, "FORMATION")
  if type(formation) ~= "number" or formation == 0 then
    return
  end
  local held = {}
  for _, member in ipairs(card.members) do
    held[member.position] = true
  end
  local info = VRFW.commands.GET_SOCCER_FORMATION_INFO
  for place = 0, VRFW.team_slots().STARTER_COUNT - 1 do
    local ok, dx, _, dy = Command(info, FORMATION_PLACE, formation, place, L.formation_set)
    if ok == true and type(dx) == "number" and type(dy) == "number" then
      local has_kind, kind = Command(info, FORMATION_KIND, formation, place)
      local keeper = has_kind == true and kind == KEEPER_KIND
      local size = keeper and L.keeper_dot or L.dot
      local role = not held[place] and "free" or (keeper and "keeper" or "player")
      Plate(role, L.pitch_x + dx / L.pitch_units_x * L.pitch_w, L.pitch_y - dy / L.pitch_units_y * L.pitch_h, size,
        size, L.priority_dot)
    end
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

-- The kit and player count line.
local function Details(card)
  local kit = Command(VRFW.commands.ITEM_PARAM, Field(card, 0, "UNIFORM"), 0)
  if type(kit) ~= "string" or kit == "" then
    return Text(T.PLAYERS, {players = Players(card)})
  end
  return Text(T.DETAILS, {kit = kit, players = Players(card)})
end

-- The preview of the focused template: its crest, name, formation and level, the pitch, the kit and player count.
local function DrawPreview()
  local L, template = S.L, S.focus
  local cell, card = S.grid.items[template], CardOf(template)
  Plate("panel", L.panel_x, L.panel_y, L.panel_w, L.panel_h, L.priority_panel)
  S.crest:set(1, {emblem = cell.emblem, generic = cell.generic, dim = cell.dim})
  VRFW.emblem_grid.highlight_tile(S.N.crest, 0, false)
  DrawPitch()
  if card == false then
    Line(Text(T.CELL, {n = template, name = Text(T.EMPTY)}), L.name_x, L.name_y)
    return
  end
  Line(Text(T.CELL, {n = template, name = NameOf(template, card)}), L.name_x, L.name_y)
  Line(Text(T.FORMATION, {formation = FormationName(card), level = Field(card, 0, "LEVEL")}), L.formation_x,
    L.formation_y)
  DrawPlaces(card)
  Line(Details(card), L.details_x, L.details_y)
end

-- The labels of the page's cells: the active template's green, an empty template's dim, the others their own colour.
local function ColourLabels()
  local N, L, grid = S.N, S.L, S.grid
  local page = grid:page()
  for k = 0, grid.per - 1 do
    local cell = grid.items[page * grid.per + k + 1]
    local colour = nil
    if cell ~= nil and cell.full then
      colour = L.active_colour
    elseif cell ~= nil and cell.empty then
      colour = L.empty_colour
    end
    for j = 2 * k, 2 * k + 1 do
      Kit.set(N.label, j, "colour", VRFW.commands.TEXT_COLOUR, N.label, j, VRFW.emblem_grid.LABEL_TEXT, colour ~= nil,
        colour or 0)
    end
  end
end

local function DrawNow()
  local L = S.L
  Kit.begin()
  S.used.plate, S.used.text = 0, 0
  S.focus = S.grid:selected_index()
  Plate("shade", L.screen_w / 2, L.screen_h / 2, L.screen_w, L.screen_h, L.priority_dim, L.dim)
  Plate("edge", L.window_x, L.window_y, L.window_w + 2 * L.edge, L.window_h + 2 * L.edge, L.priority_window)
  Plate("window", L.window_x, L.window_y, L.window_w, L.window_h, L.priority_window)
  Line(Text(T.TITLE), L.title_x, L.title_y)
  local page, pages = S.grid:page()
  Line(Text(T.PAGE, {n = page + 1, total = pages}), L.page_x, L.page_y)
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

-- The footer: the game's button guide with Accept and the page keys; Back is the game's return arrow guide.
local function UpdateButtonGuide()
  local N, L, K = S.N, S.L, VRFW.menu_keys
  Menu(VRFW.commands.GUIDE_TEXTS, N.menu, N.button_guide, {K.TEXT_ACCEPT, VRFW.crc32(T.KEY_PAGE)},
    {K.GLYPH_ENTER, K.GLYPH_FUNCL2}, {L.guide_offset, L.guide_offset}, {}, {})
  Menu(VRFW.commands.GUIDE_KEYS, N.menu, N.button_guide, {N.enter, N.page_key})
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
  grid.sel = math.min(first + place, S.count - 1)
  grid:draw()
  Sound(S.N.sound_page)
end

local function Leave(pick)
  S.ready, S.closing = false, pick
end

-- One frame of the grid's keys and pointer: a move or a page turn redraws the preview.
local function StepGrid()
  local before = S.grid.sel
  local act = S.grid:step()
  if act ~= nil and act.act == "decide" then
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

local function CloseNow()
  local N, pick = S.N, S.closing
  S.closing = nil
  Menu(VRFW.commands.SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE, true, false, true)
  VRFW.param.clear(N.result)
  VRFW.param.set(N.result, pick)
  S.grid:close()
  S.crest:close()
  Command(VRFW.commands.CLOSE_MENU_OBJECT, N.menu)
  Log("closed, pick", pick)
end

-- A screen opened with no layout or no templates closes itself at once (its name from the same config row).
local function CloseLost()
  S.lost = false
  local name = Command(VRFW.commands.VRFW_CONFIG_GET, MOD, CONFIG .. "menu")
  if type(name) == "string" then
    Command(VRFW.commands.CLOSE_MENU_OBJECT, VRFW.crc32(name))
  end
end

-- Draws again once the textures a drawing waited for are in (the screen kit's redraw), while the screen is open.
local function DrawWhenOpen()
  if S.ready and not S.lost and S.closing == nil then
    Draw()
  end
end

local function OpenPools()
  local N, L = S.N, S.L
  for i = 0, L.plate_pool - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.plate, i)
  end
  for i = 0, L.text_pool - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.text, i)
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

-- The cells and the preview's crest, on their layers once the window is up.
local function MakeGrids()
  local N, L = S.N, S.L
  S.grid = VRFW.emblem_grid.new({tile = N.tile, label = N.label, cols = L.grid_cols, rows = L.grid_rows,
    px = L.grid_dx, py = L.grid_dy, cx = L.grid_x, cy = L.grid_y, scale = L.tile_scale, prio = L.priority_tile,
    fixed = true, log = Log})
  S.crest = VRFW.emblem_grid.new({tile = N.crest, cols = 1, rows = 1, cx = L.crest_x, cy = L.crest_y,
    scale = L.crest_scale / VRFW.emblem_grid.FOCUS_SCALE, prio = L.priority_tile, log = Log})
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
  S.ready, S.closing, S.lost, S.cards, S.texts, S.grid, S.crest = false, nil, false, {}, {}, nil, nil
  local layout, missing = ReadLayout()
  local usable, count = Command(BasicQOL.template_numbers.INFO)
  if layout == nil or usable ~= true or type(count) ~= "number" or count < 1 then
    Log("open: [config.template_bank] lacks", tostring(missing), "or no templates (", tostring(usable), tostring(count),
      "): closing")
    S.N, S.lost = nil, true
    return
  end
  S.L, S.count = layout, count
  S.N = Names()
  S.shown = math.max(1, math.min(count, TakeParam(S.N.shown, 1)))
  S.active = TakeParam(S.N.active, 0)
  VRFW.param.clear(S.N.result)
  if Kit ~= nil then
    Kit.reset()
  end
  Kit = VRFW.screen_kit.new({log = Log, art = VRFW.screen_art.get(S.L.art), redraw = DrawWhenOpen})
  for _, path in ipairs(VRFW.screen_art.atlases(S.L.art)) do
    Kit.texture(path)
  end
  S.used = {plate = 0, text = 0, plate_was = S.L.plate_pool, text_was = S.L.text_pool}
  Log("open", count, "template(s), shown", S.shown, "active", S.active)
end

function OnSetupLayer(layer, idx)
  local N = S.N
  if N == nil then
    return
  end
  Kit.forget()
  if S.ready and (layer == N.tile or layer == N.label or layer == N.crest or layer == N.plate or layer == N.text) then
    S.dirty = true
  end
  if layer == N.header then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    OpenPools()
  elseif layer == N.anchor or layer == N.text then
    BlankListItem(layer, idx)
    Menu(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, layer, idx, VRFW.screen_kit.CURSOR_LOCATOR, false)
    if layer == N.text then
      Kit.hide_off_screen(layer, idx)
    end
  elseif layer == N.plate then
    Kit.hide_off_screen(layer, idx)
  elseif layer == N.background or layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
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
    Draw()
    Menu(VRFW.commands.SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE, true, false, true)
    S.ready = true
  elseif layer == N.header or layer == N.background or layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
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
  if S.dirty then
    S.dirty = false
    S.grid:draw()
    Draw()
  end
  StepGrid()
end
