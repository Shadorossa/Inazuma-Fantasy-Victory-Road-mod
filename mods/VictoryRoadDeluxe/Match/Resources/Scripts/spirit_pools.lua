-- Keshin, armour and totem pools (plan docs/plans/mods/victoryroaddeluxe-points-port.md): while a form runs, its pool's
-- share is its time left; at 0 the form ends and its pool refuses it for the rest of the match. The form's own move is
-- paid from the pool instead of tension, and the armour drains its keshin's pool every live second.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.Points = VictoryRoadDeluxe.Points or {}

local Config = require "lib/points/config"
local Pools = require "lib/points/pools"
local Records = require "lib/points/records"
local Route = require "lib/points/route"
local Recycle = require "lib/points/recycle"

local info, warn = VRFW.logger("points")
local C = Config.read()
local Live = VRFW.match.live
local Auras = VRFW.auras
local hex = VRFW.ids.hex_text
local Memory = VRFW.memory

-- The game's match actor and match unit records (bound to the game profile in Features/points.toml).
local ACTOR, UNIT = "MatchActor", "MatchUnit"
-- Flags of a pending start: the hyper gauge pays it, and the free start that skips that pay (docs/framework/extra-slot.md).
local PENDING_HYPER_GAUGE, PENDING_NO_COST = 0x10, 0x08
-- Every aura bit set: the two machines' states alone say whether a form may run.
local ALL_AURA_BITS = 0xFF
-- Per-player flags other parts set: a cost factor in percent, no pool at all, an armour that never drains.
local FLAG_PREFIX = VRFW.mod .. ".points."

local started = false
-- The start is waiting for the services (logged once).
local start_waiting = false
local players = {}
local actor_records = {}
local time_left_field = {}

local function flag(name, hdl) return VRFW.flag(FLAG_PREFIX .. name .. "." .. hdl) or 0 end
local function cost_factor(hdl)
  local percent = flag("cost_pct", hdl)
  return percent > 0 and percent / 100 or 1.0
end
local function exempt(hdl) return flag("exempt", hdl) ~= 0 end
local function armour_free(hdl) return flag("armour_free", hdl) ~= 0 end

local function aura_rule(name, ...)
  local rules = VRFW.aura_rule
  if rules == nil or rules[name] == nil then return nil end
  local ok, a, b, c = pcall(rules[name], ...)
  if ok then return a, b, c end
  return nil
end

local function new_player(hdl, team)
  return { hdl = hdl, team = team, worn = {}, armour_starts = {}, cut = {}, form = nil, own_moves = {}, refused = {},
    run_spent = {}, resummon = {} }
end

-- Writes a form's time left on its machine: `field` names the actor field (SummonLeft or MetaLeft).
local function write_time_left(actor, field, seconds)
  local f = time_left_field[field]
  if f == nil then
    local at, kind = Memory.field_of(ACTOR, field)
    f = at and { at = at, kind = kind } or false
    if not f then warn("the game profile has no " .. ACTOR .. "." .. field .. ": form times are not held") end
    time_left_field[field] = f
  end
  if f then Memory.write(f.kind, actor + f.at, seconds) end
end

local function hold_left(full, ratio)
  if not (full > 0) then full = C.full_time_fallback_s end
  return math.max(full * math.min(math.max(ratio, 0), 1), C.minimum_time_left_s)
end

local function report_gauge_empty(hdl)
  pcall(VRFW.aura_end.report, hdl, "gauge_empty")
end

local function mark_spent(p, pool_aura)
  if p.cut[pool_aura] then return end
  p.cut[pool_aura] = true
  Records.set(Records.PAIR, { p.hdl, pool_aura }, "empty", 1)
  for _, armour in ipairs(Auras.armours_of(pool_aura)) do Records.set(Records.PAIR, { p.hdl, armour }, "empty", 1) end
  local ok, done = pcall(VRFW.extra_slot.spent, p.hdl, pool_aura, true)
  info(string.format("actor %s: %s spent for the match%s", hex(p.hdl), Auras.key(pool_aura), (ok and done) and "" or " (the plates did not take it)"))
end

-- The players who share the running group keshin `pool_aura` with `hdl` (nil when it is not a group keshin).
local function group_of(hdl, pool_aura)
  local members = aura_rule("members_of", hdl, pool_aura)
  if type(members) == "table" and #members > 1 then return members end
  return nil
end

-- Drains an armour's pool for `dt` live seconds, split over the group members who still hold points of it.
local function drain_armour(p, pool_aura, per_s, dt)
  local holders = {}
  for _, h in ipairs(group_of(p.hdl, pool_aura) or { p.hdl }) do
    local v = Pools.get(h, pool_aura)
    if v and not Pools.is_empty(v.cur) then holders[#holders + 1] = h end
  end
  for _, h in ipairs(holders) do Pools.pay(h, pool_aura, per_s * dt / #holders, true) end
end

-- The share of the pool the form shows: the sum over a group keshin's members, else the player's own.
local function pool_share(p, pool_aura, info_max)
  local cur, max = 0, 0
  for _, h in ipairs(group_of(p.hdl, pool_aura) or { p.hdl }) do
    local v = Pools.get(h, pool_aura)
    cur = cur + (v and v.cur or info_max)
    max = max + (v and v.max or info_max)
  end
  return cur, max
end

-- The first armour of a pool in the match restores a share of its max (later armours restore nothing).
local function armour_started(p, pool_aura, aura)
  local starts = p.armour_starts[pool_aura] or 0
  p.armour_starts[pool_aura] = starts + 1
  local before = Pools.get(p.hdl, pool_aura)
  if starts == 0 and before and C.armour_first_refill > 0 then Pools.add(p.hdl, pool_aura, C.armour_first_refill * before.max) end
  local after = Pools.get(p.hdl, pool_aura)
  if before and after then
    info(string.format("actor %s T%d: armour %s on %s: PEG %.0f/%.0f -> %.0f/%.0f%s", hex(p.hdl), p.team, Auras.key(aura),
      Auras.key(pool_aura), before.cur, before.max, after.cur, after.max, starts == 0 and " (first armour of the match)" or ""))
  end
end

-- Ends a form whose pool is empty: its time goes to 0 and its pool refuses it for the rest of the match.
local function end_form(p, actor, form, a)
  if not (form.armour and form.free) then report_gauge_empty(p.hdl) end
  if form.armour then write_time_left(actor, "MetaLeft", form.free and hold_left(a.MetaFull, 1) or 0) end
  if form.summoned then write_time_left(actor, "SummonLeft", 0) end
  mark_spent(p, form.pool_aura)
end

-- One player's forms this frame: the pool of the running form, its drain, its time and its end.
local function step_player(p, actor, a, unit, frame)
  local run = VRFW.aura_end.running(unit.Attr or 0, a.SummonState, a.MetaState, p.worn.armour == true)
  -- while the metamorphosis machine restarts under a worn armour the form and its time stay as they were
  if run.armour and run.meta_preparing and p.form ~= nil then return end
  local keshin = run.keshin and Pools.on(Pools.KESHIN)
  local armour = run.armour and Pools.on(Pools.KESHIN)
  local totem = run.totem and Pools.on(Pools.TOTEM)
  local form = nil
  if (keshin or armour or totem) and not exempt(p.hdl) then
    local aura = armour and a.MetaSkill or a.SummonSkill
    local pool_aura = Pools.pool_aura_of(aura)
    local pool = pool_aura and Pools.info(pool_aura)
    if pool then
      form = { aura = aura, pool_aura = pool_aura, armour = armour, totem = totem, summoned = keshin or totem, free = armour and armour_free(p.hdl),
        move_cost = (pool.move_cost or 0) * cost_factor(p.hdl) }
      local before = Pools.get(p.hdl, pool_aura)
      if before and not before.touched then
        Pools.add(p.hdl, pool_aura, 0)
        info(string.format("actor %s T%d: %s %s = %.0f, its move costs %.0f", hex(p.hdl), p.team, totem and "SP bar" or "PEG pool",
          Auras.key(pool_aura), pool.max, form.move_cost))
      end
      if armour and not p.worn.armour then armour_started(p, pool_aura, aura) end
      if keshin and not (p.form and p.form.pool_aura == pool_aura) then Recycle.summoned(p, pool_aura, frame.list, flag) end
      if armour and frame.in_play and frame.live and a.InPlay ~= 0 and frame.dt > 0 and frame.dt < 1 and not form.free then
        local atk = Pools.row_value(pool_aura, "atk") or C.default_atk
        drain_armour(p, pool_aura, Config.armour_drain_per_s(C, pool.max, atk) * cost_factor(p.hdl), frame.dt)
      end
      local cur, max = pool_share(p, pool_aura, pool.max)
      if Pools.is_empty(cur) and frame.in_play then
        end_form(p, actor.address, form, a)
      else
        local ratio = max > 0 and cur / max or 0
        if armour then write_time_left(actor.address, "MetaLeft", hold_left(a.MetaFull, form.free and 1 or ratio)) end
        if form.summoned then write_time_left(actor.address, "SummonLeft", hold_left(a.SummonFull, ratio)) end
      end
      local own = Pools.get(p.hdl, pool_aura)
      if own and own.touched and Pools.is_empty(own.cur) then mark_spent(p, pool_aura) end
    elseif aura ~= 0 and p.unpooled ~= aura then
      p.unpooled = aura
      warn(string.format("actor %s T%d: aura %s has no pool: its own time runs", hex(p.hdl), p.team, Auras.key(aura)))
    end
  end
  for _, kind in ipairs({ "keshin", "armour", "totem" }) do
    if p.worn[kind] and not run[kind] then info(string.format("actor %s T%d: %s over", hex(p.hdl), p.team, kind)) end
  end
  p.worn = { keshin = keshin, armour = armour, totem = totem }
  Recycle.form_changed(p, p.form, form, flag)
  p.form = form
end

-- True when every holder of a group keshin's move can pay his share of it.
local function partner_move_covered(hdl, move)
  local partner_move, spirit, members = aura_rule("partner_move", hdl)
  if partner_move ~= move or type(members) ~= "table" then return nil end
  local pool_aura = Pools.pool_aura_of(spirit)
  local pool = pool_aura and Pools.info(pool_aura)
  if pool == nil then return nil end
  local share = pool.move_cost / math.max(#members, 1)
  for _, h in ipairs(members) do
    local v = Pools.get(h, pool_aura)
    if not Pools.covers(v and v.cur or pool.max, share) then return false end
  end
  return true
end

-- The size of the pool of `pool_aura`: what a player who has not used it yet holds.
local function pool_size(pool_aura)
  local pool = Pools.info(pool_aura)
  return pool and pool.max or 0
end

-- True when the running form's own move can be paid from its pool (shared with a group keshin's partners).
local function own_move_covered(p, form)
  local partners = aura_rule("shared_partners", p.hdl, form.pool_aura) or {}
  local share = form.move_cost / (1 + #partners)
  local v = Pools.get(p.hdl, form.pool_aura)
  if not Pools.covers(v and v.cur or 0, share) then return false end
  for _, h in ipairs(partners) do
    local pv = Pools.get(h, form.pool_aura)
    if not Pools.covers(pv and pv.cur or pool_size(form.pool_aura), share) then return false end
  end
  return true
end

-- Publishes the player's pool state to the plate tables and the moves the pools refuse now.
local function publish(p)
  local form = p.form
  local own = form and Route.own_moves(form) or {}
  local paid_by_pool = form ~= nil and not (form.armour and not form.totem and C.armour_moves_free)
  local covered = paid_by_pool and own_move_covered(p, form)
  for move in pairs(p.own_moves) do
    if not own[move] then
      Records.set(Records.PAIR, { p.hdl, move }, "peg_cover", nil)
      Records.set(Records.PAIR, { p.hdl, move }, "own_blocked", nil)
      Records.set(Records.PAIR, { p.hdl, move }, "cost", nil)
    end
  end
  local keshin_move = form ~= nil and form.armour and C.armour_blocks_keshin_move and Auras.aura_move(form.pool_aura) or nil
  local refused = {}
  for move in pairs(own) do
    Records.set(Records.PAIR, { p.hdl, move }, "peg_cover", paid_by_pool and (covered and 1 or 0) or nil)
    Records.set(Records.PAIR, { p.hdl, move }, "own_blocked", move == keshin_move and 1 or nil)
    Records.set(Records.PAIR, { p.hdl, move }, "cost", paid_by_pool and math.floor(form.move_cost + 0.5) or nil)
    if (paid_by_pool and not covered) or move == keshin_move then refused[move] = true end
  end
  p.own_moves = own
  local partner_move = form == nil and aura_rule("partner_move", p.hdl) or nil
  if partner_move == 0 then partner_move = nil end
  local partner_ok = partner_move and partner_move_covered(p.hdl, partner_move)
  if partner_ok ~= nil then
    Records.set(Records.PAIR, { p.hdl, partner_move }, "partner_cover", partner_ok and 1 or 0)
    if not partner_ok then refused[partner_move] = true end
    p.partner_move = partner_move
  elseif p.partner_move then
    Records.set(Records.PAIR, { p.hdl, p.partner_move }, "partner_cover", nil)
    p.partner_move = nil
  end
  p.refused = refused
  local group_move = C.armour_blocks_keshin_move and ((form and Auras.aura_move(form.pool_aura)) or partner_move) or nil
  if group_move and group_move ~= 0 and aura_rule("move_blocked_by_armour", p.hdl, group_move) then refused[group_move] = true end
  local v = form and Pools.get(p.hdl, form.pool_aura)
  -- with a keshin out and keshin_moves_cost = "peg", the points every other move's tension is checked against
  p.keshin_out_points = form ~= nil and not form.armour and not form.totem and C.keshin_moves_all_peg and (v and v.cur or 0) or nil
  Records.set(Records.PLAYER, p.hdl, "spirit", form and form.pool_aura or nil)
  Records.set(Records.PLAYER, p.hdl, "armour", form and (form.armour and 1 or 0) or nil)
  Records.set(Records.PLAYER, p.hdl, "soul", form and (form.totem and 1 or 0) or nil)
  Records.set(Records.PLAYER, p.hdl, "cost", form and form.move_cost or nil)
  Records.set(Records.PLAYER, p.hdl, "left", form and v and math.floor(v.cur * 100 + 0.5) / 100 or nil)
end

-- The menu feed of the pools that run (VRFW.menu_feed, docs/framework/menu-event.md «Menu feeds»): handle, share of
-- the pool (in steps of 1/FEED_STEPS) and 1 for a totem's, per player whose form runs on a pool. The match HUD's buff
-- bar (graft victoryroaddeluxe_points_buff_bar) draws from it instead of asking CMND_VICTORYROADDELUXE_POINTS_PEG for
-- every aura entry each frame; it changes only when a share moves a step.
local FEED, FEED_STEPS = "VictoryRoadDeluxe.points_pools", 256
local feed = {}

local function publish_feed()
  local n = 0
  for hdl, p in pairs(players) do
    local form = p.form
    local v = form and Pools.get(hdl, form.pool_aura)
    if v and v.max > 0 and n + 3 <= 255 then
      feed[n + 1] = hdl
      feed[n + 2] = math.floor(math.max(0, math.min(1, v.cur / v.max)) * FEED_STEPS + 0.5) / FEED_STEPS
      feed[n + 3] = form.totem and 1 or 0
      n = n + 3
    end
  end
  for i = #feed, n + 1, -1 do feed[i] = nil end
  pcall(VRFW.menu_feed.set, FEED, feed)
end

local function reset_match()
  players = {}
  pcall(VRFW.menu_feed.set, FEED, nil)
  Records.clear_match()
  Records.set(Records.TEAM, Records.SHARED_TEAM, "armour_blocks_keshin_move", C.armour_blocks_keshin_move and 1 or 0)
  for team = 0, 1 do Records.set(Records.TEAM, team, "cost", 1) end
  Records.flush()
end

local function start()
  local keshin_on, totem_on, answered = Pools.start(C.empty_below)
  if not answered or not Auras.load() then
    if not start_waiting then warn("the match resource service or the aura table is not ready: the pools start once they are") end
    start_waiting = true
    return
  end
  started = true
  if not Pools.any() then
    info("keshin and totem points are off: keshin, armours and totems run on the game's time")
    return
  end
  Records.replace_auras(Pools.pool_rows())
  reset_match()
  info(string.format("on: PEG %s, SP %s; armour drain factor %s x cost scale %s; spirit moves %s",
    keshin_on and "on" or "off", totem_on and "on" or "off", C.armour_drain_factor, C.cost_scale,
    C.keshin_moves_all_peg and "and (keshin out) every move's tension paid from PEG" or "paid from their pool"))
end

for _, key in ipairs({ Pools.KESHIN, Pools.TOTEM }) do
  VRFW.on("match:resource:" .. key .. ":match_start", function()
    if started and Pools.any() then reset_match() end
    return nil
  end)
end

VRFW.on("frame:tick", function(ev)
  if not started then start() end
  if not Pools.any() then return nil end
  local m = ev.match
  if m == nil or (m.half or 0) == 0 then return nil end
  local list, base = VRFW.players.frame()
  if base == nil then return nil end
  local frame = { live = Live.live_time_step(m) > 0, in_play = Live.in_play(m), dt = m.dt or 0, list = list }
  local summon = VRFW.players.field(ACTOR, "SummonState", base)
  local meta = VRFW.players.field(ACTOR, "MetaState", base)
  for _, entry in ipairs(list) do
    local p = players[entry.handle]
    local machines = summon and meta and VRFW.aura_end.running(ALL_AURA_BITS, summon[entry.index + 1], meta[entry.index + 1])
    local busy = machines == nil or machines.keshin or machines.armour or machines.meta_preparing
    -- a group keshin member pays its move from the pool while his own machines are idle
    busy = busy or (aura_rule("partner_move", entry.handle) or 0) ~= 0
    if busy or (p and (p.form or p.worn.keshin or p.worn.armour or p.worn.totem)) then
      local a = Memory.read_struct(ACTOR, entry.address, actor_records[entry.index])
      local unit_address = a and VRFW.players.unit_of(entry.address)
      local unit = unit_address and Memory.read_struct(UNIT, unit_address)
      if a and unit and a.Hdl == entry.handle and a.Team <= 1 then
        actor_records[entry.index] = a
        if p == nil or p.team ~= a.Team then
          p = new_player(a.Hdl, a.Team)
          players[a.Hdl] = p
        end
        step_player(p, entry, a, unit, frame)
        publish(p)
      end
    end
  end
  if Pools.on(Pools.KESHIN) then
    for _, p in pairs(players) do Recycle.update_resummon(p, list, flag, mark_spent) end
  end
  Records.flush()
  publish_feed()
  return nil
end)


-- The tension price of move `skill` in the player's move slots (0 when it is in none).
local function tension_cost_of(entry, skill)
  local unit_address = VRFW.players.unit_of(entry.address)
  local unit = unit_address and Memory.read_struct(UNIT, unit_address)
  if unit == nil then return 0 end
  local slot = 0
  while unit["S" .. slot] ~= nil do
    if unit["S" .. slot] == skill then return unit["Cost" .. slot] or 0 end
    slot = slot + 1
  end
  return 0
end

-- A spirit's own move refused while its pool cannot pay it or under the armour; with a keshin out on "peg", any move PEG cannot pay.
VRFW.on("match:move_check", function(ev)
  local p = ev.actor and players[ev.actor.handle]
  if p == nil or ev.skill == nil then return nil end
  if p.refused[ev.skill] then return { block = true } end
  if p.keshin_out_points ~= nil then
    local entry = VRFW.players.of(p.hdl)
    local tension = entry and tension_cost_of(entry, ev.skill) or 0
    if tension > 0 and not Pools.covers(p.keshin_out_points, tension) then return { block = true } end
  end
  return nil
end)

-- Pays a group keshin's move: every member pays his share; answers true when it was such a move.
local function pay_partner_move(hdl, skill)
  local partner_move, spirit, members = aura_rule("partner_move", hdl)
  if partner_move ~= skill or type(members) ~= "table" then return false end
  local pool_aura = Pools.pool_aura_of(spirit)
  local pool = pool_aura and Pools.info(pool_aura)
  if pool == nil then return false end
  local share = pool.move_cost / math.max(#members, 1)
  for _, h in ipairs(members) do Pools.pay(h, pool_aura, share, true) end
  info(string.format("group keshin %s: %s used its move: %.1f PEG from each of %d", Auras.key(pool_aura), hex(hdl), share, #members))
  return true
end

-- The running form's own moves are paid from its pool; with a keshin out every move may pay its tension in PEG.
VRFW.on("match:tension_pay:skill", function(ev)
  local hdl = ev.actor and ev.actor.handle
  local p = hdl and players[hdl]
  local skill = ev.skill
  if p == nil or skill == nil or exempt(hdl) then return nil end
  local form = p.form
  if form == nil then
    if Route.is_spirit_move(skill) and pay_partner_move(hdl, skill) and C.move_tension_free then return { cost_mult = 0 } end
    return nil
  end
  local tension = tonumber(ev.cost) or 0
  local route = Route.route(C, form, skill, tension)
  if route == "keshin_out_peg" then
    local left = Pools.pay(hdl, form.pool_aura, tension, true) or 0
    info(string.format("actor %s: keshin out: move %s costs its tension %d in PEG: %.0f left", hex(hdl), hex(skill), tension, left))
    return { cost_mult = 0 }
  end
  if route ~= "spirit" then return nil end
  local partners = aura_rule("shared_partners", hdl, form.pool_aura) or {}
  local share = form.move_cost / (1 + #partners)
  for _, h in ipairs(partners) do Pools.pay(h, form.pool_aura, share, true) end
  local left = Pools.pay(hdl, form.pool_aura, share, true) or 0
  info(string.format("actor %s: %s move %s costs %.0f %s: %.0f left", hex(hdl), form.totem and "totem" or (form.armour and "armour" or "keshin"),
    hex(skill), share, form.totem and "SP" or "PEG", left))
  if C.move_tension_free then return { cost_mult = 0 } end
  return nil
end)

-- An aura that runs on a pool starts without paying the hyper gauge.
VRFW.on("hook:PointsPendingPay", function(ev)
  if not Pools.any() then return nil end
  local address = ev.args[1]
  local a = type(address) == "number" and Memory.read_struct(ACTOR, address)
  if not a or a.PendArmed == 0 or a.Team > 1 then return nil end
  local flags = a.PendFlags
  if bit32.band(flags, PENDING_HYPER_GAUGE) == 0 or bit32.band(flags, PENDING_NO_COST) ~= 0 then return nil end
  local skill = Auras.type(a.PendSkill) ~= nil and a.PendSkill or a.PendSkill2
  if Pools.pool_aura_of(skill) == nil then return nil end
  local at, kind = Memory.field_of(ACTOR, "PendFlags")
  if at and Memory.write(kind, address + at, bit32.bor(flags, PENDING_NO_COST)) then
    info(string.format("actor %s: %s starts on its pool, without the hyper gauge", hex(a.Hdl), Auras.key(skill)))
  end
  return nil
end)

-- Command: the pool of the form player `hdl` runs now: ok, cur, max, active, armour, applies, source, totem.
function VictoryRoadDeluxe.Points.Peg(hdl)
  local p = players[tonumber(hdl) or 0]
  local form = p and p.form
  local v = form and Pools.get(p.hdl, form.pool_aura)
  if not v then return false, 0, 0, 0, 0, Pools.any() and 1 or 0, 0, 0 end
  return true, v.cur, v.max, 1, form.armour and 1 or 0, 1, 1, form.totem and 1 or 0
end

-- Command: what aura `aura`'s pool declares: ok, kind (1 PEG, 2 SP), max, own move cost, armour moves free.
function VictoryRoadDeluxe.Points.PegInfo(aura)
  aura = tonumber(aura) or 0
  if not started then start() end
  Auras.load()
  local pool_aura = Pools.pool_aura_of(aura)
  local pool = pool_aura and Pools.info(pool_aura)
  if not pool then return false, 0, 0, 0, 0 end
  local armour_moves_free = Pools.is_armour(aura) and C.armour_moves_free
  return true, Pools.is_totem(pool_aura) and 2 or 1, math.floor(pool.max + 0.5), math.floor(pool.move_cost + 0.5), armour_moves_free and 1 or 0
end

-- Whether the PEG, SP and PE pools run.
local function active_parts()
  if not started then start() end
  local ok, stamina = pcall(VRFW.resource.max, VRFW.resource.ROLES.stamina)
  return Pools.on(Pools.KESHIN), Pools.on(Pools.TOTEM), ok and stamina ~= nil
end

-- Command: which pools run: ok, PEG, SP, PE.
function VictoryRoadDeluxe.Points.ActiveParts()
  local peg, sp, pe = active_parts()
  return true, peg and 1 or 0, sp and 1 or 0, pe and 1 or 0
end

-- The crc of every match HUD layer of [config.hud_hidden_layers], read once.
local hud_hidden_layers = nil
local function hidden_layer_ids()
  if hud_hidden_layers == nil then
    hud_hidden_layers = {}
    for _, name in ipairs(VRFW.config("hud_hidden_layers.hidden_layers", {})) do
      if type(name) == "string" and name ~= "" then
        hud_hidden_layers[#hud_hidden_layers + 1] = VRFW.crc32(name)
      end
    end
  end
  return hud_hidden_layers
end

-- Command: false while any pool part is off (the hyper gauge still pays something); else true and the layers that the
-- match HUD hides, since the three pools pay every cost the hyper gauge paid.
function VictoryRoadDeluxe.Points.HudHiddenLayers()
  local peg, sp, pe = active_parts()
  if not (peg and sp and pe) then return false end
  return true, table.unpack(hidden_layer_ids())
end
