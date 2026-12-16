-- vrfw: order = 21
-- What the menus are told about a match's archetypes (docs/framework/archetype.md §6): the feed VRFW.archetypes, one
-- rising number, sent when a side's archetypes or ranks change (the match HUD then asks CMND_VRFW_ARCHETYPE_MATCH_LIST),
-- and the native table Archetype.Circle (side -> marks lit), by which the game draws its circle gauge for a side whose
-- main archetype is a mod's (match_circle.toml: to the game such a side plays «Libertad», which has no gauge).

local FEED, CIRCLE = "VRFW.archetypes", "Archetype.Circle"
local FIRST, MARKS = 7, 5        -- the first number of the mods' archetypes; the marks of the gauge

local serial = 0

VRFW.on("script:signal:VRFW.archetype.rank", function()
  for side = 0, 1 do
    local main = VRFW.state.get("VRFW.archetype.team" .. side)
    local rank = VRFW.state.get("VRFW.archetype.rank" .. side)
    VRFW.native.table_set(CIRCLE, side, main ~= nil and main >= FIRST and math.min(rank or 0, MARKS) or nil)
  end
  serial = serial + 1
  VRFW.menu_feed.set(FEED, { serial })
end)

VRFW.on("match:end", function() VRFW.native.table_clear(CIRCLE) end)
