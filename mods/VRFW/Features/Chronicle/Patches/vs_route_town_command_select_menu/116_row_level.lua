-- Every battle row of a piece's command menu shows its level circle with the rival's real level (owner 2026-12-09
-- «su nivel real», 2026-12-19 «como en el juego vanilla»: Chronicle, Heroic, Deluxe and Legendary rows alike).
-- The retail row leaves the level out in three cases, and this hook draws it there the way the retail row draws an
-- open difficulty's level (the team's main members' average level, in its number primitive):
--   * a locked difficulty: the retail row shows «???» (_gtxt_lv_secret01) instead; the «???» goes, the padlock and the
--     refused Accept stay (a closed difficulty, `ClosedDifficulties`, route-board.md §6f, or a retail one not unlocked yet);
--   * a row with no circle sprite (textureDiffBase 0, the retail Chronicle battle): the retail row hides the circle and
--     every number of the row; the circle shows with the row art's circle (VRFW.route_row_art.circle, 115_ranked_rows.lua)
--     or the circle's own sprite lv_base01 (the blue one of difficulty 2);
--   * difficulty 1: the retail row hides every number of the row after drawing them.
if VRFW.host ~= nil then
  local K = {
    ROWS = VRFW.node_menu.SUB_LIST,                -- vsroute01_16_sub_list (the node menu's command rows)
    BATTLE_ROW = 1,                                -- a row's pattern: 1 = a battle row (0 = a text row)
    SECRET = VRFW.crc32("_gtxt_lv_secret01"),      -- the «???» of a locked row's level circle
    NUMBER_MESH = VRFW.crc32("_num_enemy_lv_dmy01"),  -- the level number's place
    CIRCLE_MESH = VRFW.crc32("_lv_base01"),        -- the level circle
    CIRCLE_SPRITE = VRFW.crc32("lv_base01"),       -- the circle mesh's own sprite (its texture slot)
    ROW_ATLAS = 333124221,                         -- #/menu/30_vsroute/vsroute01/vsroute01_16/<LG>/vsroute01_16.g4tx
    -- the level number settings the retail row picks (OnSetupLayer: shown = d ~= 11 and the first, else the second)
    NUMBER = 2858393312,                           -- the level number of every difficulty but 11
    OWN_NUMBER = 851766295,                        -- the level number of difficulty 11 (drawn on its own circle)
    -- the team level numbers of the list's text rows: off on a battle row once every number of the row is on again
    TEAM_NUMBERS = {861327194, 1146224588},
    OWN_LEVEL_DIFFICULTY = 11,                     -- the difficulty the retail row levels by the player's own team
    NUMBERLESS_DIFFICULTY = 1,                     -- the difficulty whose numbers the retail row hides
    NUMBERS_VISIBLE = 551395392,                   -- (layer, instance, visible): every number primitive of the row
    RIVAL_TEAM = 2204933160,                       -- (game, difficulty) -> has, the rival team (the retail row's ask)
    LOCK = VRFW.commands.GET_CHRONICLE_LOCK_STATUS,  -- (slot, difficulty) -> locked
  }

  VRFW.host.on("vs_route_town_command_select_menu", "OnSetupLayer", {id = "VRFW.route_rows.level", phase = "after",
    fn = function(_, layer, instance)
      if layer ~= K.ROWS or type(instance) ~= "number" or type(CalcMainMemberLevelAverage) ~= "function" then
        return
      end
      local L = VRFW.route_board_commands.L
      local row = L.t3[instance + 1]
      if row == nil or row.pattern ~= K.BATTLE_ROW then
        return
      end
      local d = row.difficultyType
      local no_circle = row.textureDiffBase == nil or row.textureDiffBase == 0
      local numberless = no_circle or d == K.NUMBERLESS_DIFFICULTY
      if not numberless and funcLuaCommand(K.LOCK, L.n2, d) ~= true then
        return
      end
      local own = d == K.OWN_LEVEL_DIFFICULTY
      local has, team = funcLuaCommand(K.RIVAL_TEAM, L.n4, d)
      if not has and not own then
        return
      end
      if no_circle then
        local art = VRFW.route_row_art.circle(d)
        funcLuaMenuCommand(VRFW.commands.SET_SPRITE, layer, K.ROW_ATLAS, art ~= nil and VRFW.crc32(art) or K.CIRCLE_SPRITE,
          K.CIRCLE_SPRITE, 0, instance)
        funcLuaMenuCommand(VRFW.commands.SET_MESH_VISIBLE, layer, K.CIRCLE_MESH, true, instance)
      end
      local shown, hidden = own and K.OWN_NUMBER or K.NUMBER, own and K.NUMBER or K.OWN_NUMBER
      local level = CalcMainMemberLevelAverage(team or 0, L.n4, d, false)
      -- the retail order of an open row: the «???» off and the number's place on BEFORE the number is written. The
      -- place is the number's white 4 x 4 template quad; shown after the number, it stays drawn as a white block
      -- between the digits (owner 2026-12-10 «2█+», 2026-12-19 the Heroic circle's «1█2» read as a cup).
      funcLuaMenuCommand(VRFW.commands.SET_MESH_VISIBLE, layer, K.SECRET, false, instance)
      funcLuaMenuCommand(VRFW.commands.SET_MESH_VISIBLE, layer, K.NUMBER_MESH, true, instance)
      if numberless then
        funcLuaMenuCommand(K.NUMBERS_VISIBLE, layer, instance, true)
        for _, prim in ipairs(K.TEAM_NUMBERS) do
          funcLuaMenuCommand(VRFW.commands.PRIM_VISIBLE, layer, instance, prim, false)
        end
      end
      local prim = funcLuaMenuCommand(VRFW.commands.PRIM_INDEX, layer, 0, shown)
      if prim then
        funcLuaMenuCommand(VRFW.commands.PRIM_VALUE, layer, instance, prim, level)
      end
      funcLuaMenuCommand(VRFW.commands.PRIM_VISIBLE, layer, instance, shown, true)
      funcLuaMenuCommand(VRFW.commands.PRIM_VISIBLE, layer, instance, hidden, false)
    end})
end
