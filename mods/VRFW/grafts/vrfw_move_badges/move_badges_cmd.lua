-- VRFW move badges: the badge slots of the match command rows follow their rows each time the retail script fills,
-- clears, hides or resumes those rows. VRFW.move_badges is always loaded here: both command menus include
-- soccer_command_action_menu_inc, which includes soccer_common (the graft's library chunk).
VRFW = VRFW or {}
@EARLY_WRAP@

-- The retail functions that change a command row's move or its visibility (soccer_command_action_menu_inc).
local ROW_EVENTS = {"SetupSkillCmdInfo", "SetupSkillCmdOverrideInfo", "ResetSkillCmdInfo", "ResetSkillCmdOverrideInfo",
  "OnPlayCommandSkillI", "OnUpdateCtrlCharaBaseCommandActionInfo"}

for _, name in ipairs(ROW_EVENTS) do
  wrap_when_hosted(name, function(game_row_event)
    return function(...)
      local r = table.pack(game_row_event(...))
      pcall(VRFW.move_badges.follow_rows)
      return table.unpack(r, 1, r.n)
    end
  end, { id = "VRFW.move_badges.cmd." .. name })
end

