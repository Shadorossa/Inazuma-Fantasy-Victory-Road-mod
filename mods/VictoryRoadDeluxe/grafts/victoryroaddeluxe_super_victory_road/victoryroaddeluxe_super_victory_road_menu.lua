-- victoryroaddeluxe_super_victory_road_menu (plain Lua 5.2 source): the Super Victory Road rounds screen
-- (docs/mods/victoryroaddeluxe-game-modes.md, docs/plans/mods/victoryroaddeluxe-super-victory-road.md), the root of the
-- mode's own scene: the «Game modes» card resets straight into it (start = root_menu), and so does the way back of a
-- run's match (helpers: VictoryRoadDeluxe.SuperVictoryRoad, Modes/SuperVictoryRoad/all_scripts/super_victory_road.lua).
-- No stadium: the game's menu background. Top left, the levels as tabs (LB / RB; the coming levels locked, «coming
-- soon»). Left, the shown level's matches as nodes on one diagonal that rises to the boss, smaller the farther up (the
-- chain board's node perspective): cleared, current or locked, each with its rival's crest. Right, the focused match's
-- panel (its number, the rival, its level, the run's state, the difficulties cleared) and the level's missions with
-- their Challenge tokens and done marks, and the tokens held. Accept plays the run's next match (with no run: picks the
-- difficulty first, which starts it), X gives the run up, Back leaves the mode. After a match the screen shows what it
-- did to the run (lost: the run starts again; cleared: the missions paid). Layers:
-- Modes/SuperVictoryRoad/Menus/super_victory_road.toml; layout and art: [config.super_victory_road.screen].
-- Event-driven: the screen is drawn on a key, a layer's opening or a texture still loading; Step only runs the screen's
-- coroutine, the fade and the texture loads.
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

local SCREEN = "victoryroaddeluxe_super_victory_road_menu"
local MENU = @crc:victoryroaddeluxe_super_victory_road_menu@
local L = {
  row = @crc:save01_02_list_item@,                 -- the input anchor (one instance, off screen)
  header = @crc:mainmenu90_01_header@, header_text = @crc:_text_sub_title02@,
  guide_line = @crc:mainmenu90_05_content_guide_line01@, guide_text = @crc:_text_guide01@,
  cursor = @crc:cmn05_01_cursor@, button_guide = @crc:mainmenu01_06_base_button_guide@,
  plate = @crc:victoryroaddeluxe_super_victory_road_plate@, glow = @crc:victoryroaddeluxe_super_victory_road_glow@,
  node = @crc:victoryroaddeluxe_super_victory_road_node@, icon = @crc:victoryroaddeluxe_super_victory_road_icon@,
  mark = @crc:victoryroaddeluxe_super_victory_road_mark@, text = @crc:victoryroaddeluxe_super_victory_road_text@,
}
local L_KEY_GUIDES = {[@crc:mainmenu01_07_button_guide@] = true, [@crc:mainmenu01_10_return_arrow_button_guide@] = true}
-- The instance counts of Menus/super_victory_road.toml, the pools every draw fills from the first instance on.
local INSTANCES = {[L.plate] = 24, [L.glow] = 1, [L.node] = 16, [L.icon] = 18, [L.mark] = 32, [L.text] = 48}
local OWN_LAYERS = {L.plate, L.glow, L.node, L.icon, L.mark, L.text}
-- The list item's plates, icons and texts: hidden on the anchor and the text lines (a text line shows its `on` text).
local ROW_MESHES = {@crc:_list_base_s01_on@, @crc:_list_base_s01_off@, @crc:_list_base_s01_ol@, @crc:_list_base_s01_ok@,
  @crc:_list_icon_dmy_s01_on@, @crc:_list_icon_dmy_s01_off@, @crc:_list_icon_dmy_s01_ok@}
local TEXT_ON, TEXT_OFF = @crc:_text_list01_on@, @crc:_text_list01_off@
local CURSOR_LOCATOR = @crc:cursor@
-- The header as the game's own screens set it up (the modes scene's): one title on the bar, the framework's mode plate.
local HEADER = {
  atlas = "#/menu/100_mainmenu/mainmenu90/mainmenu90_01/<LG>/mainmenu90_01.g4tx",
  title = @crc:_header_gtxt_title02_01@, main_icon = @crc:icon_header_main_dmy01@, sub_icon = @crc:icon_header_sub_dmy01@,
  mode_base = @crc:mode_base01@, main_icon_node = @crc:_icon_header_main_dmy01@, sub_icon_node = @crc:_icon_header_sub_dmy01@,
  mode_base_node = @crc:_mode_base_dmy01@, mode_plate = @crc:mode_base07@,
  kind = 3586861540,                            -- the header kind the game's save screen gives UpdateHeader
}
local SE = {move = @crc:sy0000@, decide = @crc:sy0010@, back = @crc:sy0006@, buzzer = @crc:sy0003@}
local CMD = {position = @crc:CMND_SET_LAYER_LOCAL_POS@, visible = @crc:CMND_SET_LAYER_VISIBLE@,
  text = @crc:CMND_SET_MENU_TEXT_STRING@, text_visible = @crc:CMND_SET_MENU_TEXT_VISIBLE@,
  mesh_visible = @crc:CMND_SET_MESH_VISIBLE@, attach_trace = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@}
-- the OnFunction ids of the anchor's keys (Menus/super_victory_road.toml)
local FN = {accept = @crc:victoryroaddeluxe_super_victory_road_accept@, up = @crc:victoryroaddeluxe_super_victory_road_up@,
  down = @crc:victoryroaddeluxe_super_victory_road_down@,
  previous = @crc:victoryroaddeluxe_super_victory_road_level_previous@,
  next = @crc:victoryroaddeluxe_super_victory_road_level_next@, abandon = @crc:victoryroaddeluxe_super_victory_road_abandon@}
local KEY = {enter = @crc:CMD_ENTER@, next = @crc:CMD_FUNCR1@, abandon = @crc:CMD_FUNC2@}
local T = {title = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Title@, soon = @crc:VictoryRoadDeluxe.SuperVictoryRoad.ComingSoon@,
  play_match = @crc:VictoryRoadDeluxe.SuperVictoryRoad.PlayMatch@, number = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MatchNumber@,
  boss = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Boss@, level = @crc:VictoryRoadDeluxe.SuperVictoryRoad.RivalLevel@,
  hidden = @crc:VictoryRoadDeluxe.SuperVictoryRoad.RivalHidden@, run_at = @crc:VictoryRoadDeluxe.SuperVictoryRoad.RunAt@,
  no_run = @crc:VictoryRoadDeluxe.SuperVictoryRoad.NoRun@, cleared = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Cleared@,
  missions = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Missions@, tokens = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionTokens@,
  done = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionDone@, held = @crc:VictoryRoadDeluxe.SuperVictoryRoad.TokensHeld@,
  abandon = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Abandon@, abandon_ask = @crc:VictoryRoadDeluxe.SuperVictoryRoad.AbandonAsk@,
  lost = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Lost@, cleared_notice = @crc:VictoryRoadDeluxe.SuperVictoryRoad.ClearedNotice@,
  paid = @crc:VictoryRoadDeluxe.SuperVictoryRoad.PaidNotice@, play = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Play@,
  levels = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Levels@}
-- the [config.super_victory_road.screen] keys the screen needs
local LAYOUT_KEYS = {"tab_first", "tab_pitch", "tab_bar_size", "tab_bar_drop", "tab_lock_size", "tab_limit",
  "tab_alpha", "level_name", "node_first", "node_last", "node_size", "node_scale_far", "boss_scale", "crest_share",
  "node_number_drop", "spine_dot", "panel_box", "panel_crest", "panel_crest_size", "panel_lines", "missions_box",
  "missions_title", "mission_first", "mission_pitch", "mission_tokens_x", "mission_mark_x", "mission_mark_size",
  "tokens_held", "text_large", "text_title", "text_small", "text_offset", "text_unit_px", "text_margin", "glow_margin",
  "glow_alpha", "plate_alpha", "colour_plate", "colour_tab_bar", "colour_focus", "colour_node_cleared",
  "colour_node_current", "colour_node_locked", "colour_node_boss", "colour_spine", "colour_spine_dim",
  "colour_silhouette", "lock", "cleared", "fade_time", "fade_settle_frames"}
local WHITE = {1, 1, 1}
local WAIT = {redraw_frames = 10, close_frames = 120}

local Log, Kit, SVR
local layout = nil          -- [config.super_victory_road.screen]; nil when a key is missing (the screen closes)
local tabs = {}             -- the levels, then the coming levels: each {level = record} or {upcoming = record}
local shown = {tab = 1, node = 1}
local state = {ready = false, closing = false, close_frames = 0, redraw_frames = 0, dirty = false}
local over_screen = nil     -- the coroutine over the screen: a question, a notice, a match's launch
local fade = {pending = false, frame = 0}

-- ---- reading -------------------------------------------------------------------------------------------------------

local function ReadLayout(read)
  for _, key in ipairs(LAYOUT_KEYS) do
    if read[key] == nil then
      Log.warn("VictoryRoadDeluxe options.toml [config.super_victory_road.screen] has no", key, ": the screen closes")
      return nil
    end
  end
  return read
end

local function ReadTabs(read)
  local out = {}
  for _, level in ipairs(read.levels) do
    out[#out + 1] = {level = level}
  end
  for _, u in ipairs(read.upcoming) do
    out[#out + 1] = {upcoming = u}
  end
  return out
end

local function TextOf(key)
  if type(key) ~= "string" or key == "" then
    return ""
  end
  return Kit.text(VRFW.ids.crc32(key)) or ""
end

local function ShownLevel()
  local tab = tabs[shown.tab]
  return tab ~= nil and tab.level or nil
end

-- the run order of the shown level ({matches, board, ...}), or nil on a coming level
local function ShownOrder()
  local level = ShownLevel()
  return level ~= nil and SVR.order(level) or nil
end

-- the tab's name: its title, else the chain's title
local function TabTitle(tab)
  if tab.upcoming ~= nil then
    return TextOf(tab.upcoming.title)
  end
  local title = TextOf(tab.level.title)
  if title ~= "" then
    return title
  end
  local order = SVR.order(tab.level)
  return order.board ~= nil and order.board.title or tab.level.id
end

local function LevelName(level)
  local name = TextOf(level.name)
  return name ~= "" and name or TabTitle({level = level})
end

local function DifficultyTitle(id)
  local d = SVR.difficulty(id)
  return d ~= nil and TextOf(d.title) or tostring(id or "")
end

-- the node the run stands on (the next match), 1 with no run
local function CurrentNode(level)
  return math.max(1, SVR.run(level).next)
end

-- ---- drawing pieces ------------------------------------------------------------------------------------------------

local function SpriteReference(reference)
  return tostring(reference or ""):match("^(.+):([^:]+)$")
end

-- a quad of the next instance of `layer`, centred on (x, y)
local function Quad(layer, atlas, sprite, x, y, w, h, colour, alpha)
  local idx = Kit.quad(layer, atlas, sprite, x - w / 2, y - h / 2, w, h, {alpha = alpha or 1})
  if idx ~= nil then
    Kit.colour(layer, idx, colour or WHITE)
  end
  return idx
end

local function Art(layer, reference, x, y, w, h, colour, alpha)
  local atlas, sprite = SpriteReference(reference)
  if atlas == nil then
    return nil
  end
  return Quad(layer, atlas, sprite, x, y, w, h, colour, alpha)
end

local function Plain(layer, shape, x, y, w, h, colour, alpha)
  return Quad(layer, VRFW.screen_art.PLAIN, "vrfw_plain_" .. shape, x, y, w, h, colour, alpha)
end

local function PlateBox(box, colour, alpha)
  return Plain(L.plate, "square", box[1] + box[3] / 2, box[2] + box[4] / 2, box[3], box[4], colour, alpha)
end

local function Crest(emblem, x, y, size, colour)
  if (emblem or "") == "" then
    return nil
  end
  return Quad(L.icon, VRFW.atlases.EMBLEM_FOLDER .. emblem .. ".g4tx", emblem, x, y, size, size, colour)
end

local function TextWidth(idx, text)
  return VRFW.text_fold.measure(L.text, idx, TEXT_ON, text) or VRFW.text_fold.width(text, layout.text_unit_px)
end

-- the next text line showing `text` from (x, y) (its left edge, or its centre when `centred`), at size `scale`, shrunk
-- to stay inside `room` pixels when it is given
local function Line(text, x, y, scale, room, centred)
  if text == nil or text == "" then
    return
  end
  local idx = Kit.slot(L.text)
  if idx == nil then
    return
  end
  scale = scale or 1
  local width = (room ~= nil or centred) and TextWidth(idx, text) or 0
  if room ~= nil and width * scale > room and width > 0 then
    scale = math.max(0, room) / width
  end
  if centred then
    x = x - width * scale / 2
  end
  Kit.show(L.text, idx)
  Kit.scale(L.text, idx, scale, scale)
  funcLuaMenuCommand(CMD.text, L.text, TEXT_ON, text, idx)
  funcLuaMenuCommand(CMD.text_visible, L.text, TEXT_ON, true, idx)
  Kit.place(L.text, idx, x - layout.text_offset * scale, y)
end

-- ---- the tabs ------------------------------------------------------------------------------------------------------

local function DrawTabs()
  local y = layout.tab_first[2]
  for i, tab in ipairs(tabs) do
    if i > layout.tab_limit then
      break
    end
    local x = layout.tab_first[1] + (i - 1) * layout.tab_pitch
    local on = i == shown.tab
    Line(TabTitle(tab), x, y, layout.text_title, layout.tab_bar_size[1])
    if on then
      Plain(L.plate, "square", x + layout.tab_bar_size[1] / 2, y + layout.tab_bar_drop, layout.tab_bar_size[1],
        layout.tab_bar_size[2], layout.colour_tab_bar)
    end
    if tab.upcoming ~= nil then
      local s = layout.tab_lock_size
      Art(L.mark, layout.lock, x - s * 0.75, y, s, s, WHITE, layout.tab_alpha)
    end
  end
end

-- ---- the nodes -----------------------------------------------------------------------------------------------------

-- the centre and the size of node `k` of `count`: on the diagonal from node_first (the first match, nearest) to
-- node_last (the boss, farthest), the size shrinking towards node_scale_far; the boss node boss_scale larger
local function NodePlace(k, count, boss)
  local t = count > 1 and (k - 1) / (count - 1) or 0
  local x = layout.node_first[1] + (layout.node_last[1] - layout.node_first[1]) * t
  local y = layout.node_first[2] + (layout.node_last[2] - layout.node_first[2]) * t
  local size = layout.node_size * (1 + (layout.node_scale_far - 1) * t)
  if boss then
    size = size * layout.boss_scale
  end
  return x, y, size
end

local function NodeColour(st, boss)
  if st == SVR.NODE.cleared then
    return layout.colour_node_cleared
  elseif st == SVR.NODE.current then
    return boss and layout.colour_node_boss or layout.colour_node_current
  end
  return boss and layout.colour_node_boss or layout.colour_node_locked
end

local function DrawSpine(level, count)
  for k = 1, count - 1 do
    local x1, y1 = NodePlace(k, count)
    local x2, y2 = NodePlace(k + 1, count)
    local lit = SVR.node(level, k) == SVR.NODE.cleared
    local s = layout.spine_dot
    Plain(L.plate, "circle", (x1 + x2) / 2, (y1 + y2) / 2, s, s, lit and layout.colour_spine or layout.colour_spine_dim)
  end
end

local function DrawNode(level, k, match, count)
  local x, y, size = NodePlace(k, count, match.boss)
  local st = SVR.node(level, k)
  if k == shown.node then
    local m = layout.glow_margin * 2
    Plain(L.glow, "circle", x, y, size + m, size + m, layout.colour_focus, layout.glow_alpha)
  end
  Plain(L.node, "circle", x, y, size, size, NodeColour(st, match.boss))
  Crest(match.emblem, x, y, size * layout.crest_share, st == SVR.NODE.locked and layout.colour_silhouette or WHITE)
  if st == SVR.NODE.cleared then
    Art(L.mark, layout.cleared, x + size * 0.32, y - size * 0.32, size * 0.42, size * 0.42)
  elseif st == SVR.NODE.locked then
    Art(L.mark, layout.lock, x + size * 0.32, y - size * 0.32, size * 0.32, size * 0.32)
  end
  local label = match.boss and Kit.text(T.boss) or tostring(k)
  Line(label, x, y + size * layout.node_number_drop, layout.text_small, nil, true)
end

local function DrawNodes(level, order)
  local count = #order.matches
  DrawSpine(level, count)
  for k, match in ipairs(order.matches) do
    DrawNode(level, k, match, count)
  end
end

-- ---- the panel and the missions --------------------------------------------------------------------------------------

-- the difficulties `level` was cleared on, by name ("" none)
local function ClearedList(level)
  local names = {}
  for _, d in ipairs(SVR.screen().difficulties) do
    if SVR.cleared(level, d.id) then
      names[#names + 1] = TextOf(d.title)
    end
  end
  return table.concat(names, " · ")
end

local function DrawPanel(level, order)
  local box, lines = layout.panel_box, layout.panel_lines
  local room = box[1] + box[3] - layout.text_margin
  PlateBox(box, layout.colour_plate, layout.plate_alpha)
  local match = order.matches[shown.node]
  if match ~= nil then
    local st = SVR.node(level, shown.node)
    local c = layout.panel_crest
    Crest(match.emblem, c[1], c[2], layout.panel_crest_size, st == SVR.NODE.locked and layout.colour_silhouette or WHITE)
    local head = Kit.format(T.number, shown.node, #order.matches)
    if match.boss then
      head = head .. "  " .. Kit.text(T.boss)
    end
    Line(head, lines[1][1], lines[1][2], layout.text_small, room - lines[1][1])
    Line(match.rival ~= "" and match.rival or Kit.text(T.hidden), lines[2][1], lines[2][2], layout.text_large,
      room - lines[2][1])
    Line(Kit.format(T.level, match.level or 0), lines[3][1], lines[3][2], layout.text_title, room - lines[3][1])
  end
  local run = SVR.run(level)
  local run_line = run.next > 0 and Kit.format(T.run_at, DifficultyTitle(run.difficulty), run.next) or Kit.text(T.no_run)
  Line(run_line, lines[4][1], lines[4][2], layout.text_title, room - lines[4][1])
  local cleared = ClearedList(level)
  if cleared ~= "" then
    Line(Kit.format(T.cleared, cleared), lines[5][1], lines[5][2], layout.text_small, room - lines[5][1])
  end
end

local function DrawMissions(level)
  local box = layout.missions_box
  PlateBox(box, layout.colour_plate, layout.plate_alpha)
  Line(Kit.text(T.missions), layout.missions_title[1], layout.missions_title[2], layout.text_title)
  local x, room = layout.mission_first[1], layout.mission_tokens_x - layout.mission_first[1] - layout.text_margin
  for i, mission in ipairs(level.missions) do
    local y = layout.mission_first[2] + (i - 1) * layout.mission_pitch
    if y > box[2] + box[4] then
      break
    end
    Line(Kit.format(VRFW.ids.crc32(mission.text), mission.value), x, y, layout.text_small, room)
    local paid = SVR.paid(level, mission)
    Line(paid and Kit.text(T.done) or Kit.format(T.tokens, mission.tokens), layout.mission_tokens_x, y,
      layout.text_small, layout.mission_mark_x - layout.mission_tokens_x - layout.mission_mark_size)
    if paid then
      local s = layout.mission_mark_size
      Art(L.mark, layout.cleared, layout.mission_mark_x, y, s, s)
    end
  end
  Line(Kit.format(T.held, SVR.tokens_held()), layout.tokens_held[1], layout.tokens_held[2], layout.text_title)
end

local function DrawGuideLine()
  local text = ""
  local level, order = ShownLevel(), ShownOrder()
  local match = order ~= nil and order.matches[shown.node] or nil
  if match ~= nil then
    text = match.rival or ""
  elseif tabs[shown.tab] ~= nil and tabs[shown.tab].upcoming ~= nil then
    text = Kit.text(T.soon)
  elseif level ~= nil then
    text = LevelName(level)
  end
  funcLuaMenuCommand(CMD.text, L.guide_line, L.guide_text, text, 0)
end

local function SetButtonGuide()
  local entries = {}
  local level = ShownLevel()
  if level ~= nil then
    entries[#entries + 1] = {text = T.play, icon = VRFW.menu_keys.GLYPH_ENTER, command = KEY.enter}
    if SVR.run(level).next > 0 then
      entries[#entries + 1] = {text = T.abandon, icon = VRFW.menu_keys.GLYPH_FUNC2, command = KEY.abandon}
    end
  end
  if #tabs > 1 then
    entries[#entries + 1] = {text = T.levels, icon = VRFW.menu_keys.GLYPH_FUNCR1, command = KEY.next}
  end
  VRFW.footer_prompts.set(SCREEN, MENU, entries, {guide = L.button_guide})
end

local function DrawAll()
  state.redraw_frames = 0
  Kit.begin()
  funcLuaMenuCommand(CMD.visible, L.cursor, 0, false)
  DrawTabs()
  local level, order = ShownLevel(), ShownOrder()
  if level ~= nil then
    Line(LevelName(level), layout.level_name[1], layout.level_name[2], layout.text_large)
    DrawNodes(level, order)
    DrawPanel(level, order)
    DrawMissions(level)
  elseif tabs[shown.tab] ~= nil then
    Line(Kit.text(T.soon), layout.level_name[1], layout.level_name[2], layout.text_large)
  end
  Kit.finish()
  DrawGuideLine()
end

local function Redraw()
  SetButtonGuide()
  DrawAll()
end

-- ---- actions -------------------------------------------------------------------------------------------------------

local function Buzz()
  funcLuaCommand(VRFW.commands.SND_PLAY_SE, SE.buzzer)
end

-- Leaves the mode (Step): the screen fades out, then the game resets back into the «Game modes» scene.
local function Leave()
  fade.pending = false
  VRFW.reset.fade(true, layout ~= nil and layout.fade_time or 0.3)
  state.closing, state.close_frames = true, 0
  Log("leave, tab", shown.tab)
end

local function EndMode()
  if not VRFW.mode.leave(SVR.MODE) then
    Log.warn("the mode", SVR.MODE, "was not entered: back to the host's scene")
    VRFW.mode.return_to_host()
  end
end

-- the screen takes keys again (a question answered no, a launch that did not go ahead)
local function Resume(why)
  Log("the screen takes keys again:", tostring(why))
  local level = ShownLevel()
  if level ~= nil then
    shown.node = CurrentNode(level)
  end
  state.ready = true
  Redraw()
end

-- the coroutine `fn` runs over the screen from the next Step (the screen takes no key meanwhile)
local function RunOverScreen(fn)
  state.ready = false
  over_screen = coroutine.create(fn)
end

-- Plays the run's next match of `level` (with no run: the difficulty picked first starts it). Runs over the screen.
local function PlayNext(level)
  local order = SVR.order(level)
  if SVR.run(level).next == 0 then
    local texts, ids = {}, {}
    for _, d in ipairs(SVR.screen().difficulties) do
      local q = d.question ~= "" and d.question or d.title
      local ok, text = pcall(string.format, TextOf(q), LevelName(level))
      texts[#texts + 1] = ok and text or TextOf(q)
      ids[#ids + 1] = d.id
    end
    local picked = VRFW.question.pick(texts)
    if picked == nil then
      Resume("no difficulty picked")
      return
    end
    SVR.start_run(level, ids[picked])
  else
    local run = SVR.run(level)
    local match = order.matches[run.next]
    local rival = match ~= nil and match.rival or ""
    if not VRFW.question.ask(Kit.format(T.play_match, run.next, #order.matches, rival)) then
      Resume("match not played")
      return
    end
  end
  local result, why = SVR.play(level, function(reason) Resume(reason) end)
  if result ~= "match" then
    Resume(why)
  end
end

local function Accept()
  local level = ShownLevel()
  if level == nil or #ShownOrder().matches == 0 then
    Buzz()
    return
  end
  funcLuaCommand(VRFW.commands.SND_PLAY_SE, SE.decide)
  RunOverScreen(function() PlayNext(level) end)
end

local function Abandon()
  local level = ShownLevel()
  if level == nil or SVR.run(level).next == 0 then
    Buzz()
    return
  end
  funcLuaCommand(VRFW.commands.SND_PLAY_SE, SE.decide)
  RunOverScreen(function()
    if VRFW.question.ask(Kit.text(T.abandon_ask)) then
      SVR.abandon(level)
    end
    Resume("abandon asked")
  end)
end

local function MoveNode(direction)
  local order = ShownOrder()
  local count = order ~= nil and #order.matches or 0
  local k = shown.node + direction
  if count == 0 or k < 1 or k > count then
    return
  end
  shown.node = k
  funcLuaCommand(VRFW.commands.SND_PLAY_SE, SE.move)
  DrawAll()
end

local function ShowTab(i)
  if #tabs < 2 then
    return
  end
  shown.tab = (i - 1) % #tabs + 1
  local level = ShownLevel()
  shown.node = level ~= nil and CurrentNode(level) or 1
  funcLuaCommand(VRFW.commands.SND_PLAY_SE, SE.move)
  Redraw()
end

local KEY_MOVES = {[FN.accept] = Accept, [FN.abandon] = Abandon,
  [FN.up] = function() MoveNode(1) end, [FN.down] = function() MoveNode(-1) end,
  [FN.previous] = function() ShowTab(shown.tab - 1) end, [FN.next] = function() ShowTab(shown.tab + 1) end}

local function Busy()
  return not state.ready or state.closing
end

-- What the last match did to its run, shown once over the screen: lost (the run starts again), cleared (on which
-- difficulty, then each mission it paid).
local function ShowOutcome(outcome)
  if outcome.kind == SVR.OUTCOME.lost then
    VRFW.question.notice(Kit.text(T.lost))
  elseif outcome.kind == SVR.OUTCOME.cleared then
    VRFW.question.notice(Kit.format(T.cleared_notice, DifficultyTitle(outcome.difficulty)))
    for _, mission in ipairs(outcome.paid or {}) do
      VRFW.question.notice(Kit.format(T.paid, Kit.format(VRFW.ids.crc32(mission.text), mission.value), mission.tokens))
    end
  end
  Resume("outcome shown")
end

-- ---- the engine's callbacks ----------------------------------------------------------------------------------------

local function BareRow(layer, idx)
  funcLuaMenuCommand(CMD.text, layer, TEXT_ON, "", idx)
  funcLuaMenuCommand(CMD.text, layer, TEXT_OFF, "", idx)
  funcLuaMenuCommand(CMD.text_visible, layer, TEXT_ON, layer == L.text, idx)
  funcLuaMenuCommand(CMD.text_visible, layer, TEXT_OFF, false, idx)
  for _, mesh in ipairs(ROW_MESHES) do
    funcLuaMenuCommand(CMD.mesh_visible, layer, mesh, false, idx)
  end
  funcLuaMenuCommand(CMD.attach_trace, layer, idx, CURSOR_LOCATOR, false)
end

local function SetupHeader()
  SetupSoccerTopCommonHeaderLayerInfo(L.header, VRFW.ids.crc32(HEADER.atlas), HEADER.title, HEADER.main_icon,
    HEADER.sub_icon, HEADER.mode_base, HEADER.title, HEADER.main_icon_node, HEADER.sub_icon_node, HEADER.mode_base_node)
  SwapSoccerTopCommonHeaderMenuModeIconTexture(HEADER.mode_plate)
  UpdateHeader(HEADER.kind)
  funcLuaMenuCommand(CMD.text, L.header, L.header_text, Kit.text(T.title), 0)
end

function OnInit()
  Log = VRFW.logger.new("super_victory_road_screen")
  Kit = VRFW.screen_kit.new({log = Log, caps = INSTANCES})
  SVR = VictoryRoadDeluxe.SuperVictoryRoad
  -- the root of the mode's own scene fades itself in (docs/framework/modes-hub.md), once its first page is drawn
  fade.pending, fade.frame = false, 0
  state.ready, state.closing, over_screen = false, false, nil
  SVR.enter()
  local read = SVR.screen()
  layout = ReadLayout(read.layout)
  tabs = layout ~= nil and ReadTabs(read) or {}
  if layout == nil or #read.levels == 0 then
    Log.warn("no layout or no level: the mode ends")
    Leave()
    return
  end
  shown.tab = 1
  local outcome = SVR.outcome
  for i, tab in ipairs(tabs) do
    if tab.level ~= nil and outcome ~= nil and tab.level.id == outcome.level then
      shown.tab = i
    end
  end
  shown.node = CurrentNode(tabs[shown.tab].level)
  if outcome ~= nil then
    SVR.outcome = nil
    over_screen = coroutine.create(function() ShowOutcome(outcome) end)
  end
  Log("open", #read.levels, "level(s),", #tabs, "tab(s), tab", shown.tab, "node", shown.node)
end

function OnSetupLayer(a1, a2)
  Kit.forget()                  -- a layer that (re)opens has none of the commands sent so far
  if a1 == L.header then
    SetupHeader()
  elseif a1 == L.row or a1 == L.text then
    BareRow(a1, a2)
    state.dirty = state.dirty or a1 == L.text
  elseif INSTANCES[a1] ~= nil then
    state.dirty = true           -- an instance the pool opened: the next Step draws the screen again
  end
end

function OnOpenLayer(a1, a2)
  Kit.forget()
  if a1 == L.row and a2 == 0 and layout ~= nil and not state.closing then
    Kit.open_list_anchor(a1, L.cursor)
    Redraw()
    fade.pending, fade.frame = true, 0
    state.ready = over_screen == nil
  elseif a1 == L.header then
    funcLuaMenuCommand(CMD.text, L.header, L.header_text, Kit.text(T.title), 0)
  elseif a1 == L.guide_line and layout ~= nil then
    DrawGuideLine()
  end
end

function OnFunction(a1, a2)
  if Busy() then
    return 1
  end
  local move = KEY_MOVES[a1] or KEY_MOVES[a2]
  if move ~= nil then
    move()
  end
  return 1
end

function OnEnter(a1)
  if L_KEY_GUIDES[a1] then
    return 1
  end
end

function OnBack()
  if Busy() then
    return 1
  end
  funcLuaCommand(VRFW.commands.SND_PLAY_SE, SE.back)
  Leave()
  return 1
end

-- the scene's fade-in, a few frames after the first page is drawn
local function RootFade()
  if not fade.pending then
    return
  end
  fade.frame = fade.frame + 1
  if fade.frame < layout.fade_settle_frames then
    return
  end
  fade.pending = false
  VRFW.reset.fade(false, layout.fade_time)
  Log("fade in")
end

-- frame-calls: own screen: the texture loads (only while one waits), the fade-in once, the screen's coroutine while one
-- runs, a redraw only when dirty or a picture still loads; no pointer polling
function Step()
  Kit.settle()
  if state.closing then
    state.close_frames = state.close_frames + 1
    if VRFW.reset.fade_done() or state.close_frames >= WAIT.close_frames then
      state.closing, state.ready = false, false
      EndMode()
    end
    return
  end
  RootFade()
  if over_screen ~= nil then
    if fade.pending then
      return                     -- the outcome notice waits for the screen to be shown
    end
    local ok, err = coroutine.resume(over_screen)
    if not ok then
      Log.warn("the screen's coroutine failed:", tostring(err))
      Resume("coroutine failed")
    end
    if not ok or coroutine.status(over_screen) == "dead" then
      over_screen = nil
    end
    return
  end
  if not state.ready then
    return
  end
  if state.dirty then
    state.dirty = false
    DrawAll()
  elseif Kit.waiting then
    state.redraw_frames = state.redraw_frames + 1
    if state.redraw_frames >= WAIT.redraw_frames then
      DrawAll()
    end
  end
end
