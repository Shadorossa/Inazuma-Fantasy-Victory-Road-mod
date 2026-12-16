-- basicqol_kit_designs_menu: the kit designs of the player (its [[VRFW.MenuScreen]] in menu.toml beside this file;
-- docs/mods/basicqol.md B3), over the kit picker whose four models show what is being done. Page «designs»: the saved
-- sets of four kits in the player's colours and what can be done with the focused one. Page «colours»: the colours of
-- one set, doll by doll, by colour or by section, with three sliders, ready colours and a typed code. VRFW keeps the
-- designs and makes the textures (docs/framework/kit-colours.md); this screen only asks it, and asks for the textures
-- when a colour has rested. It tells the picker its page and its kits by the menu event «BasicQOL.kit_designs».
-- Layout, sounds and the ready colours: BasicQOL's options.toml [config.kit_designs].
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

local MOD, CONFIG = "BasicQOL", "kit_designs."
local SCREEN = "basicqol_kit_designs_menu"
local PICKER_EVENT = "BasicQOL.kit_designs"
local CLOSED, DESIGNS, COLOURS = 0, 1, 2          -- the pages, as the picker hears them
local MARK = "mark"                               -- the crest and the texts of a kit, in a colours text
local LOOKS = 4
local LOOK_TEXTS = {"look_field_home", "look_keeper_home", "look_field_away", "look_keeper_away"}
local ACTIONS = {"wear", "colours", "copy", "rename", "delete"}
local SLIDER_TEXTS = {"hue", "saturation", "brightness"}

-- The layout: single numbers, boxes {left, top, width, height} and texts.
local NUMBERS = {"text_scale", "text_node_x", "priority_panel", "priority_row", "priority_part", "priority_mark",
  "priority_text", "design_step", "design_rows", "action_step", "row_step", "rows_shown", "swatch", "slider_step",
  "slider_pieces", "ready_side", "ready_step", "ready_columns", "doll_step", "rest_frames", "same_colour", "hue_step",
  "percent_step", "name_max"}
local BOXES = {"designs_panel", "design", "action", "colours_panel", "name_at", "tab", "row", "picker_at", "code_old", "code_new", "slider",
  "ready_at", "kit_at", "mine_at", "note_at", "doll"}
local SOUNDS = {"sound_move", "sound_pick", "sound_back", "sound_refused", "sound_wear"}

-- The fixed colours: the chosen tab, the frames, the slider knob, a kit without a colour and the fallback shapes. The
-- windows, rows and texts take VRFW UI palette roles (ROLE), so they follow the dark theme or the light mode.
local TINT = {
  tab = {0.1, 0.28, 0.93}, frame = {0.2, 0.86, 0.78}, light = {1, 1, 1}, dim = {0.35, 0.37, 0.4},
  arrow = {0.24, 0.9, 0.47}, tick = {0.1, 0.72, 0.42},
}
local ROLE = {panel = "panel_alt", row = "row", focus = "row_focus", text = "text", focus_text = "band_text", dim = "text_dim"}
local FALLBACK = {arrow = {"arrow_r", TINT.arrow}, change = {"arrow_r", TINT.light}, tick = {"circle", TINT.tick}}

local S = {}
local Kit, Ptr, Log, Base, L, N, K = nil, nil, nil, nil, nil, nil, nil

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function Ask(name, ...)
  return VRFW.host.command(K[name], ...)
end

local function Sound(name)
  VRFW.host.command(VRFW.commands.SND_PLAY_SE, L[name])
end

local function TextId(name)
  return "BasicQOL.kit_designs_" .. name
end

local function T(name, ...)
  return VRFW.text_fold.fill_template(Kit.text(TextId(name)), ...)
end

-- ---- the layout ----

local function LoadLayout()
  local function read(name, kind)
    return VRFW.host.config(MOD, CONFIG .. name, kind)
  end
  local out = {}
  for _, name in ipairs(NUMBERS) do
    out[name] = read(name, "number")
  end
  for _, name in ipairs(BOXES) do
    local x, y, w, h = read(name, "number")
    out[name] = {x = x, y = y, w = w or 0, h = h or 0}
  end
  for _, name in ipairs(SOUNDS) do
    out[name] = VRFW.crc32(read(name, "string"))
  end
  -- the ready colours, "FFFFFF=white": the colour and the name its text has
  out.ready = {}
  for _, word in ipairs({read("ready", "string")}) do
    local hex, name = string.match(word, "^(%x%x%x%x%x%x)=([%w_]+)$")
    out.ready[#out.ready + 1] = {rgb = tonumber(hex, 16), name = name}
  end
  return out
end

-- ---- colours ----

local function Rgb(n)
  return {VRFW.colour_pick.channels(n)}
end

-- How far apart two colours are: their most different channel (0..255).
local function Apart(a, b)
  local r1, g1, b1 = VRFW.colour_pick.channels(a)
  local r2, g2, b2 = VRFW.colour_pick.channels(b)
  return math.max(math.abs(r1 - r2), math.abs(g1 - g2), math.abs(b1 - b2)) * 255
end

-- The name of a colour: the nearest ready one's.
local function ColourName(n)
  local best, least = nil, nil
  local r, g, b = VRFW.colour_pick.channels(n)
  for _, ready in ipairs(L.ready) do
    local r2, g2, b2 = VRFW.colour_pick.channels(ready.rgb)
    local far = (r - r2) ^ 2 + (g - g2) ^ 2 + (b - b2) ^ 2
    if least == nil or far < least then
      best, least = ready.name, far
    end
  end
  return T("colour_" .. best)
end

-- A design's colours text ("FFEF61=1E6FD9 mark=FFFFFF") as section -> colour, and back.
local function ReadColours(text)
  local out = {}
  for section, hex in string.gmatch(text or "", "(%w+)=(%x+)") do
    out[section] = tonumber(hex, 16)
  end
  return out
end

local function WriteColours(colours)
  local words = {}
  for section, n in pairs(colours) do
    words[#words + 1] = section .. "=" .. string.format("%06X", n)
  end
  table.sort(words)
  return table.concat(words, " ")
end

-- The sections of kit `kit` in look `look`: nil while VRFW reads them (the feed asks for another drawing).
local function Sections(kit, look)
  return Ask("SECTIONS", kit, look)
end

-- The colours kit `kit` shows in `look` with the player's `colours`: each once, in the order of its sections, at most
-- `most`.
local function Shown(kit, look, colours, most)
  local out = {}
  for _, section in ipairs(Sections(kit, look) or {}) do
    local n = colours[section.id] or section.colour
    local new = true
    for _, known in ipairs(out) do
      new = new and Apart(known, n) > L.same_colour
    end
    if new then
      out[#out + 1] = n
    end
    if #out == most then
      break
    end
  end
  return out
end

-- ---- the designs ----

local function LoadDesigns()
  local list, worn = Ask("LIST", S.set)
  S.designs, S.worn = type(list) == "table" and list or {}, worn or 0
end

-- The arguments of a design's command: kit, colours text, four times.
local function LookArgs(kits, texts)
  local out = {}
  for i = 1, LOOKS do
    out[2 * i - 1], out[2 * i] = kits[i], texts[i]
  end
  return table.unpack(out, 1, 2 * LOOKS)
end

-- Tells the picker the page and the kits its models show; `again` = the player picks another four kits.
local function Tell(page, again, kits)
  kits = kits or {}
  VRFW.menu_event.emit(PICKER_EVENT, page, again == true, kits[1] or 0, kits[2] or 0, kits[3] or 0, kits[4] or 0)
end

-- The textures of `kits` in the colours `texts`, for the models behind the screen.
local function ShowKits(kits, texts)
  Ask("PREVIEW", S.set, LookArgs(kits, texts))
end

-- The design being coloured, as the commands take it.
local function EditedTexts()
  local texts = {}
  for i = 1, LOOKS do
    texts[i] = WriteColours(S.looks[i].colours)
  end
  return texts
end

local function EditedKits()
  local kits = {}
  for i = 1, LOOKS do
    kits[i] = S.looks[i].kit
  end
  return kits
end

local function Edited()
  return table.concat(EditedTexts(), "|")
end

local function FocusedDesign()
  return S.designs[S.design]
end

-- ---- drawing ----

local function Box(tint, x, y, w, h, priority, alpha)
  Base.swatch(tint, x + w / 2, y + h / 2, w, h, priority, alpha)
end

-- A box in VRFW UI palette role `role`'s colour.
local function Fill(role, x, y, w, h, priority, alpha)
  Base.fill(role, x + w / 2, y + h / 2, w, h, priority, alpha)
end

local function Shape(role, x, y, w, h)
  Base.plate(role, x, y, w, h, L.priority_mark)
end

-- Queues a line in palette role `role` (the window's text without one): the lines are drawn after every width was
-- measured (Base.width).
local function Line(text, x, y, scale, role)
  S.lines[#S.lines + 1] = {text, x, y, scale or 1, role or ROLE.text}
end

-- The text role of a line on a row: on the gold focused row, or on a plain one.
local function Ink(focused)
  return focused and ROLE.focus_text or ROLE.text
end

-- A line in the middle of a box's width, in palette role `role`.
local function Centred(text, x, w, y, scale, role)
  local width = Base.width(text, scale)
  Line(text, x + (w - (width or 0)) / 2, y, scale, role)
end

-- `text` cut with «...» until it fits `w`.
local function Fitted(text, w, scale)
  local width = Base.width(text, scale)
  if width == nil or width <= w then
    return text
  end
  return VRFW.text_fold.cut(text, math.max(1, math.floor(VRFW.text_fold.units(text) * w / width)))
end

-- The pointer's box `id`: hovering runs `hover`, a click runs `click`.
local function Zone(id, x, y, w, h, hover, click)
  S.zones[id] = {x = x + w / 2, y = y + h / 2, hw = w / 2, hh = h / 2}
  S.hover[id], S.click[id] = hover, click
end

local DrawAll

-- The first row shown of a list of `count` rows, `shown` at a time, so that `sel` is in sight.
local function Top(top, sel, count, shown)
  top = math.min(top, sel)
  top = math.max(top, sel - shown + 1)
  return math.max(1, math.min(top, count - shown + 1))
end

-- ---- page: the designs ----

local function DesignRow(i, y)
  local b, d = L.design, S.designs[i]
  local focused = i == S.design
  Fill(focused and ROLE.focus or ROLE.row, b.x, y, b.w, b.h, L.priority_row)
  if focused and S.area == "rows" then
    Shape("arrow", b.x - 20, y + b.h / 2, 24, 34)
  end
  local pad = 20
  if d == nil then
    Centred(T("pick_four"), b.x, b.w, y + b.h / 2, 1, Ink(focused))
    return
  end
  local chip, gap = L.swatch, 8
  local chips_x = b.x + b.w - pad - 40 - LOOKS * (chip + gap)
  -- a design whose kits are gone reads dimmed (it cannot be worn)
  local ink = (d.missing and not focused) and ROLE.dim or Ink(focused)
  Line(Fitted(d.name, chips_x - b.x - 2 * pad, 1), b.x + pad, y + b.h * 0.36, 1, ink)
  local state = d.missing and T("missing") or d.id == S.worn and T("worn") or ""
  if state ~= "" then
    Line(state, b.x + pad, y + b.h * 0.72, 0.7, ink)
  end
  for look = 1, LOOKS do
    local two = Shown(d.kits[look], look, ReadColours(d.colours[look]), 2)
    local x, cy = chips_x + (look - 1) * (chip + gap), y + (b.h - chip) / 2
    Box(two[1] ~= nil and Rgb(two[1]) or TINT.dim, x, cy, chip, chip, L.priority_part)
    if two[2] ~= nil then
      Box(Rgb(two[2]), x, cy + chip * 0.65, chip, chip * 0.35, L.priority_mark)
    end
  end
  if d.id == S.worn then
    Shape("tick", b.x + b.w - pad - 10, y + b.h / 2, 26, 26)
  end
end

local function FocusDesign(i)
  if i == S.design and S.area == "rows" then
    return
  end
  if i ~= S.design then
    S.design = i
    S.rest = L.rest_frames
  end
  S.area = "rows"
  Sound("sound_move")
  DrawAll()
end

local function FocusAction(i)
  if FocusedDesign() == nil or (S.area == "actions" and S.action == i) then
    return
  end
  S.area, S.action = "actions", i
  Sound("sound_move")
  DrawAll()
end

local DecideDesign, DecideAction, DecideRow, DecidePick

local function DrawDesigns()
  local p, b, a = L.designs_panel, L.design, L.action
  local count = #S.designs + 1
  Fill(ROLE.panel, p.x, p.y, p.w, p.h, L.priority_panel, 0.96)
  Line(T("title"), p.x + 46, p.y + 40, 1.1)
  S.top = Top(S.top, S.design, count, L.design_rows)
  for i = S.top, math.min(count, S.top + L.design_rows - 1) do
    local y = b.y + (i - S.top) * L.design_step
    DesignRow(i, y)
    Zone("design" .. i, b.x, y, b.w, b.h, function() FocusDesign(i) end, function() FocusDesign(i) DecideDesign() end)
  end
  local d = FocusedDesign()
  if d == nil then
    return
  end
  Line(Fitted(d.name, a.w, 0.9), a.x, a.y - 28, 0.9)
  for i, action in ipairs(ACTIONS) do
    local y = a.y + (i - 1) * L.action_step
    local focused = S.area == "actions" and S.action == i
    Fill(focused and ROLE.focus or ROLE.row, a.x, y, a.w, a.h, L.priority_row)
    Line(T(action), a.x + 18, y + a.h / 2, 0.9, Ink(focused))
    Zone("action" .. i, a.x, y, a.w, a.h, function() FocusAction(i) end, function() FocusAction(i) DecideAction() end)
  end
end

-- ---- page: the colours ----

-- The rows of the doll: its colours or its sections (S.tab), the crest and texts, and its own colours again. Each has
-- the section ids it changes.
local function BuildRows()
  local look = S.looks[S.doll]
  local sections = Sections(look.kit, S.doll)
  S.sections, S.rows = sections, {}
  for _, section in ipairs(sections or {}) do
    local title = section.name ~= "" and T("section_" .. section.name) or ""
    section.title = title ~= "" and title or T("section_other")
    local row = nil
    if S.tab == 1 then
      for _, known in ipairs(S.rows) do
        if Apart(known.own, section.colour) <= L.same_colour then
          row = known
          break
        end
      end
    end
    if row == nil then
      row = {own = section.colour, ids = {}, parts = {}}
      S.rows[#S.rows + 1] = row
    end
    row.ids[#row.ids + 1], row.parts[#row.parts + 1] = section.id, section.title
  end
  for _, row in ipairs(S.rows) do
    local colour, parts = ColourName(row.own), table.concat(row.parts, ", ")
    row.title, row.note = S.tab == 1 and colour or parts, S.tab == 1 and parts or colour
  end
  if #S.rows > 0 then
    S.rows[#S.rows + 1] = {ids = {MARK}, title = T("mark"), note = T("optional")}
    S.rows[#S.rows + 1] = {reset = true, title = T("reset")}
  end
  S.row = math.max(1, math.min(S.row, #S.rows))
end

-- The colour a row has now: the player's, its own, or nil and true when its sections have different ones.
local function RowColour(row)
  local colours, now = S.looks[S.doll].colours, nil
  for i, id in ipairs(row.ids) do
    local n = colours[id] or row.own
    if i > 1 and n ~= now then
      return nil, true
    end
    now = n
  end
  return now, false
end

local function Row()
  return S.rows[S.row]
end

-- The picker starts on the focused row's colour.
local function LoadPick()
  local row = Row()
  local n = row ~= nil and row.ids ~= nil and (RowColour(row) or row.own) or nil
  S.pick = VRFW.colour_pick.new(n or VRFW.colour_pick.parse("FFFFFF"), {hue = L.hue_step, percent = L.percent_step})
end

-- The lines of the picker: the code, the sliders and the rows of ready colours.
local function BuildLines()
  local lines = {{kind = "code"}}
  for i = 1, #SLIDER_TEXTS do
    lines[#lines + 1] = {kind = "slider", slider = i}
  end
  local columns = L.ready_columns
  local function add(list, at, label)
    for first = 1, #list, columns do
      local line = {kind = "ready", colours = {}, x = at.x, y = at.y + (first - 1) / columns * (L.ready_side + 10)}
      line.label = first == 1 and label or nil
      for k = first, math.min(#list, first + columns - 1) do
        line.colours[#line.colours + 1] = list[k]
      end
      lines[#lines + 1] = line
    end
  end
  local ready = {}
  for i, r in ipairs(L.ready) do
    ready[i] = r.rgb
  end
  add(ready, L.ready_at, "ready")
  add(Shown(S.looks[S.doll].kit, S.doll, {}, columns), L.kit_at, "of_kit")
  add(S.mine, L.mine_at, "of_mine")
  S.picks = lines
  S.line = math.min(S.line, #lines)
end

-- The colours of the saved designs, each once: what «of my designs» offers.
local function LoadMine()
  S.mine = {}
  local seen = {}
  for _, d in ipairs(S.designs) do
    for look = 1, LOOKS do
      for _, n in pairs(ReadColours(d.colours[look])) do
        if not seen[n] and #S.mine < L.ready_columns then
          seen[n] = true
          S.mine[#S.mine + 1] = n
        end
      end
    end
  end
end

local function FocusRow(i)
  if S.rows[i] == nil or (i == S.row and S.area == "rows") then
    return
  end
  S.area, S.row = "rows", i
  LoadPick()
  Sound("sound_move")
  DrawAll()
end

-- The focused row has something to choose a colour for.
local function CanPick()
  return Row() ~= nil and Row().ids ~= nil
end

local function FocusLine(i, column)
  if not CanPick() or S.picks[i] == nil or (S.area == "pick" and i == S.line and (column == nil or column == S.column)) then
    return
  end
  S.area, S.line, S.column = "pick", i, column or S.column
  Sound("sound_move")
  DrawAll()
end

-- The focused row takes colour `n` (nil = the kit's own); the models follow when it has rested.
local function Give(n)
  local colours = S.looks[S.doll].colours
  for _, id in ipairs(Row().ids) do
    colours[id] = n
  end
  S.rest = L.rest_frames
  DrawAll()
end

local function ChooseDoll(i)
  i = (i - 1) % LOOKS + 1
  if i == S.doll then
    return
  end
  S.doll, S.row, S.top, S.area = i, 1, 1, "rows"
  BuildRows()
  LoadPick()
  BuildLines()
  Sound("sound_move")
  DrawAll()
end

local function ChooseTab(i)
  S.tab, S.row, S.top, S.area = i, 1, 1, "rows"
  BuildRows()
  LoadPick()
  Sound("sound_move")
  DrawAll()
end

local function ColourRow(i, y)
  local b, row = L.row, S.rows[i]
  local focused = i == S.row
  Fill(focused and ROLE.focus or ROLE.row, b.x, y, b.w, b.h, L.priority_row)
  if focused and S.area == "rows" then
    Shape("arrow", b.x - 20, y + b.h / 2, 24, 34)
  end
  if row.reset then
    Centred(row.title, b.x, b.w, y + b.h / 2, 0.9, Ink(focused))
    return
  end
  local side, cy = L.swatch, y + (b.h - L.swatch) / 2
  local now, mixed = RowColour(row)
  if row.own ~= nil then
    Box(Rgb(row.own), b.x + 14, cy, side, side, L.priority_part)
    Shape("change", b.x + 14 + side + 14, y + b.h / 2, 12, 16)
  end
  if now ~= nil then
    Box(Rgb(now), b.x + 42 + side, cy, side, side, L.priority_part)
  end
  local text_x = b.x + 56 + 2 * side
  local room = b.x + b.w - text_x - 10
  Line(Fitted(row.title, room, 0.95), text_x, y + b.h * 0.34, 0.95, Ink(focused))
  Line(Fitted(mixed and T("mixed") or row.note, room, 0.72), text_x, y + b.h * 0.72, 0.72, Ink(focused))
end

local function DrawSlider(line, i)
  local b = L.slider
  local y = b.y + (line.slider - 1) * L.slider_step
  if S.area == "pick" and S.line == i then
    Box(TINT.frame, b.x - 10, y - 34, b.w + 20, b.h + 46, L.priority_row, 0.35)
  end
  Line(T(SLIDER_TEXTS[line.slider]), b.x, y - 18, 0.8)
  Line(tostring(S.pick:shown(line.slider)), b.x + b.w - 50, y - 18, 0.8)
  local piece = b.w / L.slider_pieces
  for k = 0, L.slider_pieces - 1 do
    Box(Rgb(S.pick:track(line.slider, (k + 0.5) / L.slider_pieces)), b.x + k * piece, y, piece + 1, b.h, L.priority_part)
  end
  Box(TINT.light, b.x + S.pick:fraction(line.slider) * b.w - 5, y - 4, 10, b.h + 8, L.priority_mark)
  Zone("line" .. i, b.x, y - 8, b.w, b.h + 16, nil, function()
    FocusLine(i)
    S.pick:place(line.slider, (Ptr.x - b.x) / b.w)
    Give(S.pick:get())
  end)
end

local function DrawReady(line, i)
  local side, step = L.ready_side, L.ready_step
  if line.label ~= nil then
    Line(T(line.label), line.x, line.y - 22, 0.85)
  end
  for k, n in ipairs(line.colours) do
    local x = line.x + (k - 1) * step
    if S.area == "pick" and S.line == i and math.min(S.column, #line.colours) == k then
      Fill(ROLE.text, x - 4, line.y - 4, side + 8, side + 8, L.priority_part)
    end
    Box(Rgb(n), x, line.y, side, side, L.priority_mark)
    Zone("ready" .. i .. "_" .. k, x, line.y, side, side, function() FocusLine(i, k) end, function()
      FocusLine(i, k)
      DecidePick()
    end)
  end
end

local function DrawPicker()
  local at, row = L.picker_at, Row()
  if not CanPick() then
    return
  end
  Line(Fitted(row.title, at.w, 1.1), at.x, at.y, 1.1)
  local old, new = L.code_old, L.code_new
  Line(T("original"), old.x, old.y - 20, 0.7)
  Line(T("new"), new.x, new.y - 20, 0.7)
  Box(row.own ~= nil and Rgb(row.own) or TINT.dim, old.x, old.y, old.w, old.h, L.priority_part)
  if S.area == "pick" and S.line == 1 then
    Box(TINT.frame, new.x - 5, new.y - 5, new.w + 10, new.h + 10, L.priority_row)
  end
  Box(Rgb(S.pick:get()), new.x, new.y, new.w, new.h, L.priority_part)
  Zone("line1", new.x, new.y, new.w, new.h, function() FocusLine(1) end, function()
    FocusLine(1)
    DecidePick()
  end)
  Line(VRFW.colour_pick.hex(S.pick:get()), new.x, new.y + new.h + 18, 0.75)
  for i, line in ipairs(S.picks) do
    if line.kind == "slider" then
      DrawSlider(line, i)
    elseif line.kind == "ready" then
      DrawReady(line, i)
    end
  end
  if row.parts ~= nil then
    local note = L.note_at
    Line(Fitted(T("changes", table.concat(row.parts, ", ")), note.w, 0.75), note.x, note.y, 0.75)
  end
end

local function DrawDolls()
  local b = L.doll
  for i = 1, LOOKS do
    local x = b.x + (i - 1) * L.doll_step
    local on = i == S.doll
    local tag_y = b.y + b.h - 72
    if on then
      local t = 4
      Box(TINT.frame, x, b.y, b.w, t, L.priority_part)
      Box(TINT.frame, x, b.y + b.h - t, b.w, t, L.priority_part)
      Box(TINT.frame, x, b.y, t, b.h, L.priority_part)
      Box(TINT.frame, x + b.w - t, b.y, t, b.h, L.priority_part)
    end
    Fill(on and ROLE.focus or ROLE.row, x + 8, tag_y, b.w - 16, 62, L.priority_row)
    local name = Fitted(T(LOOK_TEXTS[i]), b.w - 24, 0.75)
    Centred(name, x + 8, b.w - 16, tag_y + 18, 0.75, Ink(on))
    local look = S.looks[i]
    local colours = Shown(look.kit, i, look.colours, 3)
    for k, n in ipairs(colours) do
      Box(Rgb(n), x + b.w / 2 + (k - 1 - #colours / 2) * 28 + 2, tag_y + 34, 24, 22, L.priority_part)
    end
    Zone("doll" .. i, x, b.y, b.w, b.h, nil, function() ChooseDoll(i) end)
  end
end

local function DrawColours()
  local p, at, tab, b = L.colours_panel, L.name_at, L.tab, L.row
  Fill(ROLE.panel, p.x, p.y, p.w, p.h, L.priority_panel, 0.96)
  Line(Fitted(S.name ~= "" and S.name or T("new_design"), at.w, 1.1), at.x, at.y, 1.1)
  Line(T(LOOK_TEXTS[S.doll]), at.x, at.y + 34, 0.8)
  for i, name in ipairs({"tab_colours", "tab_sections"}) do
    local x = tab.x + (i - 1) * (tab.w + 10)
    if i == S.tab then
      Box(TINT.tab, x, tab.y, tab.w, tab.h, L.priority_row)
    else
      Fill(ROLE.row, x, tab.y, tab.w, tab.h, L.priority_row)
    end
    Centred(T(name), x, tab.w, tab.y + tab.h / 2, 0.85, Ink(i == S.tab))
    Zone("tab" .. i, x, tab.y, tab.w, tab.h, nil, function() ChooseTab(i) end)
  end
  if #S.rows == 0 then
    local lines = VRFW.text_fold.lines(T(S.sections == nil and "reading" or "no_palette"), 34)
    for i, text in ipairs(lines) do
      Line(text, b.x, b.y + 20 + (i - 1) * 32, 0.85)
    end
  end
  S.top = Top(S.top, S.row, #S.rows, L.rows_shown)
  for i = S.top, math.min(#S.rows, S.top + L.rows_shown - 1) do
    local y = b.y + (i - S.top) * L.row_step
    ColourRow(i, y)
    Zone("row" .. i, b.x, y, b.w, b.h, nil, function() FocusRow(i) DecideRow() end)
  end
  DrawDolls()
  DrawPicker()
end

-- ---- the footer ----

-- The prompts of what the focus is on: one entry per key, only the keys that do something there.
local function Prompts()
  local keys, ids = VRFW.menu_keys, VRFW.name_ids
  local function entry(text, icon, command)
    return {text = VRFW.crc32(TextId(text)), icon = icon, command = command}
  end
  local function glyph(name)
    return VRFW.crc32(TextId("glyph_" .. name))
  end
  local accept = {text = keys.TEXT_ACCEPT, icon = keys.GLYPH_ENTER, command = ids.CMD_ENTER}
  local back = {text = keys.TEXT_BACK, icon = keys.GLYPH_BACK, command = ids.CMD_BACK}
  if S.page == DESIGNS then
    if S.area == "rows" and FocusedDesign() ~= nil then
      return {accept, entry("key_swap", keys.GLYPH_FUNC3, ids.CMD_FUNC3), back}
    end
    return {accept, back}
  end
  if S.area == "pick" then
    local line = S.picks[S.line] or {}
    local sideways = {icon = glyph("left_right"), mouse = false}
    if line.kind == "slider" then
      sideways.text = VRFW.crc32(TextId("key_" .. SLIDER_TEXTS[line.slider]))
      return {sideways, accept, back}
    elseif line.kind == "ready" then
      sideways.text = VRFW.crc32(TextId("key_samples"))
      return {entry("key_use", keys.GLYPH_ENTER, ids.CMD_ENTER), sideways, back}
    end
    return {entry("key_code", keys.GLYPH_ENTER, ids.CMD_ENTER), back}
  end
  local out = {}
  if CanPick() then
    out[1] = entry("key_pick", keys.GLYPH_ENTER, ids.CMD_ENTER)
    out[2] = entry("key_original", keys.GLYPH_FUNC4, ids.CMD_FUNC4)
  else
    out[1] = accept
  end
  out[#out + 1] = entry(S.tab == 1 and "key_to_parts" or "key_to_colours", glyph("l1_r1"), ids.CMD_FUNCR1)
  out[#out + 1] = entry("key_doll", glyph("l2_r2"), ids.CMD_FUNCR2)
  out[#out + 1] = entry("key_save", keys.GLYPH_FUNC3, ids.CMD_FUNC3)
  out[#out + 1] = back
  return out
end

-- What the prompts depend on: the guide is written again only when it changes (a page, a tab, an area or a line kind).
local function PromptsKey()
  if S.page == DESIGNS then
    return table.concat({S.page, S.area, tostring(FocusedDesign() ~= nil)}, ":")
  end
  local line = S.area == "pick" and S.picks[S.line] or nil
  return table.concat({S.page, S.area, S.tab, tostring(CanPick()), line and line.kind or "-",
    line and line.slider or 0}, ":")
end

-- The guide: in the picker menu's guide layer when the picker opened the screen (one guide on screen), else its own.
local function UpdateButtonGuide()
  VRFW.footer_prompts.set(SCREEN, S.owner or N.menu, Prompts(), {guide = N.button_guide})
end

-- The screen's own layers it never shows (the header, the guide line) and, while it writes the picker menu's guide,
-- its own guide layers.
local function OwnHidden(layer)
  if layer == N.header or layer == N.background or layer == N.guide_line then
    return true
  end
  return S.owner ~= nil and (layer == N.button_guide or layer == N.button or layer == N.back_arrow)
end

local function DrawNow()
  S.zones, S.hover, S.click, S.lines = {}, {}, {}, {}
  Base.begin()
  if S.page == DESIGNS then
    DrawDesigns()
  else
    DrawColours()
  end
  for _, line in ipairs(S.lines) do
    Base.line(table.unpack(line))
  end
  Base.finish()
  Menu(VRFW.commands.SET_LAYER_VISIBLE, N.cursor, 0, false)
  Menu(VRFW.commands.SET_LAYER_VISIBLE, N.guide_line, 0, false)
  local prompts = PromptsKey()
  if S.prompts ~= prompts then
    S.prompts = prompts
    UpdateButtonGuide()
  end
end

function DrawAll()
  Base.safe_draw(DrawNow, Log, function() S.ready, S.lost = false, true end)
end

-- ---- what the player does ----

local function OpenDesigns(id)
  LoadDesigns()
  S.page, S.area, S.top, S.design, S.action = DESIGNS, "rows", 1, 1, 1
  for i, d in ipairs(S.designs) do
    if d.id == id then
      S.design = i
    end
  end
  local d = FocusedDesign()
  Tell(DESIGNS, false, d ~= nil and d.kits or nil)
  if d ~= nil then
    ShowKits(d.kits, d.colours)
  end
  S.rest = nil
end

-- The colours of design `d` ({ id, name, kits, colours }; id 0 = a new one).
local function OpenColours(d)
  S.page, S.area, S.doll, S.tab, S.row, S.top, S.line, S.column = COLOURS, "rows", 1, 1, 1, 1, 1, 1
  S.id, S.name, S.looks = d.id, d.name, {}
  for i = 1, LOOKS do
    S.looks[i] = {kit = d.kits[i], colours = ReadColours(d.colours[i])}
  end
  S.saved = Edited()
  LoadMine()
  BuildRows()
  LoadPick()
  BuildLines()
  Tell(COLOURS, false, d.kits)
  ShowKits(d.kits, d.colours)
  S.rest = nil
end

local function Leave(again)
  S.ready, S.closing = false, again and "again" or "back"
end

-- Runs fn in a coroutine Step resumes: what asks the game's windows.
local function Do(fn)
  S.task = coroutine.create(fn)
end

local function AskName(initial)
  return VRFW.question.name(initial, {title = VRFW.crc32(TextId("name_title")), max = L.name_max})
end

-- Saves the coloured design, asking a new one its name (none typed: the default name), and the team wears it; the
-- player is told either way. Answers true when it is kept.
local function Save()
  local name = S.name
  if name == "" then
    local default = T("default_name", #S.designs + 1)
    local typed = AskName(default)
    name = type(typed) == "string" and typed or default
    Log("save: name", tostring(typed), "->", name)
  end
  local id = Ask("SAVE", S.id, name, LookArgs(EditedKits(), EditedTexts()))
  local saved = type(id) == "number" and id ~= 0
  local worn = saved and Ask("WEAR", S.set, id) == true
  Log("save: design", S.id, "for set", S.set, "->", tostring(id), worn and "worn" or "not worn")
  if not saved then
    Sound("sound_refused")
    VRFW.question.notice(T("not_saved"))
    return false
  end
  Sound("sound_wear")
  S.name = name
  OpenDesigns(id)
  DrawAll()
  VRFW.question.notice(T("saved", name))
  return true
end

-- Back from the colours: what was changed is saved or not, as the player says; a window closed without an answer stays.
local function LeaveColours()
  if Edited() ~= S.saved then
    local yes, button = VRFW.question.ask(T("ask_save"))
    if yes then
      Save()
      return
    end
    if button ~= 1 then
      return
    end
  end
  if #S.designs == 0 then
    Leave(false)
    return
  end
  OpenDesigns(S.id)
  DrawAll()
end

-- The design with its home and away kits exchanged: each look takes the other side's kit of its role as that kit's twin,
-- which looks on this side as it looked on the other. nil when a coloured kit has no twin.
local function Swapped(d)
  local kits, colours = {}, {}
  for look = 1, LOOKS do
    local other = (look + 1) % LOOKS + 1
    local twin = Ask("TWIN", d.kits[other]) or 0
    if twin == 0 and d.colours[other] ~= "" then
      return nil
    end
    kits[look], colours[look] = twin ~= 0 and twin or d.kits[other], d.colours[other]
  end
  return kits, colours
end

local function SwapDesign()
  local d = FocusedDesign()
  local kits, colours = nil, nil
  if d ~= nil and not d.missing then
    kits, colours = Swapped(d)
  end
  if kits == nil then
    Sound("sound_refused")
    if d ~= nil then
      Do(function() VRFW.question.notice(T("no_twin")) end)
    end
    return
  end
  if Ask("SAVE", d.id, d.name, LookArgs(kits, colours)) == d.id then
    Sound("sound_pick")
    OpenDesigns(d.id)
  else
    Sound("sound_refused")
  end
  DrawAll()
end

function DecideDesign()
  if FocusedDesign() == nil then
    Sound("sound_pick")
    Leave(true)
    return
  end
  FocusAction(1)
end

local DO = {}

function DO.wear(d)
  if Ask("WEAR", S.set, d.id) == true then
    Sound("sound_wear")
    LoadDesigns()
    DrawAll()
  else
    Sound("sound_refused")
  end
end

function DO.colours(d)
  Sound("sound_pick")
  OpenColours(d)
  DrawAll()
end

function DO.copy(d)
  local id = Ask("SAVE", 0, T("copy_name", d.name), LookArgs(d.kits, d.colours))
  if type(id) == "number" and id ~= 0 then
    Sound("sound_pick")
    OpenDesigns(id)
    DrawAll()
  else
    Sound("sound_refused")
    Do(function() VRFW.question.notice(T("not_saved")) end)
  end
end

function DO.rename(d)
  Do(function()
    local name = AskName(d.name)
    if name and Ask("NAME", d.id, name) == true then
      LoadDesigns()
      DrawAll()
    end
  end)
end

function DO.delete(d)
  Do(function()
    if VRFW.question.ask(T("ask_delete", d.name)) == true and Ask("DELETE", d.id) == true then
      Sound("sound_pick")
      OpenDesigns(0)
      DrawAll()
    end
  end)
end

function DecideAction()
  local d = FocusedDesign()
  if d ~= nil then
    Log("design", d.id, ACTIONS[S.action])
    DO[ACTIONS[S.action]](d)
  end
end

function DecideRow()
  local row = Row()
  if row == nil then
    Sound("sound_refused")
  elseif row.reset then
    S.looks[S.doll].colours = {}
    S.rest = L.rest_frames
    Sound("sound_pick")
    DrawAll()
  else
    FocusLine(S.line)
  end
end

function DecidePick()
  local line = S.picks[S.line]
  if line.kind == "ready" then
    S.pick:set(line.colours[math.min(S.column, #line.colours)])
    Sound("sound_pick")
    Give(S.pick:get())
  elseif line.kind == "slider" then
    S.area = "rows"
    Sound("sound_pick")
    DrawAll()
  else
    Do(function()
      local text = VRFW.question.name(VRFW.colour_pick.hex(S.pick:get()), {title = VRFW.crc32(TextId("code_title")), max = 7})
      if not text then
        return
      end
      local n = VRFW.colour_pick.parse(text)
      if n == nil then
        Sound("sound_refused")
        VRFW.question.notice(T("bad_code"))
        return
      end
      S.pick:set(n)
      Give(n)
    end)
  end
end

local function Decide()
  if S.page == DESIGNS then
    if S.area == "rows" then DecideDesign() else DecideAction() end
  elseif S.area == "rows" then
    DecideRow()
  else
    DecidePick()
  end
end

local function Back()
  Sound("sound_back")
  if S.area ~= "rows" then
    S.area = "rows"
    DrawAll()
  elseif S.page == COLOURS then
    Do(LeaveColours)
  else
    Leave(false)
  end
end

local function MoveVertical(step)
  if S.page == DESIGNS and S.area == "rows" then
    FocusDesign(math.max(1, math.min(#S.designs + 1, S.design + step)))
  elseif S.page == DESIGNS then
    FocusAction(math.max(1, math.min(#ACTIONS, S.action + step)))
  elseif S.area == "rows" then
    FocusRow(S.row + step)
  else
    FocusLine(S.line + step)
  end
end

local function MoveSideways(step)
  if S.area == "rows" then
    if step > 0 and S.page == DESIGNS then
      FocusAction(1)
    elseif step > 0 then
      FocusLine(S.line)
    end
    return
  end
  local line = S.page == COLOURS and S.picks[S.line] or nil
  if line ~= nil and line.kind == "slider" then
    S.pick:nudge(line.slider, step)
    Give(S.pick:get())
    return
  end
  local column = line ~= nil and line.kind == "ready" and math.min(S.column, #line.colours) + step or 0
  if column < 1 then
    S.area = "rows"
    Sound("sound_move")
    DrawAll()
  elseif line.colours[column] ~= nil then
    FocusLine(S.line, column)
  end
end

local function KeyX()
  if S.page == COLOURS and CanPick() then
    Sound("sound_pick")
    Give(nil)
    LoadPick()
    DrawAll()
  end
end

local function KeyY()
  if S.page == DESIGNS then
    SwapDesign()
  else
    Do(Save)
  end
end

-- ---- the screen's callbacks ----

-- Runs fn(); a failure is logged with `what` and closes the screen on the next frame (Step), which tells the picker it
-- closed: an error in the screen's own open or events never leaves it up without answering a key (install140: the
-- open stopped half way, the picker kept waiting for the screen and the game took no key). True when fn ran.
local function Guarded(what, fn)
  local ok, why = pcall(fn)
  if not ok then
    Log(what, "failed: closing:", tostring(why))
    S.ready, S.lost = false, true
  end
  return ok
end

-- VRFW read the sections of a kit: what waited for them is drawn.
local function SectionsRead()
  if not S.ready then
    Log("sections read before the screen was ready: drawn when it opens")
    return
  end
  Guarded("sections", function()
    if S.page == COLOURS then
      if S.sections == nil then
        BuildRows()
        LoadPick()
      end
      BuildLines()
      Log("sections read:", S.sections ~= nil and #S.sections or "none yet", "of doll", S.doll, "->", #S.rows, "rows")
    end
    DrawAll()
  end)
end

-- Opens the first page: the colours of the four kits just picked, else the saved designs.
local function OpenFirst()
  LoadDesigns()
  if S.given[1] ~= 0 then
    OpenColours({id = 0, name = "", kits = S.given, colours = {"", "", "", ""}})
  else
    OpenDesigns(S.worn)
  end
end

function OnInit()
  Log = VRFW.logger.new("kit_designs")
  S = {page = DESIGNS, designs = {}, worn = 0, zones = {}, hover = {}, click = {}, rows = {}, picks = {}, given = {},
    design = 1, ready = false, lost = false}
  L = LoadLayout()
  local crc = VRFW.crc32
  K = {LIST = crc("CMND_VRFW_KIT_DESIGNS"), SAVE = crc("CMND_VRFW_KIT_DESIGN_SAVE"), NAME = crc("CMND_VRFW_KIT_DESIGN_NAME"),
    DELETE = crc("CMND_VRFW_KIT_DESIGN_DELETE"), WEAR = crc("CMND_VRFW_KIT_DESIGN_WEAR"),
    PREVIEW = crc("CMND_VRFW_KIT_DESIGN_PREVIEW"), SECTIONS = crc("CMND_VRFW_KIT_SECTIONS"),
    TWIN = crc("CMND_BASICQOL_KIT_AWAY_TWIN")}
  S.set = VRFW.param.take("BasicQOL.KitDesigns.Set") or 0
  for i = 1, LOOKS do
    S.given[i] = VRFW.param.get_u32("BasicQOL.KitDesigns.Kit" .. i) or 0
  end
  local owner = VRFW.param.get_u32("BasicQOL.KitDesigns.Guide") or 0
  S.owner = owner ~= 0 and owner or nil
  Base = VRFW.list_screen.new({plate = "basicqol_kit_designs_plate", text = "basicqol_kit_designs_text"})
  N = Base.names()
  N.menu = crc(SCREEN)
  N.keys = {
    [crc("BasicQOL.kit_designs_up")] = function() MoveVertical(-1) end,
    [crc("BasicQOL.kit_designs_down")] = function() MoveVertical(1) end,
    [crc("BasicQOL.kit_designs_left")] = function() MoveSideways(-1) end,
    [crc("BasicQOL.kit_designs_right")] = function() MoveSideways(1) end,
    [crc("BasicQOL.kit_designs_tab")] = function() if S.page == COLOURS then ChooseTab(3 - S.tab) end end,
    [crc("BasicQOL.kit_designs_doll_previous")] = function() if S.page == COLOURS then ChooseDoll(S.doll - 1) end end,
    [crc("BasicQOL.kit_designs_doll_next")] = function() if S.page == COLOURS then ChooseDoll(S.doll + 1) end end,
    [crc("BasicQOL.kit_designs_x")] = KeyX,
    [crc("BasicQOL.kit_designs_y")] = KeyY,
  }
  if Kit ~= nil then
    Kit.reset()
  end
  Kit = VRFW.screen_kit.new({log = Log, fallback = FALLBACK})
  Ptr = Kit.pointer()
  Base.start(Kit, L)
  VRFW.menu_event.listen("VRFW.kit_sections", SCREEN, SectionsRead)
end

function OnSetupLayer(layer, idx)
  Kit.forget()
  if layer == N.header then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    local why = Base.open_pools()
    if why ~= nil then
      Log("open:", why, ": closing")
      S.lost = true
    else
      Log("set up: pools open, waiting for the list anchor")
    end
  elseif Base.setup_layer(layer, idx) then
    return
  elseif OwnHidden(layer) then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  elseif layer == N.button_guide then
    UpdateButtonGuide()
  end
end

function OnOpenLayer(layer, idx)
  Kit.forget()
  if Base.is_anchor_open(layer, idx) then
    Base.open_anchor()
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.background, 0, false)
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    if not Guarded("open", OpenFirst) then
      return
    end
    DrawAll()
    Base.ready(Ptr)
    S.ready = not S.lost
    Log("open: set", S.set, S.page == COLOURS and "colours of kits" or "saved designs", table.concat(S.given, ","),
      "designs", #S.designs, "sections", S.page ~= COLOURS and "-" or S.sections ~= nil and "read" or "being read",
      S.ready and "input taken" or "closing")
  elseif OwnHidden(layer) then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  end
end

-- Accept on what has the focus (a pointer click is handled by PollPointer).
local function Accept()
  if not S.ready or S.task ~= nil then
    return
  end
  Kit.key_reported("ENTER")
  if not Ptr.owns() then
    Decide()
  end
end

function OnDecideFocus()
  Accept()
end

function OnEnter(layer)
  if Base.is_footer(layer) then
    return 1
  end
  Accept()
end

function OnFunction(a1, a2)
  local run = N.keys[a1] or N.keys[a2]
  if run ~= nil and S.ready and S.task == nil then
    Ptr.key_step()
    run()
  end
  return 1
end

function OnBack()
  if S.ready and S.task == nil then
    Back()
  end
  return 1
end

-- One frame of what waits for a window of the game (its own coroutine steps).
local function TaskStep()
  local ok, why = coroutine.resume(S.task)
  if not ok then
    Log("failed:", tostring(why))
  end
  if not ok or coroutine.status(S.task) == "dead" then
    S.task = nil
    Ptr.reset()              -- a button still held from the window is no click
  end
end

local function CloseNow()
  local again = S.closing == "again"
  S.closing, S.lost = nil, false
  Base.release()
  Tell(CLOSED, again)
  VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, N.menu)
end

-- The kits or colours in focus have rested: their textures are made.
local function Rested()
  if S.page == COLOURS then
    ShowKits(EditedKits(), EditedTexts())
    return
  end
  local d = FocusedDesign()
  if d ~= nil then
    Tell(DESIGNS, false, d.kits)
    ShowKits(d.kits, d.colours)
  end
end

function Step()
  if S.lost or S.closing ~= nil then
    CloseNow()
    return
  end
  if not S.ready then
    return
  end
  if S.rest ~= nil then
    S.rest = S.rest - 1
    if S.rest <= 0 then
      S.rest = nil
      Rested()
    end
  end
  if S.task ~= nil then
    TaskStep()
    return
  end
  local ev = Kit.poll_pointer(S.zones)
  if ev.click ~= nil and S.click[ev.click] ~= nil then
    Kit.key_reported("ENTER")
    S.click[ev.click]()
  elseif ev.hover ~= nil and S.hover[ev.hover] ~= nil then
    S.hover[ev.hover]()
  elseif type(ev.wheel) == "number" then
    MoveVertical(ev.wheel < 0 and -1 or 1)
  end
end
