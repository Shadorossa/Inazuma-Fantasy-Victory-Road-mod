-- the «critical» and «fumble» tags of the readout on screen (BasicQOL.power_counter); nil = none
local BasicQOLShotReadout_tags = nil

-- per plate (1 = self, 2 = enemy): the roll of its player's move (BasicQOL.power_counter.Roll)
local function BasicQOLShotReadout_Rolls(shooter, keeper, self_shoots)
  local counter = BasicQOL.power_counter
  local shot, keeper_move = VRFW.host.command(@crc:CMND_BASICQOL_SHOT_MOVES@, shooter, keeper)
  local shooter_roll = counter.Roll(shooter, shot)
  local keeper_roll = counter.Roll(keeper, keeper_move)
  if self_shoots then
    return { [1] = shooter_roll, [2] = keeper_roll }
  end
  return { [1] = keeper_roll, [2] = shooter_roll }
end

VRFW.host.wrap_once("OpenAtKpPowerInfoTelop", "BasicQOL.shot_readout", function(previous, ...)
  local _, shooter, keeper, self_shoots = ...
  local rolls = BasicQOLShotReadout_Rolls(shooter, keeper, self_shoots == true)
  if BasicQOLShotReadout_tags ~= nil then
    BasicQOL.power_counter.HideTags(BasicQOLShotReadout_tags)
    BasicQOLShotReadout_tags = nil
  end
  if rolls[1] or rolls[2] then
    local layout = VRFW.host.command(@crc:CMND_BASICQOL_DUEL_PLATE_LAYOUT@)
    BasicQOLShotReadout_tags = BasicQOL.power_counter.NewTags(rolls, layout, VRFW.logger.new("BETTERUI_POWER_COUNTER"))
    BasicQOL.power_counter.ShowTags(BasicQOLShotReadout_tags)
  end
  if type(previous) == "function" then
    return previous(...)
  end
end)

-- the tag layer ended opening: the waiting tags are placed (no frame asks the layer meanwhile)
VRFW.host.wrap_once("OnOpenEndLayer", "BasicQOL.shot_readout", function(previous, layer, ...)
  BasicQOL.power_counter.TagLayerOpened(BasicQOLShotReadout_tags, layer)
  if type(previous) == "function" then
    return previous(layer, ...)
  end
end, {create = true})

VRFW.host.wrap_once("OnOpenLayer", "BasicQOL.shot_readout", function(previous, layer, index, ...)
  if layer == @crc:basicqol_power_counter_crit@ then
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, index or 0, false)
  end
  if type(previous) == "function" then
    return previous(layer, index, ...)
  end
end)

-- a plate closes (the readout's time is over): its tags go with it
VRFW.host.wrap_once("OnCloseLayer", "BasicQOL.shot_readout", function(previous, layer, index, ...)
  if BasicQOLShotReadout_tags ~= nil and (layer == @crc:soccer10_25_at_kp_power_info_telop_self@
      or layer == @crc:soccer10_25_at_kp_power_info_telop_enemy@) then
    BasicQOL.power_counter.HideTags(BasicQOLShotReadout_tags)
    BasicQOLShotReadout_tags = nil
  end
  if type(previous) == "function" then
    return previous(layer, index, ...)
  end
end)
