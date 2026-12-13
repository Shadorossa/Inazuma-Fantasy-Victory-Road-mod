-- vrfw: memory_kb = 32768
-- The player training: its commands (training.lua), the beans with no effect (beans.lua), what luck does in a match (stat_effects.lua) and their libraries (lib/).
-- The training reads the own stats of every card (VRFW.character.stats) at load: more than the default 8 MB.
-- The training beans have no effect: the answers of Features/Training/Code/training_beans.toml.

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.Training = VictoryRoadDeluxe.Training or {}
local Training = VictoryRoadDeluxe.Training

--- CMND_VICTORYROADDELUXE_TRAINING_BEANS_OFF() -> whether the bean arrays are kept at zero.
function Training.BeansOff()
  return VRFW.is_on("VictoryRoadDeluxe.BeansGiveNothing") == true
end

--- The retail «auto-equip beans» read: answered, off.
function Training.AutoBeansGet()
  return true, false
end

--- The retail «auto-equip beans» write: answered, nothing kept.
function Training.AutoBeansSet()
  return true
end
