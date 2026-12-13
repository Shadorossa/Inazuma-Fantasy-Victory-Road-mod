-- vrfw: read_order = "Critical"
-- The critical hit and the «Crítico» build's charge (docs/plans/mods/victoryroaddeluxe-hissatsu-rest-port.md): every top-level .lua is an entry script.
-- The critical hit of special moves and the «Crítico» team build that replaces «Brecha» (the game's build 0): the
-- chance, power and cap every special move answers at the critical stage, and the build's charge rank in a match.
-- Tunables: options.toml [config.critical] (docs/plans/mods/victoryroaddeluxe-hissatsu-rest-port.md).

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.Critical = VictoryRoadDeluxe.Critical or {}

local info, warn = VRFW.logger("critical")

local u32 = VRFW.ids.unsigned

-- the VRFW archetype service's state key of a match side's team build (+ the side), and this part's own rank key (+ the
-- side; declared in Features/critical_rank.toml)
local ARCHETYPE_STATE, RANK_STATE = "VRFW.archetype.team", "VictoryRoadDeluxe.critical_rank"
-- The match sides a charge is kept for.
local SIDES = { [0] = true, [1] = true }
-- the skill table and the two columns read from it
local SKILL_TABLE, SKILL_COLUMNS = "skill/skill", { "skill_id", "category" }

-- the type each tunable of [config.critical] must have (the values live only in options.toml)
local SETTING_TYPES = {
  base_chance = "number", multiplier = "number", cap = "number", archetype_build = "number",
  keeper_move_category = "number", power_per_rank = "number", keeper_per_rank = "number",
  rank_up_seconds = "number", rank_down_on_crit = "number", levels = "table", keeper_levels = "table",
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
  info(string.format("power x%.2f, cap %.1f %%; build %d: power +%.1f %%/rank, keepers +%.1f %%/rank; %d ranks "
    .. "(+1 per %d s, -%d per critical)", c.multiplier, c.cap, c.archetype_build, c.power_per_rank, c.keeper_per_rank,
    #c.levels, c.rank_up_seconds, c.rank_down_on_crit))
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

-- the charge of each side whose build is «Crítico»: { rank, half, clock } (reset at kick-off)
local CHARGE = {}

local function on_archetype(side)
  return tonumber(VRFW.state.get(ARCHETYPE_STATE .. tostring(side))) == SETTINGS.archetype_build
end

local function clock_of(ev)
  local m = ev.match or VRFW.match() or {}
  return tonumber(m.half), tonumber(m.clock)
end

local function publish(side, rank, why)
  VRFW.state.set(RANK_STATE .. tostring(side), rank)
  info(string.format("side %d rank %d (%s)", side, rank, why))
end

-- The side's rank now: rank 1 at its first move, +1 per rank_up_seconds of match clock without a team critical.
local function rank_now(side, ev)
  local top = #SETTINGS.levels
  local half, clock = clock_of(ev)
  local s = CHARGE[side]
  if not s then
    s = { rank = 1, half = half, clock = clock or 0 }
    CHARGE[side] = s
    publish(side, 1, "start")
  end
  if SETTINGS.rank_up_seconds > 0 and clock then
    -- a new half counts from its start
    if half ~= s.half then s.half, s.clock = half, 0 end
    local up = math.floor(math.max(0, clock - s.clock) / SETTINGS.rank_up_seconds)
    if up > 0 then
      s.clock = s.clock + up * SETTINGS.rank_up_seconds
      if s.rank < top then
        s.rank = math.min(top, s.rank + up)
        publish(side, s.rank, "no critical for " .. tostring(up * SETTINGS.rank_up_seconds) .. " s")
      end
    end
  end
  return s.rank
end

-- A team critical drops the side rank_down_on_crit ranks (never below 1) and restarts its clock.
local function on_team_crit(side, ev)
  local r = rank_now(side, ev)
  local s = CHARGE[side]
  local half, clock = clock_of(ev)
  s.rank, s.half, s.clock = math.max(1, r - SETTINGS.rank_down_on_crit), half, clock or 0
  if s.rank ~= r then publish(side, s.rank, "critical hit") end
end

--- The critical answer for the event's move: (chance points, chance factor, power multiplier); the build's charge acts
--- on the whole team.
function VictoryRoadDeluxe.Critical.Answer(ev)
  local a = ev.actor
  local rate, mult = 1, SETTINGS.multiplier
  if a and SIDES[a.team] and on_archetype(a.team) then
    local rank = rank_now(a.team, ev)
    rate = 1 + (SETTINGS.levels[rank] or 0) / 100
    if CATEGORIES[u32(ev.skill)] == SETTINGS.keeper_move_category then
      rate = rate * (1 + ((SETTINGS.keeper_levels[rank] or 0) + SETTINGS.keeper_per_rank * rank) / 100)
    end
    mult = mult * (1 + SETTINGS.power_per_rank * rank / 100)
  end
  return SETTINGS.base_chance, rate, mult
end

-- a special move of the skill table (the critical stage only asks for those)
local function is_move(ev)
  return ev.actor ~= nil and ev.skill ~= nil and CATEGORIES[u32(ev.skill)] ~= nil
end

if SETTINGS then
  VRFW.on("match:start", function()
    CHARGE = {}
  end)

  VRFW.on("match:crit_check", function(ev)
    if not is_move(ev) then return nil end
    local chance, rate, mult = VictoryRoadDeluxe.Critical.Answer(ev)
    return { crit_chance = chance, crit_chance_mult = rate, crit_mult = mult, crit_cap = SETTINGS.cap }
  end)

  VRFW.on("match:crit", function(ev)
    if not is_move(ev) then return nil end
    local a = ev.actor
    if SIDES[a.team] and on_archetype(a.team) then on_team_crit(a.team, ev) end
    return nil
  end)
end
