-- Victory Road Deluxe, Battle Bay part: the Tournament's rules over the framework's competition run (VRFW.competition.run):
-- the offered formats and sizes and the match model.
local Competition = VRFW.competition
local Run = Competition.run

local T = {}

local floor = math.floor

T.round_robin = Run.round_robin

T.FORMATS = { knockout = true, groups = true, league = true }
T.FORMAT_IDS = { knockout = 0, groups = 1, league = 2 }
T.FORMAT_OF = { [0] = "knockout", [1] = "groups", [2] = "league" }
T.LEAGUE = { MIN = 4, MAX = 36, STEP = 2 }
T.MIN_SIZE, T.MAX_SIZE, T.MIN_GROUPS_SIZE = 4, 64, 8

-- What a walkover needs to know, given by the parts that can tell it: whether a team is no team of the game now (its mod
-- was removed; opponents.lua) and the goals of a walkover (setup.lua).
T.team_gone = function() return false end
T.walkover_goals = 3

-- The start values of the options panel when the part's options name none.
T.DEFAULTS = {
  fmt = "knockout",
  size = 16,
  seeded = true,        -- seeds kept apart in the knockout tree / one per group (pots)
}

-- n is a power of two in MIN_SIZE ..
local function isize(n)
  if type(n) ~= "number" or n < T.MIN_SIZE or n > T.MAX_SIZE or n ~= floor(n) then
    return false
  end
  return Competition.is_power_of_two(n)
end
T.is_size = isize

T.player_matches = Run.player_matches
T.run_matches = Run.run_matches

T.MAX_PLAYER_MATCHES = math.max(T.player_matches("knockout", T.MAX_SIZE), T.player_matches("groups", T.MAX_SIZE))

local function league_size(n)
  local L = T.LEAGUE
  return type(n) == "number" and n == floor(n) and n >= L.MIN and n <= L.MAX and (n - L.MIN) % L.STEP == 0
    and n % 2 == 0
end

function T.valid(fmt, size)
  if fmt == "league" then
    return league_size(size)
  end
  return T.FORMATS[fmt] == true and isize(size) and (fmt ~= "groups" or size >= T.MIN_GROUPS_SIZE)
    and T.player_matches(fmt, size) <= T.MAX_PLAYER_MATCHES
end

function T.sizes(fmt, cap)
  local out = {}
  if fmt == "league" then
    for n = T.LEAGUE.MIN, T.LEAGUE.MAX, T.LEAGUE.STEP do
      if T.valid(fmt, n) and (cap == nil or n <= cap) then
        out[#out + 1] = n
      end
    end
    return out
  end
  local n = T.MIN_SIZE
  while n <= T.MAX_SIZE do
    if T.valid(fmt, n) and (cap == nil or n <= cap) then
      out[#out + 1] = n
    end
    n = n * 2
  end
  return out
end

-- A uniform number from 0 (included) to 1 (excluded) from the run's generator (31 bits, as every saved run drew it).
local function unit(r)
  return r:below(2147483648) / 2147483648
end

T.seed_order = Competition.seed_order
T.league_schedule = Run.league_schedule

-- The Tournament's match model: VRFW's strength model (`model` = VRFW.competition.model) between entrants a and b, its
-- draws from the run's generator; the winner as an entrant (0 = drawn).
-- A side whose team is no team of the game now loses by the walkover score (both gone: played as any match).
function T.simulate(run, model, r, a, b, ko)
  local gone_a, gone_b = T.team_gone(run.teams[a]), T.team_gone(run.teams[b])
  if gone_a ~= gone_b then
    return gone_a and 0 or T.walkover_goals, gone_b and 0 or T.walkover_goals, 0, 0, false, gone_a and b or a
  end
  local own = (a == run.player and 1) or (b == run.player and 2) or nil
  local ga, gb, pa, pb, et, side = Competition.simulate(model, function()
    return unit(r)
  end, run.str[a] or 0, run.str[b] or 0, ko, nil, own)
  local w = (side == 1 and a) or (side == 2 and b) or 0
  return ga, gb, pa, pb, et, w
end

-- The run rules of the Tournament: the caller's generator and the strength model `model`.
local function rules(model, mk)
  return {
    rng = mk,
    simulate = function(run, r, a, b, ko)
      return T.simulate(run, model, r, a, b, ko)
    end,
  }
end

-- a new run.
function T.new(opts)
  if not T.valid(opts.fmt, opts.size) then
    return nil, "format " .. tostring(opts.fmt) .. " / " .. tostring(opts.size) .. " teams is not offered"
  end
  return Run.new(opts, { rng = opts.mk })
end

T.match = Run.match
T.table = Run.table
T.pending = Run.pending
T.opponent = Run.opponent
T.open_matches = Run.open_matches
T.record_open = Run.record_open

function T.record(run, model, mk, gf, ga, pf, pa, et, outcome)
  return Run.record(run, rules(model, mk), gf, ga, pf, pa, et, outcome)
end

function T.sim_player(run, model, mk)
  return Run.sim_player(run, rules(model, mk))
end

function T.sim_step(run, model, mk)
  return Run.sim_step(run, rules(model, mk))
end

T.champion = Run.champion
T.ko_rounds = Run.ko_rounds
T.round_from_end = Run.round_from_end

return T
