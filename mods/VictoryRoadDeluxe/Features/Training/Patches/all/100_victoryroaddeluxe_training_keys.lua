-- lua_patch.scope: lazy

-- The parameter keys the training's openers (the team dock's «Training» row, the partner lock's notice in the bank)
-- write for the skill board (victoryroaddeluxe_skill_board_menu), which reads them at OnInit and opens in its training
-- mode (parts/training_mode.lua).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.training_keys = {
  -- The retail board's key of the first character it shows (0: the first member of the dock it walks).
  CHARA = VRFW.menu_keys.BOARD_PLAYER,
  -- The equipment screen's keys the board also reads: its one player (no dock walk) and whether it walks a dock.
  PLAYER = 1038144478,
  MEMBER_LIST = 2029825652,
  -- The dock the board walks: its number and its type (0 a team dock).
  DOCK_NUMBER = VRFW.menu_keys.LINEUP_TEAM_SET,
  DOCK_TYPE = VRFW.menu_keys.LINEUP_TEAM_TYPE,
  -- true: the board opens in its training mode.
  TRAINING = VRFW.crc32("VictoryRoadDeluxe.skill_board_training"),
}
