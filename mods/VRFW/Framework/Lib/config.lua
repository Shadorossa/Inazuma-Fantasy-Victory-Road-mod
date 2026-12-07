
-- VRFW.config(path[, default, min, max, mod]): one value of the mod's merged config, checked against the type of `default` and kept in [min, max]. Left out (nil), default is the author's value in options.toml and min / max the range of the setting's editors.toml config field (docs/framework/config-ranges.md). Returns the value or `default`. Call: at load or in a handler.
-- config paths already warned about a value of the wrong type (bounded; one warning per path and VM)
local WRONG_TYPE_WARNED = {}
local WRONG_TYPE_WARNED_COUNT = 0
local WRONG_TYPE_WARN_LIMIT = 256

local function warn_wrong_type(path, v, default)
  local key = tostring(path)
  if WRONG_TYPE_WARNED[key] or WRONG_TYPE_WARNED_COUNT >= WRONG_TYPE_WARN_LIMIT then
    return
  end
  WRONG_TYPE_WARNED[key] = true
  WRONG_TYPE_WARNED_COUNT = WRONG_TYPE_WARNED_COUNT + 1
  if type(VRFW.warn) == "function" then
    pcall(VRFW.warn, "config:", key .. " is a " .. type(v) .. ", expected a " .. type(default)
      .. "; the default " .. tostring(default) .. " is used")
  end
end

-- The declared default and range of `path` ({ default, min, max }), or nil; an unreadable declaration warns once.
-- Asked once per (mod, path) in this VM: the declarations do not change while the game runs (false = none declared).
local FIELD_WARNED = {}
local FIELDS = {}
local function declared(files, path, mod)
  local key = tostring(mod or "") .. "|" .. tostring(path)
  local known = FIELDS[key]
  if known ~= nil then
    return known or nil
  end
  local ok, field = pcall(files.config_field, path, mod)
  if not ok then
    local mod_key = tostring(mod)
    if not FIELD_WARNED[mod_key] and type(VRFW.warn) == "function" then
      FIELD_WARNED[mod_key] = true
      pcall(VRFW.warn, "config:", tostring(field))
    end
    field = nil
  end
  FIELDS[key] = field or false
  return field
end

-- mod: read another mod's config (default: the calling mod)
local function config(path, default, min, max, mod)
  local files = VRFW.files
  local v = nil
  if type(files) == "table" then
    local ok, got = pcall(files.config, path, mod)
    if ok then
      v = got
    end
    if default == nil or min == nil or max == nil then
      local field = declared(files, path, mod)
      if field ~= nil then
        if default == nil then
          default = field.default
        end
        min = min or field.min
        max = max or field.max
      end
    end
  end
  if v ~= nil and default ~= nil and type(v) ~= type(default) then
    warn_wrong_type(path, v, default)
    return default
  end
  if min ~= nil or max ~= nil then
    return VRFW.value.clamp(v, default, min, max)
  end
  if v ~= nil then
    return v
  end
  return default
end

return config
