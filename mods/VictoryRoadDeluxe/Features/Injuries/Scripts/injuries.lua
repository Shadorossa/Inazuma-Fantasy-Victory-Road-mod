-- vrfw: read_order = "Injuries", if_option = "injuries", allow = ["effects", "flags"]
-- the injury rule (row injuries, [config.injuries]): grants the injury passive (rule flags + its signal), holds the red
-- ring (character effect) and asks the CPU's substitutions
-- Injuries (row injuries, docs/mods/victoryroaddeluxe-injuries.md): a hard contact of a match may injure the player who
-- takes it, for the rest of that match only (nothing is saved). The chance of each kind of contact, and how a move's
-- power, the physique difference and the victim's fatigue raise it, are [config.injuries]; the row injury_chance
-- scales every chance. Each injury raises the player's level of the granted passive VictoryRoadDeluxe.injury (stat and
-- speed malus, red tile on the match HUD's passive row), up to [config.injuries] max_injuries; his first one puts the
-- red ring under him (a char_effect: the character trigger [config.injuries] aura_trigger, held for the whole match).
-- A team the CPU plays asks to take its injured player off at its next substitution window, except in a match whose
-- script directs its players (VRFW.match.scripted: its scenes wait for them). Never in an online match.

local info, warn = VRFW.logger("injuries")
local u32 = VRFW.ids.unsigned
local Passives = VRFW.passives

local SKILL_TABLE, SKILL_COLUMNS = "skill/skill", { "skill_id", "power_min" }
local TEAMS = { 0, 1 }

-- the type each tunable of [config.injuries] must have (the values live only in options.toml)
local SETTING_TYPES = {
  passive = "string", aura_trigger = "string", max_injuries = "number", max_chance = "number",
  power_reference = "number", power_weight = "number", physique_per_point = "number", physique_min_factor = "number",
  fatigue_weight = "number", events = "table", tackle_victims = "table", resubstitute_states = "table",
}

-- Reads [config.injuries] once; nil (and one warning per bad key) when a tunable is missing or of the wrong type.
local function read_settings()
  local c, problems = VRFW.settings.section("injuries", SETTING_TYPES)
  for _, why in ipairs(problems or {}) do warn(why .. ": nobody gets injured") end
  return c
end

local SETTINGS = read_settings()
if not SETTINGS then
  return
end

local active = false     -- this match injures (not online)
local injuries = {}      -- [player handle] = injuries taken this match
local ringed = {}        -- the handles holding the red ring
local shots = {}         -- [keeper handle] = { shooter, skill } of the shot he is facing, until its outcome
local POWERS = nil       -- [skill id] = power at level 1, read once at the first move

-- [skill id] = the move's power at its level 1 (the game's skill table), read once
local function powers()
  if POWERS then return POWERS end
  POWERS = {}
  local ok, rows = pcall(VRFW.table.rows, SKILL_TABLE, SKILL_COLUMNS)
  if not ok or type(rows) ~= "table" then
    warn(SKILL_TABLE .. " not readable (" .. tostring(rows) .. "): a move's power adds nothing to the chance")
    return POWERS
  end
  for _, r in ipairs(rows) do
    if r.skill_id then POWERS[u32(r.skill_id)] = tonumber(r.power_min) end
  end
  return POWERS
end

-- [handle] = { team, member } of both squads of the running match, read once per event (no per-frame read)
local function members()
  local by = {}
  for _, team in ipairs(TEAMS) do
    local ok, squad = pcall(VRFW.ai.squad, team)
    for _, m in ipairs(ok and squad or {}) do
      by[m.handle] = { team = team, member = m }
    end
  end
  return by
end

-- The factor of a move's power: 1 without a move.
local function power_factor(skill)
  local power = skill and skill ~= 0 and powers()[u32(skill)] or nil
  if not power or SETTINGS.power_reference <= 0 then return 1 end
  return 1 + SETTINGS.power_weight * power / SETTINGS.power_reference
end

-- The factor of the physique difference: the attacker's physical stat over the victim's raises it, a weaker attacker
-- lowers it, never under physique_min_factor.
local function physique_factor(attacker, victim)
  local a = attacker and attacker.member.stats and tonumber(attacker.member.stats.physical)
  local v = victim and victim.member.stats and tonumber(victim.member.stats.physical)
  if not a or not v then return 1 end
  return math.max(SETTINGS.physique_min_factor, 1 + SETTINGS.physique_per_point * (a - v))
end

-- The factor of the victim's fatigue: 1 at full stamina (or without a stamina resource).
local function fatigue_factor(handle)
  local ok, gauge = pcall(VRFW.resource.get, VRFW.resource.ROLES.stamina, handle)
  local ratio = ok and type(gauge) == "table" and tonumber(gauge.ratio) or nil
  if not ratio then return 1 end
  return 1 + SETTINGS.fatigue_weight * (1 - math.min(1, math.max(0, ratio)))
end

-- The injured player's replacement: a bench player of his role who may come on and is not injured, the one with the
-- highest stats; else any such bench player except a keeper (a keeper only for a keeper).
local function replacement(squad, out)
  local best, best_any, best_sum, best_any_sum = nil, nil, -1, -1
  for _, m in ipairs(squad) do
    if not m.on_pitch and not m.subbed_off and not m.resting and not injuries[m.handle] then
      local sum = 0
      for _, v in pairs(m.stats or {}) do sum = sum + (tonumber(v) or 0) end
      local role = m.own_role ~= "" and m.own_role or m.role
      if role == out.role and sum > best_sum then best, best_sum = m, sum end
      if (role == "GK") == (out.role == "GK") and sum > best_any_sum then best_any, best_any_sum = m, sum end
    end
  end
  return best or best_any
end

-- A team the CPU plays asks to take off its first injured player still on the pitch (one request per team: the
-- game's next substitution window takes it; a later ask replaces it).
local function ask_substitution(team)
  if VRFW.match.scripted() or VRFW.ai.human(team) then return end
  local ok, squad = pcall(VRFW.ai.squad, team)
  if not ok or type(squad) ~= "table" then return end
  for _, m in ipairs(squad) do
    if m.on_pitch and injuries[m.handle] then
      local incoming = replacement(squad, m)
      if not incoming then
        info(string.format("team %d keeps injured 0x%08X on: no bench player may replace him", team, m.handle))
        return
      end
      local asked, why = VRFW.ai.substitute(team, m.handle, incoming.handle)
      if asked then
        info(string.format("team %d asks to take off injured 0x%08X for 0x%08X", team, m.handle, incoming.handle))
      else
        warn(string.format("team %d substitution of injured 0x%08X refused: %s", team, m.handle, tostring(why)))
      end
      return
    end
  end
end

-- Player `victim` (a handle) takes a contact of kind `kind` from `attacker` (a handle or nil) with move `skill`.
local function contact(kind, victim, attacker, skill)
  if not active or not victim or victim == 0 then return end
  local base = tonumber(SETTINGS.events[kind]) or 0
  local level = injuries[victim] or 0
  if base <= 0 or level >= SETTINGS.max_injuries then return end
  local by = members()
  local v = by[victim]
  if not v then
    warn(string.format("%s: 0x%08X is in neither squad of this match: no roll", kind, victim))
    return
  end
  local scale = (tonumber(VRFW.option("injury_chance")) or 100) / 100
  local power, physique, fatigue = power_factor(skill), physique_factor(attacker and by[attacker], v), fatigue_factor(victim)
  local chance = math.min(base * scale * power * physique * fatigue, SETTINGS.max_chance)
  local roll = VRFW.random.float() * 100
  local hit = roll < chance
  -- one line per contact roll (event-driven: a contact the game rules, never a frame)
  info(string.format("%s roll: 0x%08X (team %d) by %s, move %s: chance %.2f %% (base %.2f x option %.2f x power %.2f x physique %.2f x fatigue %.2f, cap %.2f), roll %.2f -> %s",
    kind, victim, v.team, attacker and string.format("0x%08X", attacker) or "none",
    skill and skill ~= 0 and string.format("0x%08X", u32(skill)) or "none", chance, base, scale, power, physique, fatigue,
    SETTINGS.max_chance, roll, hit and "injured" or "not injured"))
  if not hit then return end
  level = level + 1
  injuries[victim] = level
  local ok, why = Passives.grant(SETTINGS.passive, victim, level)
  if ok then
    info(string.format("%s: 0x%08X injured: %s level %d granted", kind, victim, SETTINGS.passive, level))
  else
    warn(string.format("%s: 0x%08X injured but %s not granted: %s", kind, victim, SETTINGS.passive, tostring(why)))
  end
  if level == 1 then
    local kept, reason = VRFW.ai.keep_off(v.team, victim)
    if not kept then warn(string.format("0x%08X may be brought on again by his team's AI: %s", victim, tostring(reason))) end
  end
  ask_substitution(v.team)
  if not ringed[victim] then
    ringed[victim] = true
    VRFW.character_effect { trigger = SETTINGS.aura_trigger, handles = { victim } }
    info(string.format("0x%08X: red ring %s held for the match", victim, SETTINGS.aura_trigger))
  end
end

-- Takes every injury back: the passive grants and the red rings (a new match, the end of one).
local function heal_all()
  for handle in pairs(injuries) do
    Passives.grant(SETTINGS.passive, handle, 0)
  end
  local held = {}
  for handle in pairs(ringed) do held[#held + 1] = handle end
  if #held > 0 then
    VRFW.character_effect { clear = true, trigger = SETTINGS.aura_trigger, handles = held }
  end
  injuries, ringed, shots = {}, {}, {}
end

VRFW.on("match:start", function()
  heal_all()
  active = not VRFW.online_play()
  if active then
    info(string.format("match start: injuries on (option injury_chance %s %%)", tostring(VRFW.option("injury_chance"))))
  else
    info("match start: online match, no injuries")
  end
  return nil
end)

VRFW.on("match:end", function()
  local hurt = 0
  for _ in pairs(injuries) do hurt = hurt + 1 end
  info(string.format("match end: %d player(s) injured this match, every injury healed", hurt))
  heal_all()
  active = false
  return nil
end)

-- a focus duel's knockdown: the actor is the winner with his move, the rival the player who falls
VRFW.on("match:knockdown", function(ev)
  contact("knockdown", ev.rival and ev.rival.handle, ev.actor and ev.actor.handle, ev.skill)
  return nil
end)

-- a shot reaches a keeper: the actor is the keeper, the rival the shooter with his shot. The game may build this battle
-- more than once and it is not decided yet: the roll waits for its outcome, so an injury never weighs on its own save
VRFW.on("match:keeper_duel", function(ev)
  local keeper = ev.actor and ev.actor.handle
  if keeper then shots[keeper] = { shooter = ev.rival and ev.rival.handle, skill = ev.rival and ev.rival.skill } end
  return nil
end)

-- the outcome of that battle, saved or beaten
VRFW.on("match:keeper_scene", function(ev)
  local keeper = ev.actor and ev.actor.handle
  local shot = keeper and shots[keeper]
  if not shot then return nil end
  shots[keeper] = nil
  contact("keeper_duel", keeper, shot.shooter, shot.skill)
  return nil
end)

-- a block against a shot is decided (beaten or held): the actor is the blocker, the rival the shooter with his shot
local function blocked(ev)
  contact("block_battle", ev.actor and ev.actor.handle, ev.rival and ev.rival.handle, ev.rival and ev.rival.skill)
  return nil
end
VRFW.on("match:shot_through", blocked)
VRFW.on("match:ball_stopped:block", blocked)

-- every contact the game rules (arg = the ruling): the actor is the carrier, the rival the opponent;
-- [config.injuries] tackle_victims names who of them may be hurt for each ruling
VRFW.on("match:tackle", function(ev)
  local carrier, opponent = ev.actor and ev.actor.handle, ev.rival and ev.rival.handle
  local other = { carrier = opponent, opponent = carrier }
  local who = { carrier = carrier, opponent = opponent }
  for _, side in ipairs(SETTINGS.tackle_victims[ev.arg or ""] or {}) do
    if who[side] then contact("tackle", who[side], other[side], ev.skill) end
  end
  return nil
end)

-- the stops of play: a CPU team asks again for its injured player still on the pitch (a request of the same team
-- made since replaced it, or the window was missed)
for _, state in ipairs(SETTINGS.resubstitute_states) do
  VRFW.on("match:state_enter:" .. math.floor(state), function()
    if not active or next(injuries) == nil then return nil end
    for _, team in ipairs(TEAMS) do ask_substitution(team) end
    return nil
  end)
end
