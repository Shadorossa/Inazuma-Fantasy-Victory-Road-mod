-- VRFW.chronicle_rows: the rows of the Chronicle top menu a mod takes out (docs/framework/chronicle-top-menu.md).
-- The retail script keeps one table of rows for its two lists (the big rows, the small rows under them) and asks it by
-- list and place; here those questions skip the hidden rows, so the rows after one move up, with their text, picture,
-- notice, help line and destination.
if VRFW.chronicle_rows == nil then
  local BIG_LIST = VRFW.crc32("mainmenu90_11_chronicle_top_list_item_middle")
  local SMALL_LIST = VRFW.crc32("mainmenu90_12_list_item_small")
  local GET_LOCAL_POS = VRFW.commands.GET_LAYER_LOCAL_POS          -- (layer, instance) -> x, y, z
  local SET_LOCAL_POS = VRFW.commands.SET_LAYER_LOCAL_POS          -- (layer, x, y, z, instance)
  local BIG_ROW_PITCH = 108                 -- layout px between two big rows

  local hidden = {}                         -- [menu object crc] = true: the rows taken out, by the menu they open
  local retail_row, retail_count = GetLitItemInfo, GetNumUsedButtons

  -- the retail places of the rows of `layer` that stay, in order, from 0
  local function places(layer)
    local out = {}
    for place = 0, retail_count(layer) - 1 do
      local row = retail_row(layer, place)
      if type(row) == "table" and not hidden[row.menuObjectName] then out[#out + 1] = place end
    end
    return out
  end

  VRFW.host.wrap("GetLitItemInfo", function(row_of)
    return function(layer, index)
      local place = places(layer)[(tonumber(index) or -1) + 1]
      return place and row_of(layer, place) or nil
    end
  end, { id = "VRFW.chronicle_rows.GetLitItemInfo" })

  VRFW.host.wrap("GetNumUsedButtons", function()
    return function(layer)
      return #places(layer)
    end
  end, { id = "VRFW.chronicle_rows.GetNumUsedButtons" })

  -- The help line is asked by the place among the rows of both lists.
  VRFW.host.wrap("UpdateContentGuide", function(show_line)
    return function(index, ...)
      local big, small = places(BIG_LIST), places(SMALL_LIST)
      local place = big[index + 1]
      if place == nil and small[index - #big + 1] ~= nil then
        place = retail_count(BIG_LIST) + small[index - #big + 1]
      end
      if place ~= nil then return show_line(place, ...) end
    end
  end, { id = "VRFW.chronicle_rows.UpdateContentGuide" })

  local retail_position = {}                -- [instance] = { x, y, z } of the small list

  -- The small list goes up by the big rows taken out above it.
  local function close_gap(layer, instance)
    if layer ~= SMALL_LIST or type(instance) ~= "number" then return end
    local gone = retail_count(BIG_LIST) - #places(BIG_LIST)
    if gone == 0 then return end
    local position = retail_position[instance]
    if position == nil then
      local x, y, z = VRFW.host.menu_command(GET_LOCAL_POS, layer, instance)
      if type(x) ~= "number" or type(y) ~= "number" then return end
      position = { x, y, type(z) == "number" and z or 0 }
      retail_position[instance] = position
    end
    VRFW.host.menu_command(SET_LOCAL_POS, layer, position[1], position[2] + gone * BIG_ROW_PITCH, position[3], instance)
  end

  for _, point in ipairs({ "OnSetupLayer", "OnOpenLayer" }) do
    VRFW.host.wrap(point, function(retail)
      return function(layer, instance, ...)
        local results = table.pack(retail(layer, instance, ...))
        close_gap(layer, instance)
        return table.unpack(results, 1, results.n)
      end
    end, { id = "VRFW.chronicle_rows." .. point })
  end

  VRFW.chronicle_rows = {}

  --- VRFW.chronicle_rows.hide(menu, ...): takes out the rows that open the game's menus `menu`, ... (their object
  --- names: "help_menu"). Call it at load, in a patch of chronicle_mode_top_menu.
  function VRFW.chronicle_rows.hide(...)
    for _, menu in ipairs({ ... }) do hidden[VRFW.crc32(menu)] = true end
  end
end
