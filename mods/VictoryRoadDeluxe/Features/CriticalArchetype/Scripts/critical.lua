-- vrfw: read_order = "Critical"
-- The critical hit and the «Crítico» build's charge (docs/plans/mods/victoryroaddeluxe-hissatsu-rest-port.md): every top-level .lua is an entry script.
-- The critical hit and the «Crítico» team build that replaces «Brecha» (the game's build 0): the chance, power and cap every
-- special move answers at the critical stage. The build's rank is the game's own (docs/framework/archetype.md): a team
-- critical counts as a breach for its charge.
-- Tunables: options.toml [config.critical] (docs/plans/mods/victoryroaddeluxe-hissatsu-rest-port.md).

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.Critical = VictoryRoadDeluxe.Critical or {}

local info, warn = VRFW.logger("critical")

local u32 = VRFW.ids.unsigned

-- the VRFW archetype service's state keys of the archetypes a match side plays with and of their ranks (+ the side)
local ARCHETYPE_STATES = {
  { "VRFW.archetype.team", "VRFW.archetype.rank" },
  { "VRFW.archetype.second", "VRFW.archetype.second_rank" },
  { "VRFW.archetype.third", "VRFW.archetype.third_rank" },
}
-- the skill table and the two columns read from it
local SKILL_TABLE, SKILL_COLUMNS = "skill/skill", { "skill_id", "category" }

-- the type each tunable of [config.critical] must have (the values live only in options.toml)
local SETTING_TYPES = {
  base_chance = "number", multiplier = "number", cap = "number", archetype_build = "number",
  keeper_move_category = "number", power_per_rank = "number", keeper_per_rank = "number",
  levels = "table", keeper_levels = "table",
}

-- Reads [config.critical] once; nil (and one warning per bad key) when a tunable is missing or of the wrong type.
local function read_settings()
  local c, problems = VRFW.settings.section("critical", SETTING_TYPES)
  if c == nil then
    for _, why in ipairs(problems) do warn(why .. ": no critical rule runs") end
    return nil
  end
  if c.multiplier < 0 then
    warn("[config.critical] multiplier " .. tostring(c.multiplier) .. " is below 0: no critical rule runs")
    return nil
  end
  info(string.format("power x%.2f, cap %.1f %%; build %d: power +%.1f %%/rank, keepers +%.1f %%/rank; %d ranks",
    c.multiplier, c.cap, c.archetype_build, c.power_per_rank, c.keeper_per_rank,
    #c.levels))
  return c
end

local SETTINGS = read_settings()

-- [skill id] = its skill table category, read once at load (a data read)
local function move_categories()
  local categories = {}
  for _, r in ipairs(VRFW.table.rows(SKILL_TABLE, SKILL_COLUMNS) or {}) do
    if r.skill_id then categories[u32(r.skill_id)] = tonumber(r.category) end
  end
  return categories
end

local CATEGORIES = move_categories()

-- The part of «Crítico»'s team effect the side has (its archetypes share theirs alike) and its rank; nil when it does not
-- play with it.
local function critical_of(side)
  local many, rank = 0, nil
  for _, keys in ipairs(ARCHETYPE_STATES) do
    local number = tonumber(VRFW.state.get(keys[1] .. tostring(side)))
    if number then many = many + 1 end
    if number == SETTINGS.archetype_build then rank = tonumber(VRFW.state.get(keys[2] .. tostring(side))) or 1 end
  end
  if rank then return 1 / many, rank end
  return nil
end

--- The critical answer for the event's move: (chance points, chance factor, power multiplier); the build's charge acts
--- on the whole team.
function VictoryRoadDeluxe.Critical.Answer(ev)
  local a = ev.actor
  local rate, mult = 1, SETTINGS.multiplier
  local share, rank = nil, nil
  if a then share, rank = critical_of(a.team) end
  if share then
    rate = 1 + share * (SETTINGS.levels[rank] or 0) / 100
    if CATEGORIES[u32(ev.skill)] == SETTINGS.keeper_move_category then
      rate = rate * (1 + share * ((SETTINGS.keeper_levels[rank] or 0) + SETTINGS.keeper_per_rank * rank) / 100)
    end
    mult = mult * (1 + share * SETTINGS.power_per_rank * rank / 100)
  end
  return SETTINGS.base_chance, rate, mult
end

-- a special move of the skill table (the critical stage only asks for those)
local function is_move(ev)
  return ev.actor ~= nil and ev.skill ~= nil and CATEGORIES[u32(ev.skill)] ~= nil
end

if SETTINGS then
  VRFW.on("match:crit_check", function(ev)
    if not is_move(ev) then return nil end
    local chance, rate, mult = VictoryRoadDeluxe.Critical.Answer(ev)
    return { crit_chance = chance, crit_chance_mult = rate, crit_mult = mult, crit_cap = SETTINGS.cap }
  end)

  VRFW.on("match:crit", function(ev)
    if not is_move(ev) then return nil end
    VRFW.signal("VRFW.archetype.breach", ev.actor.handle)
    return nil
  end)
end
