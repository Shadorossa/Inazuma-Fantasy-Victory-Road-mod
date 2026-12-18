-- The tension of an aura's own move that no running pool pays (owner 2026-12-01, 2026-12-09): a keshin's (or its
-- armour's) move while the PEG pool is off, a totem's move while the SP pool is off, and the move a miximax gives (no pool
-- pays it) pay the team's TENSION like any special move; the aura's start keeps the game's hyper gauge and time. A move
-- its pool pays is left to the pools (Scripts/spirit_pools.lua).
--
-- The game pays a pending action in `Duel.ProcessPending` (hook `match:action_commit`): with the no-cost flag nothing is
-- paid; with the hyper gauge flag the cost goes to the hyper gauge; else a negative pending cost is looked up by the
-- pending kind (the move's slot cost for a slot move, the move's table cost for a form move; any other kind costs 0)
-- and `Stamina.TensionPay` takes it from the tension (RE v7.2.1, agents' hissatsu sheet). An aura move the game sends to
-- the hyper gauge or to no cost gets its slot cost as the pending cost and both flags cleared, so the game's own
-- `Stamina.TensionPay` takes it from the tension (the pay's passive rate and the `match:tension_pay` rules apply). Every
-- aura move no pool pays leaves one log line: what it pays, or why it pays nothing.

local Auras = VRFW.auras
local Memory = VRFW.memory
local band, bnot = bit32.band, bit32.bnot
local Route = require "lib/points/route"
local Pools = require "lib/points/pools"

local M = {}

-- The game's match actor and match unit records (bound to the game profile in points.toml).
local ACTOR, UNIT = "MatchActor", "MatchUnit"
-- Pending action flags (crates/vrfw/base/src/signatures/play.rs PENDING_FLAG_NO_COST / PENDING_FLAG_HYPER_GAUGE).
local FLAG_NO_COST, FLAG_HYPER_GAUGE = 0x08, 0x10
-- Pending kinds whose negative cost the game looks up (a slot move, a form move); any other kind pays nothing.
local KIND_SLOT_MOVE, KIND_FORM_MOVE = 2, 3

local field_cache = {}

local function write_actor(actor, field, value)
  local f = field_cache[field]
  if f == nil then
    local at, kind = Memory.field_of(ACTOR, field)
    f = at and { at = at, kind = kind } or false
    field_cache[field] = f
  end
  return f and Memory.write(f.kind, actor + f.at, value) or false
end

-- The unit slot that holds move `skill` and its tension price (the game's slot cost: the move's table cost x the
-- player's cost rate), or nil when no slot of the player at actor address `actor` holds it.
function M.slot_cost(actor, skill)
  local unit_address = VRFW.players.unit_of(actor)
  local unit = unit_address and Memory.read_struct(UNIT, unit_address)
  if unit == nil then return nil end
  local slot = 0
  while unit["S" .. slot] ~= nil do
    if unit["S" .. slot] == skill then return slot, unit["Cost" .. slot] or 0 end
    slot = slot + 1
  end
  return nil
end

-- True when the plates lend the slot that holds `slot` to player `hdl` (a miximax's partner move, a spirit's move).
local function lent_slot(hdl, slot)
  local ok, lends = pcall(VRFW.extra_slot.lends, hdl)
  if not ok or type(lends) ~= "table" then return false end
  for _, l in ipairs(lends) do
    if l.slot == slot then return true end
  end
  return false
end

-- What gives player `a` move `skill`: "spirit" (a keshin's, armour's or totem's own move), "form" (the move of his
-- running summon or metamorphosis, a miximax's included), "lent" (a move the plates lend him: a miximax's partner
-- move), or nil for a move of his own and for an aura.
local function aura_move_source(a, actor, skill)
  if skill == nil or skill == 0 or Auras.type(skill) ~= nil then return nil end
  if Route.is_spirit_move(skill) then return "spirit" end
  for _, aura in ipairs({ a.SummonSkill or 0, a.MetaSkill or 0 }) do
    if aura ~= 0 and Auras.aura_move(aura) == skill then return "form" end
  end
  local slot = M.slot_cost(actor, skill)
  if slot ~= nil and lent_slot(a.Hdl, slot) then return "lent" end
  return nil
end

-- True when a running pool pays move `skill` of source `source` (aura_move_source) of the player at actor record `a`: a
-- spirit's own move whose running aura has a pool (an armour's runs on its keshin's); a spirit move whose aura does not
-- run on him (a group keshin's move) on the keshin pool. A miximax's moves have no pool.
local function pool_pays(a, source, skill)
  if source ~= "spirit" then return false end
  for _, aura in ipairs({ a.SummonSkill or 0, a.MetaSkill or 0 }) do
    if aura ~= 0 then
      local pool_aura = Pools.is_armour(aura) and Auras.spirit(aura) or aura
      if Route.own_moves({ aura = aura, pool_aura = pool_aura })[skill] then
        return Pools.pool_aura_of(aura) ~= nil
      end
    end
  end
  return Pools.on(Pools.KESHIN)
end

-- `match:action_commit` pre, the pools started: an aura move the game would not pay from the tension and no running pool
-- pays pays its slot cost there. `info` / `warn` are the caller's log lines.
function M.commit(actor, info, warn)
  if actor == nil or not Memory.is_pointer(actor) then return end
  local a = Memory.read_struct(ACTOR, actor)
  if a == nil or (a.PendArmed or 0) == 0 or a.Team == nil or a.Team > 1 then return end
  local flags, kind, cost = a.PendFlags or 0, a.PendKind or 0, a.PendCost or -1
  local hyper, free = band(flags, FLAG_HYPER_GAUGE) ~= 0, band(flags, FLAG_NO_COST) ~= 0
  local skill, source = nil, nil
  for _, id in ipairs({ a.PendSkill or 0, a.PendSkill2 or 0 }) do
    source = aura_move_source(a, actor, id)
    if source then
      skill = id
      break
    end
  end
  if skill == nil or pool_pays(a, source, skill) then return end
  local hex = VRFW.ids.hex_text
  -- the game pays this one by itself: a cost already in the pending action, or the move's own table cost
  if not hyper and not free and (cost > 0 or (cost < 0 and kind == KIND_FORM_MOVE)) then
    info(string.format("actor %s: %s move %s, no pool pays it: the game takes its tension %s", hex(a.Hdl), source, hex(skill),
      cost > 0 and tostring(cost) or "(the move's table cost)"))
    return
  end
  local _, price = M.slot_cost(actor, skill)
  if price == nil or price <= 0 then
    warn(string.format("actor %s: %s move %s (pending flags 0x%X, kind %d): no slot of his holds a tension price: not charged",
      hex(a.Hdl), source, hex(skill), flags, kind))
    return
  end
  if not hyper and not free and cost < 0 and kind == KIND_SLOT_MOVE then
    info(string.format("actor %s: %s move %s, no pool pays it: the game takes its tension %d", hex(a.Hdl), source, hex(skill), price))
    return
  end
  local wrote = write_actor(actor, "PendCost", price) and write_actor(actor, "PendFlags", band(flags, bnot(FLAG_HYPER_GAUGE + FLAG_NO_COST)))
  info(string.format("actor %s: %s move %s, no pool pays it: %s; its tension %d %s (pending flags 0x%X, kind %d)", hex(a.Hdl),
    source, hex(skill), hyper and "the game sent it to the hyper gauge" or "the game charged nothing", price,
    wrote and "paid through the game's tension pay" or "NOT written", flags, kind))
end

return M
