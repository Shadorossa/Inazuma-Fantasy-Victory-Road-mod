-- The totem data (VictoryRoadDeluxe.Totem, VictoryRoadDeluxe.TotemLevelCosts and VictoryRoadDeluxe.TotemSkill,
-- Content/Techniques/Hypertechniques/Soul): each totem's SP route, level-up costs and reel slots, each skill family's effect and values. A later
-- declaration of the same id replaces the earlier one.

local M = {}

local TOTEM_TYPE = "VictoryRoadDeluxe.Totem"
local SKILL_TYPE = "VictoryRoadDeluxe.TotemSkill"
local COSTS_TYPE = "VictoryRoadDeluxe.TotemLevelCosts"

local Auras = VRFW.auras

-- Every checked declaration of `type_name`, in load order.
local function declarations(type_name, warn)
  local D = VRFW.declarations
  local schema, why = D.schema(type_name)
  if not schema then
    warn(tostring(why))
    return {}
  end
  return (D.load(schema, warn))
end

-- The number of skill levels of family `s`.
function M.level_count(s)
  return math.max(#s.values, #s.units, #s.seconds, s.levels, 1)
end

-- "<skill>:<level>" (or "<skill>" for level 1) -> { skill, level, text }; nil and why when it names no declared level.
local function parse_slot(text, skills)
  local name, level = text:match("^([a-z0-9_]+):(%d+)$")
  if not name then name, level = text, "1" end
  local s = skills[name]
  if not s then return nil, "skill `" .. name .. "` is not declared" end
  level = tonumber(level)
  local count = M.level_count(s)
  if level < 1 or level > count then return nil, string.format("%s: level %d (it has %d)", name, level, count) end
  return { skill = s, level = level, text = text }
end

-- The level points to reach each level above 1 (index 1 = level 2): the running sums of a cost group's costs.
local function thresholds_of(costs)
  local out, sum = {}, 0
  for i, cost in ipairs(costs) do
    sum = sum + cost
    out[i] = sum
  end
  return out
end

-- Every cost group by id: its thresholds.
local function cost_groups(warn)
  local out = {}
  for _, d in ipairs(declarations(COSTS_TYPE, warn)) do out[d.v.id] = thresholds_of(d.v.costs or {}) end
  return out
end

-- A skill family's values with every list present.
local function skill_of(v)
  return { name = v.id, text = v.text, icon = v.icon or "", effect = v.effect, passive = v.passive or "",
    values = v.values or {}, units = v.units or {}, seconds = v.seconds or {}, levels = v.levels or 0,
    fallback = v.fallback or "" }
end

-- Reads every totem and skill family once: { totems = { [aura id] = { key, sp, thresholds, slots, lp_scale } },
-- skills = { [name] = family }, count }.
function M.load(warn)
  local out = { totems = {}, skills = {}, count = 0 }
  local groups = cost_groups(warn)
  for _, d in ipairs(declarations(SKILL_TYPE, warn)) do
    out.skills[d.v.id] = skill_of(d.v)
  end
  local declared = {}
  for _, d in ipairs(declarations(TOTEM_TYPE, warn)) do declared[d.v.id] = d end
  Auras.load()
  for key, d in pairs(declared) do
    local t = d.v
    local aura = Auras.id(key)
    local slots, bad = {}, nil
    local thresholds = groups[t.level_costs]
    if aura == nil then bad = "no such aura in the aura table" end
    if thresholds == nil then
      bad = bad or string.format("level cost group `%s` is not declared", tostring(t.level_costs))
    elseif #thresholds < #(t.sp or {}) - 1 then
      bad = bad or string.format("level cost group `%s` has %d costs for %d levels", t.level_costs, #thresholds, #t.sp)
    end
    for i, text in ipairs(t.roulette or {}) do
      local slot, why = parse_slot(text, out.skills)
      if not slot then
        bad = bad or string.format("slot %d: %s", i, why)
        break
      end
      slots[i] = slot
    end
    if bad or #slots == 0 or #(t.sp or {}) == 0 then
      warn(string.format("%s: totem %s left out: %s", tostring(d.where), key, bad or "no slots or no SP route"))
    else
      out.totems[aura] = { key = key, sp = t.sp, thresholds = thresholds, cost_group = t.level_costs, slots = slots,
        lp_scale = t.lp_scale or 1 }
      out.count = out.count + 1
    end
  end
  return out
end

return M
