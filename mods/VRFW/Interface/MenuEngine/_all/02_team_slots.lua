-- lua_patch.scope: lazy

-- VRFW.team_slots(): the roster slots of a team (starter count, last bench slot, first and last manager slot, coach
-- slot), read from the script VM's one source (VRFW.teams.config, CMND_VRFW_TEAM_SLOTS). Call: in a handler (not
-- while the menu loads); an error when the script VM does not answer (VRFW's scripts are not running).
if VRFW.team_slots == nil then
  local ORDER = { "STARTER_COUNT", "LAST_BENCH_SLOT", "FIRST_MANAGER_SLOT", "LAST_MANAGER_SLOT", "COACH_SLOT" }
  local slots = nil

  function VRFW.team_slots()
    if slots ~= nil then
      return slots
    end
    local answer = { VRFW.host.command(VRFW.commands.VRFW_TEAM_SLOTS) }
    local out = {}
    for i, name in ipairs(ORDER) do
      if type(answer[i]) ~= "number" then
        error("VRFW.team_slots: CMND_VRFW_TEAM_SLOTS gave no " .. name, 2)
      end
      out[name] = answer[i]
    end
    slots = out
    return slots
  end
end
