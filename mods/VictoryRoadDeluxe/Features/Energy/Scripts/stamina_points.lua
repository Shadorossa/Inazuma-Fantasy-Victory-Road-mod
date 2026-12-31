-- vrfw: read_order = "StaminaPoints", if_option = "stamina_points"
-- The PE script (docs/plans/mods/victoryroaddeluxe-points-port.md section 5.4): stamina_points.lua is the entry, lib/stamina/*.lua its libraries.
-- PE: every player's stamina in place of the retail GP (docs/plans/mods/victoryroaddeluxe-points-port.md section 5.4).
-- The match resource run time drains and refills it; this script sets the drain multiplier of the forms that run,
-- holds the miximax on PE and ends it when the PE is drained, charges a keshin run once when it is over, switches the
-- tired run and answers the HUD and plate commands.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}

local Settings = require "lib/stamina/settings"
local Drain = require "lib/stamina/drain"
local EndCharge = require "lib/stamina/end_charge"
local Miximax = require "lib/stamina/miximax"
local Tired = require "lib/stamina/tired"
local FreeStart = require "lib/stamina/free_start"

local info, warn = VRFW.logger("VictoryRoadDeluxe.stamina")
local hex = VRFW.ids.hex_text
local Live = VRFW.match.live
local Players = VRFW.players

-- The role keys of the PE and the sprint bar (Features/MatchResources/stamina.toml, sprint.toml), named by the framework.
local STAMINA, SPRINT = VRFW.resource.ROLES.stamina, VRFW.resource.ROLES.sprint
-- The states of those resources the script reads, as stamina.toml and sprint.toml name them.
local EXHAUSTED, DRAINED, WINDED = "exhausted", "drained", "winded"
-- The keshin pools of the part KeshinPoints: a pool's max is that keshin's KP.
local KESHIN_POOL = VRFW.mod .. ".keshin_points"
-- The drain multiplier source this script owns on the PE.
local FORM_SOURCE = "forms"
-- The aura end signal of VRFW (docs/framework/aura-end.md) and the words of it this script reacts to.
local AURA_END_SIGNAL = "^VRFW%.aura_end%.([%w_]+)%.([%w_]+)$"
local KESHIN, ARMOUR, TRANSFORM = "keshin", "armour", "transform"

local SETTINGS = Settings.read()
local S, TM = SETTINGS.stamina, SETTINGS.tired

-- A locomotion set name of [config.tired_motion] as VRFW knows it (a name without a mod is this mod's).
local function set_name(name)
  if name == "" or name:find(".", 1, true) then return name end
  return VRFW.mod .. "." .. name
end

local RUN_SETS = {}
for i, name in ipairs(TM.run_sets) do RUN_SETS[i] = set_name(name) end
local IDLE_SET = set_name(TM.idle_set)

-- Whether state `name` of gauge `key` is on in the state bits of a value (its bit is asked once per state).
local STATE_BITS = {}
local function has_state(states, key, name)
  local bit = STATE_BITS[name]
  if bit == nil then
    bit = VRFW.resource.state_bit(key, name) or 0
    STATE_BITS[name] = bit
  end
  return bit32.band(states, bit) ~= 0
end

local logged = {}

-- Logs a warning once per key for the whole session.
local function warn_once(key, text)
  if logged[key] then return end
  logged[key] = true
  warn(text)
end

-- The players of this match by actor handle; a new match starts an empty table.
local players = {}

-- The record of one player, made on his first step.
local function player_of(hdl, team)
  local p = players[hdl]
  if p == nil then
    p = { hdl = hdl, team = team, chara = 0, card = 0, physical = 0, form_mult = 1.0, armour_before = false,
      forms = {}, run_open = false, run_armour = false, miximax_ended = false, track = Tired.new_track(),
      loco = nil, loco_ms = 0, pause = false, seen_step = 0, pe = { cur = 0, max = 0, ratio = 1, states = 0 },
      sprint = false, winded = false }
    local stream = string.format("tired_run.%08X", hdl)
    p.draw = function() return VRFW.random.float(stream) end
    players[hdl] = p
  end
  p.team = team
  return p
end

-- The KP of a keshin: its pool's max while the part KeshinPoints runs, keshin_points_default while it is off; nil and
-- why when the part runs and the keshin has no pool.
local function keshin_points(keshin)
  if VRFW.resource.max(KESHIN_POOL) == nil then return S.keshin_points_default end
  local pool = VRFW.resource.pool(KESHIN_POOL, keshin)
  if type(pool) == "table" and type(pool.max) == "number" and pool.max > 0 then return pool.max end
  return nil, "keshin " .. hex(keshin) .. " has no pool of " .. KESHIN_POOL
end

-- His full PE against his card's value at the reference level (the end charge follows his level); nil and why when
-- his card has no PE value.
local function level_ratio(p, pe)
  if not S.end_follows_level then return 1 end
  local reference = p.card ~= 0 and VRFW.resource.max(STAMINA, p.card) or nil
  if type(reference) ~= "number" or reference <= 0 then
    return nil, "card " .. hex(p.card) .. " has no " .. STAMINA .. " value"
  end
  return pe.max / reference
end

-- Charges his finished keshin run once: the keshin of `skill` (an armour names its keshin), x the armour rule after one.
-- A run whose KP or level ratio is unknown is not charged and logged.
local function charge_run(p, skill)
  local pe = VRFW.resource.get(STAMINA, p.hdl)
  if pe == nil then return end
  VRFW.auras.load()
  local keshin = VRFW.auras.spirit(skill) or skill
  local kp, kp_why = keshin_points(keshin)
  local ratio, ratio_why = level_ratio(p, pe)
  if kp == nil or ratio == nil then
    warn(string.format("end charge of actor %s not made: %s", hex(p.hdl), tostring(kp_why or ratio_why)))
    return
  end
  local amount = EndCharge.amount(S, { keshin_points = kp, physical = p.physical, armour = p.run_armour,
    level_ratio = ratio })
  local ok, code = VRFW.resource.add(STAMINA, p.hdl, -amount, false)
  if not ok then
    warn_once("charge" .. tostring(code), "the end charge was refused by the match resource service (code " .. tostring(code) .. ")")
    return
  end
  info(string.format("end charge: actor %s T%d: %s run over: PE -%.1f (%.1f/%.0f before)", hex(p.hdl), p.team,
    p.run_armour and "keshin + armour" or "keshin", amount, pe.cur, pe.max))
end

-- A keshin or armour end that closes his run charges it; a keshin turning into its armour keeps the run open.
VRFW.on("script:signal", function(ev)
  local aura, reason = tostring(ev.arg):match(AURA_END_SIGNAL)
  if (aura ~= KESHIN and aura ~= ARMOUR) or reason == TRANSFORM then return nil end
  local p = ev.actor and players[ev.actor.handle]
  if p == nil or not p.run_open then return nil end
  charge_run(p, ev.skill or 0)
  p.run_open, p.run_armour = false, false
  return nil
end)

-- The forms an actor runs: VRFW.aura_end.running is a function of its four values only, so each answer is kept by
-- them (most players repeat the same few states at every step). The answers are only read, never changed.
local RUNNING = {}
local function running_forms(attr, summon_state, meta_state, armour_before)
  local key = ((attr * 256 + summon_state) * 256 + meta_state) * 2 + (armour_before and 1 or 0)
  local run = RUNNING[key]
  if run == nil then
    run = VRFW.aura_end.running(attr, summon_state, meta_state, armour_before)
    RUNNING[key] = run
  end
  return run
end

-- The forms that run on him this step (VRFW.aura_end.running) plus his Mix slot's fusion.
local function read_forms(p, actor, unit, slot)
  local running = running_forms(unit.Attr, actor.SummonState, actor.MetaState, p.armour_before)
  local forms = p.forms
  forms.keshin, forms.armour = running.keshin, running.armour
  forms.meta_miximax = running.miximax and not running.armour
  forms.miximax = running.miximax or slot.fusion ~= 0
  forms.awakening = running.awakening
  p.armour_before = running.armour
  return forms
end

-- Sets his drain multiplier for the forms that run when it changes (the run time forgets it at a new match, which
-- starts the records again: a new record sets it at its first step).
local function set_drain(p, forms)
  local mult = Drain.multiplier(S, forms)
  p.form_mult = mult
  if mult ~= p.drain_mult then
    local ok, code = VRFW.resource.set_mult(STAMINA, p.hdl, FORM_SOURCE, mult)
    if ok then
      p.drain_mult = mult
    else
      warn_once("mult" .. tostring(code), "the drain multiplier was refused by the match resource service (code " .. tostring(code) .. ")")
    end
  end
end

-- Holds his miximax on PE, or ends it in open play once his PE is drained (never the change mode, nor a miximax the
-- match's script still needs).
local function miximax_step(p, actor, forms, slot, pe, in_play)
  if not forms.miximax then
    p.miximax_ended = false
    return
  end
  if in_play and has_state(pe.states, STAMINA, DRAINED) and not Miximax.script_needs(p.hdl) then
    if not p.miximax_ended then
      p.miximax_ended = true
      Miximax.finish(p.hdl, actor, forms, slot)
      info(string.format("miximax: actor %s T%d: PE %.1f/%.0f drained: the miximax ends", hex(p.hdl), p.team, pe.cur, pe.max))
    end
  elseif S.miximax_untimed and forms.meta_miximax then
    Miximax.hold(actor, pe.ratio)
  end
end

-- Keeps his keshin run open while a keshin or an armour runs, and remembers an armour in it.
local function run_step(p, forms)
  if forms.keshin or forms.armour then p.run_open = true end
  if forms.armour then p.run_armour = true end
end

-- The source of the exhausted pause in VRFW's speed multipliers (VRFW.speed.set_mult: the framework answers
-- match:move_speed natively, no Lua per frame).
local PAUSE_SPEED = "VictoryRoadDeluxe.stamina.pause"

-- Starts or ends his exhausted pause: his speed x idle_speed while it lasts (written only when it changes).
local function set_pause(p, on)
  if p.pause == on then return end
  p.pause = on
  VRFW.speed.set_mult(PAUSE_SPEED, p.hdl, on and math.max(TM.idle_speed, 0) or nil)
end

-- Gives him back the retail locomotion.
local function tired_off(p)
  set_pause(p, false)
  if p.loco then
    VRFW.locomotion.set(p.hdl, nil)
    p.loco = nil
  end
end

-- Switches his locomotion set, again every reapply_ms while it stays the same.
local function apply_set(p, set, now)
  if p.loco == set and now - p.loco_ms < TM.reapply_ms then return end
  p.loco_ms = now
  local code, text = VRFW.locomotion.set(p.hdl, set)
  if type(code) ~= "number" or code < 0 then
    warn_once("loco" .. set .. tostring(code), "tired run: set " .. set .. " refused: " .. tostring(text))
    p.loco = nil
    return
  end
  if p.loco ~= set then info(string.format("tired run: actor %s T%d: %s", hex(p.hdl), p.team, set)) end
  p.loco = set
end

local known_sets = {}

-- Whether VRFW knows a locomotion set (asked once per set).
local function set_known(set)
  if known_sets[set] == nil then known_sets[set] = VRFW.locomotion.known(set) == true end
  return known_sets[set]
end

-- The drawn run set, or the first one VRFW knows when it does not know that one.
local function known_run_set(place)
  if RUN_SETS[place] and set_known(RUN_SETS[place]) then return RUN_SETS[place] end
  for _, set in ipairs(RUN_SETS) do
    if set_known(set) then return set end
  end
  return nil
end

local tired_hdl = 0

-- Whether the player of the running tired step has the ball (asked only when a pause is due).
local function tired_has_ball()
  local actor = VRFW.actor(tired_hdl)
  return actor ~= nil and actor.has_ball == true
end

local TIRED_FACTS = { tired = false, eligible = false, ratio = 1, in_play = false, now = 0, has_ball = tired_has_ball }

-- Whether each team is human controlled, asked once per team in a step (VRFW.ai.human; cleared at each step).
local human_teams = {}
local function team_human(team)
  local human = human_teams[team]
  if human == nil then
    human = VRFW.ai.human(team) == true
    human_teams[team] = human
  end
  return human
end

-- One tired run step of a player: his set, a pause, or the retail locomotion.
local function tired_step(p, pe, keepers, m, now)
  if not TM.enabled then return end
  local facts = TIRED_FACTS
  facts.tired = has_state(pe.states, STAMINA, EXHAUSTED)
  facts.eligible = (TM.keepers or not keepers[p.hdl]) and (TM.cpu or team_human(p.team))
  facts.ratio, facts.in_play, facts.now = pe.ratio, Live.in_play(m), now / 1000
  tired_hdl = p.hdl
  local what = Tired.step(p.track, TM, facts, p.draw)
  if what == "off" then
    tired_off(p)
  elseif what == "idle" then
    set_pause(p, IDLE_SET ~= "" and set_known(IDLE_SET))
    if p.pause then apply_set(p, IDLE_SET, now) end
  else
    set_pause(p, false)
    local set = known_run_set(what)
    if set then apply_set(p, set, now) else tired_off(p) end
  end
end

-- The keeper handles of both teams (the tired run leaves keepers out unless keepers = true): read once, again after a
-- substitution or a stop of play (a lineup change), not at every step.
local keepers_read = nil
local function keeper_set()
  if keepers_read then return keepers_read end
  local keepers = {}
  if TM.enabled and not TM.keepers then
    for team = 0, 1 do
      for _, row in ipairs(VRFW.ai.players(team) or {}) do
        if row.keeper then keepers[row.handle] = true end
      end
    end
  end
  keepers_read = keepers
  return keepers
end
local function forget_keepers() keepers_read = nil end
VRFW.on("match:substitution:post", forget_keepers)
VRFW.on("match:state_enter", forget_keepers)

local NO_SLOT = { mix = 0, fusion = 0 }

-- Every player's Mix slot state by actor handle (empty while the extra slot service does not answer).
local function slot_states()
  local ok, slots = pcall(VRFW.extra_slot.players)
  if ok and type(slots) == "table" then return slots end
  warn_once("slots", "the extra slot service does not answer: no fusion is seen as a miximax (" .. tostring(slots) .. ")")
  return {}
end

-- The fields a step reads: one read of each struct for every pitch player at once (VRFW.memory.read_struct_columns),
-- into two tables filled again for every player (no garbage per player).
local ACTOR_FIELDS = { "SummonState", "MetaState" }
local UNIT_FIELDS = { "Attr", "Chara", "Param", "Fisico" }
local ACTOR, UNIT = {}, {}
local step_entries, step_actors, step_units = {}, {}, {}
-- Their PE and sprint bars, read in one call each (VRFW.resource.columns).
local step_handles = {}

-- Fills his PE and his sprint bar (sprint false = none) of this step from place `i` of the bars read at once.
local function read_bars(p, stamina, sprint, i)
  local pe, max = p.pe, stamina.max[i]
  pe.cur, pe.max, pe.states = stamina.cur[i], max, stamina.state_bits[i]
  pe.ratio = max > 0 and pe.cur / max or 1
  local sprint_max = sprint.max[i]
  p.sprint, p.winded = false, false
  if sprint_max then
    p.sprint = sprint_max > 0 and sprint.cur[i] / sprint_max or 1
    p.winded = has_state(sprint.state_bits[i], SPRINT, WINDED)
  end
  return pe
end

-- One step of one player: his forms, his drain, his miximax, his keshin run and his tired run.
local function step_player(p, pe, entry, actor_fields, unit, slot, keepers, m, now)
  p.chara, p.card, p.physical = unit.Chara, unit.Param, unit.Fisico
  local forms = read_forms(p, actor_fields, unit, slot)
  set_drain(p, forms)
  -- (the miximax hold and end write his actor: it is bound only while a miximax runs on him)
  local actor = forms.miximax and VRFW.memory.struct("MatchActor", entry.address) or nil
  if forms.miximax and actor == nil then return end
  miximax_step(p, actor, forms, slot, pe, Live.in_play(m))
  run_step(p, forms)
  tired_step(p, pe, keepers, m, now)
end

local last_step_ms, step_no = 0, 0

-- The menu feed of the PE of every player in a miximax (VRFW.menu_feed, docs/framework/menu-event.md «Menu feeds»):
-- handle and PE share (in steps of 1/FEED_STEPS). The match HUD's buff bar (graft victoryroaddeluxe_points_buff_bar)
-- draws from it instead of asking CMND_VICTORYROADDELUXE_POINTS_STAMINA for every aura entry each frame.
local FEED, FEED_STEPS = "VictoryRoadDeluxe.points_stamina", 256
local feed = {}

-- His PE: the one read by his step of this step (nothing in the frame changes it after that read), else read now.
local function step_pe(hdl, p)
  if p.seen_step == step_no then return p.pe end
  return VRFW.resource.get(STAMINA, hdl)
end

-- His sprint share (false = no sprint bar) and whether he is winded: the ones of this step, else read now.
local function step_sprint(hdl, p)
  if p.seen_step == step_no then return p.sprint, p.winded end
  local bar = VRFW.resource.get(SPRINT, hdl)
  if bar == nil then return false, false end
  return bar.ratio, has_state(bar.state_bits, SPRINT, WINDED)
end

local function publish_feed()
  local n = 0
  for hdl, p in pairs(players) do
    local pe = p.forms and p.forms.miximax and step_pe(hdl, p)
    if pe and pe.max > 0 and n + 2 <= 256 then
      feed[n + 1] = hdl
      feed[n + 2] = math.floor(math.max(0, math.min(1, pe.cur / pe.max)) * FEED_STEPS + 0.5) / FEED_STEPS
      n = n + 2
    end
  end
  for i = #feed, n + 1, -1 do feed[i] = nil end
  pcall(VRFW.menu_feed.set, FEED, feed)
end

-- The menu feed of every pitch player's PE bar for the face bubble of the match HUD (graft victoryroaddeluxe_points_hud),
-- 5 numbers per player: handle, PE share, drain multiplier, sprint share (-1 = no sprint bar), winded (1/0). The shares
-- move in the steps the HUD's thin bar is drawn in, so a draining bar is sent only when it changes on screen.
local BAR_FEED = "VictoryRoadDeluxe.points_stamina_bars"
-- The HUD's geometry (type VictoryRoadDeluxe.PointsHudGeometry, the one the points HUD grafts are built from: its
-- [frame] and [thin_bar]): one step per layout unit of the thin bar's fill.
local HUD_GEOMETRY = "Features/MatchResources/points_hud_geometry.toml"

-- The steps of the thin bar's fill, read once from the HUD's geometry; 0 (no PE bar feed) when it cannot be read.
local function read_bar_steps()
  local doc, why = VRFW.files.toml_cached(HUD_GEOMETRY)
  local frame, thin = doc and doc.frame, doc and doc.thin_bar
  local fill, width, thin_width = frame and tonumber(frame.fill_width), frame and tonumber(frame.width), thin and tonumber(thin.width)
  if not (fill and width and thin_width and width > 0) then
    warn("no PE bar steps from " .. HUD_GEOMETRY .. " (" .. tostring(why or "[frame] fill_width / width or [thin_bar] width missing") .. "): no PE bar feed")
    return 0
  end
  return math.ceil(fill * thin_width / width)
end

local bar_steps = read_bar_steps()
local bar_feed = {}

local function step_share(v)
  return math.floor(math.max(0, math.min(1, v)) * bar_steps + 0.5) / bar_steps
end

local function publish_bar_feed()
  local n = 0
  if bar_steps > 0 then
    for hdl, p in pairs(players) do
      local pe = step_pe(hdl, p)
      if pe and pe.max > 0 and n + 5 <= 256 then
        local sprint, winded = -1, 0
        local share, is_winded = step_sprint(hdl, p)
        if share and share == share and share >= 0 then
          sprint, winded = step_share(share), is_winded and 1 or 0
        end
        bar_feed[n + 1], bar_feed[n + 2], bar_feed[n + 3] = hdl, step_share(pe.cur / pe.max), p.form_mult or 1
        bar_feed[n + 4], bar_feed[n + 5] = sprint, winded
        n = n + 5
      end
    end
  end
  for i = #bar_feed, n + 1, -1 do bar_feed[i] = nil end
  pcall(VRFW.menu_feed.set, BAR_FEED, bar_feed)
end

-- Steps every player on the pitch once every step_ms.
VRFW.on("frame:tick", function(ev)
  local now = VRFW.now_ms()
  if now - last_step_ms < S.step_ms and now >= last_step_ms then return nil end
  last_step_ms = now
  step_no = step_no + 1
  for team in pairs(human_teams) do human_teams[team] = nil end
  local slots, keepers = slot_states(), keeper_set()
  local n = 0
  for _, entry in ipairs((Players.frame())) do
    local unit_address = Players.unit_of(entry.address)
    if unit_address then
      n = n + 1
      step_entries[n], step_actors[n], step_units[n] = entry, entry.address, unit_address
      step_handles[n] = entry.handle
    end
  end
  for i = #step_entries, n + 1, -1 do
    step_entries[i], step_actors[i], step_units[i], step_handles[i] = nil, nil, nil, nil
  end
  local ac = n > 0 and VRFW.memory.read_struct_columns("MatchActor", step_actors, ACTOR_FIELDS) or nil
  local uc = ac and VRFW.memory.read_struct_columns("MatchUnit", step_units, UNIT_FIELDS) or nil
  local stamina = uc and VRFW.resource.columns(STAMINA, step_handles) or nil
  local sprint = uc and VRFW.resource.columns(SPRINT, step_handles) or nil
  for i = 1, uc and n or 0 do
    if ac.SummonState[i] ~= false and uc.Attr[i] ~= false and stamina.cur[i] then
      local entry = step_entries[i]
      ACTOR.SummonState, ACTOR.MetaState = ac.SummonState[i], ac.MetaState[i]
      UNIT.Attr, UNIT.Chara, UNIT.Param, UNIT.Fisico = uc.Attr[i], uc.Chara[i], uc.Param[i], uc.Fisico[i]
      local p = player_of(entry.handle, entry.team)
      p.seen_step = step_no
      step_player(p, read_bars(p, stamina, sprint, i), entry, ACTOR, UNIT, slots[entry.handle] or NO_SLOT, keepers,
        ev.match, now)
    end
  end
  for _, p in pairs(players) do
    if p.seen_step ~= step_no then tired_off(p) end
  end
  publish_feed()
  publish_bar_feed()
  return nil
end)

-- Gives every player back the retail locomotion and forgets the records of the match.
local function reset_players()
  for _, p in pairs(players) do tired_off(p) end
  VRFW.speed.clear(PAUSE_SPEED)
  players, keepers_read = {}, nil
  pcall(VRFW.menu_feed.set, FEED, nil)
  pcall(VRFW.menu_feed.set, BAR_FEED, nil)
  return nil
end

-- The free aura starts of the PE (lib/stamina/free_start.lua): written at the first match, when the aura table is read.
local function publish_free_starts()
  local ok, what = FreeStart.publish(S.free_start_aura_types)
  if ok and what ~= nil then
    info(string.format("PE on: %d aura(s) of types %s start without the hyper gauge (%s)", what,
      table.concat(S.free_start_aura_types, ", "), FreeStart.TABLE))
  elseif not ok then
    warn_once("free_start", "the PE free aura starts are not written (" .. tostring(what) .. "): a miximax pays the hyper gauge")
  end
end

-- A new match of the run time (a retry too) and the end of the match mode start the records again.
VRFW.on("match:resource:" .. STAMINA .. ":match_start", function()
  publish_free_starts()
  return reset_players()
end)
VRFW.on("match:end", reset_players)

-- The actor handle of a match character handle, or nil.
local function handle_of_chara(chara)
  for hdl, p in pairs(players) do
    if p.chara == chara then return hdl end
  end
  return nil
end

-- (hdl | character handle, 0 = the controlled player) -> false | true, cur, max, exhausted, 1, user, hdl, auraMult,
-- sprintRatio, winded, miximax (1 while a miximax or a Mix slot fusion runs on him)
function VictoryRoadDeluxe.PointsStamina(hdl)
  hdl = tonumber(hdl) or 0
  if hdl ~= 0 and players[hdl] == nil then
    hdl = handle_of_chara(hdl)
    if hdl == nil then return false end
  end
  local pe = VRFW.resource.get(STAMINA, hdl)
  local p = pe and players[pe.hdl]
  if p == nil then return false end
  local sprint, winded = -1, 0
  local bar = VRFW.resource.get(SPRINT, pe.hdl)
  if bar then
    sprint = bar.ratio
    winded = VRFW.resource.state(SPRINT, pe.hdl, WINDED) and 1 or 0
  end
  local exhausted = VRFW.resource.state(STAMINA, pe.hdl, EXHAUSTED) and 1 or 0
  local miximax = p.forms.miximax and 1 or 0
  return true, pe.cur, pe.max, exhausted, 1, pe.user and 1 or 0, pe.hdl, p.form_mult, sprint, winded, miximax
end

-- (physical, character handle) -> false | true, max, 1: the full PE bar of a character outside matches (plates)
function VictoryRoadDeluxe.PointsStaminaMax(physical, hdl)
  if type(physical) ~= "number" or physical ~= physical then return false end
  local record = VRFW.character.record(tonumber(hdl) or 0)
  local max = record and VRFW.resource.max(STAMINA, record.param, record.level) or VRFW.resource.max(STAMINA)
  if type(max) ~= "number" then return false end
  return true, max, 1
end

info(string.format("PE on %s: drains miximax x%.2f, awakening x%.2f, nothing while a keshin or an armour is out; " ..
  "tired run %s", STAMINA, S.miximax_multiplier, S.awakening_multiplier,
  TM.enabled and "on" or "off"))
