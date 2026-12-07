--- Advanced: Library: the names the framework's party service (Features/Docks/Scripts/party.lua) answers, for every script.
--- Each script runs in its own Lua state, so a name one script writes into VRFW is never seen by the others; the shared
--- names live here, in the one place every script reads them from.

local M = {}

--- Advanced: The game_state key that counts every Party.Load (the team docks read it to drop their store after a load).
M.LOADS_KEY = "VRFW.party.loads"

return M
