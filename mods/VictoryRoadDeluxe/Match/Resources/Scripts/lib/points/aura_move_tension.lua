-- The tension of an aura's own move while the PEG, SP and PE pools are all off (owner 2026-12-01): a keshin's (or its
-- armour's, or a totem's) move and the move a miximax gives pay the team's TENSION like any special move; the aura's
-- start keeps the game's hyper gauge and time. With any pool on, the pools pay these moves (Scripts/spirit_pools.lua).
--
-- The game pays a pending action in `Duel.ProcessPending` (hook `match:action_commit`): with the no-cost flag nothing is
-- paid; with the hyper gauge flag the cost goes to the hyper gauge; else a negative pending cost is looked up by the
-- pending kind (the move's slot cost for a slot move, the move's table cost for a form move; any other kind costs 0)
-- and `Stamina.TensionPay` takes it from the tension (RE v7.2.1, agents' hissatsu sheet). An aura move the game sends to
-- the hyper gauge or to no cost gets its slot cost as the pending cost and both flags cleared, so the game's own
-- `Stamina.TensionPay` takes it from the tension (the pay's passive rate and the `match:tension_pay` rules apply).

local Auras = VRFW.auras
local Memory = VRFW.memory
local band, bnot = bit32.band, bit32.bnot
local Route = require "lib/points/route"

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

-- `match:action_commit` pre with every pool off: an aura move the game would not pay from the tension pays its slot cost
-- there. `info` / `warn` are the caller's log lines.
function M.commit(actor, info, warn)
  if actor == nil or not Memory.is_pointer(actor) then return end
  local a = Memory.read_struct(ACTOR, actor)
  if a == nil or (a.PendArmed or 0) == 0 or a.Team == nil or a.Team > 1 then return end
  local flags, kind, cost = a.PendFlags or 0, a.PendKind or 0, a.PendCost or -1
  local hyper, free = band(flags, FLAG_HYPER_GAUGE) ~= 0, band(flags, FLAG_NO_COST) ~= 0
  local looked_up = cost >= 0 or kind == KIND_SLOT_MOVE or kind == KIND_FORM_MOVE
  if not hyper and not free and looked_up then return end
  local skill, source = nil, nil
  for _, id in ipairs({ a.PendSkill or 0, a.PendSkill2 or 0 }) do
    source = aura_move_source(a, actor, id)
    if source then
      skill = id
      break
    end
  end
  if skill == nil then return end
  local hex = VRFW.ids.hex_text
  local _, price = M.slot_cost(actor, skill)
  if price == nil or price <= 0 then
    warn(string.format("actor %s: %s move %s (pending flags 0x%X, kind %d): no slot of his holds a tension price: not charged",
      hex(a.Hdl), source, hex(skill), flags, kind))
    return
  end
  local wrote = write_actor(actor, "PendCost", price) and write_actor(actor, "PendFlags", band(flags, bnot(FLAG_HYPER_GAUGE + FLAG_NO_COST)))
  info(string.format("actor %s: %s move %s, every pool off: %s; its tension %d %s (pending flags 0x%X, kind %d)", hex(a.Hdl),
    source, hex(skill), hyper and "the game sent it to the hyper gauge" or "the game charged nothing", price,
    wrote and "paid through the game's tension pay" or "NOT written", flags, kind))
end

return M
