-- The own stats of the cards and the stat curve (docs/framework/character-stats.md). Call: at load or in a handler.
--- Library: the own stats of the cards (the `stats` of a VRFW.Character) at any level, by the [[add]] of VRFW.Character.StatCurve.
local M = {}

local D = VRFW.declarations
local round = VRFW.value.round
local _, warn = VRFW.logger("chara_stats")

local CURVE_TYPE = "VRFW.Character.StatCurve"

--- The engine order of the stats: the index of each stat name (the chara_param column of a stat is `stat_<name>`).
M.INDEX = { kick = 0, control = 1, technique = 2, pressure = 3, physical = 4, intelligence = 5, agility = 6, speed = 7, luck = 8 }

--- The native tables the framework's chara_stats script publishes the own stats in (Features/Stats/Code/chara_stats.toml):
--- card (card: growth, multiplier, agility_rank), value (card, stat index: reference-level value), factor (level: one
--- field per growth type), plain (level), curve (1: top, highest, run_speed_band, plain and the growth fields at the top).
M.TABLES = {
  card = "VRFW.CharaStats.Card", value = "VRFW.CharaStats.Value", factor = "VRFW.CharaStats.Factor",
  plain = "VRFW.CharaStats.Plain", curve = "VRFW.CharaStats.Curve",
}
-- the mod that publishes and exports them: another mod's script reads them as `<mod>/<table>`
local TABLES_OWNER = "VRFW"

-- the stats a derived luck averages (kick through agility)
local LUCK_SOURCES = M.INDEX.agility

local CURVE = nil   -- the curve in effect, false when no mod declares one
local CARDS = nil   -- [card id] = the card's own stats, read once
local GROUPS = nil  -- the cards with own stats by growth type and multiplier: { growth, multiplier, order }, where order
                    -- holds each card as one number (reference total * TOTAL_SHIFT + card id), ascending
local TOTAL_MAX = {} -- [level] = the highest stat total of any card

-- the name the own stats of the cards are kept under between starts (VRFW.derived: rebuilt when a mod or option changes)
local DERIVED_NAME = "character_own_stats"
-- a card id is a u32: a total times this plus the id stays an exact integer of a double (totals below 2^21)
local TOTAL_SHIFT = 4294967296
-- the stats a total counts (speed left out: the game has no such stat) and the most each one's rounding adds to it
local TOTAL_STATS = 8
local ROUNDING_SLACK = TOTAL_STATS * 0.5 + 1e-6

local function state_number(key)
  local ok, v = pcall(VRFW.state.get, key)
  return ok and type(v) == "number" and v or nil
end

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

-- the growth type values in the order the schema lists the growth names (the order is the growth_type value)
local function growth_values(schema)
  local spec = schema.entry[schema.main] or {}
  local names = spec.growth and spec.growth.fields and spec.growth.fields.type and spec.growth.fields.type.values or {}
  local out = {}
  for i, name in ipairs(names) do out[name] = i - 1 end
  return out
end

-- the curve of one declaration: nil and why when it does not name every growth type once
local function curve_of(schema, v)
  local values = growth_values(schema)
  local growth = {}
  for _, g in ipairs(v.growth) do
    local value = values[g.type]
    if value == nil or g.exponent == nil or g.reference_factor == nil then return nil, "a growth record needs type, exponent and reference_factor" end
    if growth[value] then return nil, "growth type " .. g.type .. " is declared twice" end
    growth[value] = { name = g.type, exponent = g.exponent, factor = g.reference_factor }
  end
  for name, value in pairs(values) do
    if not growth[value] then return nil, "growth type " .. name .. " is missing" end
  end
  local multipliers = {}
  for _, r in ipairs(v.rarity_multipliers or {}) do
    if r.rarity ~= nil and r.multiplier ~= nil then multipliers[r.rarity] = r.multiplier end
  end
  local retail = state_number("VRFW.level.retail")
  if not retail then return nil, "the game's level cap (state VRFW.level.retail) is not known" end
  local cap = state_number("VRFW.level.raised") == 1 and state_number("VRFW.level.max") or retail
  if v.reference_level <= retail then return nil, "reference_level must be above the game's level cap " .. retail end
  local scale = cap > retail and ((cap - retail) / (v.reference_level - retail)) ^ v.cap_scale or 1
  return {
    key = v.name, retail = retail, cap = cap, reference = v.reference_level, top = math.max(cap, v.reference_level),
    highest = v.highest_value, start_ratio = v.start_ratio, growth = growth,
    past_cap_exponent = v.past_cap_exponent, scale = scale, plain_gain = v.plain_card_gain, plain_shape = v.plain_card_shape,
    multipliers = multipliers, run_speed_band = v.run_speed_band, run_speed_npc = v.run_speed_npc,
  }
end

-- the last declaration of the active mods (a warning names the ones it replaces)
local function load_curve()
  local schema, why = D.schema(CURVE_TYPE)
  if not schema then
    warn(why .. ": no own stats")
    return false
  end
  local decls = D.load(schema, warn)
  local last = decls[#decls]
  if not last then return false end
  for i = 1, #decls - 1 do
    warn(string.format("%s: replaced by %s (one stat curve is used)", decls[i].where, last.where))
  end
  local c, err = curve_of(schema, last.v)
  if not c then
    warn(last.where .. ": " .. err .. ": no own stats")
    return false
  end
  return c
end

--- Internal: The curve in effect, or nil when no active mod declares a valid one.
function M.curve_data()
  if CURVE == nil then CURVE = load_curve() end
  return CURVE or nil
end

--- The average of kick through agility of `values` (a table by stat index), the luck of a card without its own.
function M.derived_luck(values)
  if type(values) ~= "table" then return nil end
  local sum = 0
  for i = 0, LUCK_SOURCES do sum = sum + (tonumber(values[i]) or 0) end
  return round(sum / (LUCK_SOURCES + 1))
end

-- the own stats of every card whose row holds the stats layout, and their order by total within each group of one
-- growth type and multiplier (cards of one group scale by the same factor at a level): { cards, groups }. An unreadable
-- character index is an error, so VRFW.derived never keeps an empty table for the other scripts.
local function load_cards()
  local c = M.curve_data()
  local cards, groups, group_of = {}, {}, {}
  if not c then return { cards = cards, groups = groups } end
  local columns = { "stats_version", "growth_type", "stat_freedom", "build_type" }
  local stat_column = {}
  for name, i in pairs(M.INDEX) do
    stat_column[i] = "stat_" .. name
    columns[#columns + 1] = stat_column[i]
  end
  local ok, list = pcall(VRFW.character.cards, { columns = columns })
  if not ok or type(list) ~= "table" then
    error("the character index is not readable: " .. tostring(list), 0)
  end
  for _, card in ipairs(list) do
    local cols = card.cols or {}
    local growth = cols.growth_type
    if (cols.stats_version or 0) ~= 0 and c.growth[growth] then
      local values = {}
      for i, column in pairs(stat_column) do values[i] = clamp(tonumber(cols[column]) or 0, 0, c.highest) end
      if values[M.INDEX.luck] == 0 then values[M.INDEX.luck] = M.derived_luck(values) end
      local key = VRFW.ids.unsigned(card.id)
      local total = 0
      for i, v in pairs(values) do
        if i ~= M.INDEX.speed then total = total + v end
      end
      local multiplier = c.multipliers[card.rarity] or 1
      cards[key] = {
        id = card.id, growth = growth, position = card.position, rarity = card.rarity, build = cols.build_type,
        values = values, freedom = clamp(tonumber(cols.stat_freedom) or 0, 0, c.highest), multiplier = multiplier,
      }
      local group_key = growth .. "/" .. multiplier
      local group = group_of[group_key]
      if not group then
        group = { growth = growth, multiplier = multiplier, order = {} }
        group_of[group_key] = group
        groups[#groups + 1] = group
      end
      group.order[#group.order + 1] = total * TOTAL_SHIFT + key
    end
  end
  -- numbers sort in C: no comparator runs in Lua
  for _, group in ipairs(groups) do table.sort(group.order) end
  return { cards = cards, groups = groups }
end

-- the own stats, built once per start for the scripts of every mod (VRFW.derived keeps a framework library's table under
-- VRFW, and between starts); a build that
-- fails (the index not readable, e.g. the script's memory used up) is said once and leaves this script without own stats
local function read_cards()
  local c = M.curve_data()
  local ok, built = pcall(VRFW.derived, DERIVED_NAME, { curve = c and c.key or false }, load_cards)
  if not ok or type(built) ~= "table" then
    warn("own stats not readable in this script, every card keeps the game's stats: " .. tostring(built))
    built = {}
  end
  CARDS, GROUPS = built.cards or {}, built.groups or {}
end

local function cards()
  if CARDS == nil then read_cards() end
  return CARDS
end

local function own(card)
  local id = tonumber(card)
  return id and cards()[VRFW.ids.unsigned(id)] or nil
end

--- Whether the curve is declared and the cards are read (false: every card keeps the game's stats).
function M.ready()
  return M.curve_data() ~= nil
end

--- The level cap in effect (the game's when no mod raises it).
function M.level_cap()
  local c = M.curve_data()
  if c then return c.cap end
  return state_number("VRFW.level.raised") == 1 and state_number("VRFW.level.max") or state_number("VRFW.level.retail")
end

--- A copy of the curve in effect: retail, cap, reference, top, highest, start_ratio, growth, scale, ...; nil without one.
function M.curve()
  local c = M.curve_data()
  if not c then return nil end
  local copy = {}
  for k, v in pairs(c) do copy[k] = v end
  return copy
end

--- The share of the reference-level value a card of growth type `growth` has at `level` (levels above the top use the top).
function M.level_factor(level, growth)
  local c = M.curve_data()
  local g = c and c.growth[tonumber(growth)]
  local l = tonumber(level)
  if not g or not l then return nil end
  l = clamp(math.floor(l), 1, c.top)
  local at_cap = 1 / g.factor
  if l <= c.retail then
    local t = (l - 1) / (c.retail - 1)
    return (c.start_ratio + (1 - c.start_ratio) * t ^ g.exponent) * at_cap
  end
  if c.cap <= c.retail then return at_cap end
  local u = (l - c.retail) / (c.cap - c.retail)
  return at_cap + (1 - at_cap) * c.scale * u ^ c.past_cap_exponent
end

--- The factor on the game's level-cap value of a card without own stats at `level` (1 up to the game's cap).
function M.plain_factor(level)
  local c = M.curve_data()
  local l = tonumber(level)
  if not c or not l then return nil end
  l = clamp(math.floor(l), 1, c.top)
  if l <= c.retail or c.cap <= c.retail then return 1 end
  local u = (l - c.retail) / (c.cap - c.retail)
  local k = u > 1 and u or 1 - (1 - u) ^ c.plain_shape
  return 1 + c.plain_gain * c.scale * k
end

--- Whether card `card` has own stats.
function M.has(card)
  return own(card) ~= nil
end

--- The own stats of card `card`: { growth, position, rarity, build, multiplier, freedom, values = { [index] = value } }, or nil.
function M.card(card)
  local p = own(card)
  if not p then return nil end
  local values = {}
  for i, v in pairs(p.values) do values[i] = v end
  return { growth = p.growth, position = p.position, rarity = p.rarity, build = p.build, multiplier = p.multiplier, freedom = p.freedom, values = values }
end

-- a reference-level value of a card at `level`
local function value_at(p, value, level)
  local c = CURVE
  return clamp(round(value * M.level_factor(level, p.growth) * p.multiplier), 0, c.highest)
end

--- Stat `index` (M.INDEX) of card `card` at `level`, or nil for a card without own stats.
function M.at(card, index, level)
  local p = own(card)
  local i, l = tonumber(index), tonumber(level)
  if not p or not i or not l or p.values[i] == nil then return nil end
  return value_at(p, p.values[i], l)
end

-- a row of a published table (TABLES_OWNER's export), nil when absent or not readable
local function published(name, key)
  local ok, row = pcall(VRFW.native.table_get, TABLES_OWNER .. "/" .. name, key)
  if ok then return row end
  return nil
end

--- Stat `index` (M.INDEX) of card `card` at `level` from the published tables (M.TABLES), or nil for a card without own
--- stats: two table rows instead of the copy of every card (6130 cards, 1.7 MB) M.at keeps in the calling script.
function M.published_at(card, index, level)
  local id, i, l = tonumber(card), tonumber(index), tonumber(level)
  if not M.ready() or not id or not i or not l then return nil end
  local key = VRFW.ids.unsigned(id)
  local value = published(M.TABLES.value, { key, i })
  local p = type(value) == "number" and published(M.TABLES.card, key) or nil
  if type(p) ~= "table" or p.growth == nil or p.multiplier == nil then return nil end
  return value_at(p, value, l)
end

--- The freedom (the free training points) of card `card` at `level`, or nil for a card without own stats or without an
--- own freedom (a `stat_freedom` cell of 0 is the column's default: the caller's own rule gives his freedom).
function M.freedom(card, level)
  local p = own(card)
  local l = tonumber(level)
  if not p or not l or p.freedom <= 0 then return nil end
  return value_at(p, p.freedom, l)
end

-- the total of card `p`'s stats at level `l` (speed left out)
local function total_at(p, l)
  local sum = 0
  for i, v in pairs(p.values) do
    if i ~= M.INDEX.speed then sum = sum + value_at(p, v, l) end
  end
  return sum
end

--- The highest total of the stats (speed left out: the game has no such stat) of any card with own stats at `level`.
--- Each group of one growth type and multiplier is visited from its highest reference total down: a card's total at
--- `level` is at most its reference total times its group's factor of the level plus the rounding of each stat, so the
--- walk of a group stops at the first card that can not beat the best one (exact, a few cards per group and level
--- instead of every card). One bound for every group (the largest factor) walked most cards at a low level, where a
--- slow growth's factor is a third of a fast one's, and used up the CPU budget of the command that asked.
function M.total_max(level)
  local l = tonumber(level)
  if not M.ready() or not l then return nil end
  l = clamp(math.floor(l), 1, CURVE.top)
  if TOTAL_MAX[l] then return TOTAL_MAX[l] end
  local all = cards()
  local best = 0
  for _, group in ipairs(GROUPS) do
    -- the group's own factor: the bound of one card is its reference total times it, plus the rounding of each stat
    local scale = M.level_factor(l, group.growth) * group.multiplier
    local order = group.order
    for n = #order, 1, -1 do
      local key = order[n] % TOTAL_SHIFT
      if (order[n] - key) / TOTAL_SHIFT * scale + ROUNDING_SLACK <= best then break end
      local sum = total_at(all[key], l)
      if sum > best then best = sum end
    end
  end
  TOTAL_MAX[l] = best
  return best
end

--- Internal: Every card with own stats: [card id] = { growth, position, rarity, multiplier, values, ... } (read only).
function M.cards()
  return cards()
end


--- Internal: The agility rank of every card with own stats inside his position, 0 (slowest) to 1 (fastest): [card id] = rank.
function M.agility_ranks()
  local by_position = {}
  for key, p in pairs(cards()) do
    local list = by_position[p.position]
    if not list then list = {} by_position[p.position] = list end
    list[#list + 1] = { agility = p.values[M.INDEX.agility], key = key }
  end
  local ranks = {}
  for _, list in pairs(by_position) do
    table.sort(list, function(a, b)
      if a.agility ~= b.agility then return a.agility < b.agility end
      return a.key < b.key
    end)
    local n, i = #list, 1
    while i <= n do
      local j = i
      while j < n and list[j + 1].agility == list[i].agility do j = j + 1 end
      local rank = (i + j - 1) / (2 * n)
      for k = i, j do ranks[list[k].key] = rank end
      i = j + 1
    end
  end
  return ranks
end

return M
