-- The Battle Bay grafts' shared logger.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

-- The logger of `owner` (made once, named `name`).
function VictoryRoadDeluxe.battle_bay_logger(owner, name)
  owner.logger = owner.logger or VRFW.logger.new(name)
  return owner.logger
end
