-- The PE tunables of [config.stamina], [config.tired_motion] and the shared cost scale of [config.points], read once
-- from options.toml only: a missing one stops the script at load with its name (VRFW.settings.of_type).
local M = {}

local setting = VRFW.settings.of_type

-- The [config.stamina] values the stamina script uses.
local function stamina()
  return {
    miximax_multiplier = setting("stamina.miximax_stamina_multiplier", "number"),
    armour_multiplier = setting("stamina.armour_stamina_multiplier", "number"),
    miximax_armour_multiplier = setting("stamina.miximax_armour_stamina_multiplier", "number"),
    awakening_multiplier = setting("stamina.awakening_stamina_multiplier", "number"),
    miximax_untimed = setting("stamina.miximax_untimed", "boolean"),
    free_start_aura_types = VRFW.aura_types(setting("stamina.free_start_aura_types", "table")),
    free_while_out = setting("stamina.stamina_free_while_out", "boolean"),
    end_stamina_factor = setting("stamina.end_stamina_factor", "number"),
    end_stat_factor = setting("stamina.end_stat_factor", "number"),
    end_armour_multiplier = setting("stamina.end_armour_multiplier", "number"),
    end_follows_level = setting("stamina.end_follows_level", "boolean"),
    keshin_points_default = setting("stamina.keshin_points_default", "number"),
    step_ms = setting("stamina.step_ms", "number"),
    cost_scale = setting("points.cost_scale", "number"),
  }
end

-- The [config.tired_motion] values the tired run uses.
local function tired()
  return {
    enabled = setting("tired_motion.enabled", "boolean"),
    run_sets = setting("tired_motion.run_sets", "table"),
    run_weights = setting("tired_motion.run_weights", "table"),
    reroll_each_match = setting("tired_motion.reroll", "string") == "match",
    idle_set = setting("tired_motion.idle_set", "string"),
    idle_at = setting("tired_motion.idle_at", "number"),
    idle_every_s = setting("tired_motion.idle_every_s", "table"),
    idle_for_s = setting("tired_motion.idle_for_s", "table"),
    idle_speed = setting("tired_motion.idle_speed", "number"),
    keepers = setting("tired_motion.keepers", "boolean"),
    cpu = setting("tired_motion.cpu", "boolean"),
    reapply_ms = setting("tired_motion.reapply_ms", "number"),
  }
end

-- Every tunable of the part, grouped by its config table.
function M.read()
  return { stamina = stamina(), tired = tired() }
end

return M
