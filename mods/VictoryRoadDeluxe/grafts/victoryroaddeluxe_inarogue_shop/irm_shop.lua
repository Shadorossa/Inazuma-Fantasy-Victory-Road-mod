-- menu's top-level locals (OpenChild, RequestSave, SL) are in scope.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.InaRogue = VictoryRoadDeluxe.InaRogue or {}
do
  local SH = {
    MENU = @crc:inarogue_shop_menu@,
    MISSING = {@crc:VictoryRoadDeluxe.InaRogue.shop.missing@},   -- the screen inarogue_shop_menu is not installed
    POINTS = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_POINTS@,
    GIVEN = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_POINTS_GIVEN@,
    REG_FIND = @crc:CMND_VRFW_REG_FIND@,        -- CMND_VRFW_REG_FIND ("item", key) -> id
    ITEM_NUM = @crc:CMND_GET_ITEM_NUM@,        -- CMND_GET_ITEM_NUM (item, false)
    ADD_ITEM = @crc:CMND_ADD_ITEM_ONLY@,        -- CMND_ADD_ITEM_ONLY (item, n, window)
  }
  function VictoryRoadDeluxe.InaRogue.rewards_flush(why)
    local pending, _, _, _, key, guess, _, active = Call(SH.POINTS)
    if type(pending) ~= "number" or pending <= 0 or active ~= true then
      return 0
    end
    local id = Call(SH.REG_FIND, "item", key)
    if type(id) ~= "number" or id <= 0 then
      id = guess
    end
    if type(id) ~= "number" or id <= 0 then
      return 0
    end
    local before = tonumber(Call(SH.ITEM_NUM, id, false)) or 0
    Call(SH.ADD_ITEM, id, pending, false)
    local added = math.max(0, (tonumber(Call(SH.ITEM_NUM, id, false)) or 0) - before)
    if added > 0 then
      Call(SH.GIVEN, added)
      if type(RequestSave) == "function" then
        RequestSave("rogue points")
      end
    end
    Log("rogue points", why, "pending", pending, "added", added)
    return added
  end

  VictoryRoadDeluxe.InaRogue.shop_extra = VictoryRoadDeluxe.InaRogue.shop_extra or {}
  VictoryRoadDeluxe.InaRogue.shop_extra.shop = {
    text = function() return T(SHOP_LABEL) end,
    open = function()
      if type(SL) == "table" and not SL.rogue and type(IRM.EnterRogue) == "function" then
        IRM.EnterRogue()
        return
      end
      VictoryRoadDeluxe.InaRogue.rewards_flush("shop")
      if type(OpenChild) == "function" then
        OpenChild(SH.MENU, T(SH.MISSING))
      else
        funcLuaCommand(@crc:CMND_OPEN_MENU_OBJECT@, SH.MENU)
      end
    end,
  }

  if type(IRM.OpenMap) == "function" then
    local prev = IRM.OpenMap
    function IRM.OpenMap(...)
      VictoryRoadDeluxe.InaRogue.rewards_flush("map")
      return prev(...)
    end
  end
  if type(IRM.AfterMatch) == "function" then
    local prev = IRM.AfterMatch
    function IRM.AfterMatch(...)
      local r = table.pack(prev(...))
      VictoryRoadDeluxe.InaRogue.rewards_flush("after match")
      return table.unpack(r, 1, r.n)
    end
  end
end
