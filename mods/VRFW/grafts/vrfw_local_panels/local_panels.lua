-- The panels of a local multiplayer match: team 0's person in the bottom left corner, team 1's in the bottom right one,
-- mirrored. The feed VRFW.local_panels gives their numbers; a panel is drawn again only when it delivers, and the screen
-- kit sends only what changed.
-- An include patch runs before the menu's own patch files, so VRFW.host and VRFW.commands are read at call time and the
-- wrap is queued.
@EARLY_WRAP@
local LocalPanels = {
  -- a side's layers and which way its panel grows from its corner; index = the feed's team + 1
  SIDES = {
    { plate = @crc:vrfw_local_panel_plate_left@, text = @crc:vrfw_local_panel_text_left@,
      face = @crc:vrfw_local_panel_face_left@, sign = 1 },
    { plate = @crc:vrfw_local_panel_plate_right@, text = @crc:vrfw_local_panel_text_right@,
      face = @crc:vrfw_local_panel_face_right@, sign = -1 },
  },
  LAYERS = { "plate", "text", "face" },
  ATLAS = "#/menu/220_img/vrfw_local_people/vrfw_local_people.g4tx",
  BADGE = @crc:vrfw_local_badge@,
  NAME_SPRITE = "vrfw_local_name_%d",
  FACE_MESH = @crc:_chr_balloon_dmy01@,
  FACE_SLOT = @crc:chr_balloon_dmy01@,
  FACE_DISC = 112,                         -- the face bubble's disc at scale 1, soccer02_22 _chr_balloon_base01
  SKILL_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@,   -- (move, field) -> known, value
  FIELD = { name = 4, aura_type = 13, aura_chara = 17 },
  CHARA_INFO = @crc:CMND_GET_CHARA_INFO@,          -- (character, field) -> known, value
  TEXT_CONVERT = @crc:CMND_TEXT_CONVERT@,          -- (text, 0, variable, value) -> the text filled in
  CHARA_VARIABLE = @crc:CHARA_NAME@,
  -- aura type -> the character name field that fills its move's name (retail UpdateSkillCmdSkillName)
  AURA_NAME_FIELD = { [2] = 10, --[[Mix-Max]] [3] = 0 --[[totem]] },
  ENTRY_GLYPH = @crc:CMND_VRFW_LOCAL_ENTRY_GLYPH@,     -- (entry, device, mixed) -> glyph text
  FEED = "VRFW.local_panels",
  TACTICS_EVENT = "VRFW.local_panels.tactics",   -- (open), from the graft vrfw_local_panels_command
  TAG = "vrfw_local_panels",
  -- draw order over the layers' own priority: a deeper piece first
  DEPTH = { border = 0, back = 1, slot = 2, fill = 3, face = 4, ring = 5, badge = 6, badge_name = 7, text = 8 },
  NUMBERS = { "width", "height", "margin_x", "margin_y", "border", "pad", "portrait", "ring", "badge", "name_y",
    "stamina_y", "stamina_h", "hint_y", "title_h", "row_h", "row_gap", "column_gap", "glyph_w", "cost_w", "cooldown_h",
    "dot", "dot_step", "back_alpha", "priority", "name_text", "hint_text", "title_text", "row_text", "least_text",
    "text_node_x", "elements" },
  COLOURS = { "back_colour", "slot_colour", "stamina_colour", "cooldown_colour", "text_colour", "grey_colour" },
  STRINGS = { "hold_command", "element_glyph" },
  config = nil,       -- [config.local_panels], read at the first panel
  listened = false,
  panels = {},        -- side -> what the feed says of its panel
  tactics = false,    -- the special tactics menu is open: it has the corners
  dirty = false,      -- a delivery waits to be drawn
  opening = false,    -- the layers were asked to open and are not dressed yet
  ready = false,      -- every layer is open and every instance has its look
  failed = false,     -- a failed frame was logged
  kit = nil,
  used = {},          -- layer -> the instances this drawing used
  glyphs = {}, names = {}, widths = {},   -- answers of the game, asked once each
}

function LocalPanels.menu(...)
  return VRFW.host.menu_command(...)
end

-- The first text among the answers of a command.
function LocalPanels.text_of(...)
  for i = 1, select("#", ...) do
    local value = select(i, ...)
    if type(value) == "string" then
      return value
    end
  end
  return ""
end

-- ---------------------------------------------------------------- the feed

-- A reader of the flat list: next() answers its next number.
function LocalPanels.reader(values)
  local at = 0
  return function()
    at = at + 1
    return values[at]
  end, function()
    return at < #values
  end
end

-- `count` rows of the fields `names`.
function LocalPanels.read_rows(next_value, names)
  local rows = {}
  for i = 1, next_value() or 0 do
    local row = {}
    for _, name in ipairs(names) do
      row[name] = next_value()
    end
    rows[i] = row
  end
  return rows
end

-- The feed's delivery: one block per panel (nothing = no panels).
function LocalPanels.heard(...)
  local next_value, more = LocalPanels.reader({ ... })
  local panels = {}
  while more() do
    local p = {}
    for _, name in ipairs({ "person", "team", "handle", "chara", "device", "mixed", "open", "page", "pages", "stamina" }) do
      p[name] = next_value()
    end
    p.techniques = LocalPanels.read_rows(next_value, { "row", "move", "state", "cost", "element" })
    p.transformations = LocalPanels.read_rows(next_value, { "entry", "move", "usable", "cost", "charge" })
    panels[p.team + 1] = p
  end
  LocalPanels.panels, LocalPanels.dirty = panels, true
  LocalPanels.tactics = LocalPanels.tactics and next(panels) ~= nil
end

-- ---------------------------------------------------------------- names and glyphs

function LocalPanels.rgb(colour)
  return { math.floor(colour / 0x10000) % 0x100 / 0xFF, math.floor(colour / 0x100) % 0x100 / 0xFF, colour % 0x100 / 0xFF }
end

function LocalPanels.read_config()
  local function read(name, kind)
    return VRFW.host.config("VRFW", "local_panels." .. name, kind)
  end
  local config = {}
  for _, name in ipairs(LocalPanels.NUMBERS) do
    config[name] = read(name, "number")
  end
  for _, name in ipairs(LocalPanels.COLOURS) do
    config[name] = read(name, "number")
  end
  for _, name in ipairs(LocalPanels.STRINGS) do
    config[name] = read(name, "string")
  end
  config.row_commands = { read("row_commands", "string") }
  config.names = { [0] = { read("pad_names", "string") }, [1] = { read("key_names", "string") } }
  return config
end

function LocalPanels.skill_info(move, field)
  local known, value = VRFW.host.command(LocalPanels.SKILL_INFO, move, field)
  return known and type(value) == "number" and value or nil
end

-- The name of a Mix-Max or a totem is filled with its character's.
function LocalPanels.aura_name(move, name)
  local field = LocalPanels.AURA_NAME_FIELD[LocalPanels.skill_info(move, LocalPanels.FIELD.aura_type) or -1]
  if field == nil then
    return name
  end
  local chara = LocalPanels.skill_info(move, LocalPanels.FIELD.aura_chara) or 0
  local filled = LocalPanels.text_of(VRFW.host.command(LocalPanels.CHARA_INFO, chara, field))
  return LocalPanels.text_of(VRFW.host.command(LocalPanels.TEXT_CONVERT, name, 0, LocalPanels.CHARA_VARIABLE, filled))
end

function LocalPanels.move_name(move)
  local name = LocalPanels.names[move]
  if name == nil then
    local id = LocalPanels.skill_info(move, LocalPanels.FIELD.name)
    name = id ~= nil and LocalPanels.text_of(VRFW.host.command(VRFW.commands.SKILL_NAME, id)) or ""
    name = LocalPanels.aura_name(move, name)
    LocalPanels.names[move] = name
  end
  return name
end

-- The game draws a button tag for the device touched last. With a pad and the keyboard in play (panel.mixed) that turns all
-- the time, so each panel then writes the names of its own device's buttons.
-- The button of transformation `entry` on the device of `panel`, asked once.
function LocalPanels.entry_glyph(entry, panel)
  local key = entry .. ":" .. panel.device .. ":" .. panel.mixed
  local glyph = LocalPanels.glyphs[key]
  if glyph == nil then
    glyph = LocalPanels.text_of(VRFW.host.command(LocalPanels.ENTRY_GLYPH, entry, panel.device, panel.mixed))
    LocalPanels.glyphs[key] = glyph
  end
  return glyph
end

-- The button of the game command `name` on the device of `panel`; `place` = its place in the names of [config.local_panels].
function LocalPanels.command_glyph(name, place, panel)
  local names = LocalPanels.config.names[panel.device]
  return panel.mixed == 1 and names ~= nil and names[place] or "<" .. name .. ">"
end

-- ---------------------------------------------------------------- the pools

function LocalPanels.show(layer, i, depth)
  local kit = LocalPanels.kit
  kit.show(layer, i)
  kit.set(layer, i, "prio", VRFW.screen_kit.C.SET_PRIO, layer, i, LocalPanels.config.priority + depth, true)
end

-- The next instance of `layer`, shown at priority `depth` over the layer's own; nil when the pool is full.
function LocalPanels.take(layer, depth)
  local i = LocalPanels.used[layer] or 0
  if i >= VRFW.host.layers.count(layer) then
    return nil
  end
  LocalPanels.used[layer] = i + 1
  LocalPanels.show(layer, i, depth)
  return i
end

-- Places a quad with its left edge at x0, its right edge at x1 and its middle at height y over the bottom edge.
function LocalPanels.quad(layer, depth, texture, sprite, rgb, x0, x1, y, h, alpha)
  local i = LocalPanels.take(layer, LocalPanels.DEPTH[depth])
  if i == nil then
    return
  end
  local kit, library = LocalPanels.kit, VRFW.screen_kit
  kit.set(layer, i, "sp", library.C.SPRITE, layer, texture, sprite, library.QUAD_SLOT, 0, i)
  kit.scale(layer, i, (x1 - x0) / library.QUAD_SIDE, h / library.QUAD_SIDE)
  kit.place(layer, i, (x0 + x1) / 2, -y)
  kit.colour(layer, i, rgb)
  kit.set(layer, i, "a", library.C.ALPHA, layer, i, 0, alpha or 1)
end

function LocalPanels.shape(layer, depth, name, rgb, x0, x1, y, h, alpha)
  local texture, sprite = VRFW.screen_art.plain(name)
  LocalPanels.quad(layer, depth, texture, sprite, rgb, x0, x1, y, h, alpha)
end

-- The width of `text` at scale 1, as the game measures it on line `i` of a side's texts (asked once per text).
function LocalPanels.text_width(layer, i, node, text)
  local width = LocalPanels.widths[text]
  if width == nil then
    LocalPanels.kit.scale(layer, i, 1, 1)
    width = VRFW.text_fold.measure(layer, i, node, text) or 0
    LocalPanels.widths[text] = width
  end
  return width
end

-- One line of text in x0 .. x1 with its middle at height y, at most `scale` big; `align` is "left" or "right".
function LocalPanels.line(layer, text, x0, x1, y, scale, colour, align)
  if text == "" then
    return
  end
  local i = LocalPanels.take(layer, LocalPanels.DEPTH.text)
  if i == nil then
    return
  end
  local c, kit, node = LocalPanels.config, LocalPanels.kit, VRFW.crc32(VRFW.screen_kit.TEXT_LINE.TEXT_ON)
  local room, width = x1 - x0, LocalPanels.text_width(layer, i, node, text)
  if width * scale > room then
    local least = scale * c.least_text
    scale = math.max(least, room / width)
    if width * scale > room then
      text = VRFW.text_fold.cut(text, math.floor(VRFW.text_fold.units(text) * room / (width * scale)))
      width = room / scale
    end
  end
  kit.set(layer, i, "text", VRFW.commands.SET_MENU_TEXT_STRING, layer, node, text, i)
  kit.set(layer, i, "ink", VRFW.commands.TEXT_COLOUR, layer, i, node, true, VRFW.text_colour(colour))
  kit.scale(layer, i, scale, scale)
  local left = align == "right" and x1 - width * scale or x0
  kit.place(layer, i, left - c.text_node_x * scale, -y)
end

-- Hides what the last drawing used of `layer` and this one did not.
function LocalPanels.hide_rest(layer)
  for i = LocalPanels.used[layer] or 0, VRFW.host.layers.count(layer) - 1 do
    LocalPanels.kit.hide(layer, i)
  end
end

-- ---------------------------------------------------------------- the panel

-- The screen's x0, x1 of a piece that starts `from` px and ends `to` px from the panel's outer edge.
function LocalPanels.span(side, from, to)
  local edge = LocalPanels.config.margin_x
  if side.sign > 0 then
    return edge + from, edge + to
  end
  return -(edge + to), -(edge + from)
end

-- A bar in x0 .. x1 filled `per_mille` from its left.
function LocalPanels.bar(side, x0, x1, y, h, per_mille, colour)
  local c = LocalPanels.config
  local share = math.max(0, math.min(1, per_mille / 1000))
  LocalPanels.shape(side.plate, "slot", "square", LocalPanels.rgb(c.slot_colour), x0, x1, y, h)
  if share > 0 then
    LocalPanels.shape(side.plate, "fill", "square", LocalPanels.rgb(colour), x0, x0 + (x1 - x0) * share, y, h)
  end
end

-- The face of the player on a dark disc in a ring of the person's colour, and the person's badge on its outer corner.
function LocalPanels.draw_portrait(side, panel, rgb)
  local c, kit = LocalPanels.config, LocalPanels.kit
  local x0, x1 = LocalPanels.span(side, c.pad, c.pad + c.portrait)
  local y = c.margin_y + c.height / 2
  LocalPanels.shape(side.plate, "slot", "circle", LocalPanels.rgb(c.slot_colour), x0, x1, y, c.portrait)
  LocalPanels.shape(side.plate, "ring", "ring", rgb, x0 - c.ring, x1 + c.ring, y, c.portrait + 2 * c.ring)
  local scale = c.portrait / LocalPanels.FACE_DISC
  kit.scale(side.face, 0, scale, scale)
  kit.place(side.face, 0, (x0 + x1) / 2, -y)
  LocalPanels.show(side.face, 0, LocalPanels.DEPTH.face)
  VRFW.face_icon.face(side.face, 0, { handle = panel.handle, chara = panel.chara }, LocalPanels.FACE_MESH, LocalPanels.FACE_SLOT)
  local bx0, bx1 = LocalPanels.span(side, 0, c.badge)
  local by = c.margin_y + c.height - c.badge / 2
  local atlas = VRFW.crc32(LocalPanels.ATLAS)
  LocalPanels.quad(side.plate, "badge", atlas, LocalPanels.BADGE, rgb, bx0, bx1, by, c.badge)
  local name = VRFW.crc32(string.format(LocalPanels.NAME_SPRITE, panel.person))
  LocalPanels.quad(side.plate, "badge_name", atlas, name, { 1, 1, 1 }, bx0, bx1, by, c.badge)
end

-- One row of a list in x0 .. x1: button, name, tension cost, and the cooldown that is left.
function LocalPanels.draw_row(side, x0, x1, y, row)
  local c = LocalPanels.config
  local colour = row.usable and c.text_colour or c.grey_colour
  LocalPanels.shape(side.plate, "slot", "square", LocalPanels.rgb(c.slot_colour), x0, x1, y, c.row_h)
  -- the game's own greyed look of a button tag is its variant 2
  local glyph = row.usable and row.glyph or string.gsub(row.glyph, "<(CMD_[%u%d_]+)>", "<%1|2>")
  LocalPanels.line(side.text, glyph, x0 + c.row_gap, x0 + c.glyph_w, y, c.row_text, colour, "left")
  local right = x1 - c.row_gap
  if row.cost >= 0 then
    LocalPanels.line(side.text, string.format("%d", row.cost), right - c.cost_w, right, y, c.row_text, colour, "right")
    right = right - c.cost_w - c.row_gap
  end
  LocalPanels.line(side.text, row.name, x0 + c.glyph_w, right, y, c.row_text, colour, "left")
  if row.charge < 1000 then
    LocalPanels.shape(side.plate, "fill", "square", LocalPanels.rgb(c.cooldown_colour), x0,
      x0 + (x1 - x0) * math.max(0, row.charge) / 1000, y - (c.row_h - c.cooldown_h) / 2, c.cooldown_h)
  end
end

-- A list under its title, from height `top` down, in x0 .. x1.
function LocalPanels.draw_list(side, x0, x1, top, title, rows)
  local c = LocalPanels.config
  LocalPanels.line(side.text, VRFW.host.text(title), x0, x1, top - c.title_h / 2, c.title_text, c.text_colour, "left")
  for i, row in ipairs(rows) do
    LocalPanels.draw_row(side, x0, x1, top - c.title_h - (i - 1) * (c.row_h + c.row_gap) - c.row_h / 2, row)
  end
end

-- A dot per page at the right end of the techniques' title, the current one lit.
function LocalPanels.draw_pages(side, panel, x1, y)
  local c = LocalPanels.config
  if panel.pages < 2 then
    return
  end
  for page = 0, panel.pages - 1 do
    local x = x1 - (panel.pages - page) * c.dot_step
    local colour = page == panel.page and c.text_colour or c.slot_colour
    LocalPanels.shape(side.plate, "fill", "circle", LocalPanels.rgb(colour), x, x + c.dot, y, c.dot)
  end
end

function LocalPanels.technique_rows(panel)
  local c, rows = LocalPanels.config, {}
  for i, t in ipairs(panel.techniques) do
    local element = t.element >= 1 and t.element <= c.elements and string.format(c.element_glyph, t.element) or ""
    local command = c.row_commands[t.row + 1]
    rows[i] = { glyph = command ~= nil and LocalPanels.command_glyph(command, t.row + 2, panel) or "",
      name = element .. LocalPanels.move_name(t.move), cost = t.cost, usable = t.state == 0, charge = 1000 }
  end
  return rows
end

function LocalPanels.transformation_rows(panel)
  local rows = {}
  for i, t in ipairs(panel.transformations) do
    rows[i] = { glyph = LocalPanels.entry_glyph(t.entry, panel),
      name = LocalPanels.move_name(t.move), cost = t.cost, usable = t.usable == 1, charge = t.charge }
  end
  return rows
end

-- The lists of an open panel over its header: transformations on the outer half, techniques on the inner one; a list
-- alone takes the whole width. Answers the height they add.
function LocalPanels.draw_lists(side, panel)
  local c = LocalPanels.config
  local techniques, transformations = LocalPanels.technique_rows(panel), LocalPanels.transformation_rows(panel)
  local rows = math.max(#techniques, #transformations)
  if rows == 0 then
    return 0
  end
  local extra = c.pad + c.title_h + rows * (c.row_h + c.row_gap)
  local top = c.margin_y + c.height + extra - c.pad
  local first, last, middle = c.pad, c.width - c.pad, c.width / 2
  if #transformations > 0 then
    local x0, x1 = LocalPanels.span(side, first, #techniques > 0 and middle - c.column_gap / 2 or last)
    LocalPanels.draw_list(side, x0, x1, top, "vrfw_local_panel_transformations", transformations)
  end
  if #techniques > 0 then
    local x0, x1 = LocalPanels.span(side, #transformations > 0 and middle + c.column_gap / 2 or first, last)
    LocalPanels.draw_list(side, x0, x1, top, "vrfw_local_panel_techniques", techniques)
    LocalPanels.draw_pages(side, panel, x1, top - c.title_h / 2)
  end
  return extra
end

-- The player's name, their stamina and, while the lists are closed, the button that opens them.
function LocalPanels.draw_header(side, panel)
  local c = LocalPanels.config
  local x0, x1 = LocalPanels.span(side, c.pad * 2 + c.portrait, c.width - c.pad)
  local align = side.sign > 0 and "left" or "right"
  local name = LocalPanels.text_of(VRFW.host.command(VRFW.commands.CHARA_NAME, panel.chara))
  LocalPanels.line(side.text, name, x0, x1, c.margin_y + c.name_y, c.name_text, c.text_colour, align)
  if panel.stamina >= 0 then
    LocalPanels.bar(side, x0, x1, c.margin_y + c.stamina_y, c.stamina_h, panel.stamina, c.stamina_colour)
  end
  if panel.open ~= 1 then
    local hint = VRFW.text_fold.fill_template(VRFW.host.text("vrfw_local_panel_hint"),
      LocalPanels.command_glyph(c.hold_command, 1, panel))
    LocalPanels.line(side.text, hint, x0, x1, c.margin_y + c.hint_y, c.hint_text, c.text_colour, align)
  end
end

-- Four strips round a box, so a translucent back keeps its own colour.
function LocalPanels.draw_border(side, rgb, x0, x1, y, height)
  local b = LocalPanels.config.border
  for _, end_y in ipairs({ y + (height + b) / 2, y - (height + b) / 2 }) do
    LocalPanels.shape(side.plate, "border", "square", rgb, x0 - b, x1 + b, end_y, b)
  end
  for _, left in ipairs({ x0 - b, x1 }) do
    LocalPanels.shape(side.plate, "border", "square", rgb, left, left + b, y, height)
  end
end

function LocalPanels.draw_side(side, panel)
  LocalPanels.used[side.plate], LocalPanels.used[side.text] = 0, 0
  if panel ~= nil then
    local c, rgb = LocalPanels.config, VRFW.local_people.colour(panel.person)
    local height = c.height + (panel.open == 1 and LocalPanels.draw_lists(side, panel) or 0)
    local x0, x1 = LocalPanels.span(side, 0, c.width)
    local y = c.margin_y + height / 2
    LocalPanels.draw_border(side, rgb, x0, x1, y, height)
    LocalPanels.shape(side.plate, "back", "square", LocalPanels.rgb(c.back_colour), x0, x1, y, height, c.back_alpha)
    LocalPanels.draw_portrait(side, panel, rgb)
    LocalPanels.draw_header(side, panel)
  else
    LocalPanels.kit.hide(side.face, 0)
  end
  LocalPanels.hide_rest(side.plate)
  LocalPanels.hide_rest(side.text)
end

-- ---------------------------------------------------------------- the layers

-- A text instance shows its line only: no list row, no second text.
function LocalPanels.dress_text(layer)
  local line = VRFW.screen_kit.TEXT_LINE
  for i = 0, VRFW.host.layers.count(layer) - 1 do
    for _, mesh in ipairs(line.ROW_MESHES) do
      LocalPanels.menu(VRFW.commands.SET_MESH_VISIBLE, layer, VRFW.crc32(mesh), false, i)
    end
    LocalPanels.menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, VRFW.crc32(line.TEXT_OFF), false, i)
    LocalPanels.menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, VRFW.crc32(line.TEXT_ON), true, i)
  end
end

-- Calls fn(layer) for every layer of both sides while it answers true; answers whether every one did.
function LocalPanels.every_layer(fn)
  for _, side in ipairs(LocalPanels.SIDES) do
    for _, kind in ipairs(LocalPanels.LAYERS) do
      if not fn(side[kind]) then
        return false
      end
    end
  end
  return true
end

function LocalPanels.is_open(layer)
  return VRFW.host.layers.open(layer) == true
end

-- Opens every layer; true once all are open and loaded, hidden, with their look.
function LocalPanels.open()
  if not LocalPanels.every_layer(LocalPanels.is_open) then
    LocalPanels.ready, LocalPanels.opening = false, true
    LocalPanels.every_layer(function(layer)
      if not LocalPanels.is_open(layer) then
        LocalPanels.menu(VRFW.commands.OPEN_LAYER_ARRAY, layer)
      end
      return true
    end)
    return false
  end
  if LocalPanels.ready then
    return true
  end
  if not LocalPanels.every_layer(function(layer)
    return LocalPanels.menu(VRFW.commands.IS_LOADING_LAYER, layer) ~= true
  end) then
    return false
  end
  LocalPanels.config = LocalPanels.config or LocalPanels.read_config()
  LocalPanels.kit = LocalPanels.kit or VRFW.screen_kit.new({ log = VRFW.logger.new(LocalPanels.TAG) })
  LocalPanels.kit.reset()
  for _, side in ipairs(LocalPanels.SIDES) do
    LocalPanels.dress_text(side.text)
    VRFW.face_icon.forget(side.face)
  end
  LocalPanels.ready, LocalPanels.opening = true, false
  return true
end

function LocalPanels.listen()
  if LocalPanels.listened then
    return
  end
  LocalPanels.listened = true
  if not VRFW.menu_event.listen(LocalPanels.FEED, LocalPanels.TAG, LocalPanels.heard) then
    VRFW.logger.new(LocalPanels.TAG)("no menu feed reaches this menu: no panels here")
  end
  VRFW.menu_event.on(LocalPanels.TACTICS_EVENT, 0, LocalPanels.TAG, function(open)
    LocalPanels.tactics, LocalPanels.dirty = open, true
  end)
end

-- Hides what is still open; a layer the game closed is left alone.
function LocalPanels.hide_all()
  LocalPanels.dirty = false
  if not LocalPanels.ready then
    LocalPanels.opening = false
    return
  end
  if not LocalPanels.every_layer(LocalPanels.is_open) then
    LocalPanels.ready = false      -- the next panel opens and dresses them again
  end
  for _, side in ipairs(LocalPanels.SIDES) do
    if LocalPanels.is_open(side.plate) and LocalPanels.is_open(side.text) and LocalPanels.is_open(side.face) then
      LocalPanels.draw_side(side, nil)
    end
  end
end

-- One frame: works only between a delivery and its drawing, and when the game closed a layer under a shown panel.
function LocalPanels.step()
  LocalPanels.listen()
  local shown = next(LocalPanels.panels) ~= nil and not LocalPanels.tactics
  if LocalPanels.ready and shown and not LocalPanels.every_layer(LocalPanels.is_open) then
    LocalPanels.ready, LocalPanels.dirty = false, true
  end
  if not LocalPanels.dirty then
    return
  end
  if not shown then
    return LocalPanels.hide_all()
  end
  if not LocalPanels.open() then
    return
  end
  LocalPanels.dirty = false
  for i, side in ipairs(LocalPanels.SIDES) do
    LocalPanels.draw_side(side, LocalPanels.panels[i])
  end
end

-- frame-calls: with panels on screen, whether their six layers are open (kept answers); none without a local
-- multiplayer match. A failure is logged once and the match goes on.
wrap_when_hosted("PostStep", function(retail)
  return function(...)
    local results = table.pack(retail(...))
    local ok, why = pcall(LocalPanels.step)
    if not ok and not LocalPanels.failed then
      LocalPanels.failed = true
      VRFW.logger.new(LocalPanels.TAG)("a frame failed (logged once):", tostring(why))
    end
    return table.unpack(results, 1, results.n)
  end
end, { id = LocalPanels.TAG .. ".PostStep" })
