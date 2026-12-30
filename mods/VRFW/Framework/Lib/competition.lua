-- Advanced: Competition building blocks: league fixtures, tables, knockout trees, Poisson draws and shoot-outs (docs/framework/competition.md).

local Competition = {}

local floor, exp, min, max = math.floor, math.exp, math.min, math.max

-- the defaults table of the options files that holds the numbers of the strength model (the mods in load order, key by key)
local MODEL_DEFAULTS = "competition_model"
local MODEL_KEYS = {
  "goals", "strength_weight", "goal_mean_min", "goal_mean_max", "goal_draw_cap", "extra_time_divisor",
  "penalty_score", "penalty_kicks", "penalty_tilt_divisor", "penalty_tilt_max", "shootout_round_cap", "home_advantage",
}

--- Advanced: The fixtures of a league between `teams`.
function Competition.round_robin(teams, opts)
  opts = type(opts) == "table" and opts or {}
  local list = {}
  for i, t in ipairs(teams or {}) do
    list[i] = t
  end
  if #list % 2 == 1 then
    list[#list + 1] = 0
  end
  local n = #list
  local turn = opts.rotate == "left" and 1 or -1
  local days = {}
  for r = 1, n - 1 do
    local line = { list[1] }
    for i = 1, n - 1 do
      line[i + 1] = list[(i - 1 + turn * (r - 1)) % (n - 1) + 2]
    end
    local day = {}
    for i = 1, n / 2 do
      local a, b = line[i], line[n + 1 - i]
      if (i == 1 and r % 2 == 0) or (i > 1 and i % 2 == 0) then
        a, b = b, a
      end
      if a ~= 0 and b ~= 0 then
        day[#day + 1] = { a, b }
      end
    end
    days[#days + 1] = day
  end
  if opts.double then
    local first = #days
    for r = 1, first do
      local day = {}
      for _, m in ipairs(days[r]) do
        day[#day + 1] = { m[2], m[1] }
      end
      days[#days + 1] = day
    end
  end
  return days
end

local DEFAULT_POINTS = { win = 3, draw = 1, loss = 0 }
local DEFAULT_TIEBREAKS = { "points", "goal_diff", "goals_for", "order" }

-- Adds the points of a match that ended `goals_home`-`goals_away` to both rows.
local function add_points(home, away, goals_home, goals_away, points)
  if goals_home > goals_away then
    home.points, away.points = home.points + points.win, away.points + points.loss
  elseif goals_home < goals_away then
    away.points, home.points = away.points + points.win, home.points + points.loss
  else
    home.points, away.points = home.points + points.draw, away.points + points.draw
  end
end

-- The matches between the teams of `rows` only: team -> { points, goal_diff }.
local function mini_table(rows, results, points)
  local by = {}
  for _, row in ipairs(rows) do
    by[row.team] = { points = 0, goal_diff = 0 }
  end
  for _, r in ipairs(results) do
    local home, away = by[r[1]], by[r[2]]
    if home and away then
      local goals_home, goals_away = tonumber(r[3]) or 0, tonumber(r[4]) or 0
      home.goal_diff, away.goal_diff = home.goal_diff + goals_home - goals_away, away.goal_diff + goals_away - goals_home
      add_points(home, away, goals_home, goals_away, points)
    end
  end
  return by
end

-- How two numbers rank: true or false when one is better (higher unless `lower_first`), nil when level.
local function ranks(x, y, lower_first)
  if x == y then
    return nil
  end
  return (x > y) ~= (lower_first == true)
end

-- The comparison of tiebreak `key` among `rows`, all level on the tiebreaks before it: (x, y) -> true, false or nil (level).
local function comparison(key, rows, table_of)
  if type(key) == "function" then
    return key
  elseif key == "head_to_head" then
    local mini = mini_table(rows, table_of.results, table_of.points)
    return function(x, y)
      local a, b = mini[x.team], mini[y.team]
      local better = ranks(a.points, b.points)
      if better == nil then
        better = ranks(a.goal_diff, b.goal_diff)
      end
      return better
    end
  elseif key == "lot" then
    return function(x, y) return ranks(table_of.lot[x.team] or 0, table_of.lot[y.team] or 0, true) end
  end
  return function(x, y) return ranks(x[key], y[key], key == "order") end
end

-- Appends `rows` to `out` ranked by the tiebreaks from number `first` on: the rows a tiebreak leaves level go on together
-- to the next one.
local function rank(rows, first, table_of, out)
  local key = table_of.tiebreaks[first]
  if #rows < 2 or key == nil then
    for _, row in ipairs(rows) do
      out[#out + 1] = row
    end
    return
  end
  local better = comparison(key, rows, table_of)
  table.sort(rows, function(x, y)
    local answer = better(x, y)
    if answer == nil then
      return x.order < y.order
    end
    return answer
  end)
  local level = { rows[1] }
  for i = 2, #rows do
    if better(rows[i - 1], rows[i]) ~= nil then
      rank(level, first + 1, table_of, out)
      level = {}
    end
    level[#level + 1] = rows[i]
  end
  rank(level, first + 1, table_of, out)
end

--- Advanced: The table of `teams` after `results`.
function Competition.standings(teams, results, opts)
  opts = type(opts) == "table" and opts or {}
  local points = opts.points or DEFAULT_POINTS
  results = results or {}
  local rows, by = {}, {}
  for i, t in ipairs(teams or {}) do
    rows[i] = { team = t, played = 0, won = 0, drawn = 0, lost = 0, goals_for = 0, goals_against = 0, goal_diff = 0,
      points = 0, order = i }
    by[t] = rows[i]
  end
  for _, r in ipairs(results) do
    local h, a = by[r[1]], by[r[2]]
    local hg, ag = tonumber(r[3]) or 0, tonumber(r[4]) or 0
    if h and a then
      h.played, a.played = h.played + 1, a.played + 1
      h.goals_for, h.goals_against = h.goals_for + hg, h.goals_against + ag
      a.goals_for, a.goals_against = a.goals_for + ag, a.goals_against + hg
      if hg > ag then
        h.won, a.lost = h.won + 1, a.lost + 1
      elseif hg < ag then
        a.won, h.lost = a.won + 1, h.lost + 1
      else
        h.drawn, a.drawn = h.drawn + 1, a.drawn + 1
      end
      add_points(h, a, hg, ag, points)
    end
  end
  for _, x in ipairs(rows) do
    x.goal_diff = x.goals_for - x.goals_against
  end
  local ranked = {}
  rank(rows, 1, { tiebreaks = opts.tiebreaks or DEFAULT_TIEBREAKS, lot = opts.lot or {}, results = results, points = points },
    ranked)
  return ranked
end

--- Advanced: a goal count drawn from a Poisson law of mean `mean` with the caller's uniform numbers, at most cap + 1 draws
function Competition.poisson(uniform, mean, cap)
  local limit, k, p = exp(-mean), 0, 1
  repeat
    k = k + 1
    p = p * uniform()
  until p <= limit or k > cap
  return k - 1
end

--- Advanced: a penalty shoot-out with the caller's uniform numbers: side a scores with chance qa, side b with qb, `kicks` each, then sudden death up to `cap` rounds; still level after `cap` rounds gives side a one more
function Competition.shootout(uniform, qa, qb, kicks, cap)
  local a, b = 0, 0
  for i = 1, cap do
    if uniform() < qa then
      a = a + 1
    end
    if uniform() < qb then
      b = b + 1
    end
    if i >= kicks and a ~= b then
      break
    end
  end
  if a == b then
    a = a + 1
  end
  return a, b
end

--- Advanced: True when `n` is a power of two of at least 2.
function Competition.is_power_of_two(n)
  if type(n) ~= "number" or n < 2 or n ~= floor(n) then
    return false
  end
  while n % 2 == 0 do
    n = n / 2
  end
  return n == 1
end

--- Advanced: the standard seed order of n leaves (n a power of two, 1 = the best seed): 1, n/2 + 1, ...
function Competition.seed_order(n)
  local order = { 1 }
  while #order < n do
    local m = #order * 2
    local next_order = {}
    for _, s in ipairs(order) do
      next_order[#next_order + 1] = s
      next_order[#next_order + 1] = m + 1 - s
    end
    order = next_order
  end
  return order
end

--- Internal: the next round of a knockout: the winners of matches 1-2, 3-4, ...
function Competition.next_round(winners, seed)
  seed = seed or {}
  local out = {}
  for i = 1, #winners - 1, 2 do
    local a, b = winners[i], winners[i + 1]
    if (seed[b] or 999) < (seed[a] or 999) then
      a, b = b, a
    end
    out[#out + 1] = { a, b }
  end
  return out
end

--- Advanced: The knockout tree as the bracket screen draws it.
function Competition.bracket_view(bracket)
  local R = bracket.rounds
  local next_from = tonumber(bracket.next_from)
  local v = { kind = "tree", rounds = R, leaves = {}, matches = {}, champion = bracket.champion or 0 }
  if next_from then
    v.next = 0
  end
  -- the tree's entrants as leaf indexes (0 = not known yet)
  local at = {}
  for i = 1, #bracket.leaves do
    local leaf = bracket.leaves[i]
    local team, me
    if type(leaf) == "table" then
      team, me = leaf.team or 0, leaf.me
    else
      team = leaf or 0
    end
    if me == nil then
      me = team ~= 0 and team == bracket.me
    end
    v.leaves[i] = { team = team, me = me == true, out = false, won = 0 }
    at[i] = team ~= 0 and i or 0
  end
  local function team_of(i)
    return i ~= 0 and v.leaves[i].team or 0
  end
  for r = 1, R do
    local row, winners = {}, {}
    for t = 1, #at / 2 do
      local a, b = at[2 * t - 1], at[2 * t]
      local ta, tb = team_of(a), team_of(b)
      local m = bracket.match(r, t, ta, tb)
      local w = 0
      if m then
        row[t] = { w = m.w or 0, score = m.score or false }
        w = m.w or 0
      else
        row[t] = { w = 0, score = false }
      end
      local won = w == 1 and a or (w == 2 and b or 0)
      local lost = w == 1 and b or (w == 2 and a or 0)
      if won ~= 0 then
        v.leaves[won].won = v.leaves[won].won + 1
      end
      if lost ~= 0 then
        v.leaves[lost].out = true
      end
      if next_from and r >= next_from and m == nil and ta ~= 0 and tb ~= 0 then
        if v.leaves[a].me then
          v.next = tb
        elseif v.leaves[b].me then
          v.next = ta
        end
      end
      winners[t] = won
    end
    v.matches[r], at = row, winners
  end
  return v
end

--- Advanced: The numbers of the strength model: `[defaults.competition_model]` of the active mods' options files with the numbers of `overrides` on top; nil and the missing key when a number is not declared.
function Competition.model(overrides)
  local model = {}
  for _, file in ipairs(VRFW.declarations.defaults(MODEL_DEFAULTS)) do
    for _, key in ipairs(MODEL_KEYS) do
      if type(file.data[key]) == "number" then model[key] = file.data[key] end
    end
  end
  for _, key in ipairs(MODEL_KEYS) do
    if type(overrides) == "table" and type(overrides[key]) == "number" then model[key] = overrides[key] end
    if model[key] == nil then return nil, key end
  end
  return model
end

--- Advanced: A penalty shoot-out between two team strengths with `model` (Competition.model) and the caller's uniform numbers: the stronger side's chance grows with the gap. Answers penalties a, penalties b (never level).
function Competition.penalties(model, uniform, strength_a, strength_b)
  local gap = (strength_a - strength_b) * model.strength_weight
  local tilt = min(model.penalty_tilt_max, max(-model.penalty_tilt_max, gap / model.penalty_tilt_divisor))
  return Competition.shootout(uniform, model.penalty_score + tilt, model.penalty_score - tilt, model.penalty_kicks, model.shootout_round_cap)
end

-- [config.debug] win_simulated: the player's own simulated matches always end in a win (a test setting)
local WIN_SIMULATED = "debug.win_simulated"

-- The goals of a match the player's side (1 or 2) wins: the drawn ones when it won already, else one more than the rival's.
local function won_by(own, goals_a, goals_b)
  if own == 1 then return max(goals_a, goals_b + 1), goals_b end
  return goals_a, max(goals_b, goals_a + 1)
end

--- Advanced: An unplayed match between two team strengths with `model` (Competition.model) and the caller's uniform numbers: Poisson goals from the strength gap; `knockout` adds extra time and a shoot-out while level; `a_at_home` multiplies side a's mean goals by `model.home_advantage` (nil = a neutral ground); `own` = the player's side (1, 2, nil = not his match), which the debug setting `debug.win_simulated` makes the winner. Answers goals a, goals b, penalties a, penalties b, extra time played, winner (1, 2, 0 = drawn).
function Competition.simulate(model, uniform, strength_a, strength_b, knockout, a_at_home, own)
  local gap = (strength_a - strength_b) * model.strength_weight
  local home = a_at_home and model.home_advantage or 1
  local mean_a = min(model.goal_mean_max, max(model.goal_mean_min, model.goals * exp(gap / 2) * home))
  local mean_b = min(model.goal_mean_max, max(model.goal_mean_min, model.goals * exp(-gap / 2)))
  local goals_a = Competition.poisson(uniform, mean_a, model.goal_draw_cap)
  local goals_b = Competition.poisson(uniform, mean_b, model.goal_draw_cap)
  local penalties_a, penalties_b, extra_time = 0, 0, false
  if knockout and goals_a == goals_b then
    extra_time = true
    goals_a = goals_a + Competition.poisson(uniform, mean_a / model.extra_time_divisor, model.goal_draw_cap)
    goals_b = goals_b + Competition.poisson(uniform, mean_b / model.extra_time_divisor, model.goal_draw_cap)
    if goals_a == goals_b then
      penalties_a, penalties_b = Competition.penalties(model, uniform, strength_a, strength_b)
    end
  end
  local winner = 0
  if goals_a > goals_b or (goals_a == goals_b and penalties_a > penalties_b) then
    winner = 1
  elseif goals_b > goals_a or (goals_a == goals_b and penalties_b > penalties_a) then
    winner = 2
  end
  if own and winner ~= own and VRFW.config(WIN_SIMULATED, false, nil, nil, "VRFW") then
    goals_a, goals_b = won_by(own, goals_a, goals_b)
    penalties_a, penalties_b, winner = 0, 0, own
  end
  return goals_a, goals_b, penalties_a, penalties_b, extra_time, winner
end

return Competition
