-- The training beans have no effect: the answers of Features/training_beans.toml.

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
