--- Advanced: Library: the special move evolutions every mod declares (`VRFW.Hissatsu.Evolution`, docs/framework/hissatsu-evolution.md).

local D = VRFW.declarations

local info, warn, err = VRFW.logger("hissatsu_evolutions")

local M = {}

local TYPE = "VRFW.Hissatsu.Evolution"
local RANK_MAX_FIELD = "Skill.RankMax"
-- by_grade counts grades from 1 (the first grade byte, 0, is grade 1)
local GRADE_OF_RANK = 1

local RULES = nil   -- { { technique, rank, plays, key } }, each move's highest rank first

-- the move reference of a declaration field, trimmed; nil when empty
local function move_ref(v)
  if type(v) ~= "string" then return nil end
  local ref = VRFW.strings.trim(v)
  if ref == "" then return nil end
  return ref
end

-- the declaration's rule, or nil and the reason it is left out
local function rule_of(d, rank_max)
  local technique, plays = move_ref(d.v.technique), move_ref(d.v.plays)
  local rank = tonumber(d.v.rank)
  if technique == nil or plays == nil then return nil, "`technique` and `plays` must name a move" end
  if technique == plays then return nil, "move " .. technique .. " evolves into itself" end
  if rank == nil or rank ~= math.floor(rank) or rank < 1 or rank > rank_max then
    return nil, string.format("`rank` %s is not 1..%d", tostring(d.v.rank), rank_max)
  end
  return { technique = technique, rank = rank, plays = plays, key = d.key }
end

-- one rule per move and rank: a later declaration of the same pair replaces the earlier one
local function merged(decls, rank_max)
  local by_pair, order = {}, {}
  for _, d in ipairs(decls) do
    local r, why = rule_of(d, rank_max)
    if not r then
      warn(string.format("%s: %s: left out", tostring(d.key or d.where), why))
    else
      local pair = r.technique .. "#" .. r.rank
      local before = by_pair[pair]
      if before == nil then
        order[#order + 1] = pair
      elseif before.plays ~= r.plays then
        warn(string.format("%s: %s from +%d plays %s, replacing %s (%s)", r.key, r.technique, r.rank, r.plays, before.key, before.plays))
      end
      by_pair[pair] = r
    end
  end
  local out = {}
  for _, pair in ipairs(order) do out[#out + 1] = by_pair[pair] end
  -- the cut-in rule list takes the first rule a move holds: its highest rank comes first
  table.sort(out, function(a, b)
    if a.technique ~= b.technique then return a.technique < b.technique end
    return a.rank > b.rank
  end)
  return out
end

--- Advanced: The last grade byte of a special move (game profile Skill.RankMax, +5), nil when the profile lacks it.
function M.rank_max()
  local v = VRFW.game.field(RANK_MAX_FIELD)
  return type(v) == "number" and v or nil
end

-- every declaration read and checked once
local function load()
  if RULES then return RULES end
  RULES = {}
  local rank_max = M.rank_max()
  if not rank_max then
    err(RANK_MAX_FIELD .. " is not in the game profile: no move evolves")
    return RULES
  end
  local schema, why = D.schema(TYPE)
  if not schema then
    warn(tostring(why) .. ": no move evolves")
    return RULES
  end
  RULES = merged(D.load(schema, warn), rank_max)
  return RULES
end

--- Advanced: Every declared evolution: { { technique, rank, plays, key } }, each move's highest rank first.
function M.list()
  return load()
end

--- Advanced: The evolutions of move `move` (its id): { { rank, plays = move id } } from the lowest rank, empty when it has none.
function M.of(move)
  local out = {}
  for _, r in ipairs(load()) do
    if VRFW.technique(r.technique) == move then
      local plays = VRFW.technique(r.plays)
      if type(plays) == "number" then table.insert(out, 1, { rank = r.rank, plays = plays }) end
    end
  end
  return out
end

--- Advanced: Sets the cut-in of every declared evolution (VRFW.cutin.by_grade); answers the rule count, or nil and the reason.
function M.apply()
  local rules = load()
  if #rules == 0 then
    info("off: no mod declares an evolution")
    return 0
  end
  local list = {}
  for _, r in ipairs(rules) do
    list[#list + 1] = { technique = r.technique, grade = r.rank + GRADE_OF_RANK, cutin_of = r.plays, locked_slot = false }
  end
  local n, note = VRFW.cutin.by_grade(list)
  if not n then
    err("off: " .. tostring(note))
    return nil, note
  end
  local parts = {}
  for _, r in ipairs(rules) do
    parts[#parts + 1] = string.format("%s (%s from +%d plays %s)", tostring(r.key), r.technique, r.rank, r.plays)
  end
  info(string.format("on (%d): %s; titles: %s", #rules, table.concat(parts, ", "), tostring(note)))
  return n
end

return M
