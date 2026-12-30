-- A match between two teams that are not the player's, played by the CPU on both sides (docs/framework/watched-match.md).
--- Library: marks the next match as one the player only watches, and tells whether the running match is one.

local M = {}

local KEY = "VRFW.watched_match.on"

--- VRFW.match.watched.on(): true while a mode lent the game a match to watch: from its request until the mode takes it
--- back. A script that counts the player's matches, goals or results leaves it out. Call: in a handler (not while the
--- script loads).
function M.on()
  local ok, value = pcall(VRFW.state.get, KEY)
  return ok and value == 1
end

--- VRFW.match.watched.set(watched): marks (true) or releases (false) the match a mode lends to the game. The mode marks
--- it before it starts the match and releases it once it is back in its menu, match played or not. Returns false when
--- the mark could not be written. Call: in a handler (not while the script loads).
function M.set(watched)
  return (pcall(VRFW.state.set, KEY, watched and 1 or 0))
end

return M
