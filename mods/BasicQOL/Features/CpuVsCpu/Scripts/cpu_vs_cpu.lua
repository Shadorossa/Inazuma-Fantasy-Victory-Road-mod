-- vrfw: allow = ["effects", "flags"]
-- BasicQOL's scripts of CPU vs CPU (docs/mods/basicqol.md).
-- CPU vs CPU (option row `cpu_vs_cpu`): Battle Bay matches, and matches against a beaten rival at the difficulties
-- options.toml [config.cpu_vs_cpu] names, start in Commander mode; your team then plays the rival's AI profiles, so both
-- teams play the difficulty the rival's difficulty list row holds ([[VRFW.Match.AiLevels]] builds the rival's profiles
-- at that level). While it runs, each team's strength swings in «moments» (lib/cpu_vs_cpu_momentum.lua,
-- [config.cpu_vs_cpu.momentum]), and each team has a manager (lib/cpu_vs_cpu_manager.lua, [config.cpu_vs_cpu.manager]):
-- attitude, playing styles, substitutions, supertactics, the Furor phase and formation changes. The row
-- `cpu_vs_cpu_speed` sets the game speed. Native side: Features/CpuVsCpu/cpu_vs_cpu.toml.
local log, warn = VRFW.logger("cpu vs cpu")
local Momentum = require "lib/cpu_vs_cpu_momentum"
local Manager = require "lib/cpu_vs_cpu_manager"

local OPTION = "cpu_vs_cpu"
local SPEED_OPTION = "cpu_vs_cpu_speed"
local HOOK_GATE = "BasicQOL.CoachModeGate"
local HOOK_COACH_AI = "BasicQOL.CoachAISet"
local GATE_TABLE = "BasicQOL.AutoCommander"
local WHY_TABLE = "BasicQOL.AutoCommanderWhy"
local SPEED_BUFFER = "BasicQOL.CommanderSpeed"
local PATCH_SPEED_GATE = "BasicQOL.CommanderSpeedGate"
local PATCH_SPEED_FACTOR = "BasicQOL.CommanderSpeedFactor"
-- Match info flag: the game itself starts the match in Commander mode.
local FORCED_FLAG = VRFW.game.field("Match.ForcedCommanderFlag")
-- Match info: its flags word and the match row's id (the soccer_game_config key hash), by their profile fields (the
-- same fields Career reads).
local MATCH_FLAGS = VRFW.game.field("MatchInfo.Flags")
local MATCH_GAME = VRFW.game.field("MatchInfo.Game")
local MATCH_DIFFICULTY = VRFW.game.field("MatchInfo.Difficulty")
local MATCH_USER_TEAM = VRFW.game.field("MatchInfo.UserTeam")
-- The coach AI object (TeamAI + 0x12440): its team at +0.
local COACH_AI_TEAM = 0x0
local MODE_COMMANDER = 1
-- The request flags the game writes when the player picks Commander mode.
local SET_FLAGS = 2
local CLEAR_FLAGS = 0xC00
-- The speed buffer's 0 keeps the game's own Commander speed rule.
local GAME_RULE = 0
-- The momentum seed that means «the gameplay stream» (the match seed's in a synced match).
local SEED_GAMEPLAY = 0
local TEAMS = { 0, 1 }

local config = {
  always_games = VRFW.config("cpu_vs_cpu.always_games"),
  beaten_only_contexts = VRFW.config("cpu_vs_cpu.beaten_only_contexts"),
  beaten_only_difficulties = VRFW.config("cpu_vs_cpu.beaten_only_difficulties"),
  never_modes = VRFW.config("cpu_vs_cpu.never_modes"),
  speed_min = VRFW.config("cpu_vs_cpu.speed_min"),
  speed_max = VRFW.config("cpu_vs_cpu.speed_max"),
}
for key, value in pairs(config) do
  if value == nil then
    warn("options.toml [config.cpu_vs_cpu] " .. key .. " missing: CPU vs CPU is off")
    config = nil
    break
  end
end

-- The momentum settings, or nil (no moments) when one is missing.
local function read_momentum_settings()
  local raw = VRFW.config("cpu_vs_cpu.momentum")
  if type(raw) ~= "table" then
    warn("options.toml [config.cpu_vs_cpu.momentum] missing: no moments")
    return nil
  end
  local settings = { stats = raw.stats, seed = tonumber(raw.seed), apply_step = tonumber(raw.apply_step),
    reapply_seconds = tonumber(raw.reapply_seconds) }
  for _, key in ipairs(Momentum.SETTINGS) do
    settings[key] = tonumber(raw[key])
  end
  for key, value in pairs(settings) do
    if value == nil then
      warn("options.toml [config.cpu_vs_cpu.momentum] " .. key .. " missing: no moments")
      return nil
    end
  end
  if type(settings.stats) ~= "table" or settings.apply_step <= 0 or settings.phase_seconds_min > settings.phase_seconds_max then
    warn("options.toml [config.cpu_vs_cpu.momentum]: stats must be a list, apply_step above 0, phase_seconds_min <= phase_seconds_max: no moments")
    return nil
  end
  return settings
end
local momentum_settings = read_momentum_settings()

-- The manager settings, or nil (no manager) when one is missing.
local function read_manager_settings()
  local settings, why = Manager.check(VRFW.config("cpu_vs_cpu.manager"))
  if settings == nil then
    warn("options.toml [config.cpu_vs_cpu.manager]: " .. tostring(why) .. ": no manager")
  end
  return settings
end
local manager_settings = read_manager_settings()

-- The AI profiles both teams play for the whole CPU vs CPU match, under the manager's (options.toml [config.cpu_vs_cpu]
-- finishing_profiles, Features/CpuVsCpu/cpu_vs_cpu_finishing.toml); empty when the key is missing.
local function read_finishing_profiles()
  local names = VRFW.config("cpu_vs_cpu.finishing_profiles")
  if type(names) ~= "table" then
    warn("options.toml [config.cpu_vs_cpu] finishing_profiles missing: both teams shoot as their own AI decides")
    return {}
  end
  return names
end
local finishing_profiles = read_finishing_profiles()

-- The stamina resources of the manager ([config.cpu_vs_cpu.manager] stamina_resources) and its Furor gauge (from
-- [config.cpu_vs_cpu.manager.victory_road_deluxe], read only while Victory Road Deluxe is loaded: empty without it).
local function gauges()
  local own = manager_settings.victory_road_deluxe or {}
  return { stamina_resources = manager_settings.stamina_resources, furor = own.furor or {} }
end

-- Your team plays the rival's AI profiles this match.
local mirrored = false
-- The factor's address once both speed patches are written; true once a patch failed (the game's code stays).
local speed_cell = nil
local speed_failed = false
local speed_shown = nil

local function speed_patches()
  if speed_cell ~= nil then
    return true
  end
  if speed_failed then
    return false
  end
  speed_failed = true
  local cell = VRFW.memory.buffer(SPEED_BUFFER, 4)
  if cell == nil then
    warn("no speed buffer: the game's Commander speed")
    return false
  end
  VRFW.memory.write("f32", cell, GAME_RULE)
  local ok_gate, gate_written = pcall(VRFW.patch.apply, PATCH_SPEED_GATE, { imm = { { at = 2, width = "u64", value = cell } } })
  if not (ok_gate and gate_written) then
    warn("speed gate not written (" .. tostring(gate_written) .. "): the game's Commander speed")
    return false
  end
  local ok_factor, factor_written = pcall(VRFW.patch.apply, PATCH_SPEED_FACTOR)
  if not (ok_factor and factor_written) then
    warn("speed factor not written (" .. tostring(factor_written) .. "): the game's Commander speed")
    return false
  end
  speed_failed = false
  speed_cell = cell
  return true
end

-- The row's factor within [speed_min, speed_max] (x1 = normal speed).
local function chosen_speed()
  local v = tonumber(VRFW.option(SPEED_OPTION)) or 1.0
  return math.max(config.speed_min, math.min(v, config.speed_max))
end

local function set_speed(factor)
  if (factor == nil and speed_cell == nil) or not speed_patches() then
    return
  end
  VRFW.memory.write("f32", speed_cell, factor or GAME_RULE)
  if speed_shown ~= factor then
    speed_shown = factor
    log("CPU vs CPU speed " .. (factor and ("x" .. tostring(factor)) or "of the game's rule"))
  end
end

-- The match rows (game keys) whose matches always start in Commander mode, gate open.
local always = nil
local function always_set()
  if always then
    return always
  end
  always = {}
  for _, key in ipairs(config.always_games) do
    always[VRFW.crc32(key)] = true
  end
  return always
end

-- The match difficulties of the beaten-only rule: named ones, and every one of a named context (the framework's
-- match difficulty table, merged over every mod).
local beaten = nil
local function beaten_set()
  if beaten then
    return beaten
  end
  local contexts, names = {}, {}
  for _, c in ipairs(config.beaten_only_contexts) do
    contexts[c] = true
  end
  for _, n in ipairs(config.beaten_only_difficulties) do
    names[n] = true
  end
  beaten = {}
  for name, row in pairs(VRFW.match.difficulty.rows()) do
    local hit = names[name] == true
    for _, c in ipairs(type(row.Contexts) == "table" and row.Contexts or {}) do
      hit = hit or contexts[c] == true
    end
    if hit and tonumber(row.Difficulty) then
      beaten[tonumber(row.Difficulty)] = true
    end
  end
  if next(beaten) == nil then
    warn("no match difficulty found for the beaten-only rule")
  end
  return beaten
end

-- CPU vs CPU plays this match: the option row is on, or the match is one of other teams the player only watches.
local function option_on()
  return config ~= nil and ((tonumber(VRFW.option(OPTION)) or 0) ~= 0 or VRFW.match.watched.on())
end

-- The running match's flags, row and difficulty, or nil when not readable.
local function match_info()
  local info = VRFW.game.basicqol_match_info()
  if info == nil then
    return nil
  end
  local flags, game, difficulty = VRFW.memory.read("u32", info + MATCH_FLAGS), VRFW.memory.read("u32", info + MATCH_GAME), VRFW.memory.read("u8", info + MATCH_DIFFICULTY)
  if flags == nil or game == nil or difficulty == nil then
    return nil
  end
  return { info = info, flags = flags, game = game, difficulty = difficulty }
end

local function gate(open)
  if open then
    VRFW.native.table_set(WHY_TABLE, 0, 1)
    VRFW.native.table_set(GATE_TABLE, 0, 0)
  else
    VRFW.native.table_clear(WHY_TABLE)
    VRFW.native.table_clear(GATE_TABLE)
  end
end

-- Whether the game's own gate lets the player enter Commander mode (the rival was beaten).
local function game_allows()
  if not VRFW.is_on(HOOK_GATE) then
    return false
  end
  local ok, blocked = pcall(VRFW.hook.original, HOOK_GATE, 0)
  return ok and (blocked == false or blocked == 0)
end

local function in_mode(keys)
  for _, k in ipairs(keys) do
    if VRFW.mode_is(k) then
      return true
    end
  end
  return false
end

-- "always", "beaten" or nil (the game's rules), and why.
local function classify(m)
  if always_set()[m.game] then
    return "always", "always-Commander row"
  end
  if not beaten_set()[m.difficulty] then
    return nil, "difficulty " .. m.difficulty .. " not under the rule"
  end
  if in_mode(config.never_modes) then
    return nil, "mode " .. tostring(VRFW.mode())
  end
  if game_allows() then
    return "beaten", "difficulty " .. m.difficulty .. ", rival beaten"
  end
  return nil, "difficulty " .. m.difficulty .. ", rival not beaten"
end

-- ------------------------------------------------------------------------------------------------ moments

-- The running swings (nil while CPU vs CPU is not on), the factor last written per team, the seconds to the next
-- rewrite (substitutes), the last score seen and whether a write failure was reported this match.
local swings = nil
local written = {}
local reapply_in = 0
local last_score = nil
local write_warned = false

-- A draw function for this match's swings: the gameplay stream, or a stream of the configured seed.
local function momentum_draw()
  if momentum_settings.seed == SEED_GAMEPLAY then
    return VRFW.random.float
  end
  local stream = VRFW.random.seeded(momentum_settings.seed)
  return function()
    return stream:float()
  end
end

-- The handles of a team's players on the pitch.
local function pitch_handles(team)
  local handles = {}
  for _, player in ipairs(VRFW.ai.players(team)) do
    handles[#handles + 1] = player.handle
  end
  return handles
end

-- Writes a strength factor on every swinging stat of a team's players on the pitch.
local function write_strength(team, factor)
  local handles = pitch_handles(team)
  if #handles == 0 then
    return
  end
  for _, stat in ipairs(momentum_settings.stats) do
    local _, why = VRFW.match.set_stat({ stat = stat, mult = factor, handles = handles })
    if why and not write_warned then
      write_warned = true
      warn("moment of team " .. team .. " not written (" .. tostring(why) .. ")")
    end
  end
end

-- A factor rounded to the configured step, so small drifts do not rewrite the stats every frame.
local function rounded(factor)
  local step = momentum_settings.apply_step
  return math.floor(factor / step + 0.5) * step
end

local function start_moments()
  if momentum_settings == nil or swings ~= nil then
    return
  end
  swings = Momentum.new(momentum_settings, momentum_draw())
  written, reapply_in, last_score, write_warned = {}, 0, nil, false
  log(string.format("moments on: up to %+.0f %% per team, phases of %.0f-%.0f live s", momentum_settings.amplitude * 100,
    momentum_settings.phase_seconds_min, momentum_settings.phase_seconds_max))
end

-- Ends the moments; with restore, both teams get their own strength back.
local function stop_moments(restore)
  if swings == nil then
    return
  end
  if restore then
    for _, team in ipairs(TEAMS) do
      write_strength(team, 1)
    end
  end
  swings = nil
  log("moments off" .. (restore and ": both teams at their own strength" or ""))
end

-- A goal seen in the frame's score: the scorer and the other team get their goal phases.
local function watch_goals(score)
  if type(score) ~= "table" then
    return
  end
  local now = { tonumber(score[1]) or 0, tonumber(score[2]) or 0 }
  if last_score ~= nil then
    for _, team in ipairs(TEAMS) do
      if now[team + 1] > last_score[team + 1] then
        local surges = swings:goal(team)
        log(string.format("goal by team %d: team %d %s", team, 1 - team, surges and "surges" or "collapses"))
      end
    end
  end
  last_score = now
end

local function write_moments(seconds)
  reapply_in = reapply_in - seconds
  local refresh = reapply_in <= 0
  if refresh then
    reapply_in = momentum_settings.reapply_seconds
  end
  for _, team in ipairs(TEAMS) do
    local factor = rounded(swings:factor(team))
    if refresh or written[team] ~= factor then
      if written[team] ~= factor then
        log(string.format("team %d moment: x%.2f", team, factor))
      end
      written[team] = factor
      write_strength(team, factor)
    end
  end
end

-- One match frame of the momentum swings (nothing while they do not run).
local function moments_tick(match)
  if swings == nil or match == nil then
    return
  end
  watch_goals(match.score)
  swings:step(VRFW.match.live.live_time_step(match))
  write_moments(tonumber(match.dt) or 0)
end

VRFW.on("match:end", function()
  stop_moments(true)
  return nil
end)

-- ------------------------------------------------------------------------------------------------ the managers

-- Each team's manager while CPU vs CPU runs (nil otherwise), the overlay laid on each team, the players' form and
-- bookings this match, the live seconds to the next decision and the last match frame.
local managers = nil
local overlay_laid = {}
local form = {}
local booked = {}
local decide_in = 0
local last_frame = nil
-- The formation ids the manager may use (false = every named formation), read once.
local allowed_formations = nil

local function manager_draw()
  if manager_settings.seed == SEED_GAMEPLAY then
    return VRFW.random.float
  end
  local stream = VRFW.random.seeded(manager_settings.seed)
  return function()
    return stream:float()
  end
end

local function allowed_formation_set()
  if allowed_formations == nil then
    local keys = manager_settings.formation.allowed
    allowed_formations = false
    if type(keys) == "table" and #keys > 0 then
      allowed_formations = {}
      for _, key in ipairs(keys) do
        allowed_formations[VRFW.crc32(key)] = true
      end
    end
  end
  return allowed_formations or nil
end

-- The rule flags that leave the Furor start to the manager while CPU vs CPU runs.
local function set_furor_flags(on)
  for _, flag in ipairs(gauges().furor.own_rules_off_flags or {}) do
    if on then
      VRFW.set_flag(flag)
    else
      VRFW.clear_flag(flag)
    end
  end
end

local function start_managers()
  if manager_settings == nil or managers ~= nil then
    return
  end
  local draw = manager_draw()
  managers = { [0] = Manager.new(manager_settings, draw), [1] = Manager.new(manager_settings, draw) }
  overlay_laid, form, booked, decide_in, last_frame = {}, {}, {}, 0, nil
  set_furor_flags(true)
  log("managers on: both teams decide every " .. manager_settings.decide_seconds .. " live s")
end

-- Takes the overlay (finishing, band and style) off both teams.
local function clear_overlays()
  for _, team in ipairs(TEAMS) do
    if overlay_laid[team] and overlay_laid[team] ~= "" then
      VRFW.ai.overlay_profiles(team, nil)
    end
  end
  overlay_laid = {}
end

local function stop_managers()
  clear_overlays()
  if managers == nil then
    return
  end
  set_furor_flags(false)
  managers = nil
  log("managers off: both teams play their own AI")
end

VRFW.on("match:end", function()
  stop_managers()
  return nil
end)

-- Form: the good and bad events of each player this match.
local function note_form(ev, amount)
  if managers and ev.actor and ev.actor.handle then
    form[ev.actor.handle] = (form[ev.actor.handle] or 0) + amount
  end
  return nil
end
if manager_settings then
  for _, trigger in ipairs({ "match:duel_won", "match:keeper_save", "match:block_won", "match:goal" }) do
    VRFW.on(trigger, function(ev) return note_form(ev, manager_settings.substitutions.good_event) end)
  end
  VRFW.on("match:duel_lost", function(ev) return note_form(ev, -manager_settings.substitutions.bad_event) end)
end
VRFW.on("match:card_shown", function(ev)
  if managers and ev.actor and ev.actor.handle then
    booked[ev.actor.handle] = true
  end
  return nil
end)

-- The share of the match played (0..1), from the period service (a per-half or a running clock).
local function share_played()
  local p = VRFW.match.period()
  local length, halves = p and tonumber(p.length) or 0, p and tonumber(p.halves) or 0
  if length <= 0 or halves <= 0 then
    return 0
  end
  local half, clock = math.max(1, tonumber(p.half) or 1), tonumber(p.clock) or 0
  local in_half = clock > length and clock - (half - 1) * length or clock
  return math.max(0, math.min(1, ((half - 1) + math.min(1, in_half / length)) / halves))
end

-- Whether the team holds the ball, and where it is: -1 the team's own goal .. 1 the goal it attacks.
local function ball_zone(team)
  local _, holder, _, z = VRFW.ai.ball()
  local field, sign = VRFW.match.pitch.field(), VRFW.match.pitch.attack_sign(team)
  if z == nil or field == nil or sign == 0 or (tonumber(field.half_z) or 0) <= 0 then
    return holder == team, 0
  end
  return holder == team, math.max(-1, math.min(1, (z - field.centre_z) * sign / field.half_z))
end

-- A player's stamina ratio from the first stamina resource that knows him (nil = none).
local function stamina_of(handle)
  for _, key in ipairs(gauges().stamina_resources or {}) do
    local ok, gauge = pcall(VRFW.resource.get, key, handle)
    if ok and gauge then
      return gauge.ratio
    end
  end
  return nil
end

-- The overlay of the finishing profiles, the team's attitude band and its playing style, laid when it changes.
local function lay_overlay(team, band_profile, style)
  local names = {}
  for _, name in ipairs(finishing_profiles) do
    names[#names + 1] = name
  end
  for _, name in ipairs({ band_profile, style and style.profile or "" }) do
    if name ~= "" then
      names[#names + 1] = name
    end
  end
  local key = table.concat(names, " < ")
  if overlay_laid[team] == key then
    return
  end
  local laid, why = VRFW.ai.overlay_profiles(team, names)
  overlay_laid[team] = key
  if laid then
    log(string.format("team %d plays [%s]", team, key))
  else
    warn(string.format("team %d overlay [%s] not laid (%s)", team, key, tostring(why)))
  end
end

-- Tries the team's ready supertactics in a drawn order until the game takes one.
local function try_tactic(team, manager, kind)
  local ready = {}
  for _, slot in ipairs(VRFW.ai.tactics(team)) do
    if slot.ready then
      ready[#ready + 1] = slot
    end
  end
  for i = #ready, 2, -1 do
    local j = math.floor(manager.draw() * i) + 1
    ready[i], ready[j] = ready[j], ready[i]
  end
  manager:tactic_tried()
  for _, slot in ipairs(ready) do
    local queued, why = VRFW.ai.use_tactic(team, slot.slot)
    if queued then
      log(string.format("team %d %s supertactic: slot %d (0x%08X)", team, kind, slot.slot, slot.tactic))
      return
    elseif why then
      warn(string.format("team %d supertactic slot %d: %s", team, slot.slot, tostring(why)))
    end
  end
end

-- Starts the team's Furor phase when its gauge is full and the moment is good.
local function try_furor(team, manager, moment)
  local f = gauges().furor
  if f.gauge == nil then
    return
  end
  local side = team == (last_frame and last_frame.user_team) and "user" or "rival"
  local full = VRFW.flag(f.gauge .. "." .. side .. ".full")
  moment.gauge_full = full ~= nil and full ~= false and full ~= 0
  if not manager:furor_moment(moment) then
    return
  end
  local players = VRFW.ai.players(team)
  if players[1] then
    VRFW.signal(f.gauge .. ".start", players[1].handle)
    log(string.format("team %d starts the Furor phase (goal difference %d)", team, moment.goal_difference))
  end
end

-- Asks for a substitution when one is worth it (never in a match whose script directs its players: only the game
-- changes that line-up).
local function try_substitution(team, manager, squad, share)
  if VRFW.match.scripted() then
    return
  end
  local s = manager_settings.substitutions
  local out, incoming, need = manager:substitution({
    squad = squad, share_played = share, stamina = stamina_of,
    form = function(handle) return form[handle] end,
    booked = function(handle) return booked[handle] == true end,
    keeper_kept = s.keep_keeper ~= false, captain_kept = s.keep_captain ~= false,
  })
  if not out then
    return
  end
  local asked, why = VRFW.ai.substitute(team, out.handle, incoming.handle)
  if asked then
    manager:substitution_asked()
    manager.swaps_wanted = true
    log(string.format("team %d substitution asked: 0x%08X (%s, need %.2f) -> 0x%08X (%s)", team, out.handle, out.role, need, incoming.handle, incoming.own_role))
  else
    warn(string.format("team %d substitution refused: %s", team, tostring(why)))
  end
end

-- At a dead ball: the players swap to where they fit (after a formation change or a substitution), else the formation
-- may change.
local function at_dead_ball(team, manager, squad, attitude)
  if manager.swaps_wanted then
    manager.swaps_wanted = false
    local pitch = {}
    for _, m in ipairs(squad) do
      if m.on_pitch then
        pitch[#pitch + 1] = m
      end
    end
    for _, swap in ipairs(manager:swaps(pitch)) do
      local done, why = VRFW.ai.swap_positions(team, swap[1], swap[2])
      log(string.format("team %d swaps 0x%08X and 0x%08X (gain %.2f): %s", team, swap[1], swap[2], swap[3], done and "done" or tostring(why)))
    end
    return
  end
  local current = VRFW.ai.formation(team)
  if current == nil then
    return
  end
  local next_formation, target = manager:formation(VRFW.ai.formations(), current, attitude, allowed_formation_set())
  if next_formation then
    local done, why = VRFW.ai.set_formation(team, next_formation)
    if done then
      manager:formation_changed()
    end
    log(string.format("team %d formation 0x%08X -> 0x%08X (attitude %.2f, depth target %.2f): %s", team, current, next_formation, attitude, target, done and "asked" or tostring(why)))
  end
end

-- One decision of a team's manager.
local function decide(team, frame)
  local manager = managers[team]
  local score = type(frame.score) == "table" and frame.score or {}
  local goal_difference = (tonumber(score[team + 1]) or 0) - (tonumber(score[2 - team]) or 0)
  local share = share_played()
  local swing = swings and (swings:factor(team) - 1) or 0
  local attitude = manager:attitude(goal_difference, share, swing)
  local style, style_changed = manager:playing_style(attitude)
  if style_changed then
    log(string.format("team %d style: %s", team, style and style.name or "none"))
  end
  local _, band_profile = manager:attitude_band(attitude)
  lay_overlay(team, band_profile, style)
  local in_play = VRFW.match.live.in_play(frame)
  if in_play then
    local has_ball, zone = ball_zone(team)
    local kind = manager:tactic_moment({ attitude = attitude, has_ball = has_ball, zone = zone })
    if kind then
      try_tactic(team, manager, kind)
    end
    try_furor(team, manager, { has_ball = has_ball, zone = zone, goal_difference = goal_difference, share_played = share })
  end
  local squad = VRFW.ai.squad(team)
  try_substitution(team, manager, squad, share)
  if tonumber(frame.soccer_state) == VRFW.match.live.states().restart then
    at_dead_ball(team, manager, squad, attitude)
  end
end

-- One match frame of the two managers (nothing while they do not run).
local function managers_tick(frame)
  if managers == nil or frame == nil then
    return
  end
  last_frame = frame
  local seconds = VRFW.match.live.live_time_step(frame)
  for _, team in ipairs(TEAMS) do
    managers[team]:step(seconds)
  end
  decide_in = decide_in - (tonumber(frame.dt) or 0)
  if decide_in > 0 then
    return
  end
  decide_in = manager_settings.decide_seconds
  for _, team in ipairs(TEAMS) do
    local ok, why = pcall(decide, team, frame)
    if not ok then
      warn(string.format("team %d manager: %s", team, tostring(why)))
    end
  end
end

-- One frame subscriber for both: the momentum swings, then the managers.
VRFW.on("frame:tick", function(ev)
  moments_tick(ev.match)
  managers_tick(ev.match)
  return nil
end)

-- ------------------------------------------------------------------------------------------------ the start

local function on_init(ev)
  gate(false)
  mirrored = false
  stop_moments(false)
  set_speed(nil)
  if not option_on() then
    return nil
  end
  local m = match_info()
  if m == nil then
    log(ev.hook .. ": no match info: the game's rules")
    return nil
  end
  local kind, why = classify(m)
  if kind == nil then
    log(string.format("%s: game 0x%08X: %s: the game's rules", ev.hook, m.game, why))
    return nil
  end
  set_speed(chosen_speed())
  local gate_opened = kind == "always" and bit32.band(m.flags, FORCED_FLAG) == 0
  if gate_opened then
    gate(true)
  end
  local mode, request = ev.args[1], ev.args[2]
  if mode ~= 0 or request == nil or request == 0 then
    log(string.format("%s asks mode %s: left as it is", ev.hook, tostring(mode)))
    return nil
  end
  if not (VRFW.memory.write("u32", request, SET_FLAGS) and VRFW.memory.write("u32", request + 4, CLEAR_FLAGS)) then
    warn("the request's flags could not be written: Commander mode without them")
  end
  log(string.format("%s: game 0x%08X (%s): the match starts in Commander mode (gate opened: %s)", ev.hook, m.game, why, tostring(gate_opened)))
  return { args = { [1] = MODE_COMMANDER } }
end

-- ------------------------------------------------------------------------------------------------ the shot tally

-- Each team's shots and shots with a move while CPU vs CPU runs (nil otherwise); logged with the score at the end.
local tally = nil

local function start_tally()
  tally = { [0] = { shots = 0, moves = 0 }, [1] = { shots = 0, moves = 0 } }
end

VRFW.on("match:shot_start", function(ev)
  local team = tally and ev.actor and ev.actor.team
  local count = team and tally[team]
  if count then
    count.shots = count.shots + 1
    if (tonumber(ev.skill) or 0) ~= 0 then
      count.moves = count.moves + 1
    end
  end
  return nil
end)

VRFW.on("match:end", function(ev)
  if tally == nil then
    return nil
  end
  local score = ev.match and ev.match.score or {}
  log(string.format("CPU vs CPU result %s-%s: team 0 %d shots (%d with a move), team 1 %d shots (%d with a move)",
    tostring(score[1] or "?"), tostring(score[2] or "?"), tally[0].shots, tally[0].moves, tally[1].shots, tally[1].moves))
  tally = nil
  return nil
end)

VRFW.on("hook:BasicQOL.CoachModeInit", on_init)
VRFW.on("hook:BasicQOL.CoachModeInit2", on_init)

-- Commander mode entered: your team plays the rival's AI profiles (the rival's difficulty level) and the moments start;
-- left: the game's AI comes back and both teams get their own strength.
VRFW.on("hook:" .. HOOK_COACH_AI, function(ev)
  local object, on = ev.args[1], ev.args[2]
  local info = VRFW.game.basicqol_match_info()
  local team = VRFW.memory.read("u8", object + COACH_AI_TEAM)
  if info == nil or team == nil or team ~= VRFW.memory.read("u8", info + MATCH_USER_TEAM) then
    return nil
  end
  if on ~= 0 then
    if not option_on() then
      return nil
    end
    local names, why = VRFW.ai.mirror_profiles("user", "rival")
    mirrored = names ~= nil
    log(names and ("CPU vs CPU: your team plays the rival's AI at its difficulty [" .. names .. "]") or ("CPU vs CPU: the game's Commander AI (" .. tostring(why) .. ")"))
    start_moments()
    start_managers()
    for _, t in ipairs(TEAMS) do
      lay_overlay(t, "", nil)
    end
    start_tally()
  else
    stop_moments(true)
    stop_managers()
    tally = nil
    if mirrored then
      mirrored = false
      VRFW.ai.reset_profiles("user")
      log("Commander mode off: your team's AI is the game's again")
    end
  end
  return nil
end)
