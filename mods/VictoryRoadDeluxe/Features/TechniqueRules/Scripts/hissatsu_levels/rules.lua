-- The level rules declared as data (VictoryRoadDeluxe.HissatsuLevelRules): the modes and mode states in which uses count
-- nothing (modes not played with the user's real team, such as BattleBay: Modes/BattleBay/hissatsu_level_rules.toml) or
-- moves play at their last grade.

local _, warn = VRFW.logger("VictoryRoadDeluxe.hissatsu_levels")

local M = {}

local TYPE = "VictoryRoadDeluxe.HissatsuLevelRules"
local LISTS = { "no_rank_up_states", "no_rank_up_modes", "max_grade_states" }

local STATES = nil   -- { [list] = { state keys } }

-- every declaration's state lists, read once
local function load()
  if STATES then return STATES end
  STATES = {}
  for _, list in ipairs(LISTS) do STATES[list] = {} end
  local D = VRFW.declarations
  local schema, why = D.schema(TYPE)
  if not schema then
    warn(tostring(why) .. ": no level rule of another mod")
    return STATES
  end
  for _, d in ipairs(D.load(schema, warn)) do
    for _, list in ipairs(LISTS) do
      for _, k in ipairs(type(d.v[list]) == "table" and d.v[list] or {}) do
        if type(k) == "string" and k ~= "" then table.insert(STATES[list], k) end
      end
    end
  end
  return STATES
end

--- The first state of list `list` that is on, nil when none is.
function M.state_on(list)
  for _, k in ipairs(load()[list] or {}) do
    local ok, v = pcall(VRFW.state.get, k)
    if ok and (v == 1 or v == true) then return k end
  end
  return nil
end

--- The first mode of list `list` that is the current one (VRFW.mode_is), nil when none is.
function M.mode_on(list)
  for _, k in ipairs(load()[list] or {}) do
    local ok, on = pcall(VRFW.mode_is, k)
    if ok and on == true then return k end
  end
  return nil
end

--- Why a use counts nothing now: the first current mode of no_rank_up_modes or state of no_rank_up_states that is on;
--- nil when a use counts.
function M.no_rank_up()
  return M.mode_on("no_rank_up_modes") or M.state_on("no_rank_up_states")
end

--- The keys of list `list`, joined for the log.
function M.describe(list)
  return table.concat(load()[list] or {}, ", ")
end

return M
