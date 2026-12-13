-- victoryroaddeluxe_super_victory_road_menu (plain Lua 5.2 source): the Super Victory Road screen (owner-approved sketch
-- of 2026-12-11; docs/mods/victoryroaddeluxe-game-modes.md), the root of the mode's own scene: the «Game modes» card
-- resets straight into it (start = root_menu), and so do the way back of a run's match and the team dock's Back
-- (helpers: VictoryRoadDeluxe.SuperVictoryRoad, Modes/SuperVictoryRoad/Patches/all/100_super_victory_road.lua). The
-- game's menu background drawn in the background pass (the backdrop), so the boss side and his 3D model stand on it.
-- Four pages, one part file each (graft.toml [files.ops.include]):
-- * Levels (parts/levels.lua): the focused level's boss captain, the level rows, the level's missions. Accept on a
--   level with a run enters it; without one the two difficulty medals are picked (Left / Right, Accept; Back cancels).
-- * Route (parts/route.lua): the run's matches as hexagons, the camera on the current one (Left / Right look back),
--   the 12-dot strip; the rival panel and «¡A JUGAR!» (Accept: «Preparar equipo»). X changes the difficulty (asked: the
--   run goes back to match 1), Y the team dock, Select gives the run up.
-- * Team (parts/team.lua): «Preparar equipo», always shown before a match: the active team as the team dock draws it,
--   the players the level refuses greyed, the bank cards that may play; Accept picks a pitch player then a bank card
--   (a real swap of the active team), X all cards / only those that may play, Y fills every refused place
--   automatically, L1 / R1 the bank's pages; its «¡A JUGAR!» plays only a valid team.
-- * Result (parts/result.lua): a cleared run's numbers and missions, the Challenge Shop beside (Accept opens it).
-- R2 opens the Challenge Shop from every page but the team's.
-- Layers: Modes/SuperVictoryRoad/Menus/super_victory_road.toml; layout and art: [config.super_victory_road.screen];
-- plates: Modes/SuperVictoryRoad/Images/super_victory_road_plates.
-- Event-driven: the screen is drawn on a key, a pointer event, a layer's opening or a texture still loading; Step runs
-- the screen's coroutine, the fade, the model cards (engine calls only while a model builds or is freed) and the
-- pointer (read only in frames with input news, VRFW.input_news).
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")
INCLUDE("LUA_SOCCER_COMMON")
INCLUDE("LUA_SOCCER_FORMATION_MENU_INC")   -- the team dock's lineup drawing (VRFW.lineup)

local SCREEN = "victoryroaddeluxe_super_victory_road_menu"
local MENU = @crc:victoryroaddeluxe_super_victory_road_menu@
local L = {
  row = @crc:save01_02_list_item@,                 -- the input anchor (one instance, off screen)
  header = @crc:mainmenu90_01_header@, header_text = @crc:_text_sub_title02@,
  guide_line = @crc:mainmenu90_05_content_guide_line01@, guide_text = @crc:_text_guide01@,
  cursor = @crc:cmn05_01_cursor@, button_guide = @crc:mainmenu01_06_base_button_guide@,
  background = @crc:mainmenu90_00_background@, backdrop = @crc:victoryroaddeluxe_super_victory_road_backdrop@,
  back = @crc:victoryroaddeluxe_super_victory_road_back@,
  plate = @crc:victoryroaddeluxe_super_victory_road_plate@, glow = @crc:victoryroaddeluxe_super_victory_road_glow@,
  node = @crc:victoryroaddeluxe_super_victory_road_node@, icon = @crc:victoryroaddeluxe_super_victory_road_icon@,
  mark = @crc:victoryroaddeluxe_super_victory_road_mark@, item = @crc:victoryroaddeluxe_super_victory_road_item@,
  text = @crc:victoryroaddeluxe_super_victory_road_text@,
}
-- the rival pool's model card layers (the boss captain on the levels page); the pool takes the first captain_pool_cap
local CAPTAIN_LAYERS = {@crc:victoryroaddeluxe_super_victory_road_captain_01@,
  @crc:victoryroaddeluxe_super_victory_road_captain_02@, @crc:victoryroaddeluxe_super_victory_road_captain_03@,
  @crc:victoryroaddeluxe_super_victory_road_captain_04@}
local L_KEY_GUIDES = {[@crc:mainmenu01_07_button_guide@] = true, [@crc:mainmenu01_10_return_arrow_button_guide@] = true}
-- The instance counts of Menus/super_victory_road.toml, the pools every draw fills from the first instance on (the
-- lineup's cards are VRFW.lineup's and VRFW.player_card's, not the kit's).
local INSTANCES = {[L.back] = 1, [L.plate] = 72, [L.glow] = 4, [L.node] = 32, [L.icon] = 32, [L.mark] = 32,
  [L.item] = 6, [L.text] = 140}
--@lib victoryroaddeluxe_mode_screen.lua#ScreenRows
-- the game's team roster («Plantilla de equipo»), opened by a straight reset whose Back comes back here
local DOCK = {menu = "soccer_team_dock_menu", crc = @crc:soccer_team_dock_menu@}
local CMD = {visible = @crc:CMND_SET_LAYER_VISIBLE@, text = @crc:CMND_SET_MENU_TEXT_STRING@,
  text_visible = @crc:CMND_SET_MENU_TEXT_VISIBLE@, mesh_visible = @crc:CMND_SET_MESH_VISIBLE@,
  attach_trace = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@}
-- the OnFunction ids of the anchor's keys (Menus/super_victory_road.toml), by the key's name
local FN = {[@crc:victoryroaddeluxe_super_victory_road_accept@] = "accept",
  [@crc:victoryroaddeluxe_super_victory_road_up@] = "up", [@crc:victoryroaddeluxe_super_victory_road_down@] = "down",
  [@crc:victoryroaddeluxe_super_victory_road_left@] = "left", [@crc:victoryroaddeluxe_super_victory_road_right@] = "right",
  [@crc:victoryroaddeluxe_super_victory_road_select@] = "select", [@crc:victoryroaddeluxe_super_victory_road_y@] = "y",
  [@crc:victoryroaddeluxe_super_victory_road_x@] = "x", [@crc:victoryroaddeluxe_super_victory_road_l1@] = "l1",
  [@crc:victoryroaddeluxe_super_victory_road_r1@] = "r1", [@crc:victoryroaddeluxe_super_victory_road_r2@] = "r2"}
-- the keys' commands and footer glyphs, by the key's name
local KEY = {accept = {@crc:CMD_ENTER@, "GLYPH_ENTER"}, select = {@crc:CMD_FUNC2@, "GLYPH_FUNC2"},
  y = {@crc:CMD_FUNC3@, "GLYPH_FUNC3"}, x = {@crc:CMD_FUNC4@, "GLYPH_FUNC4"}, l1 = {@crc:CMD_FUNCL1@, "GLYPH_FUNCL1"},
  r2 = {@crc:CMD_FUNCR2@, "GLYPH_FUNCR2"}}
-- the screen's texts (Modes/SuperVictoryRoad/Texts/super_victory_road.toml)
local T = {title = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Title@,
  shop = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Shop@, lost = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Lost@,
  count = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Progress@, unknown = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Unknown@,
  -- the levels page
  boss_tag = @crc:VictoryRoadDeluxe.SuperVictoryRoad.BossTag@, boss_line = @crc:VictoryRoadDeluxe.SuperVictoryRoad.BossLine@,
  level_label = @crc:VictoryRoadDeluxe.SuperVictoryRoad.LevelLabel@,
  locked = @crc:VictoryRoadDeluxe.SuperVictoryRoad.LockedLevel@,
  missions_header = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionsHeader@,
  done = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionDone@,
  enter = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Enter@, start = @crc:VictoryRoadDeluxe.SuperVictoryRoad.StartRun@,
  pick = @crc:VictoryRoadDeluxe.SuperVictoryRoad.LevelsGuide@,
  -- the route page
  route_title = @crc:VictoryRoadDeluxe.SuperVictoryRoad.RouteTitle@,
  match_of = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MatchOf@,
  name_score = @crc:VictoryRoadDeluxe.SuperVictoryRoad.NameScore@,
  next_rival = @crc:VictoryRoadDeluxe.SuperVictoryRoad.NextRival@,
  boss_next = @crc:VictoryRoadDeluxe.SuperVictoryRoad.BossNext@,
  strongest = @crc:VictoryRoadDeluxe.SuperVictoryRoad.StrongestVersion@,
  strength = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Strength@, element = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Element@,
  formation = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Formation@,
  difficulty = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Difficulty@,
  so_far = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionsSoFar@,
  progress = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionSoFar@,
  failed = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionFailed@,
  play = @crc:VictoryRoadDeluxe.SuperVictoryRoad.PlayButton@, prepare = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Prepare@,
  team = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Team@,
  change = @crc:VictoryRoadDeluxe.SuperVictoryRoad.ChangeDifficulty@,
  change_ask = @crc:VictoryRoadDeluxe.SuperVictoryRoad.ChangeAsk@,
  lose_rule = @crc:VictoryRoadDeluxe.SuperVictoryRoad.LoseRule@,
  look_back = @crc:VictoryRoadDeluxe.SuperVictoryRoad.LookBack@,
  abandon = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Abandon@, abandon_ask = @crc:VictoryRoadDeluxe.SuperVictoryRoad.AbandonAsk@,
  -- «Preparar equipo»
  team_title = @crc:VictoryRoadDeluxe.SuperVictoryRoad.TeamTitle@,
  team_line = @crc:VictoryRoadDeluxe.SuperVictoryRoad.TeamLine@,
  allowed = @crc:VictoryRoadDeluxe.SuperVictoryRoad.AllowedHeader@,
  offender_one = @crc:VictoryRoadDeluxe.SuperVictoryRoad.OffenderOne@,
  offender_many = @crc:VictoryRoadDeluxe.SuperVictoryRoad.OffenderMany@,
  bench_valid = @crc:VictoryRoadDeluxe.SuperVictoryRoad.BenchValid@,
  bench_all = @crc:VictoryRoadDeluxe.SuperVictoryRoad.BenchAll@,
  bench_empty = @crc:VictoryRoadDeluxe.SuperVictoryRoad.BenchEmpty@,
  change_one = @crc:VictoryRoadDeluxe.SuperVictoryRoad.ChangeOne@,
  change_many = @crc:VictoryRoadDeluxe.SuperVictoryRoad.ChangeMany@,
  swap = @crc:VictoryRoadDeluxe.SuperVictoryRoad.SwapPlayer@,
  show_valid = @crc:VictoryRoadDeluxe.SuperVictoryRoad.ShowValid@,
  show_all = @crc:VictoryRoadDeluxe.SuperVictoryRoad.ShowAll@,
  auto_fill = @crc:VictoryRoadDeluxe.SuperVictoryRoad.AutoFill@,
  pages = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Pages@,
  pick_player = @crc:VictoryRoadDeluxe.SuperVictoryRoad.PickPlayer@,
  pick_card = @crc:VictoryRoadDeluxe.SuperVictoryRoad.PickCard@,
  swap_refused = @crc:VictoryRoadDeluxe.SuperVictoryRoad.SwapRefused@,
  -- the result page
  result_line = @crc:VictoryRoadDeluxe.SuperVictoryRoad.ResultHeader@,
  cleared = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Cleared@, won_line = @crc:VictoryRoadDeluxe.SuperVictoryRoad.WonLine@,
  stat_goals = @crc:VictoryRoadDeluxe.SuperVictoryRoad.StatGoals@,
  stat_conceded = @crc:VictoryRoadDeluxe.SuperVictoryRoad.StatConceded@,
  stat_boss = @crc:VictoryRoadDeluxe.SuperVictoryRoad.StatBoss@, score = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Score@,
  plus = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionPlus@, had = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionHad@,
  pending = @crc:VictoryRoadDeluxe.SuperVictoryRoad.MissionPending@,
  spend = @crc:VictoryRoadDeluxe.SuperVictoryRoad.SpendHeader@,
  tokens_move = @crc:VictoryRoadDeluxe.SuperVictoryRoad.TokensMove@,
  free_slot = @crc:VictoryRoadDeluxe.SuperVictoryRoad.FreeSlot@, buy = @crc:VictoryRoadDeluxe.SuperVictoryRoad.Buy@,
  back_levels = @crc:VictoryRoadDeluxe.SuperVictoryRoad.BackToLevels@}
local PAGE = {levels = "levels", route = "route", team = "team", result = "result"}
local WHITE = {1, 1, 1}
local WAIT = {close_frames = 120, release_frames = 120}

local Log, Kit, Ptr, SVR, Rival
local layout = nil          -- [config.super_victory_road.screen]; nil when a key is missing (the screen closes)
local rows = {}             -- the level rows: the levels, then the coming levels: each {level = record} or {upcoming = record}
-- what the screen shows: the page, the focused row and the first one shown, the difficulty medal picked (0 = no pick
-- open), the match the route's camera looks at, the result shown (SVR.outcome of a cleared run)
local shown = {page = PAGE.levels, card = 1, top = 1, pick = 0, view = 1, result = nil}
local zones = {}            -- the pointer boxes of the page drawn last, by id: {x, y, hw, hh}
local state = {ready = false, closing = false, close_frames = 0, dirty = false}
local over_screen = nil     -- the coroutine over the screen: a question, a notice, a match's launch, the dock, the shop
local fade = {pending = false, frame = 0}
local Pages = {}            -- the four pages' parts, by PAGE value
local Draw = {}             -- the drawing pieces the parts share
local Act = {}              -- the actions the parts share (pages, the dock, the shop, a match)

-- ---- reading -------------------------------------------------------------------------------------------------------

--@lib victoryroaddeluxe_mode_screen.lua#TextOf

-- the focused row's level (nil on a coming level)
local function ShownLevel()
  local row = rows[shown.card]
  return row ~= nil and row.level or nil
end

-- a level's short name: its title, else the chain's title
local function LevelTitle(level)
  local title = TextOf(level.title)
  if title ~= "" then
    return title
  end
  local order = SVR.order(level)
  return order.board ~= nil and order.board.title or level.id
end

-- the level's number on the screen (its row, 1-based)
local function LevelNumber(level)
  for i, row in ipairs(rows) do
    if row.level == level then
      return i
    end
  end
  return 0
end

local function DifficultyTitle(id)
  local d = SVR.difficulty(id)
  return d ~= nil and TextOf(d.title) or tostring(id or "")
end

-- the match the run stands on (the next match), 1 with no run
local function CurrentNode(level)
  return math.max(1, SVR.run(level).next)
end

-- a card's (chara_param) character, 0 when none
local function CharaOf(card)
  if (card or 0) == 0 then
    return 0
  end
  return math.floor(tonumber(VRFW.host.command(VRFW.commands.PARAM_TO_CHARA, card)) or 0)
end

-- the name of formation `formation`, "" when the game has none
local function FormationName(formation)
  if (formation or 0) == 0 then
    return ""
  end
  local ok, text_id = VRFW.host.command(VRFW.commands.GET_SOCCER_FORMATION_INFO, layout.formation_name_field, formation)
  if ok ~= true or text_id == nil then
    return ""
  end
  local name = VRFW.host.command(VRFW.commands.TEXT_OF_ID, text_id)
  return type(name) == "string" and name or ""
end

-- ---- drawing pieces ------------------------------------------------------------------------------------------------

--@lib victoryroaddeluxe_mode_screen.lua#Quads

-- the art `reference` filling `box` (left, top, width, height)
function Draw.box(layer, reference, box, colour, alpha)
  return Art(layer, reference, box[1] + box[3] / 2, box[2] + box[4] / 2, box[3], box[4], colour, alpha)
end

-- a flat colour (the plain square) filling (left, top, width, height)
function Draw.fill(x, y, w, h, colour, alpha)
  return Art(L.plate, layout.square, x + w / 2, y + h / 2, w, h, colour, alpha)
end

-- crest `emblem` (an emblem key) centred on (x, y)
function Draw.crest(emblem, x, y, size, alpha)
  if (emblem or "") == "" then
    return nil
  end
  return Quad(L.icon, VRFW.atlases.EMBLEM_FOLDER .. emblem .. ".g4tx", emblem, x, y, size, size, WHITE, alpha)
end

--@lib victoryroaddeluxe_mode_screen.lua#Lines

-- a pointer box under `id` over (left, top, width, height)
function Draw.zone(id, x, y, w, h)
  zones[id] = {x = x + w / 2, y = y + h / 2, hw = w / 2, hh = h / 2}
end

-- a box (left, top, width, height) moved by (dx, dy)
function Draw.at(box, dx, dy)
  return {box[1] + dx, box[2] + dy, box[3], box[4]}
end

-- a progress bar over (left, top, width, height): its track, then `share` (0..1) of it filled
function Draw.bar(x, y, w, h, share, colour)
  Draw.fill(x, y, w, h, layout.colour_bar)
  share = math.max(0, math.min(1, share or 0))
  if share > 0 then
    Draw.fill(x, y, w * share, h, colour or layout.colour_bar_fill)
  end
end

-- the Challenge token's icon centred on (x, y)
function Draw.coin(x, y, size)
  return Art(L.icon, layout.token_icon, x, y, size, size)
end

-- a count with the token's icon before it, from (x, y) (the icon's centre); answers the right edge
function Draw.tokens(count, x, y, size, scale)
  Draw.coin(x, y, size)
  local left, width = Line(tostring(count), x + size * 0.7, y, scale)
  return left + width
end

-- the tokens held, a pill at the top right of every page
function Draw.held()
  local b = layout.tokens_pill
  Draw.box(L.plate, layout.chip_on, b)
  Draw.tokens(SVR.tokens_held(), b[1] + b[4] * 0.6, b[2] + b[4] / 2, layout.token_size, layout.text_title)
end

-- a slanted tab over `box` (its art), `text` centred on it
function Draw.tab(art, box, text, scale)
  Draw.box(L.plate, art, box)
  Line(text, box[1] + box[3] / 2, box[2] + box[4] / 2, scale or layout.text_title, box[3] - layout.text_margin * 2, true)
end

-- a big button over `box`: lit or dim, `text` centred on it; its pointer box under `id` when given
function Draw.button(box, lit, text, id)
  Draw.box(L.plate, lit and layout.button_on or layout.button_off, box)
  Line(text, box[1] + box[3] / 2, box[2] + box[4] / 2, layout.text_button, box[3] - layout.text_margin * 4, true)
  if id ~= nil then
    Draw.zone(id, box[1], box[2], box[3], box[4])
  end
end

-- a difficulty's medal centred on (x, y): lit red (cleared, or the one picked) or dim, its letter on it
function Draw.medal(d, x, y, size, lit)
  Art(L.mark, lit and layout.medal_on or layout.medal_off, x, y, size, size)
  Line(TextOf(d.letter), x, y, layout.text_medal, size, true)
end

-- the mission's line ({1} = its value)
function Draw.mission_text(mission)
  return Kit.format(VRFW.ids.crc32(mission.text), mission.value)
end

-- ---- the model cards -----------------------------------------------------------------------------------------------

local function Box(b)
  return {x = b[1], y = b[2], w = b[3], h = b[4]}
end

-- the boss captain of `level` on the levels page
local function BossWant(level)
  return {card = SVR.captain(level), team = SVR.order(level).boss_team or 0, static = true, fit = true,
    box = Box(layout.boss_box), centre = layout.boss_centre, turn = layout.boss_turn}
end

-- The models of the shown page: the focused level's boss captain on the levels page (the other levels' kept loaded,
-- nearest first, so moving the focus swaps the model at once); no model on the other pages.
function Act.show_models()
  local level = ShownLevel()
  if shown.page ~= PAGE.levels or level == nil then
    Rival.hide()
    return
  end
  local preload = {}
  for step = 1, #rows do
    for _, i in ipairs({shown.card - step, shown.card + step}) do
      if rows[i] ~= nil and rows[i].level ~= nil then
        preload[#preload + 1] = BossWant(rows[i].level)
      end
    end
  end
  Rival.set(BossWant(level), preload)
end

-- ---- the pages -----------------------------------------------------------------------------------------------------

@PART_LEVELS@

@PART_ROUTE@

@PART_TEAM@

@PART_RESULT@

-- ---- the whole screen ----------------------------------------------------------------------------------------------

local function Page()
  return Pages[shown.page]
end

local function DrawGuideLine()
  local text = Page().guide ~= nil and Page().guide() or ""
  funcLuaMenuCommand(CMD.text, L.guide_line, L.guide_text, text or "", 0)
end

-- the page's footer entries: { { key name, text id }... } turned into prompts
local function SetButtonGuide()
  local entries = {}
  for _, e in ipairs(Page().footer()) do
    local key = KEY[e[1]]
    if key ~= nil then
      entries[#entries + 1] = {text = e[2], icon = VRFW.menu_keys[key[2]], command = key[1]}
    end
  end
  VRFW.footer_prompts.set(SCREEN, MENU, entries, {guide = L.button_guide})
end

function Act.draw()
  Kit.begin()
  zones = {}
  funcLuaMenuCommand(CMD.visible, L.cursor, 0, false)
  Page().draw()
  Kit.finish()
  DrawGuideLine()
end

function Act.redraw()
  SetButtonGuide()
  Act.draw()
end

-- the screen kit's redraw: a drawing that waited for textures is drawn again once they are in, while the screen shows
local function DrawWhenOpen()
  if state.ready and not state.closing then
    Act.draw()
  end
end

-- ---- actions -------------------------------------------------------------------------------------------------------

function Act.sound(se)
  funcLuaCommand(VRFW.commands.SND_PLAY_SE, SE[se])
end

-- Leaves the mode (Step): the models are freed and the screen fades out, then the game resets back into the «Game
-- modes» scene.
local function Leave()
  fade.pending = false
  Rival.hide()
  VRFW.lineup.hide()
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

-- the screen takes keys again (a question answered, a launch that did not go ahead, the shop closed)
function Act.resume(why)
  Log("the screen takes keys again:", tostring(why))
  state.ready = true
  if Page().resume ~= nil then
    Page().resume()
  end
  Act.show_models()
  Act.redraw()
end

-- the coroutine `fn` runs over the screen from the next Step (the screen takes no key meanwhile)
function Act.over(fn)
  state.ready = false
  over_screen = coroutine.create(fn)
end

-- inside the screen's coroutine: waits until the model cards freed their models (at most WAIT.release_frames)
local function WaitReleased()
  local frames = 0
  while not Rival.released() and frames < WAIT.release_frames do
    frames = frames + 1
    coroutine.yield()
  end
end

-- Shows page `page`; the pointer's hover is forgotten, so the press that turned the page acts on nothing of the new one.
function Act.show_page(page)
  local was = shown.page
  shown.page, shown.pick = page, 0
  if was == PAGE.team and page ~= PAGE.team then
    VRFW.lineup.hide()
  end
  if Page().enter ~= nil then
    Page().enter()
  end
  Ptr.forget()
  Act.show_models()
  Act.redraw()
  Log("page", page, "card", shown.card)
end

-- The game's team roster opens (a straight reset; its Back comes back to this screen's route, docs/framework/modes-hub.md
-- §54). Runs over the screen; a refused reset gives the screen its keys back.
function Act.open_dock()
  Act.sound("decide")
  Act.over(function()
    Rival.hide()
    VRFW.lineup.hide()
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
    Act.sound("buzzer")
    Act.resume("team dock refused")
  end)
end

-- The Challenge Shop opens over the screen (the models freed meanwhile) and the screen takes its keys back once it
-- closes (the tokens held drawn again).
function Act.open_shop()
  Act.sound("decide")
  Act.over(function()
    Rival.set_hold(true)
    WaitReleased()
    local ok, why = VRFW.shop_redirect.open_over(SVR.screen().shop, MENU)
    Log("challenge shop:", tostring(ok), tostring(why))
    Rival.set_hold(false)
    if not ok then
      Act.sound("buzzer")
    end
    Act.resume("shop closed")
  end)
end

-- Plays the run's next match of the shown level (the run started before). Runs over the screen.
function Act.play()
  local level = ShownLevel()
  Act.sound("decide")
  Act.over(function()
    VRFW.lineup.hide()
    local result, why = SVR.play(level, function(reason) Act.resume(reason) end)
    if result ~= "match" then
      Act.resume(why)
    end
  end)
end

-- Asks `text` over the screen; on yes runs `fn`; the screen takes its keys back either way.
function Act.ask(text, fn)
  Act.sound("decide")
  Act.over(function()
    if VRFW.question.ask(text) then
      fn()
    end
    Act.resume("asked")
  end)
end

-- Shows `text` as a notice over the screen.
function Act.notice(text)
  Act.over(function()
    VRFW.question.notice(text)
    Act.resume("notice")
  end)
end

-- a key of the anchor: the shown page's handler of that key, else R2's shop, else nothing
local function OnKey(name)
  Ptr.key_step()
  local handler = Page().keys[name]
  if handler ~= nil then
    handler()
  elseif name == "r2" and shown.page ~= PAGE.team then
    Act.open_shop()
  end
end

-- Accept from the keys or the pad; an accept the pointer made over a box is the pointer's (PollPointer acts on it once).
local function KeyAccept()
  if not (Ptr.owns() and Ptr.at() ~= nil) then
    OnKey("accept")
  end
end

local KEY_MOVES = {}
for id, name in pairs(FN) do
  KEY_MOVES[id] = name == "accept" and KeyAccept or function() OnKey(name) end
end

--@lib victoryroaddeluxe_mode_screen.lua#Busy

-- The pointer over the page drawn last: the page reads its hover, click and wheel.
local function PollPointer()
  local ev = Kit.poll_pointer(zones)
  local page = Page()
  if ev.hover ~= nil and page.hover ~= nil then
    page.hover(ev.hover)
  end
  if ev.click ~= nil and page.click ~= nil then
    Log("pointer click", shown.page, ev.click)
    page.click(ev.click)
  end
  if type(ev.wheel) == "number" and page.wheel ~= nil then
    page.wheel(ev.wheel)
  end
end

-- What the last match did to its run, once: a loss says the run starts again; a clear opens the result page.
local function ShowOutcome(outcome)
  if outcome.kind == SVR.OUTCOME.lost then
    VRFW.question.notice(Kit.text(T.lost))
  end
  Act.resume("outcome shown")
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

-- The rival pool of model cards on the first captain_pool_cap captain layers (at least one). No backdrop swap: this
-- screen draws its background in the background pass all the time.
local function OpenModelCards()
  local size = layout ~= nil and math.floor(tonumber(layout.captain_pool_cap) or 1) or 1
  size = math.max(1, math.min(size, #CAPTAIN_LAYERS))
  local layers = {}
  for i = 1, size do
    layers[i] = CAPTAIN_LAYERS[i]
  end
  Rival = VRFW.model_card.pool({layers = layers, log = Log})
  Log("rival pool", size, "layer(s)")
end

-- the background in the background pass (the backdrop) instead of the normal pass: the boss side and his model over it
local function SetupBackground(layer)
  if layer == L.background then
    funcLuaMenuCommand(CMD.visible, L.background, 0, false)
  elseif layer == L.backdrop then
    funcLuaMenuCommand(CMD.visible, L.backdrop, 0, true)
  end
end

-- the [config.super_victory_road.screen] keys the screen needs (layout_keys of the layout itself: one list, no copy)
local function ReadLayout(read)
  for _, key in ipairs(type(read.layout_keys) == "table" and read.layout_keys or {"layout_keys"}) do
    if read[key] == nil then
      Log.warn("VictoryRoadDeluxe options.toml [config.super_victory_road.screen] has no", key, ": the screen closes")
      return nil
    end
  end
  return read.layout_keys ~= nil and read or nil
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
  shown.page, shown.card, shown.top, shown.pick, shown.result = PAGE.levels, 1, 1, 0, nil
  local outcome = SVR.outcome
  local back = SVR.take_back()
  for i, row in ipairs(rows) do
    local id = row.level ~= nil and row.level.id or nil
    if id ~= nil and ((outcome ~= nil and id == outcome.level) or id == back) then
      shown.page, shown.card = PAGE.route, i
    end
  end
  shown.top = math.max(1, shown.card - layout.row_limit + 1)
  if outcome ~= nil then
    SVR.outcome = nil
    if outcome.kind == SVR.OUTCOME.cleared then
      shown.page, shown.result = PAGE.result, outcome
    else
      over_screen = coroutine.create(function() ShowOutcome(outcome) end)
    end
  end
  if Page().enter ~= nil then
    Page().enter()
  end
  Log("open", #read.levels, "level(s),", #rows, "row(s), page", shown.page, "card", shown.card)
end

function OnSetupLayer(a1, a2)
  Kit.forget()                  -- a layer that (re)opens has none of the commands sent so far
  if VRFW.lineup.setup(a1, a2) then
    state.dirty = state.dirty or shown.page == PAGE.team
  elseif a1 == L.header then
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
    Ptr.reset()                  -- the press that opened the screen is no click on a box
    Act.show_models()
    Act.redraw()
    fade.pending, fade.frame = true, 0
    state.ready = over_screen == nil
  elseif a1 == L.header then
    funcLuaMenuCommand(CMD.text, L.header, L.header_text, Kit.text(T.title), 0)
  elseif a1 == L.guide_line and layout ~= nil then
    DrawGuideLine()
  elseif shown.page == PAGE.team and Pages.team.lineup_opened ~= nil then
    Pages.team.lineup_opened(a1)   -- an open undoes the lineup's placement: it is drawn again on the next Step
  end
end

--@lib victoryroaddeluxe_mode_screen.lua#Keys

-- Back: the page's own Back (a pick closes, a page goes one back); the levels page leaves the mode.
function OnBack()
  if Busy() then
    return 1
  end
  Act.sound("back")
  if not Page().back() then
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
  if state.closing then
    state.close_frames = state.close_frames + 1
    local done = VRFW.reset.fade_done() and Rival.released()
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
      Act.resume("coroutine failed")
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
    Act.draw()
  end
end
