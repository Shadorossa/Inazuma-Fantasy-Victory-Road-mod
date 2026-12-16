-- vrfw_showroom_menu: the showroom screen (its [[VRFW.MenuScreen]] in Features/MenuEngine/Menus/showroom/menu.toml;
-- docs/framework/showroom.md §4), a «collection in rooms» a mod declares (VRFW.Menu.Showroom): one tab per group of the
-- source's entries, the group cut into rooms of one place per declared place, a detail panel of the focused entry, a
-- filter and sort panel (Y, the list panel with groups) and claims (Accept, X to the next one waiting). The maths are
-- the Rust CMND_VRFW_SHOWROOM_* commands, the declaration and its layout come from Features/Showroom/Scripts/showroom.lua
-- (CMND_VRFW_SHOWROOM_DECL), the entries from the declaration's source command; this script only draws and routes the
-- pad. Every picture is a quad of the plate pool at its own draw priority (the layout's painter's order): a screen art
-- role of the declaration's `art` (a plain shape when nobody declares it) or an entry's sprite.
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

-- The screen's own look: screen art `showroom` (Features/MenuEngine/Menus/ScreenArt/showroom, flat colour sprites no theme recolours); a
-- declaration's `art` screen is drawn over its roles.
local OWN_ART = "showroom"
-- The plain shape of each picture role when no art draws it (its atlas never loaded): the game does not tint the
-- screen's quads (CMND_SET_PRIM_COLOR), so a plain shape shows as drawn, white (docs/framework/screen-art.md).
local WHITE = {1, 1, 1}
local FALLBACK = {
  wall_pool = {"fade", WHITE}, floor_pool = {"circle", WHITE}, light_cone = {"fade", WHITE},
  dot_none = {"circle", WHITE}, dot_earned = {"circle", WHITE}, dot_claim = {"circle", WHITE},
  dot_focus = {"ring", WHITE}, rank_mark = {"circle", WHITE},
}
local FALLBACK_ANY = {"square", WHITE}
-- The role of a plate no art names (a pedestal kind nobody draws).
local ANY_PLATE = "plate"

-- The words of the showroom commands (docs/framework/showroom.md §2), in the panel's order.
local FILTERS = {"all", "earned", "claimable", "locked"}
local SORTS = {"rank", "progress"}
-- The dot states of CMND_VRFW_SHOWROOM_VIEW (0 nothing earned, 1 earned, 2 a claim waits) as art roles.
local DOT_ROLE = {[0] = "dot_none", [1] = "dot_earned", [2] = "dot_claim"}
-- The pad glyphs drawn by the text markup.
local GLYPH = {l1 = "<CMD_FUNCL1>", r1 = "<CMD_FUNCR1>", l2 = "<CMD_FUNCL2>", r2 = "<CMD_FUNCR2>"}

-- The text rows the screen reads (mods/VRFW/Features/Showroom/Texts/showroom.toml); FILTER and SORT take the word after them.
local T = {
  DOOR_PREV = "vrfw_showroom_door_prev", DOOR_NEXT = "vrfw_showroom_door_next",
  DOOR_START = "vrfw_showroom_door_start", DOOR_END = "vrfw_showroom_door_end", PILL = "vrfw_showroom_pill",
  SHOW = "vrfw_showroom_show", FILTER = "vrfw_showroom_filter_", SORT_BY = "vrfw_showroom_sort_by",
  SORT = "vrfw_showroom_sort_", EMPTY = "vrfw_showroom_empty", CLAIM = "vrfw_showroom_claim",
  CLAIM_ALL = "vrfw_showroom_claim_all", UNCLAIMED = "vrfw_showroom_unclaimed", ON_WAY = "vrfw_showroom_on_way",
  RANK = "vrfw_showroom_rank", PERCENT = "vrfw_showroom_percent", NEXT = "vrfw_showroom_next",
  BADGE = "vrfw_showroom_badge", HINT_BACK = "vrfw_showroom_hint_back", HINT_ROOM = "vrfw_showroom_hint_room",
  HINT_FILTER = "vrfw_showroom_hint_filter", HINT_NEXT = "vrfw_showroom_hint_next",
  HINT_CLAIM = "vrfw_showroom_hint_claim", LEGEND_EARNED = "vrfw_showroom_legend_earned",
  LEGEND_CLAIM = "vrfw_showroom_legend_claim", LEGEND_LOCKED = "vrfw_showroom_legend_locked",
}

-- The tables of the merged layout the screen draws with: a layout that lacks one is not shown.
local LAYOUT_TABLES = {"priority", "background", "hall", "text", "name", "door", "tabs", "summary", "panel", "hints",
  "fit", "sprite", "room", "pedestal"}
-- The numbers of [config.showroom] the screen needs.
local SCREEN_NUMBERS = {"plate_pool", "text_pool", "icon_pool", "card_pool", "text_node_x", "text_box_w", "text_box_margin", "char_w"}

local S = {
  N = nil,                 -- the layer, node, command and key hashes, made in OnInit
  D = nil,                 -- the declaration (CMND_VRFW_SHOWROOM_DECL)
  L = nil, C = nil,        -- its merged layout and the screen's settings ([config.showroom])
  src = nil,               -- the source's answer: groups, items, colours
  art = {},                -- the declared roles of the declaration's art
  group = 1, filter = "all", sort = "rank", room = 1, place = 1,
  view = nil,              -- the room's view: rooms, room, entries, dots, counts
  tabs = {}, summary = {}, -- the tab counts and the collector summary
  on_way = {},             -- entry key -> true: claimed in this visit (its reward is paid on a later menu)
  missing = {},            -- sprites already logged as missing
  used = {plate = 0, text = 0, icon = 0, card = 0, plate_was = 0, text_was = 0, icon_was = 0, card_was = 0},
  card_wait = false,       -- a reward card whose card layer was not open yet at the last drawing
  zones = {},              -- the pointer zones of the last drawing, in drawing order (Zone)
  texts = {},
  widths = {},             -- text piece -> its width at text scale 1 as the game measured it (PieceWidth)
  space = nil,             -- a space's width at text scale 1 (SpaceWidth)
  ready = false, closing = nil, lost = false, scene = false, top = false, task = nil,
}
local Kit, Ptr, Log = nil, nil, nil

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function Command(cmd, ...)
  return VRFW.host.command(cmd, ...)
end

local function Sound(name)
  Command(VRFW.commands.SND_PLAY_SE, VRFW.crc32(tostring(name)))
end

local function Refused()
  Sound(S.C.sound_refused)
end

-- A value of the source as text: a text id (number), a literal, or { id, args }; {1}, {2}... filled from the arguments
-- (a table's from its `args` list).
local function Str(v, ...)
  if type(v) == "table" then
    return Str(v.id, table.unpack(v.args or {}))
  end
  local s = ""
  if type(v) == "number" and v ~= 0 then
    s = S.texts[v]
    if s == nil then
      s = Command(VRFW.commands.TEXT_GET, v)
      s = type(s) == "string" and s or ""
      S.texts[v] = s
    end
  elseif type(v) == "string" then
    s = v
  end
  return VRFW.text_fold.fill_template(s, ...)
end

-- Text row `key` (a text key) with {1}, {2}... filled from the arguments; "" for no key.
local function Text(key, ...)
  if type(key) ~= "string" or key == "" then
    return ""
  end
  return Str(VRFW.crc32(key), ...)
end

-- A colour [r, g, b] (0 to 255) as the game's text colour 0xRRGGBB; the layout's text colour when `c` is none.
local function TextColour(c)
  if type(c) ~= "table" then
    c = S.L.text
  end
  local function byte(v)
    return math.max(0, math.min(255, math.floor(tonumber(v) or 255)))
  end
  return byte(c[1]) * 65536 + byte(c[2]) * 256 + byte(c[3])
end

-- The draw priority of layout layer `name`, raised by the place row `row` (1 = the first row).
local function Prio(name, row)
  local P = S.L.priority
  return (tonumber(P[name]) or 600) + ((row or 1) - 1) * (tonumber(P.row_step) or 0)
end

-- True when `list` holds `value`.
local function Listed(list, value)
  for _, v in ipairs(list) do
    if v == value then return true end
  end
  return false
end

-- The numbers of a comma separated text such as "1,2,3".
local function Numbers(s)
  local out = {}
  for x in tostring(s or ""):gmatch("[^,]+") do
    out[#out + 1] = tonumber(x) or 0
  end
  return out
end

-- Draws the next plate of the pool: picture role `role` centred on (cx, cy), w x h, at draw priority `prio`; a role no
-- art names is the art's ANY_PLATE; `o.alpha` is its opacity, `o.flip` mirrors it.
local function Plate(role, cx, cy, w, h, prio, o)
  local N, idx = S.N, S.used.plate
  if idx >= S.C.plate_pool then
    return
  end
  o = o or {}
  S.used.plate = idx + 1
  if S.art[role] == nil and FALLBACK[role] == nil and S.art[ANY_PLATE] ~= nil then
    role = ANY_PLATE
  end
  Kit.art_quad(N.plate, idx, role, cx, cy, o.flip and -w or w, h)
  Kit.set(N.plate, idx, "prio", VRFW.screen_kit.C.SET_PRIO, N.plate, idx, prio, true)
  Kit.set(N.plate, idx, "a", VRFW.screen_kit.C.ALPHA, N.plate, idx, 0, o.alpha or 1)
end

-- Draws a frame of role `role` `t` px thick along the inside of the box of left `x`, top `y`, `w` x `h`: four plates
-- (a stretched frame sprite would thicken its sides unevenly).
local function Outline(role, x, y, w, h, t, prio)
  Plate(role, x + w / 2, y + t / 2, w, t, prio)
  Plate(role, x + w / 2, y + h - t / 2, w, t, prio)
  Plate(role, x + t / 2, y + h / 2, t, h - 2 * t, prio)
  Plate(role, x + w - t / 2, y + h / 2, t, h - 2 * t, prio)
end

-- Logs once that picture `what` (sprite `sprite` of atlas `atlas`) is missing.
local function Missing(what, sprite, atlas)
  if not S.missing[sprite] then
    S.missing[sprite] = true
    Log("no sprite for", tostring(what), "(" .. tostring(sprite), "of", tostring(atlas) .. ")")
  end
end

-- Draws sprite `sprite` of atlas `atlas` centred on (cx, cy), w x h, at priority `prio` and opacity `alpha` (1 when
-- nil); answers false while the atlas
-- loads (Step draws again once it is in) or when the sprite is missing (`what` names it in the log).
local function Sprite(atlas, sprite, cx, cy, w, h, prio, what, alpha)
  local N, idx = S.N, S.used.plate
  if idx >= S.C.plate_pool then
    return false
  end
  local tex = Kit.texture(atlas)
  if tex == false then
    return false
  end
  if tex == nil then
    Missing(what, sprite, atlas)
    return false
  end
  S.used.plate = idx + 1
  if Kit.textured_quad(N.plate, idx, tex, VRFW.crc32(sprite), cx, cy, w, h) == false then
    Missing(what, sprite, atlas)
  end
  Kit.colour(N.plate, idx, WHITE)
  Kit.set(N.plate, idx, "prio", VRFW.screen_kit.C.SET_PRIO, N.plate, idx, prio, true)
  Kit.set(N.plate, idx, "a", VRFW.screen_kit.C.ALPHA, N.plate, idx, 0, alpha or 1)
  return true
end

-- The width at text scale 1 of one piece of text (a word or a character), as the game measures it on the next free
-- text instance, kept for the visit; its units when the game does not measure it. Only pieces are measured: the game
-- answers a text wider than the node's box with the width of the lines it breaks it into, never more than the box.
local function PieceWidth(text)
  local w = S.widths[text]
  if w == nil then
    local N = S.N
    local idx = math.min(S.used.text, S.C.text_pool - 1)
    Kit.scale(N.text, idx, 1, 1)
    w = VRFW.text_fold.measure(N.text, idx, N.text_on, text) or VRFW.text_fold.units(text) * S.C.char_w
    S.widths[text] = w
  end
  return w
end

-- The width at text scale 1 of a space between two words (measured once a visit).
local function SpaceWidth()
  if S.space == nil then
    S.space = math.max(1, PieceWidth("x x") - PieceWidth("xx"))
  end
  return S.space
end

-- The widest run one text node draws at text scale 1 without breaking it again ([config.showroom] text_box_w less
-- text_box_margin).
local function Box()
  return S.C.text_box_w - S.C.text_box_margin
end

-- `text` broken into lines at most `room` px wide at text scale 1 (VRFW.text_fold.measured_lines, measured pieces).
local function Measured(text, room)
  return VRFW.text_fold.measured_lines(text, room, {width = PieceWidth, space = SpaceWidth(), box = Box()})
end

-- The drawn width of `text` at `scale`: the measured widths of its pieces and spaces.
local function Width(text, scale)
  local w = 0
  for _, line in ipairs(Measured(text, math.huge)) do
    w = w + line.w
  end
  return w * scale
end

-- Draws the next text line of the pool at `scale` and priority `prio`, its middle at y and, by `align`, its left edge
-- ("left", the default), its centre ("centre") or its right edge ("right") at x; in colour `colour` ([r, g, b]), else the
-- layout's text colour (every line has its colour set: the font's own colour follows the interface theme).
local function Line(text, x, y, scale, prio, align, colour)
  if text == nil or text == "" then
    return
  end
  local N, idx = S.N, S.used.text
  if idx >= S.C.text_pool then
    return
  end
  S.used.text = idx + 1
  local left = x
  if align == "centre" or align == "right" then
    local w = Width(text, scale)
    left = align == "centre" and x - w / 2 or x - w
  end
  Kit.show(N.text, idx)
  Kit.scale(N.text, idx, scale, scale)
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, N.text, N.text_on, text, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, N.text, N.text_on, true, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, N.text, N.text_off, false, idx)
  Kit.set(N.text, idx, "colour", VRFW.commands.TEXT_COLOUR, N.text, idx, N.text_on, true, VRFW.text_colour(TextColour(colour)))
  Kit.set(N.text, idx, "prio", VRFW.screen_kit.C.SET_PRIO, N.text, idx, prio, true)
  Kit.place(N.text, idx, left - S.C.text_node_x * scale, y)
end

-- The width a line drawn by one text node may take at `scale` in a room `w` px wide: never more than the node's own
-- box (Box() at text scale 1, scaled with the line), since the game breaks a wider line again inside the node and draws
-- its extra line over the next one.
local function Room(w, scale)
  return math.min(w, Box() * scale)
end

-- `text` cut into measured lines (Measured) of at most Room(w) at `scale`.
local function Wrap(text, w, scale)
  return Measured(text, Room(w, scale) / scale)
end

-- True when `lines` (Wrap) are at most `most` lines, none wider than Room(w) at `scale` (a closing mark kept at a
-- line's end can make it wider).
local function Fits(lines, most, w, scale)
  if #lines > most then
    return false
  end
  local room = Room(w, scale) / scale
  for _, line in ipairs(lines) do
    if line.w > room then
      return false
    end
  end
  return true
end

-- `text` cut with an ellipsis to at most `room` px at text scale 1 (never inside a markup piece).
local function Cut(text, room)
  local units, out = VRFW.text_fold.units(text), text
  while units > 1 and Width(out, 1) > room do
    units = units - 1
    out = VRFW.text_fold.cut(text, units)
  end
  return out
end

-- Two line texts joined again: a space between them unless one side is Japanese or Chinese.
local function Join(a, b)
  local left, right = VRFW.text_fold.chars(a), VRFW.text_fold.chars(b)
  local function wide(ch)
    return ch ~= nil and VRFW.text_fold.units(ch) > 1
  end
  return a .. ((a == "" or wide(left[#left]) or wide(right[1])) and "" or " ") .. b
end

-- `text` in at most `lines` lines `w` px wide (`lines` a number, or a function of the scale answering one):
-- shrunk from `scale` by layout.fit.step down to `min_scale`; still too long, the last line holds the rest cut with an
-- ellipsis. Answers the line texts and the scale.
local function Fit(text, w, scale, min_scale, lines)
  local s, step = scale, S.L.fit.step
  local function most_lines(at)
    return type(lines) == "function" and lines(at) or lines
  end
  local measured
  while true do
    measured = Wrap(text, w, s)
    if Fits(measured, most_lines(s), w, s) then
      local out = {}
      for i, line in ipairs(measured) do
        out[i] = VRFW.text_fold.line_text(line)
      end
      return out, s
    end
    if s - step < min_scale then
      break
    end
    s = s - step
  end
  local most, room, out = math.max(1, most_lines(s)), Room(w, s) / s, {}
  for i, line in ipairs(measured) do
    local t = VRFW.text_fold.line_text(line)
    if i <= most then
      out[i] = t
    else
      out[most] = Join(out[most], t)
    end
  end
  for i, t in ipairs(out) do
    out[i] = Cut(t, room)
  end
  return out, s
end

-- `text` drawn in `lines` (Fit) centred on (x, y), `line` px apart.
local function Lines(list, x, y, scale, line, prio, align)
  local first = y - (#list - 1) * line / 2
  for i, s in ipairs(list) do
    Line(s, x, first + (i - 1) * line, scale, prio, align)
  end
end

-- Draws `text` as one line at most `w` px wide (Fit: shrunk down to layout.fit.shrink of `scale`, then cut) with
-- Line's `x`, `y`, `prio` and `align`; answers the drawn width.
local function FitLine(text, x, y, w, scale, prio, align)
  local list, s = Fit(text, w, scale, scale * S.L.fit.shrink, 1)
  if list[1] == nil then
    return 0
  end
  Line(list[1], x, y, s, prio, align)
  return Width(list[1], s)
end

-- A pointer zone `id` over the box of left `x`, top `y`, `w` x `h` (screen px); a later zone lies over an earlier one.
local function Zone(id, x, y, w, h)
  S.zones[#S.zones + 1] = {x, y, w, h, id = id}
end

-- The sprite name of model `model` (`<mod>.<name>`): its name and the declaration's sprite suffix.
local function SpriteName(model)
  local name = tostring(model or ""):match("^[^.]+%.(.+)$") or tostring(model or "")
  return name .. S.D.sprite_suffix
end

-- The atlas of sprite `sprite` by the declaration's pattern `pattern` ({sprite} = the sprite's name).
local function AtlasOf(pattern, sprite)
  return (tostring(pattern):gsub("{sprite}", function() return sprite end))
end

-- The figure picture of entry `item`: its atlas and sprite (a black silhouette until it is earned).
local function FigureOf(item)
  local colour = SpriteName(item.figure)
  return AtlasOf(S.D.figure_atlas, colour), item.earned and colour or (colour .. S.D.dark_suffix)
end

-- Draws entry `item`'s base and figure at scale `k` with the base's disk bottom at (x, foot), the base at priority
-- `prio_base` and the figure at `prio_figure`; answers the y of the figure's head (the frame and the badge go above it).
local function Trophy(item, x, foot, k, prio_base, prio_figure)
  local sp = S.L.sprite
  local base = SpriteName(item.base)
  local bw, bh = sp.base[1] * k, sp.base[2] * k
  local left, top = x - sp.base_anchor[1] * k, foot - sp.base_bottom * k
  Sprite(AtlasOf(S.D.base_atlas, base), base, left + bw / 2, top + bh / 2, bw, bh, prio_base, item.base)
  local ground = top + sp.base_anchor[2] * k
  local fw, fh = sp.figure[1] * k, sp.figure[2] * k
  local fl, ft = x - sp.figure_anchor[1] * k, ground - sp.figure_anchor[2] * k
  local atlas, sprite = FigureOf(item)
  Sprite(atlas, sprite, fl + fw / 2, ft + fh / 2, fw, fh, prio_figure, item.figure)
  return ground - (sp.figure_anchor[2] - sp.figure_top) * k
end

-- The entry of place `p` of the room shown, or nil.
local function ItemAt(p)
  local n = S.view ~= nil and S.view.entries[p] or nil
  return n ~= nil and S.src.items[n] or nil
end

local function Focused()
  return ItemAt(S.place)
end

-- True when entry `item`'s reward waits for a claim this screen can make.
local function Claimable(item)
  return item ~= nil and item.claimable == true and not S.on_way[item.key] and S.D.claim ~= ""
end

-- The hall's box: its left, top, width and height.
local function Hall()
  local b = S.L.hall.box
  return b[1], b[2], b[3], b[4]
end

-- The room's lights behind place `pl` (pedestal kind `kind`): the wall's pool, the floor's pool and the light cone.
local function DrawLights(pl, kind)
  local room = S.L.room
  local _, hy = Hall()
  if kind.wall_pool == true then
    Plate("wall_pool", pl.x, hy + room.wall_pool[1], room.wall_pool[2], room.wall_pool[3], Prio("pool"))
  end
  Plate("floor_pool", pl.x, pl.y - kind.floor_pool_dy, room.floor_pool[1], room.floor_pool[2], Prio("pool"))
  local top, bottom = hy + room.cone_top, pl.y + kind.cone_dy
  Plate("light_cone", pl.x, (top + bottom) / 2, room.cone[1], bottom - top, Prio("cone"))
end

-- The name engraved on a pedestal, centred name_dy px above the place's point in a box name_w wide.
local function DrawName(item, pl, kind, row)
  local L = S.L.name
  local list, scale = Fit(Str(item.title), kind.name_w, L.scale, L.min_scale, L.lines)
  Lines(list, pl.x, pl.y - kind.name_dy, scale, L.line, Prio("name", row), "centre")
end

-- The focus frame around a trophy whose figure's head is at `head` and whose base's disk bottom is at `foot`.
local function DrawFrame(x, head, foot)
  local room = S.L.room
  local top, bottom = head - room.frame_pad[1], foot + room.frame_pad[2]
  local k = (bottom - top) / room.frame[2]
  Plate("focus_frame", x, (top + bottom) / 2, room.frame[1] * math.max(1, k), bottom - top, Prio("focus"))
end

-- The badge of a place whose claim waits, above the figure's head.
local function DrawBadge(x, head)
  local room = S.L.room
  local cy = head - room.badge_dy + room.badge[2] / 2
  Plate("claim_badge", x, cy, room.badge[1], room.badge[2], Prio("badge"))
  FitLine(Text(T.BADGE), x, cy, room.badge[1], S.L.badge_scale, Prio("badge_text"), "centre")
end

-- Place `p` of the room: its pedestal, and with an entry its lights, name, base, figure, frame and badge.
local function DrawPlace(p, pl)
  local kind = S.L.pedestal[pl.pedestal]
  local row = math.max(1, math.floor(tonumber(pl.row) or 1))
  local item = ItemAt(p)
  local foot = pl.y - kind.lift
  local pw, ph = kind.size[1], kind.size[2]
  Plate("pedestal_" .. pl.pedestal, pl.x - kind.stand[1] + pw / 2, foot - kind.stand[2] + ph / 2, pw, ph,
    Prio("pedestal", row))
  if item == nil then
    return
  end
  DrawLights(pl, kind)
  DrawName(item, pl, kind, row)
  local head = Trophy(item, pl.x, foot, pl.scale, Prio("base", row), Prio("figure", row))
  local top = head - S.L.room.frame_pad[1]
  Zone("place" .. p, pl.x - kind.stand[1], top, pw, foot - kind.stand[2] + ph - top)
  if p == S.place then
    DrawFrame(pl.x, head, foot)
  end
  if Claimable(item) then
    DrawBadge(pl.x, head)
  end
end

-- A doorway on `side` (-1 left, 1 right; the right one mirrored), lit or dark, with its plaque `label` and its glyph;
-- its pointer zone `id` covers the lit doorway's box from the glyph down.
local function DrawDoor(side, lit, label, glyph, id)
  local room = S.L.room
  local hx, hy, hw = Hall()
  local b = lit and room.door_lit or room.door_dark
  local x = side < 0 and b[1] or (hw - b[1] - b[3])
  Plate(lit and "door_lit" or "door_dark", hx + x + b[3] / 2, hy + b[2] + b[4] / 2, b[3], b[4], Prio("door"),
    {flip = side > 0})
  local q = room.plaque
  local qx = side < 0 and q[1] or (hw - q[1] - q[3])
  local cx, cy = hx + qx + q[3] / 2, hy + q[2] + q[4] / 2
  Plate(lit and "plaque_lit" or "plaque_dark", cx, cy, q[3], q[4], Prio("door"))
  FitLine(label, cx, cy, q[3], S.L.door.plaque_scale, Prio("door_text"), "centre")
  Line(glyph, cx, hy + q[2] + room.glyph_dy, S.L.door.glyph_scale, Prio("door_text"), "centre")
  local z = room.door_lit
  local zx, top = side < 0 and z[1] or (hw - z[1] - z[3]), math.min(z[2], q[2] + room.glyph_dy)
  Zone(id, hx + zx, hy + top, z[3], z[2] + z[4] - top)
end

-- The ground, the hall's box and edge, the room's wall and floor, its places and its two doorways.
local function DrawRoom()
  local L, room = S.L, S.L.room
  local hx, hy, hw, hh = Hall()
  local bg = L.background
  Plate("background", bg[1] + bg[3] / 2, bg[2] + bg[4] / 2, bg[3], bg[4], Prio("background"))
  local e = L.hall.edge
  Plate("hall_edge", hx + hw / 2, hy + hh / 2, hw + 2 * e, hh + 2 * e, Prio("hall"))
  for _, piece in ipairs({"wall", "floor"}) do
    local b = room[piece]
    Plate(piece, hx + b[1] + b[3] / 2, hy + b[2] + b[4] / 2, b[3], b[4], Prio("room"))
  end
  for p, pl in ipairs(S.D.place) do
    DrawPlace(p, pl)
  end
  local v = S.view
  DrawDoor(-1, v.room > 1, v.room > 1 and Text(T.DOOR_PREV, v.room - 1) or Text(T.DOOR_START), GLYPH.l1,
    "door_prev")
  DrawDoor(1, v.room < v.rooms, v.room < v.rooms and Text(T.DOOR_NEXT, v.room + 1) or Text(T.DOOR_END), GLYPH.r1,
    "door_next")
  if #v.entries == 0 then
    Line(Text(T.EMPTY), hx + hw / 2, hy + hh / 2, L.hall.empty_scale, Prio("hall_text"), "centre")
  end
end

-- The filter pill at the right of the hall's header (as wide as its text); answers its left edge.
local function DrawPill(cy)
  local P = S.L.hall.pill
  local hx, hy, hw = Hall()
  local text = Text(T.PILL, Text(T.FILTER .. S.filter), Text(T.SORT .. S.sort))
  local drawn = math.max(Width(text, P.scale), VRFW.text_fold.units(text) * S.C.char_w * P.scale)
  local w = math.min(drawn, P.w) + 2 * P.text_dx
  local left = hx + hw - P.right - w
  Plate("pill", left + w / 2, hy + P.y + P.h / 2, w, P.h, Prio("hall_text"))
  FitLine(text, left + P.text_dx, cy, P.w, P.scale, Prio("hall_text"))
  Zone("pill", left, hy + P.y, w, P.h)
  return left
end

-- One dot per room from `x` (the focused one larger and ringed), each a pointer zone; nothing when they do not fit
-- before `right`, the rooms outnumber dots.max or there is a single room.
local function DrawDots(x, cy, right)
  local D, v = S.L.hall.dots, S.view
  if v.rooms < 2 or v.rooms > D.max or x + v.rooms * D.step > right then
    return
  end
  for r = 1, v.rooms do
    local cx = x + (r - 0.5) * D.step
    local size = r == v.room and D.focus or D.size
    Plate(DOT_ROLE[v.dots[r] or 0] or DOT_ROLE[0], cx, cy, size, size, Prio("hall_text"))
    if r == v.room then
      Plate("dot_focus", cx, cy, size + D.ring, size + D.ring, Prio("hall_text"))
    end
    Zone("dot" .. r, cx - D.step / 2, cy - S.L.hall.header_h / 2, D.step, S.L.hall.header_h)
  end
end

-- The hall's header band: the room dots from dots_x (only with more than one room; the doorways name the rooms) and the
-- filter pill at the right.
local function DrawHallHeader()
  local H = S.L.hall
  local hx, hy, hw = Hall()
  local cy = hy + H.header_h / 2
  Plate("hall_header", hx + hw / 2, cy, hw, H.header_h, Prio("hall_header"), {alpha = H.header_alpha})
  local right = DrawPill(cy) - H.gap
  DrawDots(hx + H.dots_x, cy, right)
end

-- The first tab shown when the groups outnumber the row's room (the open one kept in view).
local function FirstTab(count, most)
  if count <= most then
    return 1
  end
  return math.max(1, math.min(S.group - math.floor(most / 2), count - most + 1))
end

-- One tab, an icon of the header bar's centre: the group's icon with «earned/total» beside it and its name small under
-- them, the pair centred in the tab; the open tab is outlined, the others dimmed. Fitted to the tab's width.
local function DrawTab(g, x0, w)
  local Tb = S.L.tabs
  local cx = x0 + w / 2
  local group, count = S.src.groups[g] or {}, S.tabs[g] or {0, 0}
  local open = g == S.group
  if open then
    Outline("tab_focus", x0, Tb.y, w, Tb.h, Tb.outline, Prio("tab_part"))
  end
  local counted = string.format("%d/%d", count[1], count[2])
  local room = w - 2 * Tb.pad
  local cw = math.min(math.max(Width(counted, Tb.count_scale),
    VRFW.text_fold.units(counted) * S.C.char_w * Tb.count_scale), room - Tb.icon - Tb.icon_gap)
  local left = cx - (Tb.icon + Tb.icon_gap + cw) / 2
  local alpha = open and 1 or Tb.off_alpha
  if type(group.icon_atlas) == "string" and group.icon_atlas ~= "" then
    Sprite(group.icon_atlas, group.icon_sprite, left + Tb.icon / 2, Tb.y + Tb.icon_y, Tb.icon, Tb.icon,
      Prio("tab_part"), group.icon_sprite, alpha)
  end
  FitLine(counted, left + Tb.icon + Tb.icon_gap, Tb.y + Tb.icon_y, cw, Tb.count_scale, Prio("tab_text"))
  FitLine(Str(group.label), cx, Tb.y + Tb.name_y, room, Tb.name_scale, Prio("tab_text"), "centre")
  Zone("tab" .. g, x0, Tb.y, w, Tb.h)
end

-- The tab row in the header bar, centred on the screen: L2, the tabs (at most tabs.max, the open one in view; the row at
-- most tabs.row_w wide), R2.
local function DrawTabs()
  local Tb = S.L.tabs
  local count = #S.src.groups
  local shown = math.min(count, Tb.max)
  if shown == 0 then
    return
  end
  local w = math.min(Tb.w, (Tb.row_w + Tb.gap) / shown - Tb.gap)
  local row = shown * w + (shown - 1) * Tb.gap
  local first = FirstTab(count, Tb.max)
  local left = Tb.centre_x - row / 2
  for i = 0, shown - 1 do
    DrawTab(first + i, left + i * (w + Tb.gap), w)
  end
  local half = Tb.h / 2
  for _, g in ipairs({{"l2", left - Tb.glyph_dx}, {"r2", left + row + Tb.glyph_dx}}) do
    Line(GLYPH[g[1]], g[2], Tb.y + half, Tb.glyph_scale, Prio("tab_text"), "centre")
    Zone(g[1], g[2] - half, Tb.y, Tb.h, Tb.h)
  end
end

-- A grade letter in its colour (the source's colours) on the grade disc, centred on (cx, cy).
local function DrawLetter(letter, cx, cy, size, scale, prio)
  if letter == nil or letter == "" then
    return
  end
  Plate("rank_mark", cx, cy, size, size, prio)
  Line(letter, cx, cy, scale, prio + 1, "centre", (S.src.colours or {})[letter])
end

-- The collector summary, one piece after the other `gap` apart: the share earned, «Rank», the collector rank's letter
-- and what the next rank needs (fitted to the box).
local function DrawSummary()
  local Sm, box, s = S.L.summary, S.L.summary.box, S.summary
  local cy = box[2] + box[4] / 2
  Plate("summary", box[1] + box[3] / 2, cy, box[3], box[4], Prio("tabs"))
  local x = box[1] + Sm.percent.dx
  local percent, rank = Text(T.PERCENT, s.percent or 0), Text(T.RANK)
  Line(percent, x, cy, Sm.percent.scale, Prio("tab_text"))
  x = x + Width(percent, Sm.percent.scale) + Sm.gap
  Line(rank, x, cy, Sm.rank.scale, Prio("tab_text"))
  x = x + Width(rank, Sm.rank.scale) + Sm.gap
  DrawLetter(s.letter, x + Sm.letter.size / 2, cy, Sm.letter.size, Sm.letter.scale, Prio("tab_part"))
  x = x + Sm.letter.size + Sm.gap
  if s.next ~= nil and s.next ~= "" then
    FitLine(Text(T.NEXT, s.next, s.need or 0), x, cy, box[1] + box[3] - Sm.percent.dx - x, Sm.next.scale,
      Prio("tab_text"))
  end
end

-- The panel's line of when the entry was earned and whether its reward waits or is on its way.
local function EarnedLine(item)
  if not item.earned then
    return ""
  end
  local s = Str(item.earned_on)
  local extra = S.on_way[item.key] and Text(T.ON_WAY) or (Claimable(item) and Text(T.UNCLAIMED) or "")
  if extra ~= "" then
    s = s ~= "" and (s .. " · " .. extra) or extra
  end
  return s
end

-- The panel's progress at the top of the panel (layout progress.y): its label, «done / goal» at the right and the bar
-- bar.dy below them; nothing for an entry without one.
local function DrawProgress(item)
  local Pn, pr = S.L.panel, item.progress
  if type(pr) ~= "table" then
    return
  end
  local goal = math.max(0, tonumber(pr.goal) or 0)
  local done = math.min(goal, math.max(0, tonumber(pr.done) or 0))
  local P = Pn.progress
  local counted = string.format("%d / %d", done, goal)
  Line(counted, P.right, P.y, P.scale, Prio("panel_text"), "right")
  FitLine(Str(pr.label), P.x, P.y, P.right - P.x - Width(counted, P.scale) - P.gap, P.scale, Prio("panel_text"))
  local b = Pn.bar
  local by, bw = P.y + b.dy, P.right - P.x
  Plate("progress_track", P.x + bw / 2, by, bw, b.h, Prio("panel_part"))
  if goal > 0 and done > 0 then
    local w = bw * done / goal
    Plate("progress_fill", P.x + w / 2, by, w, b.h, Prio("panel_text"))
  end
end

-- True when instance `idx` of `layer` is built and open (a card sent to it before is lost).
local function Built(layer, idx)
  return Menu(VRFW.commands.IS_EXIST_LAYER, layer) == true and Menu(VRFW.commands.IS_OPEN_LAYER, layer, idx) == true
end

-- The size in layout px at scale 1 of reward card instance `idx`: the card surface's card (a mod's card layout gives
-- its own size, BasicQOL's small card), else the game's own card (VRFW.card_layout.card_size).
local function CardSize(idx)
  return VRFW.card_layout.card_size(S.N.card, idx)
end

-- Draws player card `c` ({ card = chara param id }) on reward card instance `idx` at `scale` centred on (x, y): the card
-- of the card surface card_view (VRFW.player_card.draw) in the rarity the card is saved with, so the card styles give
-- it its own look (a Moment card its Moment face); no level (a reward is not owned yet) and no name line. While the
-- card layer is not built and open nothing is sent to it and Step draws again.
local function Card(c, idx, x, y, scale)
  local N = S.N
  if not Built(N.card, idx) then
    S.card_wait = true
    return
  end
  local param = tonumber(c.card) or 0
  Kit.show(N.card, idx)
  local drawn = VRFW.player_card.draw(N.card, idx, param, x, y, 0, {scale = scale, name = false,
    rarity = VRFW.card_style.card_rarity({param = param}), priority = Prio("panel_text")})
  Kit.forget(N.card, idx, "pos")    -- the card module placed it: the kit's off-screen place is no longer current
  if not drawn then
    Kit.hide_off_screen(N.card, idx)
  end
end

-- The panel's rewards at the bottom of the panel, at fixed places whatever the text above (layout rewards): the label
-- at y, then one row from x, its middle at row_y and `gap` between its pieces: each player card it gives (the card
-- surface's card, card_h high at its own width), then each item's own icon (the game's item icon of its id, of the game
-- or of any mod: Kit.item_icon) with «x<amount>» centred under it, each item item_w wide or as wide as its measured
-- amount when that is wider (two amounts never touch); a row wider than right - x is drawn smaller to fit.
local function DrawRewards(item)
  local R, list = S.L.panel.rewards, item.rewards
  if type(list) ~= "table" then
    return
  end
  local cards, items, natural = {}, {}, 0
  for _, c in ipairs(type(list.cards) == "table" and list.cards or {}) do
    local idx = #cards
    local w, h = CardSize(idx)
    if idx < S.C.card_pool and w ~= nil then
      cards[idx + 1] = {c = c, idx = idx, scale = R.card_h / h, w = w * R.card_h / h}
      natural = natural + cards[idx + 1].w
    end
  end
  for _, r in ipairs(list) do
    if type(r.item) == "number" and #items < S.C.icon_pool then
      local amount = string.format("x%d", tonumber(r.count) or 0)
      local w = math.max(R.item_w, Width(amount, R.amount_scale))
      items[#items + 1] = {item = r.item, amount = amount, w = w}
      natural = natural + w
    end
  end
  local slots = #cards + #items
  if slots == 0 then
    return
  end
  Line(Str(list.label), R.x, R.y, R.scale, Prio("panel_text"))
  natural = natural + (slots - 1) * R.gap
  local k = math.min(1, (R.right - R.x) / natural)
  local x = R.x
  for _, one in ipairs(cards) do
    Card(one.c, one.idx, x + one.w * k / 2, R.row_y, one.scale * k)
    S.used.card = one.idx + 1
    x = x + (one.w + R.gap) * k
  end
  local layer = S.N.icon
  for i, r in ipairs(items) do
    local cx, size = x + r.w * k / 2, R.icon * k
    Kit.item_icon(layer, i - 1, r.item, cx, R.row_y + R.icon_dy * k, size, size)
    Kit.set(layer, i - 1, "prio", VRFW.screen_kit.C.SET_PRIO, layer, i - 1, Prio("panel_part"), true)
    S.used.icon = i
    Line(r.amount, cx, R.row_y + R.amount_dy * k, R.amount_scale * k, Prio("panel_text"), "centre")
    x = x + (r.w + R.gap) * k
  end
end

-- The panel's claim button (while the focused entry's claim waits) and the «claim all» line (while any waits), each a
-- pointer zone.
local function DrawClaims(item)
  local Pn = S.L.panel
  if Claimable(item) then
    local b = Pn.button.box
    Plate("button", b[1] + b[3] / 2, b[2] + b[4] / 2, b[3], b[4], Prio("panel_part"))
    FitLine(Text(T.CLAIM), b[1] + b[3] / 2, b[2] + b[4] / 2, b[3], Pn.button.scale, Prio("panel_text"), "centre")
    Zone("claim", b[1], b[2], b[3], b[4])
  end
  local claims = tonumber(S.summary.claims) or 0
  if claims > 0 and S.D.claim_all ~= "" then
    local A = Pn.claim_all
    local w = FitLine(Text(T.CLAIM_ALL, claims), A.x, A.y, Pn.info.w, A.scale, Prio("panel_text"), "centre")
    Zone("claim_all", A.x - w / 2, A.y - A.h / 2, w, A.h)
  end
end

-- The rows the panel's text box holds at scale `s`: from info.y, the middle of the last one at most at info.last_y,
-- the spacing shrunk with the scale.
local function InfoRows(s)
  local I = S.L.panel.info
  return 1 + math.floor((I.last_y - I.y) / (I.line * s / I.scale))
end

-- `lines` (measured lines) kept to `rows`: the last row ends with an ellipsis and holds no run past `room` (text scale
-- 1 px), its first run kept.
local function CutRows(lines, rows, room)
  if #lines <= rows then
    return lines
  end
  local last, ellipsis = lines[rows], PieceWidth("…")
  while #last.runs > 1 and last.w + ellipsis > room do
    local r = table.remove(last.runs)
    last.w = last.w - r.w - (r.space and SpaceWidth() or 0)
  end
  last.runs[#last.runs + 1] = {text = "…", w = ellipsis, space = false}
  last.w = last.w + ellipsis
  local out = {}
  for i = 1, rows do
    out[i] = lines[i]
  end
  return out
end

-- The panel's text of `item` in its fixed box (layout info: from x, `w` wide, rows from y down to last_y): shrunk from
-- info.scale by layout.fit.step down to info.min_scale (lines and their spacing alike) until it fits, then cut with an
-- ellipsis. Every run is its own text line placed at its measured width, so a line takes the whole box (no node box
-- caps it); every line but the last is justified: its spaces grow until it reaches the box's right edge, unless one
-- would grow past info.justify_max spaces.
local function DrawInfo(item)
  local I = S.L.panel.info
  local text = Str(item.info)
  local s, lines = I.scale, {}
  while true do
    lines = Measured(text, I.w / s)
    if #lines <= InfoRows(s) or s - S.L.fit.step < I.min_scale then
      break
    end
    s = s - S.L.fit.step
  end
  local room, space = I.w / s, SpaceWidth()
  lines = CutRows(lines, InfoRows(s), room)
  local step = I.line * s / I.scale
  for i, line in ipairs(lines) do
    local gaps = 0
    for _, r in ipairs(line.runs) do
      gaps = gaps + (r.space and 1 or 0)
    end
    local extra = (i < #lines and gaps > 0) and (room - line.w) / gaps or 0
    if extra > space * I.justify_max then
      extra = 0
    end
    local x = I.x
    for _, r in ipairs(line.runs) do
      if r.space then
        x = x + (space + extra) * s
      end
      Line(r.text, x, I.y + (i - 1) * step, s, Prio("panel_text"))
      x = x + r.w * s
    end
  end
end

-- The detail panel of the focused entry: the progress at its top, its trophy large (the grade on its base), name, the
-- text in its box, the earned line, the rewards at the bottom, the claim button and «claim all», each at its own
-- place (none moves with the length of another).
local function DrawPanel()
  local Pn, b = S.L.panel, S.L.panel.box
  local e = Pn.edge
  Plate("panel_edge", b[1] + b[3] / 2, b[2] + b[4] / 2, b[3] + 2 * e, b[4] + 2 * e, Prio("panel"))
  Plate("panel", b[1] + b[3] / 2, b[2] + b[4] / 2, b[3], b[4], Prio("panel"))
  local item = Focused()
  if item == nil then
    return
  end
  DrawProgress(item)
  Trophy(item, Pn.x, Pn.foot, Pn.scale, Prio("panel_part"), Prio("panel_text"))
  FitLine(Str(item.title), Pn.x, Pn.name.y, Pn.info.w, Pn.name.scale, Prio("panel_text"), "centre")
  DrawInfo(item)
  local earned, E = EarnedLine(item), Pn.earned
  if earned ~= "" then
    FitLine(earned, E.x, E.y, Pn.info.w, E.scale, Prio("panel_text"))
  end
  DrawRewards(item)
  DrawClaims(item)
end

-- The hint bar's legend (earned, claim waits, locked), right-aligned; answers its left edge.
local function DrawLegend()
  local H = S.L.hints
  local right = H.legend_right
  local legend = {{DOT_ROLE[0], T.LEGEND_LOCKED}, {DOT_ROLE[2], T.LEGEND_CLAIM}, {DOT_ROLE[1], T.LEGEND_EARNED}}
  for _, l in ipairs(legend) do
    local s = Text(l[2])
    local w = Width(s, H.legend_scale)
    Line(s, right - w, H.y, H.legend_scale, Prio("hints_text"))
    Plate(l[1], right - w - H.legend_dot, H.y, H.legend_dot, H.legend_dot, Prio("hints_text"))
    right = right - w - 2 * H.legend_dot - H.legend_gap
  end
  return right + H.legend_gap
end

-- The hint bar: the legend at the right, the keys from the left, each a pointer zone; keys too wide to reach the
-- legend (legend_gap before it) all shrink alike, down to layout.fit.shrink of their scale.
local function DrawHints()
  local H, b = S.L.hints, S.L.hints.box
  Plate("hint_bar", b[1] + b[3] / 2, b[2] + b[4] / 2, b[3], b[4], Prio("hints"))
  local room = DrawLegend() - H.legend_gap - H.x
  local keys = {{T.HINT_BACK, "hint_back"}, {T.HINT_ROOM, "hint_room"}, {T.HINT_FILTER, "hint_filter"}}
  if S.D.claim ~= "" then
    keys[#keys + 1] = {T.HINT_NEXT, "hint_next"}
    keys[#keys + 1] = {T.HINT_CLAIM, "hint_claim"}
  end
  local words = 0
  for _, key in ipairs(keys) do
    key[3] = Text(key[1])
    words = words + Width(key[3], H.scale)
  end
  local free = room - (#keys - 1) * H.gap
  local scale = H.scale * math.max(S.L.fit.shrink, math.min(1, free / math.max(1, words)))
  local x = H.x
  for _, key in ipairs(keys) do
    Line(key[3], x, H.y, scale, Prio("hints_text"))
    local w = Width(key[3], scale)
    Zone(key[2], x - H.gap / 2, b[2], w + H.gap, b[4])
    x = x + w + H.gap
  end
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
  for i = U.icon, U.icon_was - 1 do
    Kit.hide_off_screen(N.icon, i)
  end
  for i = U.card, U.card_was - 1 do
    if Built(N.card, i) then
      Kit.hide_off_screen(N.card, i)
    end
  end
  U.plate_was, U.text_was, U.icon_was, U.card_was = U.plate, U.text, U.icon, U.card
end

local function DrawNow()
  Kit.begin()
  S.used.plate, S.used.text, S.used.icon, S.used.card, S.zones, S.card_wait = 0, 0, 0, 0, {}, false
  DrawRoom()
  DrawHallHeader()
  DrawTabs()
  DrawSummary()
  DrawPanel()
  DrawHints()
  HideRest()
  Menu(VRFW.commands.SET_LAYER_VISIBLE, S.N.cursor, 0, false)
end

-- Draws the screen; a draw that fails is logged and the screen leaves on the next frame (Step), so a fault never
-- leaves it on screen without input.
local function Draw()
  local ok, why = pcall(DrawNow)
  if not ok then
    Log("draw failed: leaving:", tostring(why))
    S.ready, S.closing = false, {fading = false}
  end
end

-- The view of room `room` of the open group under the filter and the sort (CMND_VRFW_SHOWROOM_VIEW).
local function Query(room)
  local rooms, r, entries, dots, all, earned, claimable, locked = Command(VRFW.commands.VRFW_SHOWROOM_VIEW, S.D.key,
    S.group, S.filter, S.sort, room)
  return {rooms = tonumber(rooms) or 1, room = tonumber(r) or 1, entries = Numbers(entries), dots = Numbers(dots),
    counts = {all = tonumber(all) or 0, earned = tonumber(earned) or 0, claimable = tonumber(claimable) or 0,
      locked = tonumber(locked) or 0}}
end

-- Asks for the figures of the rooms either side of the one shown, so a room change finds them loaded.
local function Preload()
  for _, r in ipairs({S.room - 1, S.room + 1}) do
    if r >= 1 and r <= S.view.rooms then
      for _, n in ipairs(Query(r).entries) do
        local item = S.src.items[n]
        if item ~= nil then
          Kit.tex_ready((FigureOf(item)))
        end
      end
    end
  end
end

-- Reads the view of the room shown (the focus kept on its place, at most the room's last), the tab counts and the
-- collector summary.
local function Refresh()
  S.view = Query(S.room)
  S.room = S.view.room
  S.place = math.max(math.min(S.place, #S.view.entries), #S.view.entries > 0 and 1 or 0)
  S.tabs = {}
  for g, pair in ipairs(Numbers((Command(VRFW.commands.VRFW_SHOWROOM_TABS, S.D.key) or ""):gsub(";", ","))) do
    local i = math.floor((g - 1) / 2) + 1
    S.tabs[i] = S.tabs[i] or {0, 0}
    S.tabs[i][(g - 1) % 2 + 1] = pair
  end
  local percent, letter, next_letter, need, claims, earned, total = Command(VRFW.commands.VRFW_SHOWROOM_SUMMARY,
    S.D.key)
  S.summary = {percent = tonumber(percent) or 0, letter = letter, next = next_letter, need = tonumber(need) or 0,
    claims = tonumber(claims) or 0, earned = tonumber(earned) or 0, total = tonumber(total) or 0}
  Log("view", S.group, "filter", S.filter, "sort", S.sort, "room", S.room .. "/" .. S.view.rooms, "places",
    #S.view.entries)
  Preload()
end

-- Reads the source's entries and loads them under the showroom's key; false when the source gives nothing.
local function LoadSource()
  local src = Command(VRFW.crc32(tostring(S.D.source)))
  if type(src) ~= "table" or type(src.items) ~= "table" or type(src.groups) ~= "table" then
    Log("open:", tostring(S.D.source), "gave no entries")
    return false
  end
  local n = tonumber(Command(VRFW.commands.VRFW_SHOWROOM_LOAD, S.D.key, src.entries or "", src.ranks or "",
    S.D.places or "")) or 0
  if n <= 0 then
    Log("open:", S.D.key, "refused its entries")
    return false
  end
  S.src = src
  return true
end

-- The names of LAYOUT_TABLES the layout lacks, the place pedestal kinds it does not describe and the numbers of
-- SCREEN_NUMBERS the settings lack, comma separated; nil when nothing lacks.
local function MissingLayout(D)
  local missing = {}
  for _, key in ipairs(LAYOUT_TABLES) do
    if type(D.layout[key]) ~= "table" then missing[#missing + 1] = key end
  end
  for _, pl in ipairs(D.place or {}) do
    if type(D.layout.pedestal) == "table" and type(D.layout.pedestal[pl.pedestal]) ~= "table" then
      missing[#missing + 1] = "pedestal." .. tostring(pl.pedestal)
    end
  end
  for _, key in ipairs(SCREEN_NUMBERS) do
    if type(D.screen[key]) ~= "number" then missing[#missing + 1] = key end
  end
  return #missing > 0 and table.concat(missing, ", ") or nil
end

-- Reads the armed showroom's declaration and its entries; false and why when it cannot open.
local function Load(key)
  if key == nil then
    return false, "no showroom armed"
  end
  local D = Command(VRFW.commands.VRFW_SHOWROOM_DECL, key)
  if type(D) ~= "table" or type(D.layout) ~= "table" or type(D.screen) ~= "table" then
    return false, "no declaration"
  end
  local missing = MissingLayout(D)
  if missing ~= nil then
    return false, D.key .. ": its layout lacks " .. missing
  end
  S.D, S.L, S.C = D, D.layout, D.screen
  if not LoadSource() then
    return false, D.key .. ": no entries"
  end
  local memory = type(D.remembered) == "table" and D.remembered or {}
  S.filter = Listed(FILTERS, memory.filter) and memory.filter or FILTERS[1]
  S.sort = Listed(SORTS, memory.sort) and memory.sort or SORTS[1]
  return true
end

local function Names()
  local crc = VRFW.crc32
  local mesh = {}
  local line = VRFW.screen_kit.TEXT_LINE   -- the save list item's text nodes and row meshes
  for i, name in ipairs(line.ROW_MESHES) do
    mesh[i] = crc(name)
  end
  local fn = {}
  for _, key in ipairs({"up", "down", "left", "right", "room_prev", "room_next", "group_prev", "group_next", "popup",
      "next_claim"}) do
    fn[crc("VRFW.showroom_" .. key)] = key
  end
  return {
    menu = crc(S.C.menu), anchor = crc("save01_02_list_item"), header = crc("mainmenu90_01_header"),
    header_text = crc("_text_sub_title02"), guide_line = crc("mainmenu90_05_content_guide_line01"),
    cursor = crc("cmn05_01_cursor"), button_guide = crc("mainmenu01_06_base_button_guide"),
    button = crc("mainmenu01_07_button_guide"), back_arrow = crc("mainmenu01_10_return_arrow_button_guide"),
    background = crc("mainmenu90_00_background"), plate = crc("vrfw_showroom_plate"), text = crc("vrfw_showroom_text"),
    icon = crc("vrfw_showroom_icon"), card = crc("vrfw_showroom_card"),
    text_on = crc(line.TEXT_ON), text_off = crc(line.TEXT_OFF), row_meshes = mesh, functions = fn,
  }
end

-- The game's layers this screen never shows: it draws its own ground and hint bar (the header stays).
local function Hidden(layer)
  local N = S.N
  return layer == N.background or layer == N.guide_line or layer == N.cursor or layer == N.button_guide
    or layer == N.button or layer == N.back_arrow
end

-- The header's title: the declaration's title and its sub line.
local function UpdateTitle()
  local title, sub = Text(S.D.title), Text(S.D.sub)
  if sub ~= "" then
    title = title ~= "" and (title .. " · " .. sub) or sub
  end
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, S.N.header, S.N.header_text, title, 0)
end

-- The filter and sort the screen opens on the next time in this session.
local function Remember()
  Command(VRFW.commands.VRFW_SHOWROOM_REMEMBER, S.D.key, S.filter, S.sort)
end

-- Focuses place `place` of room `room`; a room change reads the new room's view.
local function Go(room, place)
  if room ~= S.room then
    S.room = room
    S.place = place
    Refresh()
  end
  S.place = place
  Sound(S.C.sound_move)
  Draw()
end

-- The pad's arrows: along the row, between rows, onto the neighbouring room past a row's end
-- (CMND_VRFW_SHOWROOM_MOVE); the buzzer where there is no place.
local function Move(direction)
  if #S.view.entries == 0 then
    Refused()
    return
  end
  local room, place = Command(VRFW.commands.VRFW_SHOWROOM_MOVE, S.D.key, S.group, S.filter, S.sort, S.room, S.place,
    direction)
  if tonumber(room) == nil or tonumber(place) == nil then
    Refused()
    return
  end
  Go(tonumber(room), tonumber(place))
end

-- L1 / R1: the previous / next room, the focus on the same place (at most the room's last); the buzzer past the ends.
local function Room(step)
  local room = S.room + step
  if room < 1 or room > S.view.rooms then
    Refused()
    return
  end
  S.room = room
  Refresh()
  Sound(S.C.sound_move)
  Draw()
end

-- Opens group `g` on its first room; the filter and the sort stay.
local function OpenGroup(g)
  S.group = g
  S.room, S.place = 1, 1
  Refresh()
  Sound(S.C.sound_move)
  Draw()
end

-- L2 / R2: the previous / next group (wrapping).
local function Group(step)
  local count = #S.src.groups
  if count <= 1 then
    Refused()
    return
  end
  OpenGroup((S.group - 1 + step) % count + 1)
end

-- X: the next place whose claim waits, across rooms and groups (CMND_VRFW_SHOWROOM_NEXT_CLAIM); the buzzer when none.
local function NextClaim()
  local group, room, place, filter = Command(VRFW.commands.VRFW_SHOWROOM_NEXT_CLAIM, S.D.key, S.group, S.filter,
    S.sort, S.room, math.max(1, S.place))
  if tonumber(group) == nil then
    Refused()
    return
  end
  S.group, S.room, S.place = tonumber(group), tonumber(room), tonumber(place)
  if type(filter) == "string" and filter ~= S.filter then
    S.filter = filter
    Remember()
  end
  Refresh()
  S.place = tonumber(place)
  Sound(S.C.sound_move)
  Draw()
end

-- Reads the source again (after a claim) and keeps the focus on entry `entry` when it is still listed.
local function Reload(entry)
  if not LoadSource() then
    S.ready, S.closing = false, {fading = false}
    return
  end
  if entry ~= nil then
    local room, place = Command(VRFW.commands.VRFW_SHOWROOM_LOCATE, S.D.key, S.group, S.filter, S.sort, entry)
    if tonumber(room) ~= nil then
      S.room, S.place = tonumber(room), tonumber(place)
    end
  end
  Refresh()
  Draw()
end

-- Accept: claims the focused entry's reward (the declaration's claim command, the reward paid on a later menu as
-- before); nothing when no claim waits there.
local function Claim()
  local item = Focused()
  if not Claimable(item) then
    return
  end
  local ok = Command(VRFW.crc32(S.D.claim), item.key)
  Log("claim", item.key, "->", tostring(ok))
  if ok ~= true then
    Refused()
    return
  end
  Sound(S.C.sound_claim)
  S.on_way[item.key] = true
  Reload(S.view.entries[S.place])
end

-- The panel's «claim all» row: every waiting reward claimed at once (the declaration's claim_all command).
local function ClaimAll()
  local n = tonumber(Command(VRFW.crc32(S.D.claim_all))) or 0
  Log("claim all ->", n)
  if n <= 0 then
    Refused()
    return
  end
  Sound(S.C.sound_claim)
  for _, item in ipairs(S.src.items) do
    if item.claimable == true then
      S.on_way[item.key] = true
    end
  end
  Reload(S.view.entries[S.place])
end

-- The rows of the filter and sort panel (the list panel's groups) and what each one does.
local function PopupRows()
  local rows, acts, focus = {}, {}, 1
  local function add(row, act)
    rows[#rows + 1], acts[#rows + 1] = row, act
  end
  local claims = tonumber(S.summary.claims) or 0
  if claims > 0 and S.D.claim_all ~= "" then
    add({label = Text(T.CLAIM_ALL, claims)}, {claim_all = true})
  end
  add({label = Text(T.SHOW), header = true}, nil)
  for _, f in ipairs(FILTERS) do
    add({label = Text(T.FILTER .. f), ticked = f == S.filter, note = tostring(S.view.counts[f] or 0)}, {filter = f})
    if f == S.filter then focus = #rows end
  end
  add({label = Text(T.SORT_BY), header = true}, nil)
  for _, s in ipairs(SORTS) do
    add({label = Text(T.SORT .. s), ticked = s == S.sort}, {sort = s})
  end
  return rows, acts, focus
end

-- Y: the filter and sort panel; a new filter or sort keeps the focused entry in view when it is still listed.
local function PopupTask()
  Sound(S.C.sound_pick)
  local rows, acts, focus = PopupRows()
  local pick = VRFW.menu_input.while_off(S.N.menu, VRFW.list_panel.show, {rows = rows, focus = focus})
  coroutine.yield()            -- the key that closed the panel is not seen by the room
  local act = pick ~= nil and acts[pick] or nil
  if act == nil then
    return
  end
  if act.claim_all then
    ClaimAll()
    return
  end
  local keep = S.view.entries[S.place]
  S.filter, S.sort = act.filter or S.filter, act.sort or S.sort
  Remember()
  S.room, S.place = 1, 1
  if keep ~= nil then
    local room, place = Command(VRFW.commands.VRFW_SHOWROOM_LOCATE, S.D.key, S.group, S.filter, S.sort, keep)
    if tonumber(room) ~= nil then
      S.room, S.place = tonumber(room), tonumber(place)
    end
  end
  Refresh()
end

local function Run(task)
  if S.task == nil then
    S.task = coroutine.create(task)
  end
end

local function TaskStep()
  if S.task == nil then return end
  local ok, why = coroutine.resume(S.task)
  if not ok then
    Log("task failed:", tostring(why))
  end
  if ok and coroutine.status(S.task) ~= "dead" then return end
  S.task = nil
  Draw()
  Ptr.reset()                  -- the click that closed the panel is no click on the room
end

local ACTIONS = {
  up = function() Move("up") end,
  down = function() Move("down") end,
  left = function() Move("left") end,
  right = function() Move("right") end,
  room_prev = function() Room(-1) end,
  room_next = function() Room(1) end,
  group_prev = function() Group(-1) end,
  group_next = function() Group(1) end,
  popup = function() Run(PopupTask) end,
  next_claim = function() if S.D.claim ~= "" then NextClaim() else Refused() end end,
}

local function Leave()
  Sound(S.C.sound_back)
  Log("back")
  S.ready, S.closing = false, {fading = false}
end

-- A click on a pointer zone of a fixed id: the glyphs, doorways and hints do what their key does; the room hint goes to
-- the next room, from the last one back to the first.
local CLICKS = {
  l2 = ACTIONS.group_prev,
  r2 = ACTIONS.group_next,
  door_prev = ACTIONS.room_prev,
  door_next = ACTIONS.room_next,
  pill = ACTIONS.popup,
  hint_filter = ACTIONS.popup,
  hint_next = ACTIONS.next_claim,
  claim = Claim,
  hint_claim = Claim,
  claim_all = ClaimAll,
  hint_back = Leave,
  hint_room = function()
    if S.view.rooms <= 1 then
      Refused()
    else
      Room(S.room < S.view.rooms and 1 or 1 - S.view.rooms)
    end
  end,
}

-- A click on the pointer zone `id`: a place is focused and claimed when its claim waits, a tab opens its group, a dot
-- its room; the others as CLICKS.
local function Click(id)
  Log("pointer", id)
  if CLICKS[id] ~= nil then
    CLICKS[id]()
    return
  end
  local kind, n = id:match("^(%a+)(%d+)$")
  n = tonumber(n)
  if kind == "place" then
    if n ~= S.place then
      Go(S.room, n)
    end
    Claim()
  elseif kind == "tab" then
    if n ~= S.group then
      OpenGroup(n)
    end
  elseif kind == "dot" then
    if n ~= S.room then
      Room(n - S.room)
    end
  end
end

-- One frame of the pointer over the zones of the last drawing: hovering a place focuses it (the move sound once, when
-- the focus changes), a click acts on its zone (Click), the wheel changes the room.
local function PollPointer()
  Ptr.begin()
  for _, z in ipairs(S.zones) do
    Ptr.rect(z[1], z[2], z[3], z[4], z.id)
  end
  local ev = Ptr.poll()
  if not S.ready or S.task ~= nil or S.closing ~= nil then
    return
  end
  local hover = type(ev.hover) == "string" and tonumber(ev.hover:match("^place(%d+)$")) or nil
  if hover ~= nil and hover ~= S.place then
    Go(S.room, hover)
  end
  if type(ev.click) == "string" then
    Click(ev.click)
  elseif type(ev.wheel) == "number" then
    Room(ev.wheel)
  end
end

-- One frame of leaving: a screen that is its own scene fades to black and resets to the title (which focuses the
-- button that opened it again); the title's top menu fades to black and closes (the title opens its main menu again,
-- no reset); a child screen closes.
local function CloseStep()
  local c = S.closing
  if S.top and not c.faded then
    if not c.fading then
      c.fading = true
      VRFW.reset.fade(true)
      return
    end
    if not VRFW.reset.fade_done() then
      return
    end
    c.faded = true
  end
  if S.scene then
    if not c.fading then
      Menu(VRFW.commands.SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE, true, false, true)
      c.fading = true
      VRFW.reset.fade(true)
      return
    end
    if not VRFW.reset.fade_done() then
      return
    end
    -- the reset runs in a coroutine resumed once per Step: an owed save's write is waited for under the black
    -- (VRFW.reset.pay_session_save), never yielded from the game's Step on the main thread
    if c.reset == nil then
      Log("closed: back to the title")
      c.reset = coroutine.create(VRFW.reset.to_title)
    end
    local ok, why = coroutine.resume(c.reset)
    if not ok then
      Log("back to the title failed:", tostring(why))
    end
    if not ok or coroutine.status(c.reset) == "dead" then
      S.closing = nil
    end
    return
  end
  S.closing = nil
  Menu(VRFW.commands.SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE, true, false, true)
  local name = VRFW.host.script()
  Command(VRFW.commands.CLOSE_MENU_OBJECT, S.N ~= nil and S.N.menu or VRFW.crc32(tostring(name)))
  Log("closed")
end

-- The pool layers' instances are opened once the header layer opens (the screen's first layer).
-- Draws again once the textures a drawing waited for are in (the screen kit's redraw), while the screen is open.
local function DrawWhenOpen()
  if S.ready and not S.lost and S.closing == nil then
    Draw()
  end
end

local function OpenPools()
  local N = S.N
  for i = 0, S.C.plate_pool - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.plate, i)
  end
  for i = 0, S.C.text_pool - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.text, i)
  end
  for i = 0, S.C.icon_pool - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.icon, i)
  end
  for i = 0, S.C.card_pool - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.card, i)
  end
end

-- The game's own hover focus off on the anchor and the pools' instances (retail list items with touch areas): the
-- pointer zones decide what the mouse is over, and the game neither moves its focus nor plays its move sound.
local function NoHoverFocus(layer, idx)
  local N = S.N
  if layer == N.anchor or layer == N.text or layer == N.plate or layer == N.icon then
    Menu(VRFW.commands.SET_ON_CHANGE_FOCUS_MOUSE, layer, idx or 0, false)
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

function OnInit()
  Log = VRFW.logger.new("showroom")
  S.ready, S.closing, S.task, S.on_way, S.missing, S.texts = false, nil, nil, {}, {}, {}
  local key, scene, top = VRFW.showroom.take()
  S.scene, S.top = scene, top
  local ok, why = Load(key)
  if not ok then
    Log("open:", why, ": leaving")
    S.N, S.lost = nil, true
    return
  end
  S.N = Names()
  S.group, S.room, S.place = 1, 1, 1
  local screens = S.D.art ~= "" and {OWN_ART, S.D.art} or {OWN_ART}
  S.art = {}
  for _, screen in ipairs(screens) do
    for role, a in pairs(VRFW.screen_art.get(screen)) do
      S.art[role] = a
    end
  end
  Kit = VRFW.screen_kit.new({log = Log, art = S.art, fallback = FALLBACK, fallback_any = FALLBACK_ANY,
    on_texture = function(path) Log("texture load", path, "in") end, redraw = DrawWhenOpen})
  Ptr = Kit.pointer()
  for _, screen in ipairs(screens) do
    for _, path in ipairs(VRFW.screen_art.atlases(screen)) do
      Kit.texture(path)
    end
  end
  S.used = {plate = 0, text = 0, icon = 0, card = 0, plate_was = S.C.plate_pool, text_was = S.C.text_pool,
    icon_was = S.C.icon_pool, card_was = S.C.card_pool}
  VRFW.player_card.forget(S.N.card)
  Refresh()
  VRFW.showroom.top_bar_shown = function()
    return S.D ~= nil and S.D.top_bar == true and S.ready and S.closing == nil
  end
  Log("open", S.D.key, "groups", #S.src.groups, "entries", #S.src.items, "rooms", S.view.rooms,
    scene and "as its own scene" or (top and "as the title's top menu" or "as a child screen"))
end

function OnSetupLayer(layer, idx)
  local N = S.N
  if N == nil then
    return
  end
  Kit.forget()
  if Hidden(layer) then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, idx or 0, false)
  end
  NoHoverFocus(layer, idx)
  if layer == N.header then
    OpenPools()
    UpdateTitle()
  elseif layer == N.anchor or layer == N.text then
    BlankListItem(layer, idx)
    Menu(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, layer, idx, VRFW.screen_kit.CURSOR_LOCATOR, false)
    if layer == N.text then
      Kit.hide_off_screen(layer, idx)
    end
  elseif layer == N.plate or layer == N.icon then
    Kit.hide_off_screen(layer, idx)
  elseif layer == N.card then
    VRFW.player_card.forget(layer, idx)
    Kit.hide_off_screen(layer, idx)
  end
end

function OnOpenLayer(layer, idx)
  local N = S.N
  if N == nil then
    return
  end
  Kit.forget()
  if Hidden(layer) then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, idx or 0, false)
  end
  NoHoverFocus(layer, idx)
  if layer == N.anchor and idx == 0 then
    Kit.open_list_anchor(layer, N.cursor, VRFW.screen_kit.CURSOR_LOCATOR)
    UpdateTitle()
    Draw()
    -- the engine's free cursor (the virtual mouse) stays off, as on the pose row carousel
    Menu(VRFW.commands.SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE, false, false, true)
    Ptr.reset()
    S.ready = true
    if S.scene or S.top then
      VRFW.reset.fade(false)   -- a root or top menu fades in once its first drawing is up
    end
  elseif layer == N.header then
    UpdateTitle()
  end
end

-- Accept from the keys or the pad; a press the pointer owns was a click (PollPointer acts on it).
local function OnAccept()
  if S.ready and S.task == nil and not Ptr.owns() then
    Claim()
  end
end

function OnDecideFocus()
  OnAccept()
end

function OnEnter(layer)
  local N = S.N
  if N ~= nil and (layer == N.button or layer == N.back_arrow) then
    return 1
  end
  OnAccept()
end

function OnFunction(a1, a2)
  local N = S.N
  if N == nil or not S.ready or S.task ~= nil then
    return 1
  end
  local key = N.functions[a1] or N.functions[a2]
  if key ~= nil then
    Ptr.key_step()
    ACTIONS[key]()
  end
  return 1
end

function OnBack()
  if S.ready and S.task == nil then
    Leave()
  end
  return 1
end

function Step()
  if S.lost then
    S.lost = false
    S.closing = {fading = false}
  end
  if S.closing ~= nil then
    CloseStep()
    return
  end
  if not S.ready then
    return
  end
  TaskStep()
  if S.card_wait and Built(S.N.card, 0) then
    Draw()
  end
  PollPointer()
end
