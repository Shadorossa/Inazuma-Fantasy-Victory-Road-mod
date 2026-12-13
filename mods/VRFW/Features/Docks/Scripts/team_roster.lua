-- vrfw: order = 1000
-- Team roster writes (Features/Docks/Code/team_roster.toml; docs/framework/passive-config.md section 2c): the game's placement
-- commands of the team editor signal VRFW.team_roster (VRFW's own squad writes signal it too, team_docks.lua); a
-- listener (`script:signal:VRFW.team_roster`) reads the rosters again when it next needs them.

--- Internal: The handlers of the roster write filters (Features/Docks/Code/team_roster.toml).
VRFW.team_roster_service = VRFW.team_roster_service or {}
local TR = VRFW.team_roster_service

local _, warn = VRFW.logger("team_roster")

--- Internal: A placement command of the team editor ran (phase after): signals the write; the filter never answers
--- the command.
function TR.written()
  local ok, e = pcall(VRFW.signal, "VRFW.team_roster")
  if not ok then warn("signal VRFW.team_roster not sent: " .. tostring(e)) end
  return false
end
