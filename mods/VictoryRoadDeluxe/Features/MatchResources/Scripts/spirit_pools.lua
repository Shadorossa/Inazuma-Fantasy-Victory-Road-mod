-- Keshin, armour and totem pools (plan docs/plans/mods/victoryroaddeluxe-points-port.md): while a form runs, its pool's
-- share is its time left; at 0 the form ends and its pool refuses it for the rest of the match. The form's own move is
-- paid from the pool instead of tension, and the armour drains its keshin's pool every live second.
-- The framework runs every frame of it (the `[form]` table of the two resources, docs/framework/match-resource.md §7b):
-- the time held at the pool's share, the armour's drain, the end of an emptied form. This script only reacts to the
-- resource events (form_start, form_end, form_empty, step, empty) and to the move checks and pays.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.Points = VictoryRoadDeluxe.Points or {}

local Config = require "lib/points/config"
local Pools = require "lib/points/pools"
local Records = require "lib/points/records"
local Route = require "lib/points/route"
local Recycle = require "lib/points/recycle"
local AuraMoveTension = require "lib/points/aura_move_tension"

local info, warn = VRFW.logger("points")
local C = Config.read()
local Auras = VRFW.auras
local hex = VRFW.ids.hex_text

-- Per-player flags other parts set: a cost factor in percent, no pool at all, an armour that never drains.
local FLAG_PREFIX = VRFW.mod .. ".points."
-- The share steps of a running pool that send its `step` event: the menu feed's resolution.
local FEED, FEED_STEPS = "VictoryRoadDeluxe.points_pools", 256

local started = false
-- The start is waiting for the services (logged once).
local start_waiting = false
local players = {}

local function flag(name, hdl) return VRFW.flag(FLAG_PREFIX .. name .. "." .. hdl) or 0 end
local function cost_factor(hdl)
  local percent = flag("cost_pct", hdl)
  return percent > 0 and percent / 100 or 1.0
end
-- What the running form's own move costs player `p` now: the cost flag may change while the form runs.
local function own_cost(p, form) return form.move_cost * cost_factor(p.hdl) end
local function exempt(hdl) return flag("exempt", hdl) ~= 0 end
local function armour_free(hdl) return flag("armour_free", hdl) ~= 0 end

local function aura_rule(name, ...)
  local rules = VRFW.aura_rule
  if rules == nil or rules[name] == nil then return nil end
  local ok, a, b, c = pcall(rules[name], ...)
  if ok then return a, b, c end
  return nil
end

-- The record of player `hdl` (made on his first event; nil when he is no match player of either team).
local function player_of(hdl)
  local p = players[hdl]
  if p ~= nil then return p end
  local entry = VRFW.players.of(hdl)
  if entry == nil or entry.team > 1 then return nil end
  p = { hdl = hdl, team = entry.team, armour_starts = {}, cut = {}, form = nil, own_moves = {}, refused = {},
    run_spent = {}, resummon = {} }
  players[hdl] = p
  return p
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

-- True when the running form's own move can be paid from its pool (shared with a group keshin's partners), or when the
-- match's script started the form and still needs it (it then costs what the pool has left).
local function own_move_covered(p, form)
  if VRFW.match.kept_aura(p.hdl) == form.aura then return true end
  local partners = aura_rule("shared_partners", p.hdl, form.pool_aura) or {}
  local share = own_cost(p, form) / (1 + #partners)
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
    Records.set(Records.PAIR, { p.hdl, move }, "cost", paid_by_pool and math.floor(own_cost(p, form) + 0.5) or nil)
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
end

-- The menu feed of the pools that run (VRFW.menu_feed, docs/framework/menu-event.md «Menu feeds»): handle, share of
-- the pool (in steps of 1/FEED_STEPS) and 1 for a totem's, per player whose form runs on a pool. The match HUD's buff
-- bar (graft victoryroaddeluxe_points_buff_bar) draws from it instead of asking CMND_VICTORYROADDELUXE_POINTS_PEG for
-- every aura entry each frame; it is sent again only when a pool event changed it.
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

-- After a pool changed for player `p` (and the members of his group keshin `pool_aura`): the plate tables, the
-- team's offers to summon a spent keshin again and the menu feed.
local function settle(p, pool_aura)
  publish(p)
  for _, h in ipairs(pool_aura and group_of(p.hdl, pool_aura) or {}) do
    local member = h ~= p.hdl and player_of(h)
    if member then publish(member) end
  end
  if Pools.on(Pools.KESHIN) then
    local list = VRFW.players.frame()
    for _, q in pairs(players) do
      if q.team == p.team then Recycle.update_resummon(q, list, flag, mark_spent) end
    end
  end
  Records.flush()
  publish_feed()
end

local function reset_match()
  players = {}
  pcall(VRFW.menu_feed.set, FEED, nil)
  Records.clear_match()
  Records.set(Records.TEAM, Records.SHARED_TEAM, "armour_blocks_keshin_move", C.armour_blocks_keshin_move and 1 or 0)
  for team = 0, 1 do Records.set(Records.TEAM, team, "cost", 1) end
  Records.flush()
end

-- The sender of the HUD parts' feed (defined with the feed below); start() calls it once the pools know their parts.
local publish_parts

-- Starts the pools once the services answer; true when they run.
local function start()
  if started then return Pools.any() end
  local keshin_on, totem_on, answered = Pools.start(C.empty_below)
  if not answered or not Auras.load() then
    if not start_waiting then warn("the match resource service or the aura table is not ready: the pools start once they are") end
    start_waiting = true
    return false
  end
  started = true
  publish_parts()
  if not Pools.any() then
    info("keshin and totem points are off: keshin, armours and totems run on the game's time")
    return false
  end
  Records.replace_auras(Pools.pool_rows())
  reset_match()
  info(string.format("on: PEG %s, SP %s; armour drain factor %s x cost scale %s; spirit moves %s",
    keshin_on and "on" or "off", totem_on and "on" or "off", C.armour_drain_factor, C.cost_scale,
    C.keshin_moves_all_peg and "and (keshin out) every move's tension paid from PEG" or "paid from their pool"))
  return true
end

-- The form `aura` of player `p` on its pool, or nil (and the reason logged) when the pools leave it on its own time.
local function form_of(p, aura)
  if exempt(p.hdl) then return nil end
  local pool_aura = Pools.pool_aura_of(aura)
  local pool = pool_aura and Pools.info(pool_aura)
  if pool == nil then
    if p.unpooled ~= aura then
      p.unpooled = aura
      warn(string.format("actor %s T%d: aura %s has no pool: its own time runs", hex(p.hdl), p.team, Auras.key(aura)))
    end
    return nil
  end
  local armour, totem = Pools.is_armour(aura), Pools.is_totem(pool_aura)
  return { aura = aura, pool_aura = pool_aura, armour = armour, totem = totem, summoned = not armour,
    free = armour and armour_free(p.hdl), max = pool.max, move_cost = pool.move_cost or 0 }
end

-- What the framework runs the form with: the group's pools, the armour's drain, an armour's full time.
local function configure(key, p, form)
  local drain = 0
  if form.armour and not form.free then
    local atk = Pools.row_value(form.pool_aura, "atk") or C.default_atk
    drain = Config.armour_drain_per_s(C, form.max, atk) * cost_factor(p.hdl)
  end
  form.key, form.factor = key, cost_factor(p.hdl)
  local ok, code = VRFW.resource.form(key, p.hdl, { holders = group_of(p.hdl, form.pool_aura) or {}, drain_per_s = drain,
    full_time = form.free, steps = FEED_STEPS })
  if not ok then warn(string.format("actor %s: %s %s not run on its pool (code %s)", hex(p.hdl), key, Auras.key(form.aura), tostring(code))) end
end

-- A cost flag that changed while the form runs: the armour's drain and what the plates show follow it.
local function follow_cost(p)
  local form = p.form
  if form == nil or form.factor == cost_factor(p.hdl) then return end
  configure(form.key, p, form)
  settle(p, form.pool_aura)
end

-- A form of the pool kinds started or changed (a keshin became its armour).
local function on_form_start(key, hdl, aura)
  local p = player_of(hdl)
  if p == nil then return end
  local old, form = p.form, form_of(p, aura)
  if form == nil then
    pcall(VRFW.resource.form, key, hdl, { own_time = true })
  else
    local before = Pools.get(hdl, form.pool_aura)
    if before and not before.touched then
      Pools.add(hdl, form.pool_aura, 0)
      info(string.format("actor %s T%d: %s %s = %.0f, its move costs %.0f", hex(hdl), p.team, form.totem and "SP bar" or "PEG pool",
        Auras.key(form.pool_aura), form.max, own_cost(p, form)))
    end
    if form.armour and not (old and old.armour) then armour_started(p, form.pool_aura, aura) end
    if not form.armour and not form.totem and not (old and old.pool_aura == form.pool_aura) then
      Recycle.summoned(p, form.pool_aura, VRFW.players.frame(), flag)
    end
    configure(key, p, form)
    info(string.format("actor %s T%d: %s %s on", hex(hdl), p.team, form.totem and "totem" or (form.armour and "armour" or "keshin"), Auras.key(aura)))
  end
  Recycle.form_changed(p, old, form, flag)
  p.form = form
  settle(p, (form or old or {}).pool_aura)
end

-- The form `aura` no longer runs.
local function on_form_end(hdl, aura)
  local p = players[hdl]
  local old = p and p.form
  if old == nil or old.aura ~= aura then return end
  info(string.format("actor %s T%d: %s over", hex(hdl), p.team, old.totem and "totem" or (old.armour and "armour" or "keshin")))
  Recycle.form_changed(p, old, nil, flag)
  p.form = nil
  settle(p, old.pool_aura)
end

-- The running form's pool is empty in open play: the framework set its time to 0.
local function on_form_empty(hdl, pool_aura)
  local p = players[hdl]
  local form = p and p.form
  if form == nil or form.pool_aura ~= pool_aura then return end
  if not (form.armour and form.free) then report_gauge_empty(hdl) end
  mark_spent(p, pool_aura)
  settle(p, pool_aura)
end

for _, key in ipairs({ Pools.KESHIN, Pools.TOTEM }) do
  local prefix = "match:resource:" .. key .. ":"
  VRFW.on(prefix .. "match_start", function()
    if start() then reset_match() end
    return nil
  end)
  VRFW.on(prefix .. "form_start", function(ev)
    if ev.actor and ev.skill and start() then on_form_start(key, ev.actor.handle, ev.skill) end
    return nil
  end)
  VRFW.on(prefix .. "form_end", function(ev)
    if ev.actor and ev.skill and start() then on_form_end(ev.actor.handle, ev.skill) end
    return nil
  end)
  VRFW.on(prefix .. "form_empty", function(ev)
    if ev.actor and ev.skill and start() then on_form_empty(ev.actor.handle, ev.skill) end
    return nil
  end)
  -- a drained or damaged pool moved a share step, or the match's script started or stopped needing the form: what it
  -- covers and the HUD feed
  VRFW.on(prefix .. "step", function(ev)
    local p = ev.actor and start() and players[ev.actor.handle]
    if p then settle(p, ev.skill) end
    return nil
  end)
  -- any pool of a player that reaches 0 (a pay, the armour's drain, an aura duel) refuses its aura for the match
  VRFW.on(prefix .. "empty", function(ev)
    local p = ev.actor and ev.skill and start() and player_of(ev.actor.handle)
    if p == nil then return nil end
    mark_spent(p, ev.skill)
    settle(p, ev.skill)
    return nil
  end)
end

-- The tension price of move `skill` in the player's move slots (0 when it is in none).
local function tension_cost_of(entry, skill)
  local _, price = AuraMoveTension.slot_cost(entry.address, skill)
  return price or 0
end

-- A spirit's own move refused while its pool cannot pay it or under the armour; with a keshin out on "peg", any move PEG cannot pay.
VRFW.on("match:move_check", function(ev)
  local p = ev.actor and players[ev.actor.handle]
  if p == nil or ev.skill == nil then return nil end
  follow_cost(p)
  if p.refused[ev.skill] then return { block = true } end
  if p.keshin_out_points ~= nil then
    local entry = VRFW.players.of(p.hdl)
    local tension = entry and tension_cost_of(entry, ev.skill) or 0
    if tension > 0 and not Pools.covers(p.keshin_out_points, tension) then return { block = true } end
  end
  return nil
end)

-- A price quote (ev.quote, docs/framework/move-price.md): names the pool that would pay `amount` of the move and what
-- player `hdl` holds in it, and pays nothing.
local function quote_pool(hdl, pool_aura, amount)
  local v = Pools.get(hdl, pool_aura)
  VRFW.move_price_pool(Pools.is_totem(pool_aura) and 2 or 1, amount, v and v.cur or 0)
end

-- Pays a group keshin's move: every member pays his share; answers its pool aura when it was such a move (a price
-- quote only names it).
local function pay_partner_move(hdl, skill, quote)
  local partner_move, spirit, members = aura_rule("partner_move", hdl)
  if partner_move ~= skill or type(members) ~= "table" then return nil end
  local pool_aura = Pools.pool_aura_of(spirit)
  local pool = pool_aura and Pools.info(pool_aura)
  if pool == nil then return nil end
  local share = pool.move_cost / math.max(#members, 1)
  if quote then
    quote_pool(hdl, pool_aura, share)
    return pool_aura
  end
  for _, h in ipairs(members) do Pools.pay(h, pool_aura, share, true) end
  info(string.format("group keshin %s: %s used its move: %.1f PEG from each of %d", Auras.key(pool_aura), hex(hdl), share, #members))
  return pool_aura
end

-- The running form's own moves are paid from its pool; with a keshin out every move may pay its tension in PEG. A price
-- quote (ev.quote == 1) answers the same and only names the pool (VRFW.move_price_pool): nothing is paid or settled.
VRFW.on("match:tension_pay:skill", function(ev)
  local hdl = ev.actor and ev.actor.handle
  local skill = ev.skill
  if hdl == nil or skill == nil or not start() or exempt(hdl) then return nil end
  local p = player_of(hdl)
  if p == nil then return nil end
  local quote = ev.quote == 1
  local form = p.form
  if form == nil then
    local pool_aura = Route.is_spirit_move(skill) and pay_partner_move(hdl, skill, quote)
    if not pool_aura then return nil end
    if not quote then settle(p, pool_aura) end
    if C.move_tension_free then return { cost_mult = 0 } end
    return nil
  end
  local tension = tonumber(ev.cost) or 0
  local route = Route.route(C, form, skill, tension)
  if route == "keshin_out_peg" and quote then
    quote_pool(hdl, form.pool_aura, tension)
    return { cost_mult = 0 }
  end
  if route == "keshin_out_peg" then
    local left = Pools.pay(hdl, form.pool_aura, tension, true) or 0
    info(string.format("actor %s: keshin out: move %s costs its tension %d in PEG: %.0f left", hex(hdl), hex(skill), tension, left))
    settle(p, form.pool_aura)
    return { cost_mult = 0 }
  end
  if route ~= "spirit" then return nil end
  local partners = aura_rule("shared_partners", hdl, form.pool_aura) or {}
  local share = own_cost(p, form) / (1 + #partners)
  if quote then
    quote_pool(hdl, form.pool_aura, share)
    if C.move_tension_free then return { cost_mult = 0 } end
    return nil
  end
  for _, h in ipairs(partners) do Pools.pay(h, form.pool_aura, share, true) end
  local left = Pools.pay(hdl, form.pool_aura, share, true) or 0
  info(string.format("actor %s: %s move %s costs %.0f %s: %.0f left", hex(hdl), form.totem and "totem" or (form.armour and "armour" or "keshin"),
    hex(skill), share, form.totem and "SP" or "PEG", left))
  settle(p, form.pool_aura)
  if C.move_tension_free then return { cost_mult = 0 } end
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
  start()
  Auras.load()
  local pool_aura = Pools.pool_aura_of(aura)
  local pool = pool_aura and Pools.info(pool_aura)
  if not pool then return false, 0, 0, 0, 0 end
  local armour_moves_free = Pools.is_armour(aura) and C.armour_moves_free
  return true, Pools.is_totem(pool_aura) and 2 or 1, math.floor(pool.max + 0.5), math.floor(pool.move_cost + 0.5), armour_moves_free and 1 or 0
end

-- The crc of every layer name of [config.hud_hidden_layers] list `key`, read once per list.
local layer_lists = {}
local function layer_ids(key)
  if layer_lists[key] == nil then
    local ids = {}
    for _, name in ipairs(VRFW.config("hud_hidden_layers." .. key, {})) do
      if type(name) == "string" and name ~= "" then
        ids[#ids + 1] = VRFW.crc32(name)
      end
    end
    layer_lists[key] = ids
  end
  return layer_lists[key]
end

-- The match without hyper states (row «Hipertécnicas» off): the flag Content/Techniques/Hypertechniques/no_hyper.toml sets at each
-- match start (its rules run before this script's handlers of the same trigger).
local NO_HYPER_FLAG = "VictoryRoadDeluxe.no_hyper"
local match_seen = false

-- The menu feed of the match HUD's parts (VRFW.menu_feed, docs/framework/menu-event.md «Menu feeds»): PEG, SP and PE
-- on (1 / 0), then the crc of every match HUD layer to keep hidden (graft victoryroaddeluxe_points_hyper_gauge): the
-- hyper gauge layers of `hidden_layers` while the three pools all run (they pay every cost it paid), the layers of
-- `no_hyper_layers` too in a match without hyper states (no form starts). Sent once per match, when the match started
-- and the pools know which parts run; cleared at the match end.
local PARTS_FEED = "VictoryRoadDeluxe.points_hud_parts"

publish_parts = function()
  if not (match_seen and started) then return end
  local ok, stamina = pcall(VRFW.resource.max, VRFW.resource.ROLES.stamina)
  local peg, sp, pe = Pools.on(Pools.KESHIN), Pools.on(Pools.TOTEM), ok and stamina ~= nil
  local out, seen = { peg and 1 or 0, sp and 1 or 0, pe and 1 or 0 }, {}
  local function add(ids)
    for _, id in ipairs(ids) do
      if not seen[id] then
        seen[id] = true
        out[#out + 1] = id
      end
    end
  end
  if peg and sp and pe then add(layer_ids("hidden_layers")) end
  if (tonumber(VRFW.flag(NO_HYPER_FLAG)) or 0) ~= 0 then add(layer_ids("no_hyper_layers")) end
  pcall(VRFW.menu_feed.set, PARTS_FEED, out)
end

VRFW.on("match:start", function()
  match_seen = true
  if started then publish_parts() else start() end
  return nil
end)
VRFW.on("match:end", function()
  match_seen = false
  pcall(VRFW.menu_feed.set, PARTS_FEED, nil)
  return nil
end)

-- An aura's own move that no running pool pays (a keshin's with the PEG off, a totem's with the SP off, the move a
-- miximax gives) pays the team's tension through the game's own pay instead of the hyper gauge or nothing
-- (lib/points/aura_move_tension.lua). Waits until the pools know which parts run.
VRFW.on("match:action_commit", function(ev)
  start()
  if not started then return nil end
  AuraMoveTension.commit(ev.args and ev.args[1], info, warn)
  return nil
end)
