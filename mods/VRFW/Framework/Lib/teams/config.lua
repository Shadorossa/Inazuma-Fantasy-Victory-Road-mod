--- Advanced: Library: team_config roster slots; tells staff from players.

local M = {}

--- Advanced: The roster slots of a team (team_config and the squads' teams, retail), the one source of these numbers:
--- 0..10 the starters, 11..15 the bench, 16-18 managers, 19 coach; 20+ are players. A menu reads them with
--- VRFW.team_slots() (CMND_VRFW_TEAM_SLOTS).
M.STARTER_COUNT, M.LAST_BENCH_SLOT = 11, 15
M.FIRST_MANAGER_SLOT, M.LAST_MANAGER_SLOT, M.COACH_SLOT = 16, 18, 19

--- Advanced: The starters of a five-a-side team (team kind 1 of a team set).
M.FIVE_STARTER_COUNT = 5

--- Advanced: The starters of team kind `kind` of a team set (0 = 11 a side, 1 = 5 a side).
function M.starters_of(kind)
  return kind == 1 and M.FIVE_STARTER_COUNT or M.STARTER_COUNT
end

--- Internal: The slot names in the order CMND_VRFW_TEAM_SLOTS answers them (the menu reader names them in this order).
M.SLOT_ORDER = { "STARTER_COUNT", "LAST_BENCH_SLOT", "FIRST_MANAGER_SLOT", "LAST_MANAGER_SLOT", "COACH_SLOT" }

--- Internal: The answer of CMND_VRFW_TEAM_SLOTS: the slots in SLOT_ORDER. Call: in a handler.
function M.slot_numbers()
  local out = {}
  for i, name in ipairs(M.SLOT_ORDER) do
    out[i] = M[name]
  end
  return table.unpack(out)
end

--- Advanced: true when roster slot `slot` holds staff (a manager or the coach)
function M.is_staff(slot)
  return slot == M.COACH_SLOT or (slot >= M.FIRST_MANAGER_SLOT and slot <= M.LAST_MANAGER_SLOT)
end

--- Advanced: the team_config record and container of team `team` (its id): rec, cont; nil, why
function M.find(team)
  if not VRFW.is_on("Team.FindConfig") then return nil, "FindTeamConfig not resolved" end
  local recb = VRFW.memory.buffer("vrfw_team_config_record", 8)
  local okb = recb ~= nil
  local contb = VRFW.memory.buffer("vrfw_team_config_container", 8)
  local okc = contb ~= nil
  local hashb = VRFW.memory.buffer("vrfw_team_config_hash", 4)
  local okh = hashb ~= nil
  if not (okb and okc and okh) then return nil, "no native buffer" end
  local id = VRFW.ids.unsigned(team)
  VRFW.memory.write("u64", recb, 0)
  VRFW.memory.write("u64", contb, 0)
  VRFW.memory.write("u32", hashb, id)
  local ok, e = pcall(VRFW.call, "Team.FindConfig", recb, contb, hashb)
  if not ok then return nil, "FindTeamConfig faulted (" .. tostring(e) .. ")" end
  local rec, cont = VRFW.memory.read_pointer(recb), VRFW.memory.read_pointer(contb)
  if not rec or not cont then return nil, string.format("team 0x%08X not in team_config", id) end
  return rec, cont
end

return M
