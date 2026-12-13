--@section soccer_vs_cpu_class_select_menu.OnInit.VrfwFreeMatchAfter
    VRFW.free_match_classes.cache = nil -- VRFW the opponent's classes, read again for this opponent

--@section soccer_vs_cpu_class_select_menu.OnSetupLayer.VrfwFreeMatch
    if VRFW.free_match_classes.hidden(n2, a2) then                                          -- VRFW row past the offered classes
      funcLuaMenuCommand(711242136 --[[CMND_SET_LAYER_VISIBLE]], a1, a2, false)
      funcLuaMenuCommand(711242136 --[[CMND_SET_LAYER_VISIBLE]], 892105257 --[[mainmenu90_30_lock_icon]], a2, false)
      return

--@section soccer_vs_cpu_class_select_menu.OnSetupLayer.VrfwFreeMatchBefore
    local c = VRFW.free_match_classes.cls(n2, a2)                                           -- VRFW class shown on this row
    local ball_atlas, ball = VRFW.free_match_classes.ball(c, t4[c], n2)                     -- VRFW the game's or class's ball (its title's colour)
    funcLuaMenuCommand(558735651, a1, ball_atlas, ball, 3432748829 --[[lv_base00]], 0, a2)
    local atlas, sprite = VRFW.free_match_classes.banner(c, t[c], n2)                       -- VRFW the card's title (game's, class's or retail)
    funcLuaMenuCommand(558735651, a1, atlas, sprite, 1361148396 --[[dmy_icon_class01]], 0, a2)
    VRFW.free_match_classes.box(a1, a2)                                                     -- VRFW no mark box without ClearTicks
    local l1 = c + 6
    local flag = VRFW.free_match_classes.locked(n2, n, c)                                   -- VRFW retail rule, or open (together)

--@section soccer_vs_cpu_class_select_menu.OnSetupLayer.VrfwFreeMatchReplace
    local ret3 = false
    flag2, ret3 = VRFW.free_match_classes.marks(n2, c)                                      -- VRFW clear / advantage marks (ClearTicks)

--@section soccer_vs_cpu_class_select_menu.OnSetupLayer.VrfwFreeMatchAfter
    if VRFW.free_match_classes.hidden(n2, a2) then                                          -- VRFW
      funcLuaMenuCommand(711242136 --[[CMND_SET_LAYER_VISIBLE]], a1, a2, false)
    end

--@section soccer_vs_cpu_class_select_menu.OnOpenLayer.VrfwFreeMatch
    funcLuaMenuCommand(VRFW.commands.FOCUS_COUNT, a1, #VRFW.free_match_classes.list(n2))               -- VRFW one item per offered class

--@section soccer_vs_cpu_class_select_menu.OnChangeFocus.VrfwFreeMatch
    funcLuaMenuCommand(1223842288, 6 + VRFW.free_match_classes.cls(n2, ret))                -- VRFW

--@section soccer_vs_cpu_class_select_menu.OnSetupLayer.VrfwFreeMatch2
      local main_member_level_average = CalcMainMemberLevelAverage(VRFW.free_match_classes.team(n2, l1, n6), n2, l1)   -- VRFW this class's team

--@section soccer_vs_cpu_class_select_menu.OnDecideFocus.VrfwFreeMatch
    n4 = 6 + VRFW.free_match_classes.cls(n2, a2)                                            -- VRFW
