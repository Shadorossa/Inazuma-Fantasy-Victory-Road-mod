-- vrfw: order = 630
-- Party / team sets (native side: Features/Docks/Code/party.toml).

local Entries = VRFW.entries

local info, warn = VRFW.logger("party")

-- The game_state key that counts every Party.Load (library VRFW.party, read by the team docks too).
local KEY_LOADS = VRFW.party.LOADS_KEY
local ENTRIES = {
  "Party.Load", "Party.SetOrganizedFlagBit", "Party.RecountTeamInfo", "Party.LogicalToPhysical",
  "Party.TeamInfoAssign", "Team.SetStruct", "Save.IsJobPending",
}

-- --- load event

local loads = 0

local function hook_on(name)
  local ok, on = pcall(VRFW.is_on, name)
  return ok and on == true
end

if hook_on("VRFW.PartyLoad") then
  pcall(VRFW.state.set, KEY_LOADS, 0)
  VRFW.on("hook:VRFW.PartyLoad:post", function()
    loads = loads + 1
    pcall(VRFW.state.set, KEY_LOADS, loads)
    return nil
  end)
else
  warn("hook VRFW.PartyLoad is off (Party.Load not resolved): " .. KEY_LOADS .. " is not answered")
end

-- --- shared names

do
  local ok, e = pcall(function()
    local lines = {}
    for _, name in ipairs(ENTRIES) do lines[#lines + 1] = Entries.describe(name, Entries.declarers(name)) end
    info("entries: " .. table.concat(lines, " | "))
  end)
  if not ok then warn("party entries not reported: " .. tostring(e)) end
end
