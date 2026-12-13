-- The PE a keshin run costs once when it is over (Chrono Stone rule, [config.stamina] end_* keys).
local M = {}

-- A finite number at or above 0, else 0.
local function non_negative(value)
  if type(value) ~= "number" or value ~= value or value == math.huge then return 0 end
  return math.max(value, 0)
end

-- The charge of a run: factor x KP x (1 - stat factor x physical) x cost scale, x the armour multiplier after an armour, x the level
-- ratio (1 when the charge does not follow the level).
function M.amount(settings, run)
  local physical_share = math.max(1 - non_negative(settings.end_stat_factor) * non_negative(run.physical), 0)
  local armour = run.armour and non_negative(settings.end_armour_multiplier) or 1
  local level = non_negative(run.level_ratio)
  return non_negative(settings.end_stamina_factor) * non_negative(run.keshin_points) * physical_share
    * non_negative(settings.cost_scale) * armour * level
end

return M
