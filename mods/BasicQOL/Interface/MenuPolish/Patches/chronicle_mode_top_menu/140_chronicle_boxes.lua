-- BasicQOL Chronicle boxes (Interface/MenuPolish/chronicle_boxes.toml): the team, items, shop and options rows of the Chronicle top
-- menu are four square icon boxes; the small list keeps the other rows, and its retail answers are remapped to them.
BasicQOL = BasicQOL or {}
if BasicQOL.chronicle_boxes == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local B = {
    LAYER = crc32("basicqol_chr_box"),
    NOTICE = crc32("basicqol_chr_box_notice"),
    UP_FUNCTION = crc32("basicqol_chr_box_up"),
    ATLAS = crc32("#/menu/100_mainmenu/mainmenu90/better_ui_chr_box/better_ui_chr_box.g4tx"),
    SMALL = VRFW.chronicle_top.SMALL_LIST,
    MIDDLE = crc32("mainmenu90_11_chronicle_top_list_item_middle"),
    GUIDE = crc32("mainmenu90_05_content_guide_line01"),
    GUIDE_NODE = crc32("_text_guide01"),
    GUIDE_FORMAT = crc32("basicqol_chronicle_box_guide"),
    CURSOR = crc32("cursor"),
    ACTIVE = crc32("Active"),
    BUTTON = crc32("button"),
    LEAVE_SOUND = crc32("sy0005"),
    TEXT_ON = crc32("_text_list01_on"),
    TEXT_OFF = crc32("_text_list01_off"),
    ICON_ON = crc32("list_icon_dmy_s01_on"),
    ICON_OK = crc32("list_icon_dmy_s01_ok"),
    ICON_OFF = crc32("list_icon_dmy_s01_off"),
    -- The attach name of the "!" in the box object (no known name).
    NEW_ICON = 1108398278,
    -- (shop) -> true when the shop has goods the player has not seen.
    SHOP_NEW = 1862518458,
    -- The Chronicle shop.
    CHRONICLE_SHOP = 1314944986,
    -- The menus of the four boxes, in box order.
    MENUS = { crc32("soccer_team_dock_menu"), crc32("item_menu_soccer"), crc32("shop_menu"), crc32("setting_top_menu") },
    TEAM_BOX = 0,
    ITEMS_BOX = 1,
    SHOP_BOX = 2,
    -- The inventory question (category, kind) whose answer is the items row's "!".
    ITEMS_NEW = 18,
    focus = 0, prev = 0, map = nil,
  }
  B.COUNT = #B.MENUS
  BasicQOL.chronicle_boxes = B
  -- The rows under the big rows live on the boxes' layer: other mods ask VRFW.chronicle_top.lower_rows().
  VRFW.chronicle_top.set_lower_rows(B.LAYER)
  local log = VRFW.logger.new("BasicQOL chronicle_boxes")
  local retail = {}

  -- The small list's entries split into the boxes (box k -> entry) and the rows that stay (row -> entry).
  local function map()
    if B.map ~= nil then
      return B.map
    end
    local box, rows = {}, {}
    for i = 0, retail.count(B.SMALL) - 1 do
      local info = retail.info(B.SMALL, i)
      local k = nil
      for b, menu in ipairs(B.MENUS) do
        if info ~= nil and info.menuObjectName == menu then
          k = b - 1
        end
      end
      if k ~= nil then
        box[k] = i
      else
        rows[#rows + 1] = i
      end
    end
    B.map = { box = box, rows = rows, middle = retail.count(B.MIDDLE) }
    log("map rows", #rows, "boxes", box[0], box[1], box[2], box[3])
    return B.map
  end

  -- True when the menu was built with the boxes (the small list holds only the rows that stay).
  local function active()
    return VRFW.host.menu_command(C.GET_CREATE_LAYER_NUM, B.SMALL) == #map().rows
  end

  -- The retail list entry of box k.
  local function box_info(k)
    local o = map().box[k]
    return o ~= nil and retail.info(B.SMALL, o) or nil
  end

  -- The help line: the box's label and its description.
  local function guide(k)
    local info = box_info(k)
    if info == nil then
      return
    end
    local label = VRFW.host.command(C.TEXT_GET, info.buttonTextName) or ""
    local text = VRFW.host.command(C.TEXT_GET, info.explanationTextName) or ""
    local format = VRFW.host.command(C.TEXT_GET, B.GUIDE_FORMAT)
    if type(format) ~= "string" then
      log("text basicqol_chronicle_box_guide missing: no help line")
      return
    end
    local line = format:gsub("{1}", function() return label end):gsub("{2}", function() return text end)
    VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, B.GUIDE, B.GUIDE_NODE, line, 0)
  end

  -- Sets box `a2` up with its row's icons; answers 1 for an instance past the boxes.
  local function setup(a1, a2)
    if a2 == 0 then
      VRFW.host.menu_command(C.FOCUS_COUNT, a1, B.COUNT)
    end
    local info = box_info(a2)
    if a2 >= B.COUNT or info == nil then
      VRFW.host.menu_command(C.SET_LAYER_VISIBLE, a1, a2, false)
      VRFW.host.menu_command(C.SET_LAYER_ATTACH_LOCATOR_TRACE, a1, a2, B.CURSOR, false)
      return 1
    end
    VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, a1, B.TEXT_ON, "", a2)
    VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, a1, B.TEXT_OFF, "", a2)
    VRFW.host.menu_command(C.SET_SPRITE, a1, B.ATLAS, info.listItemOnTextureName, B.ICON_ON, 0, a2)
    VRFW.host.menu_command(C.SET_SPRITE, a1, B.ATLAS, info.listItemOnTextureName, B.ICON_OK, 0, a2)
    VRFW.host.menu_command(C.SET_SPRITE, a1, B.ATLAS, info.listItemOffTextureName, B.ICON_OFF, 0, a2)
    VRFW.host.menu_command(C.SET_LAYER_ATTACH_LOCATOR_TRACE, a1, a2, B.CURSOR, false)
    VRFW.host.menu_command(C.SET_LAYER_ATTACH_LOCATOR_TRACE, a1, a2, B.NEW_ICON, true)
    return nil
  end

  -- True for an answer the retail rows read as set (anything but nil and false).
  local function set(v)
    return v ~= nil and v ~= false
  end

  -- The blue "!" of box k, as the retail rows show it.
  local function notice(k)
    local on = false
    if box_info(k) ~= nil then
      if k == B.TEAM_BOX then
        on = type(SearchHaveNewItemForTeamdockAbilityList) == "function" and set(SearchHaveNewItemForTeamdockAbilityList())
        if not on then
          local _, spirit = VRFW.host.command(C.GET_SPIRIT_INFO, 0, 0)
          on = set(spirit)
        end
      elseif k == B.ITEMS_BOX then
        on = set(VRFW.host.command(C.GET_INVENTORY_INFO, 0, B.ITEMS_NEW))
      elseif k == B.SHOP_BOX then
        on = set(VRFW.host.menu_command(B.SHOP_NEW, B.CHRONICLE_SHOP))
      end
    end
    VRFW.host.menu_command(C.SET_LAYER_VISIBLE, B.NOTICE, k, on)
  end

  -- Moves the focus look and the help line to box `ret`.
  local function focus(a1, ret)
    VRFW.host.menu_command(C.FOCUS_SET, a1, ret, true)
    if B.prev ~= ret then
      VRFW.host.menu_command(C.PLAY_ANIME_TYPE, a1, B.prev, B.ACTIVE, 2, B.BUTTON)
      VRFW.host.menu_command(C.SET_LAYER_ATTACH_LOCATOR_TRACE, a1, B.prev, B.CURSOR, false)
    end
    VRFW.host.menu_command(C.PLAY_ANIME_TYPE, a1, ret, B.ACTIVE, 0, B.BUTTON)
    VRFW.host.menu_command(C.SET_LAYER_ATTACH_LOCATOR_TRACE, a1, ret, B.CURSOR, true)
    VRFW.host.menu_command(C.SET_CURSOR_LOCATOR, a1, B.CURSOR, ret, B.COUNT)
    B.prev, B.focus = ret, ret
    guide(ret)
  end

  -- Leaves the boxes upward to the last middle row through the retail ChangeFocusToNextLayer.
  local function leave()
    local i = VRFW.host.menu_command(C.FOCUS_INDEX, B.LAYER)
    if type(i) ~= "number" or i < 0 or i >= B.COUNT then
      i = B.focus
    end
    B.focus = i
    ChangeFocusToNextLayer(B.LAYER, i, B.MIDDLE, map().middle - 1)
    VRFW.host.command(C.SND_PLAY_SE, B.LEAVE_SOUND)
  end

  -- Opens the menu of box `a2` the way the retail rows do.
  local function decide(a1, a2)
    local info = box_info(a2)
    if info == nil then
      return
    end
    B.focus = a2
    log("decide box", a2, "menu", info.menuObjectName)
    VRFW.tutorial_focus.clear()
    WaitExecOtherMenu(info.menuObjectName, a1, info.mainMenuType, info.isAutoSaveEnabled)
    -- WaitExecOtherMenu gives the focus back to the last list row: the other boxes lose it again.
    for i = 0, B.COUNT - 1 do
      if i ~= a2 then
        VRFW.host.menu_command(C.FOCUS_SET, a1, i, false)
        VRFW.host.menu_command(C.SET_LAYER_ATTACH_LOCATOR_TRACE, a1, i, B.CURSOR, false)
      end
    end
    B.prev = a2
    focus(a1, a2)
  end

  VRFW.host.wrap("GetLitItemInfo", function(original)
    retail.info = original
    return function(a1, a2)
      if a1 == B.SMALL and active() then
        local o = map().rows[a2 + 1]
        return o ~= nil and original(a1, o) or nil
      end
      return original(a1, a2)
    end
  end, { id = "BasicQOL.chronicle_boxes.GetLitItemInfo" })

  VRFW.host.wrap("GetNumUsedButtons", function(original)
    retail.count = original
    return function(a1)
      if a1 == B.SMALL and active() then
        return #map().rows
      end
      return original(a1)
    end
  end, { id = "BasicQOL.chronicle_boxes.GetNumUsedButtons" })

  VRFW.host.wrap("UpdateContentGuide", function(original)
    return function(a1)
      if active() then
        local m = map()
        local o = a1 >= m.middle and m.rows[a1 - m.middle + 1] or nil
        if o ~= nil then
          return original(m.middle + o)
        end
      end
      return original(a1)
    end
  end, { id = "BasicQOL.chronicle_boxes.UpdateContentGuide" })

  VRFW.host.wrap("OnSetupLayer", function(original)
    return function(a1, a2)
      if a1 == B.LAYER and active() then
        local r = setup(a1, a2)
        original(a1, a2)
        return r
      end
      if a1 == B.NOTICE and active() then
        VRFW.host.menu_command(C.SET_LAYER_VISIBLE, a1, a2, false)
      end
      return original(a1, a2)
    end
  end, { id = "BasicQOL.chronicle_boxes.OnSetupLayer" })

  VRFW.host.wrap("OnOpenLayer", function(original)
    return function(a1, a2)
      local r = table.pack(original(a1, a2))
      if a1 == B.LAYER and a2 < B.COUNT and active() then
        notice(a2)
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "BasicQOL.chronicle_boxes.OnOpenLayer" })

  VRFW.host.wrap("OnChangeFocus", function(original)
    return function(a1, a2)
      if a1 == B.LAYER and active() then
        if VRFW.host.menu_command(C.IS_CTRL_FOCUS_ACTIVE, a1) ~= true then
          return
        end
        local ret = VRFW.host.menu_command(C.FOCUS_INDEX, a1)
        if type(ret) == "number" and ret >= 0 and ret < B.COUNT then
          focus(a1, ret)
        end
        return
      end
      return original(a1, a2)
    end
  end, { id = "BasicQOL.chronicle_boxes.OnChangeFocus" })

  VRFW.host.wrap("OnDecideFocus", function(original)
    return function(a1, a2)
      if a1 == B.LAYER and active() then
        return decide(a1, a2)
      end
      return original(a1, a2)
    end
  end, { id = "BasicQOL.chronicle_boxes.OnDecideFocus" })

  VRFW.host.wrap("OnFunction", function(original)
    return function(a1, a2)
      if a1 == B.UP_FUNCTION and active() then
        return leave()
      end
      return original(a1, a2)
    end
  end, { id = "BasicQOL.chronicle_boxes.OnFunction" })
end
