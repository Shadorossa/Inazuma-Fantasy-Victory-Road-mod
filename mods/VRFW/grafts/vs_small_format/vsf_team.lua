-- SetTeamDockFormation (the VS dock's 11-a-side team). Each one runs as retail, then VRFW.small_format.apply.
do
@COMMON@
  -- through the screen's host: a later patch that redefines these functions (a graft's promoted copies, e.g. the
  -- INAROGUE VS graft) keeps the wrapper, a plain global wrapper would be dropped
  VRFW.host.wrap("SetFormation", function(vrfw_vsf_set_formation)
    return function(a1, a2, a3, a4, a5, a6, a7, ...)
      local r = table.pack(vrfw_vsf_set_formation(a1, a2, a3, a4, a5, a6, a7, ...))
      if type(a1) == "number" and a1 ~= 0 then
        local used = {}
        local okN, num = funcLuaCommand(VRFW.commands.TEAM_INFO, a1, 8)
        for k = 0, ((okN and type(num) == "number") and num or 0) - 1 do
          local ok, _, p = GetTeamMemberInfo(a1, k, a2, a3, true)
          if ok and type(p) == "number" and p >= 0 and p <= 19 then
            used[p] = true
          end
        end
        VRFW.small_format.apply(used, a5, a6, a7, VRFW.small_format.LEADER_BLANK, "own team row")
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("SetTeamDockFormation", function(vrfw_vsf_dock_formation)
    return function(a1, a2, a3, a4, ...)
      local r = table.pack(vrfw_vsf_dock_formation(a1, a2, a3, a4, ...))
      local set = funcLuaCommand(@crc:CMND_GET_VS_USE_TEAM_SET@)
      if type(set) == "number" then
        local used = {}
        for i = 0, 28 do
          local okH = funcLuaCommand(VRFW.commands.TEAM_SET_MEMBER, set, 0, i, 0)
          if okH then
            local okP, p = funcLuaCommand(VRFW.commands.TEAM_SET_MEMBER, set, 0, i, 1)
            if okP and type(p) == "number" and p >= 0 and p <= 19 and not IsSoccerPosNo_Reserve(p) then
              used[p] = true
            end
          end
        end
        VRFW.small_format.apply(used, a2, a3, a4, VRFW.small_format.LEADER_BLANK, "own dock")
      end
      return table.unpack(r, 1, r.n)
    end
  end)
end
