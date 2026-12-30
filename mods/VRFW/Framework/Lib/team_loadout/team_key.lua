--- Advanced: Library: the stable key of the team a team set holds, for the scripts that keep a choice per team (the kit
--- combination, docs/framework/kit-combination.md): the choice follows the team when it changes its dock and never
--- passes to the team that takes its place. The menus ask the same key from VRFW.team_loadout_setup.team_key. Call: in a
--- handler.

local M = {}

local _, warn = VRFW.logger("team_key")
local SOURCE_TYPE = "VRFW.TeamKey"
-- The key of a team set no mod keeps teams in (also what VRFW.team_loadout_setup.team_key answers without a source).
local TEAM_SET_PREFIX = "team_set"

-- The declared sources, read once: { { mod, name, key } }.
local SOURCES = nil
local function sources()
  if SOURCES ~= nil then return SOURCES end
  SOURCES = {}
  local schema, why = VRFW.declarations.schema(SOURCE_TYPE)
  if not schema then
    warn(tostring(why) .. ": a team is its team set")
    return SOURCES
  end
  for _, d in ipairs(VRFW.declarations.load(schema, warn)) do
    SOURCES[#SOURCES + 1] = { mod = d.mod, name = d.key or d.where, key = d.v.key }
  end
  return SOURCES
end

--- Advanced: The stable key of the team in team set `set`: the one of the mod that keeps teams in it ([[VRFW.TeamKey]]),
--- else the team set's own. nil and why while that mod's teams are not readable.
function M.of(set)
  if type(set) ~= "number" or set < 0 then return nil, "no team set" end
  for _, source in ipairs(sources()) do
    local ok, key, why = pcall(VRFW.call_export, source.mod, source.key, set)
    if not ok then return nil, string.format("%s: %s", tostring(source.name), tostring(key)) end
    if type(key) == "string" and key ~= "" then return key end
    if why ~= nil then return nil, string.format("%s: %s", tostring(source.name), tostring(why)) end
  end
  return TEAM_SET_PREFIX .. string.format("%d", set)
end

return M
