-- The Chronicle top menu: no «Universo del jugador» row while the gacha is closed. The row is the last big one, so the
-- list is one shorter, the row cannot be entered and the layers under it move up by one row.
if VRFW.host ~= nil and type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe.players_universe_closed ~= nil then
  local MIDDLE_LIST = VRFW.crc32("mainmenu90_11_chronicle_top_list_item_middle")
  local SMALL_LIST = VRFW.crc32("mainmenu90_12_list_item_small")
  local UNIVERSE_MENU = VRFW.crc32("players_universe_menu")
  local GET_LOCAL_POS = VRFW.commands.GET_LAYER_LOCAL_POS          -- (layer, instance) -> x, y, z
  local SET_LOCAL_POS = VRFW.commands.SET_LAYER_LOCAL_POS          -- (layer, x, y, z, instance)
  local ROW_PITCH = 108                     -- layout px between two big rows
  local closed = VictoryRoadDeluxe.players_universe_closed

  local function is_universe_row(layer, index)
    local ok, info = pcall(GetLitItemInfo, layer, index)
    return ok and type(info) == "table" and info.menuObjectName == UNIVERSE_MENU
  end

  VRFW.host.wrap("GetNumUsedButtons", function(count_rows)
    return function(layer, ...)
      local count = count_rows(layer, ...)
      if layer == MIDDLE_LIST and type(count) == "number" and count > 1 and closed() and is_universe_row(layer, count - 1) then
        return count - 1
      end
      return count
    end
  end, { id = "VictoryRoadDeluxe.players_universe_row.GetNumUsedButtons" })

  VRFW.host.wrap("OnDecideFocus", function(decide_focus)
    return function(layer, index, ...)
      if (layer == MIDDLE_LIST or layer == SMALL_LIST) and closed() and is_universe_row(layer, index) then
        return
      end
      return decide_focus(layer, index, ...)
    end
  end, { id = "VictoryRoadDeluxe.players_universe_row.OnDecideFocus" })

  VRFW.host.wrap("OnEnter", function(enter)
    return function(layer, index, ...)
      if layer == MIDDLE_LIST and closed() and is_universe_row(layer, index) then
        return
      end
      return enter(layer, index, ...)
    end
  end, { id = "VictoryRoadDeluxe.players_universe_row.OnEnter" })

  -- A reserved Players Universe event would open the gacha by itself.
  VRFW.host.wrap("IsReservedPlayersUniverseEvent", function(is_reserved)
    return function(...)
      if closed() then
        return false
      end
      return is_reserved(...)
    end
  end, { id = "VictoryRoadDeluxe.players_universe_row.IsReservedPlayersUniverseEvent" })

  -- Basic QOL's Chronicle boxes, read when a layer opens because its patch may run after this one.
  local function chronicle_boxes()
    return type(BasicQOL) == "table" and BasicQOL.chronicle_boxes or nil
  end

  -- The boxes under the big rows move up; without them the retail small list does.
  local function moves_up(layer)
    local boxes = chronicle_boxes()
    if boxes ~= nil then
      return layer == boxes.LAYER
    end
    return layer == SMALL_LIST
  end

  local retail_position = {}                -- layer .. ":" .. instance -> {x, y, z}

  local function close_gap(layer, instance)
    if type(instance) ~= "number" or not moves_up(layer) or not closed() then
      return
    end
    local key = layer .. ":" .. instance
    local position = retail_position[key]
    if position == nil then
      local x, y, z = VRFW.host.menu_command(GET_LOCAL_POS, layer, instance)
      if type(x) ~= "number" or type(y) ~= "number" then
        return
      end
      position = {x, y, type(z) == "number" and z or 0}
      retail_position[key] = position
    end
    VRFW.host.menu_command(SET_LOCAL_POS, layer, position[1], position[2] + ROW_PITCH, position[3], instance)
  end

  for _, point in ipairs({"OnSetupLayer", "OnOpenLayer"}) do
    VRFW.host.wrap(point, function(retail)
      return function(layer, instance, ...)
        local results = table.pack(retail(layer, instance, ...))
        close_gap(layer, instance)
        return table.unpack(results, 1, results.n)
      end
    end, { id = "VictoryRoadDeluxe.players_universe_row." .. point })
  end
end
