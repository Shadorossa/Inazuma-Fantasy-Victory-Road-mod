-- vrfw_showroom_menu: the showroom screen (its [[VRFW.MenuScreen]] in Features/MenuEngine/Menus/showroom/menu.toml;
-- docs/framework/showroom.md §4), a collection a mod declares (VRFW.Menu.Showroom): one tab for every entry and one per
-- group of the source, the tab's list drawn as a podium (the chosen entry on its plinth in the middle of its neighbours,
-- its details under them) or as a grid, a filter and sort panel (Y, the list panel with groups) and
-- claims (Accept, Select to the next one waiting). The ordered list, the counts and the collector rank are the Rust
-- CMND_VRFW_SHOWROOM_* commands, the declaration and its layout come from Features/Showroom/Scripts/showroom.lua
-- (CMND_VRFW_SHOWROOM_DECL), the entries from the declaration's source command; this script only draws and routes the
-- pad. Every picture is a quad of the plate pool at its own draw priority (the layout's painter's order): a white shape
-- tinted with a colour of the layout, a marker of the screen's own atlas or an entry's sprite.
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

local WHITE = {1, 1, 1}

-- The words of the showroom commands (docs/framework/showroom.md §2), in the panel's order.
local FILTERS = {"all", "earned", "claimable", "locked"}
local SORTS = {"rank", "progress"}
-- The two views of the list; the first is the one a session opens on.
local PODIUM, GRID = "podium", "grid"
local VIEWS = {PODIUM, GRID}
-- The group of the showroom commands that is every group: the first tab.
local EVERY = 0
-- The markers of the screen's own atlas (they keep their own colours).
local TICK, CLAIM, LOCK = "tick", "claim", "lock"
-- The pad glyphs drawn by the text markup.
local GLYPH = {l2 = "<CMD_FUNCL2>", r2 = "<CMD_FUNCR2>"}

-- The text rows the screen reads (mods/VRFW/Features/Showroom/Texts/showroom.toml); FILTER and SORT take the word after them.
local T = {
  SHOW = "vrfw_showroom_show", FILTER = "vrfw_showroom_filter_", SORT_BY = "vrfw_showroom_sort_by",
  SORT = "vrfw_showroom_sort_", EMPTY = "vrfw_showroom_empty", CLAIM = "vrfw_showroom_claim",
  CLAIM_ALL = "vrfw_showroom_claim_all",
  COLLECTOR = "vrfw_showroom_collector", NEXT = "vrfw_showroom_next", HINT_BACK = "vrfw_showroom_hint_back",
  HINT_FILTER = "vrfw_showroom_hint_filter", HINT_NEXT = "vrfw_showroom_hint_next",
  HINT_CLAIM = "vrfw_showroom_hint_claim", HINT_GRID = "vrfw_showroom_hint_grid",
  HINT_PODIUM = "vrfw_showroom_hint_podium",
}

-- The tables of the merged layout the screen draws with: a layout that lacks one is not shown.
local LAYOUT_TABLES = {"priority", "text", "colour", "room", "podium", "band", "grid", "header", "tabs", "hints", "fit",
  "sprite"}
-- The numbers of [config.showroom] the screen needs.
local SCREEN_NUMBERS = {"plate_pool", "text_pool", "icon_pool", "card_pool", "text_node_x", "text_box_w", "text_box_margin", "char_w"}

local S = {
  N = nil,                 -- the layer, node, command and key hashes, made in OnInit
  D = nil,                 -- the declaration (CMND_VRFW_SHOWROOM_DECL)
  L = nil, C = nil,        -- its merged layout and the screen's settings ([config.showroom])
  src = nil,               -- the source's answer: groups, items, colours
  group = EVERY, filter = "all", sort = "rank", view = PODIUM,
  list = {}, at = 0,       -- the ordered entry numbers of the tab, and the chosen place of it (0 = an empty list)
  top = 0,                 -- the grid's rows scrolled past
  counts = {},             -- filter word -> how many entries of the tab it lists
  summary = {},            -- the collector summary
  missing = {},            -- sprites already logged as missing
  used = {plate = 0, text = 0, icon = 0, card = 0, plate_was = 0, text_was = 0, icon_was = 0, card_was = 0},
  card_wait = false,       -- a reward card whose card layer was not open yet at the last drawing
  zones = {},              -- the pointer zones of the last drawing, in drawing order (Zone)
  texts = {},
  widths = {},             -- text piece -> its width at text scale 1 as the game measured it (PieceWidth)
  space = nil,             -- a space's width at text scale 1 (SpaceWidth)
  beat = nil,              -- the held arrow's beat (VRFW.key_repeat)
  ready = false, closing = nil, lost = false, scene = false, top_menu = false, task = nil,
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

-- The draw priority of layout layer `name`.
local function Prio(name)
  return tonumber(S.L.priority[name]) or 600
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

-- A colour as the kit's tint (0 to 1): a name of layout.colour or [r, g, b] (0 to 255), times `dim` (1 when nil).
local function Tint(colour, dim)
  local c = type(colour) == "table" and colour or S.L.colour[colour] or S.L.text
  local k = (dim or 1) / 255
  return {c[1] * k, c[2] * k, c[3] * k}
end

-- The next free plate of the pool, nil when it is full.
local function NextPlate()
  local idx = S.used.plate
  if idx >= S.C.plate_pool then
    return nil
  end
  S.used.plate = idx + 1
  return idx
end

-- Puts plate `idx` at draw priority `prio` and opacity `alpha` (1 when nil).
local function Set(idx, prio, alpha)
  local plate = S.N.plate
  Kit.set(plate, idx, "prio", VRFW.screen_kit.C.SET_PRIO, plate, idx, prio, true)
  Kit.set(plate, idx, "a", VRFW.screen_kit.C.ALPHA, plate, idx, 0, alpha or 1)
end

-- Draws plain shape `shape` (VRFW.screen_art.plain) centred on (cx, cy), w x h, in `colour` (Tint).
local function Shape(shape, cx, cy, w, h, prio, colour, alpha)
  local idx = NextPlate()
  if idx ~= nil then
    Kit.tinted_quad(S.N.plate, idx, shape, Tint(colour), cx, cy, w, h)
    Set(idx, prio, alpha)
  end
end

-- Draws a plain rectangle of left `x`, top `y`, `w` x `h`.
local function Rect(x, y, w, h, prio, colour, alpha)
  Shape("square", x + w / 2, y + h / 2, w, h, prio, colour, alpha)
end

-- Draws box `b` ([x, y, w, h]) with corners of radius `r`.
local function Round(b, r, prio, colour)
  VRFW.screen_art.round_box(b[1], b[2], b[3], b[4], r, function(p)
    Shape(p.shape, p.cx, p.cy, p.w, p.h, prio, colour)
  end)
end

-- A line of left `x` and middle `y`, `w` x `h`, with round ends: three plates.
local function Capsule(x, y, w, h, prio, colour)
  Shape("circle", x + h / 2, y, h, h, prio, colour)
  Shape("circle", x + w - h / 2, y, h, h, prio, colour)
  Rect(x + h / 2, y - h / 2, w - h, h, prio, colour)
end

-- A bar of left `x` and middle `y`, `w` x `h`: its track and the `share` (0 to 1) of it filled in `colour`.
local function Bar(x, y, w, h, share, prio, colour)
  Capsule(x, y, w, h, prio, "track")
  if share > 0 then
    Capsule(x, y, math.max(h, w * math.min(1, share)), h, prio + 1, colour)
  end
end

-- Logs once that picture `what` (sprite `sprite` of atlas `atlas`) is missing.
local function Missing(what, sprite, atlas)
  if not S.missing[sprite] then
    S.missing[sprite] = true
    Log("no sprite for", tostring(what), "(" .. tostring(sprite), "of", tostring(atlas) .. ")")
  end
end

-- Draws sprite `sprite` of atlas `atlas` centred on (cx, cy), w x h, at priority `prio` and opacity `alpha`, times the
-- tint `rgb` (white when nil); nothing while the atlas loads (the kit draws the screen again once it is in) or when the
-- sprite is missing (`what` names it in the log).
local function Sprite(atlas, sprite, cx, cy, w, h, prio, what, alpha, rgb)
  local tex = Kit.texture(atlas)
  if tex == false then
    return
  end
  local idx = tex ~= nil and NextPlate() or nil
  if tex == nil then
    Missing(what, sprite, atlas)
  end
  if idx == nil then
    return
  end
  if Kit.textured_quad(S.N.plate, idx, tex, VRFW.crc32(sprite), cx, cy, w, h, rgb or WHITE) == false then
    Missing(what, sprite, atlas)
  end
  Set(idx, prio, alpha)
end

-- Draws shape `name` of the screen's own atlas in `colour` (Tint; its own colours when nil).
local function Own(name, cx, cy, w, h, prio, colour, alpha)
  Sprite(S.C.atlas, S.C.sprite .. name, cx, cy, w, h, prio, name, alpha, colour ~= nil and Tint(colour) or nil)
end

-- Draws picture `name` of the screen's own atlas in its own colours at `bright` (0 to 1) of its brightness.
local function Picture(name, cx, cy, w, h, prio, bright)
  Sprite(S.C.atlas, S.C.sprite .. name, cx, cy, w, h, prio, name, 1, {bright, bright, bright})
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

-- Draws `text` as one line at most `w` px wide (Fit: shrunk down to layout.fit.shrink of `scale`, then cut) with
-- Line's `x`, `y`, `prio`, `align` and `colour`; answers the drawn width.
local function FitLine(text, x, y, w, scale, prio, align, colour)
  local list, s = Fit(text, w, scale, scale * S.L.fit.shrink, 1)
  if list[1] == nil then
    return 0
  end
  Line(list[1], x, y, s, prio, align, colour)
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

-- The figure picture of entry `item`: its atlas and sprite: a black silhouette until its last level is
-- reached.
local function FigureOf(item)
  local colour = SpriteName(item.figure)
  return AtlasOf(S.D.figure_atlas, colour), item.earned and colour or (colour .. S.D.dark_suffix)
end

-- Draws entry `item`'s base and figure at scale `k` with the base's disk bottom at (x, foot), times brightness `dim`,
-- the base at priority `prio_base` and the figure at `prio_figure`; `fit` = the figure's own size on it ({ scale = of
-- its size }), as it is drawn when nil.
local function Trophy(item, x, foot, k, dim, prio_base, prio_figure, fit)
  local sp, rgb = S.L.sprite, {dim, dim, dim}
  local base = SpriteName(item.base)
  local bw, bh = sp.base[1] * k, sp.base[2] * k
  local left, top = x - sp.base_anchor[1] * k, foot - sp.base_bottom * k
  Sprite(AtlasOf(S.D.base_atlas, base), base, left + bw / 2, top + bh / 2, bw, bh, prio_base, item.base, 1, rgb)
  local ground, f = top + sp.base_anchor[2] * k, k * (fit and fit.scale or 1)
  local fw, fh = sp.figure[1] * f, sp.figure[2] * f
  local fl, ft = x - sp.figure_anchor[1] * f, ground - sp.figure_anchor[2] * f
  local atlas, sprite = FigureOf(item)
  Sprite(atlas, sprite, fl + fw / 2, ft + fh / 2, fw, fh, prio_figure, item.figure, 1, rgb)
end

-- The entry of place `p` of the list, or nil.
local function ItemAt(p)
  local n = S.list[p]
  return n ~= nil and S.src.items[n] or nil
end

local function Chosen()
  return ItemAt(S.at)
end

-- True when a reward of entry `item` waits for a claim this screen can make.
local function Claimable(item)
  return item ~= nil and item.claimable == true and S.D.claim ~= ""
end

-- The marker of entry `item`: announced only, a reward waits, complete; nil for one still going.
local function MarkOf(item)
  if item.coming ~= nil then
    return LOCK
  elseif Claimable(item) then
    return CLAIM
  end
  return item.earned and TICK or nil
end

-- The levels of entry `item` (at least an empty list).
local function Steps(item)
  return type(item.steps) == "table" and item.steps or {}
end

-- The progress of the level entry `item` works on: how far it is and its goal (0, 0 when it shows none).
local function Progress(item)
  local pr = item.coming == nil and type(item.progress) == "table" and item.progress or {}
  local goal = math.max(0, tonumber(pr.goal) or 0)
  return math.min(goal, math.max(0, tonumber(pr.done) or 0)), goal
end

-- The share (0 to 1) of level `i` of entry `item` that is done.
local function LevelShare(item, i)
  local level = item.level or 0
  if i <= level then
    return 1
  elseif i > level + 1 then
    return 0
  end
  local done, goal = Progress(item)
  return goal > 0 and done / goal or 0
end

-- The colour that tells how entry `item` stands: gold when complete, the claim's while a reward waits, else its grade's.
local function StateColour(item)
  if Claimable(item) then
    return "claim"
  end
  return item.earned and "gold" or item.colour
end

-- One small dot per level of entry `item`, the first at `x`, `D.pitch` apart.
local function LevelDots(item, x, y, D, prio)
  for i, step in ipairs(Steps(item)) do
    local colour = step.claimable and "claim" or (step.earned and "gold" or "track")
    Shape("circle", x + (i - 1) * D.pitch, y, D.size, D.size, prio, colour)
  end
end

-- The hall both views stand in, at `bright` of its brightness.
local function DrawRoom(bright)
  local Rm = S.L.room
  local cover_w, cover_h = VRFW.screen_space.cover()
  Shape("square", 960, 540, cover_w, cover_h, Prio("background"), "background")
  Picture("room", Rm.x, Rm.y, Rm.w, Rm.h, Prio("room"), bright)
end

-- The place `step` from the chosen one, the list taken as a circle.
local function Around(step)
  return (S.at - 1 + step) % #S.list + 1
end

-- `scale`, or the smaller one at which the longest word of `text` is `w` px wide, so no word is broken in two (a run of
-- Japanese or Chinese characters breaks anywhere).
local function WholeWords(text, w, scale)
  for word in text:gmatch("%S+") do
    if VRFW.text_fold.units(word) == #VRFW.text_fold.chars(word) then
      scale = math.min(scale, w / PieceWidth(word))
    end
  end
  return scale
end

-- Place `pl` of the podium (layout podium.places) with the entry pl.step away from the chosen one: its plinth with the
-- name on its plate, its light, its trophy and the lock of an announced one.
local function DrawPlace(pl)
  local Pd, sp = S.L.podium, S.L.sprite
  local prio, p = S.L.priority.trophy[pl.depth], Around(pl.step)
  local item = ItemAt(p)
  local tall = (sp.figure_anchor[2] - sp.figure_top) * Pd.figure.scale
  local head = (tall + sp.base_bottom - sp.base_anchor[2]) * pl.scale
  local B, N = pl.plinth, pl.name
  Picture(B.sprite, pl.x, pl.foot + B.y, B.w, B.h, prio, pl.dim)
  Own("glow", pl.x, pl.foot - head * Pd.glow_up, pl.glow, pl.glow, prio + 1, item.colour, pl.alpha)
  Trophy(item, pl.x, pl.foot, pl.scale, 1, prio + 2, prio + 3, Pd.figure)
  if item.coming ~= nil then
    local size = Pd.lock.size * pl.scale
    Own(LOCK, pl.x, pl.foot - Pd.lock.up * pl.scale, size, size, Prio("lock"))
  end
  local title, least = Str(item.title), N.scale * S.L.fit.shrink
  local lines, s = Fit(title, N.w, math.max(least, WholeWords(title, N.w, N.scale)), least, function(at)
    return math.floor(N.h / (Pd.name_line * at))
  end)
  for i, line in ipairs(lines) do
    Line(line, pl.x + N.x, pl.foot + N.y + (i - (#lines + 1) / 2) * Pd.name_line * s, s, Prio("trophy_text"), "centre",
      pl.step ~= 0 and S.L.text_soft or nil)
  end
  Zone("place" .. p, pl.x + N.x - N.w / 2, pl.foot - head, N.w, head + N.y + N.h / 2)
end

-- The arrows at the podium's sides, while there is somewhere to go.
local function DrawArrows()
  local A = S.L.podium.arrow
  for _, a in ipairs({{"arrow_l", A.left, "prev"}, {"arrow_r", A.right, "next"}}) do
    local x = a[2]
    Shape(a[1], x, A.y, A.w, A.h, Prio("arrow"), "gold")
    Zone(a[3], x - A.zone[1] / 2, A.y - A.zone[2] / 2, A.zone[1], A.zone[2])
  end
end

-- A grade letter in its colour, its left edge at x; answers the x after it.
local function DrawLetter(letter, colour, x, y, scale, prio)
  Line(letter, x, y, scale, prio, "left", colour)
  return x + Width(tostring(letter or ""), scale)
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

-- What the band says of `item` (layout band.story): its name on one line, its text under it in at most `rows` rows
-- (shrunk from `scale` by layout.fit.step down to `min_scale`, then cut with an ellipsis) and, for an announced one,
-- its `coming` text on the last of them; the whole centred on `y`. Every run of the text is its own text line placed at
-- its measured width, so a row takes the whole width (no node box caps it).
local function DrawStory(item)
  local I, prio = S.L.band.story, Prio("band_text")
  local text, s, lines = Str({id = item.info, args = item.info_args}), I.scale, {}
  local rows = I.rows - (item.coming ~= nil and 1 or 0)
  while true do
    lines = Measured(text, I.w / s)
    if #lines <= rows or s - S.L.fit.step < I.min_scale then
      break
    end
    s = s - S.L.fit.step
  end
  lines = CutRows(lines, rows, I.w / s)
  local shown = #lines + (item.coming ~= nil and 1 or 0)
  local y = I.y - (I.title_gap + (shown - 1) * I.line) / 2
  FitLine(Str(item.title), I.x, y, I.w, I.title_scale, prio)
  y = y + I.title_gap
  for _, line in ipairs(lines) do
    local x = I.x
    for _, r in ipairs(line.runs) do
      x = x + (r.space and SpaceWidth() * s or 0)
      Line(r.text, x, y, s, prio, "left", S.L.text_soft)
      x = x + r.w * s
    end
    y = y + I.line
  end
  if item.coming ~= nil then
    FitLine(Str(item.coming), I.x, y, I.w, I.scale, prio, "left", S.L.colour.gold)
  end
end

-- What entry `item`'s progress line says: the announcement of one that is not in this version, when a complete one was
-- earned, else the label of what is counted; and its count («done / goal», nil without one).
local function ProgressTexts(item)
  if item.coming ~= nil then
    return Str(item.coming), nil
  end
  local done, goal = Progress(item)
  local label = item.earned and Str(item.earned_on) or ""
  if label == "" then
    label = Str((item.progress or {}).label)
  end
  return label, goal > 0 and string.format("%d / %d", done, goal) or nil
end

-- The levels of entry `item` in the band, one card each (layout band.levels): the grade's letter, the goal (of the level
-- being worked on, how far it is too) and a thin bar: green once reached, blue while it is worked on. A reached level
-- whose reward waits carries the claim mark, and a click on its card claims.
local function DrawLevels(item)
  local V, steps, text = S.L.band.levels, Steps(item), Prio("band_text")
  local n = #steps
  local w = math.min(V.card_w, (V.w - (n - 1) * V.gap) / math.max(1, n))
  local left = V.x + (V.w - n * w - (n - 1) * V.gap) / 2
  local done, goal = Progress(item)
  for i, step in ipairs(steps) do
    local x = left + (i - 1) * (w + V.gap)
    local cx, reached = x + w / 2, i <= (item.level or 0)
    local going = i == (item.level or 0) + 1 and item.coming == nil
    Round({x, V.y, w, V.h}, V.round, Prio("band_part"), going and "card_going" or "card")
    Line(tostring(step.letter or ""), cx, V.letter.y, V.letter.scale, text, "centre", step.colour)
    local count = string.format("%d", tonumber(step.goal) or 0)
    if going and goal > 0 then
      count = string.format("%d / %d", done, goal)
    end
    FitLine(count, cx, V.goal.y, w - 2 * V.goal.pad, V.goal.scale, text, "centre",
      not (reached or going) and S.L.text_soft or nil)
    Bar(x + V.bar.pad, V.bar.y, w - 2 * V.bar.pad, V.bar.h, LevelShare(item, i), Prio("band_mark"),
      reached and "reached" or "working")
    if step.claimable and S.D.claim ~= "" then
      Own(CLAIM, x + w - V.mark.right, V.mark.y, V.mark.size, V.mark.size, Prio("band_mark") + 1)
      Zone("claim", x, V.y, w, V.h)
    end
  end
end

-- The share of the way from the player's collector rank to the next one that is done (1 at the top rank), what is still
-- needed for it («» at the top) and the rank's colour.
local function Collector()
  local s = S.summary
  local colour = (S.src.colours or {})[s.letter] or "gold"
  if s.next == nil or s.next == "" then
    return 1, "", colour
  end
  return s.earned / math.max(1, s.earned + s.need), Text(T.NEXT, s.next, s.need), colour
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
    rarity = VRFW.card_style.card_rarity({param = param}), priority = Prio("band_text")})
  Kit.forget(N.card, idx, "pos")    -- the card module placed it: the kit's off-screen place is no longer current
  if not drawn then
    Kit.hide_off_screen(N.card, idx)
  end
end

-- The rewards of entry `item` in the band (layout band.rewards): the label, then each player card it gives (the card
-- surface's card, card_h high at its own width) and each item's own icon (the game's item icon of its id, of the game or
-- of any mod: Kit.item_icon) with «x<amount>» at its right. Up to two items stand in one row; more of them, or any beside
-- a card, in two; what is wider than the room is drawn smaller as a whole.
local function DrawRewards(item)
  local R, list = S.L.band.rewards, item.rewards
  if type(list) ~= "table" then
    return
  end
  FitLine(Str(list.label), R.x, R.y, R.w, R.scale, Prio("band_text"), "left", S.L.text_soft)
  local cards, items, natural = {}, {}, 0
  for _, c in ipairs(type(list.cards) == "table" and list.cards or {}) do
    local idx = #cards
    local w, h = CardSize(idx)
    if idx < S.C.card_pool and w ~= nil then
      cards[idx + 1] = {c = c, idx = idx, scale = R.card_h / h, w = w * R.card_h / h}
      natural = natural + cards[idx + 1].w + R.gap
    end
  end
  for _, r in ipairs(list) do
    if type(r.item) == "number" and #items < S.C.icon_pool then
      items[#items + 1] = {item = r.item, amount = string.format("x%d", tonumber(r.count) or 0)}
    end
  end
  local rows = (#cards > 0 or #items > 2) and 2 or 1
  local columns = {}                 -- the width of each column of items
  for i, r in ipairs(items) do
    local at = math.ceil(i / rows)
    if columns[at] == nil then
      columns[at] = 0
      natural = natural + R.icon + R.icon_gap + R.gap
    end
    local w = Width(r.amount, R.amount_scale)
    natural = natural + math.max(0, w - columns[at])
    columns[at] = math.max(columns[at], w)
  end
  local k = math.min(1, R.w / math.max(1, natural - R.gap))
  local x = R.x
  for _, one in ipairs(cards) do
    Card(one.c, one.idx, x + one.w * k / 2, R.card_y, one.scale * k)
    S.used.card = one.idx + 1
    x = x + (one.w + R.gap) * k
  end
  local layer, size = S.N.icon, R.icon * k
  for i, r in ipairs(items) do
    local at, y = math.ceil(i / rows), R.item_y + (i - 1) % rows * R.row
    Kit.item_icon(layer, i - 1, r.item, x + size / 2, y, size, size)
    Kit.set(layer, i - 1, "prio", VRFW.screen_kit.C.SET_PRIO, layer, i - 1, Prio("band_mark"), true)
    S.used.icon = i
    Line(r.amount, x + (R.icon + R.icon_gap) * k, y, R.amount_scale * k, Prio("band_text"))
    if i % rows == 0 then
      x = x + (R.icon + R.icon_gap + columns[at] + R.gap) * k
    end
  end
end

local function DrawPodium()
  local places = S.L.podium.places
  for i = math.min(#S.list, #places), 1, -1 do
    DrawPlace(places[i])
  end
  if #S.list > 1 then
    DrawArrows()
  end
  local b, side = S.L.band.box, VRFW.screen_space.side()
  Rect(b[1] - side, b[2], b[3] + 2 * side, b[4], Prio("band"), "bar", S.L.band.alpha)
  local item = Chosen()
  DrawStory(item)
  DrawLevels(item)
  DrawRewards(item)
end

-- How many rows of cells the list fills.
local function GridRows()
  return math.ceil(#S.list / S.L.grid.columns)
end

-- One cell of the grid, place `p` of the list with its left top at (x, y): the edge and light of its state, the trophy,
-- the level dots, the claim label or its mark, the name and the bar of the level being worked on.
local function DrawCell(p, x, y)
  local G, item, chosen = S.L.grid, ItemAt(p), p == S.at
  local e, cx, reached = chosen and G.focus or G.edge, x + G.w / 2, (item.level or 0) > 0
  local state = StateColour(item)
  local edge = chosen and "focus" or state
  if edge == item.colour then
    edge = {}
    for i = 1, 3 do
      edge[i] = item.colour[i] * G.edge_dim
    end
  end
  Rect(x, y, G.w, G.h, Prio("cell_edge"), edge)
  Rect(x + e, y + e, G.w - 2 * e, G.h - 2 * e, Prio("cell"), "cell")
  local light = G.h - G.plate - e
  Own("glow", cx, y + e + light / 2, G.w - 2 * e, light, Prio("cell_glow"), item.colour, reached and G.alpha or G.off_alpha)
  Trophy(item, cx, y + G.foot, G.scale, 1, Prio("cell_base"), Prio("cell_figure"))
  Rect(x + e, y + G.h - G.plate, G.w - 2 * e, G.plate - e, Prio("cell_part") - 1, "name_plate")
  LevelDots(item, x + G.dots.x, y + G.dots.y, G.dots, Prio("cell_mark"))
  local mark = MarkOf(item)
  if mark == CLAIM then
    local C = G.claim
    local word = Text(T.CLAIM)
    local w = Width(word, C.scale) + 2 * C.pad
    local mx = x + G.w - C.right - w / 2
    Own("pill", mx, y + C.y, w, C.h, Prio("cell_mark"), "claim")
    Line(word, mx, y + C.y, C.scale, Prio("cell_text"), "centre", S.L.claim_text)
  elseif mark ~= nil then
    Own(mark, x + G.mark.x, y + G.mark.y, G.mark.size, G.mark.size, Prio("cell_mark"))
  end
  FitLine(Str(item.title), cx, y + G.name.y, G.w - 2 * G.name.pad, G.name.scale, Prio("cell_text"), "centre",
    item.coming ~= nil and S.L.text_soft or nil)
  if not item.earned and item.coming == nil then
    local done, goal = Progress(item)
    Bar(x + G.bar.pad, y + G.bar.y, G.w - 2 * G.bar.pad, G.bar.h, goal > 0 and done / goal or 0, Prio("cell_part"), "working")
  end
  Zone("cell" .. p, x, y, G.w, G.h)
end

-- The line under the grid: the chosen entry's grade, name and progress, and the collector rank.
local function DrawStrip(item)
  local P, text = S.L.grid.strip, Prio("band_text")
  Round(P.box, P.round, Prio("band"), "card")
  local x = DrawLetter(item.letter, item.colour, P.letter_x, P.y, P.letter_scale, text) + P.gap
  x = x + FitLine(Str(item.title), x, P.y, P.name_w, P.name_scale, text) + 2 * P.gap
  local label, count = ProgressTexts(item)
  local tail = count ~= nil and Width(count, P.name_scale) + P.count_gap or 0
  x = x + FitLine(label, x, P.y, math.max(1, P.count_right - x - tail), P.scale, text, "left", S.L.text_soft)
  Line(count, x + P.count_gap, P.y, P.name_scale, text)
  local share, needs, colour = Collector()
  Line(Text(T.COLLECTOR, S.summary.letter), P.rank_x, P.y, P.scale, text, "right", type(colour) == "table" and colour or nil)
  Bar(P.bar_x, P.y, P.bar_w, P.bar_h, share, Prio("band_part"), share >= 1 and "reached" or "working")
  FitLine(needs, P.next_x, P.y, P.next_w, P.scale, text)
end

local function DrawGrid()
  local G, rows = S.L.grid, GridRows()
  for i = 0, G.columns * G.rows - 1 do
    local p = S.top * G.columns + i + 1
    if p <= #S.list then
      DrawCell(p, G.x + (i % G.columns) * G.pitch_x, G.y + math.floor(i / G.columns) * G.pitch_y)
    end
  end
  if rows > G.rows then
    local h = (G.rows - 1) * G.pitch_y + G.h
    Rect(G.scroll.x, G.y, G.scroll.w, h, Prio("cell_part"), "track")
    Rect(G.scroll.x, G.y + h * S.top / rows, G.scroll.w, h * G.rows / rows, Prio("cell_part") + 1, "gold")
  end
  DrawStrip(Chosen())
end

-- The label of tab `g` (EVERY or a group), its measured width at text scale 1 and what its icon takes before it (the
-- first tab has none).
local function TabParts(g)
  local group = S.src.groups[g] or {label = Text(T.FILTER .. FILTERS[1])}
  local label = Str(group.label)
  local pictured = type(group.icon_atlas) == "string" and group.icon_atlas ~= ""
  return {g = g, group = group, label = label, w = Width(label, 1), icon = pictured and S.L.tabs.icon + S.L.tabs.icon_gap or 0}
end

-- The top bar (layout header, tabs): every tab as icon and name, centred on the screen and spread over row_w (at most
-- `pad` on each side of one, at least min_pad; then the names shrink alike), the open one gold on a light plate with a
-- line under it, L2 and R2 at the ends; the chosen place of the open tab's list at the right.
local function DrawTabs()
  local H, Tb = S.L.header, S.L.tabs
  local side, over = VRFW.screen_space.side(), VRFW.screen_space.above()
  local text, part = Prio("bar_text"), Prio("bar_part")
  Rect(-side, -over, 1920 + 2 * side, H.h + over, Prio("bar"), "bar")
  local tabs, icons, names = {}, 0, 0
  for g = EVERY, #S.src.groups do
    local tab = TabParts(g)
    tabs[#tabs + 1] = tab
    icons, names = icons + tab.icon, names + tab.w
  end
  local free = Tb.row_w - icons
  local s = math.min(Tb.scale, (free - 2 * #tabs * Tb.min_pad) / math.max(1, names))
  local pad = math.min(Tb.pad, (free - names * s) / (2 * #tabs))
  local row = icons + names * s + 2 * #tabs * pad
  local left, y = Tb.centre_x - row / 2, H.h / 2
  for _, one in ipairs({{"l2", left - Tb.glyph_dx}, {"r2", left + row + Tb.glyph_dx}}) do
    Line(GLYPH[one[1]], one[2], y, Tb.glyph_scale, text, "centre")
    Zone(one[1], one[2] - H.h / 2, 0, H.h, H.h)
  end
  local x = left
  for _, tab in ipairs(tabs) do
    local w, open = tab.icon + tab.w * s + 2 * pad, tab.g == S.group
    if open then
      Rect(x, 0, w, H.h, part, "gold", Tb.open_alpha)
      Rect(x, H.h - Tb.line, w, Tb.line, part, "gold")
    end
    if tab.icon > 0 then
      Sprite(tab.group.icon_atlas, tab.group.icon_sprite, x + pad + Tb.icon / 2, y, Tb.icon, Tb.icon, part + 1,
        tab.group.icon_sprite)
    end
    FitLine(tab.label, x + pad + tab.icon, y, tab.w * s + 1, math.max(s, Tb.scale * S.L.fit.shrink), text, "left",
      open and S.L.colour.gold or S.L.text_soft)
    Zone("tab" .. tab.g, x, 0, w, H.h)
    x = x + w
  end
  Line(string.format("%d / %d", S.at, #S.list), H.count_right, y, H.count_scale, text, "right", S.L.colour.gold)
end

-- The control guide, centred in the bottom bar, each key a pointer zone; keys wider than the bar's room all shrink
-- alike, down to layout.fit.shrink of their scale. Accept is shown while the chosen entry's reward waits, else Select
-- while another one's does; the filter's key names the filter while it hides entries.
local function DrawHints()
  local H, b = S.L.hints, S.L.hints.box
  local side, under = VRFW.screen_space.side(), VRFW.screen_space.above()
  Rect(b[1] - side, b[2], b[3] + 2 * side, b[4] + under, Prio("bar"), "bar")
  local keys = {{Text(T.HINT_BACK), "back"}}
  if Claimable(Chosen()) then
    keys[#keys + 1] = {Text(T.HINT_CLAIM), "claim"}
  elseif S.D.claim ~= "" and (S.summary.claims or 0) > 0 then
    keys[#keys + 1] = {Text(T.HINT_NEXT), "next_claim"}
  end
  keys[#keys + 1] = {Text(S.view == PODIUM and T.HINT_GRID or T.HINT_PODIUM), "view"}
  local filter = Text(T.HINT_FILTER)
  if S.filter ~= FILTERS[1] then
    filter = filter .. ": " .. Text(T.FILTER .. S.filter)
  end
  keys[#keys + 1] = {filter, "filter"}
  local words, gaps = 0, (#keys - 1) * H.gap
  for _, key in ipairs(keys) do
    words = words + Width(key[1], 1)
  end
  local scale = H.scale * math.max(S.L.fit.shrink, math.min(1, (H.w - gaps) / math.max(1, words * H.scale)))
  local x = b[1] + (b[3] - words * scale - gaps) / 2
  for _, key in ipairs(keys) do
    Line(key[1], x, H.y, scale, Prio("bar_text"))
    local w = Width(key[1], scale)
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
  DrawRoom(S.view == PODIUM and S.L.room.bright or S.L.room.grid_bright)
  if Chosen() == nil then
    Line(Text(T.EMPTY), S.L.room.x, S.L.room.y, S.L.room.empty_scale, Prio("trophy_text"), "centre")
  elseif S.view == PODIUM then
    DrawPodium()
  else
    DrawGrid()
  end
  DrawTabs()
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

-- Scrolls the grid as little as it takes to show the chosen cell.
local function ScrollGrid()
  local G = S.L.grid
  local row = math.floor((math.max(1, S.at) - 1) / G.columns)
  S.top = math.max(row - G.rows + 1, math.min(S.top, row))
  S.top = math.max(0, math.min(S.top, GridRows() - G.rows))
end

-- Asks for the figures the next key can bring in, so they are loaded when it does: the podium's
-- next ones either side, or the grid's row before and after the ones shown. Only what was seen or comes next is ever loaded.
local function Preload()
  if #S.list == 0 then
    return
  end
  if S.view == PODIUM then
    local reach = math.min(S.L.podium.load, #S.list - 1)
    for step = -reach, reach do
      Kit.tex_ready((FigureOf(ItemAt(Around(step)))))
    end
    return
  end
  local G = S.L.grid
  for p = (S.top - 1) * G.columns + 1, (S.top + G.rows + 1) * G.columns do
    local item = ItemAt(p)
    if item ~= nil then
      Kit.tex_ready((FigureOf(item)))
    end
  end
end

-- Chooses place `p` of the list and draws.
local function Choose(p)
  S.at = p
  ScrollGrid()
  Preload()
  Sound(S.C.sound_move)
  Draw()
end

-- The place of entry `entry` in the list, nil when the list does not hold it.
local function PlaceOf(entry)
  for p, n in ipairs(S.list) do
    if n == entry then
      return p
    end
  end
  return nil
end

-- Reads the tab's list under the filter and the sort (CMND_VRFW_SHOWROOM_VIEW) and the collector summary; entry `entry` stays chosen when it is still listed, else the first one is.
local function Refresh(entry)
  local list, all, earned, claimable, locked = Command(VRFW.commands.VRFW_SHOWROOM_VIEW, S.D.key, S.group, S.filter, S.sort)
  S.list = Numbers(list)
  S.counts = {all = tonumber(all) or 0, earned = tonumber(earned) or 0, claimable = tonumber(claimable) or 0,
    locked = tonumber(locked) or 0}
  S.at = PlaceOf(entry) or math.min(1, #S.list)
  local _, letter, next_letter, need, claims, reached = Command(VRFW.commands.VRFW_SHOWROOM_SUMMARY, S.D.key)
  S.summary = {letter = letter or "", next = next_letter, need = tonumber(need) or 0, claims = tonumber(claims) or 0,
    earned = tonumber(reached) or 0}
  Log("list of group", S.group, "filter", S.filter, "sort", S.sort, "entries", #S.list, "view", S.view)
  ScrollGrid()
  Preload()
end

-- Reads the source's entries and loads them under the showroom's key; false when the source gives nothing.
local function LoadSource()
  local src = Command(VRFW.crc32(tostring(S.D.source)))
  if type(src) ~= "table" or type(src.items) ~= "table" or type(src.groups) ~= "table" then
    Log("open:", tostring(S.D.source), "gave no entries")
    return false
  end
  local n = tonumber(Command(VRFW.commands.VRFW_SHOWROOM_LOAD, S.D.key, src.entries or "", src.ranks or "")) or 0
  if n <= 0 then
    Log("open:", S.D.key, "refused its entries")
    return false
  end
  S.src = src
  return true
end

-- The names of LAYOUT_TABLES the layout lacks and the numbers of SCREEN_NUMBERS the settings lack, comma separated; nil
-- when nothing lacks.
local function MissingLayout(D)
  local missing = {}
  for _, key in ipairs(LAYOUT_TABLES) do
    if type(D.layout[key]) ~= "table" then missing[#missing + 1] = key end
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
  S.view = Listed(VIEWS, memory.view) and memory.view or VIEWS[1]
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
  for _, key in ipairs({"group_prev", "group_next", "popup", "next_claim", "view"}) do
    fn[crc("VRFW.showroom_" .. key)] = key
  end
  return {
    menu = crc(S.C.menu), anchor = crc("save01_02_list_item"), header = crc("mainmenu90_01_header"),
    guide_line = crc("mainmenu90_05_content_guide_line01"),
    cursor = crc("cmn05_01_cursor"), button_guide = crc("mainmenu01_06_base_button_guide"),
    button = crc("mainmenu01_07_button_guide"), back_arrow = crc("mainmenu01_10_return_arrow_button_guide"),
    background = crc("mainmenu90_00_background"), plate = crc("vrfw_showroom_plate"), text = crc("vrfw_showroom_text"),
    icon = crc("vrfw_showroom_icon"), card = crc("vrfw_showroom_card"),
    text_on = crc(line.TEXT_ON), text_off = crc(line.TEXT_OFF), row_meshes = mesh, functions = fn,
    left = crc("CMD_LEFT"), right = crc("CMD_RIGHT"), up = crc("CMD_UP"), down = crc("CMD_DOWN"),
  }
end

-- The game's layers this screen never shows: it draws its own ground, top bar and control guide.
local function Hidden(layer)
  local N = S.N
  return layer == N.background or layer == N.header or layer == N.guide_line or layer == N.cursor or layer == N.button_guide
    or layer == N.button or layer == N.back_arrow
end

-- The filter, sort and view the screen opens on the next time in this session.
local function Remember()
  Command(VRFW.commands.VRFW_SHOWROOM_REMEMBER, S.D.key, S.filter, S.sort, S.view)
end

-- Left / right: the next place, round from one end of the list to the other.
local function Along(step)
  if #S.list < 2 then
    Refused()
    return
  end
  Choose(Around(step))
end

-- Up / down in the grid: the same column a row away (the last cell of a shorter last row); the buzzer past the ends.
local function Across(step)
  local columns = S.L.grid.columns
  if S.view ~= GRID or #S.list == 0 then
    return
  end
  local row = math.floor((S.at - 1) / columns) + step
  if row < 0 or row >= GridRows() then
    Refused()
    return
  end
  Choose(math.min(S.at + step * columns, #S.list))
end

-- Opens tab `g` (EVERY or a group) on its first entry; the filter and the sort stay.
local function OpenGroup(g)
  S.group = g
  Refresh()
  Sound(S.C.sound_move)
  Draw()
end

-- L2 / R2: the previous / next tab (wrapping).
local function Group(step)
  OpenGroup((S.group + step) % (#S.src.groups + 1))
end

-- X: the other view of the same list.
local function SwitchView()
  S.view = S.view == PODIUM and GRID or PODIUM
  Remember()
  ScrollGrid()
  Preload()
  Sound(S.C.sound_pick)
  Draw()
end

-- The next place after the chosen one, round to it, whose reward waits; nil when none does.
local function NextWaiting()
  for step = 1, #S.list do
    local p = Around(step)
    if Claimable(ItemAt(p)) then
      return p
    end
  end
  return nil
end

-- Select: the next entry whose reward waits in this list, else in the first tab without a filter; the buzzer when none.
local function NextClaim()
  local p = NextWaiting()
  if p == nil and (S.summary.claims or 0) > 0 and (S.group ~= EVERY or S.filter ~= FILTERS[1]) then
    S.group, S.filter = EVERY, FILTERS[1]
    Remember()
    Refresh()
    p = NextWaiting()
  end
  if p == nil then
    Refused()
    return
  end
  Choose(p)
end

-- Reads the source again (after a claim) and keeps the chosen entry when it is still listed.
local function Reload()
  local entry = S.list[S.at]
  if not LoadSource() then
    S.ready, S.closing = false, {fading = false}
    return
  end
  Refresh(entry)
  Draw()
end

-- Accept: claims every waiting reward of the chosen entry (the declaration's claim command; the rewards are paid on a
-- later menu); nothing when no claim waits there.
local function Claim()
  local item = Chosen()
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
  Reload()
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
  Reload()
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
    add({label = Text(T.FILTER .. f), ticked = f == S.filter, note = tostring(S.counts[f] or 0)}, {filter = f})
    if f == S.filter then focus = #rows end
  end
  add({label = Text(T.SORT_BY), header = true}, nil)
  for _, s in ipairs(SORTS) do
    add({label = Text(T.SORT .. s), ticked = s == S.sort}, {sort = s})
  end
  return rows, acts, focus
end

-- Y: the filter and sort panel; a new filter or sort keeps the chosen entry when it is still listed.
local function PopupTask()
  Sound(S.C.sound_pick)
  local rows, acts, focus = PopupRows()
  local pick = VRFW.menu_input.while_off(S.N.menu, VRFW.list_panel.show, {rows = rows, focus = focus})
  coroutine.yield()            -- the key that closed the panel is not seen by the screen
  local act = pick ~= nil and acts[pick] or nil
  if act == nil then
    return
  end
  if act.claim_all then
    ClaimAll()
    return
  end
  S.filter, S.sort = act.filter or S.filter, act.sort or S.sort
  Remember()
  Refresh(S.list[S.at])
end

-- The arrow held down now (a key of ARROWS), nil when none is.
local function HeldArrow()
  local N, held = S.N, VRFW.key_repeat.held
  if held(N.left) then
    return "left"
  elseif held(N.right) then
    return "right"
  elseif held(N.up) then
    return "up"
  elseif held(N.down) then
    return "down"
  end
  return nil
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
  Ptr.reset()                  -- the click that closed the panel is no click on the screen
  S.beat:hold(HeldArrow())     -- nor is an arrow still held a move
end

local ACTIONS = {
  group_prev = function() Group(-1) end,
  group_next = function() Group(1) end,
  popup = function() Run(PopupTask) end,
  next_claim = function() if S.D.claim ~= "" then NextClaim() else Refused() end end,
  view = SwitchView,
}
local ARROWS = {
  left = function() Along(-1) end,
  right = function() Along(1) end,
  up = function() Across(-1) end,
  down = function() Across(1) end,
}

local function Leave()
  Sound(S.C.sound_back)
  Log("back")
  S.ready, S.closing = false, {fading = false}
end

-- A click on a pointer zone of a fixed id: the glyphs, the arrows, the keys of the guide and a level that
-- waits do what their key does.
local CLICKS = {
  l2 = ACTIONS.group_prev,
  r2 = ACTIONS.group_next,
  prev = ARROWS.left,
  next = ARROWS.right,
  filter = ACTIONS.popup,
  next_claim = ACTIONS.next_claim,
  view = ACTIONS.view,
  claim = Claim,
  back = Leave,
}

-- A click on the pointer zone `id`: a place of the podium is chosen, the chosen one claimed; a cell is
-- chosen and claimed when its reward waits; a tab opens its group; the others as CLICKS.
local function Click(id)
  Log("pointer", id)
  if CLICKS[id] ~= nil then
    CLICKS[id]()
    return
  end
  local kind, n = id:match("^(%a+)(%d+)$")
  n = tonumber(n)
  if kind == "tab" then
    if n ~= S.group then
      OpenGroup(n)
    end
  elseif kind == "cell" or kind == "place" then
    local chosen = n == S.at
    if not chosen then
      Choose(n)
    end
    if chosen or kind == "cell" then
      Claim()
    end
  end
end

-- One frame of the pointer over the zones of the last drawing: hovering a cell of the grid chooses it (on the podium a
-- place moves when it is chosen, so there only a click does), a click acts on its zone (Click), the wheel goes along
-- the podium or over the grid's rows.
local function PollPointer()
  Ptr.begin()
  for _, z in ipairs(S.zones) do
    Ptr.rect(z[1], z[2], z[3], z[4], z.id)
  end
  local ev = Ptr.poll()
  if not S.ready or S.task ~= nil or S.closing ~= nil then
    return
  end
  local hover = type(ev.hover) == "string" and tonumber(ev.hover:match("^cell(%d+)$")) or nil
  if hover ~= nil and hover ~= S.at then
    Choose(hover)
  end
  if type(ev.click) == "string" then
    Click(ev.click)
  elseif type(ev.wheel) == "number" then
    if S.view == GRID then
      Across(ev.wheel)
    else
      Along(ev.wheel)
    end
  end
end

-- One frame of leaving: a screen that is its own scene fades to black and resets to the title (which focuses the
-- button that opened it again); the title's top menu fades to black and closes (the title opens its main menu again,
-- no reset); a child screen closes.
local function CloseStep()
  local c = S.closing
  if S.top_menu and not c.faded then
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

-- Draws again once the textures a drawing waited for are in (the screen kit's redraw), while the screen is open.
local function DrawWhenOpen()
  if S.ready and not S.lost and S.closing == nil then
    Draw()
  end
end

-- The pool layers' instances are opened once the header layer opens (the screen's first layer).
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
  S.ready, S.closing, S.task, S.missing, S.texts = false, nil, nil, {}, {}
  local key, scene, top = VRFW.showroom.take()
  S.scene, S.top_menu = scene, top
  local ok, why = Load(key)
  if not ok then
    Log("open:", why, ": leaving")
    S.N, S.lost = nil, true
    return
  end
  S.N = Names()
  S.group, S.top, S.beat = EVERY, 0, VRFW.key_repeat.new()
  Kit = VRFW.screen_kit.new({log = Log, redraw = DrawWhenOpen})
  Ptr = Kit.pointer()
  Kit.texture(S.C.atlas)
  S.used = {plate = 0, text = 0, icon = 0, card = 0, plate_was = S.C.plate_pool, text_was = S.C.text_pool,
    icon_was = S.C.icon_pool, card_was = S.C.card_pool}
  VRFW.player_card.forget(S.N.card)
  Refresh()
  Log("open", S.D.key, "groups", #S.src.groups, "entries", #S.src.items, "view", S.view,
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
    Draw()
    -- the engine's free cursor (the virtual mouse) stays off: the pointer zones take the mouse
    Menu(VRFW.commands.SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE, false, false, true)
    Ptr.reset()
    S.beat:hold(HeldArrow())   -- an arrow still held from the menu before moves nothing
    S.ready = true
    if S.scene or S.top_menu then
      VRFW.reset.fade(false)   -- a root or top menu fades in once its first drawing is up
    end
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

-- One frame of the arrows: the press, then the held key's repeats.
local function PollArrows()
  local arrow = HeldArrow()
  if S.beat:beat(arrow, true) ~= nil and S.task == nil and S.closing == nil then
    Ptr.key_step()
    ARROWS[arrow]()
  end
end

-- frame-calls: the arrows (VRFW.key_repeat, VRFW.input_news) and the pointer (VRFW.pointer) are asked of the game only on
-- a frame with input or while an arrow is held; the screen is drawn on a change alone.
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
  if S.task == nil and S.ready then
    PollArrows()
  end
  if S.ready then
    PollPointer()
  end
end
