--- Advanced: Library of the match EXP rules ([[VRFW.Match.Exp]], docs/framework/match-exp.md): which rule a match
--- uses and the EXP each player gets from it, without game memory, so the game's result hook and an offline run
--- compute the same EXP.
local M = {}

local Curve = VRFW.curve
local Difficulty = VRFW.match.difficulty
local Rank = VRFW.match.rank

--- Advanced: The most EXP a rule writes up to the level cap (the result entry is a u32 the game reads signed).
M.EXP_MAX_TO_CAP = 0x7FFFFFFF

local RULES = nil   -- the declarations in load order, compiled
local RANKS = nil   -- the match ranks, best first

local function info(text) VRFW.log("match_exp: " .. text) end
local function warn(text) VRFW.warn("match_exp: " .. text) end

-- a name glob (`*` any run, `?` one character) as an anchored Lua pattern
local function glob_pattern(g)
  local out = g:gsub("[%^%$%(%)%%%.%[%]%+%-]", "%%%0"):gsub("%*", ".*"):gsub("%?", ".")
  return "^" .. out .. "$"
end

local function points(xs, ys)
  local out = {}
  for i = 1, math.min(#xs, #ys) do out[#out + 1] = { xs[i], ys[i] } end
  table.sort(out, function(a, b) return a[1] < b[1] end)
  return out
end

--- Advanced: The defaults table of the options files that describes what the game itself does to a match's EXP.
M.DEFAULTS = "match_exp"

local NO_WIN = nil

--- Advanced: The share of a match's base EXP the game pays without a win ([defaults.match_exp] no_win_factor, the
--- later mod wins; reverse engineered, docs/framework/match-exp.md §4). The game applies its own: this is for scripts
--- without a match. nil when no options file declares it.
function M.no_win_factor()
  if NO_WIN ~= nil then return NO_WIN or nil end
  NO_WIN = false
  for _, f in ipairs(VRFW.declarations.defaults(M.DEFAULTS)) do
    local v = tonumber(f.data.no_win_factor)
    if v and v >= 0 then NO_WIN = v end
  end
  if not NO_WIN then warn("[defaults.match_exp] has no no_win_factor") end
  return NO_WIN or nil
end

--- Advanced: The rules of the active mods, in load order (read once).
function M.rules()
  if RULES ~= nil then return RULES end
  RULES = {}
  local schema, why = VRFW.declarations.schema("VRFW.Match.Exp")
  if not schema then
    warn(why .. ": the game's match EXP")
    return RULES
  end
  local decls, skipped = VRFW.declarations.load(schema, warn)
  for _, d in ipairs(decls) do
    local v = d.v
    if #(v.gap or {}) ~= #(v.gap_rates or {}) then
      warn(string.format("%s: gap has %d value(s), gap_rates %d: left out", d.where, #(v.gap or {}), #(v.gap_rates or {})))
    elseif #(v.rank_ids or {}) ~= #(v.rank_rates or {}) then
      warn(string.format("%s: rank_ids has %d value(s), rank_rates %d: left out", d.where, #(v.rank_ids or {}), #(v.rank_rates or {})))
    else
      local r = { key = d.key, games = {}, globs = v.games, difficulties = {}, any_difficulty = #(v.difficulties or {}) == 0 and #(v.difficulty_levels or {}) == 0, level_rows = {},
        until_pieces = VRFW.declarations.ids_of(v.until_cleared_pieces), until_difficulty = v.until_cleared_difficulty or 2,
        levels = v.levels, gap = points(v.gap or {}, v.gap_rates or {}), ranks = {}, no_rank_rate = v.no_rank_rate,
        min_levels = v.min_levels, max_levels = v.max_levels, cap_at_rival = v.cap_at_rival, retail_share = v.retail_share,
        to_level_cap = v.to_level_cap == true, win_only = v.win_only == true }
      for _, g in ipairs(v.games) do r.games[#r.games + 1] = glob_pattern(g) end
      for _, x in ipairs(v.difficulties or {}) do r.difficulties[x] = true end
      for _, x in ipairs(v.difficulty_levels or {}) do r.level_rows[x] = true end
      for i, id in ipairs(v.rank_ids or {}) do r.ranks[id] = v.rank_rates[i] end
      RULES[#RULES + 1] = r
      info(string.format("rule %s: games %s, difficulties %s, %s, %d gap point(s), %d rank rate(s)%s%s",
        d.key, table.concat(v.games, " "), r.any_difficulty and "any" or (table.concat(v.difficulties or {}, "/") .. (#(v.difficulty_levels or {}) > 0
          and " Lv " .. table.concat(v.difficulty_levels, "/") or "")),
        r.to_level_cap and "up to the level cap" or string.format("%d level(s) at rate 1", v.levels),
        #r.gap, #(v.rank_ids or {}), #r.until_pieces > 0 and string.format(", until %d piece(s) cleared at difficulty %d", #r.until_pieces, r.until_difficulty) or "",
        r.win_only and ", wins only" or ""))
    end
  end
  if #RULES == 0 then
    info(string.format("off: no rule (%d declaration(s) left out by `when`): the game's match EXP", skipped or 0))
  end
  return RULES
end

--- Advanced: The first rule for game `name` at difficulty row `difficulty` whose piece condition holds;
--- `cleared(piece, difficulty)` answers whether a Chronicle board piece is cleared (nil = not readable: counted as not
--- cleared, with a warning).
function M.rule_for(name, difficulty, cleared)
  for _, r in ipairs(M.rules()) do
    local hit = false
    for _, p in ipairs(r.games) do
      if name:match(p) then hit = true break end
    end
    if hit and (r.any_difficulty or r.difficulties[difficulty] or r.level_rows[Difficulty.level_of(difficulty) or -1]) then
      local done = false
      for _, piece in ipairs(r.until_pieces) do
        local c = cleared(piece, r.until_difficulty)
        if c == nil then
          warn(string.format("rule %s: the clear of piece %s is not readable: counted as not cleared", r.key, VRFW.ids.hex_text(piece)))
        elseif c then
          done = true
          break
        end
      end
      if not done then return r end
    end
  end
  return nil
end

-- the declared match ranks (every active mod's defaults\match_rank.toml, merged by Id), best first
local function ranks()
  if RANKS ~= nil then return RANKS end
  RANKS = {}
  local by = {}
  for _, f in ipairs(VRFW.declarations.defaults(Rank.DEFAULTS)) do
    local mr = f.data.MatchRank
    if type(mr) == "table" then
      for id, t in pairs(mr) do
        if type(t) == "table" then
          by[id] = by[id] or { id = id }
          for k, x in pairs(t) do by[id][k] = x end
        end
      end
    end
  end
  for _, r in pairs(by) do RANKS[#RANKS + 1] = r end
  table.sort(RANKS, function(a, b) return (tonumber(a.Order) or 0) > (tonumber(b.Order) or 0) end)
  return RANKS
end

--- Advanced: The rank Id of a match (the best declared rank whose conditions hold, the lowest one of an `unranked`
--- match), nil = none.
function M.rank_of(won, f, a, unranked)
  local lowest = nil
  for _, r in ipairs(ranks()) do
    local ok = true
    if r.Won ~= false and not won then ok = false end
    if ok and r.GoalsFor and f < r.GoalsFor then ok = false end
    if ok and r.MaxConceded and a > r.MaxConceded then ok = false end
    if ok and r.GoalDiff and f - a < r.GoalDiff then ok = false end
    if ok and not unranked then return r.id end
    if ok then lowest = r.id end
  end
  return lowest
end

--- Advanced: The rank rate of rule `rule` for rank `rank` (nil = no rank).
function M.rank_rate(rule, rank)
  return (rank and rule.ranks[rank]) or rule.no_rank_rate
end

--- Advanced: The level cap in effect: game_state level.max (the framework's [level] of VRFW.Progression or the game's), else the
--- EXP table's last row.
function M.level_cap(need)
  local ok, v = pcall(VRFW.state.get, "level.max")
  if ok and tonumber(v) and tonumber(v) > 0 then return math.floor(tonumber(v)) end
  local top = 0
  for lv in pairs(need) do
    if lv > top then top = lv end
  end
  return top
end

--- Advanced: The EXP to rise `levels` levels from `level` with `now_exp` inside it, each level's need times `rate`,
--- stopping at `stop_level` (nil = no stop).
function M.exp_to_rise(need, rate, level, now_exp, levels, stop_level)
  local total, lv, have, left = 0, level, now_exp, levels
  while left > 1e-9 do
    if stop_level and lv >= stop_level then break end
    local n = need[lv]
    if not n or n <= 0 then break end
    n = n * rate
    local room = math.max(0, n - have)
    local want = left * n
    if want <= room then
      total = total + want
      break
    end
    total = total + room
    left = left - room / n
    lv, have = lv + 1, 0
  end
  return math.floor(total + 0.5)
end

--- Advanced: The level and the EXP inside it after `exp` more EXP from `level` with `now_exp`, each level's need times
--- `rate`, never past level `cap` (the EXP past it is dropped, as the game drops it).
function M.add_exp(need, rate, level, now_exp, exp, cap)
  local lv, have = level, now_exp + exp
  while lv < cap do
    local n = need[lv]
    if not n or n <= 0 then break end
    n = n * rate
    if have < n then return lv, math.floor(have) end
    have, lv = have - n, lv + 1
  end
  return lv, 0
end

--- Advanced: The EXP rule `rule` gives one player: `p` = { level, exp (inside the level), rate (his rarity's EXP
--- rate), game_exp (the game's own EXP for him), top (the highest game EXP of the team), rival (the rival team's
--- level), rank_rate, cap (the level cap, for a `to_level_cap` rule) }, `exp_max` the most a non-cap rule writes.
--- Answers the EXP and a log line.
function M.player_exp(rule, need, p, exp_max)
  local lv, now = p.level, p.exp
  if rule.to_level_cap then
    local exp = lv >= p.cap and 0 or math.min(M.EXP_MAX_TO_CAP, math.floor(M.exp_to_rise(need, p.rate, lv, now, p.cap + 1, p.cap + 1)))
    return exp, string.format("Lv %d (+%d EXP): up to the level cap Lv %d -> %d EXP (game %d)", lv, now, p.cap, exp, p.game_exp)
  end
  local gap = lv - p.rival
  local levels = rule.levels * Curve.value_at(rule.gap, gap, 1) * p.rank_rate
  levels = math.max(rule.min_levels, math.min(rule.max_levels, levels))
  local share = 1
  if rule.retail_share then share = p.top > 0 and p.game_exp / p.top or 0 end
  local stop = (rule.cap_at_rival and lv < p.rival) and p.rival or nil
  local exp = math.min(exp_max, math.floor(M.exp_to_rise(need, p.rate, lv, now, levels * share, stop)))
  return exp, string.format("Lv %d (+%d EXP, gap %+d): %.2f level(s)%s -> %d EXP (game %d)", lv, now, gap, levels * share,
    stop and string.format(" up to Lv %d", stop) or "", exp, p.game_exp)
end

return M
