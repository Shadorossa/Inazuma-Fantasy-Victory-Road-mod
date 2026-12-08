-- TrainingField: the retail Start menu of the Chronicle map, opened by the field with two rows: the team and leave the field.
-- The same menu is Start of the walkable Training Field (Features/FieldModes/training_field_walk.toml): there its leave row
-- runs the way back to the Chronicle board (VictoryRoadDeluxe.TrainingWalkLeave, Modes/SouthCirrus/TrainingField/Patches/all)
-- in this menu's frames; the menu stays open under the fade until the reset.
if type(VRFW.host) == "table" and type(VRFW.host.on) == "function" then
  local STEM, ID = "kizuna_town_mainmenu", "VictoryRoadDeluxe.TrainingField.pause_menu."
  local MENU, LIST_LAYER, GUIDE_LAYER = VRFW.name_ids.kizuna_town_mainmenu, VRFW.name_ids.mainmenu90_12_kizuna_station_top_list_item_small, VRFW.name_ids.mainmenu90_05_content_guide_line01
  local GUIDE_TEXT, CLOSE_MENU, IS_MENU = VRFW.name_ids._text_guide01, VRFW.commands.CLOSE_MENU_OBJECT, VRFW.commands.IS_EXIST_MENU_OBJECT
  local TEAM_ROW, LEAVE_ROW, LEAVE_INDEX = 2, 0, 1   -- rows of the retail table; the leave row is the second one shown
  local ORDER = { TEAM_ROW, LEAVE_ROW }
  local LEAVE_LABEL = VRFW.crc32("VictoryRoadDeluxe.TrainingFieldPauseLeave")
  local LEAVE_GUIDE = VRFW.crc32("VictoryRoadDeluxe.TrainingFieldPauseLeaveGuide")
  -- The two texture numbers are the crcs of the names icon_list_s22_on and icon_list_s22_off.
  local LEAVE_INFO = { buttonTextName = LEAVE_LABEL, explanationTextName = LEAVE_GUIDE, menuObjectName = 0,
    listItemOnTextureName = 1528753058, listItemOffTextureName = 2257157575 }

  local leaving = nil   -- the walk's way back to the board, resumed in Step

  local function OverWalk()
    local L = VictoryRoadDeluxe ~= nil and VictoryRoadDeluxe.TrainingWalkLeave or nil
    return type(L) == "table" and L.walking() == true
  end

  local function OverField()
    return funcLuaMenuCommand(IS_MENU, VRFW.crc32("training_field_menu")) == true or OverWalk()
  end

  local function hook(point, fn)
    VRFW.host.on(STEM, point, { id = ID .. point, phase = "around", fn = fn })
  end

  hook("GetListItemListOrderTable", function(nxt, ...)
    if OverField() then return ORDER end
    return nxt(...)
  end)

  hook("GetListItemInfo", function(nxt, layer, index)
    if OverField() and index == LEAVE_INDEX then return LEAVE_INFO end
    return nxt(layer, index)
  end)

  hook("UpdateContentGuide", function(nxt, index)
    if OverField() and index == LEAVE_INDEX then
      local text = VRFW.host.text(LEAVE_GUIDE)
      funcLuaMenuCommand(VRFW.commands.SET_MENU_TEXT_STRING, GUIDE_LAYER, GUIDE_TEXT, text, 0)
      return
    end
    return nxt(index)
  end)

  hook("OnDecideFocus", function(nxt, layer, index)
    if OverField() and layer == LIST_LAYER and index == LEAVE_INDEX then
      if OverWalk() then
        if leaving == nil then
          leaving = coroutine.create(function() VictoryRoadDeluxe.TrainingWalkLeave.run("the pause menu's leave row") end)
        end
        return
      end
      VRFW.menu_event.emit("VictoryRoadDeluxe.TrainingFieldPauseLeave")
      funcLuaCommand(CLOSE_MENU, MENU)
      return
    end
    return nxt(layer, index)
  end)

  VRFW.host.on(STEM, "Step", { id = ID .. "leave", phase = "after", fn = function()
    if leaving == nil or coroutine.status(leaving) == "dead" then return end
    local ok, err = coroutine.resume(leaving)
    if not ok then
      VRFW.logger.new("TrainingField").warn("pause menu: the way back to the board failed:", tostring(err))
      leaving = nil
    end
  end })

  VRFW.host.on(STEM, "FinalizeMenu", { id = ID .. "closed", phase = "after", fn = function()
    if type(VRFW.menu_event) == "table" and type(VRFW.menu_event.emit) == "function" then
      VRFW.menu_event.emit("VictoryRoadDeluxe.TrainingFieldMainMenuClosed")
    end
  end })
end
