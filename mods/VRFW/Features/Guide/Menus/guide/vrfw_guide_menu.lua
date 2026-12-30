-- vrfw_guide_menu: the window of the new-player guide (its [[VRFW.MenuScreen]] in menu.toml beside this file;
-- docs/framework/guide.md), drawn like a visual novel: the menu below darkened but for the place it explains, which wears
-- a golden frame; the host at the other side of the screen, his or her pose changing with the line; and the game's own
-- tutorial talk box with the name, the line written letter by letter and the two prompts. What it says was set by the
-- menu that opened it (VRFW.guide, Features/Guide/Patches/all/098_guide.lua) and comes from CMND_VRFW_GUIDE_WINDOW.
-- Accept (or a click on the box or on its prompt) writes the line whole, then goes to the next one; Back held leaves the guide. The question that
-- starts the guide shows two answers; Back there means «not now». Every way out, a failed drawing included, goes through
-- Leave and CloseNow, which tells the opener the window is gone. Drawn after a change only; while a line is being
-- written each frame reads the clock and sends the text that grew. Layout, pace and sounds: VRFW's options.toml
-- [config.guide]; pictures: the screen art roles of screen `guide` and the host's poses.
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")
INCLUDE("LUA_SOCCER_COMMON")

-- The plain shape and tint of each picture role no mod declares (docs/framework/screen-art.md).
local FALLBACK = {
  dim = {"square", {0, 0, 0}},
  talk = {"square", {0.05, 0.1, 0.32}},
  name = {"square", {0.77, 0.57, 0.24}},
  button = {"square", {0.15, 0.14, 0.12}},
  button_on = {"square", {0.77, 0.57, 0.24}},
}
local FALLBACK_ANY = {"blank", {1, 1, 1}}

-- The layout numbers the window draws with ([config.guide]): without one of them it is not shown (a draw would stop
-- half way).
local LAYOUT_NUMBERS = {"screen_w", "screen_h", "dim", "shade_margin", "frame_piece", "frame_pad", "slanted_h",
  "slanted_glow", "slanted_line", "slanted_cap", "slanted_gap", "box_h", "name_x", "name_y", "name_w", "name_h",
  "name_scale", "text_x", "text_y", "text_w", "text_dy", "body_scale", "arrow_x", "arrow_y", "arrow_w", "arrow_h", "prompt_x", "prompt_y", "prompt_gap", "prompt_scale",
  "host_margin", "host_overlap", "button_x", "button_y", "button_w", "button_h", "button_dy", "button_scale",
  "priority_dim", "priority_frame", "priority_host", "priority_box", "priority_part", "priority_text", "text_scale",
  "text_node_x", "text_box_w", "text_box_margin", "letters_per_second", "hold_seconds", "release_seconds"}

-- The text rows of the prompts (Features/Guide/Texts/guide.toml).
local T = {NEXT = "vrfw_guide_next", LEAVE = "vrfw_guide_leave", CHOOSE = "vrfw_guide_choose", LATER = "vrfw_guide_later"}

-- Set by OnInit (the framework is built after this chunk runs): FN the CMD_FUNCTION rows of menu.toml, each the step
-- between the answers; KEY the keys the window reads.
local FN, KEY = nil, nil

-- The pointer zones' names.
local ZONE = {BOX = "box", NEXT = "next", LEAVE = "leave", ANSWERS = {"yes", "no"}}

local S = {}
local Kit, Ptr, Log, Base = nil, nil, nil, nil

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function Command(cmd, ...)
  return VRFW.host.command(cmd, ...)
end

local function Sound(name)
  Command(VRFW.commands.SND_PLAY_SE, VRFW.crc32(S.w.layout[name]))
end

local function Now()
  return tonumber((Command(VRFW.commands.VRFW_CLOCK_MS))) or 0
end

-- The layout numbers `layout` lacks, comma separated; nil when it has them all.
local function MissingLayout(layout)
  local missing = {}
  for _, key in ipairs(LAYOUT_NUMBERS) do
    if type(layout[key]) ~= "number" then
      missing[#missing + 1] = key
    end
  end
  return #missing > 0 and table.concat(missing, ", ") or nil
end

-- Reads what the opening menu set; false when there is nothing or its layout is short.
local function Load()
  local w = Command(VRFW.commands.VRFW_GUIDE_WINDOW)
  if type(w) ~= "table" or type(w.layout) ~= "table" or type(w.lines) ~= "table" or #w.lines == 0 then
    return false
  end
  local missing = MissingLayout(w.layout)
  if missing ~= nil then
    Log("open: [config.guide] lacks the number(s)", missing, ": closing")
    return false
  end
  S.w = w
  return true
end

-- The window's pictures: the screen art roles and one role per pose of the host, each sprite named as its atlas.
local function Art()
  local art = {}
  for role, a in pairs(VRFW.screen_art.get(S.w.art)) do
    art[role] = a
  end
  for pose, atlas in pairs(S.w.host.poses) do
    art["pose_" .. pose] = {atlas = atlas, crc = VRFW.crc32(tostring(atlas):match("([^/]+)%.g4tx$") or "")}
  end
  return art
end

-- ------------------------------------------------------------------------------------------------ the line

-- The width of one piece of text at scale 1, as the game measures it.
local function PieceWidth(text)
  return Base.width(text, 1) or VRFW.text_fold.units(text)
end

-- Line `n` laid out: its rows cut into the runs one text node can show, each with the letters before it. A line starts
-- unwritten.
local function StartLine(n)
  local L, line = S.w.layout, S.w.lines[n]
  S.n = n
  if line.pose ~= nil and line.pose ~= "" then
    S.pose = line.pose
  end
  S.runs, S.letters, S.written, S.since = {}, 0, 0, nil
  local space = math.max(1, PieceWidth("x x") - PieceWidth("xx"))
  local rows = VRFW.text_fold.measured_lines(Kit.text(line.text), L.text_w / L.body_scale,
    {width = PieceWidth, space = space, box = (L.text_box_w - L.text_box_margin) * L.text_scale})
  for k, row in ipairs(rows) do
    local x = 0
    for _, run in ipairs(row.runs) do
      if run.space then
        x = x + space
      end
      local atoms = VRFW.text_fold.atoms(run.text)
      S.runs[#S.runs + 1] = {atoms = atoms, x = x * L.body_scale, row = k - 1, from = S.letters}
      S.letters = S.letters + #atoms
      x = x + run.w
    end
  end
end

local function Finished()
  return S.written >= S.letters
end

-- The written part of run `r`.
local function Written(r)
  local out = {}
  for i = 1, math.min(#r.atoms, S.written - r.from) do
    out[i] = r.atoms[i].text
  end
  return table.concat(out)
end

-- ------------------------------------------------------------------------------------------------ the drawing

-- A shade from (x0, y0) to (x1, y1).
local function Shade(x0, y0, x1, y1)
  local L = S.w.layout
  if x1 > x0 and y1 > y0 then
    Base.plate("dim", (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0, L.priority_dim, L.dim)
  end
end

-- The golden frame round a slanted place (a parallelogram: its bottom edge from p.left, its top edge p.slant further
-- right), slanted_gap px off every edge. The picture is the title button's own shape outlined (Images/vrfw_guide:
-- slanted_h px tall, a slanted_line px line inside its edge, a slanted_glow px halo round it), drawn at one scale so
-- its sides keep the place's lean, in three pieces: the two slanted_cap px wide side caps and, stretched between
-- them, a column of only the top and bottom lines.
-- The slanted frame's size round place p: its scale k, how far its line's outer edge stands off the top and bottom
-- edges (d) and off the slanted ones across (side), and the place's lean (px right per px up).
local function SlantSize(p)
  local L = S.w.layout
  local lean = p.slant / p.height
  -- the line's outer edge stands d = gap + line px off the place's edges, the line drawn at the frame's scale k
  local h = (p.height + 2 * L.slanted_gap) / (1 - 2 * L.slanted_line / L.slanted_h)
  local k, d = h / L.slanted_h, (h - p.height) / 2
  return k, d, d * math.sqrt(1 + lean * lean), lean
end

local function SlantedFrame(p)
  local L = S.w.layout
  local k, d, side, lean = SlantSize(p)
  local left = p.left - side - lean * d              -- the frame shape's bottom-left corner
  local right = p.left + p.width + side + lean * d   -- its top-right corner
  local cy, tall, cap = p.top + p.height / 2, (L.slanted_h + 2 * L.slanted_glow) * k, L.slanted_cap * k
  local x0, x1 = left - L.slanted_glow * k, right + L.slanted_glow * k
  Base.plate("frame_slant_l", x0 + cap / 2, cy, cap, tall, L.priority_frame)
  Base.plate("frame_slant_m", (x0 + x1) / 2, cy, x1 - x0 - 2 * cap, tall, L.priority_frame)
  Base.plate("frame_slant_r", x1 - cap / 2, cy, cap, tall, L.priority_frame)
end

-- The golden frame round the place, whose line runs along its edges.
local function Frame(p, right, bottom)
  local L = S.w.layout
  if p.slant > 0 then
    SlantedFrame(p)
    return
  end
  local pad, piece, prio = L.frame_pad, L.frame_piece, L.priority_frame
  local cx, cy = (p.left + right) / 2, (p.top + bottom) / 2
  local inner_w, inner_h = p.width + 2 * pad - 2 * piece, p.height + 2 * pad - 2 * piece
  local off = piece / 2 - pad
  for _, c in ipairs({{"frame_tl", p.left + off, p.top + off}, {"frame_tr", right - off, p.top + off},
    {"frame_bl", p.left + off, bottom - off}, {"frame_br", right - off, bottom - off}}) do
    Base.plate(c[1], c[2], c[3], piece, piece, prio)
  end
  if inner_w > 0 then
    Base.plate("frame_t", cx, p.top + off, inner_w, piece, prio)
    Base.plate("frame_b", cx, bottom - off, inner_w, piece, prio)
  end
  if inner_h > 0 then
    Base.plate("frame_l", p.left + off, cy, piece, inner_h, prio)
    Base.plate("frame_r", right - off, cy, piece, inner_h, prio)
  end
end

-- Place p kept so far inside the screen that its whole frame, halo included, is on it: a place nearer an edge than the
-- frame reaches is cut back there (the frame then hugs the part on screen instead of losing its outer side).
local function Inside(p)
  local L = S.w.layout
  local mx, my = L.frame_pad, L.frame_pad
  if p.slant > 0 then
    local k, d, side, lean = SlantSize(p)
    my = d + L.slanted_glow * k
    mx = side + lean * d + L.slanted_glow * k
  end
  local left, top = math.max(p.left, mx), math.max(p.top, my)
  local right, bottom = math.min(p.left + p.width, L.screen_w - mx), math.min(p.top + p.height, L.screen_h - my)
  if right <= left or bottom <= top then
    return p
  end
  -- a slanted place keeps its lean
  return {left = left, top = top, width = right - left, height = bottom - top, slant = p.slant * (bottom - top) / p.height}
end

-- The menu below darkened, the place pointed at left clear.
local function DrawShade()
  local L, p = S.w.layout, S.w.point and Inside(S.w.point)
  local x0, y0 = -L.shade_margin, -L.shade_margin
  local x1, y1 = L.screen_w + L.shade_margin, L.screen_h + L.shade_margin
  if p == nil then
    Shade(x0, y0, x1, y1)
    return
  end
  local right, bottom = p.left + p.width, p.top + p.height
  Shade(x0, y0, x1, p.top)
  Shade(x0, bottom, x1, y1)
  Shade(x0, p.top, p.left, bottom)
  Shade(right, p.top, x1, bottom)
  if p.slant > 0 then
    local cy = (p.top + bottom) / 2
    Base.plate("shade_tl", p.left + p.slant / 2, cy, p.slant, p.height, L.priority_dim, L.dim)
    Base.plate("shade_br", right - p.slant / 2, cy, p.slant, p.height, L.priority_dim, L.dim)
  end
  Frame(p, right, bottom)
end

-- True when the box goes to the top: the place pointed at reaches into the bottom one and leaves the top free.
local function BoxOnTop()
  local L, p = S.w.layout, S.w.point
  return p ~= nil and p.top + p.height > L.screen_h - L.box_h and p.top >= L.box_h
end

-- The host at the side away from the place pointed at, behind the box.
local function DrawHost(top)
  local L, h, p = S.w.layout, S.w.host, S.w.point
  if S.pose == nil or h.poses[S.pose] == nil then
    return
  end
  local out = L.host_margin - h.margin + h.width / 2
  local on_left = p ~= nil and p.left + p.width / 2 > L.screen_w / 2
  local y = top and L.box_h - L.host_overlap - h.margin + h.height / 2 or L.screen_h + h.margin - h.height / 2
  Base.plate("pose_" .. S.pose, on_left and out or L.screen_w - out, y, h.width, h.height, L.priority_host)
end

-- The prompts, right to left from prompt_x; each is also the mouse's way to do what it says (leave; next or choose).
local function DrawPrompts(box_y)
  local L = S.w.layout
  local x, y = L.prompt_x, box_y + L.prompt_y
  local asking = S.w.ask ~= nil
  for i, id in ipairs({asking and T.LATER or T.LEAVE, asking and T.CHOOSE or T.NEXT}) do
    local text = Kit.text(id)
    local w = Base.width(text, L.prompt_scale) or 0
    x = x - w
    Base.line(text, x, y, L.prompt_scale)
    S.zones[i == 1 and ZONE.LEAVE or ZONE.NEXT] = {x = x + w / 2, y = y, hw = w / 2, hh = L.text_dy / 2}
    x = x - L.prompt_gap
  end
end

local function DrawAnswers()
  local L = S.w.layout
  for i, text in ipairs({Kit.text(S.w.ask.yes), Kit.text(S.w.ask.no)}) do
    local y = L.button_y + (i - 1) * L.button_dy
    Base.plate(S.answer == i and "button_on" or "button", L.button_x, y, L.button_w, L.button_h, L.priority_part)
    Base.line(text, L.button_x - (Base.width(text, L.button_scale) or 0) / 2, y, L.button_scale)
    S.zones[ZONE.ANSWERS[i]] = {x = L.button_x, y = y, hw = L.button_w / 2, hh = L.button_h / 2}
  end
end

local function DrawNow()
  local L = S.w.layout
  local top = BoxOnTop()
  local box_y = top and 0 or L.screen_h - L.box_h
  local box_w = VRFW.screen_space.cover()   -- the box goes from edge to edge of the screen
  if S.runs == nil then
    StartLine(1)
  end
  S.zones, S.redraw = {}, false
  Base.begin()
  -- the line's runs first: run i is text line i - 1, so the writing can send one of them alone (Write)
  for _, r in ipairs(S.runs) do
    r.shown = Written(r)
    Base.line(r.shown, L.text_x + r.x, box_y + L.text_y + r.row * L.text_dy, L.body_scale)
  end
  DrawShade()
  DrawHost(top)
  -- the picture's line stands at its top edge: turned over when the box hangs from the top of the screen
  Base.plate("talk", L.screen_w / 2, box_y + L.box_h / 2, box_w, top and -L.box_h or L.box_h, L.priority_box)
  local name_y = top and L.box_h - L.name_y or box_y + L.name_y
  Base.plate("name", L.name_x, name_y, L.name_w, L.name_h, L.priority_part)
  local name = Kit.text(S.w.host.name)
  Base.line(name, L.name_x - (Base.width(name, L.name_scale) or 0) / 2, name_y, L.name_scale)
  -- the box down to its prompts: a click on it is an Accept
  local click_h = L.prompt_y - L.text_dy / 2
  S.zones[ZONE.BOX] = {x = L.screen_w / 2, y = box_y + click_h / 2, hw = box_w / 2, hh = click_h / 2}
  if S.w.ask ~= nil then
    DrawAnswers()
  elseif Finished() then
    Base.plate("arrow", L.arrow_x, box_y + L.arrow_y, L.arrow_w, L.arrow_h, L.priority_part)
  end
  DrawPrompts(box_y)
  Base.finish()
end

-- The window goes: its keys do nothing more, and it closes once they are let go (Step).
local function Leave()
  if S.closing then
    return
  end
  S.ready, S.closing = false, true
  S.release = VRFW.key_repeat.wait_seconds(S.w.layout.release_seconds)
  S.release:start()
end

local function Draw()
  Base.safe_draw(DrawNow, Log, Leave)
end

-- Draws again once the textures a drawing waited for are in (the screen kit's redraw), while the window is open.
local function DrawWhenOpen()
  if S.ready then
    Draw()
  end
end

-- ------------------------------------------------------------------------------------------------ the writing

-- One frame of the line being written: the letters due by the clock, sent to the runs that grew.
local function Write()
  local L, now = S.w.layout, Now()
  S.since = S.since or now
  local due = math.min(S.letters, math.floor((now - S.since) * L.letters_per_second / 1000))
  if due <= S.written then
    return
  end
  S.written = due
  for i, r in ipairs(S.runs) do
    local text = Written(r)
    if text ~= r.shown then
      r.shown = text
      Menu(VRFW.commands.SET_MENU_TEXT_STRING, S.N.text, S.N.text_on, text, i - 1)
    end
  end
  S.redraw = Finished()
end

-- ------------------------------------------------------------------------------------------------ the keys

-- The day's mods news count as read: a player who has just started meets the guide, not a list of changes.
local function ReadNews()
  local C = VRFW.commands
  Command(C.VRFW_CHANGELOG_OPEN, 0, Command(C.GET_LANGUAGE_CODE) or 1)
  Command(C.VRFW_CHANGELOG_CLOSE)
end

local function Answer()
  Sound("sound_decide")
  local ask, yes = S.w.ask, S.answer == 1
  Command(VRFW.commands.VRFW_GUIDE_SET, yes and 1 or 0)
  if yes then
    ReadNews()
    Leave()
    return
  end
  S.w.ask, S.w.lines = nil, {{pose = ask.after_pose, text = ask.after_no}}
  StartLine(1)
  S.redraw = true
end

-- Accept: the line whole, then the next one, then the window closes; on the question, the answer under the cursor.
local function Accept()
  if S.w.ask ~= nil then
    Answer()
  elseif not Finished() then
    S.written, S.redraw = S.letters, true
  elseif S.n < #S.w.lines then
    Sound("sound_next")
    StartLine(S.n + 1)
    S.redraw = true
  else
    Sound("sound_next")
    Leave()
  end
end

-- Leaves the guide for good (Mods › Settings turns it on again); on the question, «not now»: asked again another day.
local function Quit()
  Sound("sound_leave")
  if S.w.ask == nil then
    Command(VRFW.commands.VRFW_GUIDE_SET, 0)
  end
  Leave()
end

local function BackHeld()
  return Kit.key_pressed(KEY.BACK) or Kit.key_pressed(KEY.RIGHT_CLICK)
end

local function Click(id)
  for i, name in ipairs(ZONE.ANSWERS) do
    if id == name then
      S.answer = i
      Answer()
      return
    end
  end
  if id == ZONE.LEAVE then
    Quit()
  elseif id == ZONE.NEXT or (id == ZONE.BOX and S.w.ask == nil) then
    Accept()
  end
end

local function CloseNow()
  S.closing = false
  Base.release()
  Command(VRFW.commands.CLOSE_MENU_OBJECT, S.N.menu)
  VRFW.menu_event.emit(VRFW.guide.CLOSED_EVENT)
  Log("closed")
end

-- ------------------------------------------------------------------------------------------------ the callbacks

function OnInit()
  Log = VRFW.logger.new("guide")
  FN = {[VRFW.crc32("vrfw_guide_up")] = -1, [VRFW.crc32("vrfw_guide_down")] = 1}
  KEY = {ACCEPT = VRFW.crc32("CMD_ENTER"), BACK = VRFW.crc32("CMD_BACK"),
    RIGHT_CLICK = VRFW.crc32("CMD_MOUSE_RIGHT_CLICK")}
  S = {w = nil, N = nil, n = 1, pose = nil, runs = nil, letters = 0, written = 0, since = nil, answer = 1, zones = {},
    hold = nil, release = nil, ready = false, closing = false, lost = false, redraw = false}
  Base = VRFW.list_screen.new({plate = "vrfw_guide_plate", text = "vrfw_guide_text"})
  if not Load() then
    Log("open: nothing to show: closing")
    S.lost = true
    return
  end
  S.N = Base.names()
  S.N.menu = VRFW.crc32(S.w.layout.menu)
  if Kit ~= nil then
    Kit.reset()
  end
  local art = Art()
  Kit = VRFW.screen_kit.new({log = Log, art = art, fallback = FALLBACK, fallback_any = FALLBACK_ANY, redraw = DrawWhenOpen})
  Ptr = Kit.pointer()
  for _, a in pairs(art) do
    Kit.texture(a.atlas)
  end
  Base.start(Kit, S.w.layout)
  Log("open:", #S.w.lines, "line(s)", S.w.ask ~= nil and "question" or "", S.w.point ~= nil and "pointing" or "")
end

function OnSetupLayer(layer, idx)
  local N = S.N
  if N == nil then
    return
  end
  Kit.forget()
  S.redraw = S.ready
  if layer == N.header then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    local why = Base.open_pools()
    if why ~= nil then
      Log("open:", why, ": closing")
      S.lost = true
    end
  elseif not Base.setup_layer(layer, idx) and (layer == N.background or layer == N.guide_line or layer == N.button_guide
      or layer == N.button or layer == N.back_arrow) then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, idx, false)
  end
end

function OnOpenLayer(layer, idx)
  local N = S.N
  if N == nil then
    return
  end
  Kit.forget()
  if Base.is_anchor_open(layer, idx) then
    Base.open_anchor()
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.background, 0, false)
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    S.ready = true
    Draw()
    Base.ready(Ptr)
  elseif layer == N.header or layer == N.background or layer == N.guide_line or layer == N.button_guide
      or layer == N.button or layer == N.back_arrow then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, idx, false)
  end
end

function OnDecideFocus()
  Kit.key_reported("ENTER")
  if S.ready and not Ptr.owns() then
    Accept()
  end
end

function OnEnter(layer)
  if S.N ~= nil and Base.is_footer(layer) then
    return 1
  end
  OnDecideFocus()
end

-- The CMD_FUNCTION rows of menu.toml: up and down move between the two answers.
function OnFunction(a1, a2)
  local step = FN[a2] or FN[a1]
  if step == nil or not S.ready or S.w.ask == nil then
    return
  end
  local to = math.max(1, math.min(#ZONE.ANSWERS, S.answer + step))
  if to ~= S.answer then
    S.answer, S.redraw = to, true
    Sound("sound_move")
  end
  return 1
end

-- Back: «not now» on the question; on a stop it counts only once held for hold_seconds (Step).
function OnBack()
  if S.ready and S.w.ask ~= nil then
    Quit()
  elseif S.ready and S.hold == nil then
    S.hold = VRFW.key_repeat.wait_seconds(S.w.layout.hold_seconds)
    S.hold:start()
  end
  return 1
end

-- frame-calls: own window: reads the clock while a line is written, Back is held or the window waits for its keys to
-- be let go, and the pointer on input news
function Step()
  if S.lost then
    S.lost = false
    Command(VRFW.commands.CLOSE_MENU_OBJECT, VRFW.crc32(VRFW.host.config("VRFW", "guide.menu", "string")))
    VRFW.menu_event.emit(VRFW.guide.CLOSED_EVENT)
    return
  end
  if S.closing then
    if S.release:over() or not (Kit.key_pressed(KEY.ACCEPT) or BackHeld()) then
      CloseNow()
    end
    return
  end
  if not S.ready then
    return
  end
  if S.hold ~= nil then
    if not BackHeld() then
      S.hold = nil
    elseif S.hold:over() then
      Quit()
      return
    end
  end
  if not Finished() then
    Write()
  end
  if S.redraw then
    Draw()
  end
  local ev = Kit.poll_pointer(S.zones)
  if S.ready and ev.click ~= nil then
    Kit.key_reported("ENTER")
    Click(ev.click)
  end
end
