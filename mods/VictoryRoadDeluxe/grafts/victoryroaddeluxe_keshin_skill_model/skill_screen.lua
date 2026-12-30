-- The screen this script draws as «Habilidades» (skill_screen.toml): its list, row and tab layers, the parts of its left
-- block and what it does otherwise than the others. First block of every script of the graft: the blocks after it are
-- shared by every screen and read VictoryRoadDeluxe.skill_screen. No engine call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
do
  local W = @SCREEN@
  --- The screen's record (skill_screen.toml), with W.on.
  VictoryRoadDeluxe.skill_screen = W
  local on = nil

  --- True while the screen has this look: its option (`option`), read once per opening, is on.
  function W.on()
    if on == nil then
      local value = true
      if W.option ~= nil then
        value = VRFW.host.command(@crc:CMND_VRFW_OPTION_GET@, W.option)
      end
      on = value == true or (type(value) == "number" and value ~= 0)
    end
    return on
  end

  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      on = nil
      return game_init(...)
    end
  end)
end
