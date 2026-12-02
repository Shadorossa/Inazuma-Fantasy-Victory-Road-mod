-- Advanced: Team ids at run time: the team_config id of a mod's new team named `<mod>.<name>` (the [[add]] of a VRFW.Team file).
-- The ids come from the team build (VRFW.teams.records), so no script reads a team file: a VRFW.Team file's own keys
-- (an id from its folder, a pinned number, readable cards) are the build's to read.

local M = {}

local trim = VRFW.strings.trim

--- Advanced: The declaration type of the team files (each team is an [[add]] named by its `id`).
M.TEAM_TYPE = "VRFW.Team"
--- Advanced: The key suffix of the framework's free-match copy of a team (the team engine's fm_flat_team).
M.FLAT_TEAM_SUFFIX = "_flat"

--- Advanced: the team id of `<mod>.<name>`; nil, why when no active mod's team build made that team
function M.of(full)
  if type(full) ~= "string" or not full:find(".", 1, true) then
    return nil, "not a <mod>.<name> reference: " .. tostring(full)
  end
  full = trim(full)
  local ok, records = pcall(VRFW.teams.records, full)
  if not ok then return nil, M.TEAM_TYPE .. ": the built teams are not readable (" .. tostring(records) .. ")" end
  local record = type(records) == "table" and records[1] or nil
  if type(record) ~= "table" or type(record.id) ~= "number" then
    return nil, M.TEAM_TYPE .. ": no active mod's team build made " .. full
  end
  return VRFW.ids.unsigned(record.id)
end

return M
