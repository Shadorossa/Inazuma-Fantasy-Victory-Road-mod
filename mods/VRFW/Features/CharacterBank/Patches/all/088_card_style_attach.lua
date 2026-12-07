-- lua_patch.scope: every (hooks the first menu command of every menu VM; the card style library loads only where cards are drawn)

-- VRFW.card_style's attachment (088_card_style.lua is its library, loaded on first use): at load no command can be
-- called, so the first menu command of the VM decides. A script that draws player cards or plates attaches the card
-- style (VRFW.card_style.attach); any other never loads the library.
do
  local OWNER = "VRFW.card_style_late"

  -- True in a VM whose script draws player cards or plates.
  local function DrawsCards()
    return type(rawget(_ENV, "UpdateCharaStatusPlateInfoByCharaStHdl")) == "function"
      or type(rawget(_ENV, "UpdateListItem_DropChara")) == "function"
      or (type(rawget(_ENV, "MENU_DEF")) == "table" and type(MENU_DEF.SetupCharaRarityIcon) == "function")
  end

  local function FirstMenuCommand(nxt, ...)
    VRFW.host.unhook_command(OWNER, {menu = true})
    if DrawsCards() then
      VRFW.card_style.attach()
    end
    return nxt(...)
  end

  VRFW.host.hook_command("*", FirstMenuCommand, OWNER, {menu = true, priority = VRFW.host.INNERMOST})
end
