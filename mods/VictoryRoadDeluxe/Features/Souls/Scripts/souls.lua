-- vrfw: read_order = "SpiritSoul", budget = 5000000
-- The read key of the Spirit and Mix slot scripts (Features/Spirit/Scripts) plus a word: script folders
-- run by read key, then walk order, so this folder runs right after that one, as when souls.lua was its last entry.
-- The souls' levels and reel (docs/plans/mods/victoryroaddeluxe-spirit-port.md, P5): souls.lua and its library lib/souls.
-- The budget of the Spirit scripts folder, which ran this script before.
-- Totem levels and the totem reel (plan docs/plans/mods/victoryroaddeluxe-spirit-port.md, P5). The level of a totem lives
-- only inside the match: level 1 at each kick-off, nothing saved. While a player has a totem out it gains level points
-- from live play, focus duels won, goals and its own move (lib/souls/levels); a level raises its SP bar's max, or its
-- time without a bar. The totem's own move rolls the reel (lib/souls/reel); the result runs on the player
-- (lib/souls/effects). Every level-up pops over the player's head (lib/souls/pop), as does every level change of a
-- levels passive (VRFW's passive engine signals it). The release button does nothing
-- while a totem is out. Data: Content/Techniques/Hypertechniques/Soul; tunables and rows: options.toml.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
local Totems = {}
VictoryRoadDeluxe.Totems = Totems

local Config = require "lib/souls/config"
local Data = require "lib/souls/data"
local State = require "lib/souls/state"
local Levels = require "lib/souls/levels"
local Effects = require "lib/souls/effects"
local Reel = require "lib/souls/reel"
local Pop = require "lib/souls/pop"

local info, warn = VRFW.logger("totems")
local hex = VRFW.ids.hex_text
local u32 = VRFW.ids.unsigned
local Auras = VRFW.auras
local Memory = VRFW.memory
local Live = VRFW.match.live

-- The game records the totems read (bound to the game profile in Features/souls.toml).
local ACTOR, UNIT, CONTROL = "TotemActor", "TotemUnit", "TotemReleaseControl"
-- The two sides of a match (team bytes 0 and 1).
local SIDES = State.SIDES
-- The kind word of a totem in match:aura_change's argument (`<kind>:<from>`).
local TOTEM_CHANGE = "^totem:"
-- The frame time counted for a frame without a valid time step, and the longest step taken as valid (seconds).
local FALLBACK_DT, LONGEST_DT = 1 / 60, 1
-- The answer of a release request that is refused.
local RELEASE_REFUSED = 0

local C, data, options = nil, nil, { on = false }
local undecided = 0   -- totems out whose mode (SP bar or own time) is not decided yet
local actor_records = {}

-- The text of key `key` with {1} = `level` filled.
local function text(key, level)
  local s = nil
  if type(key) == "string" and key ~= "" then
    local ok, r = pcall(VRFW.text, key)
    if ok and type(r) == "string" and r ~= "" then s = r end
  end
  s = s or tostring(key or "")
  return VRFW.text_fold.fill_template(s, level or "")
end

-- Reads the tunables and the data once; false when the totem levels cannot run.
local function ready()
  if data then return true end
  if C == false then return false end
  C = Config.read() or false
  if not C then return false end
  data = Data.load(warn)
  options = Config.options()
  Levels.setup(C, data, options, function(p, aura, level) Pop.queue(p, aura, level, text) end)
  Effects.setup(C, data)
  Reel.setup(C, data, options)
  Pop.setup(C)
  local l = C.levels
  info(string.format("data: %d totems; LP %s/s, %s per duel won, %s per goal, %s per own move, level costs per totem, time_scale %s, rival %s, no release %s, SP bar %q",
    data.count, tostring(l.points_per_second), tostring(l.points_per_duel_won), tostring(l.points_per_goal),
    tostring(l.points_per_own_move), tostring(l.time_scale), tostring(l.rival_levels),
    tostring(l.no_release), tostring(l.sp_resource)))
  return true
end

-- True when the levels of player `p`'s team count (the user's always, the rival's with rival_levels).
local function counts(p)
  return C.levels.rival_levels or State.is_user(p)
end

local function clear_match()
  Effects.clear_all()
  Reel.reset()
  Pop.reset()
  State.reset()
  Pop.publish()
  undecided, actor_records = 0, {}
end

-- The forms an actor runs: VRFW.aura_end.running is a function of its three numbers only, so each answer is kept by
-- them (a walk asks once per player; most players repeat the same few states).
local RUNNING = {}
local function running(attr, summon_state, meta_state)
  local key = attr * 65536 + summon_state * 256 + meta_state
  local run = RUNNING[key]
  if run == nil then
    run = VRFW.aura_end.running(attr, summon_state, meta_state)
    RUNNING[key] = run
  end
  return run
end

-- Player `p`'s totem is over (`why` names the cause in the log): the results that last while it is out end with it.
local function totem_over(p, why)
  local act = p.active
  info(string.format("actor %s T%d: totem %s over at Lv%d (%s)", hex(p.hdl), p.team, Auras.key(act.aura), p.levels[act.aura].level, why))
  Effects.totem_over(p)
  if not act.mode then undecided = undecided - 1 end
  p.active = nil
end

-- One player's totem this walk: its start, its end, its mode and the live play since the last walk.
local function step_player(p, a, unit)
  local run = running(unit.Attr or 0, a.SummonState, a.MetaState)
  local T = run.totem and Levels.totem_of(a.SummonSkill) or nil
  local act = p.active
  if act and (not T or act.aura ~= a.SummonSkill) then
    totem_over(p, T and "another totem" or "its summon machine")
    act = nil
  end
  if T and counts(p) then
    local aura = a.SummonSkill
    local st = Levels.level_state(p, aura, T)
    if not act then
      act = { aura = aura, frames = 0, base = a.SummonFull, mode = nil }
      p.active = act
      undecided = undecided + 1
    end
    act.frames = act.frames + 1
    if not act.mode and act.frames >= C.levels.mode_decide_frames then
      undecided = undecided - 1
      Levels.decide_mode(p, act, st, T)
    end
    if act.mode == "points" and st.bar_level ~= st.level then Levels.apply_sp_max(p, aura, st, T) end
    if State.match.step_live > 0 and a.InPlay ~= 0 then
      Levels.add_points(p, C.levels.points_per_second * State.match.step_live)
    end
  end
end

-- The fields a walk reads: one read of each struct for every player at once (Memory.read_struct_columns), not two
-- whole records per player.
local ACTOR_FIELDS = { "Hdl", "SummonState", "MetaState", "SummonSkill", "SummonFull", "InPlay" }
local UNIT_FIELDS = { "Attr" }
local walk_entries, walk_actors, walk_units = {}, {}, {}
local unit_view = {}

-- Walks the watched players on the pitch (State.watch: a totem started on them this match): each one's summon machine
-- and the totem it runs. No other player is read: a totem starts only with a match:aura_change of kind totem.
local function walk()
  if next(State.watched) == nil then return end
  local list, base = VRFW.players.frame()
  if base == nil then return end
  local n = 0
  for _, entry in ipairs(list) do
    if SIDES[entry.team] and State.watched[entry.handle] then
      local p = State.player(entry.handle)
      p.team, p.actor = entry.team, entry.address
      local unit_address = VRFW.players.unit_of(entry.address)
      if unit_address then
        n = n + 1
        walk_entries[n], walk_actors[n], walk_units[n] = entry, entry.address, unit_address
      end
    end
  end
  for i = #walk_entries, n + 1, -1 do walk_entries[i], walk_actors[i], walk_units[i] = nil, nil, nil end
  if n == 0 then return end
  local ac = Memory.read_struct_columns(ACTOR, walk_actors, ACTOR_FIELDS)
  local uc = Memory.read_struct_columns(UNIT, walk_units, UNIT_FIELDS)
  if not (ac and uc) then return end
  for i = 1, n do
    local entry = walk_entries[i]
    if ac.Hdl[i] == entry.handle and uc.Attr[i] ~= false then
      local a = actor_records[entry.index] or {}
      actor_records[entry.index] = a
      for _, field in ipairs(ACTOR_FIELDS) do a[field] = ac[field][i] end
      unit_view.Attr = uc.Attr[i]
      step_player(State.player(entry.handle), a, unit_view)
    end
  end
end

VRFW.on("frame:tick", function(ev)
  local match = State.match
  if not match.running then return nil end
  local m = ev.match
  if m == nil then return nil end
  local dt = m.dt or 0
  local step = (dt > 0 and dt < LONGEST_DT) and dt or FALLBACK_DT
  State.advance(step)
  if not match.on then return nil end
  match.user = m.user_team or State.NO_TEAM
  match.live_seconds = match.live_seconds + Live.live_time_step(m)
  match.scan_seconds = (match.scan_seconds or C.levels.scan_s) + step
  if match.scan_seconds >= C.levels.scan_s or undecided > 0 then
    match.scan_seconds = 0
    match.step_live, match.live_seconds = match.live_seconds, 0
    walk()
  end
  Reel.land_due()
  Effects.expire()
  return nil
end)

-- The tunables and the totems' data are the mods' files, the same in every match: read at the slot load (the load screen
-- before any match), not at the first kick-off (131 ms of the 2026-11-24 log's first match:start).
VRFW.on("save:slot_load", function()
  ready()
  return nil
end)

VRFW.on("match:start", function()
  clear_match()
  if not ready() then return nil end
  options = Config.options()
  Levels.set_options(options)
  Reel.set_options(options)
  State.match.running = true
  State.match.on = options.on
  Pop.publish()
  info(string.format("kick-off: totem levels %s, top level %s, reel %s, rival levels %s", tostring(options.on),
    tostring(options.top_level), tostring(options.reel), tostring(C.levels.rival_levels)))
  return nil
end)

VRFW.on("match:end", function()
  if data then Levels.log_end() end
  clear_match()
  return nil
end)

-- A player gains a totem (his unit's totem bit, however it started): his summon machine is read at every scan until he
-- loses it (match:aura_lost).
VRFW.on("match:aura_change", function(ev)
  local h = ev.actor and ev.actor.handle
  if not State.match.on or h == nil or type(ev.arg) ~= "string" or not ev.arg:find(TOTEM_CHANGE) then return nil end
  State.watch(u32(h))
  return nil
end)

-- A cut-in or a match scene plays: the pops hide meanwhile, and the first cut-in after a totem move's command shows the reel.
VRFW.on("match:cutin_start", function()
  if not State.match.running then return nil end
  State.match.scene = true
  Pop.publish()
  if State.match.on then Reel.cutin_started() end
  return nil
end)

VRFW.on("match:cutin_end", function()
  if not State.match.running then return nil end
  State.match.scene = false
  Pop.publish()
  if State.match.on then Reel.cutin_ended() end
  return nil
end)

-- VRFW's passive engine signals each level change of a levels passive (a Stack of kind "levels") as
-- "VRFW.passive_level:<from>:<to>:<passive key>" with the carrier as its actor: the same pop over him.
local PASSIVE_LEVEL_SIGNAL = "^VRFW%.passive_level:(%d+):(%d+):"
VRFW.on("script:signal", function(ev)
  local a = ev.actor
  if not State.match.running or type(ev.arg) ~= "string" or a == nil or a.handle == nil then return nil end
  local from, to = ev.arg:match(PASSIVE_LEVEL_SIGNAL)
  if from == nil then return nil end
  Pop.queue_passive(u32(a.handle), a.side == "user", tonumber(from), tonumber(to), text)
  return nil
end)

local function player_of(ev)
  local h = ev.actor and ev.actor.handle
  local p = h and State.players[u32(h)]
  if p and p.active then return p end
  return nil
end

VRFW.on("match:duel_won", function(ev)
  local p = State.match.on and player_of(ev)
  if p then Levels.add_points(p, C.levels.points_per_duel_won, "duel won") end
  return nil
end)

VRFW.on("match:goal", function(ev)
  local p = State.match.on and player_of(ev)
  if p then Levels.add_points(p, C.levels.points_per_goal, "goal") end
  return nil
end)

-- The totem's own move of the player who has it out, or nil.
local function own_move(p)
  local aura = p.active.aura
  local row = Auras.row(aura)
  local T = Levels.totem_of(aura)
  if not row or row.move == 0 or not T then return nil end
  return row.move, aura, T
end

-- The totem's own move is commanded (before its cut-in): the roll, armed for the next cut-in.
VRFW.on("match:event_build", function(ev)
  local p = State.match.on and player_of(ev)
  local skill = ev.skill and u32(ev.skill)
  if not p or not skill or skill == 0 then return nil end
  local move, aura, T = own_move(p)
  if move ~= skill then return nil end
  -- the move already used and the ball not owned again yet: this build is a later scene of that use (the keeper's or a
  -- blocker's cut-in against the shot), not a new command
  if p.move_used then
    info(string.format("actor %s T%d: build of the used move %s (command type %s): a later scene of that use, no roll",
      hex(p.hdl), p.team, hex(skill), tostring(ev.arg)))
    return nil
  end
  -- the same command built again (one move, several builds): one roll
  if Reel.fresh(p.last_roll) then return nil end
  p.last_roll = Reel.roll(p, aura, T, "move's command")
  Reel.arm(p.last_roll)
  return nil
end)

-- The totem's own move resolves: level points; its roll is taken (shown over play when no cut-in showed it), or drawn now.
VRFW.on("match:skill_used:post", function(ev)
  if not State.match.on then return nil end
  local hdl = u32(tonumber(ev.args and ev.args[1]) or 0)
  local pointer = tonumber(ev.args and ev.args[2]) or 0
  local p = State.players[hdl]
  if hdl == 0 or not p or not p.active or not Memory.is_pointer(pointer) then return nil end
  local skill = u32(Memory.read("u32", pointer) or 0)
  local move, aura, T = own_move(p)
  info(string.format("actor %s T%d: move %s used with totem %s out: its own move %s -> %s", hex(hdl), p.team, hex(skill),
    Auras.key(p.active.aura), hex(move or 0), move == skill and "reel" or "not the totem's move"))
  if move ~= skill then return nil end
  p.move_used = true
  Levels.add_points(p, C.levels.points_per_own_move, "own move")
  Reel.move_used(p, aura, T)
  return nil
end)

-- The ball has a new owner: every used move is over, the next build of a totem's move is a new command.
VRFW.on("match:possession", function()
  for _, p in pairs(State.players) do p.move_used = nil end
  return nil
end)

-- A player loses his totem (his unit's totem bit goes off, however it ended): it is over now, and his summon machine is
-- no longer read. The knocked-down players' run speed is VRFW's speed multiplier (lib/souls/effects), not a handler.
VRFW.on("match:aura_lost", function(ev)
  local h = ev.actor and ev.actor.handle
  if not State.match.on or h == nil or ev.arg ~= "totem" then return nil end
  h = u32(h)
  State.unwatch(h)
  local p = State.players[h]
  if p and p.active then totem_over(p, "aura lost") end
  return nil
end)

-- An untouchable shooter (the reel result Invencible: its passive's PlayerFlag "untouchable" on him): no field block of
-- an opponent against his shot (ev.rival = the shooter).
VRFW.on("match:block_battle", function(ev)
  local blocker, shooter = ev.actor, ev.rival and ev.rival.handle
  if not (blocker and shooter) or State.reel_flag("untouchable", shooter) <= 0 then return nil end
  local p = State.players[shooter]
  if p and p.team ~= blocker.team then return { block = true } end
  return nil
end)

-- The release button does nothing while the player has a totem out.
VRFW.on("hook:TotemRelease", function(ev)
  if not State.match.on or not C.levels.no_release then return nil end
  local control = Memory.read_struct(CONTROL, ev.args[2])
  local a = control and Memory.is_pointer(control.Actor) and Memory.read_struct(ACTOR, control.Actor)
  local p = a and State.players[a.Hdl]
  if p and p.active then return { skip = true, ret = RELEASE_REFUSED } end
  return nil
end)

-- Command: the carousel's roll (asked once when its screen opens): seq, slot, look, cards, rival label; 0 when it shows
-- none.
function Totems.Reel()
  if not data then return 0 end
  return Reel.current(text)
end

-- The framework's export that copies the declared blocks of the passives named (VRFW Passives/Scripts/passives.lua):
-- the passive data stays in the framework's VM.
local FRAMEWORK, DECLARED = "VRFW", "PassiveValue.Declared"
local passive_blocks = {}   -- [passive key] = its effect blocks ({ type, v }), false when it has none; read once each

-- The percent passive `key` gives at passive level `level`: its first effect block with a percent amount
-- (`percent`, or `value` in mode percent), at that level when the block has value_by_level; nil when none has one.
local function passive_percent(key, level)
  if passive_blocks[key] == nil then
    local ok, declared = pcall(VRFW.call_export, FRAMEWORK, DECLARED, { key })
    local p = ok and type(declared) == "table" and declared[key] or nil
    if not ok then warn("totem box: passive " .. tostring(key) .. " not read: " .. tostring(declared)) end
    passive_blocks[key] = p and p.effects or false
  end
  for _, b in ipairs(passive_blocks[key] or {}) do
    local v = b.v or {}
    local amount = v.percent or (v.mode == "percent" and v.value) or nil
    if type(amount) == "number" then
      local per = v.value_by_level
      if type(per) == "table" and #per > 0 then amount = per[math.min(math.max(level, 1), #per)] or amount end
      return amount
    end
  end
  return nil
end

-- A signed number without needless decimals: 15 -> "+15", -2.5 -> "-2.5".
local function signed(n)
  return string.format("%+g", n)
end

-- What slot `x` gives, in words: its percent and tension units, then how long it lasts (texts totem_box_*).
local function terms_text(x)
  local t, parts = x.terms, {}
  if t.percent then parts[#parts + 1] = text("VictoryRoadDeluxe.totem_box_percent", signed(t.percent)) end
  if t.units then parts[#parts + 1] = text("VictoryRoadDeluxe.totem_box_tension", signed(t.units)) end
  if t.seconds then
    parts[#parts + 1] = text("VictoryRoadDeluxe.totem_box_seconds", string.format("%g", t.seconds))
  elseif t.lasting then
    parts[#parts + 1] = text("VictoryRoadDeluxe.totem_box_while_out")
  end
  return table.concat(parts, text("VictoryRoadDeluxe.totem_box_separator"))
end

-- Command: the reel slots of totem move `move` (the «Habilidades» totem box, asked on a card fill), one line per slot,
-- slot 1 first: "<name><TAB><level><TAB><what it gives>" (the label «Tiro + Nv.2» split into «Tiro +» and «Nv.2»: the
-- box draws the level smaller; a miss: its label alone); nothing when the move is no declared totem or the totem data
-- cannot be read.
function Totems.Slots(move)
  local id = tonumber(move)
  if not id or not ready() then return nil end
  local slots = Reel.slots(u32(id), text, passive_percent)
  if not slots then return nil end
  local lines = {}
  for i, x in ipairs(slots) do
    lines[i] = x.miss and x.label or table.concat({ x.name, x.level, terms_text(x) }, "\t")
  end
  return table.concat(lines, "\n")
end

-- Command: the carousel stopped on the result of roll `seq`.
function Totems.ReelLanded(seq)
  if data then Reel.landed(seq) end
  return true
end

-- Command: the next level-up pop after `seen` for the match HUD (see lib/souls/pop).
function Totems.LevelPop(seen)
  if not data or not State.match.running then return 0, 0 end
  return Pop.next(seen)
end

-- Command: the totem player `hdl` has out: true, its level, «Nv.3», progress to the next level (0..1), 1 at the top
-- level; nothing when he has none. The handle may come signed or unsigned.
function Totems.TotemLevel(hdl)
  local h = tonumber(hdl)
  if not h or not data then return nil end
  local p = State.players[u32(h)]
  if not p or not p.active then return nil end
  local level, share, top = Levels.progress(p)
  if not level then return nil end
  return true, level, text("VictoryRoadDeluxe.totem_level", level), share, top
end
