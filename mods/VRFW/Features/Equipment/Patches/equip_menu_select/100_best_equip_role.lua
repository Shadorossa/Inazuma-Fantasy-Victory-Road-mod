-- «Mejor equipamiento» scores the items by the place the player holds in the team this screen edits, not by the first
-- team set the game finds him in (Item.CharaEquipRole): before the game's best equipment command, the screen sends the
-- scPosType bits of his starter place in that team, else (no team, bench) of his own best position; the hook
-- VRFW.EquipRole answers the game's role from them. docs/framework/equipment-bonus.md «Best equipment».
if VRFW.host ~= nil then
  local STEM = "equip_menu_select"
  local K = {
    PARAM_TEAM_SET = VRFW.menu_keys.LINEUP_TEAM_SET,  -- read and cleared by the game's OnInit
    ROLE = VRFW.commands.VRFW_EQUIP_ROLE,             -- (charaHdl, scPosType bits)
    BEST_EQUIP = 0,                                   -- OnEquipOptimalItemConfirm step that runs the game's command
  }

  -- The scPosType bits of the player's own best position (retail soccer_common helpers).
  local function own_bits(hdl)
    return ConvertPosTypeToScPosType(GetSoccerCharaBestPositionTypeByStHdl(hdl))
  end
  local S = { set = nil }

  VRFW.host.on(STEM, "OnInit", {id = "VRFW.equipment.best_role", phase = "before", fn = function()
    S.set = VRFW.param.has(K.PARAM_TEAM_SET) and VRFW.param.get(K.PARAM_TEAM_SET) or nil
  end})

  VRFW.host.on(STEM, "OnEquipOptimalItemConfirm", {id = "VRFW.equipment.best_role", phase = "before", fn = function(step)
    if step ~= K.BEST_EQUIP then
      return
    end
    local hdl = VRFW.equip_select.player()
    local bits = S.set ~= nil and VRFW.team_starter_bits(S.set, hdl) or nil
    VRFW.host.command(K.ROLE, hdl, bits or own_bits(hdl))
  end})
end
