-- ===== EVT rogue vs BEGIN =====
do
@COMMON@
  -- The retail screen's main-chunk locals (n, n2 ... flag) are set as its own OnInit sets them.
  local function set_retail(name, value)
    rogue_vs.set_retail("vs_route_town_vs_team_menu", name, value)
  end
  VRFW.host.wrap("OnInit", function(inarogue_rv_init)
    return function(...)
      if not rogue_vs.check() then
        return inarogue_rv_init(...)
      end
      set_retail("n", 0) -- no town event (vs_route_town_menu is not open)
      set_retail("n8", 0)
      set_retail("n2", rogue_vs.game)
      set_retail("n6", rogue_vs.diff)
      set_retail("n7", 5)
      local okT, team = funcLuaCommand(VRFW.commands.GAME_RIVAL_TEAM, n2, n6)   -- the game row's rival team at that difficulty
      set_retail("n3", (okT and type(team) == "number") and team or 0)
      set_retail("n4", 0)
      set_retail("n5", funcLuaCommand(@crc:CMND_GET_VS_USE_TEAM_SET@))
      local okF, form = funcLuaCommand(@crc:CMND_GET_TEAM_SET_INFO@, n5, rogue_vs.team, 4)
      if okF then
        OnInitFormationCommon(form, nil, n5, nil, false)
      end
      set_retail("flag", false)
      set_retail("flag2", false)
      rogue_vs.log("INAROGUE node", rogue_vs.node, "game", n2, "diff", n6, "kind", rogue_vs.kind, "rival team", n3,
                 "rival", rogue_vs.rival, "level", rogue_vs.level, "vs set", n5, "team", rogue_vs.team)
    end
  end)

  VRFW.host.wrap("OnOpenLayer", function(inarogue_rv_open)
    return function(a1, a2, ...)
      local r = table.pack(inarogue_rv_open(a1, a2, ...))
      if rogue_vs.on then
        if a1 == @crc:vsroute02_04_vs@ then
          funcLuaMenuCommand(VRFW.commands.SET_SPRITE, a1, rogue_vs.CLASS_TEX, rogue_vs.CLASS[rogue_vs.kind] or rogue_vs.CLASS_DEFAULT,
                             rogue_vs.CLASS_NODE, 0, 0)
          if rogue_vs.rival ~= "" then
            funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, a1, @crc:_text_team02@, rogue_vs.rival)
          end
          if n3 == 0 and rogue_vs.emblem ~= 0 then   -- no team row: the rival's emblem from the run
            funcLuaMenuCommand(VRFW.commands.SET_ICON_TEXTURE, a1, 0, @crc:_icon_em_e_dmy01@, @crc:icon_em_e_dmy01@, rogue_vs.emblem)
            funcLuaMenuCommand(VRFW.commands.SET_ICON_TEXTURE, a1, 0, @crc:_icon_em_e_dmy02@, @crc:icon_em_e_dmy02@, rogue_vs.emblem)
          end
          if rogue_vs.level > 0 then                 -- the level the run gives the rival (the engine sets it at kick-off)
            for _, prim in ipairs({@crc:num_chronicle_lv02@, 3097958688}) do
              local p = funcLuaMenuCommand(@crc:CMND_SEARCH_PRIM_INDEX@, a1, 0, prim)
              if p then
                funcLuaMenuCommand(VRFW.commands.SET_PRIM_NUMBER, a1, 0, p, rogue_vs.level)
              end
            end
          end
        elseif a1 == @crc:vsroute02_03_gametitle@ then
          funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, a1, @crc:_text_ch_title01@,
                             rogue_vs.tx(rogue_vs.T.TITLE, rogue_vs.phase, rogue_vs.kind_text()))
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  -- Wraps the pachanga formation setter.
  VRFW.host.wrap("SetTeamDockFormation", function(inarogue_rv_formation)
    return function(a1, a2, a3, a4)
      if not rogue_vs.on or rogue_vs.team == 0 then
        return inarogue_rv_formation(a1, a2, a3, a4)
      end
      local tm = rogue_vs.team
      local okF, form = funcLuaCommand(@crc:CMND_GET_TEAM_SET_INFO@, n5, tm, 4)
      if not okF then
        form = 0
      end
      SetAlwaysCardSizeSmallMode(false)
      local okK, kit = funcLuaCommand(@crc:CMND_GET_TEAM_SET_INFO@, n5, tm, 7)
      if not okK then
        kit = 0
      end
      local cc, lu, ru, ld, rd = @crc:_pos_formation01_cc@, @crc:_pos_formation01_lu@, @crc:_pos_formation01_ru@, @crc:_pos_formation01_ld@, @crc:_pos_formation01_rd@
      local count = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, a2)
      local leader = false
      -- Every card and every blank slot (a3, team00_01_p1_chara_card_blank) starts hidden.
      local blanks = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, a3)
      if type(blanks) ~= "number" or blanks < count then
        blanks = count
      end
      for i = 0, blanks - 1 do
        if i < count then
          funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, a2, i, false)
        end
        if funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, a3, i) == true then
          funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, a3, i, false)
        end
        funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, a3, 0.85, 0.85, 1, i)
      end
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, a4, 0.85, 0.85, 1, 0)
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, @crc:team00_01_p1_chara_card_blank_for_leader@, 0.85, 0.85, 1, 0)
      for i = 0, 28 do
        local okH, hdl = funcLuaCommand(@crc:CMND_REJECT_ALIGN_HUMAN@, n5, tm, i, 0)
        if okH then
          local okP, pos = funcLuaCommand(@crc:CMND_REJECT_ALIGN_HUMAN@, n5, tm, i, 1)
          -- Handles the 5v5 bench.
          local bench5 = type(pos) == "number" and pos >= 5 and pos <= 15
          if okP and not (pos > 19) and not IsSoccerPosNo_Reserve(pos) and not bench5 then
            local okC, captain = funcLuaCommand(@crc:CMND_GET_TEAM_SET_INFO@, n5, tm, 8, hdl)
            if not okC then
              captain = false
            end
            local lv = funcLuaCommand(VRFW.commands.CHARA_STATUS, hdl, 0)
            if pos == 19 then
              UpdateLeaderCharaByCharaStHdl(hdl, @crc:team00_01_chara_card_for_leader@, 0, lv)
              leader = true
            else
              local okS, sub = funcLuaCommand(@crc:CMND_GET_SOCCER_FORMATION_INFO@, 6, form, pos)
              if not okS then
                sub = 0
              end
              funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, a2, pos, true)
              funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, a3, pos, true)
              local x, y = CalcFormationIconPosition(pos, form, 2, a1, cc, lu, ru, ld, rd, 60, 90, true, 0.85)
              x, y = x + -378, y + 533
              local okG, gk = funcLuaCommand(@crc:CMND_GET_SOCCER_FORMATION_INFO@, 5, form, pos)
              if okG and gk == 0 then
                y = y + 20
              end
              if pos >= 11 then
                SetAlwaysCardSizeSmallMode(true)
                UpdateMemberCharaIconInfoByChrStHdl(hdl, pos, form, 0, lv, false, a2, pos, nil, false, false, kit)
                x, y = 0, -15
                SetAlwaysCardSizeSmallMode(false)
              else
                UpdateMemberCharaIconInfoByChrStHdl(hdl, pos, form, 0, lv, captain, a2, pos, nil, true, true, kit)
              end
              funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, a2, x, y, 0, pos)
              funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, a3, x, y, 0, pos)
              for _, mesh in ipairs({@crc:_icon_card01@, @crc:_icon_card02@, @crc:_icon_lock01@, @crc:_icon_lock02@}) do
                funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, a2, mesh, false, pos)
              end
              funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, a2, 0.85, 0.85, 1, pos)
              funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, a3, 0.85, 0.85, 1, pos)
            end
          end
        end
      end
      if not leader then
        UpdateLeaderCharaByCharaStHdl(0, a4, 0, level)
      end
    end
  end)

  VRFW.host.wrap("OnDecideFocus", function(inarogue_rv_decide)
    return function(a1, a2, ...)
      if not rogue_vs.on then
        return inarogue_rv_decide(a1, a2, ...)
      end
      VRFW.param.replace(rogue_vs.KEY_RESULT, 1)
      VRFW.menu_input.set(@crc:vs_route_town_vs_team_menu@, false)
      funcLuaMenuCommand(VRFW.commands.LAYER_VISIBLE_ALL, @crc:cmn05_01_cursor@, false)
      set_retail("flag", true)
      rogue_vs.log("Empezar partido: node", rogue_vs.node)
      funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, @crc:vs_route_town_vs_enemy_formation_menu@)
      funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, @crc:vs_route_town_vs_team_menu@)
    end
  end)

  VRFW.host.wrap("OnCloseLayer", function(inarogue_rv_close)
    return function(a1, a2, ...)
      if rogue_vs.on and a1 == @crc:vsroute02_05_my_formation_base@ then
        return
      end
      return inarogue_rv_close(a1, a2, ...)
    end
  end)

  VRFW.host.wrap("OnBack", function(inarogue_rv_back)
    return function(a1, ...)
      if rogue_vs.on then
        VRFW.param.replace(rogue_vs.KEY_RESULT, 0)
        rogue_vs.log("back: node", rogue_vs.node)
      end
      return inarogue_rv_back(a1, ...)
    end
  end)
end
-- ===== EVT rogue vs END =====
