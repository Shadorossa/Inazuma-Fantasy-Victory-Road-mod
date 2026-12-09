-- victoryroaddeluxe_super_victory_road_menu (plain Lua 5.2 source): the Super Victory Road screen, concept B «Cara a
-- cara» (docs/mods/victoryroaddeluxe-game-modes.md, docs/plans/mods/victoryroaddeluxe-super-victory-road-ui.md), the
-- root of the mode's own scene: the «Game modes» card resets straight into it (start = root_menu), and so do the way
-- back of a run's match and the team dock's Back (helpers: VictoryRoadDeluxe.SuperVictoryRoad,
-- Modes/SuperVictoryRoad/Patches/all/100_super_victory_road.lua). No stadium: the game's menu background, drawn in the
-- background pass (the backdrop) so the poster and the 3D models stand on it. Two pages:
-- * The level cards (the page it opens on): one big card per level (boss crest, name, rival level, the run's progress,
--   rewards, best clear; the coming levels locked), the focused level's boss captain standing beside them (a still 3D
--   model card of the rival pool). Up / Down (Left / Right, the wheel, the hover) move the focus, Accept (a click)
--   opens the level's run, R2 the Challenge Shop, Back leaves the mode.
-- * A level's run: the header chips (the level; the difficulties with the chosen one's hint, chosen with L1 / R1 before
--   a run starts, no popup), a VS poster of the shown match (the player's own captain in his team's kit left, the
--   rival's captain right once the run reached him, both 3D model cards turned to face each other; the match's number,
--   the rival's element and strength, both name plates with their crests, his key players' faces) and the timeline of
--   the run's matches (won ones green with crest and score, the current one gold «NOW», the next ones «?», the boss a
--   crown), the goals line and the missions chip. Left / Right show another match on the poster, Accept plays the run's
--   next match (with no run it starts one at the chosen difficulty), Y / V opens the missions sheet over the poster
--   (each mission's progress), X the team dock (its Back comes back here), R2 the Challenge Shop, Tab / Select gives the
--   run up (asked), Back goes back to the level cards. After a match the screen opens on that level's run and shows
--   what the match did (lost: the run starts again; cleared: the missions paid).
-- Layers: Modes/SuperVictoryRoad/Menus/super_victory_road.toml; layout and art: [config.super_victory_road.screen];
-- plates: Modes/SuperVictoryRoad/Images/super_victory_road_plates.
-- Event-driven: the screen is drawn on a key, a pointer event, a layer's opening or a texture still loading; Step runs
-- the screen's coroutine, the fade, the model cards (engine calls only while a model builds or is freed) and the
-- pointer (read only in frames with input news, VRFW.input_news).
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
  poster = @crc:victoryroaddeluxe_super_victory_road_poster@,
  plate = @crc:victoryroaddeluxe_super_victory_road_plate@, glow = @crc:victoryroaddeluxe_super_victory_road_glow@,
  node = @crc:victoryroaddeluxe_super_victory_road_node@, icon = @crc:victoryroaddeluxe_super_victory_road_icon@,
  mark = @crc:victoryroaddeluxe_super_victory_road_mark@, text = @crc:victoryroaddeluxe_super_victory_road_text@,
  face = @crc:victoryroaddeluxe_super_victory_road_face@,
}
-- the rival pool's model card layers (the boss captain on the level cards, the rival captain on the poster); the pool
-- takes the first captain_pool_cap of them; the player's own captain has one layer of his own
local CAPTAIN_LAYERS = {@crc:victoryroaddeluxe_super_victory_road_captain_01@,
  @crc:victoryroaddeluxe_super_victory_road_captain_02@, @crc:victoryroaddeluxe_super_victory_road_captain_03@,
  @crc:victoryroaddeluxe_super_victory_road_captain_04@}
local OWN_LAYER = @crc:victoryroaddeluxe_super_victory_road_own_01@
local L_KEY_GUIDES = {[@crc:mainmenu01_07_button_guide@] = true, [@crc:mainmenu01_10_return_arrow_button_guide@] = true}
-- The instance counts of Menus/super_victory_road.toml, the pools every draw fills from the first instance on.
local INSTANCES = {[L.poster] = 2, [L.plate] = 40, [L.glow] = 2, [L.node] = 16, [L.icon] = 24, [L.mark] = 24,
  [L.text] = 72, [L.face] = 3}
--@lib victoryroaddeluxe_mode_screen.lua#ScreenRows
-- the game's team roster («Plantilla de equipo»), opened by a straight reset whose Back comes back here
local DOCK = {menu = "soccer_team_dock_menu", crc = @crc:soccer_team_dock_menu@}
local CMD = {visible = @crc:CMND_SET_LAYER_VISIBLE@, text = @crc:CMND_SET_MENU_TEXT_STRING@,
  text_visible = @crc:CMND_SET_MENU_TEXT_VISIBLE@, mesh_visible = @crc:CMND_SET_MESH_VISIBLE@,
  attach_trace = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@}
-- the OnFunction ids of the anchor's keys (Menus/super_victory_road.toml)
local FN = {accept = @crc:victoryroaddeluxe_super_victory_road_accept@, up = @crc:victoryroaddeluxe_super_victory_road_up@,
  down = @crc:victoryroaddeluxe_super_victory_road_down@, left = @crc:victoryroaddeluxe_super_victory_road_left@,
  right = @crc:victoryroaddeluxe_super_victory_road_right@, abandon = @crc:victoryroaddeluxe_super_victory_road_abandon@,
  missions = @crc:victoryroaddeluxe_super_victory_road_missions@, team = @crc:victoryroaddeluxe_super_victory_road_team@,
  previous = @crc:victoryroaddeluxe_super_victory_road_previous_difficulty@,
  next = @crc:victoryroaddeluxe_super_victory_road_next_difficulty@, shop = @crc:victoryroaddeluxe_super_victory_road_shop@}
local KEY = {enter = @crc:CMD_ENTER@, abandon = @crc:CMD_FUNC2@, missions = @crc:CMD_FUNC3@, team = @crc:CMD_FUNC4@,
  previous = @crc:CMD_FUNCL1@, shop = @crc:CMD_FUNCR2@}
local T = {title = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Title@,
  number = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MatchNumber@, boss = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Boss@,
  level = @crc:VictoryRoadDeluxe.SuperVictoryRoad.RivalLevel@, hidden = @crc:VictoryRoadDeluxe.SuperVictoryRoad.RivalHidden@,
  cleared = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Cleared@, missions = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Missions@,
  tokens = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionTokens@, done = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionDone@,
  held = @crc:VictoryRoadDeluxe.SuperVictoryRoad.TokensHeld@, abandon = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Abandon@,
  abandon_ask = @crc:VictoryRoadDeluxe.SuperVictoryRoad.AbandonAsk@, lost = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Lost@,
  cleared_notice = @crc:VictoryRoadDeluxe.SuperVictoryRoad.ClearedNotice@,
  paid = @crc:VictoryRoadDeluxe.SuperVictoryRoad.PaidNotice@, play = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Play@,
  choose = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Choose@, locked = @crc:VictoryRoadDeluxe.SuperVictoryRoad.LockedLevel@,
  unknown = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Unknown@, progress = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Progress@,
  best = @crc:VictoryRoadDeluxe.SuperVictoryRoad.BestCleared@, not_cleared = @crc:VictoryRoadDeluxe.SuperVictoryRoad.NotCleared@,
  rewards = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Rewards@, vs = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Versus@,
  your_team = @crc:VictoryRoadDeluxe.SuperVictoryRoad.YourTeam@, no_team = @crc:VictoryRoadDeluxe.SuperVictoryRoad.NoTeam@,
  strength = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Strength@, now = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Now@,
  route_goals = @crc:VictoryRoadDeluxe.SuperVictoryRoad.RouteGoals@,
  missions_chip = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionsChip@,
  mission_progress = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionProgress@,
  mission_failed = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionFailed@, team = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Team@,
  difficulty = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Difficulty@, shop = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Shop@,
  close = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Close@}
-- the [config.super_victory_road.screen] keys the screen needs
local LAYOUT_KEYS = {"boss_box", "boss_centre", "boss_turn", "captain_pool_cap", "card_box", "card_pitch", "card_limit",
  "card_crest", "card_crest_size", "card_name", "card_level", "card_progress", "card_rewards", "card_best",
  "cards_tokens", "level_chip", "difficulty_chip", "difficulty_pitch", "hint_line", "hint_room", "run_tokens",
  "own_half", "rival_half", "own_box", "own_turn", "rival_box", "rival_turn", "model_centre", "own_kit_flags", "vs",
  "text_vs", "match_line", "info_line", "element_size", "element_gap", "own_plate", "rival_plate", "plate_crest",
  "plate_crest_size", "plate_name", "key_face", "key_face_pitch", "key_face_size", "key_players", "hidden_mark",
  "text_hidden", "band_box", "route_line", "missions_chip", "node_first", "node_last", "node_size", "boss_size",
  "crest_share", "unknown_scale", "node_number_rise", "node_label_drop", "link_height", "ring_margin",
  "won_mark_share", "sheet_box", "sheet_title", "sheet_first", "sheet_pitch", "sheet_text_room", "sheet_bar",
  "sheet_progress", "sheet_tokens", "sheet_mark", "text_large", "text_title", "text_small", "text_offset",
  "text_unit_px", "text_margin", "face_priority", "colour_link", "colour_link_dim", "colour_bar", "colour_bar_fill",
  "colour_bar_failed", "half_blue", "half_red", "plate_blue", "plate_red", "chip_on", "chip_off", "disc_won",
  "disc_current", "disc_hidden", "disc_boss", "ring", "band", "card", "card_focus", "sheet", "square", "lock",
  "cleared", "crown", "element_icon", "fade_time", "fade_settle_frames"}
local PAGE = {levels = "levels", run = "run"}
local ZONE = {missions = "missions", difficulty = "difficulty:"}   -- pointer boxes besides the numbered cards / matches
local WHITE = {1, 1, 1}
local WAIT = {close_frames = 120, release_frames = 120}

local Log, Kit, Ptr, SVR, Rival, Own
local layout = nil          -- [config.super_victory_road.screen]; nil when a key is missing (the screen closes)
local rows = {}             -- the level cards: the levels, then the coming levels: each {level = record} or {upcoming = record}
-- what the screen shows: the page, the focused card and the first one shown, the match on the poster, the difficulty
-- chosen for a new run (its index), the missions sheet, the player's own team (read on each run page shown)
local shown = {page = PAGE.levels, card = 1, top = 1, node = 1, difficulty = 1, sheet = false, own = nil}
local zones = {}            -- the pointer boxes of the page drawn last, by id (a card, a match, a chip): {x, y, hw, hh}
local state = {ready = false, closing = false, close_frames = 0, dirty = false}
local over_screen = nil     -- the coroutine over the screen: a question, a notice, a match's launch, the dock, the shop
local fade = {pending = false, frame = 0}
local Cards, Run = {}, {}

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

--@lib victoryroaddeluxe_mode_screen.lua#TextOf

-- the focused card's level (nil on a coming level)
local function ShownLevel()
  local row = rows[shown.card]
  return row ~= nil and row.level or nil
end

-- the card's short name: its title, else the chain's title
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

-- the match the run stands on (the next match), 1 with no run
local function CurrentNode(level)
  return math.max(1, SVR.run(level).next)
end

-- the difficulty the run plays (with no run: the chosen chip's)
local function RunDifficulty(level)
  local run = SVR.run(level)
  if run.next > 0 then
    return SVR.difficulty(run.difficulty)
  end
  return SVR.screen().difficulties[shown.difficulty]
end

-- a card's (chara_param) character, 0 when none
local function CharaOf(card)
  if (card or 0) == 0 then
    return 0
  end
  return math.floor(tonumber(VRFW.host.command(VRFW.commands.PARAM_TO_CHARA, card)) or 0)
end

-- ---- drawing pieces ------------------------------------------------------------------------------------------------

--@lib victoryroaddeluxe_mode_screen.lua#Quads

-- the art `reference` filling `box` (left, top, width, height)
local function ArtBox(layer, reference, box, colour)
  return Art(layer, reference, box[1] + box[3] / 2, box[2] + box[4] / 2, box[3], box[4], colour)
end

-- a flat colour (the plain square) filling (left, top, width, height)
local function Fill(x, y, w, h, colour)
  return Art(L.plate, layout.square, x + w / 2, y + h / 2, w, h, colour)
end

local function Crest(emblem, x, y, size)
  if (emblem or "") == "" then
    return nil
  end
  return Quad(L.icon, VRFW.atlases.EMBLEM_FOLDER .. emblem .. ".g4tx", emblem, x, y, size, size, WHITE)
end

--@lib victoryroaddeluxe_mode_screen.lua#Lines

-- the face of card `card` centred on (x, y), `size` px tall (VRFW.face_icon on the face layer)
local function Face(card, x, y, size)
  local chara = CharaOf(card)
  if chara == 0 or VRFW.face_icon == nil then
    return
  end
  local idx = Kit.slot(L.face)
  if idx == nil then
    return
  end
  Kit.show(L.face, idx)
  VRFW.face_icon.card(L.face, idx, chara, x, y, size)
  Kit.forget(L.face, idx, "pos")              -- face_icon placed it
  Kit.set(L.face, idx, "prio", VRFW.screen_kit.C.SET_PRIO, L.face, idx, layout.face_priority, true)
end

local function Zone(id, x, y, w, h)
  zones[id] = {x = x + w / 2, y = y + h / 2, hw = w / 2, hh = h / 2}
end

-- ---- the model cards -----------------------------------------------------------------------------------------------

local function Box(b)
  return {x = b[1], y = b[2], w = b[3], h = b[4]}
end

-- the boss captain of `level` standing beside the level cards
function Cards.want(level)
  return {card = SVR.captain(level), team = SVR.order(level).boss_team or 0, static = true, fit = true,
    box = Box(layout.boss_box), centre = layout.boss_centre, turn = layout.boss_turn}
end

-- the rival captain of match `k` of `level` on the poster's right (nil while the run has not reached him)
function Run.rival_want(level, k)
  local match = SVR.order(level).matches[k]
  if match == nil or not SVR.revealed(level, k) then
    return nil
  end
  local card = SVR.rival_captains(level)[k] or 0
  if card == 0 then
    return nil
  end
  return {card = card, team = match.team or 0, static = true, fit = true, box = Box(layout.rival_box),
    centre = layout.model_centre, turn = layout.rival_turn}
end

-- the player's own captain on the poster's left, in his active team's kit (his own kit when the game gives none)
function Run.own_want()
  local own = shown.own
  if own == nil or (own.captain or 0) == 0 then
    return nil
  end
  local want = {card = own.captain, hdl = own.captain_handle, static = true, fit = true, box = Box(layout.own_box),
    centre = layout.model_centre, turn = layout.own_turn}
  if own.uniform ~= nil then
    want.uniform, want.kit_flags = own.uniform, layout.own_kit_flags
  else
    want.team = 0
  end
  return want
end

-- The models of the shown page: the focused level's boss captain on the level cards (the other levels' kept loaded
-- nearest first, so moving the focus swaps the model at once); on a run both captains of the poster's match (the
-- other revealed matches' rivals kept loaded, nearest first).
local function ShowModels()
  local level = ShownLevel()
  if level == nil then
    Rival.hide()
    Own.hide()
    return
  end
  local preload = {}
  if shown.page == PAGE.levels then
    Own.hide()
    for step = 1, #rows do
      for _, i in ipairs({shown.card - step, shown.card + step}) do
        if rows[i] ~= nil and rows[i].level ~= nil then
          preload[#preload + 1] = Cards.want(rows[i].level)
        end
      end
    end
    Rival.set(Cards.want(level), preload)
    return
  end
  local count = #SVR.order(level).matches
  for step = 1, count do
    for _, k in ipairs({shown.node - step, shown.node + step}) do
      local want = Run.rival_want(level, k)
      if want ~= nil then
        preload[#preload + 1] = want
      end
    end
  end
  Rival.set(Run.rival_want(level, shown.node), preload)
  Own.set_want(Run.own_want())
end

-- ---- the level cards -----------------------------------------------------------------------------------------------

-- the box (left, top, width, height) of card `i`, or nil when it is scrolled out
function Cards.box(i)
  local k = i - shown.top
  if k < 0 or k >= layout.card_limit then
    return nil
  end
  local b = layout.card_box
  return b[1], b[2] + k * layout.card_pitch, b[3], b[4]
end

-- one level card: its plate (the focused one outlined), the boss crest (a coming level's lock), the name, the rival
-- level, the run's progress, the rewards paid, the best clear
function Cards.draw_card(i, row)
  local x, y, w, h = Cards.box(i)
  if x == nil then
    return
  end
  ArtBox(L.plate, i == shown.card and layout.card_focus or layout.card, {x, y, w, h})
  Zone(i, x, y, w, h)
  local room = w - layout.text_margin
  local c, size = layout.card_crest, layout.card_crest_size
  Line(RowTitle(row), x + layout.card_name[1], y + layout.card_name[2], layout.text_large, room - layout.card_name[1])
  if row.upcoming ~= nil then
    Art(L.mark, layout.lock, x + c[1], y + c[2], size * 0.6, size * 0.6)
    Line(TextOf(row.upcoming.title), x + layout.card_level[1], y + layout.card_level[2], layout.text_title)
    return
  end
  local level = row.level
  local order = SVR.order(level)
  local boss = order.matches[#order.matches]
  Crest(boss ~= nil and boss.emblem or "", x + c[1], y + c[2], size)
  Line(Kit.format(T.level, SVR.rival_level(level)), x + layout.card_level[1], y + layout.card_level[2], layout.text_title)
  Line(Kit.format(T.progress, SVR.progress(level)), x + layout.card_progress[1], y + layout.card_progress[2],
    layout.text_title)
  Line(Kit.format(T.rewards, SVR.rewards(level)), x + layout.card_rewards[1], y + layout.card_rewards[2],
    layout.text_small, room - layout.card_rewards[1])
  local best = SVR.best(level)
  Line(best ~= nil and Kit.format(T.best, TextOf(best.title)) or Kit.text(T.not_cleared), x + layout.card_best[1],
    y + layout.card_best[2], layout.text_small, room - layout.card_best[1])
end

function Cards.draw()
  for i, row in ipairs(rows) do
    Cards.draw_card(i, row)
  end
  local at = layout.cards_tokens
  Line(Kit.format(T.held, SVR.tokens_held()), at[1], at[2], layout.text_title)
end

-- ---- a level's run: the header chips -------------------------------------------------------------------------------

-- a chip (lit or dim) with `text` centred on it; its pointer box under `id` when given
local function Chip(box, lit, text, id)
  ArtBox(L.plate, lit and layout.chip_on or layout.chip_off, box)
  Line(text, box[1] + box[3] / 2, box[2] + box[4] / 2, layout.text_small, box[3] - layout.text_margin * 2, true)
  if id ~= nil then
    Zone(id, box[1], box[2], box[3], box[4])
  end
end

-- The level's chip, the difficulty chips (with a run only its own; without, every difficulty, the chosen one lit) and
-- the chosen difficulty's hint (what it changes), the tokens held.
function Run.draw_header(level)
  Chip(layout.level_chip, true, LevelName(level))
  local run = SVR.run(level)
  local b = layout.difficulty_chip
  if run.next > 0 then
    Chip(b, true, DifficultyTitle(run.difficulty))
  else
    for i, d in ipairs(SVR.screen().difficulties) do
      local x = b[1] + (i - 1) * layout.difficulty_pitch
      Chip({x, b[2], b[3], b[4]}, i == shown.difficulty, TextOf(d.title), ZONE.difficulty .. i)
    end
  end
  local d = RunDifficulty(level)
  if d ~= nil then
    Line(TextOf(d.hint), layout.hint_line[1], layout.hint_line[2], layout.text_small, layout.hint_room)
  end
  Line(Kit.format(T.held, SVR.tokens_held()), layout.run_tokens[1], layout.run_tokens[2], layout.text_small)
end

-- ---- a level's run: the VS poster ----------------------------------------------------------------------------------

-- the rival's line: his name and level once the run reached him, else «unknown rival»
function Run.rival_name(level, k, match)
  if not SVR.revealed(level, k) or (match.rival or "") == "" then
    return Kit.text(T.hidden)
  end
  return match.rival .. " · " .. Kit.format(T.level, match.level or 0)
end

-- a name plate (its art over `box`), the crest on it, the name beside it
local function NamePlate(box, art, crest, name)
  ArtBox(L.plate, art, box)
  local c = layout.plate_crest
  Crest(crest, box[1] + c[1], box[2] + c[2], layout.plate_crest_size)
  local n = layout.plate_name
  Line(name, box[1] + n[1], box[2] + n[2], layout.text_title, box[3] - n[1] - layout.text_margin)
end

-- the poster's middle: «VS», the match's number (the boss's mark), the rival's element and strength once revealed
function Run.draw_middle(level, k, match, count)
  Line(Kit.text(T.vs), layout.vs[1], layout.vs[2], layout.text_vs, nil, true)
  local head = Kit.format(T.number, k, count)
  if match.boss then
    head = head .. "  " .. Kit.text(T.boss)
  end
  Line(head, layout.match_line[1], layout.match_line[2], layout.text_large, nil, true)
  if not SVR.revealed(level, k) then
    return
  end
  local left = Line(Kit.format(T.strength, math.floor(match.strength or 0)), layout.info_line[1], layout.info_line[2],
    layout.text_title, nil, true)
  local card = SVR.dossier(level, layout.key_players)[k]
  if card ~= nil and card.element > 0 then
    local size = layout.element_size
    Art(L.icon, string.format(layout.element_icon, card.element), left - layout.element_gap, layout.info_line[2], size,
      size)
  end
end

-- the rival's key players' faces down the poster's right edge
function Run.draw_key_players(level, k)
  local card = SVR.dossier(level, layout.key_players)[k]
  if card == nil or not SVR.revealed(level, k) then
    return
  end
  local at = layout.key_face
  for i, key in ipairs(card.keys) do
    Face(key, at[1], at[2] + (i - 1) * layout.key_face_pitch, layout.key_face_size)
  end
end

function Run.draw_poster(level)
  local order = SVR.order(level)
  local k = shown.node
  local match = order.matches[k]
  ArtBox(L.poster, layout.half_blue, layout.own_half)
  ArtBox(L.poster, layout.half_red, layout.rival_half)
  if match == nil or shown.sheet then
    return
  end
  local own = shown.own
  NamePlate(layout.own_plate, layout.plate_blue, own ~= nil and own.crest or "",
    own ~= nil and own.name ~= "" and Kit.format(T.your_team, own.name) or Kit.text(T.no_team))
  local revealed = SVR.revealed(level, k)
  NamePlate(layout.rival_plate, layout.plate_red, revealed and match.emblem or "", Run.rival_name(level, k, match))
  Run.draw_middle(level, k, match, #order.matches)
  if not revealed then
    local at = layout.hidden_mark
    if match.boss then
      Art(L.mark, layout.crown, at[1], at[2], layout.boss_size * 2, layout.boss_size * 2)
    else
      Line(Kit.text(T.unknown), at[1], at[2], layout.text_hidden, nil, true)
    end
    return
  end
  Run.draw_key_players(level, k)
end

-- ---- a level's run: the timeline -----------------------------------------------------------------------------------

-- the centre and the size of match `k` of `count` on the timeline
function Run.place(k, count, boss)
  local t = count > 1 and (k - 1) / (count - 1) or 0
  local x = layout.node_first[1] + (layout.node_last[1] - layout.node_first[1]) * t
  local y = layout.node_first[2] + (layout.node_last[2] - layout.node_first[2]) * t
  return x, y, boss and layout.boss_size or layout.node_size
end

function Run.disc(st, boss)
  if boss then
    return layout.disc_boss
  elseif st == SVR.NODE.cleared then
    return layout.disc_won
  elseif st == SVR.NODE.current then
    return layout.disc_current
  end
  return layout.disc_hidden
end

-- what a match shows inside its disc: its crest once the run reached it; before, the boss's crown or a «?»
function Run.face(level, k, match, x, y, size)
  if SVR.revealed(level, k) then
    Crest(match.emblem, x, y, size * layout.crest_share)
  elseif match.boss then
    Art(L.mark, layout.crown, x, y, size * layout.crest_share, size * layout.crest_share)
  else
    Line(Kit.text(T.unknown), x, y, layout.unknown_scale * layout.text_title, nil, true)
  end
end

-- the label under match `k`: its won score, «NOW» on the current one, the boss's mark
function Run.label(level, k, match, st)
  if st == SVR.NODE.cleared then
    local goals_for, goals_against = SVR.score(level, k)
    return goals_for ~= nil and string.format("%d-%d", goals_for, goals_against) or ""
  elseif st == SVR.NODE.current then
    return Kit.text(T.now)
  end
  return match.boss and Kit.text(T.boss) or ""
end

function Run.draw_node(level, k, match, count)
  local x, y, size = Run.place(k, count, match.boss)
  local st = SVR.node(level, k)
  if k == shown.node then
    local s = size + layout.ring_margin * 2
    Art(L.glow, layout.ring, x, y, s, s)
  end
  Art(L.node, Run.disc(st, match.boss), x, y, size, size)
  Zone(k, x - size / 2, y - size / 2, size, size)
  Run.face(level, k, match, x, y, size)
  if st == SVR.NODE.cleared then
    local s = size * layout.won_mark_share
    Art(L.mark, layout.cleared, x + size * 0.36, y - size * 0.36, s, s)
  end
  Line(tostring(k), x, y - size * layout.node_number_rise, layout.text_small, nil, true)
  Line(Run.label(level, k, match, st), x, y + size * layout.node_label_drop, layout.text_small, nil, true)
end

-- the missions done of `level` and their tokens: done, of all, tokens paid, of all
local function MissionCount(level)
  local done = 0
  for _, mission in ipairs(level.missions) do
    if SVR.paid(level, mission) then
      done = done + 1
    end
  end
  local paid, total = SVR.rewards(level)
  return done, #level.missions, paid, total
end

function Run.draw_timeline(level)
  local order, run = SVR.order(level), SVR.run(level)
  local count = #order.matches
  ArtBox(L.plate, layout.band, layout.band_box)
  Line(Kit.format(T.route_goals, run.scored, run.conceded), layout.route_line[1], layout.route_line[2], layout.text_small)
  Chip(layout.missions_chip, true, Kit.format(T.missions_chip, MissionCount(level)), ZONE.missions)
  for k = 1, count - 1 do
    local x1, y1 = Run.place(k, count)
    local x2 = Run.place(k + 1, count)
    local lit = SVR.node(level, k) == SVR.NODE.cleared
    Fill(x1, y1 - layout.link_height / 2, x2 - x1, layout.link_height, lit and layout.colour_link or layout.colour_link_dim)
  end
  for k, match in ipairs(order.matches) do
    Run.draw_node(level, k, match, count)
  end
end

-- ---- a level's run: the missions sheet -----------------------------------------------------------------------------

-- one mission's row from (x, y): its text, its progress bar and count (a mission out of reach says so), its tokens or
-- the done mark
function Run.draw_mission(level, mission, x, y)
  Line(Kit.format(VRFW.ids.crc32(mission.text), mission.value), x, y, layout.text_small, layout.sheet_text_room)
  local p = SVR.mission_progress(level, mission)
  local bar = layout.sheet_bar
  if not p.done and p.target > 0 and mission.kind ~= SVR.MISSION.boss then
    Fill(bar[1], y - bar[3] / 2, bar[2], bar[3], layout.colour_bar)
    local share = math.max(0, math.min(1, p.now / p.target))
    if share > 0 then
      Fill(bar[1], y - bar[3] / 2, bar[2] * share, bar[3], p.failed and layout.colour_bar_failed or layout.colour_bar_fill)
    end
    Line(Kit.format(T.mission_progress, p.now, p.target), layout.sheet_progress[1], y + layout.sheet_progress[2],
      layout.text_small)
  end
  if p.failed and not p.done then
    Line(Kit.text(T.mission_failed), layout.sheet_progress[1], y + layout.sheet_progress[2], layout.text_small)
  end
  if p.done then
    Line(Kit.text(T.done), layout.sheet_tokens[1], y + layout.sheet_tokens[2], layout.text_small)
    local m = layout.sheet_mark
    Art(L.mark, layout.cleared, m[1], y, m[2], m[2])
  else
    Line(Kit.format(T.tokens, mission.tokens), layout.sheet_tokens[1], y + layout.sheet_tokens[2], layout.text_small)
  end
end

function Run.draw_sheet(level)
  local box = layout.sheet_box
  ArtBox(L.plate, layout.sheet, box)
  Line(Kit.text(T.missions), layout.sheet_title[1], layout.sheet_title[2], layout.text_title)
  for i, mission in ipairs(level.missions) do
    local y = layout.sheet_first[2] + (i - 1) * layout.sheet_pitch
    if y > box[2] + box[4] then
      break
    end
    Run.draw_mission(level, mission, layout.sheet_first[1], y)
  end
end

function Run.draw(level)
  Run.draw_header(level)
  Run.draw_poster(level)
  if shown.sheet then
    Run.draw_sheet(level)
  end
  Run.draw_timeline(level)
end

-- ---- the whole screen ----------------------------------------------------------------------------------------------

local function DrawGuideLine()
  local text = ""
  local level = ShownLevel()
  if shown.page == PAGE.run and level ~= nil then
    local match = SVR.order(level).matches[shown.node]
    text = match ~= nil and Run.rival_name(level, shown.node, match) or LevelName(level)
  elseif level ~= nil then
    text = LevelName(level)
  elseif rows[shown.card] ~= nil then
    text = TextOf(rows[shown.card].upcoming.title)
  end
  funcLuaMenuCommand(CMD.text, L.guide_line, L.guide_text, text, 0)
end

local function SetButtonGuide()
  local entries = {}
  local level = ShownLevel()
  local glyph = VRFW.menu_keys
  if shown.page == PAGE.levels then
    if level ~= nil then
      entries[#entries + 1] = {text = T.choose, icon = glyph.GLYPH_ENTER, command = KEY.enter}
    end
  elseif level ~= nil and shown.sheet then
    entries[#entries + 1] = {text = T.close, icon = glyph.GLYPH_FUNC3, command = KEY.missions}
  elseif level ~= nil then
    local running = SVR.run(level).next > 0
    entries[#entries + 1] = {text = T.play, icon = glyph.GLYPH_ENTER, command = KEY.enter}
    entries[#entries + 1] = {text = T.missions, icon = glyph.GLYPH_FUNC3, command = KEY.missions}
    entries[#entries + 1] = {text = T.team, icon = glyph.GLYPH_FUNC4, command = KEY.team}
    if not running then
      entries[#entries + 1] = {text = T.difficulty, icon = glyph.GLYPH_FUNCL1, command = KEY.previous}
    else
      entries[#entries + 1] = {text = T.abandon, icon = glyph.GLYPH_FUNC2, command = KEY.abandon}
    end
  end
  entries[#entries + 1] = {text = T.shop, icon = glyph.GLYPH_FUNCR2, command = KEY.shop}
  VRFW.footer_prompts.set(SCREEN, MENU, entries, {guide = L.button_guide})
end

-- the face icons the last drawing used and this one did not are forgotten with their quads
local function FaceHidden(layer, idx)
  if layer == L.face and VRFW.face_icon ~= nil then
    VRFW.face_icon.forget(L.face, idx)
  end
end

local function DrawAll()
  Kit.begin()
  zones = {}
  funcLuaMenuCommand(CMD.visible, L.cursor, 0, false)
  local level = ShownLevel()
  if shown.page == PAGE.run and level ~= nil then
    Run.draw(level)
  else
    Cards.draw()
  end
  Kit.finish(FaceHidden)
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

-- Leaves the mode (Step): the models are freed and the screen fades out, then the game resets back into the «Game
-- modes» scene.
local function Leave()
  fade.pending = false
  Rival.hide()
  Own.hide()
  if VRFW.face_icon ~= nil then
    VRFW.face_icon.forget(L.face)
  end
  VRFW.reset.fade(true, layout ~= nil and layout.fade_time or 0.3)
  state.closing, state.close_frames = true, 0
  Log("leave, page", shown.page, "card", shown.card)
end

local function EndMode()
  if not VRFW.mode.leave(SVR.MODE) then
    Log.warn("the mode", SVR.MODE, "was not entered: back to the host's scene")
    VRFW.mode.return_to_host()
  end
end

-- the screen takes keys again (a question answered no, a launch that did not go ahead, the shop closed)
local function Resume(why)
  Log("the screen takes keys again:", tostring(why))
  local level = ShownLevel()
  if level ~= nil then
    shown.node = CurrentNode(level)
  end
  state.ready = true
  ShowModels()
  Redraw()
end

-- the coroutine `fn` runs over the screen from the next Step (the screen takes no key meanwhile)
local function RunOverScreen(fn)
  state.ready = false
  over_screen = coroutine.create(fn)
end

-- inside the screen's coroutine: waits until both model cards freed their models (at most WAIT.release_frames)
local function WaitReleased()
  local frames = 0
  while not (Rival.released() and Own.released()) and frames < WAIT.release_frames do
    frames = frames + 1
    coroutine.yield()
  end
end

-- Shows page `page` (the focused card's run, or the level cards); the pointer's hover is forgotten, so the press that
-- turned the page acts on nothing of the new one. A run page reads the player's own team again.
local function ShowPage(page)
  shown.page, shown.sheet = page, false
  local level = ShownLevel()
  if page == PAGE.run and level ~= nil then
    shown.node = CurrentNode(level)
    shown.own = SVR.own()
  end
  Ptr.forget()
  ShowModels()
  Redraw()
  Log("page", page, "card", shown.card)
end

-- Focuses level card `i` (kept on screen by scrolling the cards); the boss captain follows.
local function FocusCard(i)
  if i < 1 or i > #rows or i == shown.card then
    return
  end
  shown.card = i
  if i < shown.top then
    shown.top = i
  elseif i >= shown.top + layout.card_limit then
    shown.top = i - layout.card_limit + 1
  end
  Sound(SE.move)
  ShowModels()
  Redraw()
end

-- Shows match `k` of the shown level on the poster; the rival captain follows.
local function FocusNode(k)
  local level = ShownLevel()
  local count = level ~= nil and #SVR.order(level).matches or 0
  if count == 0 or k < 1 or k > count or k == shown.node then
    return
  end
  shown.node = k
  Sound(SE.move)
  ShowModels()
  DrawAll()
end

-- Chooses difficulty chip `i` for a new run (none while a run goes on).
local function ChooseDifficulty(i)
  local level = ShownLevel()
  local count = #SVR.screen().difficulties
  if shown.page ~= PAGE.run or shown.sheet or level == nil or SVR.run(level).next > 0 or count == 0 then
    Sound(SE.buzzer)
    return
  end
  i = (i - 1) % count + 1
  if i == shown.difficulty then
    return
  end
  shown.difficulty = i
  Sound(SE.move)
  DrawAll()
end

-- Plays the run's next match of `level` (with no run: starts one at the chosen difficulty). Runs over the screen.
local function PlayNext(level)
  if SVR.run(level).next == 0 then
    local d = SVR.screen().difficulties[shown.difficulty]
    if d == nil then
      Resume("no difficulty")
      return
    end
    SVR.start_run(level, d.id)
  end
  local result, why = SVR.play(level, function(reason) Resume(reason) end)
  if result ~= "match" then
    Resume(why)
  end
end

-- Accept: the level cards open the focused level's run (a coming level buzzes); a run plays its next match.
local function Accept()
  local level = ShownLevel()
  if level == nil or #SVR.order(level).matches == 0 or shown.sheet then
    Sound(SE.buzzer)
    return
  end
  Sound(SE.decide)
  if shown.page == PAGE.levels then
    ShowPage(PAGE.run)
    return
  end
  RunOverScreen(function() PlayNext(level) end)
end

local function Abandon()
  local level = ShownLevel()
  if shown.page ~= PAGE.run or shown.sheet or level == nil or SVR.run(level).next == 0 then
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

-- Y / V: the missions sheet opens over the poster, or closes.
local function ToggleSheet()
  if shown.page ~= PAGE.run or ShownLevel() == nil then
    Sound(SE.buzzer)
    return
  end
  shown.sheet = not shown.sheet
  Sound(shown.sheet and SE.decide or SE.back)
  Redraw()
end

-- X: the game's team roster opens (a straight reset; its Back comes back to this screen, docs/framework/modes-hub.md
-- §54). Runs over the screen; a refused reset gives the screen its keys back.
local function OpenDock()
  if shown.page ~= PAGE.run or shown.sheet then
    Sound(SE.buzzer)
    return
  end
  Sound(SE.decide)
  RunOverScreen(function()
    Rival.hide()
    Own.hide()
    VRFW.reset.fade(true, layout.fade_time)
    WaitReleased()
    local how = "refused"
    SVR.mark_back(ShownLevel())
    if VRFW.direct_row.ask_root(DOCK.crc, 1, MENU) then
      how = VRFW.reset.straight({menu = DOCK.menu, bgm_stop = true, need_carry = true,
        log = function(text) Log("team dock:", text) end})
    end
    Log("team dock: straight reset", how)
    if how ~= "refused" then
      while true do
        coroutine.yield()
      end
    end
    VRFW.direct_row.cancel()
    SVR.take_back()
    VRFW.reset.fade(false, layout.fade_time)
    Sound(SE.buzzer)
    Resume("team dock refused")
  end)
end

-- R2: the Challenge Shop opens over the screen (the models freed meanwhile) and the screen takes its keys back once
-- it closes (the tokens held drawn again).
local function OpenShop()
  if shown.sheet then
    Sound(SE.buzzer)
    return
  end
  Sound(SE.decide)
  RunOverScreen(function()
    Rival.set_hold(true)
    Own.set_hold(true)
    WaitReleased()
    local ok, why = VRFW.shop_redirect.open_over(SVR.screen().shop, MENU)
    Log("challenge shop:", tostring(ok), tostring(why))
    Rival.set_hold(false)
    Own.set_hold(false)
    if not ok then
      Sound(SE.buzzer)
    end
    Resume("shop closed")
  end)
end

-- A direction key: the level cards go up / down (left / right too), a run's poster shows the match left / right.
local function Move(id)
  Ptr.key_step()
  local back = id == FN.up or id == FN.left
  if shown.page == PAGE.levels then
    FocusCard(shown.card + (back and -1 or 1))
  elseif not shown.sheet and (id == FN.left or id == FN.right) then
    FocusNode(shown.node + (back and -1 or 1))
  end
end

-- Accept from the keys or the pad; an accept the pointer made over a card, a match or a chip is the pointer's
-- (PollPointer acts on it once).
local function KeyAccept()
  if not (Ptr.owns() and Ptr.at() ~= nil) then
    Accept()
  end
end

local KEY_MOVES = {[FN.accept] = KeyAccept, [FN.abandon] = Abandon, [FN.missions] = ToggleSheet, [FN.team] = OpenDock,
  [FN.shop] = OpenShop, [FN.previous] = function() ChooseDifficulty(shown.difficulty - 1) end,
  [FN.next] = function() ChooseDifficulty(shown.difficulty + 1) end,
  [FN.up] = function() Move(FN.up) end, [FN.down] = function() Move(FN.down) end,
  [FN.left] = function() Move(FN.left) end, [FN.right] = function() Move(FN.right) end}

--@lib victoryroaddeluxe_mode_screen.lua#Busy

-- a pointer click on a chip: the missions chip opens the sheet, a difficulty chip chooses it
local function ClickChip(id)
  if id == ZONE.missions then
    ToggleSheet()
    return
  end
  local i = tonumber(tostring(id):match("^" .. ZONE.difficulty .. "(%d+)$"))
  if i ~= nil then
    ChooseDifficulty(i)
  end
end

-- The pointer over the page drawn last: hovering a card or a match focuses it; a click on a card opens its run, a
-- click on the run's current match plays it (any other match only shows it), a click on a chip acts; the wheel moves
-- the focus.
local function PollPointer()
  local ev = Kit.poll_pointer(zones)
  local levels = shown.page == PAGE.levels
  if type(ev.hover) == "number" then
    if levels then FocusCard(ev.hover) elseif not shown.sheet then FocusNode(ev.hover) end
  end
  if ev.click ~= nil then
    Log("pointer click", shown.page, ev.click)
    if type(ev.click) ~= "number" then
      ClickChip(ev.click)
    elseif levels then
      FocusCard(ev.click)
      Accept()
    elseif not shown.sheet and ev.click == CurrentNode(ShownLevel()) then
      FocusNode(ev.click)
      Accept()
    elseif not shown.sheet then
      FocusNode(ev.click)
    end
  end
  if type(ev.wheel) == "number" then
    if levels then FocusCard(shown.card + ev.wheel) elseif not shown.sheet then FocusNode(shown.node - ev.wheel) end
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

--@lib victoryroaddeluxe_mode_screen.lua#Header

-- The model cards: the rival pool on the first captain_pool_cap captain layers (at least one), the player's own card
-- on his layer. No backdrop swap: this screen draws its background in the background pass all the time.
local function OpenModelCards()
  local size = layout ~= nil and math.floor(tonumber(layout.captain_pool_cap) or 1) or 1
  size = math.max(1, math.min(size, #CAPTAIN_LAYERS))
  local layers = {}
  for i = 1, size do
    layers[i] = CAPTAIN_LAYERS[i]
  end
  Rival = VRFW.model_card.pool({layers = layers, log = Log})
  Own = VRFW.model_card.new({layer = OWN_LAYER, log = Log})
  Log("rival pool", size, "layer(s), own card")
end

-- the background in the background pass (the backdrop) instead of the normal pass: the poster and the models over it
local function SetupBackground(layer)
  if layer == L.background then
    funcLuaMenuCommand(CMD.visible, L.background, 0, false)
  elseif layer == L.backdrop then
    funcLuaMenuCommand(CMD.visible, L.backdrop, 0, true)
  end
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
  OpenModelCards()
  if layout == nil or #read.levels == 0 then
    Log.warn("no layout or no level: the mode ends")
    Leave()
    return
  end
  shown.page, shown.card, shown.top, shown.sheet, shown.difficulty = PAGE.levels, 1, 1, false, 1
  local outcome = SVR.outcome
  local back = SVR.take_back()
  for i, row in ipairs(rows) do
    local id = row.level ~= nil and row.level.id or nil
    if id ~= nil and ((outcome ~= nil and id == outcome.level) or id == back) then
      shown.page, shown.card = PAGE.run, i
    end
  end
  shown.top = math.max(1, shown.card - layout.card_limit + 1)
  shown.node = CurrentNode(rows[shown.card].level)
  if shown.page == PAGE.run then
    shown.own = SVR.own()
  end
  if outcome ~= nil then
    SVR.outcome = nil
    over_screen = coroutine.create(function() ShowOutcome(outcome) end)
  end
  Log("open", #read.levels, "level(s),", #rows, "card(s), page", shown.page, "card", shown.card, "match", shown.node)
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
  SetupBackground(a1)
  if a1 == L.row or a1 == L.text then
    funcLuaMenuCommand(VRFW.commands.SET_ON_CHANGE_FOCUS_MOUSE, a1, a2 or 0, false)
  end
  if a1 == L.row and a2 == 0 and layout ~= nil and not state.closing then
    Kit.open_list_anchor(a1, L.cursor)
    Ptr.reset()                  -- the press that opened the screen is no click on a card
    ShowModels()
    Redraw()
    fade.pending, fade.frame = true, 0
    state.ready = over_screen == nil
  elseif a1 == L.header then
    funcLuaMenuCommand(CMD.text, L.header, L.header_text, Kit.text(T.title), 0)
  elseif a1 == L.guide_line and layout ~= nil then
    DrawGuideLine()
  end
end

--@lib victoryroaddeluxe_mode_screen.lua#Keys

-- Back: the missions sheet closes, a run goes back to the level cards, the level cards leave the mode.
function OnBack()
  if Busy() then
    return 1
  end
  Sound(SE.back)
  if shown.sheet then
    shown.sheet = false
    Redraw()
  elseif shown.page == PAGE.run then
    ShowPage(PAGE.levels)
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

-- frame-calls: own screen: the model cards step (engine calls only while a model builds or is freed), the fade-in
-- once, the screen's coroutine while one runs, the pointer (read only in frames with input news) and a redraw only
-- when dirty (the textures a drawing waits for redraw it through the kit, DrawWhenOpen)
function Step()
  Rival.step()
  Own.step()
  if state.closing then
    state.close_frames = state.close_frames + 1
    local done = VRFW.reset.fade_done() and Rival.released() and Own.released()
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
