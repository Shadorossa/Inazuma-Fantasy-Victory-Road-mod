-- ===== EVT victoryroaddeluxe_player_page item card list BEGIN =====
-- The item picker of the equipment screen: tells the screen's item card which item is hovered and its L2 / R2.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.item_card_list = VictoryRoadDeluxe.item_card_list or {EVENT = "VictoryRoadDeluxe.ItemCardHover",
  PAGE_EVENT = "VictoryRoadDeluxe.ItemCardPage", STEM = "equip_menu_list",
  MENU_EXISTS = @crc:CMND_IS_EXIST_MENU@, POPUPS = {@crc:item_filter_menu@, @crc:sub_window@},
  CTRLS = {@crc:MENU_CTRL@, @crc:MENU_CTRL_WITH_ANALOG_MOVE_FOCUS@},
  KEY_BACK = @crc:CMD_FUNCL2@, KEY_FORWARD = @crc:CMD_FUNCR2@}

;(function()
  local L = VictoryRoadDeluxe.item_card_list

  -- The picker's loader.log lines (VRFW.logger).
  local Log = VRFW.logger.new("VictoryRoadDeluxe")

  -- Sends the hovered item (0 = none, -1 = the picker closed) to the screen's item card.
  function L.tell(item)
    L.hover = item
    if type(VRFW.menu_event) == "table" then
      VRFW.menu_event.emit(L.EVENT, item)
    end
    if item ~= L.last then
      L.last = item
      Log("item card picker hover", tostring(item))
    end
  end

  -- True while menu input `key` is on (asked only in a frame with input news, VRFW.input_news.down).
  function L.pressed(key)
    return VRFW.input_news.down(key, L.CTRLS)
  end

  -- The frame's L2 / R2 while an item is hovered, unless one of the picker's windows is over it.
  function L.page_input()
    if L.hover == nil or L.hover <= 0 then
      return
    end
    local dir = (L.pressed(L.KEY_BACK) and -1) or (L.pressed(L.KEY_FORWARD) and 1) or 0
    if dir == 0 then
      return
    end
    for _, menu in ipairs(L.POPUPS) do
      if VRFW.menu.presence.ask(L.MENU_EXISTS, menu) then
        return
      end
    end
    if type(VRFW.menu_event) == "table" then
      VRFW.menu_event.emit(L.PAGE_EVENT, dir)
    end
  end

  if not L.wrapped then
    L.wrapped = true
    -- frame-calls: reads the L2 / R2 keys only while an item is hovered and only in a frame with input news; the popup checks and the page event run only on a press
    local function after(point, fn)
      VRFW.host.on(L.STEM, point, {id = "VictoryRoadDeluxe.item_card_list_" .. point, phase = "after", fn = fn})
    end
    after("PreStep", function()
      L.page_input()
    end)
    after("SetupEquipInfoWindow", function(_, item)
      L.tell(type(item) == "number" and item or 0)
    end)
    after("EquipItem", function(r)
      if type(r[1]) == "boolean" and L.hover ~= nil and L.hover > 0 then
        L.tell(L.hover)
      end
    end)
    after("SetVisibleEquipInfoWindow", function(_, on)
      if on ~= true then
        L.tell(0)
      end
    end)
    after("OnBack", function()
      L.tell(-1)
      L.last = nil
    end)
  end
end)()
-- ===== EVT victoryroaddeluxe_player_page item card list END =====
