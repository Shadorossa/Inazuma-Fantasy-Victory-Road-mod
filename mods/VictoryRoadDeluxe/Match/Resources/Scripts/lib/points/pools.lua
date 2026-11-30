-- The keshin (PEG) and totem (SP) pools: which aura runs on which pool, and reading, paying and refilling a pool.
-- Each pool is a per-aura match resource of its own part; a part switched off leaves no resource and no pool.

local Auras = VRFW.auras

local M = {}

-- Resource keys by pool kind.
M.KESHIN = VRFW.mod .. ".keshin_points"
M.TOTEM = VRFW.mod .. ".totem_points"

-- Aura types of the aura table that run on a pool.
local KESHIN_TYPE, ARMOUR_TYPE, TOTEM_TYPE = 0, 1, 3

local declared = nil
local empty_below = 0

-- Learns which pool resources are declared and sets the empty level; answers PEG on, SP on and whether the service answered.
function M.start(empty_level)
  empty_below = empty_level
  declared = {}
  for _, key in ipairs({ M.KESHIN, M.TOTEM }) do
    local ok, max = pcall(VRFW.resource.max, key)
    if not ok then
      declared = nil
      return false, false, false
    end
    declared[key] = max ~= nil
  end
  return declared[M.KESHIN], declared[M.TOTEM], true
end

-- True when the pool of `key` runs (its part is read).
function M.on(key)
  return declared ~= nil and declared[key] == true
end

-- True when the pools of either kind run.
function M.any()
  return M.on(M.KESHIN) or M.on(M.TOTEM)
end

-- The pool aura of `aura` (an armour runs on its keshin's pool), or nil when it runs on no pool.
function M.pool_aura_of(aura)
  local kind = Auras.type(aura)
  if kind == KESHIN_TYPE and M.on(M.KESHIN) then return aura end
  if kind == ARMOUR_TYPE and M.on(M.KESHIN) then return Auras.spirit(aura) end
  if kind == TOTEM_TYPE and M.on(M.TOTEM) then return aura end
  return nil
end

-- True when the pool of aura `pool_aura` is a totem's SP bar.
function M.is_totem(pool_aura)
  return Auras.type(pool_aura) == TOTEM_TYPE
end

-- True when `aura` is a keshin armour.
function M.is_armour(aura)
  return Auras.type(aura) == ARMOUR_TYPE
end

-- The resource key of the pool of aura `pool_aura`.
function M.key_of(pool_aura)
  return M.is_totem(pool_aura) and M.TOTEM or M.KESHIN
end

-- What the pool of `pool_aura` declares: { max, move_cost, row }, or nil when the resource does not answer.
function M.info(pool_aura)
  local ok, info = pcall(VRFW.resource.pool, M.key_of(pool_aura), pool_aura)
  if ok and type(info) == "table" then return info end
  return nil
end

-- A free number of the pool's row (`atk`), or nil.
function M.row_value(pool_aura, name)
  local ok, v = pcall(VRFW.resource.pool_value, M.key_of(pool_aura), pool_aura, name)
  if ok and type(v) == "number" then return v end
  return nil
end

-- Player `hdl`'s pool of `pool_aura` this match: { cur, max, ratio, touched }, or nil.
function M.get(hdl, pool_aura)
  local ok, v = pcall(VRFW.resource.get, M.key_of(pool_aura), hdl, pool_aura)
  if ok and type(v) == "table" then return v end
  return nil
end

-- Adds `amount` (negative spends) to player `hdl`'s pool of `pool_aura`; true when the run time took it.
function M.add(hdl, pool_aura, amount)
  local ok, done = pcall(VRFW.resource.add, M.key_of(pool_aura), hdl, amount, false, pool_aura)
  return ok and done ~= nil and done ~= false
end

-- True when `cur` pays `cost` and is not empty.
function M.covers(cur, cost)
  return cur > empty_below and cur + empty_below >= math.max(cost, 0)
end

-- True when `cur` counts as empty.
function M.is_empty(cur)
  return cur <= empty_below
end

-- Spends `cost` from player `hdl`'s pool; `committed` spends what is left when it does not cover. Answers what is left, or nil when refused.
function M.pay(hdl, pool_aura, cost, committed)
  local v = M.get(hdl, pool_aura)
  if v == nil then return nil end
  cost = math.max(cost, 0)
  if not M.covers(v.cur, cost) then
    if not committed then return nil end
    cost = math.min(cost, v.cur)
  end
  local left = v.cur - cost
  -- What would stay under the empty level is spent too, so an empty pool reads 0.
  if M.is_empty(left) then
    cost, left = v.cur, 0
  end
  M.add(hdl, pool_aura, -cost)
  return left
end

-- Every aura that runs on a pool, as the aura table rows { aura, { type, pool = 1 } }.
function M.pool_rows()
  local rows = {}
  for _, id in ipairs(Auras.ids()) do
    if M.pool_aura_of(id) ~= nil then rows[#rows + 1] = { id, { type = Auras.type(id), pool = 1 } } end
  end
  return rows
end

return M
