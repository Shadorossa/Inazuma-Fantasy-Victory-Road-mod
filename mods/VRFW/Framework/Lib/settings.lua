--- Library: the author settings of a mod ([config.*]) read strictly: a missing value is an error, never a
--- default written again in code (docs/framework/config-ranges.md «Required settings»).

local M = {}

-- "[config.<section>] <key>" for a dotted path, for the error text.
local function where(path)
  local section, key = tostring(path):match("^(.*)%.([^.]+)$")
  if section == nil then return "[config." .. tostring(path) .. "]" end
  return "[config." .. section .. "] " .. key
end

-- The value at `path`, or nil and why it cannot be used (missing, not a `kind`, outside [min, max]).
local function checked(path, kind, min, max)
  local v = VRFW.files.config(path)
  if v == nil then return nil, where(path) .. " is missing" end
  if (min ~= nil or max ~= nil) and type(v) ~= "number" then
    return nil, where(path) .. " is a " .. type(v) .. ", not a number"
  end
  if (min ~= nil and v < min) or (max ~= nil and v > max) then
    return nil, string.format("%s = %s is outside [%s, %s]", where(path), tostring(v), tostring(min), tostring(max))
  end
  if kind ~= nil and type(v) ~= kind then return nil, where(path) .. " is a " .. type(v) .. ", not a " .. kind end
  return v
end

--- VRFW.settings.get(path[, min, max]): the value of [config.<path>] of the calling mod (a dotted path,
--- "stamina.step_ms"). A Lua error naming the setting when it is missing, or when `min` / `max` are given and the value
--- is not a number inside them. Call: at load or in a handler.
function M.get(path, min, max)
  local v, why = checked(path, nil, min, max)
  if v == nil then error(why, 2) end
  return v
end

--- VRFW.settings.of_type(path, kind[, min, max]): VRFW.settings.get, and a Lua error when the value is not a Lua value
--- of type `kind` ("number", "string", "boolean", "table"). Call: at load or in a handler.
function M.of_type(path, kind, min, max)
  local v, why = checked(path, kind, min, max)
  if v == nil then error(why, 2) end
  return v
end

--- VRFW.settings.section(section, kinds): the keys of [config.<section>] that `kinds` lists (key -> Lua
--- type name) as one table; nil and the sorted list of what is wrong (one line per missing or mistyped key) when any key
--- cannot be used, so the caller warns once per line and turns its feature off. Call: at load or in a handler.
function M.section(section, kinds)
  local out, problems = {}, {}
  for key, kind in pairs(kinds) do
    local v, why = checked(section .. "." .. key, kind)
    if v == nil then problems[#problems + 1] = why else out[key] = v end
  end
  if #problems > 0 then
    table.sort(problems)
    return nil, problems
  end
  return out
end

return M
