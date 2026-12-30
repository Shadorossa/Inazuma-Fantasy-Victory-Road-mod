-- Synergy categories in the synergy list (docs/framework/synergy.md §10): the tab bar holds one tab per category (its
-- icon, Z / C cycle them) and the list keeps the focused category's synergies; R2 switches the slot the list equips,
-- whose number the bar's title shows. A row whose category the other slot holds is drawn with its greyed plate and
-- refused, and a synergy picked from the other slot moves. The synergies of the category the player does not have yet
-- follow the own ones (the shared missing rows, docs/framework/emblem-grid.md «Missing items»): greyed and without
-- counts, their panel can be read, and a press tells how to get them. Nothing changes while no mod turns the rule on.
-- Definitions only at load.
VRFW.synergy = VRFW.synergy or {}
if VRFW.host.stem() ~= nil and VRFW.synergy.categories == nil then
  local STEM = VRFW.host.stem()
  local ID = "VRFW.synergy_categories"
  local LIST = VRFW.menu_keys.SYNERGY_LIST
  local TAB = VRFW.menu_keys.LIST_TAB_ITEM -- one instance per category tab
  local TAB_ATTACH, TAB_TITLE = VRFW.name_ids.cmn06_01_list_tab_attach, VRFW.name_ids._text_list_tab01
  local NAME_ON, NAME_OFF = VRFW.name_ids._text_list01_on, VRFW.name_ids._text_list01_off
  local PLATE_SLOT = 0xAF69D229            -- texture slot synergy_icon_base01
  local SPRITE = VRFW.commands.SET_SPRITE
  local ITEM_OF_INV = VRFW.commands.ITEM_OF_INVENTORY
  local ITEM_NAME = VRFW.commands.ITEM_PARAM -- (item, 0) -> the item's name
  local SLOT_INFO, SLOT_INFO_SYNERGY = 1033065575, 18   -- (set, team, 18, slot) -> ok, the slot's synergy item
  local EQUIP = 1506470613                 -- (set, 0, 9, item, slot): 0 empties the slot
  local EQUIP_LIST_TYPE = VRFW.commands.LIST_TAB_SET   -- menu (equip type, list): the list shows that equip type's items (the retail tab change)
  local EQUIP_SYNERGY = 9
  local N_SLOTS = 2
  -- The tab layer's instances (count of its patch in VRFW Features/MenuEngine/Menus/synergy_panel.toml): the bar holds at most this many tabs.
  local TABS_MAX = 10
  -- R2's function key on the list (Features/MenuEngine/Menus/synergy_panel.toml) and the name of its footer prompt.
  local SLOT_SWITCH, SLOT_SWITCH_PROMPT = VRFW.crc32("VRFW.synergy_slot_switch"), "VRFW.synergy_slot_switch"
  local SE_REFUSED = VRFW.crc32("sy0003")
  local MISSING_KIND = "synergy"           -- the list's kind for the missing rows (Scripts/synergy_categories.lua)
  local MISSING_ITEM = VRFW.crc32("CMND_VRFW_PICKER_MISSING_ITEM")   -- (handle) -> the item of a missing row, 0 for none
  local MISSING = VRFW.crc32("CMND_VRFW_PICKER_MISSING")             -- (kind) -> the first missing handle; "" ends it
  -- What the retail row and panel ask of a bag handle (menu commands): whether it is new, and no longer new.
  local HANDLE_NEW, HANDLE_SEEN = 2989387893, 2288537707
  local TXT = {
    slot = VRFW.crc32("VRFW.SynergySlot"),
    slot_switch = VRFW.crc32("VRFW.SynergySlotSwitch"),
    taken = VRFW.crc32("VRFW.SynergyCategoryTaken"),
    inactive = VRFW.crc32("VRFW.SynergyCategoryInactive"),
  }

  -- The open menu: its team, the slot the list equips, the slots' items, the categories, the categories shown as tabs
  -- (nil: the bar stays retail), the focused tab, the slot the screen was opened on, a notice running.
  -- missing: the first handle of the missing rows (nil: none are listed).
  local W = { set = 0, team = 0, slot = 1, items = {}, cats = nil, on = false, tabs = nil, tab = 1, start_slot = nil, co = nil,
    missing = nil }
  --- Internal: state of the synergy list's category tabs and rule (team, slot, slot items, categories, tabs).
  VRFW.synergy.categories = W

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW synergy categories")
    logger(...)
  end

  local function text(id, ...)
    local s = VRFW.host.command(VRFW.commands.TEXT_GET, id)
    if type(s) ~= "string" then return "" end
    return VRFW.text_fold.fill_template(s, ...)
  end

  local function read_slots()
    for i = 1, N_SLOTS do
      local ok, item = VRFW.host.command(SLOT_INFO, W.set, W.team, SLOT_INFO_SYNERGY, i - 1)
      W.items[i] = (ok and type(item) == "number") and item or 0
    end
  end

  -- The category of `item`: { name text, sheet, plate_off } or nil.
  local function category(item)
    local _, index = VRFW.host.command(VRFW.commands.VRFW_SYNERGY_CATEGORY, item)
    return W.cats and type(index) == "number" and W.cats[index] or nil
  end

  -- "free" | "moves" | "taken" and the other slot, for `item` in the shown slot.
  local function check(item)
    local state, other = VRFW.host.command(VRFW.commands.VRFW_SYNERGY_EQUIP_CHECK, W.items[1] or 0, W.items[2] or 0, W.slot, item)
    return state, tonumber(other) or 0
  end

  -- The item of missing row `handle`; nil for one of the player's own.
  local function missing_item(handle)
    if W.missing == nil or type(handle) ~= "number" or handle < W.missing then return nil end
    local item = VRFW.host.command(MISSING_ITEM, handle)
    return type(item) == "number" and item ~= 0 and item or nil
  end

  -- A missing row's handle is in no bag list: the screen's questions about it are answered here, so the retail row and
  -- panel draw the synergy as any other.
  VRFW.host.hook_command(ITEM_OF_INV, function(nxt, command, handle, ...)
    return missing_item(handle) or nxt(command, handle, ...)
  end, ID .. ".missing_item")
  VRFW.host.hook_command({ HANDLE_NEW, HANDLE_SEEN }, function(nxt, command, handle, ...)
    if missing_item(handle) ~= nil then return false end
    return nxt(command, handle, ...)
  end, ID .. ".missing_new", { menu = true })

  local function tabs_on()
    return W.on and W.tabs ~= nil
  end

  -- Selects category tab `index` for the list's next builds (0: none); answers how many tab lists were built so far.
  local function select_tab(index)
    local _, builds = VRFW.host.command(VRFW.commands.VRFW_SYNERGY_CATEGORY_SELECT, index)
    return tonumber(builds) or 0
  end

  -- Runs the retail tab change `nxt` for the shown slot: the retail code reads the slot from the tab layer's focus, which
  -- now names a category, so that one read answers the slot.
  local function run_for_slot(nxt, ...)
    local function slot_focus(previous)
      return function(command, ...)
        local layer = ...
        if command == VRFW.commands.FOCUS_INDEX and layer == TAB then return W.slot - 1 end
        return previous(command, ...)
      end
    end
    return table.pack(VRFW.host.with_function("funcLuaMenuCommand", slot_focus, nxt, ...))
  end

  -- The bar's title: the focused category and the slot the list equips.
  local function show_title()
    local c = W.tabs and W.tabs[W.tab]
    if c == nil then return end
    VRFW.host.menu_command(VRFW.commands.SET_MENU_TEXT_STRING, TAB_ATTACH, TAB_TITLE,
      text(TXT.slot, text(c.name), W.slot), 0)
  end

  VRFW.host.on(STEM, "OnInit", { id = ID .. ".init", phase = "before", fn = function()
    local keys, C = VRFW.menu_keys, VRFW.commands
    W.set = VRFW.host.command(C.PARAM_HAS, keys.LINEUP_TEAM_SET) and VRFW.host.command(C.PARAM_GET, keys.LINEUP_TEAM_SET) or 0
    W.team = VRFW.host.command(C.PARAM_HAS, keys.LINEUP_TEAM_TYPE) and VRFW.host.command(C.PARAM_GET, keys.LINEUP_TEAM_TYPE) or 0
    local cats, on = VRFW.host.command(C.VRFW_SYNERGY_CATEGORIES)
    W.cats, W.on, W.slot, W.tabs, W.tab, W.co = type(cats) == "table" and cats or {}, on == true, W.start_slot or 1, nil, 1, nil
    W.missing = nil
    if not W.on then return end
    read_slots()
    if #W.cats == 0 then return end
    local tabs = {}
    for i = 1, math.min(#W.cats, TABS_MAX) do tabs[i] = W.cats[i] end
    if #W.cats > TABS_MAX then
      log("the bar holds", TABS_MAX, "tabs:", #W.cats - TABS_MAX, "category(ies) left out")
    end
    W.tabs = tabs
    select_tab(W.tab)
    local first = VRFW.host.command(MISSING, MISSING_KIND)
    W.missing = type(first) == "number" and first > 0 and first or nil
    local grid, prompts = VRFW.equip_grid, VRFW.footer_prompts
    prompts.add({ name = SLOT_SWITCH_PROMPT, menu = STEM, text = TXT.slot_switch, icon = grid.GLYPH_R2,
      command = SLOT_SWITCH, order = 10, when = tabs_on })
    prompts.attach(STEM, "UpdateButtonGuide")
  end })

  -- The screen opens on a slot: the list equips that slot and the bar starts on its first category.
  VRFW.host.on(STEM, "SetStartMenu", { id = ID .. ".start", phase = "around", fn = function(nxt, menu, equip_type, ...)
    local slot = GetSynergyFlagSlotFromEquipType(equip_type)
    if type(slot) == "number" then
      W.start_slot, W.slot = slot + 1, slot + 1
    end
    if not tabs_on() then return nxt(menu, equip_type, ...) end
    LISTVIEW.SetupInitFocus(TAB, 0)
  end })

  -- The bar: as many plates as tabs; a tab takes the retail synergy tab's look, then its category's tab icon (sprites
  -- of the category's plate sheet, focused and not).
  VRFW.host.on(STEM, "OnOpenLayer", { id = ID .. ".tabs", phase = "around", fn = function(nxt, layer, instance, ...)
    if not tabs_on() or (layer ~= TAB_ATTACH and layer ~= TAB) then return nxt(layer, instance, ...) end
    if layer == TAB_ATTACH then
      local attach_tabs = LISTVIEW.UpdateAttachTabNum
      LISTVIEW.UpdateAttachTabNum = function(_, ...) return attach_tabs(#W.tabs, ...) end
      local r = table.pack(pcall(nxt, layer, instance, ...))
      LISTVIEW.UpdateAttachTabNum = attach_tabs
      if not r[1] then error(r[2], 0) end
      return table.unpack(r, 2, r.n)
    end
    local c = W.tabs[instance + 1]
    if c == nil then
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, instance, false)
      return
    end
    -- The retail code dresses its first tab with the synergy tab icon: each category tab is dressed the same way.
    local setup_icon = LISTVIEW.SetupTabIcon
    LISTVIEW.SetupTabIcon = function(icon_layer, _, ...) return setup_icon(icon_layer, instance, ...) end
    local ok, err = pcall(nxt, layer, 0, ...)
    LISTVIEW.SetupTabIcon = setup_icon
    if not ok then error(err, 0) end
    if c.tab_icon ~= 0 then
      local grid = VRFW.equip_grid
      VRFW.host.menu_command(SPRITE, layer, c.sheet, c.tab_icon, grid.ICON_SLOT_ON, 0, instance)
      VRFW.host.menu_command(SPRITE, layer, c.sheet, c.tab_icon_off, grid.ICON_SLOT_OFF, 0, instance)
    end
    if instance == 0 then
      VRFW.host.menu_command(VRFW.commands.FOCUS_COUNT, layer, #W.tabs)
    end
  end })

  -- A tab change: the list keeps the focused category's synergies for the shown slot. The retail code rebuilds the list
  -- only for another equip type, so a tab change within one slot builds it once more through the other slot's type.
  VRFW.host.on(STEM, "OnChangeFocus", { id = ID .. ".tab", phase = "around", fn = function(nxt, layer, ...)
    if not W.on or layer ~= TAB then return nxt(layer, ...) end
    if not tabs_on() then
      local r = table.pack(nxt(layer, ...))
      W.slot = (tonumber((VRFW.host.menu_command(VRFW.commands.FOCUS_INDEX, TAB))) or 0) + 1
      read_slots()
      return table.unpack(r, 1, r.n)
    end
    local focused = (tonumber((VRFW.host.menu_command(VRFW.commands.FOCUS_INDEX, TAB))) or 0) + 1
    W.tab = W.tabs[focused] and focused or 1
    local builds = select_tab(W.tab)
    local r = run_for_slot(nxt, layer, ...)
    if select_tab(W.tab) == builds then
      VRFW.host.menu_command(EQUIP_LIST_TYPE, GetEquipTypeFromSlotType(N_SLOTS - W.slot), LIST)
      r = run_for_slot(nxt, layer, ...)
    end
    read_slots()
    show_title()
    return table.unpack(r, 1, r.n)
  end })

  -- The focused tab's list built again.
  local function show_again()
    OnChangeFocus(TAB, VRFW.host.menu_command(VRFW.commands.FOCUS_INDEX, TAB))
  end

  -- R2: the list equips the next slot; the focused tab's list is shown again for it.
  VRFW.host.on(STEM, "OnFunction", { id = ID .. ".slot", phase = "around", fn = function(nxt, command, ...)
    if command ~= SLOT_SWITCH or not tabs_on() then return nxt(command, ...) end
    W.slot = W.slot % N_SLOTS + 1
    log("slot", tostring(W.slot), "category tab", tostring(W.tab))
    show_again()
  end })

  -- The screen ends: the framework's synergy lists are grouped again and the next screen starts on its own slot.
  VRFW.host.on(STEM, "FinalizeMenu", { id = ID .. ".end", phase = "after", fn = function()
    if W.tabs ~= nil then select_tab(0) end
    if W.missing ~= nil then VRFW.host.command(MISSING, "") end
    W.tabs, W.start_slot, W.missing = nil, nil, nil
  end })

  -- A row: a missing synergy greyed and without counts; the greyed plate when the other slot holds its category; «inactive» on the shown slot's synergy when the
  -- rule keeps it off.
  VRFW.host.on(STEM, "UpdateItemEquipLine", { id = ID .. ".row", phase = "after", fn = function(_, layer, instance, inv, _, focused)
    if not W.on then return end
    local item = VRFW.host.command(ITEM_OF_INV, inv, 0)
    if type(item) ~= "number" or item == 0 then return end
    local missing = missing_item(inv) ~= nil
    VRFW.ability_list_rows.hide_counts(layer, instance, ID, missing and "all" or nil)
    VRFW.ability_list_rows.shade(layer, instance, missing)
    if missing then return end
    local note
    local state = check(item)
    local c = category(item)
    if state == "taken" and c then
      VRFW.host.menu_command(SPRITE, layer, c.sheet, c.plate_off, PLATE_SLOT, 0, instance)
    elseif item == W.items[W.slot] then
      local off = VRFW.host.command(VRFW.commands.VRFW_SYNERGY_INACTIVE, W.items[1] or 0, W.items[2] or 0)
      if off == W.slot then note = text(TXT.inactive) end
    end
    if note == nil or note == "" then return end
    local name = VRFW.host.command(ITEM_NAME, item, 0)
    if type(name) ~= "string" then return end
    local line = name .. "  " .. note
    VRFW.host.menu_command(VRFW.commands.SET_MENU_TEXT_STRING, layer, NAME_ON, focused and line or "", instance)
    VRFW.host.menu_command(VRFW.commands.SET_MENU_TEXT_STRING, layer, NAME_OFF, focused and "" or line, instance)
  end })

  -- A press: a missing synergy tells how to get it; refused when the other slot holds the category; a synergy of the other slot is taken out of it first.
  VRFW.host.on(STEM, "OnEnter", { id = ID .. ".enter", phase = "around", fn = function(nxt, layer, ...)
    if not W.on or layer ~= LIST or W.co ~= nil then return nxt(layer, ...) end
    local list = VRFW.synergy and VRFW.synergy.list
    local inv = list and list.shown_inv or 0
    local item = (type(inv) == "number" and inv ~= 0) and VRFW.host.command(ITEM_OF_INV, inv, 0) or 0
    if type(item) ~= "number" or item == 0 then return nxt(layer, ...) end
    if missing_item(inv) ~= nil then
      VRFW.how_to_get.start(item, { menu = VRFW.crc32("equip_synergy_menu"), back = show_again })
      return
    end
    read_slots()
    local state, other = check(item)
    if state == "taken" then
      VRFW.host.command(VRFW.commands.SND_PLAY_SE, SE_REFUSED)
      local c = category(item)
      local sentence = c and text(TXT.taken, text(c.name), other) or ""
      log("refused", VRFW.ids.hex_text(item), "slot", tostring(W.slot), "category held by slot", tostring(other))
      if sentence ~= "" then W.co = coroutine.create(function() VRFW.question.notice(sentence) end) end
      return
    end
    if state == "moves" and other > 0 then
      VRFW.host.command(EQUIP, W.set, 0, EQUIP_SYNERGY, 0, other - 1)
      log("moved", VRFW.ids.hex_text(item), "from slot", tostring(other), "to slot", tostring(W.slot))
    end
    local r = table.pack(nxt(layer, ...))
    read_slots()
    return table.unpack(r, 1, r.n)
  end })

  -- The refusal's notice runs over the menu's frames.
  VRFW.host.on(STEM, "Step", { id = ID .. ".notice", phase = "after", create = true, fn = function()
    local co = W.co
    if co == nil then return end
    local ok, err = coroutine.resume(co)
    if not ok then
      log("notice error", tostring(err))
      W.co = nil
    elseif coroutine.status(co) == "dead" then
      W.co = nil
    end
  end })
end
