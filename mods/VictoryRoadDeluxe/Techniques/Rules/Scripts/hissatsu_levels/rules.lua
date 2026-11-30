-- The level rules declared as data (VictoryRoadDeluxe.HissatsuLevelRules): the mode states in which uses count nothing
-- (modes not played with the user's real team, such as BattleBay) or moves play at their last grade.

local _, warn = VRFW.logger("VictoryRoadDeluxe.hissatsu_levels")

local M = {}

local TYPE = "VictoryRoadDeluxe.HissatsuLevelRules"
local LISTS = { "no_rank_up_states", "max_grade_states" }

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

--- The state keys of list `list`, joined for the log.
function M.describe(list)
  return table.concat(load()[list] or {}, ", ")
end

return M
