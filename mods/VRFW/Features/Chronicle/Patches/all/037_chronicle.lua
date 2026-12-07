-- lua_patch.scope: lazy
-- menu_engine: CHRONICLE COMPLETION (VRFW base feature). The completion is evaluated by the framework's script
-- (Features/Chronicle/Scripts/chronicle.lua), the one implementation the scripts call too.
if VRFW.chronicle == nil then
  local M = {
    COMPLETE = VRFW.commands.VRFW_CHRONICLE_COMPLETE,              -- (difficulty) -> done, have, total, first missing
    PIECE_CLEARED = VRFW.commands.VRFW_CHRONICLE_PIECE_CLEARED,    -- (piece, difficulty) -> cleared
    cache = {},                -- d -> {done, have, total, missing} (until Reset)
  }
  --- Internal: Namespace: the Chronicle completion of the menu VM.
  VRFW.chronicle = M

  --- Internal: Forgets the cached completion.
  function M.reset()
    --- Internal: cache of chronicle completion per difficulty.
    M.cache = {}
  end

  --- Internal: Chronicle completion of difficulty d: done, have, total, missing (no answer = not done, asked again).
  function M.complete(d)
    d = tonumber(d) or 2
    local c = M.cache[d]
    if c ~= nil then
      return c[1], c[2], c[3], c[4]
    end
    local done, have, total, missing = VRFW.host.command(M.COMPLETE, d)
    if type(done) ~= "boolean" then
      return false, 0, 0, "the Chronicle script did not answer"
    end
    M.cache[d] = {done, have, total, missing}
    return done, have, total, missing
  end

  --- Internal: Whether piece `piece` (a board piece or a route node) was cleared at difficulty d; false when the board does not list it.
  function M.piece_cleared(piece, d)
    return VRFW.host.command(M.PIECE_CLEARED, piece, tonumber(d) or 2) == true
  end
end
