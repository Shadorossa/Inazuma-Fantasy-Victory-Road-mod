-- Groups in the «Habilidades» screen (ability_list_menu; docs/mods/basicqol.md «Groups in the Abilities screen»): the
-- shoot, dribble, block and catch tabs list Special Moves, Keshin and Totem moves under a header each, which Accept or
-- a click opens and closes (VRFW.ability_list_groups: docs/framework/ability-list-groups.md). Which groups there are,
-- their names and colours: options.toml [config.move_groups]. Never in a pick another screen opens on the list
-- (VRFW.ability_list_pick). The header's look is a piece of its own on the row (../../move_groups.toml), so a row
-- instance that stops being a header only loses the piece.
-- Event-driven: the row updates, the focus changes and the frames with key news; a quiet frame calls nothing.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.move_groups == nil and VRFW.host ~= nil then
  local STEM = VRFW.host.stem()
  local ID = "BasicQOL.MoveGroups."
  local crc32, C = VRFW.crc32, VRFW.commands
  local K = {
    OPTION = "BasicQOL.move_groups",                                   -- the option row (options.toml)
    CONFIG = "move_groups.",
    MENU = crc32("ability_list_menu"),
    ITEM = crc32("team08_02_ability_list_item"),
    TAB_BAR = crc32("cmn06_20_list_tab_item"),
    NEW_ICON = crc32("cmn01_10_new_icon"),
    HEADER = crc32("basicqol_move_group_header"),                      -- the header's piece, one per row instance
    PLATE = crc32("_list_base_xs01_off"),
    PLATE_SLOT = crc32("list_base_xs01_off"),
    ARROW = crc32("_icon_cmd_type_dmy01"),
    ARROW_SLOT = crc32("icon_cmd_type_dmy01"),
    UNUSED_MESHES = {crc32("_list_base_xs01_on"), crc32("_list_base_xs01_ol"), crc32("_list_base_xs01_ok")},
    UNUSED_PRIMS = {crc32("num_have01"), crc32("num_equip01")},
    TEXT = crc32("_text_list01_on"),
    TEXT_OFF = crc32("_text_list01_off"),
    ATLAS = crc32("#/menu/220_img/basicqol_move_groups/basicqol_move_groups.g4tx"),
    SPRITE = {
      plate = crc32("basicqol_move_group_plate"),
      focused = crc32("basicqol_move_group_plate_focused"),            -- the row's own focus colour shows round it
      open = crc32("basicqol_move_group_open"),
      closed = crc32("basicqol_move_group_closed"),
    },
    TOUCH = crc32("_touch_list01"),
    ENTER = crc32("CMD_ENTER"),
    CLICK = crc32("CMD_ENTER_CLICK"),
    SOUND = crc32("sy0010"),
    FILTER_MENU = crc32("item_filter_menu"),
  }
  local SETTLE = 2         -- layout passes after a change of the list that ask which row instances show
  local CLICK_FRAMES = 3   -- frames a click waits for the focus to reach the row under the pointer
  -- headers: [header item id] = its name; drawn: [row instance] = the header item it shows; dirty: layout passes left to
  -- follow; check / skip: the next Step reads the focus / first leaves a header; click: frames a click still waits
  -- opened: a header was drawn since the screen opened
  local G = { on = false, opened = false, headers = {}, drawn = {}, dirty = 0, check = false, skip = false, focused = 0, keys = nil,
    click = 0, sort_open = false, colours = nil }
  BasicQOL.move_groups = G
  local Press = VRFW.input_news.new_press()

  VRFW.paint.hidden({K.HEADER})

  local function menu(command, ...)
    return VRFW.host.menu_command(command, ...)
  end

  local function group_setting(key, kind)
    return VRFW.host.config("BasicQOL", K.CONFIG .. key, kind)
  end

  -- The groups of options.toml, with their names in the game's language.
  local function ReadGroups()
    local groups = {}
    G.headers = {}
    for i, name in ipairs({group_setting("groups", "string")}) do
      groups[i] = { name = name, open = group_setting(name .. ".open", "boolean"),
        kinds = {VRFW.host.config_optional("BasicQOL", K.CONFIG .. name .. ".kinds", "string")} }
      G.headers[VRFW.ability_list_groups.header_item(name)] = VRFW.host.text(group_setting(name .. ".text", "number"))
    end
    G.colours = { open = {group_setting("color_open", "number")}, closed = {group_setting("color_closed", "number")} }
    return groups
  end

  local function Start()
    G.drawn, G.dirty, G.check, G.skip, G.focused, G.click, G.sort_open = {}, 0, false, false, 0, 0, false
    G.opened = false
    G.on = VRFW.ability_list_pick.current() == nil and VRFW.host.command(C.VRFW_OPTION_GET, K.OPTION) == 1
      and VRFW.ability_list_groups.set(ReadGroups())
    if not G.on then
      G.headers = {}
      VRFW.ability_list_groups.set(nil)
    end
    Press.reset()                    -- the press that opened the list is not one on it
  end

  local function Finish()
    if G.on then
      G.on = false
      VRFW.ability_list_groups.set(nil)
    end
  end

  -- The header piece of row instance `instance`: plate, arrow and name of header `item`.
  local function Paint(instance, item)
    local open = VRFW.ability_list_groups.is_open(item)
    local colour = open and G.colours.open or G.colours.closed
    local focused = VRFW.focus.get(K.ITEM) == instance
    menu(C.SET_SPRITE, K.HEADER, K.ATLAS, focused and K.SPRITE.focused or K.SPRITE.plate, K.PLATE_SLOT, 0, instance)
    menu(C.SET_PRIM_COLOR, K.HEADER, instance, K.PLATE, colour[1], colour[2], colour[3])
    menu(C.SET_SPRITE, K.HEADER, K.ATLAS, open and K.SPRITE.open or K.SPRITE.closed, K.ARROW_SLOT, 0, instance)
    menu(C.SET_MESH_VISIBLE, K.HEADER, K.PLATE, true, instance)
    menu(C.SET_MESH_VISIBLE, K.HEADER, K.ARROW, true, instance)
    for _, mesh in ipairs(K.UNUSED_MESHES) do
      menu(C.SET_MESH_VISIBLE, K.HEADER, mesh, false, instance)
    end
    for _, prim in ipairs(K.UNUSED_PRIMS) do
      menu(C.PRIM_VISIBLE, K.HEADER, instance, prim, false)
    end
    menu(C.SET_MENU_TEXT_STRING, K.HEADER, K.TEXT, G.headers[item], instance)
    menu(C.TEXT_VISIBLE, K.HEADER, K.TEXT, true, instance)
    menu(C.TEXT_VISIBLE, K.HEADER, K.TEXT_OFF, false, instance)
    VRFW.paint.show(K.HEADER, instance, menu(C.IS_LAYER_VISIBLE, K.ITEM, instance) == true)
  end

  -- Row instance `instance` shows header `item`: its own texts, counts and «new» mark go (the game leaves the row of an
  -- item that is no technique as it was), the piece comes over it.
  local function Dress(layer, instance, item)
    G.drawn[instance] = item
    menu(C.SET_LAYER_VISIBLE, K.NEW_ICON, instance, false)
    menu(C.SET_MENU_TEXT_STRING, layer, K.TEXT, "", instance)
    menu(C.SET_MENU_TEXT_STRING, layer, K.TEXT_OFF, "", instance)
    VRFW.ability_list_rows.hide_counts(layer, instance, K.OPTION, "all")
    Paint(instance, item)
  end

  -- Row instance `instance` shows a technique again (the game writes its texts, icons and counts at each fill).
  local function Undress(layer, instance)
    G.drawn[instance] = nil
    VRFW.paint.show(K.HEADER, instance, false)
    VRFW.ability_list_rows.hide_counts(layer, instance, K.OPTION, nil)
  end

  local function on(point, fn, create)
    VRFW.host.on(STEM, point, { id = ID .. point, phase = "around", create = create == true, fn = fn })
  end

  -- set before the game's OnInit builds the list
  on("OnInit", function(nxt, ...)
    Start()
    return nxt(...)
  end)

  on("UpdateListItem", function(nxt, layer, instance, item, ...)
    if layer ~= K.ITEM or not G.on then
      return nxt(layer, instance, item, ...)
    end
    G.dirty = SETTLE
    local header = type(item) == "number" and VRFW.ids.unsigned(item) or 0
    if G.headers[header] == nil then
      if G.drawn[instance] ~= nil then
        Undress(layer, instance)
      end
      return nxt(layer, instance, item, ...)
    end
    if not G.opened then
      G.opened, G.check, G.skip = true, true, true   -- the list the screen opened with is there now
    end
    local r = table.pack(nxt(layer, instance, item, ...))
    Dress(layer, instance, header)
    return table.unpack(r, 1, r.n)
  end)

  -- A new tab, filter, sort or search focuses the first row again: the first technique, not the header over it. Read at
  -- the next Step, once the list is built.
  on("OnChangeFocus", function(nxt, layer, ...)
    if G.on and (layer == K.ITEM or layer == K.TAB_BAR) then
      G.check, G.dirty = true, SETTLE
      G.skip = G.skip or layer == K.TAB_BAR
    end
    return nxt(layer, ...)
  end)

  -- The engine hides the row instances a shorter list does not use, with no script call; it calls this one every frame,
  -- so the instances are asked only in the passes after the list changed.
  VRFW.host.on(STEM, "OnListLayerAllUpdated", { id = ID .. "OnListLayerAllUpdated", phase = "after", create = true, fn = function()
    if G.dirty > 0 then
      G.dirty = G.dirty - 1
      for instance in pairs(G.drawn) do
        VRFW.paint.show(K.HEADER, instance, menu(C.IS_LAYER_VISIBLE, K.ITEM, instance) == true)
      end
    end
  end })

  -- The filter menu, the sort window or the game keyboard is open over the list.
  local function PopupOpen()
    return G.sort_open or menu(C.IS_EXIST_MENU_OBJECT, K.FILTER_MENU) == true or VRFW.host.command(C.KEYBOARD_BUSY) == true
  end

  -- The focused row changed: a header fills no card (the game only hides the card of an item that is no technique).
  local function ReadFocus()
    G.check = false
    if G.skip then
      G.skip = false
      VRFW.ability_list_groups.skip_header()
    end
    local group = VRFW.ability_list_groups.focused()
    if group ~= 0 and type(UpdateSkillDetailWindow) == "function" then
      UpdateSkillDetailWindow(0)
    end
    G.focused = group
  end

  local function Toggle()
    G.click = 0
    if PopupOpen() then
      Press.reset()
    elseif VRFW.ability_list_groups.toggle() then
      VRFW.host.command(C.SND_PLAY_SE, K.SOUND)
      G.dirty = SETTLE
      for instance, item in pairs(G.drawn) do
        Paint(instance, item)
      end
    end
  end

  -- frame-calls: a focus change is read once and keys are asked only in a frame with key news (VRFW.input_news); the
  -- list has no Accept of its own on this screen (the game calls no OnEnter), so Step reads it
  on("Step", function(nxt, ...)
    if G.on then
      if G.check then
        ReadFocus()
      end
      local keys = VRFW.input_news.keys_version()
      if keys ~= G.keys then
        G.keys = keys
        local enter, click = Press.pressed(K.ENTER), Press.pressed(K.CLICK)
        G.click = click and CLICK_FRAMES or G.click
        if enter and G.focused ~= 0 then
          Toggle()
        end
      end
      if G.click > 0 then
        G.click = G.click - 1
        local instance = G.focused ~= 0 and VRFW.focus.get(K.ITEM) or nil
        if instance ~= nil and menu(C.POINTER_ON_TOUCH, K.MENU, K.ITEM, instance, K.TOUCH) == true then
          Toggle()
        end
      end
    end
    if nxt ~= nil then
      return nxt(...)
    end
  end, true)

  on("OpenSortSubWindow", function(nxt, ...)
    G.sort_open = true
    return nxt(...)
  end)

  -- the Accept that closes the sort window or the filter is not one on the list
  on("CallBackSort", function(nxt, ...)
    G.sort_open = false
    Press.reset()
    return nxt(...)
  end)
  on("OnAfterReceiveFilterParam", function(nxt, ...)
    Press.reset()
    return nxt(...)
  end)

  on("OnBack", function(nxt, ...)
    Finish()
    return nxt(...)
  end)

  on("FinalizeMenu", function(nxt, ...)
    Finish()
    if nxt ~= nil then
      return nxt(...)
    end
  end, true)
end
