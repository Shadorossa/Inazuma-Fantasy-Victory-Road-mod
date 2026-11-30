--- Advanced: Library: the seed words of a daily rule's draw; the draws are methods of the one generator VRFW.random.

local M = {}

local function int(v, default)
  v = tonumber(v)
  return v and math.floor(v) or default
end

--- Advanced: The seed of `rule` (salt, version) for draw `id` (a day or period id): the generator's name and words, for VRFW.random(VRFW.daily.seed(rule, id)).
function M.seed(rule, id)
  if type(rule) ~= "table" then
    return nil, "rule"
  end
  return tostring(rule.salt or ""), { int(id, 0), int(rule.version, 1) }
end

--- Advanced: The entry of `pool` for period `id` of a rule that refreshes (salt, version): consecutive ids walk the whole
--- pool once per lap, so no entry comes back before every other one went by; nil, why for an empty pool or a bad rule.
function M.cycle(rule, pool, id)
  if type(rule) ~= "table" or type(pool) ~= "table" then
    return nil, "rule"
  end
  return VRFW.random(tostring(rule.salt or ""), { int(rule.version, 1) }):cycle(pool, int(id, 0))
end

return M
