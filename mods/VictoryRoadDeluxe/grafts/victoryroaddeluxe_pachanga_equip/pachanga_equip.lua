-- team kind (0 = 11v11, 1 = 5v5)
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
do
  local PQ = {
    KEYS = {{3357163798, 4081600465}, {2371475758, 2898803562}},   -- (dock, kind) param pairs
    CMDS = {[@crc:CMND_SET_TEAM_SET_INFO@] = true, [@crc:CMND_GET_TEAM_SET_INFO@] = true, [@crc:CMND_VRFW_TEAM_UNIFORM@] = true,
      [@crc:CMND_VRFW_TEAM_UNIFORM@] = true},  -- SET / GET_TEAM_SET_INFO, EVT_TEAM_UNIFORM, VRFW_TEAM_UNIFORM
    dock = nil, on = false, logs = 0,
  }
  VictoryRoadDeluxe.friendly_equip = PQ

  function PQ.log(...)
    if PQ.logs < 12 then
      PQ.logs = PQ.logs + 1
      PQ.logger = PQ.logger or VRFW.logger.new("VictoryRoadDeluxe friendly_equip")
      PQ.logger(...)
    end
  end

  -- The team-data commands of the 5v5 dock ask for its 5-player team (argument 3 = 1).
  local team_commands = {}
  for id in pairs(PQ.CMDS) do
    team_commands[#team_commands + 1] = id
  end
  VRFW.host.hook_command(team_commands, function(nxt, h, ...)
    local a1, a2 = ...
    if PQ.on and a1 == PQ.dock and a2 == 0 then
      if PQ.logs < 12 then
        PQ.log("team 0 -> 1", h, ...)
      end
      return VRFW.host.call_with_arg(nxt, 3, 1, h, ...)
    end
    return nxt(h, ...)
  end, "VictoryRoadDeluxe.pachanga_equip_team_commands")

  local init = rawget(_ENV, "OnInit")
  if type(init) == "function" and not (VictoryRoadDeluxe.friendly_equip_wrapped or {})[init] then
    VRFW.host.chain("OnInit", function(previous)
      local w = function(...)
        PQ.on, PQ.dock = false, nil
        local ok = pcall(function()
          if funcLuaCommand(@crc:CMND_GET_PLAY_GAME_MODE@) == 2 then
            return
          end
          for _, k in ipairs(PQ.KEYS) do
            if VRFW.param.has(k[2]) and VRFW.param.get(k[2]) == 1 and VRFW.param.has(k[1]) then
              PQ.dock = VRFW.param.get(k[1])
              PQ.on = type(PQ.dock) == "number"
              return
            end
          end
        end)
        if ok and PQ.on then
          PQ.log("5v5 team of dock", PQ.dock)
        end
        return previous(...)
      end
      VictoryRoadDeluxe.friendly_equip_wrapped = VictoryRoadDeluxe.friendly_equip_wrapped or {}
      VictoryRoadDeluxe.friendly_equip_wrapped[w] = true
      return w
    end)
  end
end
