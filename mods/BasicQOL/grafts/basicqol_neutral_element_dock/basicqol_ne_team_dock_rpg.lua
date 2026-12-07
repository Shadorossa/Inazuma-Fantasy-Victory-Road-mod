-- (another mod's patch redefines SetupElementIconTexture, so a plain wrapper would be dropped).
local H = VRFW.host
-- the VRFW.commands.CHARA_STATUS field of a player's element
local ELEMENT_FIELD = 8
if type(H) == "table" and type(H.on) == "function" then
  H.on("team_dock_menu_rpg_battle", "SetupElementIconTexture", {id = "BasicQOL.neutral_element_dock", phase = "after",
    fn = function(r, a1, a2)
      local el = funcLuaCommand(VRFW.commands.CHARA_STATUS, a2, ELEMENT_FIELD)
      if el == 0 or el == 5 then
        funcLuaMenuCommand(VRFW.commands.SET_SPRITE, @crc:mainmenu04_03_2_chara_status@, MAIN_MENU.GetTexturePathCommandCommonIcon(),
                           @crc:icon_cmd_type00@, @crc:icon_type_dmy01@, 0, a1)
      end
    end})
end
