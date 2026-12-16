-- Read a value with a default: number, integer, boolean, list, clamp, round. Call: at load or in a handler.
-- VRFW.value: values with a default, for any mod's scripts (read VRFW.value.<name>, no require).

local floor, ceil = math.floor, math.ceil

local value = {}

--- VRFW.value.number(v, default): v as a number, or default when v is not one. Call: at load or in a handler.
function value.number(v, default)
  v = tonumber(v)
  if v == nil or v ~= v then
    return default
  end
  return v
end

--- VRFW.value.integer(v, default): v as a whole number (rounded toward zero), or default. Call: at load or in a handler.
function value.integer(v, default)
  v = value.number(v, nil)
  if v == nil then
    return default
  end
  if v >= 0 then
    return floor(v)
  end
  return ceil(v)
end

--- VRFW.value.boolean(v, default): v as a boolean, or default when v is not one. Call: at load or in a handler.
function value.boolean(v, default)
  if v == nil then
    return default
  end
  return v == true
end

--- VRFW.value.percent(v, default): the share of a percentage written as text ("85%" = 0.85, "+15%" = 0.15); a number is
--- that share already; default when v is neither. Call: at load or in a handler.
function value.percent(v, default)
  local n = type(v) == "string" and tonumber(v:match("^%s*([%+%-]?[%d%.]+)%s*%%%s*$")) or nil
  if n ~= nil then
    return n / 100
  end
  return value.number(v, default)
end

--- VRFW.value.factor(v, default): what a change in percent multiplies by ("+15%" = 1.15, "-5%" = 0.95); default when v
--- is no percentage. Call: at load or in a handler.
function value.factor(v, default)
  local n = type(v) == "string" and tonumber(v:match("^%s*([%+%-]?[%d%.]+)%s*%%%s*$")) or nil
  if n == nil then
    return default
  end
  return (100 + n) / 100
end

--- VRFW.value.list(v, default): v when it is a list, else default. Call: at load or in a handler.
function value.list(v, default)
  if v == nil then
    return default
  end
  if type(v) ~= "table" then
    return { v }
  end
  return v
end

--- VRFW.value.clamp(v, default, min, max): v as a number kept between min and max, or default. Call: at load or in a handler.
function value.clamp(v, default, min, max)
  v = value.number(v, nil)
  if v == nil then
    return default
  end
  if min and v < min then
    v = min
  end
  if max and v > max then
    v = max
  end
  return v
end

--- VRFW.value.at_level(top, from, level, factor): one config value at a difficulty level, as `[[VRFW.Match.AiLevels]]`
--- builds it (docs/framework/match-ai.md 2b): `from` = { values = [...] } gives the level's entry (1-based);
--- a number moves from it to `top` by `factor` (1 = `top`); nil keeps `top`. Call: at load or in a handler.
function value.at_level(top, from, level, factor)
  if type(from) == "table" then
    local list = from.values
    local at = type(list) == "table" and value.number(list[level], nil) or nil
    if at == nil then
      return top
    end
    return at
  end
  local start = value.number(from, nil)
  if start == nil or factor == nil or factor >= 1 then
    return top
  end
  return start + factor * (top - start)
end

--- VRFW.value.round(x, places): x rounded to `places` decimals (halves away from zero). Call: at load or in a handler.
function value.round(x, places)
  local scale = 1
  if places ~= nil and places ~= 0 then
    scale = 10 ^ places
    x = x * scale
  end
  if x >= 0 then
    x = floor(x + 0.5)
  else
    x = -floor(-x + 0.5)
  end
  if scale ~= 1 then
    return x / scale
  end
  return x
end

return value
