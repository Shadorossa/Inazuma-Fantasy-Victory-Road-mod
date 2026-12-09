-- vrfw_team_warning_menu: the team warning window (its [[VRFW.MenuScreen]] in Features/MenuEngine/Menus/team_warning/
-- menu.toml beside this file; docs/framework/team-warning.md). What it shows was set by the menu that opened it
-- (VRFW.team_warning.show, Features/MenuEngine/Scripts/team_warning.lua). The whole window is one compact card in the
-- middle of the screen, the menu under it still seen through a light shade. Its top strip: the route (or the title) and
-- the team with its formation. Left, the rule card: a red «Desafío» chip, the rule in big letters, who it is for, a bar
-- of how many players meet it, the players who do not (face, name, the value the rule bounds), then two buttons:
-- «Cambiar de equipo» (the next team dock, checked again at once) and «Ver jugadores que cumplen» (the bank with only
-- those players pickable), the focused one bright with a gold edge. Right: the team set's lineup drawn by the team
-- dock's own layers (VRFW.lineup), the bench as a row under the pitch with the coach's card at its end; a player who
-- breaks the rule gets a thin red outline round his card and a small red badge with his value on its top right corner,
-- one who meets it a small green check there. Tab shows the full explanation (the rule lines, the count, the hint) in
-- place of the rule card. The footer goes through VRFW.footer_prompts (its mouse row leaves out Accept: the buttons are
-- clicked on screen). Back, a right click or Accept on a met challenge close it. Drawn when it opens and again only
-- after a change (a key, a click, a team switch) or when its layers are set up or opened again. Layout, sounds and
-- names: VRFW's options.toml [config.team_warning]; pictures: the screen art roles of screen `team_warning` (plain
-- shapes until a mod declares them).
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")
INCLUDE("LUA_SOCCER_COMMON")
INCLUDE("LUA_SOCCER_FORMATION_MENU_INC")   -- the team dock's lineup drawing (VRFW.lineup)

-- The plain shape and tint of each picture role no mod declares (docs/framework/screen-art.md).
local FALLBACK = {
  dim = {"square", {0, 0, 0}},
  edge = {"square", {0.78, 0.16, 0.2}},
  window = {"square", {0.11, 0.12, 0.15}},
  strip = {"square", {0.78, 0.16, 0.2}},
  divider = {"square", {0.3, 0.32, 0.38}},
  chip = {"square", {0.86, 0.16, 0.16}},
  bar_back = {"square", {0.26, 0.27, 0.32}},
  bar_fill = {"square", {0.86, 0.16, 0.16}},
  mark = {"square", {0.92, 0.14, 0.14}},
  badge = {"square", {0.92, 0.14, 0.14}},
  check = {"circle", {0.2, 0.7, 0.32}},
  button = {"square", {0.78, 0.16, 0.2}},
  button_edge = {"square", {1, 0.78, 0.16}},
  button_off = {"square", {0.2, 0.21, 0.26}},
  button_off_edge = {"square", {0.55, 0.57, 0.62}},
}
local FALLBACK_ANY = {"square", {1, 1, 1}}

-- The layout numbers the screen draws with ([config.team_warning]): a window whose layout lacks one is not shown (a draw
-- would stop half way and leave the screen without input).
local LAYOUT_NUMBERS = {"screen_w", "screen_h", "dim", "window_x", "window_y", "window_w", "window_h", "edge",
  "strip_h", "divider_x", "divider_y", "divider_h", "text_x", "top_y", "route_x", "route_scale", "team_x", "team_scale",
  "chip_x", "chip_y", "chip_w", "chip_h", "chip_pad", "chip_scale", "rule_y", "rule_scale", "sub_y", "sub_scale",
  "extra_y", "extra_dy", "extra_max", "extra_scale", "meets_y", "bar_x", "bar_y", "bar_w", "bar_h", "failing_y",
  "rows_y", "row_dy", "rows_max", "face_x", "face_scale", "face_cx", "name_x", "value_x", "row_scale",
  "help_y", "help_dy", "help_gap",
  "pitch_x", "pitch_y", "pitch_scale", "card_scale", "bench_x", "bench_y", "bench_step", "bench_scale",
  "coach_x", "coach_y", "coach_scale", "label_y", "label_scale", "bench_label_x", "coach_label_x",
  "mark_line", "badge_w", "badge_h", "badge_dx", "badge_dy",
  "badge_text_dx", "badge_text_scale", "check_size", "check_text_dx", "check_text_scale",
  "change_x", "change_y", "change_w", "change_h", "eligible_x", "eligible_y", "eligible_w", "eligible_h",
  "button_edge", "button_text_dx", "button_scale",
  "priority_dim", "priority_window", "priority_frame", "priority_panel", "priority_pitch", "priority_mark",
  "priority_text", "text_scale", "text_node_x", "open_wait"}

-- The text rows the screen writes besides the ones it is handed (Features/MenuEngine/Texts/team_warning.toml).
local T = {TEAM_NO = "vrfw_tw_team_no", TEAM_LINE = "vrfw_tw_team_line", CHIP = "vrfw_tw_chip", MEETS = "vrfw_tw_meets",
  FAILING = "vrfw_tw_failing", MORE = "vrfw_tw_more", CHANGE = "vrfw_tw_change", ELIGIBLE = "vrfw_tw_eligible",
  HELP = "vrfw_tw_help", HELP_TITLE = "vrfw_tw_help_title", CHECK = "vrfw_tw_check", PASSES = "vrfw_tw_passes",
  CONTINUE = "vrfw_tw_continue", BENCH = "vrfw_tw_bench", COACH = "vrfw_tw_coach"}

-- Colour marks of the game's text: red, the text's own colour again.
local RED, PLAIN = "[CR]", "[C]"

-- CMND_GET_SOCCER_FORMATION_INFO kind: the formation name's text id; CMND_GET_TEAM_SET_INFO fields.
local FORMATION_NAME = 7
local SET_FORMATION, SET_UNIFORM, SET_CAPTAIN = 4, 7, 8
-- TEAM_SET_MEMBER fields: the member's handle and his place (0..15 players, then the staff); the set's member rows.
local MEMBER_HANDLE, MEMBER_PLACE, MEMBER_ROWS = 0, 1, 29

-- The miniface layer's object (team16_03_synergy_chara_condition_list): its face mesh and slot, the nodes hidden so
-- only the face shows, and its name text.
local FACE = {LAYER = "vrfw_team_warning_face", MESH = "_icon_chr_dmy01", SLOT = "icon_chr_dmy01",
  TEXT = "_text_name01", HIDE = {"_icon_check_box01", "_icon_check01", "_chr_line01", "_icon_series_dmy01",
  "_chr_base01"}, HIDE_HASHES = {1504513272, 782908526}}

-- The buttons of the rule card, in focus order, and the CMD_FUNCTION rows of menu.toml.
local BUTTONS = {"change", "eligible"}
local FN = {PREV = "vrfw_tw_prev", NEXT = "vrfw_tw_next", HELP = "vrfw_tw_help"}

local S = {
  w = nil,                 -- the window: { title, lines, count, hint, set, team, marks, card, name, layout }
  card = nil,              -- the rule card (VRFW.team_warning.decode), built from the window when it has none
  N = nil,                 -- the layer, node, command and sound hashes, made in OnInit
  zones = {},              -- the pointer boxes of the buttons
  faces = {size = 0, used = 0, was = 0},   -- the miniface pool: its instances, used by this drawing and the last one
  focus = 1,               -- the focused button (BUTTONS)
  help = false,            -- the full explanation shows in place of the rule card
  passed = false,          -- the team was switched to one that meets the challenge
  co = nil,                -- the bank of the players who meet it, while it runs
  ready = false, closing = false, lost = false,
  lineup_open = false,     -- the lineup layers have opened: an open puts them back where the layout has them, so the
                           -- lineup is drawn only once they are open (docs/framework/lineup.md §2)
  redraw = false,          -- the window changed, or a layer of it was set up or opened again, since the last drawing
}
local Kit, Ptr, Log, Base = nil, nil, nil, nil

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function Command(cmd, ...)
  return VRFW.host.command(cmd, ...)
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

-- The rule card of a window opened without one: its title as the rule and its lines under it.
local function PlainCard(w)
  return {rule = w.title, sub = "", route = "", pass = 0, total = 0, extra = w.lines, rows = {}, badges = {}, oks = {}}
end

-- Reads the window the opening menu set; false when there is none or its layout is short.
local function Load()
  local w = Command(VRFW.commands.VRFW_TEAM_WARNING)
  if type(w) ~= "table" or type(w.layout) ~= "table" then
    return false
  end
  local missing = MissingLayout(w.layout)
  if missing ~= nil then
    Log("open: [config.team_warning] lacks the number(s)", missing, ": closing")
    return false
  end
  S.w = w
  S.card = VRFW.team_warning.decode(w.card) or PlainCard(w)
  return true
end

local function Names()
  local crc, L = VRFW.crc32, S.w.layout
  local N = Base.names()
  N.menu = crc(L.menu)
  N.sound_close = crc(L.sound_close)
  N.sound_move = crc(L.sound_move)
  N.sound_decide = crc(L.sound_decide)
  N.sound_refused = crc(L.sound_refused)
  N.face = crc(FACE.LAYER)
  N.face_mesh, N.face_slot, N.face_text = crc(FACE.MESH), crc(FACE.SLOT), crc(FACE.TEXT)
  N.face_hide = {}
  for _, mesh in ipairs(FACE.HIDE) do
    N.face_hide[#N.face_hide + 1] = crc(mesh)
  end
  for _, hash in ipairs(FACE.HIDE_HASHES) do
    N.face_hide[#N.face_hide + 1] = hash
  end
  N.fn = {}
  for key, name in pairs(FN) do
    N.fn[crc(name)] = key
  end
  return N
end

-- The badge text of `handle` (the value the rule bounds; "" = an outline only), or nil when he meets the rule.
local function BadgeOf(handle)
  return type(handle) == "number" and S.card.badges[VRFW.ids.unsigned(handle)] or nil
end

local function Meets(handle)
  return type(handle) == "number" and S.card.oks[VRFW.ids.unsigned(handle)] == true
end

-- The team set's lineup as VRFW.lineup.show takes it: its formation, uniform, starters, bench and coach.
local function Team()
  local set, tt, slots = S.w.set, S.w.team, VRFW.team_slots()
  local okF, formation = Command(VRFW.commands.GET_TEAM_SET_INFO, set, tt, SET_FORMATION)
  local okU, uniform = Command(VRFW.commands.GET_TEAM_SET_INFO, set, tt, SET_UNIFORM)
  local team = {formation = okF == true and formation or 0, uniform = okU == true and uniform or 0, starters = {},
    bench = {}, coach = nil}
  for k = 0, MEMBER_ROWS - 1 do
    local okH, handle = Command(VRFW.commands.TEAM_SET_MEMBER, set, tt, k, MEMBER_HANDLE)
    local okP, place = Command(VRFW.commands.TEAM_SET_MEMBER, set, tt, k, MEMBER_PLACE)
    if okH == true and okP == true and type(handle) == "number" and handle ~= 0 and type(place) == "number" then
      local level = VRFW.host.real_command(VRFW.commands.CHARA_STATUS, handle, 0)
      local okC, captain = Command(VRFW.commands.GET_TEAM_SET_INFO, set, tt, SET_CAPTAIN, handle)
      local member = {handle = handle, position = place, level = type(level) == "number" and level or 1,
        captain = okC == true and captain == true}
      if place >= 0 and place < slots.STARTER_COUNT then
        team.starters[#team.starters + 1] = member
      elseif place >= slots.STARTER_COUNT and place <= slots.LAST_BENCH_SLOT then
        team.bench[#team.bench + 1] = member
      elseif place == slots.COACH_SLOT then
        team.coach = member
      end
    end
  end
  table.sort(team.bench, function(a, b) return a.position < b.position end)
  return team
end

-- The formation's name; "" when the game has none for it.
local function FormationName(formation)
  local ok, text_id = Command(VRFW.commands.GET_SOCCER_FORMATION_INFO, FORMATION_NAME, formation)
  if ok ~= true or text_id == nil then
    return ""
  end
  local name = Command(VRFW.commands.TEXT_OF_ID, text_id)
  return type(name) == "string" and name or ""
end

-- A card's box on screen (y down) as {left, top, right, bottom}: where card instance `idx` of `layer`, set to `scale`,
-- is drawn (VRFW.card_layout.screen_box: its size marks, or the game's card times the spread's shrink); nil unknown.
local function CardBox(layer, idx, scale)
  local l, b, r, t = VRFW.card_layout.screen_box(layer, idx, scale)
  if l == nil then
    return nil
  end
  return {l, -t, r, -b}
end

-- One thin red outline just outside `box` and, with a value, a small red badge holding it on its top right corner.
local function MarkCard(box, value)
  local L = S.w.layout
  local l, t, r, b, line = box[1], box[2], box[3], box[4], L.mark_line
  local cx, cy, w, h = (l + r) / 2, (t + b) / 2, r - l, b - t
  Base.plate("mark", cx, t - line / 2, w + 2 * line, line, L.priority_mark)
  Base.plate("mark", cx, b + line / 2, w + 2 * line, line, L.priority_mark)
  Base.plate("mark", l - line / 2, cy, line, h, L.priority_mark)
  Base.plate("mark", r + line / 2, cy, line, h, L.priority_mark)
  if value ~= "" then
    local bx, by = r - L.badge_w / 2 + L.badge_dx, t + L.badge_dy
    Base.plate("badge", bx, by, L.badge_w, L.badge_h, L.priority_mark)
    Base.line(value, bx + L.badge_text_dx, by, L.badge_text_scale)
  end
end

-- A small green check on the top right corner of `box`.
local function CheckCard(box)
  local L = S.w.layout
  local cx, cy = box[3] - L.check_size / 2 + L.badge_dx, box[2] + L.badge_dy
  Base.plate("check", cx, cy, L.check_size, L.check_size, L.priority_mark)
  Base.line(Kit.text(T.CHECK), cx + L.check_text_dx, cy, L.check_text_scale)
end

-- Badges every drawn card: card instance `idx` of `layer` set to `scale`.
local function MarkCards(team, scale)
  local L, lineup = S.w.layout, VRFW.lineup
  local function badge(layer, idx, s, handle)
    local value, meets = BadgeOf(handle), Meets(handle)
    if value == nil and not meets then
      return
    end
    local box = CardBox(layer, idx, s)
    if box == nil then
      return
    end
    if value ~= nil then
      MarkCard(box, value)
    else
      CheckCard(box)
    end
  end
  for _, p in ipairs(team.starters) do
    badge(lineup.CARD, p.position, scale, p.handle)
  end
  for _, p in ipairs(team.bench) do
    badge(lineup.CARD, p.position, L.bench_scale, p.handle)
  end
  if team.coach ~= nil then
    badge(lineup.LEADER, 0, L.coach_scale, team.coach.handle)
  end
end

-- The team's lineup like the team dock shows it, the bench in a row under the pitch, every card badged; the top line
-- names the team and its formation.
local function DrawLineup()
  local L = S.w.layout
  local team = Team()
  local o = {formation = team.formation, uniform = team.uniform, starters = team.starters, x = L.pitch_x,
    y = -L.pitch_y, scale = L.pitch_scale, card_scale = L.card_scale, priority = L.priority_pitch,
    bench = {members = team.bench, x = L.bench_x, y = -L.bench_y, step = 0, step_x = L.bench_step,
      scale = L.bench_scale},
    coach = team.coach ~= nil and {handle = team.coach.handle, x = L.coach_x, y = -L.coach_y, scale = L.coach_scale}
      or nil}
  if not VRFW.lineup.show(o) then
    Log("lineup: the screen lacks the dock's lineup layers or the formation INCLUDE")
    return
  end
  local name = FormationName(team.formation)
  local team_no = Kit.format(T.TEAM_NO, S.w.set + 1)
  Base.line(name ~= "" and Kit.format(T.TEAM_LINE, team_no, name) or team_no, L.team_x, L.top_y, L.team_scale)
  if #team.bench > 0 then
    Base.line(Kit.text(T.BENCH), L.bench_label_x, L.label_y, L.label_scale)
  end
  if team.coach ~= nil then
    Base.line(Kit.text(T.COACH), L.coach_label_x, L.label_y, L.label_scale)
  end
  MarkCards(team, L.pitch_scale * L.card_scale)
end

-- The face of the player `handle` on the next miniface instance, its centre at (x, y) on screen (a face asked by the
-- player's handle: shown once its picture is in, docs/framework/paint.md §4).
local function Face(handle, x, y)
  local L, N, pool = S.w.layout, S.N, S.faces
  local idx = pool.used
  if idx >= pool.size then
    return
  end
  pool.used = idx + 1
  Kit.show(N.face, idx)
  Kit.scale(N.face, idx, L.face_scale, L.face_scale)
  Kit.place(N.face, idx, x - L.face_cx * L.face_scale, y)
  VRFW.face_icon.face(N.face, idx, {handle = VRFW.ids.signed(handle)}, N.face_mesh, N.face_slot)
end

-- The players who break the rule: face, name and the value in red, the first rows_max of them, then «y N más».
local function DrawRows()
  local L, card = S.w.layout, S.card
  if #card.rows == 0 then
    return
  end
  Base.line(Kit.text(T.FAILING), L.text_x, L.failing_y, L.sub_scale)
  local y = L.rows_y
  for k = 1, math.min(#card.rows, L.rows_max) do
    local r = card.rows[k]
    Face(r.handle, L.face_x, y)
    Base.line(r.name, L.name_x, y, L.row_scale)
    if r.value ~= "" then
      Base.line(RED .. r.value .. PLAIN, L.value_x, y, L.row_scale)
    end
    y = y + L.row_dy
  end
  if #card.rows > L.rows_max then
    Base.line(Kit.format(T.MORE, #card.rows - L.rows_max), L.name_x, y, L.row_scale)
  end
end

-- «Cumplen N / M» and its red bar, filled from the left by the share that meets the rule.
local function DrawProgress()
  local L, card = S.w.layout, S.card
  if card.total <= 0 then
    return
  end
  Base.line(Kit.format(T.MEETS, card.pass, card.total), L.text_x, L.meets_y, L.sub_scale)
  Base.plate("bar_back", L.bar_x, L.bar_y, L.bar_w, L.bar_h, L.priority_frame)
  local fill = L.bar_w * math.max(0, math.min(1, card.pass / card.total))
  if fill > 0 then
    Base.plate("bar_fill", L.bar_x - L.bar_w / 2 + fill / 2, L.bar_y, fill, L.bar_h, L.priority_panel)
  end
end

-- One button: its edge and plate (bright with a gold edge when focused, dark with a grey edge else), its label, and
-- its pointer box.
local function DrawButton(id, label, x, y, w, h)
  local L = S.w.layout
  local focused, e = BUTTONS[S.focus] == id, L.button_edge
  Base.plate(focused and "button_edge" or "button_off_edge", x, y, w + 2 * e, h + 2 * e, L.priority_frame)
  Base.plate(focused and "button" or "button_off", x, y, w, h, L.priority_panel)
  Base.line(label, x - w / 2 + L.button_text_dx, y, L.button_scale)
  S.zones[id] = {x = x, y = y, hw = w / 2, hh = h / 2}
end

local function DrawButtons()
  local L = S.w.layout
  DrawButton("change", Kit.text(S.passed and T.CONTINUE or T.CHANGE), L.change_x, L.change_y, L.change_w, L.change_h)
  if not S.passed and S.card.challenge ~= nil then
    DrawButton("eligible", Kit.text(T.ELIGIBLE), L.eligible_x, L.eligible_y, L.eligible_w, L.eligible_h)
  end
end

-- The rule card: the red chip, the rule, who it is for, the other rules, the bar, the players who break it.
local function DrawCard()
  local L, card = S.w.layout, S.card
  Base.plate("chip", L.chip_x, L.chip_y, L.chip_w, L.chip_h, L.priority_panel)
  Base.line(Kit.text(T.CHIP), L.chip_x - L.chip_w / 2 + L.chip_pad, L.chip_y, L.chip_scale)
  Base.line(card.rule, L.text_x, L.rule_y, L.rule_scale)
  if S.passed then
    Base.line(Kit.text(T.PASSES), L.text_x, L.sub_y, L.sub_scale)
    return
  end
  if card.sub ~= "" then
    Base.line(card.sub, L.text_x, L.sub_y, L.sub_scale)
  end
  for k = 1, math.min(#card.extra, L.extra_max) do
    Base.line(card.extra[k], L.text_x, L.extra_y + (k - 1) * L.extra_dy, L.extra_scale)
  end
  DrawProgress()
  DrawRows()
end

-- The help page: the window's title, the rule lines, the count and the hint, as the opening menu wrote them.
local function DrawHelp()
  local L, w = S.w.layout, S.w
  Base.line(Kit.text(T.HELP_TITLE), L.text_x, L.chip_y, L.sub_scale)
  Base.line(w.title, L.text_x, L.help_y, L.sub_scale)
  local y = L.help_y + L.help_gap
  for _, line in ipairs(w.lines) do
    Base.line(line, L.text_x, y, L.extra_scale)
    y = y + L.help_dy
  end
  if w.count ~= "" then
    Base.line(w.count, L.text_x, y, L.extra_scale)
    y = y + L.help_dy
  end
  if w.hint ~= "" then
    Base.line(w.hint, L.text_x, y + L.help_gap, L.extra_scale)
  end
end

-- The miniface instances the last drawing used and this one did not: hidden off screen, their faces forgotten.
local function FinishFaces()
  local pool = S.faces
  for idx = pool.used, pool.was - 1 do
    Kit.hide_off_screen(S.N.face, idx)
    VRFW.face_icon.forget(S.N.face, idx)
  end
  pool.was, pool.used = pool.used, 0
end

-- Opens every miniface instance (with the other pools, once the header is set up); each counts as drawn, so the
-- first drawing hides them all.
local function OpenFaces()
  local pool = S.faces
  pool.size = VRFW.host.layers.count(S.N.face)
  pool.used, pool.was = 0, pool.size
  for idx = 0, pool.size - 1 do
    Menu(VRFW.commands.OPEN_LAYER, S.N.face, idx)
  end
end

local function DrawNow()
  local L = S.w.layout
  Base.begin()
  S.zones = {}
  Base.plate("dim", L.screen_w / 2, L.screen_h / 2, L.screen_w, L.screen_h, L.priority_dim, L.dim)
  Base.plate("edge", L.window_x, L.window_y, L.window_w + 2 * L.edge, L.window_h + 2 * L.edge, L.priority_window)
  Base.plate("window", L.window_x, L.window_y, L.window_w, L.window_h, L.priority_window)
  Base.plate("strip", L.window_x, L.window_y - L.window_h / 2 + L.strip_h / 2, L.window_w, L.strip_h, L.priority_frame)
  Base.plate("divider", L.divider_x, L.divider_y, L.edge, L.divider_h, L.priority_frame)
  Base.line(S.card.route ~= "" and S.card.route or S.w.title, L.route_x, L.top_y, L.route_scale)
  if S.help then
    DrawHelp()
  else
    DrawCard()
    DrawButtons()
  end
  if S.lineup_open then
    DrawLineup()
  end
  Base.finish()
  FinishFaces()
  Menu(VRFW.commands.SET_LAYER_VISIBLE, S.N.cursor, 0, false)
  Menu(VRFW.commands.SET_LAYER_VISIBLE, S.N.guide_line, 0, false)
end

-- Draws the window; a draw that fails is logged and closes the screen on the next frame (Step).
local function Draw()
  S.redraw = false
  Base.safe_draw(DrawNow, Log, function() S.ready, S.lost = false, true end)
end

-- The footer through VRFW.footer_prompts (one row, gaps from the library): Tab = help, Accept = the focused button's
-- label, left out of the mouse row (the buttons are clicked on screen); Back is the game's return arrow guide.
local function UpdateButtonGuide()
  local N, keys = S.N, VRFW.menu_keys
  local entries = {{text = VRFW.crc32(T.HELP), icon = keys.GLYPH_FUNC2, command = VRFW.crc32("CMD_FUNC2")}}
  if not S.help then
    local id = BUTTONS[S.focus]
    local label = (id == "eligible" and T.ELIGIBLE) or (S.passed and T.CONTINUE) or T.CHANGE
    entries[2] = {text = VRFW.crc32(label), icon = keys.GLYPH_ENTER, command = VRFW.crc32("CMD_ENTER"), mouse = false}
  end
  VRFW.footer_prompts.set(S.w.layout.menu, N.menu, entries, {guide = N.button_guide})
end

-- Something on the window changed: the footer now, the drawing on the next Step.
local function Changed()
  UpdateButtonGuide()
  S.redraw = true
end

local function Leave()
  if not S.ready then
    return
  end
  S.ready, S.closing = false, true
  Command(VRFW.commands.SND_PLAY_SE, S.N.sound_close)
end

local function CloseNow()
  S.closing = false
  Base.release()
  VRFW.lineup.hide()
  Command(VRFW.commands.CLOSE_MENU_OBJECT, S.N.menu)
  Log("closed")
end

-- A window opened with nothing set closes itself at once (its name from the same [config.team_warning] row).
local function CloseLost()
  S.lost = false
  local name = Command(VRFW.commands.VRFW_CONFIG_GET, "VRFW", "team_warning.menu")
  if type(name) == "string" then
    Command(VRFW.commands.CLOSE_MENU_OBJECT, VRFW.crc32(name))
  end
end

-- The team dock after the one the active team set holds (the docks with a record, in number order, the first after
-- the last); nil when the docks are off or there is no other.
local function NextDock()
  local C = VRFW.commands
  local docks = {}
  for n in tostring(Command(C.VRFW_TEAM_DOCK_LIST) or ""):gmatch("%d+") do
    docks[#docks + 1] = tonumber(n)
  end
  if #docks < 2 then
    return nil
  end
  table.sort(docks)
  local here = Command(C.VRFW_TEAM_DOCK_OF_SET, S.w.set)
  for _, n in ipairs(docks) do
    if type(here) ~= "number" or n > here then
      return n
    end
  end
  return docks[1]
end

-- The challenge checked again on the active team: a new rule card, or the passed state.
local function Recheck()
  local ch = S.card.challenge
  local warning = VRFW.match_challenge.warning(ch.game, ch.tt, ch.diff, ch.beaten, S.card.route)
  if warning == nil then
    S.passed, S.focus = true, 1
    S.card.badges, S.card.oks = {}, {}
    Log("recheck: the team meets the challenge")
    return
  end
  local card = warning.card
  local marks = {}
  for _, h in ipairs(warning.marks) do
    marks[#marks + 1] = string.format("%.0f", VRFW.ids.unsigned(h))
  end
  S.w.title, S.w.lines, S.w.count, S.w.hint, S.w.marks = warning.title, warning.lines, warning.count, warning.hint,
    table.concat(marks, ",")
  S.card = VRFW.team_warning.decode(VRFW.team_warning.encode(card))
end

-- «Cambiar de equipo»: the next team dock becomes the active team set, checked again at once.
local function ChangeTeam()
  local C = VRFW.commands
  local dock = NextDock()
  local set = dock ~= nil and Command(C.VRFW_TEAM_DOCK_SET_OF, dock) or nil
  local why = nil
  if dock ~= nil and type(set) ~= "number" then
    set, why = Command(C.VRFW_TEAM_DOCK_MOUNT, dock, -1)
  end
  if type(set) ~= "number" then
    Log("change: no other team", dock or "-", why or "")
    Command(C.SND_PLAY_SE, S.N.sound_refused)
    return
  end
  Command(C.SET_VS_USE_TEAM_SET, set)
  Command(C.SND_PLAY_SE, S.N.sound_decide)
  S.w.set = set
  Log("change: dock", dock, "set", set)
  if S.card.challenge ~= nil then
    Recheck()
  end
  Changed()
end

-- «Ver jugadores que cumplen»: the bank with only the club's players who meet the challenge pickable (a screen
-- coroutine, run by Step).
local function ShowEligible()
  local ch, MC = S.card.challenge, VRFW.match_challenge
  local i = MC.applies(ch.game, ch.diff, ch.beaten)
  local cards = i ~= nil and MC.eligible(i, ch.tt, MC.won(ch.game, ch.diff, ch.beaten)) or nil
  if cards == nil then
    Command(VRFW.commands.SND_PLAY_SE, S.N.sound_refused)
    return
  end
  Command(VRFW.commands.SND_PLAY_SE, S.N.sound_decide)
  local refusal = S.card.rule
  S.co = coroutine.create(function()
    VRFW.bank_pick.run({cards = cards, refusal = refusal, screen = S.N.menu})
  end)
end

-- Accept on the focused button.
local function Press()
  local id = BUTTONS[S.focus]
  if S.passed then
    Leave()
  elseif id == "change" then
    ChangeTeam()
  elseif id == "eligible" then
    ShowEligible()
  end
end

-- The buttons the window shows now, in focus order.
local function Shown()
  return (S.passed or S.card.challenge == nil) and 1 or #BUTTONS
end

local function MoveFocus(d)
  local n = Shown()
  local to = (S.focus - 1 + d) % n + 1
  if to ~= S.focus then
    S.focus = to
    Command(VRFW.commands.SND_PLAY_SE, S.N.sound_move)
    Changed()
  end
end

local function ToggleHelp()
  S.help = not S.help
  Command(VRFW.commands.SND_PLAY_SE, S.N.sound_move)
  Changed()
end

-- Draws again once the textures a drawing waited for are in (the screen kit's redraw), while the screen is open.
local function DrawWhenOpen()
  if S.ready and not S.lost and not S.closing then
    Draw()
  end
end

function OnInit()
  Log = VRFW.logger.new("team_warning")
  S.ready, S.closing, S.lost, S.zones, S.lineup_open, S.redraw = false, false, false, {}, false, false
  S.focus, S.help, S.passed, S.co = 1, false, false, nil
  S.faces = {size = 0, used = 0, was = 0}
  Base = VRFW.list_screen.new({plate = "vrfw_team_warning_plate", text = "vrfw_team_warning_text"})
  if not Load() then
    Log("open: no window set: closing")
    S.N, S.lost = nil, true
    return
  end
  S.N = Names()
  VRFW.paint.hidden({VRFW.lineup.FRAME, VRFW.lineup.CARD, VRFW.lineup.LEADER, VRFW.lineup.STYLE})
  if Kit ~= nil then
    Kit.reset()
  end
  Kit = VRFW.screen_kit.new({log = Log, art = VRFW.screen_art.get(S.w.name), fallback = FALLBACK,
    fallback_any = FALLBACK_ANY, redraw = DrawWhenOpen})
  Ptr = Kit.pointer()
  for _, path in ipairs(VRFW.screen_art.atlases(S.w.name)) do
    Kit.texture(path)
  end
  Base.start(Kit, S.w.layout)
  Log("open:", #S.w.lines, "line(s), set", S.w.set, "team", S.w.team, "marks", S.w.marks ~= "" and S.w.marks or "-",
    "rows", #S.card.rows, S.card.challenge ~= nil and "challenge" or "no challenge")
end

-- A miniface instance set up: only its face mesh may show, the instance off screen until drawn.
local function SetupFace(idx)
  local N = S.N
  for _, mesh in ipairs(N.face_hide) do
    Menu(VRFW.commands.SET_MESH_VISIBLE, N.face, mesh, false, idx)
  end
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, N.face, N.face_text, false, idx)
  Kit.hide_off_screen(N.face, idx)
end

function OnSetupLayer(layer, idx)
  local N = S.N
  if N == nil then
    return
  end
  Kit.forget()
  if S.ready then
    S.redraw = true
  end
  if layer == N.header then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    local why = Base.open_pools()
    OpenFaces()
    if why ~= nil then
      Log("open:", why, ": closing")
      S.lost = true
    end
  elseif layer == N.face then
    SetupFace(idx)
  elseif Base.setup_layer(layer, idx) or VRFW.lineup.setup(layer, idx) then
    return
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
  local lineup = VRFW.lineup
  if Base.is_anchor_open(layer, idx) then
    Base.open_anchor()
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.background, 0, false)
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    UpdateButtonGuide()
    Draw()
    Base.ready(Ptr)
    S.ready = true
  elseif layer == lineup.FRAME or layer == lineup.CARD or layer == lineup.LEADER or layer == lineup.STYLE then
    -- their open undoes a placement made before it: the window is drawn again on the next Step, never from inside
    -- the open (docs/framework/lineup.md §2)
    S.lineup_open, S.redraw = true, true
  elseif layer == N.header or layer == N.background or layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  end
end

function OnDecideFocus()
  Kit.key_reported("ENTER")
  if S.ready and S.co == nil and not S.help and not Ptr.owns() then
    Press()
  end
end

function OnEnter(layer)
  if S.N ~= nil and Base.is_footer(layer) then
    return 1
  end
  OnDecideFocus()
end

-- The CMD_FUNCTION rows of menu.toml: the arrows move the focus between the buttons, Tab turns the help page.
function OnFunction(a1, a2)
  local key = S.N ~= nil and (S.N.fn[a2] or S.N.fn[a1]) or nil
  if key == nil or not S.ready or S.co ~= nil then
    return
  end
  if key == "HELP" then
    ToggleHelp()
  elseif not S.help then
    MoveFocus(key == "NEXT" and 1 or -1)
  end
  return 1
end

function OnBack()
  if S.co == nil then
    Leave()
  end
  return 1
end

-- Runs the bank of the players who meet the challenge until it closes, then draws the window again.
local function StepBank()
  local ok, why = coroutine.resume(S.co)
  if not ok then
    Log("eligible bank failed:", tostring(why))
  end
  if coroutine.status(S.co) == "dead" then
    S.co = nil
    Changed()
  end
end

function Step()
  if S.lost then
    CloseLost()
    return
  end
  if S.closing then
    CloseNow()
    return
  end
  if not S.ready then
    return
  end
  if S.co ~= nil then
    StepBank()
    return
  end
  if S.redraw then
    Draw()
  end
  local ev = Kit.poll_pointer(S.zones)
  for k, id in ipairs(BUTTONS) do
    if ev.hover == id and S.focus ~= k then
      S.focus = k
      Changed()
    end
  end
  if ev.click ~= nil and S.zones[ev.click] ~= nil then
    Kit.key_reported("ENTER")
    Press()
  end
end
