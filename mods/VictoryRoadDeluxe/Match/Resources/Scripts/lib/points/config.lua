-- The [config.points] tunables of the keshin, armour and totem pools (the Chrono Stone cost model, the only one).

local M = {}

-- Reads the tunables once; every value is checked against the type and range of its default.
function M.read()
  local c = {
    move_tension_free = VRFW.config("points.move_tension_free", true),
    cost_scale = VRFW.config("points.cost_scale", 0.75, 0),
    armour_drain_factor = VRFW.config("points.armour_drain_factor", 0.025, 0),
    default_atk = VRFW.config("points.default_atk", 80, 0),
    armour_first_refill = VRFW.config("points.armour_first_refill", 0.30, 0, 1),
    armour_moves_free = VRFW.config("points.armour_moves_free", true),
    keshin_moves_cost = string.lower(VRFW.config("points.keshin_moves_cost", "own")),
    armour_keshin_move = VRFW.config("points.armour_keshin_move", false),
    minimum_time_left_s = VRFW.config("points.minimum_time_left_s", 0.5, 0),
    empty_below = VRFW.config("points.empty_below", 0.001, 0),
    full_time_fallback_s = VRFW.config("points.full_time_fallback_s", 60, 1),
  }
  -- The armour blocks the keshin's own move unless the tunable allows it.
  c.armour_blocks_keshin_move = not c.armour_keshin_move
  -- A keshin out pays the tension of every move of its player from its pool.
  c.keshin_moves_all_peg = c.keshin_moves_cost == "peg"
  return c
end

-- The armour drain per live second of a pool with `pool_max` and a keshin with `atk`.
function M.armour_drain_per_s(c, pool_max, atk)
  return (math.max(pool_max, 0) + math.max(atk, 0)) * c.armour_drain_factor * c.cost_scale
end

return M
