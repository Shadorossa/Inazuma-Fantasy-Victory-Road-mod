-- lua_patch.scope: lazy

-- The parameter keys that the training window shares with the screens that open it.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.training_keys = {
  -- The retail bean menu's key of the first character the window shows (0: the first dock member).
  CHARA = 4161869490,
}
