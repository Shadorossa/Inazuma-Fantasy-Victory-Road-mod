-- The picture, name and explanation of a mod's archetype, from the game's own three readers of an archetype number
-- (docs/framework/archetype.md §6). VRFW.archetype is a lazy library: read only when a reader is called.
VRFW.archetype_wraps = VRFW.archetype_wraps or {}

if MENU_DEF ~= nil then
  local W = VRFW.archetype_wraps
  local function wrap(name, field)
    local orig = MENU_DEF[name]
    if type(orig) ~= "function" or orig == W[name] then return end
    W[name] = function(number, ...)
      local x = VRFW.archetype.info(number)
      if x ~= nil and (x[field] or 0) ~= 0 then return x[field] end
      return orig(number, ...)
    end
    MENU_DEF[name] = W[name]
  end
  wrap("GetBuildTypeLargeTextureIdFromTeamBuildType", "large")
  wrap("GetBuildTypeNameTextIdFromTeamBuildType", "name")
  wrap("GetBuildTypeExplanationTextIdFromTeamBuildType", "desc")
end
