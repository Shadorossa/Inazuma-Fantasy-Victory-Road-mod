-- A locked battle row of a piece's command menu shows its rival's real level (owner 2026-12-09, «su nivel real»): the
-- retail row hides the level of a locked difficulty behind «???» (_gtxt_lv_secret01) and leaves its number out; this
-- hook draws the number the retail row draws for an open difficulty (the team's main members' average level, its
-- number primitive) and hides the «???». The padlock and the refused Accept stay. Applies to every locked row: a closed
-- difficulty (`ClosedDifficulties`, route-board.md §6f) and a retail one not unlocked yet.
if VRFW.host ~= nil then
  local K = {
    ROWS = VRFW.node_menu.SUB_LIST,                -- vsroute01_16_sub_list (the node menu's command rows)
    BATTLE_ROW = 1,                                -- a row's pattern: 1 = a battle row (0 = a text row)
    SECRET = VRFW.crc32("_gtxt_lv_secret01"),      -- the «???» of a locked row's level circle
    NUMBER_MESH = VRFW.crc32("_num_enemy_lv_dmy01"),  -- the level number's place
    -- the level number settings the retail row picks (OnSetupLayer: shown = d ~= 11 and the first, else the second)
    NUMBER = 2858393312,                           -- the level number of every difficulty but 11
    OWN_NUMBER = 851766295,                        -- the level number of difficulty 11 (drawn on its own circle)
    OWN_LEVEL_DIFFICULTY = 11,                     -- the difficulty the retail row levels by the player's own team
    RIVAL_TEAM = 2204933160,                       -- (game, difficulty) -> has, the rival team (the retail row's ask)
    LOCK = VRFW.commands.GET_CHRONICLE_LOCK_STATUS,  -- (slot, difficulty) -> locked
  }

  VRFW.host.on("vs_route_town_command_select_menu", "OnSetupLayer", {id = "VRFW.route_rows.locked_level", phase = "after",
    fn = function(_, layer, instance)
      if layer ~= K.ROWS or type(instance) ~= "number" or type(CalcMainMemberLevelAverage) ~= "function" then
        return
      end
      local L = VRFW.route_board_commands.L
      local row = L.t3[instance + 1]
      if row == nil or row.pattern ~= K.BATTLE_ROW or funcLuaCommand(K.LOCK, L.n2, row.difficultyType) ~= true then
        return
      end
      local d = row.difficultyType
      local own = d == K.OWN_LEVEL_DIFFICULTY
      local has, team = funcLuaCommand(K.RIVAL_TEAM, L.n4, d)
      if not has and not own then
        return
      end
      local shown, hidden = own and K.OWN_NUMBER or K.NUMBER, own and K.NUMBER or K.OWN_NUMBER
      local level = CalcMainMemberLevelAverage(team or 0, L.n4, d, false)
      local prim = funcLuaMenuCommand(VRFW.commands.PRIM_INDEX, layer, 0, shown)
      if prim then
        funcLuaMenuCommand(VRFW.commands.PRIM_VALUE, layer, instance, prim, level)
      end
      funcLuaMenuCommand(VRFW.commands.PRIM_VISIBLE, layer, instance, shown, true)
      funcLuaMenuCommand(VRFW.commands.PRIM_VISIBLE, layer, instance, hidden, false)
      funcLuaMenuCommand(VRFW.commands.SET_MESH_VISIBLE, layer, K.SECRET, false, instance)
      funcLuaMenuCommand(VRFW.commands.SET_MESH_VISIBLE, layer, K.NUMBER_MESH, true, instance)
    end})
end
