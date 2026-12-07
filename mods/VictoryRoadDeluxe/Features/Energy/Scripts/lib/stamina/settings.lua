-- The PE tunables of [config.stamina], [config.tired_motion] and the shared cost scale of [config.points], read once.
local M = {}

local config = VRFW.config

-- The [config.stamina] values the stamina script uses.
local function stamina()
  return {
    miximax_multiplier = config("stamina.miximax_stamina_multiplier", 1.25),
    armour_multiplier = config("stamina.armour_stamina_multiplier", 1.05),
    miximax_armour_multiplier = config("stamina.miximax_armour_stamina_multiplier", 1.30),
    awakening_multiplier = config("stamina.awakening_stamina_multiplier", 1.05),
    miximax_untimed = config("stamina.miximax_untimed", true),
    free_start_aura_types = config("stamina.free_start_aura_types", { 2, 6 }),
    free_while_out = config("stamina.stamina_free_while_out", true),
    end_stamina_factor = config("stamina.end_stamina_factor", 0.3),
    end_stat_factor = config("stamina.end_stat_factor", 0.00133),
    end_armour_multiplier = config("stamina.end_armour_multiplier", 1.2),
    end_follows_level = config("stamina.end_follows_level", true),
    keshin_points_default = config("stamina.keshin_points_default", 200),
    step_ms = config("stamina.step_ms", 100),
    cost_scale = config("points.cost_scale", 0.75),
  }
end

-- The [config.tired_motion] values the tired run uses.
local function tired()
  return {
    enabled = config("tired_motion.enabled", true),
    run_sets = config("tired_motion.run_sets", { "tired_cs", "tired_vr" }),
    run_weights = config("tired_motion.run_weights", { 1.0, 1.0 }),
    reroll_each_match = config("tired_motion.reroll", "episode") == "match",
    idle_set = config("tired_motion.idle_set", "tired_idle"),
    idle_at = config("tired_motion.idle_at", 0.0),
    idle_every_s = config("tired_motion.idle_every_s", { 6.0, 14.0 }),
    idle_for_s = config("tired_motion.idle_for_s", { 1.2, 2.4 }),
    idle_speed = config("tired_motion.idle_speed", 0.0),
    keepers = config("tired_motion.keepers", false),
    cpu = config("tired_motion.cpu", true),
    reapply_ms = config("tired_motion.reapply_ms", 500),
  }
end

-- Every tunable of the part, grouped by its config table.
function M.read()
  return { stamina = stamina(), tired = tired() }
end

return M
