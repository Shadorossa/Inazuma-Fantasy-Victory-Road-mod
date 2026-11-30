-- ===== EVT VictoryRoadDeluxe direct candidate pick BEGIN =====
-- While the row direct_candidate_pick is on, the chapter 4 tryout scenes named in direct_candidate_pick.toml are marked
-- as seen instead of played, and the trials' own trigger commands run in their place.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.DirectCandidatePick = VictoryRoadDeluxe.DirectCandidatePick or {}
VictoryRoadDeluxe.DirectCandidatePick.POLICY = @PICK_POLICY@
VictoryRoadDeluxe.DirectCandidatePick.OPTION_GET = @crc:CMND_VRFW_OPTION_GET@
VictoryRoadDeluxe.DirectCandidatePick.SET_GLOBAL_BIT_FLAG = @crc:CMND_SET_GLOBAL_BIT_FLAG@

-- The names of a policy list as a set.
function VictoryRoadDeluxe.DirectCandidatePick.set_of(list)
  local set = {}
  for _, name in ipairs(list) do
    set[name] = true
  end
  return set
end

VictoryRoadDeluxe.DirectCandidatePick.EVENTS = VictoryRoadDeluxe.DirectCandidatePick.set_of(VictoryRoadDeluxe.DirectCandidatePick.POLICY.events)
VictoryRoadDeluxe.DirectCandidatePick.TEXTS = VictoryRoadDeluxe.DirectCandidatePick.set_of(VictoryRoadDeluxe.DirectCandidatePick.POLICY.texts)

-- One line per skip in loader.log (the wrappers run only once the VRFW host and its logger are loaded in this VM).
function VictoryRoadDeluxe.DirectCandidatePick.log(...)
  if VictoryRoadDeluxe.DirectCandidatePick.logger == nil and type(VRFW.logger) == "table" then
    VictoryRoadDeluxe.DirectCandidatePick.logger = VRFW.logger.new("direct_candidate_pick:")
  end
  if VictoryRoadDeluxe.DirectCandidatePick.logger ~= nil then
    VictoryRoadDeluxe.DirectCandidatePick.logger(...)
  end
end

-- True while the row is on; a row that cannot be read leaves the game's tryout as it is.
function VictoryRoadDeluxe.DirectCandidatePick.is_on()
  local value = VRFW.host.command(VictoryRoadDeluxe.DirectCandidatePick.OPTION_GET, VictoryRoadDeluxe.DirectCandidatePick.POLICY.option)
  return type(value) == "number" and value ~= 0
end

-- Marks an event as seen with the flag the game's WaitEvent sets when the event ends.
function VictoryRoadDeluxe.DirectCandidatePick.mark_seen(event)
  funcLuaCommand(VictoryRoadDeluxe.DirectCandidatePick.SET_GLOBAL_BIT_FLAG, CALC_CRC(event), true)
end

-- Runs the chapter trigger commands of a policy list (globals of the phase trigger script of this VM).
function VictoryRoadDeluxe.DirectCandidatePick.run_triggers(names)
  for _, name in ipairs(names) do
    local command = _ENV[name]
    if type(command) == "function" then
      command()
    else
      VictoryRoadDeluxe.DirectCandidatePick.log("trigger command not found:", name)
    end
  end
end

-- The tryout's end state: every trial passed (its own commands) and every presentation seen.
function VictoryRoadDeluxe.DirectCandidatePick.skip_tryout()
  VictoryRoadDeluxe.DirectCandidatePick.run_triggers(VictoryRoadDeluxe.DirectCandidatePick.POLICY.trial_triggers)
  for _, event in ipairs(VictoryRoadDeluxe.DirectCandidatePick.POLICY.presentations) do
    VictoryRoadDeluxe.DirectCandidatePick.mark_seen(event)
  end
  VictoryRoadDeluxe.DirectCandidatePick.log("tryout skipped: trials passed, presentations seen")
end

-- prog_common is an INCLUDE: its patches run before the VM's VRFW host exists, so the wraps are queued until it loads.
@EARLY_WRAP@

wrap_when_hosted("RunEvent", function(run_event)
  return function(event, ...)
    if not VictoryRoadDeluxe.DirectCandidatePick.EVENTS[event] or not VictoryRoadDeluxe.DirectCandidatePick.is_on() then
      return run_event(event, ...)
    end
    if event == VictoryRoadDeluxe.DirectCandidatePick.POLICY.tryout_event then
      VictoryRoadDeluxe.DirectCandidatePick.skip_tryout()
    end
    VictoryRoadDeluxe.DirectCandidatePick.mark_seen(event)
    VictoryRoadDeluxe.DirectCandidatePick.log("event skipped:", event)
  end
end, { id = "VictoryRoadDeluxe.direct_candidate_pick.event" })

wrap_when_hosted("RunEvent_TextOverWrite", function(run_text)
  return function(glue_event, text, ...)
    if not VictoryRoadDeluxe.DirectCandidatePick.TEXTS[text] or not VictoryRoadDeluxe.DirectCandidatePick.is_on() then
      return run_text(glue_event, text, ...)
    end
    VictoryRoadDeluxe.DirectCandidatePick.mark_seen(glue_event)
    VictoryRoadDeluxe.DirectCandidatePick.log("text skipped:", text)
  end
end, { id = "VictoryRoadDeluxe.direct_candidate_pick.text" })
-- ===== EVT VictoryRoadDeluxe direct candidate pick END =====
