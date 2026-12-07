-- ===== EVT rogue vs BEGIN =====
do
@COMMON@
  -- The retail screen's main-chunk locals (n, n2 ... flag) are set as its own OnInit sets them.
  local function set_retail(name, value)
    rogue_vs.set_retail("vs_route_town_vs_enemy_formation_menu", name, value)
  end
  VRFW.host.wrap("OnInit", function(inarogue_rv_init)
    return function(...)
      if not rogue_vs.check() then
        return inarogue_rv_init(...)
      end
      set_retail("n", 0)
      set_retail("n6", 0)
      set_retail("n2", rogue_vs.game)
      set_retail("n5", 5)
      set_retail("n4", rogue_vs.diff)
      local okT, team = funcLuaCommand(VRFW.commands.GAME_RIVAL_TEAM, n2, n4)
      set_retail("n3", (okT and type(team) == "number") and team or 0)
      SetTeamId(n3)
      rogue_vs.log("enemy formation: node", rogue_vs.node, "game", n2, "diff", n4, "team", n3)
    end
  end)

  -- Handles a pachanga rival.
  VRFW.host.wrap("SetFormation", function(inarogue_rv_setform)
    return function(a1, a2, a3, a4, a5, a6, ...)
      local r = table.pack(inarogue_rv_setform(a1, a2, a3, a4, a5, a6, ...))
      if rogue_vs.on and rogue_vs.kind == 1 then
        local used = {}
        if a1 == 0 then
          for p = 0, 4 do
            used[p] = true
          end
        else
          local okN, num = funcLuaCommand(VRFW.commands.TEAM_INFO, a1, 8)
          for k = 0, ((okN and type(num) == "number") and num or 0) - 1 do
            local ok, _, p = GetTeamMemberInfo(a1, k, a2, a3)
            if ok and type(p) == "number" and p <= 18 and not (p >= 5 and p <= 15) then
              used[p] = true
            end
          end
        end
        local count = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, a5)
        if type(count) ~= "number" or count < 19 then
          count = 19
        end
        for i = 0, count - 1 do
          if not used[i] then
            for _, L in ipairs({a5, a6}) do
              if type(L) == "number" and funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, L, i) == true then
                funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, L, i, false)
              end
            end
          end
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end)
end
-- ===== EVT rogue vs END =====
