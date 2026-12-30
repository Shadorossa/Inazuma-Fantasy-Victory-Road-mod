-- shop_menu_buy: the item shops drawn as «Habilidades» (skill_screen.toml [shop]). First of the shop's own blocks: what the
-- blocks shared with «Habilidades» expect of their screen and the shop's script lacks. Nothing runs while the chunk loads.
do
  local W = VictoryRoadDeluxe.skill_screen

  --- The card fill the shared blocks wrap («Habilidades» has it, the shop does not): `fill` draws the card of what is
  --- focused; `move` = the move it shows, 0 = no move. Called by shop_screen.lua.
  function UpdateSkillDetailWindow(_move, fill)
    return fill()
  end

  --- The moves of the rows under and over the focused one, for the models built ahead (keshin_skill_model.lua).
  function W.neighbours()
    local row = VRFW.host.menu_command(VRFW.commands.FOCUSED_ROW, W.list)
    local count = VRFW.host.menu_command(VRFW.commands.LIST_COUNT, W.list)
    local out = {}
    if type(row) ~= "number" or type(count) ~= "number" then
      return out
    end
    for _, other in ipairs({ row + 1, row - 1 }) do
      if other >= 0 and other < count then
        local item = GetShopListItemInfo(0, other)
        local move = type(item) == "number" and item ~= 0 and VRFW.host.command(VRFW.commands.ITEM_TO_SKILL, item) or 0
        if type(move) == "number" and move ~= 0 then
          out[#out + 1] = VRFW.ids.unsigned(move)
        end
      end
    end
    return out
  end
end
