-- lua_patch.scope: every (wraps the retail move row fills at load where the menu has them)

-- VRFW.ui_plates' retail fill wraps (066_ui_plates.lua is the library, loaded on first use): the retail fills of a move
-- row, wrapped while the menu's patches load where this menu has them (personal_plate_inc); after each fill the kept
-- move plates of the filled instance get their parts back (VRFW.ui_plates.move_plate.after_retail_fill).
do
  -- function -> its instance argument
  local RETAIL_FILLS = {SetupCharaSkillItem = 3, SetupPersonalPlateCharaSkillItem = 2}
  for name, inst_arg in pairs(RETAIL_FILLS) do
    -- VRFW.host.wrap leaves a menu without that function alone.
    VRFW.host.wrap(name, function(game_fill)
      return function(...)
        local r = table.pack(game_fill(...))
        VRFW.ui_plates.move_plate.after_retail_fill((select(inst_arg, ...)))
        return table.unpack(r, 1, r.n)
      end
    end, {id = "VRFW.ui_plates.retail_fill." .. name})
  end
end
