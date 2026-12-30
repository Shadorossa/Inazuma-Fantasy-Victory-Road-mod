-- Character bank opened to plan a slot («Plan team»): the list also shows every character not owned, faded
-- (Features/MissingPlayers); A on an owned card places it in the slot, A on a faded one plans it there.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if VRFW.host ~= nil and BasicQOL.missing_players ~= nil and BasicQOL.team_planner.B == nil then
  local TP = BasicQOL.team_planner
  local Missing = BasicQOL.missing_players
  local Crc = VRFW.crc32
  local B = {
    screen = "chara_bank_menu",
    LIST = Crc("team14_01_chara_bank_list"),
    BACK = Crc("back"),                          -- OnFunction: back (the bank closes)
    LIST_MODE = "n18",                           -- the bank's retail local: 0 while the list takes A
  }
  TP.B = B

  -- A on the focused card of the list.
  local function pick()
    local h = TP.ask("GetSelectedCharaStHdlInList") or 0
    local viewed = TP.viewed_squad(B.screen)
    local set, ty, slot = type(viewed) == "number" and viewed or B.set, B.ty, B.slot
    if TP.occupant(set, ty, slot) ~= 0 then
      TP.log("plan bank: squad", set, ty, "slot", slot, "is no longer empty")
      TP.snd(TP.SY_ERROR)
      return
    end
    if h ~= 0 then
      if TP.in_team(h, set) or not TP.place(set, ty, slot, h) then
        TP.snd(TP.SY_ERROR)
        return
      end
      TP.set_plan(set, ty, slot, 0)
      TP.log("plan bank: squad", set, ty, "slot", slot, "owned card", h, "placed")
    else
      local param = Missing.focused()
      if param == 0 or not TP.set_plan(set, ty, slot, param) then
        TP.snd(TP.SY_ERROR)
        return
      end
      TP.log("plan bank: squad", set, ty, "slot", slot, "planned", param)
    end
    TP.snd(TP.SY_OK)
    if TP.retail("OnFunction") ~= nil then OnFunction(B.BACK) end
  end

  -- Takes the request the team dock left: true when this bank plans a slot.
  function Missing.opened_to_plan()
    local set, ty, slot = TP.plan_decode(VRFW.param.take(TP.KEY_PLAN))
    if set == nil then return false end
    B.set, B.ty, B.slot = set, ty, slot
    TP.log("plan bank: squad", set, ty, "slot", slot)
    return true
  end

  TP.wrap(B.screen, "OnEnter", function(orig)
    return function(layer, a2, ...)
      local mode = VRFW.host.local_value(B.screen, B.LIST_MODE)
      if Missing.planning and layer == B.LIST and (mode == nil or mode == 0) then
        pick()
        return
      end
      return orig(layer, a2, ...)
    end
  end)
end
