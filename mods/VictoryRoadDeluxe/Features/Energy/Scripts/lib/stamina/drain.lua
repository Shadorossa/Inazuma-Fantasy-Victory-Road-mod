-- The PE drain multiplier of one player from the forms that run on him ([config.stamina]).
local M = {}

-- 0 while a keshin or an armour is out, under a miximax too (Chrono Stone rule: his PE rests and the run is paid once
-- at its end, end_charge.lua); else the miximax's multiplier times the awakening's.
function M.multiplier(settings, forms)
  if forms.keshin or forms.armour then return 0 end
  local mult = 1.0
  if forms.miximax then mult = mult * settings.miximax_multiplier end
  if forms.awakening then mult = mult * settings.awakening_multiplier end
  return mult
end

return M
