-- ===== EVT inarogue dock BEGIN =====
-- the bank lists the run's players (they are the only characters of that save, plus the avatar)
do
@COMMON@
  local function refresh()
    pcall(IRD.points)
  end

  -- The bank's select mode (3 means swap from a pitch or bench slot).
  local select_mode = 0
  IRD.wrap("ChangeSelectMode", function(orig)
    return function(a1, ...)
      select_mode = a1
      return orig(a1, ...)
    end
  end)

  IRD.wrap("OnInit", function(orig)
    return function(...)
      IRD.check()
      if IRD.on then
        refresh()
        IRD.log("bank: INAROGUE mode, run", IRD.run, "points", IRD.spent, "/", IRD.budget)
      end
      return orig(...)
    end
  end)

  -- the points are counted again after a frame with input news (VRFW.input_news: a pick, a swap, a menu change), the
  -- only times the bank changes the team; a quiet frame reads nothing
  local points_news = nil
  IRD.after("Step", function()
    if IRD.on then
      local news = VRFW.input_news.version()
      if news ~= points_news then
        points_news = news
        refresh()
      end
    end
  end)

  IRD.wrap("IsBankCharaEnabled", function(orig)
    return function(a1, ...)
      if IRD.on and type(a1) == "number" and a1 ~= 0 then
        local e = IRD.entry(a1)
        if e == nil then
          return false
        end
        if IRD.budget_on() and not IsCharaInTeam(a1, IRD.set) then
          local credit = 0
          if select_mode == 3 and type(GetFormationSelectCharaStHdl) == "function" then   -- swap from a pitch / bench slot
            local out = IRD.entry(GetFormationSelectCharaStHdl())
            credit = out ~= nil and out.cost or 0
          end
          if IRD.spent - credit + e.cost > IRD.budget then
            return false
          end
        end
      end
      return orig(a1, ...)
    end
  end)

  IRD.wrap("CanCharaBankRemove", function(orig)
    return function(...)
      if IRD.on then
        return false
      end
      return orig(...)
    end
  end)

  IRD.wrap("OpenCharaBankRemoveConfirm", function(orig)
    return function(...)
      if IRD.on then
        funcLuaCommand(IRD.SE, IRD.SE_NG)
        return
      end
      return orig(...)
    end
  end)

  IRD.wrap("ChangeTeamDock", function(orig)
    return function(...)
      if IRD.on then
        return
      end
      return orig(...)
    end
  end)

  IRD.wrap("SearchEmptyFormationPosition", function(orig)
    return function(a1, ...)
      if IRD.on then
        local e = IRD.entry(a1)
        if e == nil or IsCharaInTeam(a1, IRD.set) then
          return -1, 255
        end
        if IRD.budget_on() and IRD.spent + e.cost > IRD.budget then
          IRD.log("add refused: over the points", IRD.spent, "+", e.cost, ">", IRD.budget)
          return -1, 255
        end
        local pos = funcLuaMenuCommand(@crc:CMND_SEARCH_EMPTY_FORMATION_POSITION@, IRD.set, a1)
        if pos ~= nil and pos ~= 255 then
          return IRD.set, pos
        end
        return -1, 255
      end
      return orig(a1, ...)
    end
  end)
end
-- ===== EVT inarogue dock END =====
