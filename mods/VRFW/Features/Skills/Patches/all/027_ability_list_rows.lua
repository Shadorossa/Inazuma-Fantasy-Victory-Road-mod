-- lua_patch.scope: lazy
-- menu_engine: the look of the move list's rows (layer team08_02_ability_list_item), VRFW.ability_list_rows
-- (docs/framework/ability-list-locked.md): a row greyed as a move that is not available, and its two counts (the «E»
-- box and the bag box) hidden. Used by the skill board's pickers, the locked rows, the unlimited copies and the synergy
-- list, whose rows have the same nodes (docs/framework/synergy.md §10).
if VRFW.ability_list_rows == nil then
  local C = VRFW.commands
  local K = {
    COUNT_PRIMS = {VRFW.name_ids.num_equip01, VRFW.name_ids.num_have01},
    NAME_TEXTS = {VRFW.name_ids._text_list01_on, VRFW.name_ids._text_list01_off},
    GREY_MATERIAL = VRFW.crc32("gray_out"),
    -- each count: its locator, the meshes of its box (the focus animation shows them again) and its number. Never the
    -- number's placeholder `_num_have_dmy01`: the game keeps it hidden, and shown it draws a white block.
    COUNTS = {
      worn = { locator = VRFW.crc32("_pos_equip01"), number = 3974820126 --[[num_equip01]],
        meshes = {VRFW.crc32("_base_equip01"), VRFW.crc32("_gtxt_equip01")} },
      bag = { locator = 3426045766 --[[_pos_have01]], number = 3334923667 --[[num_have01]],
        meshes = {VRFW.name_ids._base_have01, VRFW.name_ids._icon_have01} },
    },
    -- what a caller hides -> the counts it covers
    HIDES = { bag = {"bag"}, all = {"bag", "worn"} },
  }
  --- Advanced: The look of the move list's rows: greyed, and without counts.
  local Rows = { drawn = {} }   -- drawn: [layer][instance] = { shaded, why = [id] = "bag"/"all", hidden = [count] = true }
  VRFW.ability_list_rows = Rows

  local function menu(command, ...)
    return VRFW.host.menu_command(command, ...)
  end

  local function row_of(layer, instance)
    local rows = Rows.drawn[layer]
    if rows == nil then
      rows = {}
      Rows.drawn[layer] = rows
    end
    local row = rows[instance]
    if row == nil then
      row = { shaded = false, why = {}, hidden = {} }
      rows[instance] = row
    end
    return row
  end

  local function show_count(layer, instance, name, shown)
    local count = K.COUNTS[name]
    menu(C.NODE_VISIBLE, layer, count.locator, shown, instance)
    for _, mesh in ipairs(count.meshes) do
      menu(C.SET_MESH_VISIBLE, layer, mesh, shown, instance)
    end
    menu(C.PRIM_VISIBLE, layer, instance, count.number, shown)
  end

  --- Advanced: VRFW.ability_list_rows.shade(layer, instance, on): greys a drawn row the way the game's board list greys
  --- a move that is not available, or gives a greyed row its own look back. Call after the game draws the row.
  function Rows.shade(layer, instance, on)
    local row = row_of(layer, instance)
    if not on and not row.shaded then return end
    row.shaded = on == true
    local shade = on and VRFW.skill_board_lock.GREY or 1
    for _, prim in ipairs(K.COUNT_PRIMS) do
      local r, g, b = menu(C.BASE_PRIM_COLOR, layer, instance, prim)
      if r ~= nil then
        menu(C.SET_PRIM_COLOR, layer, instance, prim, r * shade, g * shade, b * shade)
      end
    end
    for _, node in ipairs(K.NAME_TEXTS) do
      menu(C.TEXT_SHADE, layer, instance, node, 1 - shade)
    end
    menu(C.MATERIAL_COLOR, layer, instance, K.GREY_MATERIAL, shade, shade, shade)
  end

  --- Advanced: VRFW.ability_list_rows.hide_counts(layer, instance, id, what): caller `id` hides the row's counts ("bag"
  --- = the bag box, "all" = both) or no longer does (nil). A count shows again once no caller hides it, whatever the
  --- order they run in. Call each time the row is drawn (instances are reused).
  function Rows.hide_counts(layer, instance, id, what)
    local row = row_of(layer, instance)
    row.why[id] = what
    for name in pairs(K.COUNTS) do
      local hide = false
      for _, why in pairs(row.why) do
        for _, covered in ipairs(K.HIDES[why]) do
          hide = hide or covered == name
        end
      end
      if hide or row.hidden[name] then
        show_count(layer, instance, name, not hide)
      end
      row.hidden[name] = hide or nil
    end
  end

  --- Advanced: VRFW.ability_list_rows.hide_again(layer): hides again every count hidden on the layer's rows (a focus
  --- change's animation shows the boxes).
  function Rows.hide_again(layer)
    for instance, row in pairs(Rows.drawn[layer] or {}) do
      for name in pairs(row.hidden) do
        show_count(layer, instance, name, false)
      end
    end
  end
end
