-- vrfw_side_select_menu: which side each local device plays on (its [[VRFW.MenuScreen]] in menu.toml beside this file;
-- docs/framework/local-multiplayer-sides.md). The two teams at the top; under them a row per device, whose chip slides
-- between three columns: your team, not playing, rival. Every device moves its own chip: CMND_VRFW_LOCAL_SEATS lists the
-- devices and their new left / right presses. The sides are a draft of this screen until Accept keeps them
-- (CMND_VRFW_LOCAL_SEATS_SET); Back changes nothing. Opened by VRFW.side_select.open, which names the two teams.
-- Layout, colours and sounds: VRFW's options.toml [config.side_select].
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

local MOD, CONFIG = "VRFW", "side_select."
local SCREEN = "vrfw_side_select_menu"
local TEXT = "vrfw_side_select_"
-- The sides, as the commands name them.
local NOBODY, YOURS, RIVAL = -1, 0, 1
-- The columns, left to right.
local COLUMNS = {
  {side = YOURS, title = "yours", colour = "yours_colour"},
  {side = NOBODY, title = "nobody", colour = "cell"},
  {side = RIVAL, title = "rival", colour = "rival_colour"},
}
local COLUMN_OF = {[YOURS] = 1, [NOBODY] = 2, [RIVAL] = 3}
local VALUES_PER_DEVICE = 4                  -- id, number, side, step
-- What the screen leaves for its opener (Patches/all/083_side_select.lua).
local KEPT, BACK, LOST = 1, 0, -1

local NUMBERS = {"text_scale", "text_node_x", "text_box", "char_w", "line_h", "least_scale", "centre_x", "centre_y",
  "panel_w", "pad", "edge", "gap", "title_h", "title_scale", "team_h", "crest_size", "name_y", "name_scale", "count_y",
  "versus_y", "versus_scale", "rows_h", "row_step", "row_gap", "status_h", "column_step", "column_w", "column_alpha",
  "line_w", "line_alpha", "chip_w", "chip_edge", "icon_w", "icon_h", "tag_w", "arrow_w", "arrow_h", "arrow_dx",
  "arrow_zone", "slide_frames", "dim", "priority_dim", "priority_panel", "priority_column", "priority_chip",
  "priority_text"}
local COLOURS = {"dim_colour", "yours_colour", "rival_colour", "chip_colour", "idle_colour", "icon_colour",
  "arrow_colour"}
local SOUNDS = {"sound_move", "sound_pick", "sound_back", "sound_refused"}

local S = {}
local Kit, Ptr, Log, Base, L, N = nil, nil, nil, nil, nil, nil

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function Sound(name)
  VRFW.host.command(VRFW.commands.SND_PLAY_SE, L[name])
end

local function T(name, ...)
  return VRFW.text_fold.fill_template(Kit.text(TEXT .. name), ...)
end

local function LoadLayout()
  local out = VRFW.list_screen.layout(MOD, CONFIG, {numbers = NUMBERS, boxes = {}, sounds = SOUNDS})
  for _, name in ipairs(COLOURS) do
    out[name] = {VRFW.host.config(MOD, CONFIG .. name, "number")}
  end
  return out
end

-- ---- the devices and their sides ----

-- How many devices of the draft play on `side`.
local function CountOf(side)
  local n = 0
  for _, d in ipairs(S.devices) do
    if S.sides[d.id] == side then
      n = n + 1
    end
  end
  return n
end

-- Whether a device may go to `column`: the rule in use may have no people in the rival's team.
local function Open(column)
  return column.side == NOBODY or S.max[column.side] > 0
end

-- Moves device `id` one column (`step` -1 left, 1 right); a move into a full team is refused. Answers whether it moved.
local function Move(id, step)
  local column = COLUMNS[COLUMN_OF[S.sides[id]] + step]
  if column == nil or not Open(column) then
    return false
  end
  if column.side ~= NOBODY and CountOf(column.side) >= S.max[column.side] then
    Sound("sound_refused")
    return false
  end
  S.sides[id] = column.side
  Sound("sound_move")
  return true
end

-- Reads the devices again; answers the new presses as {{id, step}} and whether a device came or went, or nil when the
-- command gives no answer. A device new to the screen takes the side the command names, or none when that team is full;
-- one that left keeps its place for its return.
local function Read()
  local r = table.pack(VRFW.host.try_command(VRFW.commands.VRFW_LOCAL_SEATS))
  local max, count = {[YOURS] = r[2], [RIVAL] = r[3]}, r[4]
  if r[1] ~= true or type(count) ~= "number" then
    return nil
  end
  local devices, presses, fresh, changed = {}, {}, {}, count ~= #S.devices
  for i = 1, count do
    local at = 4 + (i - 1) * VALUES_PER_DEVICE
    local id, number, side, step = r[at + 1], r[at + 2], r[at + 3], r[at + 4]
    local was = S.devices[i]
    devices[i] = {id = id, number = number}
    changed = changed or was.id ~= id or was.number ~= number
    if S.sides[id] == nil then
      fresh[#fresh + 1] = {id = id, side = COLUMN_OF[side] ~= nil and side or NOBODY}
    end
    if step == -1 or step == 1 then
      presses[#presses + 1] = {id = id, step = step}
    end
  end
  S.max, S.devices = max, devices
  for _, f in ipairs(fresh) do
    S.sides[f.id] = (f.side ~= NOBODY and CountOf(f.side) >= max[f.side]) and NOBODY or f.side
  end
  return presses, changed
end

-- ---- drawing ----

-- How many people play on `side`, in words; the AI when none does.
local function CountText(side)
  local n = CountOf(side)
  if n == 0 then
    return T("ai")
  end
  return n == 1 and T("player") or T("players", n)
end

local DrawAll

-- The middle of column `i`.
local function ColumnX(i)
  return L.centre_x + (i - (#COLUMNS + 1) / 2) * L.column_step
end

-- The top of column `i` from y down: a team's crest, name and people, or «VS» over the column of who does not play.
local function ColumnTop(i, column, y)
  local x, room = ColumnX(i), L.column_w - 2 * L.gap
  if column.side == NOBODY then
    Base.text(T("against"), x, y + L.versus_y, {scale = L.versus_scale, align = "centre", room = room})
    Base.text(T(column.title), x, y + L.count_y, {align = "centre", room = room, role = "text_dim"})
    return
  end
  local team = S.teams[column.side]
  if team.crest ~= "" then
    Base.sprite(VRFW.atlases.EMBLEM_FOLDER .. team.crest .. ".g4tx", team.crest, x, y + L.gap + L.crest_size / 2,
      L.crest_size, L.crest_size, L.priority_chip)
  end
  Base.text(team.name ~= "" and team.name or T(column.title), x, y + L.name_y,
    {scale = L.name_scale, align = "centre", room = room})
  Base.text(CountText(column.side), x, y + L.count_y, {align = "centre", room = room})
end

-- The chip of device `d`, `h` px high with its middle at y: its icon and name, the number and colour of its person
-- (`person`, nil = it does not play) and the arrows to the columns it can go to.
local function Chip(d, person, y, h)
  local at = COLUMN_OF[S.sides[d.id]]
  S.slide:to(d.id, ColumnX(at))
  local x = S.slide:value(d.id)
  local left, colour = x - L.chip_w / 2, person ~= nil and VRFW.local_people.colour(person) or L.idle_colour
  local scale = math.min(1, h / (L.line_h * L.text_scale))
  local icon_h = math.min(L.icon_h, h - 2 * L.chip_edge)
  local tag_w = person ~= nil and L.tag_w or 0
  local name_x = left + 2 * L.gap + L.icon_w
  Base.shape("square", colour, x, y, L.chip_w, h, L.priority_chip)
  Base.shape("square", person ~= nil and L.chip_colour or L.idle_colour, x, y, L.chip_w - 2 * L.chip_edge,
    h - 2 * L.chip_edge, L.priority_chip)
  Base.shape(d.number == 0 and "keyboard" or "pad", L.icon_colour, left + L.gap + L.icon_w / 2, y,
    icon_h * L.icon_w / L.icon_h, icon_h, L.priority_chip)
  Base.text(d.number == 0 and T("keyboard") or T("pad", d.number), name_x, y,
    {scale = scale, room = left + L.chip_w - tag_w - L.gap - name_x, role = "plate_ink"})
  if person ~= nil then
    local tag_x = left + L.chip_w - tag_w / 2
    Base.shape("square", colour, tag_x, y, tag_w, h, L.priority_chip)
    Base.text(VRFW.local_people.name(person), tag_x, y, {scale = scale, align = "centre", room = tag_w, role = "plate_ink"})
  end
  for _, step in ipairs({-1, 1}) do
    if COLUMNS[at + step] ~= nil and Open(COLUMNS[at + step]) then
      local ax = x + step * (L.chip_w / 2 + L.arrow_dx)
      Base.shape(step < 0 and "arrow_l" or "arrow_r", L.arrow_colour, ax, y, L.arrow_w, math.min(L.arrow_h, h),
        L.priority_chip)
      Base.zone(d.id .. ":" .. step, ax - L.arrow_zone / 2, y - h / 2, L.arrow_zone, h, nil, function()
        if Move(d.id, step) then
          DrawAll()
        end
      end)
    end
  end
end

-- The devices' rows from y down, `step` px each: a line across and the chip on it. The people count in row order over
-- both teams, as the match counts them.
local function Rows(y, step)
  local person = 0
  for i, d in ipairs(S.devices) do
    local row_y, plays = y + (i - 0.5) * step, S.sides[d.id] ~= NOBODY
    person = person + (plays and 1 or 0)
    Base.shape("square", "text_dim", L.centre_x, row_y, L.panel_w - 2 * L.pad, L.line_w, L.priority_column, L.line_alpha)
    Chip(d, plays and person or nil, row_y, step - L.row_gap)
  end
end

local function DrawNow()
  Base.begin()
  local count = #S.devices
  local step = math.min(L.row_step, L.rows_h / math.max(1, count))
  local rows_h = count * step
  local h = 2 * L.pad + L.title_h + L.team_h + rows_h + L.status_h + 3 * L.gap
  local cover_w, cover_h = VRFW.screen_space.cover()
  -- twice the screen: the shade is centred on the panel, not on the screen
  Base.shape("square", L.dim_colour, L.centre_x, L.centre_y, cover_w * 2, cover_h * 2, L.priority_dim, L.dim)
  Base.shape("square", "cell", L.centre_x, L.centre_y, L.panel_w + 2 * L.edge, h + 2 * L.edge, L.priority_panel)
  Base.shape("square", "panel", L.centre_x, L.centre_y, L.panel_w, h, L.priority_panel)
  local y = L.centre_y - h / 2 + L.pad
  Base.text(T("title"), L.centre_x, y + L.title_h / 2,
    {scale = L.title_scale, align = "centre", room = L.panel_w - 2 * L.pad})
  y = y + L.title_h + L.gap
  local column_h = L.team_h + L.gap + rows_h
  for i, column in ipairs(COLUMNS) do
    Base.shape("square", L[column.colour] or column.colour, ColumnX(i), y + column_h / 2, L.column_w, column_h,
      L.priority_column, L.column_alpha)
    ColumnTop(i, column, y)
  end
  Rows(y + L.team_h + L.gap, step)
  if CountOf(YOURS) == 0 then
    Base.text(T("nobody_yours"), L.centre_x, y + column_h + L.gap + L.status_h / 2,
      {align = "centre", room = L.panel_w - 2 * L.pad})
  end
  Base.finish()
  Menu(VRFW.commands.SET_LAYER_VISIBLE, N.cursor, 0, false)
  Menu(VRFW.commands.SET_LAYER_VISIBLE, N.guide_line, 0, false)
end

-- A draw that fails is logged and closes the screen, so a fault never leaves it up without input.
function DrawAll()
  Base.safe_draw(DrawNow, Log, function() S.ready, S.closing = false, LOST end)
end

-- The footer: Left / Right change side (a device's own, so no mouse entry) and Accept; Back is the return arrow guide.
-- Left has an entry of its own with a blank text: the guide keeps room for one glyph per entry.
local function UpdateButtonGuide()
  VRFW.footer_prompts.set(SCREEN, N.menu, {
    {text = VRFW.crc32(TEXT .. "change_left"), icon = VRFW.crc32(TEXT .. "glyph_left"), mouse = false},
    {text = VRFW.crc32(TEXT .. "change"), icon = VRFW.crc32(TEXT .. "glyph_right"), mouse = false},
    {text = VRFW.menu_keys.TEXT_ACCEPT, icon = VRFW.menu_keys.GLYPH_ENTER, command = VRFW.name_ids.CMD_ENTER},
  }, {guide = N.button_guide})
end

-- ---- what the player does ----

-- Closes the screen at the next step with `result` (KEPT or BACK).
local function Leave(result)
  S.ready, S.closing = false, result
end

-- Keeps the draft: the sides of the devices that play, as "id=side,id=side".
local function Accept()
  if CountOf(YOURS) == 0 then
    Sound("sound_refused")
    return
  end
  local parts = {}
  for _, d in ipairs(S.devices) do
    if S.sides[d.id] ~= NOBODY then
      parts[#parts + 1] = d.id .. "=" .. math.floor(S.sides[d.id])
    end
  end
  local text = table.concat(parts, ",")
  local ok, kept = VRFW.host.try_command(VRFW.commands.VRFW_LOCAL_SEATS_SET, text)
  if not ok or kept ~= true then
    Sound("sound_refused")
    Log("sides not kept:", text, tostring(kept))
    return
  end
  Sound("sound_pick")
  Log("sides kept:", text)
  Leave(KEPT)
end

-- Accept by key: a left click is no Accept (the arrows and the footer take theirs).
local function AcceptKey()
  if not S.ready then
    return
  end
  Kit.key_reported("ENTER")
  if not Ptr.owns() then
    Accept()
  end
end

-- ---- the screen's callbacks ----

function OnInit()
  Log = VRFW.logger.new("side_select")
  L = LoadLayout()
  S = {devices = {}, sides = {}, max = {}, teams = {}, slide = VRFW.tween.new({frames = L.slide_frames, easing = "out_cubic"}), ready = false, closing = nil, silent = false}
  Base = VRFW.list_screen.new({plate = "vrfw_side_select_plate", text = "vrfw_side_select_text"})
  N = Base.names()
  N.menu = VRFW.crc32(SCREEN)
  N.result = VRFW.crc32(VRFW.host.config(MOD, CONFIG .. "result", "string"))
  Kit = VRFW.screen_kit.new({log = Log, art = {}, fallback = {}, redraw = function()
    if S.ready then
      DrawAll()
    end
  end})
  Ptr = Kit.pointer()
  Base.start(Kit, L)
  VRFW.param.clear(N.result)
  for _, column in ipairs(COLUMNS) do
    if column.side ~= NOBODY then
      S.teams[column.side] = VRFW.side_select.team(column.title)
    end
  end
end

function OnSetupLayer(layer, idx)
  Kit.forget()
  if layer == N.button_guide or Base.is_footer(layer) then
    Kit.set(layer, idx, "prio", VRFW.screen_kit.C.SET_PRIO, layer, idx, L.priority_panel, true)   -- over the shade
  end
  if layer == N.header then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
    local why = Base.open_pools()
    if why ~= nil then
      Log("open:", why, ": closing")
      S.closing = LOST
    end
  elseif Base.setup_layer(layer, idx) then
    return
  elseif layer == N.background or layer == N.guide_line then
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
    -- the presses from before the screen are dropped here; no device = the feature did not start (loader.log says why)
    if Read() == nil or #S.devices == 0 then
      Log("open: no device answered: closing")
      S.closing = LOST
      return
    end
    UpdateButtonGuide()
    DrawAll()
    Base.ready(Ptr)
    S.ready = S.closing == nil
    Log("open:", #S.devices, "device(s), at most", S.max[YOURS], "against", S.max[RIVAL])
  elseif layer == N.header or layer == N.background or layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  end
end

function OnDecideFocus()
  AcceptKey()
end

function OnEnter(layer)
  if layer == N.button then                   -- a click on the footer's Accept
    if S.ready then
      Kit.key_reported("ENTER")
      Accept()
    end
    return 1
  elseif Base.is_footer(layer) then
    return 1
  end
  AcceptKey()
end

function OnFunction()
  return 1
end

function OnBack()
  if S.ready then
    Sound("sound_back")
    Leave(BACK)
  end
  return 1
end

local function Close()
  local result = S.closing
  S.closing = nil
  Base.release()
  VRFW.param.clear(N.result)
  VRFW.param.set(N.result, result)
  VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, N.menu)
  Log("closed, result", result)
end

-- One frame of the devices: their presses move their chips; a chip on its way and a device that came or went are drawn.
local function PollDevices()
  local sliding = S.slide:step()
  local presses, changed = Read()
  if presses == nil then
    if sliding then
      DrawAll()
    end
    if not S.silent then
      Log("the devices were not answered: the last ones stay")
    end
    S.silent = true
    return
  end
  S.silent = false
  for _, p in ipairs(presses) do
    changed = Move(p.id, p.step) or changed
  end
  if changed or sliding then
    DrawAll()
  end
end

-- frame-calls: one command per frame (the devices with their latched presses, which also keeps their reading on) and
-- the pointer, which asks the game only in a frame with input news; it draws only while a chip slides or when a device changed.
function Step()
  if S.closing ~= nil then
    Close()
  elseif S.ready then
    PollDevices()
    if S.ready then
      Base.point()
    end
  end
end
