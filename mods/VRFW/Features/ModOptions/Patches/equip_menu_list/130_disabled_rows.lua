-- Disabled rows (docs/framework/equip-list-disabled-rows.md): the equipment picker lists the items a mod declares
-- although the player fails their equip test, and the items that lower a stat by more than the player has left, draws
-- them grey and refuses to equip them.
if VRFW.host ~= nil then
  local STEM = "equip_menu_list"
  local CMD = {
    OPEN = VRFW.commands.VRFW_EQUIP_LIST_OPEN,     -- CMND_VRFW_EQUIP_LIST_OPEN(menu name) -> kept item kinds
    CLOSE = VRFW.commands.VRFW_EQUIP_LIST_CLOSE,   -- CMND_VRFW_EQUIP_LIST_CLOSE() -> true
    ROW = VRFW.commands.VRFW_EQUIP_LIST_ROW,       -- CMND_VRFW_EQUIP_LIST_ROW(character, inventory) -> disabled, reason
    BONUS = VRFW.commands.VRFW_EQUIPMENT_STAT_BONUS, -- (character, item, slot 1-4) -> 7 affinity and set points with the item worn
    ITEM = VRFW.commands.ITEM_OF_INVENTORY,        -- (inventory, 0) -> item
    PLAY_SE = VRFW.commands.SND_PLAY_SE,
    TEXT_SHADE = 2484004035,                       -- (layer, instance, text node, shade): the shop list's grey-out of a text
  }
  local SE_CANNOT = 2086672038                     -- sy0003
  local TAB_LAYER = VRFW.name_ids.cmn06_20_list_tab_item
  local EQUIP = 4067673008                         -- OnFunction "equip"
  local NAME_NODES = { VRFW.name_ids._text_list01_on, VRFW.name_ids._text_list01_off }
  local SHADE = 0.5                                -- the game's shade of a row that cannot be chosen
  local NO_ROW = 2                                 -- CheckEnableEquip: nothing to equip (refusal sound, no window)

  local DR = {
    on = false,       -- This menu has declared item kinds.
    character = 0,    -- This is the player whose equipment is shown.
    focused = 0,      -- This is the inventory handle of the focused row.
    slot = 0,         -- This is the equip slot (1-4) of the focused tab, 0 for a tab whose items have no stats.
    held = nil,       -- { reason, names, stats, worn } of the player: the stats an item may not lower below 0
    reasons = {},     -- [inventory handle] = the text id or text of the reason, or false for a row the player may equip
    shaded = {},      -- [row instance] = true while its name is drawn grey
  }
  --- Internal: Namespace: reasons why equipment list rows are disabled.
  VRFW.equip_list_disabled_rows = DR

  local Worn = VRFW.worn_items
  local Log = VRFW.logger.new("VRFW.EquipListDisabledRows")

  -- Stat `i` of the player without the item of the open slot, the items of the other slots counted.
  local function stat_left(held, i)
    local sum = held.stats[i]
    for slot = 1, Worn.SLOTS do
      if slot ~= DR.slot then sum = sum + Worn.points(held.worn[slot] or 0, i) end
    end
    return sum
  end

  -- Keeps the equip slot of tab `tab` (0-based, as the game's list) and forgets the rows' reasons.
  local function open_tab(tab)
    DR.slot = type(tab) == "number" and tab >= 0 and tab < Worn.SLOTS and tab + 1 or 0
    DR.reasons = {}
  end

  -- The text that says which stats inventory row `inv` would lower below 0 in place of the item the slot holds now (a stat
  -- already below 0 that it does not lower further is no reason); nil when none (the worn item too: choosing it takes it off).
  local function stat_reason(inv)
    local held = DR.held
    local item = held ~= nil and VRFW.host.command(CMD.ITEM, inv, 0) or nil
    if type(item) ~= "number" or item == 0 or DR.slot == 0 or item == held.worn[DR.slot] then return nil end
    local worn = held.worn[DR.slot] or 0
    local names = {}
    local bonus = { VRFW.host.command(CMD.BONUS, DR.character, item, DR.slot) }
    held.bonus = held.bonus or {}
    held.bonus[DR.slot] = held.bonus[DR.slot] or { VRFW.host.command(CMD.BONUS, DR.character, worn, DR.slot) }
    for i = 1, Worn.STATS do
      local after = Worn.points(item, i) + Worn.signed(bonus[i])
      if stat_left(held, i) + after < 0 and after < Worn.points(worn, i) + Worn.signed(held.bonus[DR.slot][i]) then
        names[#names + 1] = VRFW.host.text(held.names[i])
      end
    end
    if #names == 0 then return nil end
    return VRFW.text_fold.fill_template(VRFW.host.text(held.reason), table.concat(names, ", "))
  end

  --- Internal: The reason (a text id or a text) the player may not equip inventory row `inv`, or nil; asked once per row.
  function DR.reason(inv)
    if type(inv) ~= "number" or inv == 0 or DR.character == 0 or not (DR.on or DR.held ~= nil) then return nil end
    local known = DR.reasons[inv]
    if known == nil then
      local disabled, reason = false, nil
      if DR.on then disabled, reason = VRFW.host.command(CMD.ROW, DR.character, inv) end
      known = disabled == true and type(reason) == "string" and VRFW.crc32(reason) or stat_reason(inv) or false
      DR.reasons[inv] = known
    end
    return known or nil
  end

  --- Internal: Draws the name of row `instance` grey or as the game draws it.
  function DR.shade(layer, instance, on)
    for _, node in ipairs(NAME_NODES) do
      VRFW.host.menu_command(CMD.TEXT_SHADE, layer, instance, node, on and SHADE or 0)
    end
    DR.shaded[instance] = on or nil
  end

  local function wrap(name, make)
    VRFW.host.wrap(name, make, { stem = STEM, id = "VRFW.equip_list_disabled_rows_" .. name })
  end

  wrap("OnInit", function(game_init)
    return function(...)
      DR.character, DR.focused, DR.reasons, DR.shaded, DR.slot, DR.held = 0, 0, {}, {}, 0, nil
      local kinds = VRFW.host.command(CMD.OPEN, STEM)
      DR.on = type(kinds) == "number" and kinds > 0
      return game_init(...)
    end
  end)

  wrap("FinalizeMenu", function(game_finalize)
    return function(...)
      if DR.on then
        DR.on = false
        VRFW.host.command(CMD.CLOSE)
      end
      return game_finalize(...)
    end
  end)

  wrap("SetStartMenu", function(game_start)
    return function(character, tab, ...)
      DR.character = type(character) == "number" and character or 0
      DR.focused, DR.held = 0, Worn.held(DR.character, STEM)
      open_tab(tab)
      return game_start(character, tab, ...)
    end
  end)

  -- The worn items changed: the other rows are asked again.
  wrap("EquipItem", function(game_equip)
    return function(...)
      local results = table.pack(game_equip(...))
      DR.held, DR.reasons = Worn.held(DR.character, STEM), {}
      return table.unpack(results, 1, results.n)
    end
  end)

  wrap("UpdateItemEquipMenu", function(game_focus)
    return function(inv, ...)
      DR.focused = type(inv) == "number" and inv or 0
      return game_focus(inv, ...)
    end
  end)

  -- A tab change leaves no focused row, as the game's own state.
  wrap("OnChangeFocus", function(game_change)
    return function(layer, ...)
      if layer == TAB_LAYER then
        DR.focused = 0
        open_tab(VRFW.host.menu_command(VRFW.commands.FOCUS_INDEX, layer))
      end
      return game_change(layer, ...)
    end
  end)

  wrap("UpdateItemEquipLine", function(game_line)
    return function(layer, instance, inv, ...)
      local results = table.pack(game_line(layer, instance, inv, ...))
      local disabled = DR.reason(inv) ~= nil
      if disabled or DR.shaded[instance] then DR.shade(layer, instance, disabled) end
      return table.unpack(results, 1, results.n)
    end
  end)

  wrap("CheckEnableEquip", function(game_check)
    return function(...)
      if DR.reason(DR.focused) ~= nil then return NO_ROW end
      return game_check(...)
    end
  end)

  wrap("OnFunction", function(game_function)
    return function(key, ...)
      local reason = key == EQUIP and DR.reason(DR.focused) or nil
      if reason == nil then return game_function(key, ...) end
      VRFW.host.command(CMD.PLAY_SE, SE_CANNOT)
      Log("refused", string.format("%08X", DR.character), string.format("%08X", DR.focused), reason)
      OpenGeneralWindow(reason, true)
    end
  end)
end
