-- ===== BasicQOL equip_title BEGIN ===== (grafts/basicqol_equip_title) «Equipamiento» (equip_menu_select) lists the
-- game's own title row (row type 5, dead code in retail) above the player card outside the story, first in the cursor
-- order (title, the four slots, «Elegir atuendo», «Mejor equipamiento»): the laurel plate with the title the player wears; Accept opens the game's title list (ability_list_menu, the skill board's title picker),
-- whose pick (sent back by title_list_pick.lua) this screen writes on the card (equipTitleId; the same title again
-- takes it off), as the game's own list does only beside the learning board. It names none of the
-- script's main-chunk locals (story flag, type table, player): VRFW's graft of this script owns them and serves them
-- through VRFW.equip_select; naming one here would make the build redefine every retail function and wipe VRFW's rows.
do
  BasicQOL = BasicQOL or {}
  local T = {}
  BasicQOL.equip_title = T
  T.MOD = "BasicQOL"
  T.TYPE = 5                                        -- the game's row type of the title (GetEquipListItemInfo)
  T.L_ROW = @crc:soccer11_08_equip_list_item@
  T.L_BASE = @crc:team05_01_equip_base@
  T.ROW_TRACE = @crc:basicqol_equip_title_row@      -- the base's attach row of the title row (menu data equip_title_menu.toml)
  T.MENU = @crc:equip_menu@
  T.GROUP = @crc:equip_menu_select@                 -- this screen's layer group (OnChangeLayerGroup)
  T.ATLAS = "#/menu/00_soccer/soccer11/soccer11_08/<LG>/soccer11_08.g4tx"
  T.PLATE_SLOT = @crc:title_list_base01@            -- the row's plate mesh slot
  T.PLATE_SILVER = @crc:title_list_base01@          -- laurel plate of a rank 1 title
  T.PLATE_GOLD = @crc:title_list_base02@            -- laurel plate of a rank 2 title
  T.FONT_SILVER = @crc:fs_28_w_cc_2d2_002_nr@       -- white, dark outline, centred (the plate's own font)
  T.FONT_GOLD = @crc:fs_28_k_cc_2d2_001_nr@         -- dark, yellow outline, centred (the gold plate's font)
  T.TEXT = @crc:_text_item02@
  T.TOUCH = @crc:_touch_list01@
  T.ICON = @crc:_icon_title01@
  T.TEXT_SLOT = "basicqol_equip_title_slot"     -- menu_text «Elegir título»
  T.ITEM_RANK = 6                                   -- ITEM_PARAM field: the title's rank (2 and up = gold plate)
  T.LIST_MENU = "ability_list_menu"
  T.LIST_SCRIPT = "ability_list_menu_on_bluebg"
  T.LIST_TITLES = 250                               -- list kind of the titles (the board's OpenAbilityListMenu)
  T.P_KIND = 1498333934                             -- list param: the first tab kind
  -- the list's other tab and tab-index params a skill board left behind (ability_list_menu_on_bluebg OnInit reads them)
  T.P_STALE = {773844157, 3225916244, 3074466754, 690239073, 1579353847, 3341440845, 2552568759, 19679757}
  T.CURSOR = @crc:cursor@                           -- the rows' cursor attach (retail UpdateEquipItemInfo)
  T.FN_REMOVE = 4109882573                          -- the retail remove key's function id (OnFunction, Y)
  T.SOUND = @crc:CMND_SND_PLAY_SE@
  T.SOUND_REFUSED = @crc:sy0003@                    -- retail: the remove key on an empty slot
  T.SET_TITLE = @crc:CMND_BASICQOL_SET_EQUIP_TITLE@ -- (handle, title) -> true when written (Features/EquipTitle/equip_title_code.toml)
  T.EVENT_PICKED = "BasicQOL.equip_title_picked"    -- (title) sent by the title list on Accept (title_list_pick.lua)
  T.OWNER = "BasicQOL.equip_title"
  T.co = nil
  T.picked = nil                                    -- the title the open list handed back (nil = none)
  T.text_x = nil
  T.start_set = false                               -- this visit's first focus already moved past the title row

  function T.log(...)
    T.logger = T.logger or VRFW.logger.new("BasicQOL equip_title")
    T.logger(...)
  end

  -- the row instance that shows the title (-1 = none)
  function T.row_index()
    for i = 0, GetEquipTypeNum() - 1 do
      if GetEquipType(i) == T.TYPE then
        return i
      end
    end
    return -1
  end

  -- the text box's left edge that centres the title on the plate (options.toml [config.equip_title])
  function T.centre_x()
    if T.text_x == nil then
      T.text_x = VRFW.host.command(@crc:CMND_VRFW_CONFIG_GET@, T.MOD, "equip_title.text_x")
    end
    return T.text_x
  end

  -- The plate, font, text and touch box of row instance `i` for the worn title.
  function T.draw_row(i)
    local title = GetEquipTitleID()
    local gold = false
    if type(title) == "number" and title ~= 0 then
      local rank = funcLuaCommand(VRFW.commands.ITEM_PARAM, title, T.ITEM_RANK)
      gold = type(rank) == "number" and rank >= 2
    end
    local atlas = VRFW.crc32(T.ATLAS)
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, T.L_ROW, atlas, gold and T.PLATE_GOLD or T.PLATE_SILVER, T.PLATE_SLOT, 0, i)
    funcLuaMenuCommand(VRFW.commands.TEXT_STYLE, T.L_ROW, i, T.TEXT, gold and T.FONT_GOLD or T.FONT_SILVER)
    local x = T.centre_x()
    if type(x) == "number" then
      funcLuaMenuCommand(VRFW.commands.NODE_POSITION, T.L_ROW, i, T.TEXT, 0, x)
    end
    if type(title) ~= "number" or title == 0 then
      funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, T.L_ROW, T.TEXT, VRFW.host.text(T.TEXT_SLOT), i)
    end
    funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, T.L_ROW, T.ICON, false, i)
    funcLuaMenuCommand(VRFW.commands.TOUCH_ENABLE, T.L_ROW, i, T.TOUCH, true)
  end

  -- The game's own title pick (AbilityListMenu decide 0x100AA40, which writes it only while the learning board is
  -- open): the worn title again takes it off, another one is worn; the title taken off goes back to the bag when the
  -- bag holds none of it (a card's own default title). The card keeps it in its saved record (equipTitleId).
  function T.wear(before, picked)
    local after = picked == before and 0 or picked
    local done = VRFW.host.command(T.SET_TITLE, VRFW.equip_select.player(), after)
    if done ~= true then
      T.log("title not written", picked, tostring(done))
      funcLuaCommand(T.SOUND, T.SOUND_REFUSED)
      return
    end
    if before ~= 0 and before ~= after then
      local have = funcLuaCommand(@crc:CMND_GET_ITEM_NUM@, before)
      if type(have) == "number" and have <= 0 then
        funcLuaCommand(@crc:CMND_ADD_ITEM_ONLY@, before, 1)
      end
    end
  end

  -- Coroutine: the game's title list for the shown player as a child of the screen (the learning board's
  -- OpenAbilityListMenu: the list kind before the open, read at the list's OnInit; the player after it); Accept or a
  -- click there sends the title back (T.EVENT_PICKED) and closes the list; then the pick is worn and the screen comes
  -- back by the slot lists' own return path (OnChangeLayerGroup of this group: footer guide, 3D model), redrawn with
  -- it. The focus stays on the title row.
  function T.pick()
    local before = VRFW.ids.unsigned(GetEquipTitleID() or 0)
    for _, key in ipairs(T.P_STALE) do
      funcLuaCommand(VRFW.commands.PARAM_DELETE, key)
    end
    T.picked = nil
    VRFW.menu_event.on(T.EVENT_PICKED, T.MENU, T.OWNER, function(title)
      T.picked = type(title) == "number" and VRFW.ids.unsigned(title) or nil
    end)
    local opened = VRFW.menu_over.run({
      menu = T.LIST_MENU,
      script = T.LIST_SCRIPT,
      screen = T.MENU,
      params = {{T.P_KIND, T.LIST_TITLES}},
      after = {{VRFW.menu_keys.BOARD_PLAYER, VRFW.equip_select.player()}},
    })
    VRFW.menu_event.off(T.OWNER)
    if T.picked ~= nil and T.picked ~= 0 then
      T.wear(before, T.picked)
    end
    T.log("list", opened and "closed" or "never came up", "picked", T.picked or 0, "title", before, "->", GetEquipTitleID())
    T.picked = nil
    OnChangeLayerGroup(T.GROUP)
    UpdateEquipCondition()
  end

  function T.step()
    if T.co == nil then
      return
    end
    local ok, err = coroutine.resume(T.co)
    if not ok then
      T.log("error", tostring(err))
    end
    if not ok or coroutine.status(T.co) == "dead" then
      T.co = nil
    end
  end

  if T.prev_create_equip_type_table == nil then
    T.prev_create_equip_type_table = CreateEquipTypeTable
    T.prev_update_equip_list_item = UpdateEquipListItem
    T.prev_on_decide_focus = OnDecideFocus
    T.prev_on_function = OnFunction
    T.prev_step = Step
    T.prev_on_setup_layer = OnSetupLayer
    T.prev_on_open_layer = OnOpenLayer
    T.prev_on_init = OnInit
  end

  -- the title row first (row instance 0, above the card), outside the story (the story keeps its retail rows)
  function CreateEquipTypeTable()
    T.prev_create_equip_type_table()
    if VRFW.equip_select.story() then
      return
    end
    local types = VRFW.equip_select.types()
    for i = 1, #types do
      if types[i] == T.TYPE then
        return
      end
    end
    table.insert(types, 1, T.TYPE)
  end

  -- a new visit of the screen starts its cursor on the first slot again
  function OnInit(...)
    T.start_set = false
    return T.prev_on_init(...)
  end

  -- The screen opens with the cursor on the first slot (owner 2026-11-29); the title row above it is reached with Up.
  -- Once per visit, when the row after the title opens (the engine gave instance 0 the first focus before that).
  function OnOpenLayer(a1, a2)
    local r = T.prev_on_open_layer(a1, a2)
    if a1 == T.L_ROW and not T.start_set and not VRFW.equip_select.story() and T.row_index() == 0 and a2 == 1 then
      T.start_set = true
      if VRFW.focus.set(T.L_ROW, 1, {cursor = T.CURSOR}) then
        OnChangeFocus(T.L_ROW, 1)
      end
    end
    return r
  end
  if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(OnOpenLayer, T.prev_on_open_layer) end

  -- the story's rows hang on the base's _rpg locators: its title attach row is switched off like retail's other rows
  function OnSetupLayer(a1, a2)
    local r = T.prev_on_setup_layer(a1, a2)
    if a1 == T.L_BASE and VRFW.equip_select.story() then
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, a1, a2, T.ROW_TRACE, false)
    end
    return r
  end
  if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(OnSetupLayer, T.prev_on_setup_layer) end

  -- the retail type-5 row draws the title's name; the plate, font, label and touch box are the title row's own
  function UpdateEquipListItem(a1)
    local r = T.prev_update_equip_list_item(a1)
    if not VRFW.equip_select.story() and GetEquipType(a1) == T.TYPE then
      T.draw_row(a1)
    end
    return r
  end

  -- Accept on the title row opens the title list; every other row keeps its own way
  function OnDecideFocus(a1, a2)
    if a1 == T.L_ROW and not VRFW.equip_select.story() and GetEquipType(a2) == T.TYPE then
      if T.co == nil then
        T.co = coroutine.create(T.pick)
      end
      return
    end
    return T.prev_on_decide_focus(a1, a2)
  end
  if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(OnDecideFocus, T.prev_on_decide_focus) end

  -- The retail remove key reads the focused row instance as the equipment slot, true only while rows and slots share
  -- their order; with the title row first every slot sits one instance down. The remove runs with the focused row
  -- answered as its slot (its row type) for that first read only: the redraw that follows (UpdateEquipCondition ->
  -- UpdateEquipItemInfo, which hangs the cursor on the focused row instance and shows its item) must read the real
  -- row, else the cursor lands one row up while the focus frame stays (owner 2026-12-09). The title row has no item
  -- to remove (retail: the refusal sound).
  function OnFunction(a1, a2)
    if a1 ~= T.FN_REMOVE or VRFW.equip_select.story() or T.row_index() < 0 then
      return T.prev_on_function(a1, a2)
    end
    local row = funcLuaMenuCommand(VRFW.commands.FOCUS_INDEX, T.L_ROW)
    if type(row) ~= "number" then
      return T.prev_on_function(a1, a2)
    end
    local slot = GetEquipType(row)
    if slot == T.TYPE then
      funcLuaCommand(T.SOUND, T.SOUND_REFUSED)
      return
    end
    local answered = false
    local function focused_slot(nxt, cmd, layer, ...)
      if layer == T.L_ROW and not answered then
        answered = true
        return slot
      end
      return nxt(cmd, layer, ...)
    end
    return VRFW.host.with_commands({menu = {[VRFW.commands.FOCUS_INDEX] = focused_slot}}, T.prev_on_function, a1, a2)
  end
  if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(OnFunction, T.prev_on_function) end

  -- the title list coroutine runs from the screen's steps while it is up
  function Step(...)
    local r = nil
    if T.prev_step ~= nil then
      r = T.prev_step(...)
    end
    T.step()
    return r
  end
end
-- ===== BasicQOL equip_title END =====
