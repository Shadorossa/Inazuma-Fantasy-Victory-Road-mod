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
      loco = nil, loco_ms = 0, pause = false, seen_step = 0 }
    players[hdl] = p
  end
  p.team = team
  return p
end

-- The KP of a keshin: its pool's max, or keshin_points_default when it has none (the part KeshinPoints off).
local function keshin_points(keshin)
  local pool = VRFW.resource.pool(KESHIN_POOL, keshin)
  if type(pool) == "table" and type(pool.max) == "number" and pool.max > 0 then return pool.max end
  warn_once("keshin_points", "no keshin pool of " .. KESHIN_POOL .. ": the end charge uses keshin_points_default "
    .. tostring(S.keshin_points_default))
  return S.keshin_points_default
end

-- His full PE against his card's value at the reference level (the end charge follows his level).
local function level_ratio(p, pe)
  local reference = p.card ~= 0 and VRFW.resource.max(STAMINA, p.card) or nil
  if type(reference) ~= "number" or reference <= 0 then return 1 end
  return pe.max / reference
end

-- Charges his finished keshin run once: the keshin of `skill` (an armour names its keshin), x the armour rule after one.
local function charge_run(p, skill)
  local pe = VRFW.resource.get(STAMINA, p.hdl)
  if pe == nil then return end
  VRFW.auras.load()
  local keshin = VRFW.auras.spirit(skill) or skill
  local amount = EndCharge.amount(S, { keshin_points = keshin_points(keshin), physical = p.physical,
    armour = p.run_armour, level_ratio = level_ratio(p, pe) })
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

-- The forms that run on him this step (VRFW.aura_end.running) plus his Mix slot's fusion.
local function read_forms(p, actor, unit, slot)
  local running = VRFW.aura_end.running(unit.Attr, actor.SummonState, actor.MetaState, p.armour_before)
  local forms = p.forms
  forms.keshin, forms.armour = running.keshin, running.armour
  forms.meta_miximax = running.miximax and not running.armour
  forms.miximax = running.miximax or slot.fusion ~= 0
  forms.awakening = running.awakening
  p.armour_before = running.armour
  return forms
end

-- Sets his drain multiplier for the forms that run, every step (the run time forgets it at a new match).
local function set_drain(p, forms)
  local ok, code = VRFW.resource.set_mult(STAMINA, p.hdl, FORM_SOURCE, Drain.multiplier(S, forms))
  if not ok then
    warn_once("mult" .. tostring(code), "the drain multiplier was refused by the match resource service (code " .. tostring(code) .. ")")
  end
  p.form_mult = Drain.form_multiplier(S, forms)
end

-- Holds his miximax on PE, or ends it in open play once his PE is drained (never the change mode).
local function miximax_step(p, actor, forms, slot, pe, in_play)
  if not forms.miximax then
    p.miximax_ended = false
    return
  end
  if in_play and VRFW.resource.state(STAMINA, p.hdl, DRAINED) then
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

-- Gives him back the retail locomotion.
local function tired_off(p)
  p.pause = false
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

-- One tired run step of a player: his set, a pause, or the retail locomotion.
local function tired_step(p, pe, keepers, m, now)
  if not TM.enabled then return end
  local facts = TIRED_FACTS
  facts.tired = VRFW.resource.state(STAMINA, p.hdl, EXHAUSTED) == true
  facts.eligible = (TM.keepers or not keepers[p.hdl]) and (TM.cpu or VRFW.ai.human(p.team))
  facts.ratio, facts.in_play, facts.now = pe.ratio, Live.in_play(m), now / 1000
  tired_hdl = p.hdl
  local what = Tired.step(p.track, TM, facts, VRFW.random.float)
  if what == "off" then
    tired_off(p)
  elseif what == "idle" then
    p.pause = IDLE_SET ~= "" and set_known(IDLE_SET)
    if p.pause then apply_set(p, IDLE_SET, now) end
  else
    p.pause = false
    local set = known_run_set(what)
    if set then apply_set(p, set, now) else tired_off(p) end
  end
end

-- The keeper handles of both teams (the tired run leaves keepers out unless keepers = true).
local function keeper_set()
  local keepers = {}
  if not TM.enabled or TM.keepers then return keepers end
  for team = 0, 1 do
    for _, row in ipairs(VRFW.ai.players(team) or {}) do
      if row.keeper then keepers[row.handle] = true end
    end
  end
  return keepers
end

local NO_SLOT = { mix = 0, fusion = 0 }

-- Every player's Mix slot state by actor handle (empty while the extra slot service does not answer).
local function slot_states()
  local ok, slots = pcall(VRFW.extra_slot.players)
  if ok and type(slots) == "table" then return slots end
  warn_once("slots", "the extra slot service does not answer: no fusion is seen as a miximax (" .. tostring(slots) .. ")")
  return {}
end

-- One step of one player: his forms, his drain, his miximax, his keshin run and his tired run.
local function step_player(entry, slot, keepers, m, now, step_no)
  local actor = VRFW.memory.struct("MatchActor", entry.address)
  local unit_address = actor and Players.unit_of(entry.address)
  local unit = unit_address and VRFW.memory.read_struct("MatchUnit", unit_address)
  local pe = unit and VRFW.resource.get(STAMINA, entry.handle)
  if pe == nil then return end
  local p = player_of(entry.handle, entry.team)
  p.seen_step = step_no
  p.chara, p.card, p.physical = unit.Chara, unit.Param, unit.Fisico
  local forms = read_forms(p, actor, unit, slot)
  set_drain(p, forms)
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

local function publish_feed()
  local n = 0
  for hdl, p in pairs(players) do
    local pe = p.forms and p.forms.miximax and VRFW.resource.get(STAMINA, hdl)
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
-- move in the steps the HUD's bar is drawn in (CMND_VICTORYROADDELUXE_POINTS_BAR_STEPS, from its TOML geometry), so a
-- draining bar is sent only when it changes on screen. Empty until a HUD gave its steps.
local BAR_FEED = "VictoryRoadDeluxe.points_stamina_bars"
local bar_steps = 0
local bar_feed = {}

local function step_share(v)
  return math.floor(math.max(0, math.min(1, v)) * bar_steps + 0.5) / bar_steps
end

local function publish_bar_feed()
  local n = 0
  if bar_steps > 0 then
    for hdl, p in pairs(players) do
      local pe = VRFW.resource.get(STAMINA, hdl)
      if pe and pe.max > 0 and n + 5 <= 256 then
        local sprint, winded = -1, 0
        local bar = VRFW.resource.get(SPRINT, hdl)
        if bar and type(bar.ratio) == "number" and bar.ratio == bar.ratio and bar.ratio >= 0 then
          sprint = step_share(bar.ratio)
          winded = VRFW.resource.state(SPRINT, hdl, WINDED) and 1 or 0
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

-- (steps) -> true: a HUD draws the PE bar in `steps` steps (the most any HUD asks is kept).
function VictoryRoadDeluxe.PointsBarSteps(steps)
  steps = math.floor(tonumber(steps) or 0)
  if steps > bar_steps then bar_steps = steps end
  return true
end

-- Steps every player on the pitch once every step_ms.
VRFW.on("frame:tick", function(ev)
  local now = VRFW.now_ms()
  if now - last_step_ms < S.step_ms and now >= last_step_ms then return nil end
  last_step_ms = now
  step_no = step_no + 1
  local slots, keepers = slot_states(), keeper_set()
  for _, entry in ipairs((Players.frame())) do
    step_player(entry, slots[entry.handle] or NO_SLOT, keepers, ev.match, now, step_no)
  end
  for _, p in pairs(players) do
    if p.seen_step ~= step_no then tired_off(p) end
  end
  publish_feed()
  publish_bar_feed()
  return nil
end)

-- The exhausted pause: his speed x idle_speed while it lasts.
VRFW.on("match:move_speed", function(ev)
  local p = ev.actor and players[ev.actor.handle]
  if p == nil or not p.pause then return nil end
  return { speed_mult = math.max(TM.idle_speed, 0) }
end)

-- Gives every player back the retail locomotion and forgets the records of the match.
local function reset_players()
  for _, p in pairs(players) do tired_off(p) end
  players = {}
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

info(string.format("PE on %s: drains miximax x%.2f, armour x%.2f, both x%.2f, awakening x%.2f; rests while out %s; " ..
  "tired run %s", STAMINA, S.miximax_multiplier, S.armour_multiplier, S.miximax_armour_multiplier, S.awakening_multiplier,
  tostring(S.free_while_out), TM.enabled and "on" or "off"))
