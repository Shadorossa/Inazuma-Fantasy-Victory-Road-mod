-- vrfw: order = 460
-- A match to watch (docs/framework/watched-match.md) ends with the session of the mode that lent it.

VRFW.on("game:reset", function()
  VRFW.match.watched.set(false)
  return nil
end)
