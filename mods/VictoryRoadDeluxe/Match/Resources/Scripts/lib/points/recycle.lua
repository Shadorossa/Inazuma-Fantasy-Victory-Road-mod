-- The «Reciclaje» rank effects on the keshin pools (the Recycling folders (`<kind>/Recycling/`), docs/plans/vrd-archetype-recycling.md). The
-- archetype's passives set per-player rule flags (VRFW block PlayerFlag) and this module reads them:
--   <prefix>.refund_pct.<handle>           a keshin run that ends without emptying its pool gives back this % of the
--                                          PEG the run spent (rank 3);
--   <prefix>.team_resummon_parts.<handle>  a keshin whose PEG ran out may be summoned again with a full pool, its pool
--                                          size paid by the teammates in this many parts from their own keshin PEG; a
--                                          part one cannot pay is spread over the others (rank 5, unlimited).
-- Every number is a flag value the passive declarations hold; none is written here.

local Pools = require "lib/points/pools"
local Records = require "lib/points/records"

local M = {}

local info = VRFW.logger("points")
local hex = VRFW.ids.hex_text
local Auras = VRFW.auras

-- What player `hdl` spent from his PEG pool of `pool_aura` this match (VRFW.resource.spent), or nil.
local function spent(hdl, pool_aura)
  local ok, v = pcall(VRFW.resource.spent, Pools.KESHIN, hdl, pool_aura)
  return ok and tonumber(v) or nil
end

local function is_keshin_pool(form)
  return form ~= nil and not form.totem
end

-- The form of player `p` changes from `old` to `new` (either may be nil): a keshin run that starts remembers what its
-- pool had spent; one that ends (no form follows on that pool) refunds its share. `flag(name, hdl)` reads the flags.
function M.form_changed(p, old, new, flag)
  local same = old ~= nil and new ~= nil and old.pool_aura == new.pool_aura
  if same then return end
  if is_keshin_pool(old) then
    local start = p.run_spent[old.pool_aura]
    p.run_spent[old.pool_aura] = nil
    local pct = flag("refund_pct", p.hdl)
    local now = spent(p.hdl, old.pool_aura)
    if pct > 0 and start and now and not p.cut[old.pool_aura] then
      local back = (now - start) * pct / 100
      if back > 0 and Pools.add(p.hdl, old.pool_aura, back) then
        info(string.format("actor %s T%d: %s dismissed: %.0f PEG back (%d %% of the %.0f its run spent)", hex(p.hdl), p.team,
          Auras.key(old.pool_aura), back, pct, now - start))
      end
    end
  end
  if is_keshin_pool(new) then p.run_spent[new.pool_aura] = spent(p.hdl, new.pool_aura) end
end

-- The teammates of `p` in this frame's actor list who hold a keshin pool: the payer list of
-- VRFW.aura_rule.cover_plan ({ { hdl, held } }) and each payer's pool aura.
local function payers(p, list)
  local ok, slots = pcall(VRFW.extra_slot.players)
  local out, auras = {}, {}
  if not ok or type(slots) ~= "table" then return out, auras end
  for _, e in ipairs(list or {}) do
    local s = e.team == p.team and e.handle ~= p.hdl and slots[e.handle]
    local pool_aura = s and Pools.pool_aura_of(s.skill or 0)
    if pool_aura and not Pools.is_totem(pool_aura) then
      local v = Pools.get(e.handle, pool_aura)
      local pool = v == nil and Pools.info(pool_aura)
      out[#out + 1] = { e.handle, v and v.cur or (pool and pool.max or 0) }
      auras[e.handle] = pool_aura
    end
  end
  return out, auras
end

-- The team's payment for summoning `pool_aura` of `p` again (its pool size in `parts`), or nil when it cannot cover it.
local function plan_of(p, pool_aura, list, parts)
  local pool = Pools.info(pool_aura)
  if pool == nil or not (pool.max > 0) then return nil end
  local who, auras = payers(p, list)
  local ok, plan = pcall(VRFW.aura_rule.cover_plan, pool.max, parts, who)
  if not ok or type(plan) ~= "table" then return nil end
  return plan, auras, pool.max
end

local function set_spent(p, pool_aura, on)
  Records.set(Records.PAIR, { p.hdl, pool_aura }, "empty", on and 1 or nil)
  for _, armour in ipairs(Auras.armours_of(pool_aura)) do Records.set(Records.PAIR, { p.hdl, armour }, "empty", on and 1 or nil) end
  pcall(VRFW.extra_slot.spent, p.hdl, pool_aura, on)
end

-- Each frame, for a player without a running form: a keshin spent for the match is offered again while his team's
-- rank flag holds and the teammates can pay it, and spent again when they no longer can. `mark_spent(p, pool_aura)`
-- locks a pool the way the pools do.
function M.update_resummon(p, list, flag, mark_spent)
  if p.form ~= nil or (next(p.cut) == nil and next(p.resummon) == nil) then return end
  local parts = flag("team_resummon_parts", p.hdl)
  for pool_aura in pairs(p.cut) do
    if parts > 0 and not Pools.is_totem(pool_aura) and plan_of(p, pool_aura, list, parts) then
      p.cut[pool_aura] = nil
      p.resummon[pool_aura] = true
      set_spent(p, pool_aura, false)
      info(string.format("actor %s T%d: %s may be summoned again, paid by the team (%d parts)", hex(p.hdl), p.team,
        Auras.key(pool_aura), parts))
    end
  end
  for pool_aura in pairs(p.resummon) do
    if not (parts > 0 and plan_of(p, pool_aura, list, parts)) then
      p.resummon[pool_aura] = nil
      mark_spent(p, pool_aura)
    end
  end
end

-- A keshin offered again starts: the teammates pay its pool size and its pool is full again. Answers true when it
-- was paid (else its empty pool ends the form as usual).
function M.summoned(p, pool_aura, list, flag)
  if not p.resummon[pool_aura] then return false end
  p.resummon[pool_aura] = nil
  local parts = flag("team_resummon_parts", p.hdl)
  local plan, auras, size = nil, nil, nil
  if parts > 0 then plan, auras, size = plan_of(p, pool_aura, list, parts) end
  if plan == nil then return false end
  for _, row in ipairs(plan) do
    local h, pay = row[1], row[2]
    if auras[h] and pay > 0 then Pools.pay(h, auras[h], pay, true) end
  end
  local v = Pools.get(p.hdl, pool_aura)
  Pools.add(p.hdl, pool_aura, size - (v and v.cur or 0))
  info(string.format("actor %s T%d: %s summoned again: %.0f PEG paid by %d teammate(s), its pool full", hex(p.hdl), p.team,
    Auras.key(pool_aura), size, #plan))
  return true
end

return M
