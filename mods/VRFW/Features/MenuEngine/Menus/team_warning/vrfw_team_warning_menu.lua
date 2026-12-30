-- vrfw_team_warning_menu: the team warning window (its [[VRFW.MenuScreen]] in Features/MenuEngine/Menus/team_warning/
-- menu.toml beside this file; docs/framework/team-warning.md). What it shows was set by the menu that opened it
-- (VRFW.team_warning.show, Features/MenuEngine/Scripts/team_warning.lua). The whole window is one flat matte grey card in
-- the middle of the screen, the menu under it still seen through a light shade. Its top strip: the route (or the title)
-- and the team with its formation, a divider under it. Left, the rule card: a red «Desafío» chip, the rule in big
-- letters, who it is for, a bar of how many players meet it, and the button «Cambiar de equipo» (the next team dock,
-- checked again at once). Right: a flat pitch, own goal at the bottom, with the starters' player cards (the team dock's
-- own card, filled by the game with his portrait, level, element and slot position: VRFW.player_card.draw_owned) at the
-- formation's own places (VRFW.formation_spot); the bench cards in a row under the pitch («Banquillo») and the coach's
-- card at its right («Entrenador», drawn as the game's staff card); a player who meets the rule gets a small green check,
-- a player who breaks it is greyed out as the game greys a refused card. The cards are filled a few per frame.
-- Tab shows the full explanation (the rule lines, the count, the hint) in place of the rule card. The footer goes
-- through VRFW.footer_prompts (its mouse row leaves out Accept: the button is clicked on screen). Back, a right click or
-- Accept on a met challenge close it. Drawn when it opens and again only after a change (a key, a click, a team switch)
-- or when its layers are set up or opened again. Layout, sounds and names: VRFW's options.toml [config.team_warning];
-- pictures: the screen art roles of screen `team_warning` (plain shapes until a mod declares them).
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")
INCLUDE("LUA_SOCCER_COMMON")

-- The plain shape and tint of each picture role no mod declares (docs/framework/screen-art.md).
local FALLBACK = {
  dim = {"square", {0, 0, 0}},
  edge = {"square", {0.26, 0.27, 0.29}},
  window = {"square", {0.36, 0.37, 0.39}},
  strip = {"square", {0.31, 0.32, 0.34}},
  divider = {"square", {0.55, 0.56, 0.59}},
  chip = {"square", {0.86, 0.16, 0.16}},
  bar_back = {"square", {0.24, 0.25, 0.27}},
  bar_fill = {"square", {0.86, 0.16, 0.16}},
  pitch = {"square", {0.30, 0.31, 0.33}},
  pitch_line = {"square", {0.62, 0.63, 0.66}},
  pitch_circle = {"circle", {0.62, 0.63, 0.66}},
  pitch_circle_fill = {"circle", {0.30, 0.31, 0.33}},
  check = {"circle", {0.2, 0.7, 0.32}},
  button = {"square", {0.78, 0.16, 0.2}},
  button_edge = {"square", {1, 0.78, 0.16}},
}
local FALLBACK_ANY = {"square", {1, 1, 1}}

-- The layout numbers the screen draws with ([config.team_warning]): a window whose layout lacks one is not shown (a draw
-- would stop half way and leave the screen without input).
local LAYOUT_NUMBERS = {"screen_w", "screen_h", "dim", "window_x", "window_y", "window_w", "window_h", "edge",
  "strip_h", "divider_x", "divider_y", "divider_h", "text_x", "top_y", "route_x", "route_scale", "team_x", "team_scale",
  "chip_x", "chip_y", "chip_w", "chip_h", "chip_pad", "chip_scale", "rule_y", "rule_scale", "sub_y", "sub_scale",
  "extra_y", "extra_dy", "extra_max", "extra_scale", "meets_y", "bar_x", "bar_y", "bar_w", "bar_h",
  "help_y", "help_dy", "help_gap",
  "pitch_x", "pitch_y", "pitch_w", "pitch_h", "pitch_line", "pitch_top_margin", "pitch_bottom_margin",
  "pitch_side_margin", "field_half_width", "field_half_depth", "box_w", "box_h", "goal_box_w", "goal_box_h",
  "circle_size", "spot_size", "card_scale", "bench_card_scale", "card_batch", "bench_x", "bench_y", "bench_step",
  "coach_x", "coach_y", "label_y", "label_scale",
  "bench_label_x", "coach_label_x", "check_size", "check_dx", "check_text_dx", "check_text_scale",
  "change_x", "change_y", "change_w", "change_h", "button_edge", "button_text_dx", "button_scale",
  "priority_dim", "priority_window", "priority_frame", "priority_panel", "priority_pitch", "priority_line",
  "priority_card", "priority_mark", "priority_text", "text_scale", "text_node_x", "open_wait"}

-- The text rows the screen writes besides the ones it is handed (Features/MenuEngine/Texts/team_warning.toml).
local T = {TEAM_NO = "vrfw_tw_team_no", TEAM_LINE = "vrfw_tw_team_line", CHIP = "vrfw_tw_chip", MEETS = "vrfw_tw_meets",
  CHANGE = "vrfw_tw_change", HELP = "vrfw_tw_help", HELP_TITLE = "vrfw_tw_help_title", CHECK = "vrfw_tw_check", PASSES = "vrfw_tw_passes",
  CONTINUE = "vrfw_tw_continue", BENCH = "vrfw_tw_bench", COACH = "vrfw_tw_coach"}

-- CMND_GET_SOCCER_FORMATION_INFO kinds: the formation name's text id, a place's position bits; CMND_GET_TEAM_SET_INFO
-- fields.
local FORMATION_NAME, PLACE_POSITION = 7, 6
local SET_FORMATION = 4
-- TEAM_SET_MEMBER fields: the member's handle and his place (0..15 players, then the staff); the set's member rows.
local MEMBER_HANDLE, MEMBER_PLACE, MEMBER_ROWS = 0, 1, 29

-- The player cards' layer: the team dock's pitch card (menu.toml row `from = "team_dock_menu"`).
local CARD_LAYER = "team00_01_chara_card_for_soccer"

-- The CMD_FUNCTION row of menu.toml: Tab turns the help page.
local FN = {HELP = "vrfw_tw_help"}

local S = {
  w = nil,                 -- the window: { title, lines, count, hint, set, team, marks, card, name, layout }
  card = nil,              -- the rule card (VRFW.team_warning.decode), built from the window when it has none
  N = nil,                 -- the layer, node, command and sound hashes, made in OnInit
  zones = {},              -- the pointer box of the button
  -- the card pool: its instances, used by this drawing and the last one, the cards this drawing fills (in order) and
  -- the next one to fill
  cards = {size = 0, used = 0, was = 0, plan = {}, next = 1},
  help = false,            -- the full explanation shows in place of the rule card
  passed = false,          -- the team was switched to one that meets the challenge
  ready = false, closing = false, lost = false,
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
  return {rule = w.title, sub = "", route = "", pass = 0, total = 0, extra = w.lines, oks = {}}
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
  N.card = crc(CARD_LAYER)
  N.fn = {}
  for key, name in pairs(FN) do
    N.fn[crc(name)] = key
  end
  return N
end

local function Meets(handle)
  return type(handle) == "number" and S.card.oks[VRFW.ids.unsigned(handle)] == true
end

-- The players the window marks as breaking the rule (S.w.marks: their unsigned handles, comma separated), as a set of
-- those numbers' texts.
local function Offenders()
  local out = {}
  for n in tostring(S.w.marks or ""):gmatch("%d+") do
    out[n] = true
  end
  return out
end

local function Breaks(offenders, handle)
  return type(handle) == "number" and offenders[string.format("%.0f", VRFW.ids.unsigned(handle))] == true
end

-- The team set's lineup: its formation, starters (place = formation place), bench (in place order) and coach, each
-- {handle, place}.
local function Team()
  local set, tt, slots = S.w.set, S.w.team, VRFW.team_slots()
  local okF, formation = Command(VRFW.commands.GET_TEAM_SET_INFO, set, tt, SET_FORMATION)
  local team = {formation = okF == true and formation or 0, starters = {}, bench = {}, coach = nil}
  for k = 0, MEMBER_ROWS - 1 do
    local okH, handle = Command(VRFW.commands.TEAM_SET_MEMBER, set, tt, k, MEMBER_HANDLE)
    local okP, place = Command(VRFW.commands.TEAM_SET_MEMBER, set, tt, k, MEMBER_PLACE)
    if okH == true and okP == true and type(handle) == "number" and handle ~= 0 and type(place) == "number" then
      local member = {handle = handle, place = place}
      if place >= 0 and place < slots.STARTER_COUNT then
        team.starters[#team.starters + 1] = member
      elseif place >= slots.STARTER_COUNT and place <= slots.LAST_BENCH_SLOT then
        team.bench[#team.bench + 1] = member
      elseif place == slots.COACH_SLOT then
        team.coach = member
      end
    end
  end
  table.sort(team.bench, function(a, b) return a.place < b.place end)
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

-- The position bits of formation place `place` (16 GK / 32 DF / 64 MF / 128 FW), as the team dock gives its pitch card;
-- nil when the game has none.
local function PlacePosition(formation, place)
  local ok, bits = Command(VRFW.commands.GET_SOCCER_FORMATION_INFO, PLACE_POSITION, formation, place)
  return ok == true and type(bits) == "number" and bits ~= 0 and bits or nil
end

-- One player: his card centred on (x, y) at `scale` (filled later, a few per frame: FillCards), a small green check
-- on its top right corner when he meets the rule. `slot` = the card's fill options (position, main_member).
local function Player(p, x, y, scale, offenders, slot)
  local L, plan = S.w.layout, S.cards.plan
  plan[#plan + 1] = {handle = p.handle, x = x, y = y, scale = scale, position = slot.position,
    main_member = slot.main_member, grey = Breaks(offenders, p.handle)}
  if Meets(p.handle) then
    local w, h = VRFW.card_layout.card_size(S.N.card, #plan - 1)
    if w == nil then
      Log("lineup: no card size known: check left out")
      return
    end
    local cx, cy = x + w * scale / 2 - L.check_dx, y - h * scale / 2 + L.check_dx
    Base.plate("check", cx, cy, L.check_size, L.check_size, L.priority_mark)
    Base.line(Kit.text(T.CHECK), cx + L.check_text_dx, cy, L.check_text_scale)
  end
end

-- A rectangle's outline of pitch lines, centred on (x, y), w x h; `open` = the side left out ("top" / "bottom").
local function Outline(x, y, w, h, open)
  local L = S.w.layout
  local line, p = L.pitch_line, L.priority_line
  if open ~= "top" then
    Base.plate("pitch_line", x, y - h / 2, w, line, p)
  end
  if open ~= "bottom" then
    Base.plate("pitch_line", x, y + h / 2, w, line, p)
  end
  Base.plate("pitch_line", x - w / 2, y, line, h, p)
  Base.plate("pitch_line", x + w / 2, y, line, h, p)
end

-- The flat pitch, own goal at the bottom: the field, its outline, the halfway line, the centre circle and spot, and
-- at each end the penalty box and the goal area.
local function DrawPitch()
  local L = S.w.layout
  local x, y, w, h, line = L.pitch_x, L.pitch_y, L.pitch_w, L.pitch_h, L.pitch_line
  local top, bottom = y - h / 2, y + h / 2
  Base.plate("pitch", x, y, w, h, L.priority_frame)
  Base.plate("pitch_circle", x, y, L.circle_size, L.circle_size, L.priority_panel)
  Base.plate("pitch_circle_fill", x, y, L.circle_size - 2 * line, L.circle_size - 2 * line, L.priority_pitch)
  Outline(x, y, w, h)
  Base.plate("pitch_line", x, y, w, line, L.priority_line)
  Base.plate("pitch_circle", x, y, L.spot_size, L.spot_size, L.priority_line)
  Outline(x, top + L.box_h / 2, L.box_w, L.box_h, "top")
  Outline(x, top + L.goal_box_h / 2, L.goal_box_w, L.goal_box_h, "top")
  Outline(x, bottom - L.box_h / 2, L.box_w, L.box_h, "bottom")
  Outline(x, bottom - L.goal_box_h / 2, L.goal_box_w, L.goal_box_h, "bottom")
end

-- Where formation place `place` stands on the drawn pitch (screen px, y down): the game's formation spot spread over
-- the whole field inside its margins, the own goal at the bottom; nil when the game gives none.
local function PitchSpot(formation, place)
  local L = S.w.layout
  local fx, fy = VRFW.formation_spot(formation, place)
  if fx == nil then
    return nil
  end
  local half_w = L.pitch_w / 2 - L.pitch_side_margin
  local top = L.pitch_y - L.pitch_h / 2 + L.pitch_top_margin
  local bottom = L.pitch_y + L.pitch_h / 2 - L.pitch_bottom_margin
  local along = (math.max(-1, math.min(1, fy / L.field_half_depth)) + 1) / 2
  return L.pitch_x + math.max(-1, math.min(1, fx / L.field_half_width)) * half_w, bottom - along * (bottom - top)
end

-- The team's lineup: the pitch with the starters' cards at their formation places, the bench in a row under it, the
-- coach at its right (the cards themselves are filled by FillCards); the top line names the team and its formation.
local function DrawLineup()
  local L = S.w.layout
  local team = Team()
  local offenders = Offenders()
  S.cards.plan, S.cards.next = {}, 1
  DrawPitch()
  for _, p in ipairs(team.starters) do
    local x, y = PitchSpot(team.formation, p.place)
    if x ~= nil then
      Player(p, x, y, L.card_scale, offenders,
        {position = PlacePosition(team.formation, p.place), main_member = true})
    else
      Log("lineup: formation", team.formation, "gives no spot for place", p.place)
    end
  end
  for k, p in ipairs(team.bench) do
    Player(p, L.bench_x + (k - 1) * L.bench_step, L.bench_y, L.bench_card_scale, offenders, {main_member = false})
  end
  if team.coach ~= nil then
    Player(team.coach, L.coach_x, L.coach_y, L.bench_card_scale, offenders, {main_member = false})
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

-- The button «Cambiar de equipo» («Continuar» once the team meets the challenge): its gold edge, its plate, its label
-- and its pointer box.
local function DrawButton()
  local L = S.w.layout
  local x, y, w, h, e = L.change_x, L.change_y, L.change_w, L.change_h, L.button_edge
  Base.plate("button_edge", x, y, w + 2 * e, h + 2 * e, L.priority_frame)
  Base.plate("button", x, y, w, h, L.priority_panel)
  Base.line(Kit.text(S.passed and T.CONTINUE or T.CHANGE), x - w / 2 + L.button_text_dx, y, L.button_scale)
  S.zones.change = {x = x, y = y, hw = w / 2, hh = h / 2}
end

-- The rule card: the red chip, the rule, who it is for, the other rules, the bar.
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

-- Fills up to `count` cards of the drawing's plan (the team dock's card of each player, at his place and scale, greyed
-- out when he breaks the rule); once the plan is done, hides the card instances the last drawing used and this one did
-- not. Runs from Draw and then from Step until the plan is done, so a team's cards never fill in one frame.
local function FillCards(count)
  local pool, L, N = S.cards, S.w.layout, S.N
  local last = math.min(#pool.plan, pool.next + count - 1, pool.size)
  for idx = pool.next - 1, last - 1 do
    local c = pool.plan[idx + 1]
    Kit.forget(N.card, idx)
    Kit.show(N.card, idx)
    local drawn = VRFW.player_card.draw_owned(N.card, idx, c.handle, c.x, c.y, 0,
      {scale = c.scale, level = 0, priority = L.priority_card, position = c.position, main_member = c.main_member})
    if drawn then
      VRFW.player_card.grey(N.card, idx, c.grey)
    else
      Kit.hide_off_screen(N.card, idx)
    end
  end
  pool.next = last + 1
  if pool.next <= math.min(#pool.plan, pool.size) then
    return
  end
  if #pool.plan > pool.size then
    Log("lineup:", #pool.plan, "players for", pool.size, "card instances")
  end
  pool.used = math.min(#pool.plan, pool.size)
  for idx = pool.used, pool.was - 1 do
    Kit.hide_off_screen(N.card, idx)
    VRFW.player_card.forget(N.card, idx)
  end
  pool.was = pool.used
  pool.next = #pool.plan + 1
end

-- Opens every card instance (with the other pools, once the header is set up); each counts as drawn, so the first
-- drawing hides the ones it leaves unused.
local function OpenCards()
  local pool = S.cards
  pool.size = VRFW.host.layers.count(S.N.card)
  pool.used, pool.was, pool.plan, pool.next = 0, pool.size, {}, 1
  for idx = 0, pool.size - 1 do
    Menu(VRFW.commands.OPEN_LAYER, S.N.card, idx)
  end
end

local function DrawNow()
  local L = S.w.layout
  Base.begin()
  S.zones = {}
  local cover_w, cover_h = VRFW.screen_space.cover()
  Base.plate("dim", L.screen_w / 2, L.screen_h / 2, cover_w, cover_h, L.priority_dim, L.dim)
  Base.plate("edge", L.window_x, L.window_y, L.window_w + 2 * L.edge, L.window_h + 2 * L.edge, L.priority_window)
  Base.plate("window", L.window_x, L.window_y, L.window_w, L.window_h, L.priority_window)
  Base.plate("strip", L.window_x, L.window_y - L.window_h / 2 + L.strip_h / 2, L.window_w, L.strip_h, L.priority_frame)
  Base.plate("divider", L.window_x, L.window_y - L.window_h / 2 + L.strip_h, L.window_w, L.edge, L.priority_panel)
  Base.plate("divider", L.divider_x, L.divider_y, L.edge, L.divider_h, L.priority_frame)
  Base.line(S.card.route ~= "" and S.card.route or S.w.title, L.route_x, L.top_y, L.route_scale)
  if S.help then
    DrawHelp()
  else
    DrawCard()
    DrawButton()
  end
  DrawLineup()
  Base.finish()
  FillCards(L.card_batch)
  Menu(VRFW.commands.SET_LAYER_VISIBLE, S.N.cursor, 0, false)
  Menu(VRFW.commands.SET_LAYER_VISIBLE, S.N.guide_line, 0, false)
end

local function DrawFailed()
  S.ready, S.lost = false, true
end

-- Draws the window; a draw that fails is logged and closes the screen on the next frame (Step).
local function Draw()
  S.redraw = false
  Base.safe_draw(DrawNow, Log, DrawFailed)
end

-- Fills the next batch of the drawing's cards; a fill that fails closes the screen like a failed draw.
local function FillNextCards()
  Base.safe_draw(function() FillCards(S.w.layout.card_batch) end, Log, DrawFailed)
end

-- The footer through VRFW.footer_prompts (one row, gaps from the library): Tab = help, Accept = the button's label,
-- left out of the mouse row (the button is clicked on screen); Back is the game's return arrow guide.
local function UpdateButtonGuide()
  local N, keys = S.N, VRFW.menu_keys
  local entries = {{text = VRFW.crc32(T.HELP), icon = keys.GLYPH_FUNC2, command = VRFW.crc32("CMD_FUNC2")}}
  if not S.help then
    local label = S.passed and T.CONTINUE or T.CHANGE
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
  Command(VRFW.commands.CLOSE_MENU_OBJECT, S.N.menu)
  Log("closed")
end

-- A window opened with nothing set closes itself at once (its name from the same [config.team_warning] row).
local function CloseLost()
  S.lost = false
  Command(VRFW.commands.CLOSE_MENU_OBJECT, VRFW.crc32(VRFW.host.config("VRFW", "team_warning.menu", "string")))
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
    S.passed = true
    S.card.oks = {}
    S.w.marks = ""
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

-- Accept on the button: «Continuar» closes the window, «Cambiar de equipo» switches the team.
local function Press()
  if S.passed then
    Leave()
  else
    ChangeTeam()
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
  S.ready, S.closing, S.lost, S.zones, S.redraw = false, false, false, {}, false
  S.help, S.passed = false, false
  S.cards = {size = 0, used = 0, was = 0, plan = {}, next = 1}
  Base = VRFW.list_screen.new({plate = "vrfw_team_warning_plate", text = "vrfw_team_warning_text"})
  if not Load() then
    Log("open: no window set: closing")
    S.N, S.lost = nil, true
    return
  end
  S.N = Names()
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
    S.card.challenge ~= nil and "challenge" or "no challenge")
end

-- A card instance set up: off the dock frame's locators (this screen has no frame), filled again at its next drawing,
-- off screen until drawn.
local function SetupCard(idx)
  Menu(VRFW.commands.ATTACH_CLEAR, S.N.card, idx, false)
  VRFW.player_card.forget(S.N.card, idx)
  Kit.hide_off_screen(S.N.card, idx)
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
    OpenCards()
    if why ~= nil then
      Log("open:", why, ": closing")
      S.lost = true
    end
  elseif layer == N.card then
    SetupCard(idx)
  elseif Base.setup_layer(layer, idx) then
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
  if Base.is_anchor_open(layer, idx) then
    Base.open_anchor()
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.background, 0, false)
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    UpdateButtonGuide()
    Draw()
    Base.ready(Ptr)
    S.ready = true
  elseif layer == N.header or layer == N.background or layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  end
end

function OnDecideFocus()
  Kit.key_reported("ENTER")
  if S.ready and not S.help and not Ptr.owns() then
    Press()
  end
end

function OnEnter(layer)
  if S.N ~= nil and Base.is_footer(layer) then
    return 1
  end
  OnDecideFocus()
end

-- The CMD_FUNCTION row of menu.toml: Tab turns the help page.
function OnFunction(a1, a2)
  local key = S.N ~= nil and (S.N.fn[a2] or S.N.fn[a1]) or nil
  if key == nil or not S.ready then
    return
  end
  ToggleHelp()
  return 1
end

function OnBack()
  Leave()
  return 1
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
  if S.redraw then
    Draw()
  elseif S.cards.next <= #S.cards.plan then
    FillNextCards()
  end
  local ev = Kit.poll_pointer(S.zones)
  if not S.help and ev.click ~= nil and S.zones[ev.click] ~= nil then
    Kit.key_reported("ENTER")
    Press()
  end
end
