-- lua_patch.scope: lazy

-- The player page piece «moves» (plate).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_moves(E)
  local C, On, Exists, Opened, Cmd = E.C, E.On, E.Exists, E.Opened, E.Cmd
  -- [1] move A  move B [2] move C  move D [3] move E  move F the slot badge at the row's left, the pair's two
  local G = VictoryRoadDeluxe.player_page   -- the page table of the block this piece joins
  G.GROUP_AT = {{995, 732}, {995, 789}, {995, 846}}
  G.MOVE_K = 0.68
  -- the badge is 36 x 46, its node BADGE_CY below the row top (mesh centre = node), its left edge at BADGE_X
  G.BADGE = {36, 46}
  G.BADGE_X, G.BADGE_CY = 1004, 25
  G.PLATE_DX, G.PLATE_DX2 = 52, 385
  G.M_BADGE = {4182803106 --[[_cmd_slot01]], 1616499480 --[[_cmd_slot02]], 392094606 --[[_cmd_slot03]]}
  G.SK_AT_DMY = 365666709 --[[_num_at_cmd_dmy01]]
  G.GRAPH_NUM = 732343773                -- soccer11_06_p1_formation_status_graph_param_num
  function G.moves_layout(status, rows)
    for k = 1, 3 do
      -- Places the badge.
      local X0, Y0 = G.BADGE_X, -(G.GROUP_AT[k][2] + G.BADGE_CY)
      Cmd(C.NODE_POS, status, 0, G.SLOT_NODES[k], 0, X0 - 1358)
      Cmd(C.NODE_POS, status, 0, G.SLOT_NODES[k], 1, Y0 + 540)
      Cmd(C.NODE_SCALE, status, 0, G.M_BADGE[k], G.BADGE[1], G.BADGE[2])
      Cmd(C.NODE_POS, status, 0, G.M_BADGE[k], 1, G.BADGE[2] / 2)
      for j = 0, 1 do
        local i = (k - 1) * 2 + j
        for _, l in ipairs(rows) do
          G.moves_place(l, i, l == rows[1])
        end
      end
    end
  end

  -- Places move row instance i (0-5: row k = floor(i / 2) + 1, plate j = i % 2) of layer l at its plate on the page; `first`:
  -- l is the move layer whose attach dummy mesh hides.
  function G.moves_place(l, i, first)
    if not Exists(l) or not Opened(l, i) then
      return
    end
    local s, k, j = G.MOVE_K, math.floor(i / 2) + 1, i % 2
    local gx, gy = G.GROUP_AT[k][1], G.GROUP_AT[k][2]
    local X0, Y0 = G.BADGE_X, -(gy + G.BADGE_CY)
    local Ax, Ay = X0 + 302, Y0 + (j == 0 and 31 or -31)        -- the row's attach locator (world, y up)
    local tx, ty = gx + G.PLATE_DX + G.PLATE_DX2 * j, -(gy + 2)   -- the plate's top-left (world, y up)
    local px, py = tx - Ax - s * (-267), ty - Ay - s * 34
    Cmd(C.SCALE, l, s, s, 1, i)
    Cmd(C.POS, l, px, py, 0, i)
    if first then
      Cmd(C.MESH, l, G.SK_AT_DMY, false, i)
    end
  end

  -- A move row instance opened (OnOpenLayer of the move or blank row layer): with the page's moves laid out only that
  -- instance is placed; the rest of the pass (badges, radar and bars hidden) is the layout's, which the open marks due.
  -- Until 2026-12-03 every row open ran the whole pass: a dozen passes per player change (owner log, Player Bank).
  function G.moves_opened(layer, inst)
    if not G.movesOn or type(inst) ~= "number" or inst < 0 or inst > 5 then
      return G.moves()
    end
    G.moves_place(layer, inst, layer == G.SKILL)
  end

  -- the retail column back (the status base's slot nodes and badges, the plates at their locators)
  function G.moves_retail(status, rows)
    for k = 1, 3 do
      Cmd(C.NODE_POS, status, 0, G.SLOT_NODES[k], 0, G.SLOT_RETAIL[k][1])
      Cmd(C.NODE_POS, status, 0, G.SLOT_NODES[k], 1, G.SLOT_RETAIL[k][2])
      Cmd(C.NODE_SCALE, status, 0, G.M_BADGE[k], 64, 84)
      Cmd(C.NODE_POS, status, 0, G.M_BADGE[k], 1, 42)
    end
    for i = 0, 5 do
      for _, l in ipairs(rows) do
        if Exists(l) and Opened(l, i) == true then
          Cmd(C.POS, l, 0, 0, 0, i)
          Cmd(C.SCALE, l, 1, 1, 1, i)
        end
      end
    end
  end

  function G.moves()
    if not Exists(G.SKILL) or not Exists(G.STATUS) then
      return
    end
    local mine = On() and G.ptype == 1
    if not mine then
      if G.movesOn then
        G.movesOn = false
        G.moves_retail(G.STATUS, {G.SKILL, G.SKILL_BLANK})
      end
      return
    end
    if not G.movesOn then                  -- earlier states undone once
      for i = 0, 5 do
        if Opened(G.SKILL, i) == true then
          Cmd(C.NODE_POS, G.SKILL, i, G.SK_HIDE_NODE[1], 0, 0)
          Cmd(C.NODE_POS, G.SKILL, i, G.SK_HIDE_NODE[2], 0, 203)
          Cmd(C.TEXT_VIS, G.SKILL, G.SK_TEXT, true, i)
          Cmd(C.MESH, G.SKILL, G.SK_HIDE_MESH[1], true, i)
        end
      end
    end
    G.movesOn = true
    G.moves_layout(G.STATUS, {G.SKILL, G.SKILL_BLANK})
    -- The move-detail mode (N) re-shows the radar layers.
    if Cmd(C.IS_VIS, G.GRAPH, 0) == true then
      pcall(SetVisibleGraphLayer, false)
    end
    if type(G.bars_visible) == "function" then
      G.bars_visible(false)
    end
  end

  -- On this page (instance 2r = left plate, 2r + 1 = right plate) LEFT / RIGHT = the other plate of the row, UP
  G.NAV = {FOCUS_MARK = 1778826357 --[[CMND_LAYER_SET_FOCUS]], FOCUS_SET = VRFW.commands.FOCUS_MOVE, PLAY_ANIME = 3781155141 --[[CMND_PLAY_ANIME_TYPE]], FOCUS_ANIME = 2734777837 --[[Focus]],
    ANIME_KIND = 973515837 --[[button]], ZONE = 855005857 --[[CMND_END_BLY_DETAIL_TITLE]], GET_SKILL = VRFW.commands.CHARA_EQUIPPED_SKILL, SOUND = 1917805374 --[[CMND_SND_PLAY_SE]], CURSOR_SOUND = 2500047763 --[[sy0005]],
    GHOST_FRAMES = 3, COLUMNS = 2, ROWS = 3,
    DIRECTION_TOKENS = {[3483715641] = "up", [906909014] = "up", [49409691] = "down", [2207386753] = "down",
      [1684642248] = "left", [3842669522] = "left", [1644353666] = "right", [2682339866] = "right"}}
  G.nav = {index = nil, pending = nil, handled = false, busy = false, echo = false, lastDir = nil, ghost = nil,
    expect = nil}
  -- a script that sets the move layer's focus (the screen's page set-up, the pointer) tells the nav where it is now
  VRFW.host.hook_command(G.NAV.FOCUS_SET, function(nxt, id, layer, index, ...)
    if layer == G.SKILL and type(index) == "number" then
      G.nav.index = index
    end
    return nxt(id, layer, index, ...)
  end, "VictoryRoadDeluxe.player_page.nav", {menu = true})

  function G.nav_active()
    return G.H.pages and On() and G.ptype == 1 and Exists(G.SKILL) and Cmd(G.FOCUS_ACTIVE, G.SKILL) == true
  end

  -- Returns the direction stepped this frame.
  function G.nav_direction()
    local K = VRFW.keys
    for _, d in ipairs({{"up", K.UP}, {"down", K.DOWN}, {"left", K.LEFT}, {"right", K.RIGHT}}) do
      if K.held(d[2]) then
        return d[1]
      end
    end
    return nil
  end

  function G.nav_filled(i)
    if i < 0 or i >= G.NAV.COLUMNS * G.NAV.ROWS or Opened(G.SKILL, i) ~= true then
      return false
    end
    local F = VictoryRoadDeluxe.PLAYER_PAGE_FANTASY_MOVES
    if type(F) == "table" and type(F.shown) == "table" and F.shown[i] ~= nil then
      return F.shown[i].move ~= 0
    end
    if type(GetPersonalPlateSelectCharaStHdlAuto) ~= "function" then
      return true
    end
    local okH, hdl = pcall(GetPersonalPlateSelectCharaStHdlAuto)
    if not okH or type(hdl) ~= "number" or hdl == 0 then
      return true
    end
    local move = VRFW.host.command(G.NAV.GET_SKILL, hdl, i)
    return move ~= nil and move ~= 0
  end

  function G.nav_target(from, dir)
    local columns, rows = G.NAV.COLUMNS, G.NAV.ROWS
    local row, column = math.floor(from / columns), from % columns
    if dir == "left" or dir == "right" then
      local step = dir == "left" and -1 or 1
      local c = column + step
      while c >= 0 and c < columns do
        if G.nav_filled(row * columns + c) then
          return row * columns + c
        end
        c = c + step
      end
      return from
    end
    local step = dir == "up" and -1 or 1
    local r = row + step
    while r >= 0 and r < rows do
      for distance = 0, columns - 1 do
        for _, c in ipairs({column - distance, column + distance}) do
          if c >= 0 and c < columns and G.nav_filled(r * columns + c) then
            return r * columns + c
          end
        end
      end
      r = r + step
    end
    return from
  end

  function G.nav_unfocus(i)
    local N = G.NAV
    Cmd(N.PLAY_ANIME, G.SKILL, i, N.FOCUS_ANIME, 2, N.ANIME_KIND)
  end

  function G.nav_set_focus(to, left)
    local N, S = G.NAV, G.nav
    S.busy, S.echo = true, false
    Cmd(N.FOCUS_MARK, G.SKILL, to, true)
    if VRFW.focus.get(G.SKILL) ~= to then
      Cmd(N.FOCUS_SET, G.SKILL, to)
    end
    if not S.echo and type(OnChangeFocus) == "function" then
      pcall(OnChangeFocus, G.SKILL, to)
    end
    S.busy = false
    if left ~= nil and left ~= to then
      G.nav_unfocus(left)
      S.ghost = {left, N.GHOST_FRAMES}
    end
    S.index = to
  end

  -- OnChangeFocus of the move layer
  function G.nav_on_change(layer, token)
    local S = G.nav
    if S.busy then
      S.echo = true
      return false
    end
    if layer ~= G.SKILL or not G.nav_active() then
      return false
    end
    local index = VRFW.focus.get(G.SKILL)
    local dir = G.NAV.DIRECTION_TOKENS[token]
    if dir == nil then
      dir = G.nav_direction()
    end
    if dir == nil or S.index == nil or type(index) ~= "number" then
      S.index = type(index) == "number" and index or nil   -- the pointer or the screen moved it
      S.pending, S.expect = nil, nil
      return false
    end
    local target = G.nav_target(S.index, dir)
    S.pending, S.handled = nil, true
    if target == index then
      S.index, S.expect = index, nil
      return false
    end
    G.nav_set_focus(target, index)
    S.expect = target
    return true
  end

  -- frame-calls: reads the direction keys only while the moves page is shown (G.ptype and G.pageShown follow the page
  -- events); on every other page, and while the plate is hidden under another screen, it asks the game nothing
  function G.moves_nav()
    local S = G.nav
    if G.ptype ~= 1 or G.pageShown ~= true then
      S.index, S.pending, S.handled, S.lastDir, S.expect, S.ghost = nil, nil, false, nil, nil, nil
      return
    end
    if S.ghost ~= nil then
      local g = S.ghost
      g[2] = g[2] - 1
      if g[2] <= 0 then
        S.ghost = nil
      end
      if VRFW.focus.get(G.SKILL) ~= g[1] then
        G.nav_unfocus(g[1])
      else
        S.ghost = nil
      end
    end
    -- the keys first (no engine event gives a held direction): with no direction held and nothing waiting the page asks
    -- the focus nothing; the focus index between presses is kept by nav_on_change, nav_set_focus and the focus hook below
    local dir = G.nav_direction()
    local lastDir = S.lastDir
    S.lastDir = dir
    if dir == nil and lastDir == nil and S.pending == nil and not S.handled then
      return
    end
    if not G.nav_active() then
      S.index, S.pending, S.handled, S.lastDir, S.expect = nil, nil, false, nil, nil
      return
    end
    local current = VRFW.focus.get(G.SKILL)
    if type(current) ~= "number" then
      return
    end
    if S.handled then
      -- Handles a redirected step that the engine put back on its own target after OnChangeFocus.
      local expect = S.expect
      S.handled, S.pending, S.expect = false, nil, nil
      if expect ~= nil and current ~= expect then
        G.nav_set_focus(expect, current)
        current = expect
      end
      S.index = current
      return
    end
    local p = S.pending
    S.pending = nil
    if p ~= nil and current == p.from then
      local target = G.nav_target(p.from, p.dir)
      if target ~= current then
        G.nav_set_focus(target, current)
        VRFW.host.command(G.NAV.SOUND, G.NAV.CURSOR_SOUND)
        current = target
      end
    end
    S.index = current
    if dir ~= nil and dir ~= lastDir then
      S.pending = {from = current, dir = dir}
    end
  end

  -- Declares the pointer zones of the move plates on the extra move rows.
  function G.nav_zones()
    local F = VictoryRoadDeluxe.PLAYER_PAGE_FANTASY_MOVES
    if not G.H.pages or not On() or G.ptype ~= 1 or not Exists(G.SKILL) or type(F) ~= "table"
        or type(F.shown) ~= "table" then
      return
    end
    for i = 0, 5 do
      local shown = F.shown[i]
      if shown ~= nil and Opened(G.SKILL, i) == true then
        Cmd(G.NAV.ZONE, G.SKILL, i, shown.move ~= 0)
      end
    end
  end
end
