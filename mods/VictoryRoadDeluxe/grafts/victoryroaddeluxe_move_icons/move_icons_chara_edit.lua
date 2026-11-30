-- Victory Road Deluxe move tags: the chara edit status screens (crc = "none": plain numbers, the name is in the comment).
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
@EARLY_WRAP@

-- The move set is drawn after the retail skill info (the VRFW move badges, where the set is registered).
wrap_when_hosted("UpdateSkillInfo", function(game_update_skill_info)
  return function(a1, a2, ...)
    local r = table.pack(game_update_skill_info(a1, a2, ...))
    if VRFW ~= nil and VRFW.move_badges ~= nil and VRFW.move_badges.row ~= nil and type(a1) == "number" and a1 ~= 0 then
      pcall(VRFW.move_badges.row, 1580043721, a2 or 0, a1, 0)  -- soccer11_09_formation_chara_skill
    end
    return table.unpack(r, 1, r.n)
  end
end, { id = "VictoryRoadDeluxe.move_icons_chara_edit.skill_info" })
