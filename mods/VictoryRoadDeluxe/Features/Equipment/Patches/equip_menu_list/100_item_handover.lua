-- An item whose every copy is worn, when a player of no team in use wears one: the picker says who and, on yes, gives it to
-- the shown player (owner 2026-12-30). An item taken off may have made up for another: that one goes too, with a notice.
if VRFW.host ~= nil then
  local STEM = "equip_menu_list"
  local ID = "VictoryRoadDeluxe.item_handover_"
  local EQUIP = 4067673008                         -- OnFunction "equip"
  local ALL_WORN = 1                               -- CheckEnableEquip: no copy is free
  local character, focused = 0, 0                  -- the shown player and the inventory handle of the focused row

  local function wrap(name, make)
    VRFW.host.wrap(name, make, { stem = STEM, id = ID .. name })
  end

  wrap("SetStartMenu", function(game_start)
    return function(player, ...)
      character, focused = type(player) == "number" and player or 0, 0
      return game_start(player, ...)
    end
  end)

  wrap("UpdateItemEquipMenu", function(game_focus)
    return function(inventory, ...)
      focused = type(inventory) == "number" and inventory or 0
      return game_focus(inventory, ...)
    end
  end)

  -- Asks for the focused item when an idle player holds it; false when the player said no: nothing more is to be done.
  local function hand_over()
    local item = VRFW.host.command(VRFW.commands.ITEM_OF_INVENTORY, focused, 0)
    -- a transformation item he cannot wear: the game's window says why, nobody loses his
    if VRFW.host.command(VRFW.commands.VRFW_ITEM_XFORM_CAN, character, item) == false then return true end
    local Builds = VictoryRoadDeluxe.card_builds
    local wearer, slot = VRFW.worn_items.idle_wearer(item, character)
    if wearer == nil then return true end
    local line = Builds.text("VictoryRoadDeluxe.CardBuildHeldLine", Builds.item_name(item), Builds.player_name(wearer),
      Builds.player_name(character))
    if not VRFW.question.ask(Builds.text("VictoryRoadDeluxe.CardBuildHeldAsk", line)) then return false end
    VRFW.worn_items.take(wearer, slot)
    return true
  end

  wrap("OnFunction", function(game_function)
    return function(key, ...)
      if key == EQUIP and focused ~= 0 and character ~= 0 and CheckEnableEquip() == ALL_WORN and not hand_over() then return end
      return game_function(key, ...)
    end
  end)

  -- The game calls it once the item is on (or off), before the picker closes.
  wrap("OpenFirstChangeCostumeCautionMessage", function(game_caution)
    return function(...)
      local results = table.pack(game_caution(...))
      if character ~= 0 and VRFW.worn_items.overdrawn(character) ~= nil then
        WaitCloseGeneralWindow()
        VictoryRoadDeluxe.card_builds.floor_notice(character)
      end
      return table.unpack(results, 1, results.n)
    end
  end)
end
