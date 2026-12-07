-- The PE drain multiplier of one player from the forms that run on him ([config.stamina]).
local M = {}

-- The multiplier of the transformations alone: miximax, armour, both, times the awakening's.
function M.form_multiplier(settings, forms)
  local mult = 1.0
  if forms.miximax and forms.armour then
    mult = settings.miximax_armour_multiplier
  elseif forms.miximax then
    mult = settings.miximax_multiplier
  elseif forms.armour then
    mult = settings.armour_multiplier
  end
  if forms.awakening then mult = mult * settings.awakening_multiplier end
  return mult
end

-- Whether his PE rests while a keshin or an armour is out (Chrono Stone rule; a miximax keeps it draining).
function M.rests(settings, forms)
  return settings.free_while_out and (forms.keshin or forms.armour) and not forms.miximax
end

-- The multiplier the run time gets: 0 while his PE rests, else the form multiplier.
function M.multiplier(settings, forms)
  if M.rests(settings, forms) then return 0 end
  return M.form_multiplier(settings, forms)
end

return M
