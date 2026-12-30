-- vrfw: order = 460
-- An unranked match (docs/framework/unranked-match.md) ends with the game session.

VRFW.on("game:reset", function()
  VRFW.match.unranked.set(false)
  return nil
end)
