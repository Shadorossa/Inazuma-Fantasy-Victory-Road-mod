-- The small icon of a mod's archetype on the buff rows of the match (docs/framework/archetype.md §6).
VRFW.archetype_wraps = VRFW.archetype_wraps or {}
local W = VRFW.archetype_wraps

if type(GeTeamBuffBuildTypeIconTextureName) == "function" and GeTeamBuffBuildTypeIconTextureName ~= W.small_icon then
  local orig = GeTeamBuffBuildTypeIconTextureName
  W.small_icon = function(number, ...)
    local x = VRFW.archetype.info(number)
    if x ~= nil and (x.icon or 0) ~= 0 then return x.icon end
    return orig(number, ...)
  end
  GeTeamBuffBuildTypeIconTextureName = W.small_icon
end
