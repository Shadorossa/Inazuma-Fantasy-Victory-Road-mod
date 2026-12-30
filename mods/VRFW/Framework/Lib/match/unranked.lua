-- A match whose win gives no rank above the lowest one (docs/framework/unranked-match.md).
--- Library: marks the match being built as unranked, and tells whether the match in play is.

local M = {}

local KEY = "VRFW.unranked_match.on"

--- VRFW.match.unranked.on(): true while the match in play, or the last one until the next is built, is unranked. Call:
--- in a handler (not while the script loads).
function M.on()
  local ok, value = pcall(VRFW.state.get, KEY)
  return ok and value == 1
end

--- VRFW.match.unranked.set(unranked): marks (true) or releases (false) the match being built. The mod sets it for every
--- match when the player's team is built (hook of Match.BuildTeam), so the mark of one match never reaches the next.
--- Returns false when the mark could not be written. Call: in a handler (not while the script loads).
function M.set(unranked)
  return (pcall(VRFW.state.set, KEY, unranked and 1 or 0))
end

return M
