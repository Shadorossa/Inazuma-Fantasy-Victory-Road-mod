-- The battle rows of a piece's command menu (docs/framework/route-board.md section 3b, match-difficulties.md):
--   * every row shows the title badge its difficulty declares (defaults\match_difficulty.toml Badge, a sprite of the
--     game's class title atlas icon_class: a mod's own title comes through a sprite redirect), so a mod can give a
--     retail difficulty row a new look;
--   * a row of a Ranked or ShowRank difficulty shows the best rank won on it (VRFW.route_rank) where the retail mark box and its
--     cleared tick are (the box hidden while a mark shows): the rank's Badge sprite of the row atlas vsroute01_16 (the mod
--     that declares the rank redirects it there), nothing before its first win, the retail tick for a win with no rank
--     recorded (a win from before its difficulty was ranked);
--   * the retail mark box shows only on a won row, under its tick (owner 2026-12-19: no empty box before the first win),
--     on every battle row, ranked or not;
--   * a mod can give a Ranked row its own art: VRFW.route_row_art.tick(difficulty, best rank Id or nil) -> the sprite of
--     the row atlas shown in the tick's place, also before the first win; VRFW.route_row_art.circle(difficulty) -> the
--     sprite of its level circle. Both answer nil here (the retail art / the rank's Badge); a mod answers instead with
--     VRFW.host.on("vs_route_town_command_select_menu", "VRFW.route_row_art.tick" or ".circle", {phase = "around"}).
if VRFW.host ~= nil then
  local K = {
    ROWS = VRFW.node_menu.SUB_LIST, -- vsroute01_16_sub_list (the node menu's command rows)
    ROW_ATLAS = 333124221,          -- #/menu/30_vsroute/vsroute01/vsroute01_16/<LG>/vsroute01_16.g4tx
    TICK_MESH = 3583161402,         -- _list_icon_state_comp01: the cleared tick
    BOX_MESH = VRFW.name_ids._list_state_base01, -- the mark box under the tick
    CIRCLE_SPRITE = 3147605899,     -- lv_base01: the level circle's own sprite (the texture slot)
    TICK_SPRITE = 2107860330,       -- list_icon_state_comp01: the tick mesh's own sprite (the texture slot)
    BATTLE_ROW = 1,                 -- a row's pattern: 1 = a battle row (0 = a text row)
    GATE_LIST = 1,                  -- the battle list's kind of a gate piece (0 = a match piece)
    SET_SPRITE = VRFW.commands.SET_SPRITE,
    GET_CLEAR = VRFW.commands.GET_CHRONICLE_CLEAR_STATUS, -- (slot, difficulty) -> won
    ADVANTAGE_WIN = 479325357,      -- (game, difficulty) -> the advantage-win mark (the retail row shows the tick for it too)
    MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE,
  }

  -- The art of a Ranked row: VRFW's own answers, which a mod's around hook on the same name replaces.
  VRFW.route_row_art = {}

  --- VRFW.route_row_art.tick(difficulty, best): the row-atlas sprite shown in the cleared tick's place (best = the best rank Id or nil), or nil for the rank's Badge. A mod answers through an around hook. Call only from OnInit, Step or another callback.
  function VRFW.route_row_art.tick(difficulty, best)
    return nil
  end

  --- VRFW.route_row_art.circle(difficulty): the row-atlas sprite of the row's level circle, or nil for the retail one. A mod answers through an around hook. Call only from OnInit, Step or another callback.
  function VRFW.route_row_art.circle(difficulty)
    return nil
  end

  --- VRFW.route_row_art.context(): the difficulty context of the open command menu's rows ("gate" on a gate piece's battle list, else "route"). Call only from OnInit, Step or another callback.
  function VRFW.route_row_art.context()
    return VRFW.route_board_commands.L.n6 == K.GATE_LIST and "gate" or "route"
  end

  --- VRFW.route_row_art.badged(row): the command menu row `row` with the title badge its difficulty declares (a copy; the row itself when it has none). Call only from OnInit, Step or another callback.
  function VRFW.route_row_art.badged(row)
    local m = type(row) == "table" and row.pattern == K.BATTLE_ROW and VRFW.match_difficulty ~= nil
      and VRFW.match_difficulty.of(VRFW.route_row_art.context(), row.difficultyType) or nil
    if m == nil or m.sprite == "" then
      return row
    end
    local texture = VRFW.crc32(m.sprite)
    if texture == row.classTexture then
      return row
    end
    local copy = {}
    for k, v in pairs(row) do
      copy[k] = v
    end
    copy.classTexture = texture
    return copy
  end

  VRFW.host.on("vs_route_town_command_select_menu", "VRFW.route_board_commands.rows", {id = "VRFW.route_rank.badges", phase = "around",
    fn = function(nxt, rows, kind, slot)
      local out = nxt(rows, kind, slot)
      if type(out) ~= "table" then
        return out
      end
      local shown = {}
      for i = 1, #out do
        shown[i] = VRFW.route_row_art.badged(out[i])
      end
      return shown
    end})

  VRFW.host.on("vs_route_town_command_select_menu", "OnSetupLayer", {id = "VRFW.route_rank.row", phase = "after",
    fn = function(r, layer, instance)
      if layer ~= K.ROWS or type(instance) ~= "number" or VRFW.route_rank == nil then
        return
      end
      local L = VRFW.route_board_commands.L
      local row = L.t3[instance + 1]
      if row == nil or row.pattern ~= K.BATTLE_ROW then
        return
      end
      local won = funcLuaCommand(K.GET_CLEAR, L.n2, row.difficultyType) == true
        or funcLuaCommand(K.ADVANTAGE_WIN, L.n4, row.difficultyType) == true
      if not VRFW.match_difficulty.show_rank(row.difficultyType, VRFW.route_row_art.context()) then
        -- an unranked row keeps the retail tick; its box shows only under it (this instance may have shown a mark before)
        funcLuaMenuCommand(K.MESH_VISIBLE, layer, K.BOX_MESH, won, instance)
        return
      end
      local best = VRFW.match_rank.kept(VRFW.route_rank.key(L.n2, row.difficultyType))
      local circle = VRFW.route_row_art.circle(row.difficultyType)
      if circle ~= nil then
        funcLuaMenuCommand(K.SET_SPRITE, layer, K.ROW_ATLAS, VRFW.crc32(circle), K.CIRCLE_SPRITE, 0, instance)
      end
      local own = VRFW.route_row_art.tick(row.difficultyType, best)
      if own ~= nil then
        funcLuaMenuCommand(K.SET_SPRITE, layer, K.ROW_ATLAS, VRFW.crc32(own), K.TICK_SPRITE, 0, instance)
        funcLuaMenuCommand(K.MESH_VISIBLE, layer, K.TICK_MESH, true, instance)
        funcLuaMenuCommand(K.MESH_VISIBLE, layer, K.BOX_MESH, false, instance)
        return
      end
      local rank = best ~= nil and VRFW.match_rank.by_id(best) or nil
      if rank ~= nil and rank.badge ~= "" then
        funcLuaMenuCommand(K.SET_SPRITE, layer, K.ROW_ATLAS, VRFW.crc32(rank.badge), K.TICK_SPRITE, 0, instance)
        funcLuaMenuCommand(K.MESH_VISIBLE, layer, K.TICK_MESH, true, instance)
        funcLuaMenuCommand(K.MESH_VISIBLE, layer, K.BOX_MESH, false, instance)
      elseif best == nil and won then
        -- a win with no rank recorded keeps the retail tick (its own sprite again: this instance may have shown a mark)
        funcLuaMenuCommand(K.SET_SPRITE, layer, K.ROW_ATLAS, K.TICK_SPRITE, K.TICK_SPRITE, 0, instance)
        funcLuaMenuCommand(K.MESH_VISIBLE, layer, K.TICK_MESH, true, instance)
        funcLuaMenuCommand(K.MESH_VISIBLE, layer, K.BOX_MESH, true, instance)
      else
        funcLuaMenuCommand(K.MESH_VISIBLE, layer, K.TICK_MESH, false, instance)
        funcLuaMenuCommand(K.MESH_VISIBLE, layer, K.BOX_MESH, false, instance)
      end
    end})
end
