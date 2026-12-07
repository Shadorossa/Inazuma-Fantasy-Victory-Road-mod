-- Which pool a move is paid from: the running spirit's own moves pay from its pool, the rest pay tension.

local Auras = VRFW.auras

local M = {}

-- Armour moves count as spirit moves: an armour's own move is paid from its keshin's pool.
local WITH_ARMOURS = true

-- True when `id` is a spirit's own move (not an aura).
function M.is_spirit_move(id)
  return Auras.is_spirit_move(id, WITH_ARMOURS) and Auras.type(id) == nil
end

-- The set of own moves of the running form `form` ({ aura, pool_aura }): the aura's, its keshin's and its keshin's armours'.
function M.own_moves(form)
  local set = {}
  if form == nil then return set end
  local function add(aura)
    if aura == nil or aura == 0 then return end
    local move = Auras.aura_move(aura)
    if move ~= nil and move ~= 0 and M.is_spirit_move(move) then set[move] = true end
  end
  add(form.aura)
  add(form.pool_aura)
  for _, armour in ipairs(Auras.armours_of(form.pool_aura)) do add(armour) end
  return set
end

-- How move `skill` of a player running `form` is paid: "spirit" (its pool), "armour_free" (nothing), "keshin_out_peg"
-- (its tension in PEG) or "tension" (the game's own price).
function M.route(config, form, skill, tension_cost)
  if form == nil then return "tension" end
  if M.own_moves(form)[skill] then
    if form.armour and not form.totem and config.armour_moves_free then return "armour_free" end
    return "spirit"
  end
  if not form.armour and not form.totem and config.keshin_moves_all_peg and (tension_cost or 0) > 0 then
    return "keshin_out_peg"
  end
  return "tension"
end

return M
