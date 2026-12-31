-- lua_patch.scope: lazy
-- The items players wear (docs/framework/worn-items.md): an item another team's player holds, and the item that leaves
-- its wearer with a stat below 0.
if VRFW.worn_items == nil then
  local W = {
    STATS = 7,                                       -- the stats an item changes
    SLOTS = 4,                                       -- the equip slots whose items change stats
    MENU = "equip_menu_list",                        -- the menu whose stat rule ([[VRFW.Menu.EquipListDisabledRows]] stats) holds
  }
  local CMD = {
    WEARERS = VRFW.commands.VRFW_ITEM_WEARERS,       -- (item) -> handle, equip slot 1-4, ...
    STATS = VRFW.commands.VRFW_EQUIP_LIST_STATS,     -- (menu, character) -> reason, 7 stat text keys, 7 stats without equipment
    WORN = VRFW.commands.VRFW_EQUIPPED_ITEMS,        -- (character) -> the 4 worn items (0 = empty)
    BONUS = VRFW.commands.VRFW_EQUIPMENT_STAT_BONUS, -- (character[, item, slot 1-4]) -> 7 affinity and set points
    PARAM = VRFW.commands.GET_EQUIP_PARAM,           -- (item, stat 0-6) -> has, the item's points
    REMOVE = VRFW.commands.REMOVE_EQUIP,             -- (character, equip slot 0-3)
  }
  --- Advanced: Namespace: the items players wear.
  VRFW.worn_items = W

  local log = VRFW.logger.new("VRFW.WornItems")
  local points = {}                                  -- [item] = its own points in the 7 stats

  --- Advanced: A stat point count the game answers as an unsigned 32-bit number, signed (0 when there is none).
  function W.signed(v)
    v = tonumber(v) or 0
    return v > 0x7FFFFFFF and v - 0x100000000 or v
  end

  --- Advanced: The own points of item `item` in stat `i` (1-7).
  function W.points(item, i)
    if item == 0 then return 0 end
    local list = points[item]
    if list == nil then
      list = {}
      for stat = 1, W.STATS do
        local has, v = VRFW.host.command(CMD.PARAM, item, stat - 1)
        list[stat] = has ~= false and W.signed(v) or 0
      end
      points[item] = list
    end
    return list[i]
  end

  --- Advanced: { reason, names, stats, worn } of player `character`: the text and stat name keys of the stat rule of menu
  --- `menu` (W.MENU when nil), his stats without equipment and the 4 items he wears; nil when no mod declares a rule.
  function W.held(character, menu)
    if character == 0 then return nil end
    local answer = { VRFW.host.command(CMD.STATS, menu or W.MENU, character) }
    if type(answer[1]) ~= "string" then return nil end
    local names, stats = {}, {}
    for i = 1, W.STATS do
      names[i], stats[i] = answer[1 + i], answer[1 + W.STATS + i]
    end
    return { reason = answer[1], names = names, stats = stats, worn = { VRFW.host.command(CMD.WORN, character) } }
  end

  --- Advanced: The item player `character` cannot wear any longer: his first stat below 0 with what he wears, and of the
  --- items that lower it the one that takes most. Answers its equip slot (0-3), the item and the stat's name; nil when
  --- no stat is below 0, or no item lowers the one that is.
  function W.overdrawn(character)
    local lowers = false
    for _, item in ipairs({ VRFW.host.command(CMD.WORN, character) }) do
      for i = 1, W.STATS do lowers = lowers or W.points(item, i) < 0 end
    end
    local held = lowers and W.held(character) or nil
    if held == nil then return nil end
    local bonus = { VRFW.host.command(CMD.BONUS, character) }
    for i = 1, W.STATS do
      local sum, most, at = held.stats[i] + W.signed(bonus[i]), 0, nil
      for slot = 1, W.SLOTS do
        local own = W.points(held.worn[slot] or 0, i)
        sum = sum + own
        if own < most then most, at = own, slot end
      end
      if sum < 0 and at ~= nil then return at - 1, held.worn[at], VRFW.host.text(held.names[i]) end
    end
    return nil
  end

  --- Advanced: Takes off every item that leaves a stat of player `character` below 0 (W.overdrawn), back to the inventory;
  --- `heard(item, slot 0-3, stat name)` for each one. Answers how many went.
  function W.take_overdrawn(character, heard)
    local count = 0
    for _ = 1, W.SLOTS do
      local slot, item, stat = W.overdrawn(character)
      if slot == nil then break end
      VRFW.host.command(CMD.REMOVE, character, slot)
      if select(slot + 1, VRFW.host.command(CMD.WORN, character)) == item then
        log("not taken off", VRFW.ids.hex_text(character), VRFW.ids.hex_text(item))
        break
      end
      count = count + 1
      log("taken off", VRFW.ids.hex_text(character), VRFW.ids.hex_text(item), "stat below 0:", stat)
      heard(item, slot, stat)
    end
    return count
  end

  --- Advanced: A player who wears `item` and plays in no team in use (TL.in_use), other than `character`: his handle and
  --- equip slot (0-3); nil when there is none. `taken` = { ["<handle>:<slot>"] = true } the ones already chosen.
  function W.idle_wearer(item, character, taken)
    local TL = VRFW.team_loadout
    local list = { VRFW.host.command(CMD.WEARERS, item) }
    for i = 1, #list - 1, 2 do
      local handle, slot = list[i], list[i + 1] - 1
      local free = handle ~= character and not (taken ~= nil and taken[handle .. ":" .. slot])
      if free and (TL == nil or not TL.in_use(handle)) then return handle, slot end
    end
    return nil
  end

  --- Advanced: Takes the item of equip slot `slot` (0-3) off player `handle`: a copy of it is free. The set he wore it in
  --- keeps naming it, so it is asked for again when he plays.
  function W.take(handle, slot)
    log("item taken from", VRFW.ids.hex_text(handle), "slot", slot)
    VRFW.host.command(CMD.REMOVE, handle, slot)
  end
end
