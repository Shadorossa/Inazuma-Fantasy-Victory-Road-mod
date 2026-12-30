-- Victory Road Deluxe, Battle Bay part: the Tournament's run commands: the final's rules and venue, info, arm, sync, step,
-- sim, prepare and the path.
local Shared = require "lib/battle_bay/tournament/context"
local U = require "lib/battle_bay/tournament/util"
local T = require "lib/battle_bay/tournament/rules"
local V = require "lib/battle_bay/tournament/view_model"
local Grid = require "lib/battle_bay/grid"
local LS = require "lib/battle_bay/league_squad"
local Block = require "lib/battle_bay/campaign_block"
local Tn = Shared.Tn
local floor = math.floor
local info = Shared.info
local warn = Shared.warn
local CFG = Shared.CFG
local fmt_id = Shared.fmt_id
local fmt_name = Shared.fmt_name
local mk = Shared.mk
local save = Shared.save
local load = Shared.load
local drop = Shared.drop
local block_is_run = Shared.block_is_run
local write_block = Shared.write_block
local CAMP_BLOB = Shared.CAMP_BLOB
local offered_sizes = Shared.offered_sizes
local trial_record = Shared.trial_record
local played_score = Shared.played_score

-- The competition key each format's result is written under (VRFW.competition.results; achievements read it).
local RESULT_KEYS = { league = "VictoryRoadDeluxe.battle_bay_league" }
local RESULT_KEY_DEFAULT = "VictoryRoadDeluxe.battle_bay_tournament"

-- Writes the run's result once its last round is played (the player champion, or out and the rest simulated).
local function report_end(run)
  if run.stage ~= "over" or run.reported then
    return
  end
  run.reported = true
  local ok, why = pcall(VRFW.competition.results.finish, run, RESULT_KEYS[run.fmt] or RESULT_KEY_DEFAULT)
  if not ok then
    warn("the run's result is not written: " .. tostring(why))
  end
end

-- The match of `run` the game plays next: the one of other teams it lent to be watched, else the player's own. Answers it
-- with its stage and round; nil when none.
local function game_match(run)
  local open = Shared.watched_match(run)
  if open then
    return open.m, open.stage, open.round
  end
  return T.pending(run)
end

-- the match the game plays next is the tournament's final
local function final_next(run)
  local m, stage, round = game_match(run)
  return m ~= nil and stage == "ko" and T.round_from_end(run, round) == 1
end

local function rules_of(run)
  local m, stage = game_match(run)
  if m and stage == "ko" then
    if final_next(run) and CFG.final_rules ~= "" then
      return CFG.final_rules
    end
    return CFG.rules
  end
  return CFG.group_rules
end

-- The word added to the run's first seed word for the final stadium's draw (the run plays the same final stadium again).
local FINAL_STADIUM_TAG = 0x46494E41
local function final_stadium(run)
  if type(run.final_stadium) == "string" then
    return run.final_stadium
  end
  local pick = ""
  if CFG.final_stadiums ~= "" then
    local r = U.rng(run.seed[1] + FINAL_STADIUM_TAG, run.seed[2])
    r:next()
    pick = VRFW.stadiums.draw(CFG.final_stadiums, r) or ""
  end
  run.final_stadium = pick
  save()
  info(string.format("final stadium: %s (drawn from set %s)", pick ~= "" and pick or "none", CFG.final_stadiums))
  return pick
end

-- a league match is played at the home side's stadium.
local function home_venue(run)
  -- the request takes the rival's stadium by itself: only the user's side at home asks for its own
  local m, stage = game_match(run)
  if not m or stage ~= "league" or (m.a ~= run.player and not run.watch) then
    return nil
  end
  local team = run.teams[m.a] or 0
  local row = Grid.enjoy_row(team)
  local map = row and U.get(VRFW.memory.struct("BattleBayEnjoyRow", row), "Stadium") or 0
  if map ~= 0 then
    return VRFW.ids.unsigned(map), "the league team's own stadium"
  end
  warn(string.format("league home match: team %s has no stadium of its own (enjoy row %s): the request's own stadium",
    VRFW.ids.hex_text(team), row and "without one" or "missing"))
  return nil
end

-- The native table the match request reads the venue of the next Battle Bay match from (Features\battle_bay_tournament.toml).
local FINAL_TABLE = "VictoryRoadDeluxe.BattleBayFinalStadium"
Shared.final_request = function(run)
  local playing = run ~= nil and (not run.outcome or run.watch ~= nil)
  local map = playing and final_next(run) and final_stadium(run) or ""
  local id = map ~= "" and VRFW.crc32(map) or nil
  local why = "final stadium " .. map
  if not id and playing then
    local hv, src = home_venue(run)
    if hv then
      id, why = hv, "league home match, " .. src
    end
  end
  local ok, e = pcall(VRFW.native.table_set, FINAL_TABLE, 0, id)
  if not ok then
    warn("venue request not set: " .. tostring(e))
  elseif id then
    info(string.format("venue request: 0x%08X (%s) for the next Battle Bay match", id, why))
  end
end

-- Puts the player's team of `run` on its member rows as it plays: any other line-up is taken off, then the Draft's
-- drafted squad (Tn.before_match), then the order and formation the player left in the League's team dock.
function Tn.put_team(run)
  local ok, why = pcall(function()
    LS.ensure(nil)
    Tn.before_match(run)
    if run.fmt == "league" and run.lineup then
      LS.ensure(run.lineup)
    end
  end)
  if not ok then
    warn("the run's team not put on its rows: " .. tostring(why))
  end
end

-- A match of another mode is about to be loaded: the League's line-up is no team's own order.
VRFW.on("match:start_request", function()
  Shared.select_loaded()
  local run = load()
  if not (run and run.loaded) then
    pcall(LS.ensure, nil)
  end
  return nil
end)

-- (format: 0 knockout / 1 groups / 2 league, none = the selected mode) True while that mode has a running run: the
-- Modes hub's Tournament and League cards ask Continue / New game, each over its own mode's run.
function VictoryRoadDeluxe.BattleBayTournamentRunning(fmt)
  return Shared.running(fmt_name(fmt))
end

-- (format: 0 knockout / 1 groups / 2 league) Selects the mode the other commands work on: the Tournament or the League,
-- each with its own saved run. -> true
function VictoryRoadDeluxe.BattleBayTournamentSelect(fmt)
  local name = fmt_name(fmt)
  if name == nil then
    return false
  end
  Shared.select(Shared.kind_of(name))
  local run = load()
  if run and not run.outcome then
    -- the run's screens show its team as it plays
    Tn.put_team(run)
  end
  return true
end

-- The next match of `run`: { stage, round (a matchday, or the round counted from the final), rival }; nil when none.
local function next_match(run)
  local m, stage, round = T.pending(run)
  if not m then
    return nil
  end
  local opponent = T.opponent(run)
  return { stage = stage, round = T.round_robin(stage) and round or T.round_from_end(run, round),
    rival = opponent ~= 0 and run.teams[opponent] or 0 }
end

function VictoryRoadDeluxe.BattleBayTournamentInfo()
  -- while a new run is armed the saved one is not answered: it stays until the new one starts
  local run = Shared.ARMED == nil and load() or nil
  local b = Block.read()
  local t = {
    active = run ~= nil and (not run.outcome or Shared.lent(run)), ended = run ~= nil and run.outcome ~= false, armed = Shared.ARMED ~= nil,
    configured = Shared.ARMED ~= nil and Shared.ARMED.configured == true, pending = Shared.PENDING ~= nil, failed = Shared.FAILED,
    campaign = false, starts = Shared.starts,
    defaults = { fmt = fmt_id(CFG.fmt), size = CFG.size, filter = CFG.filter and 1 or 0,
      league_size = CFG.league_size, double = CFG.league_double and 1 or 0,
      no_national = CFG.league_no_national and 1 or 0 },
    sizes = offered_sizes(),
  }
  Shared.FAILED = nil
  if run then
    t.fmt, t.size, t.k, t.stage = fmt_id(run.fmt), run.size, run.k, run.stage
    t.double = run.double and 1 or 0
    t.matches = T.run_matches(run)
    t.outcome = run.outcome or ""
    t.rules = rules_of(run)
    t.final = final_next(run)
    local map = final_stadium(run)
    if map ~= "" then
      t.final_stadium = { map = map, id = VRFW.crc32(map) }
    end
    local match = next_match(run)
    t.rival = match and match.rival or 0
    if match then
      t.next_stage, t.next_round = match.stage, match.round
    end
  end
  if Shared.ARMED and Shared.ARMED.configured and b then
    local snap = Block.kept(CAMP_BLOB)
    if snap and (VRFW.ids.unsigned(snap.player) ~= b.player or VRFW.ids.unsigned(snap.rivals[1]) ~= b.rivals[1]) then
      t.campaign = true
    end
  end
  if Shared.ARMED then
    t.rules = Shared.ARMED.fmt == "knockout" and CFG.rules or CFG.group_rules
    t.fmt, t.size = fmt_id(Shared.ARMED.fmt), Shared.ARMED.size
    t.filter = Shared.ARMED.custom and 2 or (Shared.ARMED.filter and 1 or 0)
    t.double = Shared.ARMED.double and 1 or 0
    t.no_national = Shared.ARMED.no_national and 1 or 0
  end
  if run and t.active then
    t.loaded = run.loaded == true
    t.ends_run = Shared.PLAYED ~= nil and Shared.PLAYED.ends_run == true
    local first, len = Tn.path_window(run)
    t.path = Tn.path_len(run)
    t.ci1 = Tn.path_played(run)
    t.ci3 = {}
    for k = 1, math.max(len, T.MAX_PLAYER_MATCHES) do
      t.ci3[k] = Tn.rival_of(run, first + k)
    end
  end
  return t
end

-- The key of the text that words the running run's next match, by the stage it is in.
local NEXT_LINE_KEYS = { league = "badge_league", groups = "badge_groups", ko = "badge_ko" }

-- The name the game shows for team `id` in the game's language; "" when it cannot be read (this runs in the scripts VM,
-- where the menu VMs' VRFW.team helpers do not exist).
local function shown_team_name(id)
  local ok, lang = pcall(VRFW.files.game_language)
  if not ok or type(lang) ~= "string" or lang == "" then
    warn("next line: no game language for the rival's name")
    return ""
  end
  local okn, names = pcall(VRFW.names.shown_team_names, { id }, lang)
  if not okn or type(names) ~= "table" then
    warn("next line: rival " .. tostring(id) .. " name not read: " .. tostring(names))
    return ""
  end
  return names[id] or ""
end

-- (format, -1 = the selected mode) -> { text, rival } or false: the line «NEXT: ... vs <rival>» of the run's next match and
-- the rival's team id, which the Estadio BB badge and the Modes hub's cards both draw. false when no run is in progress.
-- The selected mode stays selected.
function VictoryRoadDeluxe.BattleBayTournamentNextLine(fmt)
  local name_of = fmt_name(fmt)
  local run = Shared.run_of(name_of ~= nil and Shared.kind_of(name_of) or Shared.KIND)
  local match = run and next_match(run)
  local key = match and NEXT_LINE_KEYS[match.stage]
  if key == nil then
    return false
  end
  local function text(name)
    local ok, s = pcall(VRFW.text, "VictoryRoadDeluxe.battle_bay_tournament_" .. name)
    return ok and s or ""
  end
  local rival = match.rival
  local name = rival ~= 0 and shown_team_name(rival) or ""
  if name == "" then
    name = text("sched_rival_tbd")
  end
  local round = match.stage == "ko" and text("round_" .. tostring(match.round)) or ""
  local line = VRFW.text_fold.fill_template(text(key), name, match.round, round)
  return { text = line, rival = rival }
end

function VictoryRoadDeluxe.BattleBayTournamentArm(fmt, size, configured, filter, double, no_national, ordered)
  fmt = fmt_name(fmt) or CFG.fmt
  size = U.int(size, 0)
  if size == 0 then
    size = fmt == "league" and CFG.league_size or CFG.size
  end
  if not T.valid(fmt, size) then
    return false, "format not offered"
  end
  Shared.select(Shared.kind_of(fmt))
  if not VRFW.is_on("BattleBayDecide") then
    warn("not armed: the BattleBayDecide hook is off on this build (Features\\battle_bay_campaign.toml)")
    return false, "the Decide hook is off"
  end
  local fl = U.int(filter, -1)
  local dbl = U.int(double, -1)
  local kept_block = Shared.ARMED ~= nil and Shared.ARMED.snap == true
  Shared.ARMED = { fmt = fmt, size = size, configured = U.int(configured, 0) == 1, filter = fl == 1 or (fl == -1 and CFG.filter),
    double = fmt == "league" and (dbl == 1 or (dbl == -1 and CFG.league_double)) }
  Shared.ARMED.custom = fl == 2
  Shared.ARMED.ordered = Shared.ARMED.custom and U.int(ordered, 0) == 1
  local nn = U.int(no_national, -1)
  Shared.ARMED.no_national = fmt == "league" and (nn == 1 or (nn == -1 and CFG.league_no_national))
  Shared.PENDING, Shared.PENDING_DIFF, Shared.PENDING_SETTINGS = nil, nil, nil
  -- the block is kept once: after a failed start, or a match not synced yet, it no longer holds the Campaign
  if Shared.ARMED.configured then
    Shared.ARMED.snap = kept_block or Block.has_snapshot(CAMP_BLOB) or Block.snapshot(CAMP_BLOB) or nil
  end
  info(string.format("armed: %s / %d teams%s%s%s", fmt, size, Shared.ARMED.custom and (Shared.ARMED.ordered and ", teams picked by hand (pick order)" or ", teams picked by hand (shuffled)")
    or (Shared.ARMED.filter and ", minor teams filtered" or ""),
    Shared.ARMED.double and ", home and away" or "", Shared.ARMED.configured and " (options confirmed)" or ""))
  return true
end

function VictoryRoadDeluxe.BattleBayTournamentDisarm()
  if Shared.ARMED or Shared.PENDING then
    info("disarmed")
  end
  if Shared.ARMED and Shared.ARMED.snap then
    -- the grid may have written its own Campaign since
    Block.restore(CAMP_BLOB)
  end
  Shared.ARMED, Shared.PENDING, Shared.PENDING_DIFF, Shared.PENDING_SETTINGS = nil, nil, nil, nil
  return true
end

-- A match left before its full time is a defeat: by the walkover score, or by the score it had when that was worse.
local function left_match_result(goals_for, goals_against)
  local walkover = goals_against - goals_for < CFG.walkover_goals
  if walkover then
    goals_for, goals_against = 0, CFG.walkover_goals
    Shared.PLAYED.sc = false
  end
  info(string.format("player's match left before its end: a %d-%d defeat", goals_for, goals_against))
  return { gf = goals_for, ga = goals_against, pf = 0, pa = 0, et = false, outcome = "loss" }
end

local function player_match_result(st, fix)
  local goals_for, goals_against = played_score()
  local source = Shared.PLAYED and Shared.PLAYED.native and "framework's match result" or "match events"
  if Shared.PLAYED and Shared.PLAYED.left then
    return left_match_result(goals_for or 0, goals_against or 0)
  end
  if not goals_for then
    if not st.ok then
      return false
    end
    goals_for, goals_against, source = st.gf, st.ga, "rule engine state"
  end
  local r = { gf = goals_for, ga = goals_against, pf = 0, pa = 0, et = false, outcome = Shared.PLAYED and Shared.PLAYED.outcome or nil }
  if st.ok then
    r.pf, r.pa, r.et = st.pf, st.pa, st.et
    if not r.outcome and r.pf + r.pa > 0 then
      r.outcome = (st.winner == 1 and "win") or (st.winner == 2 and "loss") or nil
    end
  end
  r = fix(r)
  info(string.format("player's match: %d-%d%s from the %s%s", r.gf, r.ga,
    (r.pf + r.pa > 0) and string.format(" (pen. %d-%d)", r.pf, r.pa) or "", source,
    r.et and ", extra time played" or ""))
  return r
end

local function result_of(run, b, st)
  local function fix(r)
    if r.pf + r.pa > 0 and math.abs(r.gf - r.ga) == 1 then
      if r.gf > r.ga then
        r.gf = r.gf - 1
      else
        r.ga = r.ga - 1
      end
    end
    return r
  end
  local seen = Shared.PLAYED ~= nil and (Shared.PLAYED.native or Shared.PLAYED.left)
  local mine = b and block_is_run(b, run)
  local touched = seen or b and (((b.rivals[1] or 0) == 0) or (mine and b.index ~= 0))
  if not touched then
    return nil
  end
  return player_match_result(st, fix)
end

local function note_league_scorers(run, round, live_sc)
  -- `live_sc` false: the player's match was a walkover, no one scored in it
  if run.fmt == "league" then
    local oks, es = pcall(Tn.league_scorers, run, round, live_sc)
    if not oks then
      warn("top scorers of matchday " .. tostring(round) .. " not recorded: " .. tostring(es))
    end
  end
end

-- Takes the lent match back from the game with nothing recorded.
local function take_back(run)
  if run.watch then
    VRFW.match.watched.set(false)
  end
  run.loaded, run.watch = false, nil
end

-- Records the watched match the game gave back: `b` = the block as the match left it, `st` = the rule engine's state. A
-- match not played to its end changes nothing: it stays open and can be watched again.
local function sync_watched(run, b, st)
  local open = Shared.watched_match(run)
  local left = Shared.PLAYED ~= nil and Shared.PLAYED.left == true
  local res = not left and result_of(run, b, st) or nil
  local scorers = Shared.PLAYED and Shared.PLAYED.sc or nil
  Shared.PLAYED = nil
  take_back(run)
  Shared.final_request(nil)
  Block.restore(CAMP_BLOB)
  if not res or not open then
    info("the watched match was not played to its end: it stays open")
  else
    local winner = (res.outcome == "win" and "a") or (res.outcome == "loss" and "b") or nil
    local done, why = T.record_open(run, open, res.gf, res.ga, res.pf, res.pa, res.et, winner)
    if done then
      -- the League's top scorers take them when the matchday is complete
      done.sc = run.fmt == "league" and scorers or nil
      info(string.format("watched match recorded: %d-%d (%s round %d)", res.gf, res.ga, open.stage, open.round))
    else
      warn("watched match not recorded: " .. tostring(why))
    end
  end
  save()
  -- a match never played (a cancelled load, a restart) opens no screen, except an ended run's: they would be lost
  local show = res ~= nil or left or run.outcome ~= false and run.outcome ~= nil
  return { event = "watched", show = show, page = open and V.open_page(run, open) or nil }
end

local function sync_run(phase, rules, gf, ga, pf, pa, winner, et)
  Shared.select_loaded()
  local run = load()
  if Shared.ARMED and Shared.ARMED.snap and not (run and run.loaded) then
    warn("the game's own campaign start ran for a tournament start: the Campaña's block put back")
    Block.restore(CAMP_BLOB)
    Shared.ARMED = nil
  end
  if not run then
    Shared.PLAYED = nil
    return { event = "none" }
  end
  if run.outcome and not Shared.lent(run) then
    return { event = "ended", show = true }
  end
  local b = Block.read()
  local st = { ok = type(phase) == "string" and phase ~= "" and type(gf) == "number",
    gf = U.int(gf, 0), ga = U.int(ga, 0), pf = U.int(pf, 0), pa = U.int(pa, 0), et = et == true or et == 1,
    winner = U.int(winner, 0) }
  if not run.loaded then
    Shared.PLAYED = nil
    return { event = "none", show = false }
  end
  if run.watch then
    return sync_watched(run, b, st)
  end
  local res = result_of(run, b, st)
  local live_sc = Shared.PLAYED and Shared.PLAYED.sc
  Shared.PLAYED = nil
  run.loaded = false
  Shared.final_request(nil)
  Block.restore(CAMP_BLOB)
  if res == false then
    save()
    warn("the match ended but no result was seen (no VRFW.match_result or rule engine STATE): " ..
      "nothing recorded, the match stays pending")
    return { event = "none", show = false }
  end
  if not res then
    save()
    info("the borrowed block was not played (a cancelled load or a restart): the Campaña's block is back")
    return { event = "none", show = false }
  end
  local m, stage = T.pending(run)
  if stage == "ko" and res.gf == res.ga and res.pf == res.pa and res.outcome ~= "win" and res.outcome ~= "loss" then
    warn(string.format("knockout match ended %d-%d with no winner (an exact tie in the Advantage Judgement, or rulebook %q not applied): a defeat",
      res.gf, res.ga, CFG.rules))
  end
  local cfg = CFG.model
  local done, why = T.record(run, cfg, mk, res.gf, res.ga, res.pf, res.pa, res.et, res.outcome)
  if not done then
    warn("result not recorded: " .. tostring(why))
    return { event = "none", show = false }
  end
  note_league_scorers(run, done.round, live_sc)
  info(string.format("match %d: %d-%d%s%s; %s round %d complete", run.k, res.gf, res.ga,
    (res.pf + res.pa > 0) and string.format(" (pen. %d-%d)", res.pf, res.pa) or "",
    res.outcome and (" " .. res.outcome) or "", done.stage, done.round))
  local event = "result"
  if run.outcome == "out" then
    -- the rest of the tournament is simulated round by round while the player watches (CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_STEP)
    event = "out"
    info(string.format("eliminated (%s round %d, place %d): the remaining rounds one at a time", run.place.stage,
      run.place.round, run.place.pos))
  elseif run.outcome == "champion" then
    event = "champion"
    info("CHAMPION (the tournament's own end; the Campaña's clear is not touched)")
  end
  report_end(run)
  save()
  return { event = event, show = true, rules = rules_of(run) }
end

function VictoryRoadDeluxe.BattleBayTournamentSync(...)
  local r = sync_run(...)
  if Tn.stale then
    info("an ended run's document was closed (no run staged): " .. Tn.stale)
    Tn.stale = nil
  end
  return r
end

function VictoryRoadDeluxe.BattleBayTournamentStep()
  local run = load()
  if not run or run.outcome ~= "out" then
    return { event = "none" }
  end
  local cfg = CFG.model
  local done = T.sim_step(run, cfg, mk)
  report_end(run)
  save()
  if not done then
    return { event = "over" }
  end
  info(string.format("simulated %s round %d%s", done.stage, done.round,
    run.stage == "over" and string.format(": champion %s", VRFW.ids.hex_text(run.teams[T.champion(run)] or 0)) or ""))
  return { event = "step" }
end

-- Whether the rival of the run's next match is no team of the game now (its mod was removed): the match is a walkover.
local function rival_gone(run)
  local opponent = T.opponent(run)
  return opponent ~= 0 and Tn.team_gone(run.teams[opponent])
end

function VictoryRoadDeluxe.BattleBayTournamentSim()
  local run = load()
  if not run or run.outcome or run.loaded or (run.fmt ~= "league" and not rival_gone(run)) then
    return { ok = false, why = "no match to simulate" }
  end
  local cfg = CFG.model
  local done, gf, ga = T.sim_player(run, cfg, mk)
  if not done then
    return { ok = false, why = tostring(gf) }
  end
  note_league_scorers(run, done.round, nil)
  info(string.format("match %d simulated: %d-%d; %s round %d complete", run.k, gf, ga, done.stage, done.round))
  report_end(run)
  save()
  return { ok = true, event = run.outcome and (run.outcome == "champion" and "champion" or "out") or "result", gf = gf, ga = ga }
end

-- Whether the player's team can play its next match: a team of the game, with 11 starters when it is a Personal Teams tile.
local function player_ready(run)
  if Tn.team_gone(run.player_team) then
    warn("next match: the player's team " .. VRFW.ids.hex_text(run.player_team) .. " is no team of the game now")
    return false
  end
  local asked, ready = pcall(VRFW.call_script, "VictoryRoadDeluxe.BattleBayTileReady", run.player_team)
  if not asked then
    warn("next match: the tile's starters not asked: " .. tostring(ready))
  end
  return not asked or ready ~= false
end

-- Lends the match `run` plays next (run.watch, else the player's own) to the game: the Campaign's fields are kept, then
-- hold it. Answers what PREPARE answers.
local function lend(run)
  local kept = run.loaded or Block.snapshot(CAMP_BLOB)
  if not kept or not write_block(run) then
    if kept then
      Block.restore(CAMP_BLOB)
    end
    run.watch = nil
    return { ok = false }
  end
  run.loaded = true
  save()
  Shared.final_request(run)
  return { ok = true, rules = rules_of(run), settings = run.settings }
end

-- Lends the open match `index` of group `group` (0 = the knockout round), between two other teams, to be watched.
local function prepare_watched(run, group, index)
  if run.loaded then
    return { ok = false, why = "a match is lent" }
  end
  for _, open in ipairs(V.watchable(run)) do
    if open.group == group and open.index == index then
      run.watch = { group = group, index = index, player = open.a, rival = open.b }
      if not VRFW.match.watched.set(true) then
        run.watch = nil
        warn("the match to watch is not marked: not started")
        return { ok = false }
      end
      local prepared = lend(run)
      if not prepared.ok then
        VRFW.match.watched.set(false)
      end
      return prepared
    end
  end
  return { ok = false, why = "the match is not open" }
end

-- ([group, index]: an open match of other teams, from the view's `watch`; none = the player's next match)
-- -> { ok, rules, settings }, or { ok = false, why }: "walkover" (the rival is no team of the game now:
-- CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_SIM records it) or "lineup" (the player's team cannot play now).
function VictoryRoadDeluxe.BattleBayTournamentPrepare(group, index)
  local run = load()
  if not run or not Block.read() then
    return { ok = false }
  end
  if index ~= nil then
    return prepare_watched(run, U.int(group, 0), U.int(index, 0))
  end
  if run.outcome or T.opponent(run) == 0 then
    return { ok = false }
  end
  if run.watch then
    -- a match to watch that never started
    take_back(run)
    Block.restore(CAMP_BLOB)
  end
  if rival_gone(run) then
    return { ok = false, why = "walkover" }
  end
  if not player_ready(run) then
    return { ok = false, why = "lineup" }
  end
  Tn.put_team(run)
  return lend(run)
end

function VictoryRoadDeluxe.BattleBayTournamentUnload()
  Shared.select_loaded()
  local run = load()
  Shared.final_request(nil)
  if run then
    take_back(run)
    save()
  end
  Block.restore(CAMP_BLOB)
  return true
end

-- Ends the running run of mode `kind`; the selected mode stays selected.
function Tn.abandon(kind)
  local selected = Shared.KIND
  Shared.select(kind)
  local run = load()
  if run then
    take_back(run)
    Block.restore(CAMP_BLOB)
    drop("abandoned")
  end
  Shared.select(selected)
end

function VictoryRoadDeluxe.BattleBayTournamentClose()
  local run = load()
  if run and run.outcome then
    drop(run.outcome)
  end
  return true
end

function VictoryRoadDeluxe.BattleBayTournamentStillIn()
  local run = load()
  if not Shared.lent(run) then
    return false
  end
  if run.watch then
    info("game over after a match of other teams: it is no defeat, the telop is closed unseen")
    return true
  end
  local _, stage = T.pending(run)
  if stage == "league" then
    info("game over after a league match: a draw or a defeat is a league result, the telop is closed unseen")
    return true
  end
  if stage ~= "groups" then
    return false
  end
  local gf, ga = played_score()
  if not gf then
    info("game over after a group match with no result seen: the telop stays")
    return false
  end
  local trial = trial_record(run, gf, ga, Shared.PLAYED.outcome)
  local still_in = trial ~= nil and trial.outcome ~= "out"
  info(string.format("game over after a group match %d-%d: %s", gf, ga,
    still_in and "still in the run, the telop is skipped" or "eliminated, the telop stays"))
  return still_in
end

function Tn.path_len(run)
  if Shared.lent(run) then
    local _, len = Tn.path_window(run)
    return len
  end
  return Grid.RIVALS
end

-- The first match of `run` on the loading path (0 = the first one) and how many it shows; a watched match is alone on it.
function Tn.path_window(run)
  if run.watch then
    return 0, 1
  end
  local total = T.run_matches(run)
  if run.fmt ~= "league" or total <= Grid.RIVALS then
    return 0, total
  end
  local len = Grid.RIVALS
  local first = math.max(0, math.min(run.k - floor(len / 2), total - len))
  return first, len
end

-- The matches of the loading path already played.
function Tn.path_played(run)
  local first = Tn.path_window(run)
  return (run.watch and 0 or run.k - first) + (Shared.PLAYED and 1 or 0)
end

function VictoryRoadDeluxe.BattleBayTournamentCampaignInfo(sub, i)
  Shared.select_loaded()
  local run = Shared.RUN_SLOT == Shared.run_key() and Shared.RUN or load()
  if U.int(sub, -1) == 4 then
    return true, Tn.path_len(run)
  end
  if not Shared.lent(run) then
    return false
  end
  sub = U.int(sub, -1)
  if sub == 1 then
    return true, Tn.path_played(run)
  elseif sub == 3 then
    i = U.int(i, 0)
    return true, Tn.rival_of(run, Tn.path_window(run) + i + 1)
  end
  return false
end

-- The names the later parts of the Tournament read.
Shared.final_stadium = final_stadium
