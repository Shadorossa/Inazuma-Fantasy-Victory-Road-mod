-- soccer_formation_menu_inc (position -> member of team (dock, n31)): the open player plate follows the dock's team kind.
-- The dock sends menu event VictoryRoadDeluxe.plate_kind (kind, dock) when its team kind changes (graft pachanga_dock).
do
  local log

  local function plate_kind(kind, dock)
    if type(OnInitFormationCommon) ~= "function" or type(dock) ~= "number" then
      return
    end
    local got, fid = VRFW.host.command(@crc:CMND_GET_TEAM_SET_INFO@, dock, kind == 1 and 1 or 0, 4)
    local r = table.pack(pcall(OnInitFormationCommon, got and fid or nil, nil, dock, nil, nil, nil, kind == 1))
    -- OnInitFormationCommon(..., false) does not put back the starters count / field height of the 11v11 mode
    if kind ~= 1 and type(UpdateFormationReducedDrawingIconPos) == "function" then
      VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_FRIENDLIES_UPVAL@, UpdateFormationReducedDrawingIconPos, 5, 11, 40, 94)
    end
    log = log or VRFW.logger.new("VictoryRoadDeluxe friendly_plate")
    log("team kind", kind, "dock", dock, tostring(r[1]), tostring(r[2]))
  end

  VRFW.host.on("personal_plate_menu", "OnInit", {id = "VictoryRoadDeluxe.friendly_plate_kind", phase = "after", fn = function()
    VRFW.menu_event.on("VictoryRoadDeluxe.plate_kind", @crc:personal_plate_menu@, "VictoryRoadDeluxe.friendly_plate", plate_kind)
  end})
end
