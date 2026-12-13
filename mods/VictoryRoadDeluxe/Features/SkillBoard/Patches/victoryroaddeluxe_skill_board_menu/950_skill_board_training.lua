-- The skill board's footer button (Features/SkillBoard/Menus/training_button.toml): it turns the board into the training mode of
-- the shown player (graft victoryroaddeluxe_skill_board, parts/training_mode.lua). Without the mode's layers the board
-- stays as it is and the log says why.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

local TEXT_GUIDE = "VictoryRoadDeluxe.SkillBoardTrainingGuide"

--- The footer button's function: "guide" answers the guide line, "press" runs the training mode.
function VictoryRoadDeluxe.skill_board_training_button(phase, ctx)
  if phase == "guide" then
    return ctx.screen.text(VRFW.crc32(TEXT_GUIDE))
  elseif phase == "press" then
    if not ctx.screen.training() then
      VRFW.logger.new("VictoryRoadDeluxe").warn("skill board: training mode not opened: its layers are not in the screen")
    end
  end
  return nil
end
