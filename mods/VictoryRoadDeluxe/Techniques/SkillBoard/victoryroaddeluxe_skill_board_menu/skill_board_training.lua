-- The skill board's footer button (Techniques/SkillBoard/Menus/training_button.toml): it turns the board into the training mode of
-- the shown player (graft victoryroaddeluxe_skill_board, parts/training_mode.lua). Without the mode's layers it opens
-- the training window instead, which walks the board's dock from that player; the board is redrawn when it closes.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

local TRAINING_MENU = "victoryroaddeluxe_training_menu"
local TEXT_GUIDE = "VictoryRoadDeluxe.SkillBoardTrainingGuide"
local DOCK_KEYS = {OK = "VictoryRoadDeluxe.training_dock_ok", NUMBER = "VictoryRoadDeluxe.training_dock_no",
  TYPE = "VictoryRoadDeluxe.training_dock_type"}

-- Opens the training window for the shown player and his dock, and waits for it to close.
local function open_window(ctx)
  VRFW.param.replace(VictoryRoadDeluxe.training_keys.CHARA, ctx.chara)
  VRFW.param.replace(VRFW.crc32(DOCK_KEYS.OK), 1)
  VRFW.param.replace(VRFW.crc32(DOCK_KEYS.NUMBER), ctx.dock_number)
  VRFW.param.replace(VRFW.crc32(DOCK_KEYS.TYPE), ctx.dock_type)
  ctx.screen.run_child_menu(VRFW.crc32(TRAINING_MENU))
end

--- The footer button's function: "guide" answers the guide line, "press" runs the training mode (or the window).
function VictoryRoadDeluxe.skill_board_training_button(phase, ctx)
  if phase == "guide" then
    return ctx.screen.text(VRFW.crc32(TEXT_GUIDE))
  elseif phase == "press" then
    if type(ctx.screen.training) ~= "function" or not ctx.screen.training() then
      open_window(ctx)
    end
  end
  return nil
end
