-- vrfw: budget = 5000000, memory_kb = 65536, allow = ["save", "flags"], after = "battle_bay_tournament.lua"
-- The daily challenge: the day's team and rivals drawn from the day (the same for every player), its run played on the
-- Campaign's fields (lent and given back) and the day's best result kept in the save slot
-- Victory Road Deluxe, Battle Bay part: the daily challenge of the Estadio BB. Each UTC day draws one player team and its
-- rivals from the Battle Bay teams (the same draw for every player: VRFW.daily.seed of the day); a run plays them in order
-- on the Campaign's fields (lent and given back, lib/battle_bay/campaign_block), a lost match is played again, and the day
-- keeps its best result. The screens are the graft victoryroaddeluxe_battle_bay_daily_challenge, which asks through the
-- commands of Features/battle_bay_daily_challenge.toml.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}

local Block = require "lib/battle_bay/campaign_block"
local Grid = require "lib/battle_bay/grid"

local info, warn = VRFW.logger("VictoryRoadDeluxe.BattleBayDailyChallenge")

-- The day's record in the save slot, and the Campaign's fields kept while a run's match borrows them (one of
-- Block.LENT_DOCUMENTS).
local RECORD_DOCUMENT = "battle_bay_daily_challenge.json"
local LENT_DOCUMENT = "battle_bay_daily_campaign.json"
local RECORD_VERSION = 1

-- The text key the photo's plate shows when a run is completed (Texts/battle_bay_daily_challenge.toml).
local TROPHY_NAME = "VictoryRoadDeluxe.battle_bay_daily_challenge_daily"

-- The bounds of the options (options.toml [config.daily_challenge]).
local MOST_MATCHES = 3
local LOWEST_DIFFICULTY, HIGHEST_DIFFICULTY = 1, 4
local DEFAULT_DIFFICULTY = 2

local function whole(v, default)
  v = tonumber(v)
  if v == nil then
    return default
  end
  return math.floor(v)
end

local function option(key, default)
  local v = VRFW.config("daily_challenge." .. key)
  if v == nil then
    return default
  end
  return v
end

-- A whole-number option inside lo..hi (the default, with a warning, outside it).
local function bounded_option(key, default, lo, hi)
  local v = whole(option(key, default), default)
  if v < lo or v > hi then
    warn(string.format("options [config.daily_challenge] %s = %d out of %d..%d: %d used", key, v, lo, hi, default))
    return default
  end
  return v
end

local function settings()
  local pool = option("pool", {})
  pool = type(pool) == "table" and pool or {}
  local s = {
    rule = { salt = tostring(option("salt", "VictoryRoadDeluxe.BattleBayDailyChallenge")),
      version = bounded_option("version", 1, 1, 1000000) },
    matches = bounded_option("matches", MOST_MATCHES, 1, MOST_MATCHES),
    keep_days = bounded_option("keep_days", 60, 1, 3650),
    keys = type(pool.team_keys) == "table" and pool.team_keys or {},
    difficulty = {},
  }
  local listed = option("difficulty", {})
  listed = type(listed) == "table" and listed or {}
  for match = 1, s.matches do
    local v = whole(listed[match] or listed[#listed], DEFAULT_DIFFICULTY)
    if v < LOWEST_DIFFICULTY or v > HIGHEST_DIFFICULTY then
      v = DEFAULT_DIFFICULTY
    end
    s.difficulty[match] = v
  end
  return s
end

-- A team key glob (`*` any run of characters, `?` one character) as a Lua pattern.
local function glob_pattern(glob)
  local p = tostring(glob):gsub("[%^%$%(%)%%%.%[%]%+%-]", "%%%0"):gsub("%*", ".*"):gsub("%?", ".")
  return "^" .. p .. "$"
end

local function key_matches(key, patterns)
  if #patterns == 0 then
    return true
  end
  for _, p in ipairs(patterns) do
    if key:match(p) then
      return true
    end
  end
  return false
end

-- The candidates: the team table rows on the Battle Bay grid whose key matches the options' globs, in key order, one per
-- team name.
local function candidates(s)
  local rows, why = VRFW.catalogue.pool({})
  if not rows then
    return nil, "team table not readable (" .. tostring(why) .. ")"
  end
  local enjoy, enjoy_why = Grid.enjoy_rows()
  if not enjoy then
    return nil, enjoy_why
  end
  local on_grid = {}
  for _, r in ipairs(enjoy) do
    on_grid[VRFW.ids.unsigned(r.team)] = true
  end
  local patterns = {}
  for _, k in ipairs(s.keys) do
    patterns[#patterns + 1] = glob_pattern(k)
  end
  local out = {}
  for _, r in ipairs(rows) do
    local id = VRFW.ids.unsigned(r.id or r[1] or 0)
    local key = tostring(r.key or r[2] or "")
    if id ~= 0 and key ~= "" and on_grid[id] and key_matches(key, patterns) then
      out[#out + 1] = { team = id, key = key, name = VRFW.ids.unsigned(r.name_text or r[4] or 0) }
    end
  end
  table.sort(out, function(a, b)
    if a.key ~= b.key then
      return a.key < b.key
    end
    return a.team < b.team
  end)
  local seen, unique = {}, {}
  for _, c in ipairs(out) do
    local name = c.name ~= 0 and c.name or c.team
    if not seen[name] then
      seen[name] = true
      unique[#unique + 1] = c
    end
  end
  return unique
end

-- The plan of `date` (YYYYMMDD): the player team, the rivals in order and each match's difficulty; nil, why when the pool
-- cannot fill it. Drawn once per session.
local plans = {}
local function plan_of(date)
  date = whole(date, 0)
  if date < 19700101 or date > 99991231 then
    return nil, "date"
  end
  if plans[date] then
    return plans[date]
  end
  local s = settings()
  local pool, why = candidates(s)
  if not pool then
    return nil, why
  end
  local picks, pick_why = VRFW.random(VRFW.daily.seed(s.rule, date)):sample(pool, s.matches + 1)
  if not picks then
    return nil, string.format("pool of %d team(s), %d needed (%s)", #pool, s.matches + 1, tostring(pick_why))
  end
  local p = { date = date, team = picks[1].team, rivals = {}, difficulty = s.difficulty, matches = s.matches }
  local keys = { picks[1].key }
  for i = 2, #picks do
    p.rivals[#p.rivals + 1] = picks[i].team
    keys[#keys + 1] = picks[i].key
  end
  plans[date] = p
  info(string.format("%d: pool %d teams, salt %q version %d: team %s, rivals %s", date, #pool, s.rule.salt,
    s.rule.version, keys[1], table.concat(keys, ", ", 2)))
  return p
end

local RECORD = VRFW.save.doc.new(RECORD_DOCUMENT, {
  aside = false,
  log = "VictoryRoadDeluxe.BattleBayDailyChallenge",
  default = function() return { v = RECORD_VERSION, days = {} } end,
  decode = function(doc)
    if doc.v ~= RECORD_VERSION then return nil, "unreadable: a new record" end
    doc.days = type(doc.days) == "table" and doc.days or {}
    return doc
  end,
})

local function record()
  return (RECORD:get())
end

-- Keeps the newest `keep` days.
local function prune(doc, keep)
  local keys = {}
  for k in pairs(doc.days) do
    keys[#keys + 1] = k
  end
  table.sort(keys)
  for i = 1, #keys - keep do
    doc.days[keys[i]] = nil
  end
end

local function save()
  local doc = record()
  prune(doc, settings().keep_days)
  local ok, why = RECORD:put(doc, nil, true)
  if not ok then
    warn(RECORD_DOCUMENT .. " not written: " .. tostring(why))
  end
end

local function day_of(doc, date)
  local key = tostring(date)
  local d = doc.days[key]
  if type(d) ~= "table" then
    d = { done = false, best = { won = 0, gf = 0, ga = 0 }, attempts = 0 }
    doc.days[key] = d
  end
  return d
end

-- The run of the plan's day (a new one when the kept run is of another day or team).
local function run_of(doc, p)
  local r = doc.run
  if type(r) ~= "table" or r.date ~= p.date or r.team ~= p.team then
    r = { date = p.date, team = p.team, k = 0, results = {}, loaded = false }
    doc.run = r
  end
  return r
end

local function totals(results)
  local gf, ga = 0, 0
  for _, m in ipairs(results) do
    gf, ga = gf + (m.gf or 0), ga + (m.ga or 0)
  end
  return gf, ga
end

-- More matches won, then more goals scored, then fewer conceded.
local function better(won, gf, ga, best)
  if won ~= best.won then
    return won > best.won
  end
  if gf ~= best.gf then
    return gf > best.gf
  end
  return ga < best.ga
end

-- Writes a played match into the run and the day; answers "won", "completed" or "lost".
local function record_match(doc, r, res)
  local p = plan_of(r.date)
  local matches = p and p.matches or (#r.results + 1)
  local d = day_of(doc, r.date)
  local event
  if res.outcome == "win" then
    r.results[#r.results + 1] = { gf = res.gf, ga = res.ga }
    r.k = r.k + 1
    local gf, ga = totals(r.results)
    if better(r.k, gf, ga, d.best) then
      d.best = { won = r.k, gf = gf, ga = ga }
    end
    if r.k >= matches then
      d.done = true
      event = "completed"
    else
      event = "won"
    end
  else
    event = "lost"
  end
  r.last = { event = event, gf = res.gf, ga = res.ga, k = r.k }
  save()
  info(string.format("%d: %s %d-%d; run %d/%d, best %d won (%d-%d)%s", r.date, tostring(res.outcome), res.gf, res.ga,
    r.k, matches, d.best.won, d.best.gf, d.best.ga, d.done and ", day done" or ""))
  return event
end

-- Whether the match being played is the run's match (this script's own flag: only it reads it).
local run_match_live = false

VRFW.on("match:start", function()
  run_match_live = false
  local r = record().run
  if type(r) == "table" and r.loaded then
    local b = Block.read()
    run_match_live = b ~= nil and b.player == r.team and b.index == r.k
  end
  return nil
end)

VRFW.on("script:signal:VRFW.match_result", function()
  if not run_match_live then
    return nil
  end
  run_match_live = false
  local last = VRFW.match.results.last()
  local doc = record()
  local r = doc.run
  if type(last) ~= "table" or type(r) ~= "table" or not r.loaded then
    return nil
  end
  r.seen = true
  local event = record_match(doc, r, { gf = whole(last.score_for, 0), ga = whole(last.score_against, 0),
    outcome = last.outcome })
  if event == "completed" then
    pcall(VRFW.state.set, "VRFW.trophy.name", TROPHY_NAME)
    local sent, why = pcall(VRFW.signal, "VRFW.trophy")
    if not sent then
      warn("the daily challenge was completed, but the signal VRFW.trophy was not sent: " .. tostring(why))
    end
  end
  return nil
end)

-- The slot's record is read here, at the slot load, not at the first match start of the slot (5.9 ms of the match
-- start's 21.1 ms in the owner log of 2026-11-29: `[budget] over budget: match start`).
VRFW.on("save:slot_load", function()
  RECORD:forget()
  run_match_live = false
  record()
  return nil
end)

-- (date) -> the day's plan and run for the screens: team, rivals, matches, k (matches won), results, loaded, done, best,
-- attempts, last; { ok = false, why } when the day cannot be planned.
function VictoryRoadDeluxe.BattleBayDailyInfo(date)
  local p, why = plan_of(date)
  if not p then
    return { ok = false, why = tostring(why) }
  end
  local doc = record()
  local r = run_of(doc, p)
  local d = day_of(doc, p.date)
  return {
    ok = true, date = p.date, team = p.team, rivals = p.rivals, matches = p.matches, k = r.k, results = r.results,
    loaded = r.loaded == true, done = d.done == true, best = d.best, attempts = d.attempts or 0, last = r.last,
  }
end

-- -> true while a run's match holds the Campaign's fields (the Campaign end window sends the player back to the top menu).
function VictoryRoadDeluxe.BattleBayDailyLoaded()
  local r = record().run
  return type(r) == "table" and r.loaded == true
end

-- (date) -> { ok, k }: the run's next match written over the Campaign's fields (kept in LENT_DOCUMENT first); a completed
-- run starts again.
function VictoryRoadDeluxe.BattleBayDailyPrepare(date)
  local p, why = plan_of(date)
  if not p then
    return { ok = false, why = tostring(why) }
  end
  local doc = record()
  local r = run_of(doc, p)
  if r.k >= p.matches then
    r.k, r.results = 0, {}
    info(string.format("%d: the run starts again", p.date))
  end
  if not r.loaded and not Block.snapshot(LENT_DOCUMENT) then
    return { ok = false, why = "snapshot" }
  end
  local difficulty = p.difficulty[r.k + 1] or DEFAULT_DIFFICULTY
  if not Block.write(0, difficulty, p.team, p.rivals, r.k) then
    Block.restore(LENT_DOCUMENT)
    return { ok = false, why = "block" }
  end
  r.loaded, r.seen, r.last = true, nil, nil
  local d = day_of(doc, p.date)
  d.attempts = (d.attempts or 0) + 1
  save()
  info(string.format("%d: match %d/%d, team %s vs %s, difficulty %d (the Campaign's fields lent)", p.date, r.k + 1,
    p.matches, VRFW.ids.hex_text(p.team), VRFW.ids.hex_text(p.rivals[r.k + 1]), difficulty))
  return { ok = true, k = r.k }
end

-- -> true: the run's match is not played (its request failed); the Campaign's fields come back.
function VictoryRoadDeluxe.BattleBayDailyUnload()
  local doc = record()
  if type(doc.run) == "table" then
    doc.run.loaded = false
    save()
  end
  Block.restore(LENT_DOCUMENT)
  return true
end

-- -> { event, gf, ga, k }: back on the top menu, the Campaign's fields come back; a match whose result signal was not
-- seen is recorded from the fields it left (a win moved the match index on).
function VictoryRoadDeluxe.BattleBayDailySync()
  local doc = record()
  local r = doc.run
  if type(r) ~= "table" or not r.loaded then
    if Block.has_snapshot(LENT_DOCUMENT) then
      Block.restore(LENT_DOCUMENT)
    end
    return { event = "none" }
  end
  local b = Block.read()
  local seen = r.seen == true
  r.loaded, r.seen = false, nil
  Block.restore(LENT_DOCUMENT)
  if seen and type(r.last) == "table" then
    save()
    return { event = r.last.event, gf = r.last.gf, ga = r.last.ga, k = r.k }
  end
  local touched = b ~= nil and (b.player ~= r.team or b.index ~= r.k or (b.rivals[1] or 0) == 0)
  if not touched then
    save()
    info("the lent fields were not played (a cancelled load or a restart): nothing recorded")
    return { event = "none" }
  end
  local won = b.player == r.team and b.index == r.k + 1
  warn("no VRFW.match_result seen: the outcome taken from the Campaign's fields (" .. (won and "win" or "loss") .. ")")
  local event = record_match(doc, r, { gf = 0, ga = 0, outcome = won and "win" or "loss" })
  return { event = event, gf = 0, ga = 0, k = r.k }
end
