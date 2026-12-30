-- vrfw: read_order = "Furor"
-- (no `switch`: while the row `furor` is off the gauge sends no form_start and no phase, and the end of a form that ran is
-- still heard, so `running` never keeps one)
-- Furor > the awakenings on the furor gauge: each running awakening drains its team's gauge at a share of the phase's drain,
-- the team's furor phase ends the awakenings of that team, and a save by a keeper who runs the save awakening adds furor (match-resource.md §7c; the start gate is data in
-- gauge.toml [add.form], the refusal during the phase is Furor/awakenings.toml; the awakenings' own effects hold with Furor
-- on or off: Awakening/awakening_effects.toml).

local GAUGE = "VictoryRoadDeluxe.furor_gauge"
local FRAMEWORK, PHASE_DRAIN = "VRFW", "TeamMomentum.PhaseDrain"
local PREFIX = "match:resource:" .. GAUGE .. ":"
local setting = VRFW.settings.of_type   -- options.toml [config.furor_awakenings], an error when missing
local DIVISOR = setting("furor_awakenings.drain_divisor", "number", 1, 1000)
local SAVE_AURA = setting("furor_awakenings.save_aura", "string")
local SAVE_FUROR = setting("furor_awakenings.save_furor", "number", 0, 100)

local running = {}   -- actor handle -> the awakening (aura id) he runs on the gauge this match
local save_aura_id = nil   -- the id of SAVE_AURA, read once the aura tables load (false = none)

local _, warn = VRFW.logger("furor_awakenings")

-- An awakening started on the gauge: it drains the phase's drain / DIVISOR per live second while it runs.
VRFW.on(PREFIX .. "form_start", function(ev)
  if not (ev.actor and ev.actor.handle) then return nil end
  local phase = VRFW.call_export(FRAMEWORK, PHASE_DRAIN, GAUGE)
  if phase == nil then
    warn(string.format("actor 0x%X: %s has no phase drain, the awakening keeps the gauge as it is", ev.actor.handle, GAUGE))
    return nil
  end
  running[ev.actor.handle] = ev.skill
  local ok, code = VRFW.resource.form(GAUGE, ev.actor.handle, { drain_per_s = phase / DIVISOR })
  if not ok then warn(string.format("actor 0x%X: the awakening's drain was not set (code %s)", ev.actor.handle, tostring(code))) end
  return nil
end)

-- An awakening on the gauge ended (its gauge emptied, its entry pressed again, the phase started).
for _, what in ipairs({ "form_end", "form_empty", "form_cancel" }) do
  VRFW.on(PREFIX .. what, function(ev)
    if ev.actor and ev.actor.handle then running[ev.actor.handle] = nil end
    return nil
  end)
end

VRFW.on("match:start", function()
  running = {}
  return nil
end)

-- The id of the save awakening (nil while the aura tables are not loaded yet).
local function save_aura()
  if save_aura_id == nil and VRFW.auras.load() then
    save_aura_id = VRFW.auras.id(SAVE_AURA) or false
    if SAVE_AURA ~= "" and not save_aura_id then warn("save_aura " .. SAVE_AURA .. " is not an aura of the game: saves add no furor") end
  end
  return save_aura_id
end

-- A keeper who runs the save awakening saved a shot: his team's gauge gets SAVE_FUROR.
if SAVE_AURA ~= "" and SAVE_FUROR > 0 then
  VRFW.on("match:keeper_save", function(ev)
    local hdl = ev.actor and ev.actor.handle
    local aura = hdl and running[hdl]
    if aura == nil or aura ~= save_aura() then return nil end
    local ok, done, code = pcall(VRFW.resource.add, GAUGE, hdl, SAVE_FUROR)
    if not ok or not done then warn(string.format("actor 0x%X: the save's furor was not added (%s)", hdl, tostring(ok and code or done))) end
    return nil
  end)
end

-- The team's furor phase started: every awakening of that team ends.
VRFW.on("script:signal:" .. GAUGE .. ".phase", function(ev)
  local hdl = ev.actor and ev.actor.handle
  if hdl == nil or hdl == 0 then
    warn("the furor phase started with no known player of its team: its awakenings keep running")
    return nil
  end
  local ok, code = VRFW.resource.form_end(GAUGE, hdl, true)
  if not ok then warn(string.format("team of actor 0x%X: its awakenings were not ended (code %s)", hdl, tostring(code))) end
  return nil
end)
