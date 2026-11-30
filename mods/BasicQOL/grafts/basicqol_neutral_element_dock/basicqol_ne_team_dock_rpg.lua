-- (another mod's patch redefines SetupElementIconTexture, so a plain wrapper would be dropped).
local H = VRFW.host
-- unnamed commands: (handle, 8) -> a player's element; a sprite into a texture slot
local CHARA_INFO, ELEMENT_FIELD, SET_SPRITE = 1131797651, 8, 558735651
if type(H) == "table" and type(H.on) == "function" then
  H.on("team_dock_menu_rpg_battle", "SetupElementIconTexture", {id = "BasicQOL.neutral_element_dock", phase = "after",
    fn = function(r, a1, a2)
      local el = funcLuaCommand(CHARA_INFO, a2, ELEMENT_FIELD)
      if el == 0 or el == 5 then
        funcLuaMenuCommand(SET_SPRITE, @crc:mainmenu04_03_2_chara_status@, MAIN_MENU.GetTexturePathCommandCommonIcon(),
                           @crc:icon_cmd_type00@, @crc:icon_type_dmy01@, 0, a1)
      end
    end})
end
