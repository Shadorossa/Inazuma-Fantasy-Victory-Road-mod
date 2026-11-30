-- (IRM.NewRun, OpenChild, Call, Int, Log, Message, C) are in scope
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.InaRogue = VictoryRoadDeluxe.InaRogue or {}
do
  local CO = {
    MENU = @crc:inarogue_coach_menu@,
    KEY = @crc:evt_rogue_coach@,             -- parameter: 1 picked, 0 back (9 = the screen never opened)
    LIST = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_COACH_LIST@,
    ITEMS = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_COACH_ITEMS@,
    REG_FIND = @crc:CMND_VRFW_REG_FIND@,       -- CMND_VRFW_REG_FIND ("item", key) -> id
    ADD_ITEM = @crc:CMND_ADD_ITEM_ONLY@,       -- CMND_ADD_ITEM_ONLY (item, n, window)
    MISSING = {@crc:VictoryRoadDeluxe.InaRogue.coach.missing@},   -- the screen inarogue_coach_menu is not installed
  }

  function VictoryRoadDeluxe.InaRogue.coach_give_start_items()
    local r = table.pack(Call(CO.ITEMS))
    if type(r[1]) ~= "number" or r[1] <= 0 then
      return 0
    end
    local given = 0
    for k = 0, r[1] - 1 do
      local key, id, n = r[2 + k * 3], r[3 + k * 3], r[4 + k * 3]
      if type(key) == "string" and key ~= "" then
        local got = Call(CO.REG_FIND, "item", key)
        if type(got) == "number" and got > 0 then
          id = got
        end
      end
      if type(id) == "number" and id > 0 then
        Call(CO.ADD_ITEM, id, Int(n), false)
        given = given + 1
      end
      Log("coach start item", tostring(key), tostring(id), "x", Int(n))
    end
    return given
  end

  if type(IRM.NewRun) == "function" then
    local prev = IRM.NewRun
    IRM.NewRun = function(...)
      local n, _, _, enabled = Call(CO.LIST, -1)
      if enabled == true and Int(n) > 0 then
        VRFW.param.clear(CO.KEY)
        VRFW.param.set(CO.KEY, 9)
        OpenChild(CO.MENU, T(CO.MISSING))
        local r = Int(VRFW.param.get(CO.KEY))
        VRFW.param.clear(CO.KEY)
        Log("coach selector result", r)
        if r == 0 then
          return
        end
      end
      return prev(...)
    end
  end

  if type(IRM.OpenMap) == "function" then
    local prev = IRM.OpenMap
    function IRM.OpenMap(...)
      VictoryRoadDeluxe.InaRogue.coach_give_start_items()
      return prev(...)
    end
  end
end
