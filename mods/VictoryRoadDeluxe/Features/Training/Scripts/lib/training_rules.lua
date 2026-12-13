--- Library: the training rules: how a player's free points move between his base stats (pure Lua, no game reads).

local Stats = VRFW.character.stats
local INDEX = Stats.INDEX

local M = {}

--- The stats a training changes, in engine order (speed is the game's retired stat: never trained).
M.COUNT = INDEX.luck + 1
M.SPEED, M.LUCK = INDEX.speed, INDEX.luck
--- The stats the game stores trained points for (0 to luck - 1); luck's training lives in the mod's save file.
M.GAME_STATS = INDEX.luck

--- The rules a config may name: "trade" (a raise drains a partner, a drop stops at the base), "pool" (one shared pool), "pairs" (a raise drains a partner, bonuses count against the top).
M.RULES = { trade = true, pool = true, pairs = true }

-- Returns the position code (1-4) of a position name of the config (GK, FW, MF, DF), or nil.
local function position_code(name)
  for code, key in pairs(VRFW.rivals.POSITION_KEY) do
    if key == name then return code end
  end
  return nil
end

-- Returns { [position code] = { { a, b }, ... } } from the config's [training.pairs], or nil and the reason.
local function read_pairs(list)
  if type(list) ~= "table" then return nil, "[config.training.pairs] is missing" end
  local out = {}
  for name, rows in pairs(list) do
    local code = position_code(name)
    if not code then return nil, string.format("[config.training.pairs] %s is not a position (GK, FW, MF or DF)", tostring(name)) end
    out[code] = {}
    for _, row in ipairs(type(rows) == "table" and rows or {}) do
      local a, b = INDEX[type(row) == "table" and row[1] or nil], INDEX[type(row) == "table" and row[2] or nil]
      if a == nil or b == nil or a == M.SPEED or b == M.SPEED or a == b then
        return nil, string.format("[config.training.pairs] %s: %s is not a pair of two trainable stats", name, VRFW.json.encode(row))
      end
      out[code][#out[code] + 1] = { a, b }
    end
  end
  return out
end

local FIT_KEYS = { "intercept", "slope", "scale", "lo", "hi" }

-- Returns the [config.training.freedom] rule of the cards without own stats for every position of `pairs_of`:
-- { reference_scale, growth, positions = { [code] = fit } }, or nil and the reason.
local function read_freedom(list, curve, pairs_of)
  if type(list) ~= "table" then return nil, "[config.training.freedom] is missing" end
  local source_level = list.source_level
  if type(source_level) ~= "number" or source_level < 1 then
    return nil, string.format("[config.training.freedom] source_level = %s is not a level", tostring(source_level))
  end
  local growth
  for value, g in pairs(curve.growth) do
    if g.name == list.growth then growth = value end
  end
  if growth == nil then
    return nil, string.format("[config.training.freedom] growth = %s is not a growth type of the stat curve", tostring(list.growth))
  end
  local positions = {}
  for code in pairs(pairs_of) do
    local name = VRFW.rivals.POSITION_KEY[code]
    local fit = list[name]
    if type(fit) ~= "table" then return nil, string.format("[config.training.freedom] %s is missing", tostring(name)) end
    for _, key in ipairs(FIT_KEYS) do
      if type(fit[key]) ~= "number" then
        return nil, string.format("[config.training.freedom] %s.%s = %s is not a number", name, key, tostring(fit[key]))
      end
    end
    positions[code] = fit
  end
  return { reference_scale = curve.reference / source_level, growth = growth, positions = positions }
end

--- The training rules of the mod's options.toml [config.training], or nil and the reason the training stays off.
function M.read_config()
  local curve = Stats.curve()
  if not curve then return nil, "no stat curve is declared" end
  local rule = VRFW.config("training.rule")
  if not M.RULES[rule] then
    return nil, string.format("[config.training] rule = %s is not \"trade\", \"pool\" or \"pairs\"", tostring(rule))
  end
  local floor_percent = VRFW.config("training.floor_percent")
  if type(floor_percent) ~= "number" or floor_percent < 0 or floor_percent > 100 then
    return nil, string.format("[config.training] floor_percent = %s is not a percent (0 to 100)", tostring(floor_percent))
  end
  local max_value = VRFW.config("training.max_value")
  if type(max_value) ~= "number" or max_value < 1 or max_value > curve.highest then
    return nil, string.format("[config.training] max_value = %s is not between 1 and the stat curve's highest value %d", tostring(max_value), curve.highest)
  end
  local pairs_of, why = read_pairs(VRFW.config("training.pairs"))
  if not pairs_of then return nil, why end
  local freedom, why_freedom = read_freedom(VRFW.config("training.freedom"), curve, pairs_of)
  if not freedom then return nil, why_freedom end
  return { rule = rule, floor_percent = math.floor(floor_percent), max_value = math.floor(max_value), pairs = pairs_of,
    freedom = freedom }
end

-- the total of the untrained values `base` (speed left out)
local function base_total(base)
  local sum = 0
  for i = 0, M.COUNT - 1 do
    if i ~= M.SPEED then sum = sum + (base[i] or 0) end
  end
  return sum
end

--- The free points (the Freedom) of card `card` at `level`: his own freedom on the stat curve; a card without own stats
--- or whose freedom is 0 or not declared takes the [config.training.freedom] fit of his position code `pos` on his
--- untrained values `base`.
function M.free_points(rules, card, level, pos, base)
  local own = Stats.freedom(card, level)
  if own then return own end
  -- read_freedom checked a fit for every position the pairs have and the growth type, so both are there
  local f, fit = rules.freedom, rules.freedom.positions[pos]
  local factor = Stats.level_factor(level, f.growth)
  local source = fit.intercept + fit.slope * base_total(base) / factor * fit.scale
  source = math.min(math.max(source, fit.lo), fit.hi)
  return math.max(0, math.floor(source * f.reference_scale * factor + 0.5))
end

--- Reads the own stats of every card once (VRFW.character.stats keeps them between starts): call it at script load.
function M.warm()
  if Stats.ready() then Stats.cards() end
end

--- The untrained luck of card `card` at `level`: his own luck, else the average of his other values `base`.
function M.card_luck(card, level, base)
  return Stats.at(card, M.LUCK, level) or Stats.derived_luck(base) or 0
end

--- The native table the match stat formulas of Features/Training/Code/training.toml read the highest stat value from (key 1).
M.LIMITS_TABLE = "VictoryRoadDeluxe.TrainingLimits"

--- Writes the stat curve's highest value into the limits table: true when written.
function M.publish_highest()
  local curve = Stats.curve()
  if not curve then return false end
  return pcall(VRFW.native.table_set, M.LIMITS_TABLE, 1, curve.highest)
end

--- Whether `rules` has training pairs for position code `pos`.
function M.has_position(rules, pos)
  return rules.pairs[pos] ~= nil
end

--- The (at most two) partners of stat `i` in the pairs of context `c`.
function M.partners(c, i)
  local out = {}
  for _, p in ipairs(c.pairs) do
    local other
    if p[1] == i then other = p[2] elseif p[2] == i then other = p[1] end
    if other and #out < 2 then out[#out + 1] = other end
  end
  return out
end

--- A training context: the rule, the position's pairs, the untrained base, the bonuses (never the equipment's), the
--- free points and each stat's lowest and highest delta. `equipment` (optional) = the points the worn equipment adds
--- to each shown stat: only shown (M.shown), never read by a rule (owner 2026-12-10).
function M.context(rules, pos, base, bonus, total, equipment)
  local c = { rule = rules.rule, pos = pos, pairs = rules.pairs[pos] or {}, base = base, bonus = bonus, lo = {}, hi = {},
    total = math.max(total, 0), equipment = equipment or M.zeros() }
  for i = 0, M.COUNT - 1 do
    c.lo[i], c.hi[i] = 0, 0
    if i ~= M.SPEED then
      local b = base[i]
      local floor = math.max(math.floor((math.max(b, 0) * rules.floor_percent + 99) / 100), 1)
      c.lo[i] = math.min(floor - b, 0)
      local extra = rules.rule == "pairs" and bonus[i] or 0
      c.hi[i] = math.max(rules.max_value - b - extra, 0)
    end
  end
  return c
end

--- The position codes the config has pairs for, in code order (the positions the training can use).
function M.positions(rules)
  local out = {}
  for code in pairs(rules.pairs) do out[#out + 1] = code end
  table.sort(out)
  return out
end

--- Context `c` moved to the pairs of position code `pos`.
function M.at_position(c, rules, pos)
  c.pos, c.pairs = pos, rules.pairs[pos] or {}
  return c
end

--- A copy of a delta table.
function M.copy(d)
  local o = {}
  for i = 0, M.COUNT - 1 do o[i] = d[i] end
  return o
end

--- A delta table of zeros.
function M.zeros()
  local o = {}
  for i = 0, M.COUNT - 1 do o[i] = 0 end
  return o
end

--- Whether two delta tables are equal.
function M.equal(a, b)
  for i = 0, M.COUNT - 1 do
    if a[i] ~= b[i] then return false end
  end
  return true
end

--- The value the menus show for stat `i`: base, bonuses and delta.
function M.value(c, d, i) return c.base[i] + c.bonus[i] + d[i] end

--- The value the menus show for stat `i`: M.value and the worn equipment's points.
function M.shown(c, d, i) return M.value(c, d, i) + c.equipment[i] end

-- the trained base of stat `i`: base and delta
local function trained_base(c, d, i) return c.base[i] + d[i] end

--- The points a delta table spends.
function M.spent(d)
  local s = 0
  for i = 0, M.COUNT - 1 do s = s + d[i] end
  return s
end

--- The free points left after delta table `d`.
function M.available(c, d) return c.total - M.spent(d) end

-- the value a drain compares: the shown value under "pairs", else the trained base
local function rank(c, d, p)
  if c.rule == "pairs" then return M.value(c, d, p) end
  return trained_base(c, d, p)
end

-- the partner of `i` a raise drains: the one with the highest rank that can still give a point
local function drain_partner(c, d, i)
  local best
  for _, p in ipairs(M.partners(c, i)) do
    if d[p] - 1 >= c.lo[p] then
      if not (best and rank(c, d, best) >= rank(c, d, p)) then best = p end
    end
  end
  return best
end

-- lowers stat `i` by one point; nil when done, else the stop word
local function lower(c, d, i)
  if c.rule == "pool" then
    if d[i] - 1 < c.lo[i] then return "floor" end
    d[i] = d[i] - 1
    return nil
  end
  if d[i] <= 0 then return c.rule == "trade" and "floor" or "not_trained" end
  local repay
  for _, p in ipairs(M.partners(c, i)) do
    if d[p] < 0 then
      local keep = false
      if repay then
        local dr, dp = d[repay], d[p]
        keep = dr < dp or (dr == dp and M.value(c, d, repay) <= M.value(c, d, p))
      end
      if not keep then repay = p end
    end
  end
  local can_return = M.spent(d) >= 1
  if repay and (M.available(c, d) == 0 or not can_return) then
    d[repay] = d[repay] + 1
    d[i] = d[i] - 1
    return nil
  end
  if can_return then
    d[i] = d[i] - 1
    return nil
  end
  return "no_return"
end

-- raises stat `i` by `want` points; nil when done, else the stop word
local function raise(c, d, i, want)
  while want > 0 do
    local room = c.hi[i] - d[i]
    if room <= 0 then return "cap" end
    local free = M.available(c, d)
    if free < 0 then return "no_room" end
    local n
    if free > 0 then
      n = math.min(want, room, free)
    else
      if c.rule == "pool" then return "no_room" end
      local p = drain_partner(c, d, i)
      if not p then return "no_room" end
      n = #M.partners(c, i) == 1 and math.min(want, room, d[p] - c.lo[p]) or 1
      d[p] = d[p] - n
    end
    d[i] = d[i] + n
    want = want - n
  end
  return nil
end

--- Moves the delta of stat `i` toward `target`: the delta reached and the stop word ("none" when it got there).
function M.set(c, d, i, target)
  if target > d[i] then
    local stop = raise(c, d, i, target - d[i])
    return d[i], stop or "none"
  end
  for _ = 1, d[i] - target do
    local stop = lower(c, d, i)
    if stop then return d[i], stop end
  end
  return d[i], "none"
end

--- The lowest and highest delta `set` can reach for stat `i` from `d` (d unchanged).
function M.range(c, d, i)
  local min = M.set(c, M.copy(d), i, math.min(c.lo[i], d[i], 0) - 1)
  local max = M.set(c, M.copy(d), i, c.hi[i] + 1)
  return min, math.max(max, d[i])
end

--- The stable highest delta of stat `i` the menu shows (not only what is reachable from `d`).
function M.cap(c, d, i)
  if c.rule == "pool" then
    local _, from_zero = M.range(c, M.zeros(), i)
    return math.max(from_zero, d[i])
  end
  local group = {}
  for k = 0, M.COUNT - 1 do group[k] = false end
  group[i] = true
  repeat
    local grew = false
    for _, p in ipairs(c.pairs) do
      if group[p[1]] ~= group[p[2]] then
        group[p[1]], group[p[2]] = true, true
        grew = true
      end
    end
  until not grew
  local give = 0
  for k = 0, M.COUNT - 1 do
    if group[k] and k ~= i then give = give - c.lo[k] end
  end
  return math.max(math.min(c.total + give, c.hi[i]), d[i])
end

-- a text of `v` that is the same at every start: table keys in sorted order
local function canonical(v)
  if type(v) ~= "table" then return tostring(v) end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local out = {}
  for n, k in ipairs(keys) do out[n] = tostring(k) .. "=" .. canonical(v[k]) end
  return "{" .. table.concat(out, ",") .. "}"
end

-- the u32 range a sum of crc32 values wraps around
local U32_SPAN = 4294967296

--- The print of every rule a trained player's capacity comes from: the training config of `rules` (rule, floor,
--- max_value, the Freedom fit; the pairs only move points), the stat curve with the level cap, and every card's own
--- stats (freedom, growth, values). The same rules give the same print at every start; it walks
--- every card, so it is made once per change of the mods' files or options (M.rules_print).
function M.capacity_print(rules)
  local head = canonical({ rule = rules.rule, floor_percent = rules.floor_percent, max_value = rules.max_value,
    freedom = rules.freedom, curve = Stats.curve_data(), level_cap = Stats.level_cap() })
  local cards = 0
  local values = {}
  for id, p in pairs(Stats.cards()) do
    for i = 0, M.COUNT - 1 do values[i + 1] = tostring(p.values[i]) end
    local text = string.format("%s:%s:%s:%s", tostring(id), tostring(p.freedom), tostring(p.growth), table.concat(values, ","))
    cards = (cards + VRFW.crc32(text)) % U32_SPAN
  end
  return string.format("%08X%08X", VRFW.crc32(head), cards)
end

-- the name the print is kept under between starts (VRFW.derived: made again when a mod's files or options change)
local PRINT_NAME = "training_capacity_print"

--- The print of the capacity rules of `rules` in force (M.capacity_print), kept between starts; call it at script load
--- (the walk of every card fits the load's budget, not a handler's). Nil and the reason when it was not made.
function M.rules_print(rules)
  local ok, kept = pcall(VRFW.derived, PRINT_NAME, nil, function() return { print = M.capacity_print(rules) } end)
  if not ok or type(kept) ~= "table" or type(kept.print) ~= "string" then return nil, tostring(kept) end
  return kept.print
end

-- the highest delta of `d` above zero, how many stats hold it and the next lower delta (0 when none is lower but above zero)
local function top_deltas(d)
  local top, count = 0, 0
  for i = 0, M.COUNT - 1 do
    if d[i] > top then top, count = d[i], 1 elseif d[i] == top and top > 0 then count = count + 1 end
  end
  local below = 0
  for i = 0, M.COUNT - 1 do
    if d[i] < top and d[i] > below then below = d[i] end
  end
  return top, count, below
end

--- Delta table `d` brought to the capacity context `c` gives now (the rules in force: the stat curve, the card's
--- Freedom at his level, [config.training]): each stat between its lowest and highest delta, and never more points
--- spent than his free points; while more are spent, the highest trained stats give points back first, evenly (a tie
--- left over: the lowest stat number first). Points taken off a stat are free again (his Freedom). Answers the fitted
--- copy and whether it differs from `d`.
function M.fit(c, d)
  local f = M.copy(d)
  for i = 0, M.COUNT - 1 do
    f[i] = math.min(math.max(f[i] or 0, c.lo[i]), c.hi[i])
  end
  local excess = M.spent(f) - c.total
  while excess > 0 do
    local top, count, below = top_deltas(f)
    -- the stats at or under 0 spend nothing (c.total >= 0), so a positive stat holds the excess
    if top <= 0 then break end
    local each = math.min(top - below, math.floor(excess / count))
    local extra = each < top - below and excess - each * count or 0
    for i = 0, M.COUNT - 1 do
      if f[i] == top then
        local take = each
        if extra > 0 then take, extra = take + 1, extra - 1 end
        f[i] = f[i] - take
        excess = excess - take
      end
    end
  end
  return f, not M.equal(f, d)
end

return M
