-- Victory Road Deluxe, Battle Bay part: the Tournament's libraries, its options ([config.tournament], [config.league])
-- and the log.
local Shared = require "lib/battle_bay/tournament/context"

local U = require "lib/battle_bay/tournament/util"
local T = require "lib/battle_bay/tournament/rules"
local V = require "lib/battle_bay/tournament/view_model"
local Catalogue = VRFW.catalogue
local MatchResults = VRFW.match.results

local Tn = {}

local floor = math.floor

local BLOB = "battle_bay_tournament.json"          -- the running Tournament (knockout, groups then knockout), per save slot
local LEAGUE_BLOB = "battle_bay_league.json"      -- the running League, per save slot (its own saved run)
local RUN_VERSION = 1

local info, warn = VRFW.logger("VictoryRoadDeluxe.BattleBayTournament")

-- A number of [config.tournament]; `def` when it is missing or outside lo..hi.
local function cfg_num(key, def, lo, hi)
  local v = tonumber(U.config("tournament." .. key, def)) or def
  if v < lo or v > hi then
    warn(string.format("[config.tournament] %s = %s out of %s..%s: %s used", key, tostring(v), tostring(lo),
      tostring(hi), tostring(def)))
    return def
  end
  return v
end

-- The strength model of the simulated matches: VRFW's [defaults.competition_model], with the numbers the part's
-- [config.tournament] declares on top.
local MODEL_OVERRIDES = {
  goals = VRFW.config("tournament.goals"),
  strength_weight = VRFW.config("tournament.strength_weight"),
  penalty_score = VRFW.config("tournament.penalty_score"),
  penalty_kicks = VRFW.config("tournament.penalty_kicks"),
}

local CFG = {
  fmt = tostring(U.config("tournament.format", T.DEFAULTS.fmt)),
  size = cfg_num("teams", T.DEFAULTS.size, T.MIN_SIZE, T.MAX_SIZE),
  seeded = U.config("tournament.seeded", T.DEFAULTS.seeded) ~= false,
  seed = tonumber(U.config("tournament.seed", 0)) or 0,
  rules = tostring(U.config("tournament.knockout_rules", "battle_bay_knockout")),
  final_rules = tostring(U.config("tournament.final_rules", "battle_bay_final")),
  walkover_goals = floor(cfg_num("walkover_goals", T.walkover_goals, 1, 20)),
  -- the level every team plays its matches at (Framework.LevelSync battle_bay_lv40 reads the same value)
  level = VRFW.config("level_sync.level"),
  -- a team's strength (opponents.lua): the mean stat total of the starters that is worth 0, and how much of it is worth
  -- one point
  squad_reference = cfg_num("squad_reference", 0, 0, 10000),
  squad_points_per_strength = cfg_num("squad_points_per_strength", 0, 0, 10000),
  group_rules = tostring(U.config("tournament.group_rules", "free_match")),
  -- the stadium set the final is drawn from ("" = the Battle Bay's own stadium)
  final_stadiums = tostring(U.config("tournament.final_stadiums", "")),
  -- "Filter minor teams" (the options' cursor start) and the story matches' game key patterns
  filter = U.config("tournament.filter_minor", false) == true,
  story_games = {},
}
do
  local model, missing = VRFW.competition.model(MODEL_OVERRIDES)
  if not model then
    warn("the strength model has no " .. tostring(missing) .. " ([defaults.competition_model]): the simulated matches stop")
  end
  CFG.model = model
end
do
  local g = U.config("tournament.filter_story_games", {})
  if type(g) == "string" then
    g = { g }
  end
  if type(g) == "table" then
    for _, x in ipairs(g) do
      CFG.story_games[#CFG.story_games + 1] = tostring(x)
    end
  end
end
if CFG.fmt == "league" or not T.valid(CFG.fmt, CFG.size) then
  warn(string.format("[config.tournament] format %q / teams %d not offered: knockout / 16", CFG.fmt, CFG.size))
  CFG.fmt, CFG.size = "knockout", 16
end
CFG.league_size = tonumber(U.config("league.teams", 12)) or 12
if not T.valid("league", CFG.league_size) then
  warn(string.format("[config.league] teams = %s not offered (an even count, %d .. %d): 12 used",
    tostring(CFG.league_size), T.LEAGUE.MIN, T.LEAGUE.MAX))
  CFG.league_size = 12
end
CFG.league_double = U.config("league.double", false) == true
CFG.league_no_national = U.config("league.no_national", false) == true
CFG.scorer_weight = {
  [2] = tonumber(U.config("league.scorer_weight_forward", 1.0)) or 1.0,
  [3] = tonumber(U.config("league.scorer_weight_midfielder", 0.45)) or 0.45,
}
V.LEAGUE_ROWS = floor(tonumber(U.config("league.rows_per_page", V.LEAGUE_ROWS)) or V.LEAGUE_ROWS)
if V.LEAGUE_ROWS < 4 or V.LEAGUE_ROWS > V.LEAGUE_ROWS_MAX then
  warn(string.format("[config.league] rows_per_page = %d out of 4..%d: 12 used", V.LEAGUE_ROWS, V.LEAGUE_ROWS_MAX))
  V.LEAGUE_ROWS = 12
end

T.walkover_goals = CFG.walkover_goals

-- the format's number in the commands (0 knockout, 1 groups, 2 league) and back (-1 / unknown = nil)
local function fmt_id(fmt)
  return T.FORMAT_IDS[fmt] or 0
end
local function fmt_name(n)
  return T.FORMAT_OF[U.int(n, -1)]
end
info(string.format("defaults %s / %d teams, seeded %s, seed %s, knockout rulebook %q", CFG.fmt, CFG.size,
  tostring(CFG.seeded), tostring(CFG.seed), CFG.rules))

-- The names the later parts of the Tournament read.
Shared.Catalogue = Catalogue
Shared.MatchResults = MatchResults
Shared.Tn = Tn
Shared.BLOB = BLOB
Shared.LEAGUE_BLOB = LEAGUE_BLOB
Shared.RUN_VERSION = RUN_VERSION
Shared.info = info
Shared.warn = warn
Shared.CFG = CFG
Shared.fmt_id = fmt_id
Shared.fmt_name = fmt_name
