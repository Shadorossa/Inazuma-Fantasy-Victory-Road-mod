-- lua_patch.scope: every (registers the bank skill table at load)

-- The bank's command popup opens VictoryRoadDeluxe's skill board as the skill table, with the equipment screen's parameters.
if type(VRFW.bank_commands) == "table" then
  VRFW.bank_commands.set_skill_table("VictoryRoadDeluxe", function()
    return {menu = VRFW.crc32("victoryroaddeluxe_skill_board_menu"), params = "equip"}
  end)
end
