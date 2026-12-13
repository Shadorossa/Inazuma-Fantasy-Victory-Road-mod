-- vrfw: switch = "free_substitutions"
-- acts while the row «Free substitutions» acts in the match (options.toml; never in story)
-- Free substitutions (row free_substitutions, docs/mods/victoryroaddeluxe-free-substitutions.md): the CPU's own bench
-- pick passes over a player it took off while he rests (VRFW.ai.resting: SubstituteReturn of cpu_return.toml). The
-- hook runs once per bench slot of a CPU substitution choice (a dead ball or half time), never per frame.

local ACTOR = "MatchActor"

-- At the pick's taken-off test: rdi = the candidate's actor, r8 = his team.
VRFW.on("hook:VictoryRoadDeluxe.BenchPickRest", function(ev)
  local actor = VRFW.memory.read_struct(ACTOR, ev.regs.rdi)
  if actor and VRFW.ai.resting(bit32.band(ev.regs.r8, 0xFF),actor.Hdl) then
    return { skip = true }
  end
end)
