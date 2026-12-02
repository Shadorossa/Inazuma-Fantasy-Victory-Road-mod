-- victoryroaddeluxe_super_victory_road_menu (plain Lua 5.2 source): the Super Victory Road screen
-- (docs/mods/victoryroaddeluxe-game-modes.md, docs/plans/mods/victoryroaddeluxe-super-victory-road.md), the root of the
-- mode's own scene: the «Game modes» card resets straight into it (start = root_menu), and so does the way back of a
-- run's match (helpers: VictoryRoadDeluxe.SuperVictoryRoad, Modes/SuperVictoryRoad/Patches/all/100_super_victory_road.lua).
-- No stadium: the game's menu background. Two pages:
-- * The level selector (the page it opens on): left, the focused level's boss captain from the waist up, a still 3D
--   model card (VRFW.model_card.pool, `static`: his stand, as the player page shows a player), with his name and the
--   boss crest; right, every level as a row (its name, the rival level, the run's progress, the best difficulty
--   cleared), the coming levels «???» with a lock and their title («Próximamente»); bottom, the focused level's rewards and the Challenge tokens held.
--   Any level opens, in any order; each keeps its own run. Up / Down (the wheel, the hover) move the focus, Accept (a
--   click) opens the level's route, Back leaves the mode.
-- * A level's route: its matches as nodes on one diagonal that rises to the boss, smaller the farther up (the chain
--   board's node perspective). Only the matches the run won and its current one show their rival (crest, name); the
--   next ones show «?», the boss a crown, until the run reaches them. Right, the focused match's panel and the level's
--   missions with their Challenge tokens. Accept (a click on the current match) plays the run's next match (with no
--   run: picks the difficulty first, which starts it), X gives the run up, Back goes back to the selector. After a match
--   the screen opens on that level's route and shows what the match did to the run (lost: the run starts again;
--   cleared: the missions paid).
-- Layers: Modes/SuperVictoryRoad/Menus/super_victory_road.toml; layout and art: [config.super_victory_road.screen].
-- Event-driven: the screen is drawn on a key, a pointer event, a layer's opening or a texture still loading; Step runs
-- the screen's coroutine, the fade, the captain's model card (its build) and the pointer (read only in frames with
-- input news, VRFW.input_news).
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

local SCREEN = "victoryroaddeluxe_super_victory_road_menu"
local MENU = @crc:victoryroaddeluxe_super_victory_road_menu@
local L = {
  row = @crc:save01_02_list_item@,                 -- the input anchor (one instance, off screen)
  header = @crc:mainmenu90_01_header@, header_text = @crc:_text_sub_title02@,
  guide_line = @crc:mainmenu90_05_content_guide_line01@, guide_text = @crc:_text_guide01@,
  cursor = @crc:cmn05_01_cursor@, button_guide = @crc:mainmenu01_06_base_button_guide@,
  background = @crc:mainmenu90_00_background@, backdrop = @crc:victoryroaddeluxe_super_victory_road_backdrop@,
  plate = @crc:victoryroaddeluxe_super_victory_road_plate@, glow = @crc:victoryroaddeluxe_super_victory_road_glow@,
  node = @crc:victoryroaddeluxe_super_victory_road_node@, icon = @crc:victoryroaddeluxe_super_victory_road_icon@,
  mark = @crc:victoryroaddeluxe_super_victory_road_mark@, text = @crc:victoryroaddeluxe_super_victory_road_text@,
}
-- the captain's model card layers (Menus/super_victory_road.toml), the pool takes the first captain_pool_cap of them
local CAPTAIN_LAYERS = {@crc:victoryroaddeluxe_super_victory_road_captain_01@,
  @crc:victoryroaddeluxe_super_victory_road_captain_02@, @crc:victoryroaddeluxe_super_victory_road_captain_03@,
  @crc:victoryroaddeluxe_super_victory_road_captain_04@}
local L_KEY_GUIDES = {[@crc:mainmenu01_07_button_guide@] = true, [@crc:mainmenu01_10_return_arrow_button_guide@] = true}
-- The instance counts of Menus/super_victory_road.toml, the pools every draw fills from the first instance on.
local INSTANCES = {[L.plate] = 24, [L.glow] = 1, [L.node] = 16, [L.icon] = 18, [L.mark] = 32, [L.text] = 48}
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
local CMD = {visible = @crc:CMND_SET_LAYER_VISIBLE@, text = @crc:CMND_SET_MENU_TEXT_STRING@,
  text_visible = @crc:CMND_SET_MENU_TEXT_VISIBLE@, mesh_visible = @crc:CMND_SET_MESH_VISIBLE@,
  attach_trace = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@}
-- the OnFunction ids of the anchor's keys (Menus/super_victory_road.toml)
local FN = {accept = @crc:victoryroaddeluxe_super_victory_road_accept@, up = @crc:victoryroaddeluxe_super_victory_road_up@,
  down = @crc:victoryroaddeluxe_super_victory_road_down@, left = @crc:victoryroaddeluxe_super_victory_road_left@,
  right = @crc:victoryroaddeluxe_super_victory_road_right@, abandon = @crc:victoryroaddeluxe_super_victory_road_abandon@}
local KEY = {enter = @crc:CMD_ENTER@, abandon = @crc:CMD_FUNC2@}
local T = {title = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Title@,
  play_match = @crc:VictoryRoadDeluxe.SuperVictoryRoad.PlayMatch@, number = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MatchNumber@,
  boss = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Boss@, level = @crc:VictoryRoadDeluxe.SuperVictoryRoad.RivalLevel@,
  hidden = @crc:VictoryRoadDeluxe.SuperVictoryRoad.RivalHidden@, run_at = @crc:VictoryRoadDeluxe.SuperVictoryRoad.RunAt@,
  no_run = @crc:VictoryRoadDeluxe.SuperVictoryRoad.NoRun@, cleared = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Cleared@,
  missions = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Missions@, tokens = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionTokens@,
  done = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionDone@, held = @crc:VictoryRoadDeluxe.SuperVictoryRoad.TokensHeld@,
  abandon = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Abandon@, abandon_ask = @crc:VictoryRoadDeluxe.SuperVictoryRoad.AbandonAsk@,
  lost = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Lost@, cleared_notice = @crc:VictoryRoadDeluxe.SuperVictoryRoad.ClearedNotice@,
  paid = @crc:VictoryRoadDeluxe.SuperVictoryRoad.PaidNotice@, play = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Play@,
  choose = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Choose@, locked = @crc:VictoryRoadDeluxe.SuperVictoryRoad.LockedLevel@,
  unknown = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Unknown@, progress = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Progress@,
  best = @crc:VictoryRoadDeluxe.SuperVictoryRoad.BestCleared@, not_cleared = @crc:VictoryRoadDeluxe.SuperVictoryRoad.NotCleared@,
  rewards = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Rewards@}
-- the [config.super_victory_road.screen] keys the screen needs
local LAYOUT_KEYS = {"captain_box", "captain_feet", "captain_centre", "captain_height", "captain_pool_cap",
  "captain_name", "captain_crest", "captain_crest_size", "captain_lock_size", "row_box", "row_pitch", "row_limit",
  "row_name", "row_level", "row_progress", "row_best", "row_lock", "row_lock_size", "rewards_box", "rewards_line",
  "rewards_held", "level_name", "node_first", "node_last", "node_size", "node_scale_far", "boss_scale", "crest_share",
  "node_number_drop", "spine_dot", "unknown_scale", "panel_box", "panel_crest", "panel_crest_size", "panel_lines",
  "missions_box", "missions_title", "mission_first", "mission_pitch", "mission_tokens_x", "mission_mark_x",
  "mission_mark_size", "tokens_held", "text_large", "text_title", "text_small", "text_offset", "text_unit_px",
  "text_margin", "glow_margin", "glow_alpha", "plate_alpha", "colour_plate", "colour_row", "colour_row_locked",
  "colour_focus", "colour_node_cleared", "colour_node_current", "colour_node_locked", "colour_node_boss",
  "colour_spine", "colour_spine_dim", "lock", "cleared", "crown", "fade_time", "fade_settle_frames"}
local PAGE = {selector = "selector", route = "route"}
local WHITE = {1, 1, 1}
local WAIT = {close_frames = 120}

local Log, Kit, Ptr, SVR, Captain
local layout = nil          -- [config.super_victory_road.screen]; nil when a key is missing (the screen closes)
local rows = {}             -- the selector's rows: the levels, then the coming levels: each {level = record} or {upcoming = record}
local shown = {page = PAGE.selector, row = 1, top = 1, node = 1}
local zones = {}            -- the pointer boxes of the page drawn last, by id (a row, a node): {x, y, hw, hh}
local state = {ready = false, closing = false, close_frames = 0, dirty = false}
local over_screen = nil     -- the coroutine over the screen: a question, a notice, a match's launch
local fade = {pending = false, frame = 0}
local Selector, Route = {}, {}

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

local function ReadRows(read)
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

-- the focused row's level (nil on a coming level)
local function ShownLevel()
  local row = rows[shown.row]
  return row ~= nil and row.level or nil
end

-- the row's short name: its title, else the chain's title
local function RowTitle(row)
  if row.upcoming ~= nil then
    return Kit.text(T.locked)
  end
  local title = TextOf(row.level.title)
  if title ~= "" then
    return title
  end
  local order = SVR.order(row.level)
  return order.board ~= nil and order.board.title or row.level.id
end

local function LevelName(level)
  local name = TextOf(level.name)
  return name ~= "" and name or RowTitle({level = level})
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

local function Crest(emblem, x, y, size)
  if (emblem or "") == "" then
    return nil
  end
  return Quad(L.icon, VRFW.atlases.EMBLEM_FOLDER .. emblem .. ".g4tx", emblem, x, y, size, size, WHITE)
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

-- ---- the level selector --------------------------------------------------------------------------------------------

-- the captain card wanted for `level`: his boss team's captain in its kit, the stand only, his body from the waist up
function Selector.want(level)
  local box = layout.captain_box
  return {card = SVR.captain(level), team = SVR.order(level).boss_team or 0, static = true,
    box = {x = box[1], y = box[2], w = box[3], h = box[4]}, feet = layout.captain_feet,
    centre = layout.captain_centre, height = layout.captain_height}
end

-- The captain shown: the focused level's (on the selector only; none on a coming level), the other levels' kept loaded
-- (hidden) nearest first, so moving the focus swaps the model at once.
function Selector.show_captain()
  local level = ShownLevel()
  if shown.page ~= PAGE.selector or level == nil then
    Captain.hide()
    return
  end
  local preload = {}
  for step = 1, #rows do
    for _, i in ipairs({shown.row - step, shown.row + step}) do
      if rows[i] ~= nil and rows[i].level ~= nil then
        preload[#preload + 1] = Selector.want(rows[i].level)
      end
    end
  end
  Captain.set(Selector.want(level), preload)
end

-- left: the captain's name and the boss crest (a coming level: the lock and «???»)
function Selector.draw_captain(row)
  local c, size = layout.captain_crest, layout.captain_crest_size
  local name_at = layout.captain_name
  if row.upcoming ~= nil then
    Art(L.mark, layout.lock, c[1], c[2], layout.captain_lock_size, layout.captain_lock_size)
    Line(Kit.text(T.locked), name_at[1], name_at[2], layout.text_large)
    return
  end
  local order = SVR.order(row.level)
  local boss = order.matches[#order.matches]
  Crest(boss ~= nil and boss.emblem or "", c[1], c[2], size)
  local card = SVR.captain(row.level)
  local chara = card ~= 0 and VRFW.host.command(VRFW.commands.PARAM_TO_CHARA, card) or 0
  local name = (tonumber(chara) or 0) ~= 0 and VRFW.host.command(VRFW.commands.CHARA_NAME, chara) or ""
  Line(type(name) == "string" and name or "", name_at[1], name_at[2], layout.text_large,
    layout.captain_box[1] + layout.captain_box[3] - name_at[1])
end

-- the box (left, top, width, height) of row `i`, or nil when it is scrolled out
function Selector.row_box(i)
  local k = i - shown.top
  if k < 0 or k >= layout.row_limit then
    return nil
  end
  local b = layout.row_box
  return b[1], b[2] + k * layout.row_pitch, b[3], b[4]
end

-- one level row: its plate (the focused one with the focus bar on its left), name, rival level, progress, best clear
function Selector.draw_row(i, row)
  local x, y, w, h = Selector.row_box(i)
  if x == nil then
    return
  end
  local locked = row.upcoming ~= nil
  PlateBox({x, y, w, h}, locked and layout.colour_row_locked or layout.colour_row, layout.plate_alpha)
  if i == shown.row then
    Plain(L.glow, "square", x - layout.glow_margin / 2, y + h / 2, layout.glow_margin, h, layout.colour_focus,
      layout.glow_alpha)
  end
  zones[i] = {x = x + w / 2, y = y + h / 2, hw = w / 2, hh = h / 2}
  local room = w - layout.text_margin
  Line(RowTitle(row), x + layout.row_name[1], y + layout.row_name[2], layout.text_title, room - layout.row_name[1])
  if locked then
    Line(TextOf(row.upcoming.title), x + layout.row_level[1], y + layout.row_level[2], layout.text_small)
    local s = layout.row_lock_size
    Art(L.mark, layout.lock, x + layout.row_lock[1], y + layout.row_lock[2], s, s)
    return
  end
  local level = row.level
  Line(Kit.format(T.level, SVR.rival_level(level)), x + layout.row_level[1], y + layout.row_level[2], layout.text_small)
  Line(Kit.format(T.progress, SVR.progress(level)), x + layout.row_progress[1], y + layout.row_progress[2],
    layout.text_small)
  local best = SVR.best(level)
  Line(best ~= nil and Kit.format(T.best, TextOf(best.title)) or Kit.text(T.not_cleared), x + layout.row_best[1],
    y + layout.row_best[2], layout.text_small, room - layout.row_best[1])
end

-- bottom: the focused level's rewards (the tokens its missions paid, of all they pay) and the tokens held
function Selector.draw_rewards()
  PlateBox(layout.rewards_box, layout.colour_plate, layout.plate_alpha)
  local level = ShownLevel()
  local room = layout.rewards_box[1] + layout.rewards_box[3] - layout.text_margin
  if level ~= nil then
    local at = layout.rewards_line
    Line(Kit.format(T.rewards, SVR.rewards(level)), at[1], at[2], layout.text_title, room - at[1])
  end
  local held = layout.rewards_held
  Line(Kit.format(T.held, SVR.tokens_held()), held[1], held[2], layout.text_title, room - held[1])
end

function Selector.draw()
  local row = rows[shown.row]
  if row ~= nil then
    Selector.draw_captain(row)
  end
  for i, r in ipairs(rows) do
    Selector.draw_row(i, r)
  end
  Selector.draw_rewards()
end

-- ---- a level's route -----------------------------------------------------------------------------------------------

-- the centre and the size of node `k` of `count`: on the diagonal from node_first (the first match, nearest) to
-- node_last (the boss, farthest), the size shrinking towards node_scale_far; the boss node boss_scale larger
function Route.place(k, count, boss)
  local t = count > 1 and (k - 1) / (count - 1) or 0
  local x = layout.node_first[1] + (layout.node_last[1] - layout.node_first[1]) * t
  local y = layout.node_first[2] + (layout.node_last[2] - layout.node_first[2]) * t
  local size = layout.node_size * (1 + (layout.node_scale_far - 1) * t)
  if boss then
    size = size * layout.boss_scale
  end
  return x, y, size
end

function Route.colour(st, boss)
  if st == SVR.NODE.cleared then
    return layout.colour_node_cleared
  elseif st == SVR.NODE.current then
    return boss and layout.colour_node_boss or layout.colour_node_current
  end
  return boss and layout.colour_node_boss or layout.colour_node_locked
end

-- What a match shows inside a box centred on (x, y) of side `size`: its crest once the run reached it; before, the
-- boss's crown or a «?».
function Route.face(level, k, match, x, y, size)
  if SVR.revealed(level, k) then
    Crest(match.emblem, x, y, size)
  elseif match.boss then
    Art(L.mark, layout.crown, x, y, size, size)
  else
    Line(Kit.text(T.unknown), x, y, layout.unknown_scale * size / layout.node_size, nil, true)
  end
end

function Route.draw_spine(level, count)
  for k = 1, count - 1 do
    local x1, y1 = Route.place(k, count)
    local x2, y2 = Route.place(k + 1, count)
    local lit = SVR.node(level, k) == SVR.NODE.cleared
    local s = layout.spine_dot
    Plain(L.plate, "circle", (x1 + x2) / 2, (y1 + y2) / 2, s, s, lit and layout.colour_spine or layout.colour_spine_dim)
  end
end

function Route.draw_node(level, k, match, count)
  local x, y, size = Route.place(k, count, match.boss)
  local st = SVR.node(level, k)
  if k == shown.node then
    local m = layout.glow_margin * 2
    Plain(L.glow, "circle", x, y, size + m, size + m, layout.colour_focus, layout.glow_alpha)
  end
  Plain(L.node, "circle", x, y, size, size, Route.colour(st, match.boss))
  zones[k] = {x = x, y = y, hw = size / 2, hh = size / 2}
  Route.face(level, k, match, x, y, size * layout.crest_share)
  if st == SVR.NODE.cleared then
    Art(L.mark, layout.cleared, x + size * 0.32, y - size * 0.32, size * 0.42, size * 0.42)
  elseif st == SVR.NODE.locked then
    Art(L.mark, layout.lock, x + size * 0.32, y - size * 0.32, size * 0.32, size * 0.32)
  end
  local label = match.boss and Kit.text(T.boss) or tostring(k)
  Line(label, x, y + size * layout.node_number_drop, layout.text_small, nil, true)
end

-- the difficulties `level` was cleared on, by name ("" none)
function Route.cleared_list(level)
  local names = {}
  for _, d in ipairs(SVR.screen().difficulties) do
    if SVR.cleared(level, d.id) then
      names[#names + 1] = TextOf(d.title)
    end
  end
  return table.concat(names, " · ")
end

-- the rival line of match `k`: his name once the run reached him, else «unknown rival»
function Route.rival(level, k, match)
  return SVR.revealed(level, k) and (match.rival or "") ~= "" and match.rival or Kit.text(T.hidden)
end

function Route.draw_panel(level, order)
  local box, lines = layout.panel_box, layout.panel_lines
  local room = box[1] + box[3] - layout.text_margin
  PlateBox(box, layout.colour_plate, layout.plate_alpha)
  local match = order.matches[shown.node]
  if match ~= nil then
    local c = layout.panel_crest
    Route.face(level, shown.node, match, c[1], c[2], layout.panel_crest_size)
    local head = Kit.format(T.number, shown.node, #order.matches)
    if match.boss then
      head = head .. "  " .. Kit.text(T.boss)
    end
    Line(head, lines[1][1], lines[1][2], layout.text_small, room - lines[1][1])
    Line(Route.rival(level, shown.node, match), lines[2][1], lines[2][2], layout.text_large, room - lines[2][1])
    Line(Kit.format(T.level, match.level or 0), lines[3][1], lines[3][2], layout.text_title, room - lines[3][1])
  end
  local run = SVR.run(level)
  local run_line = run.next > 0 and Kit.format(T.run_at, DifficultyTitle(run.difficulty), run.next) or Kit.text(T.no_run)
  Line(run_line, lines[4][1], lines[4][2], layout.text_title, room - lines[4][1])
  local cleared = Route.cleared_list(level)
  if cleared ~= "" then
    Line(Kit.format(T.cleared, cleared), lines[5][1], lines[5][2], layout.text_small, room - lines[5][1])
  end
end

function Route.draw_missions(level)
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

function Route.draw(level)
  local order = SVR.order(level)
  Line(LevelName(level), layout.level_name[1], layout.level_name[2], layout.text_large)
  Route.draw_spine(level, #order.matches)
  for k, match in ipairs(order.matches) do
    Route.draw_node(level, k, match, #order.matches)
  end
  Route.draw_panel(level, order)
  Route.draw_missions(level)
end

-- ---- the whole screen ----------------------------------------------------------------------------------------------

local function DrawGuideLine()
  local text = ""
  local level = ShownLevel()
  if shown.page == PAGE.route and level ~= nil then
    local match = SVR.order(level).matches[shown.node]
    text = match ~= nil and Route.rival(level, shown.node, match) or LevelName(level)
  elseif level ~= nil then
    text = LevelName(level)
  elseif rows[shown.row] ~= nil then
    text = TextOf(rows[shown.row].upcoming.title)
  end
  funcLuaMenuCommand(CMD.text, L.guide_line, L.guide_text, text, 0)
end

local function SetButtonGuide()
  local entries = {}
  local level = ShownLevel()
  if shown.page == PAGE.selector and level ~= nil then
    entries[#entries + 1] = {text = T.choose, icon = VRFW.menu_keys.GLYPH_ENTER, command = KEY.enter}
  elseif shown.page == PAGE.route and level ~= nil then
    entries[#entries + 1] = {text = T.play, icon = VRFW.menu_keys.GLYPH_ENTER, command = KEY.enter}
    if SVR.run(level).next > 0 then
      entries[#entries + 1] = {text = T.abandon, icon = VRFW.menu_keys.GLYPH_FUNC2, command = KEY.abandon}
    end
  end
  VRFW.footer_prompts.set(SCREEN, MENU, entries, {guide = L.button_guide})
end

local function DrawAll()
  Kit.begin()
  zones = {}
  funcLuaMenuCommand(CMD.visible, L.cursor, 0, false)
  local level = ShownLevel()
  if shown.page == PAGE.route and level ~= nil then
    Route.draw(level)
  else
    Selector.draw()
  end
  Kit.finish()
  DrawGuideLine()
end

local function Redraw()
  SetButtonGuide()
  DrawAll()
end

-- the screen kit's redraw: a drawing that waited for textures is drawn again once they are in, while the screen shows
local function DrawWhenOpen()
  if state.ready and not state.closing then
    DrawAll()
  end
end

-- ---- actions -------------------------------------------------------------------------------------------------------

local function Sound(se)
  funcLuaCommand(VRFW.commands.SND_PLAY_SE, se)
end

-- Leaves the mode (Step): the captain's models are freed and the screen fades out, then the game resets back into the
-- «Game modes» scene.
local function Leave()
  fade.pending = false
  Captain.hide()
  VRFW.reset.fade(true, layout ~= nil and layout.fade_time or 0.3)
  state.closing, state.close_frames = true, 0
  Log("leave, page", shown.page, "row", shown.row)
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

-- Shows page `page` (the focused row's route, or the selector); the pointer's hover is forgotten, so the press that
-- turned the page acts on nothing of the new one.
local function ShowPage(page)
  shown.page = page
  local level = ShownLevel()
  if page == PAGE.route and level ~= nil then
    shown.node = CurrentNode(level)
  end
  Ptr.forget()
  Selector.show_captain()
  Redraw()
  Log("page", page, "row", shown.row)
end

-- Focuses selector row `i` (kept on screen by scrolling the rows); the captain follows.
local function FocusRow(i)
  if i < 1 or i > #rows or i == shown.row then
    return
  end
  shown.row = i
  if i < shown.top then
    shown.top = i
  elseif i >= shown.top + layout.row_limit then
    shown.top = i - layout.row_limit + 1
  end
  Sound(SE.move)
  Selector.show_captain()
  Redraw()
end

-- Focuses route node `k` of the shown level.
local function FocusNode(k)
  local level = ShownLevel()
  local count = level ~= nil and #SVR.order(level).matches or 0
  if count == 0 or k < 1 or k > count or k == shown.node then
    return
  end
  shown.node = k
  Sound(SE.move)
  DrawAll()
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

-- Accept: the selector opens the focused level's route (a coming level buzzes); the route plays the run's next match.
local function Accept()
  local level = ShownLevel()
  if level == nil or #SVR.order(level).matches == 0 then
    Sound(SE.buzzer)
    return
  end
  Sound(SE.decide)
  if shown.page == PAGE.selector then
    ShowPage(PAGE.route)
    return
  end
  RunOverScreen(function() PlayNext(level) end)
end

local function Abandon()
  local level = ShownLevel()
  if shown.page ~= PAGE.route or level == nil or SVR.run(level).next == 0 then
    Sound(SE.buzzer)
    return
  end
  Sound(SE.decide)
  RunOverScreen(function()
    if VRFW.question.ask(Kit.text(T.abandon_ask)) then
      SVR.abandon(level)
    end
    Resume("abandon asked")
  end)
end

-- A direction key: the selector's rows go up / down, the route's nodes along the diagonal.
local function Move(id)
  Ptr.key_step()
  if shown.page == PAGE.selector then
    if id == FN.up then
      FocusRow(shown.row - 1)
    elseif id == FN.down then
      FocusRow(shown.row + 1)
    end
  elseif id == FN.up or id == FN.right then
    FocusNode(shown.node + 1)
  else
    FocusNode(shown.node - 1)
  end
end

-- Accept from the keys or the pad; an accept the pointer made over a row or a node is the pointer's (PollPointer acts
-- on it once).
local function KeyAccept()
  if not (Ptr.owns() and Ptr.at() ~= nil) then
    Accept()
  end
end

local KEY_MOVES = {[FN.accept] = KeyAccept, [FN.abandon] = Abandon,
  [FN.up] = function() Move(FN.up) end, [FN.down] = function() Move(FN.down) end,
  [FN.left] = function() Move(FN.left) end, [FN.right] = function() Move(FN.right) end}

local function Busy()
  return not state.ready or state.closing
end

-- The pointer over the page drawn last: hovering a row or a node focuses it; a click on a row opens its route, a click
-- on the run's current node plays it (any other node only takes the focus); the wheel moves the focus.
local function PollPointer()
  local ev = Kit.poll_pointer(zones)
  local selector = shown.page == PAGE.selector
  if type(ev.hover) == "number" then
    if selector then FocusRow(ev.hover) else FocusNode(ev.hover) end
  end
  if type(ev.click) == "number" then
    Log("pointer click", shown.page, ev.click)
    if selector then
      FocusRow(ev.click)
      Accept()
    elseif ev.click == CurrentNode(ShownLevel()) then
      FocusNode(ev.click)
      Accept()
    else
      FocusNode(ev.click)
    end
  end
  if type(ev.wheel) == "number" then
    if selector then FocusRow(shown.row + ev.wheel) else FocusNode(shown.node - ev.wheel) end
  end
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

-- the list item without its plates and icons: the anchor shows nothing, a text line only its `on` text; the game's own
-- hover focus is off on them (the screen's pointer boxes decide what the mouse is over, docs/framework/pointer.md)
local function BareRow(layer, idx)
  funcLuaMenuCommand(VRFW.commands.SET_ON_CHANGE_FOCUS_MOUSE, layer, idx or 0, false)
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

-- The captain's pool of model cards on the first captain_pool_cap captain layers (at least one).
local function OpenCaptainPool()
  local size = layout ~= nil and math.floor(tonumber(layout.captain_pool_cap) or 1) or 1
  size = math.max(1, math.min(size, #CAPTAIN_LAYERS))
  local layers = {}
  for i = 1, size do
    layers[i] = CAPTAIN_LAYERS[i]
  end
  Captain = VRFW.model_card.pool({layers = layers, backdrop = L.backdrop, hide = {L.background}, log = Log})
  Log("captain pool", size, "layer(s)")
end

function OnInit()
  Log = VRFW.logger.new("super_victory_road_screen")
  Kit = VRFW.screen_kit.new({log = Log, caps = INSTANCES, redraw = DrawWhenOpen})
  Ptr = Kit.pointer()
  SVR = VictoryRoadDeluxe.SuperVictoryRoad
  -- the root of the mode's own scene fades itself in (docs/framework/modes-hub.md), once its first page is drawn
  fade.pending, fade.frame = false, 0
  state.ready, state.closing, over_screen = false, false, nil
  SVR.enter()
  local read = SVR.screen()
  layout = ReadLayout(read.layout)
  rows = layout ~= nil and ReadRows(read) or {}
  OpenCaptainPool()
  if layout == nil or #read.levels == 0 then
    Log.warn("no layout or no level: the mode ends")
    Leave()
    return
  end
  shown.page, shown.row, shown.top = PAGE.selector, 1, 1
  local outcome = SVR.outcome
  for i, row in ipairs(rows) do
    if row.level ~= nil and outcome ~= nil and row.level.id == outcome.level then
      shown.page, shown.row = PAGE.route, i
    end
  end
  shown.top = math.max(1, shown.row - layout.row_limit + 1)
  shown.node = CurrentNode(rows[shown.row].level)
  if outcome ~= nil then
    SVR.outcome = nil
    over_screen = coroutine.create(function() ShowOutcome(outcome) end)
  end
  Log("open", #read.levels, "level(s),", #rows, "row(s), page", shown.page, "row", shown.row, "node", shown.node)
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
  if a1 == L.row or a1 == L.text then
    funcLuaMenuCommand(VRFW.commands.SET_ON_CHANGE_FOCUS_MOUSE, a1, a2 or 0, false)
  end
  if a1 == L.row and a2 == 0 and layout ~= nil and not state.closing then
    Kit.open_list_anchor(a1, L.cursor)
    Ptr.reset()                  -- the press that opened the screen is no click on a row
    Selector.show_captain()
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

-- Back: from a route to the selector, from the selector out of the mode.
function OnBack()
  if Busy() then
    return 1
  end
  Sound(SE.back)
  if shown.page == PAGE.route then
    ShowPage(PAGE.selector)
  else
    Leave()
  end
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

-- frame-calls: own screen: the captain's model cards step (engine calls only while a model builds or is freed), the
-- fade-in once, the screen's coroutine while one runs, the pointer (read only in frames with input news) and a redraw
-- only when dirty (the textures a drawing waits for redraw it through the kit, DrawWhenOpen)
function Step()
  Captain.step()
  if state.closing then
    state.close_frames = state.close_frames + 1
    local done = VRFW.reset.fade_done() and Captain.released()
    if done or state.close_frames >= WAIT.close_frames then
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
  PollPointer()
  if state.dirty then
    state.dirty = false
    DrawAll()
  end
end
