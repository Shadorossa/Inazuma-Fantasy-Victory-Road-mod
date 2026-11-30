do
@CORE@

  BasicQOL.combo_partners.MENU = @crc:ability_learning_board_menu@ -- ability_learning_board_menu
  BasicQOL.combo_partners.RING = @crc:team13_09_effect_grid_focus_ring@ -- team13_09_effect_grid_focus_ring (the node focus)
  BasicQOL.combo_partners.CURSOR = @crc:cmn05_01_cursor_ability_learning@ -- cmn05_01_cursor_ability_learning
  -- the board's OnFunction id of the X key
  BasicQOL.combo_partners.FN_X = 3091144369
  -- unnamed menu commands: (layer) -> focused instance; (node index) -> the node's move and its state
  BasicQOL.combo_partners.FOCUS_INDEX = 2603265800
  BasicQOL.combo_partners.NODE_INFO = 4147077179
  BasicQOL.combo_partners.PRIO = {BG = 600, LIST = 601, ITEM = 602}
  -- the team dock's parameters the screen's OnInit reads (and clears)
  BasicQOL.combo_partners.P_CHARA = 4161869490
  BasicQOL.combo_partners.P_DOCK_NO = 3357163798
  BasicQOL.combo_partners.P_DOCK_TYPE = 4081600465
  BasicQOL.combo_partners.P_FORMATION = 813466851
  BasicQOL.combo_partners.co = nil
  local OWNER = "BasicQOL.combo_partners"

  function BasicQOL.combo_partners.peek(key)
    if not VRFW.param.has(key) then
      return nil
    end
    local v = VRFW.param.get(key)
    return v or nil
  end

  function BasicQOL.combo_partners.seen(h, dock_no, dock_type, formation)
    if type(h) == "number" and h ~= 0 then
      BasicQOL.combo_partners.h = BasicQOL.combo_partners.U32(h)
    end
    if type(dock_no) == "number" then
      BasicQOL.combo_partners.dock_no = dock_no
    end
    if type(dock_type) == "number" then
      BasicQOL.combo_partners.dock_type = dock_type
    end
    if type(formation) == "number" then
      BasicQOL.combo_partners.formation = formation
    end
  end

  -- Returns the focused node.
  function BasicQOL.combo_partners.focused()
    local idx = VRFW.host.menu_command(BasicQOL.combo_partners.FOCUS_INDEX, BasicQOL.combo_partners.RING)
    if idx == nil or type(idx) ~= "number" or idx < 0 then
      return nil
    end
    local r = {VRFW.host.menu_command(BasicQOL.combo_partners.NODE_INFO, idx)}
    if not r[1] then
      return nil
    end
    -- Row fields: layerIdx, posIdx, skillId, selectedSkillId, category, needPoint, canLiberate, isLiberated, isLocked.
    local skill, selected, category, overwrite, secret, editable = r[4], r[5], r[6], r[12], r[13], r[14]
    local s = 0
    if type(selected) == "number" and selected ~= 0 then
      s = selected
    elseif type(overwrite) == "number" and overwrite ~= 0 then
      s = overwrite
    elseif type(skill) == "number" then
      s = skill
    end
    return {idx = idx, skill = BasicQOL.combo_partners.U32(s), category = category, editable = editable == true, secret = secret == true}
  end

  function BasicQOL.combo_partners.focused_combo()
    local f = BasicQOL.combo_partners.focused()
    if f == nil or (f.category ~= 0 and f.category ~= 1) or f.editable or f.secret or f.skill == 0 then
      return nil
    end
    local info = BasicQOL.combo_partners.combo_info(f.skill)
    if info == nil then
      return nil
    end
    return f, info
  end

  function BasicQOL.combo_partners.busy()
    if BasicQOL.combo_partners.co ~= nil then
      return true
    end
    if type(IsRunningManageCoroutine) == "function" then
      for i = 1, 13 do
        local ok, r = pcall(IsRunningManageCoroutine, i)
        if ok and r == true then
          return true
        end
      end
    end
    return false
  end

  -- The squad of the dock the board shows.
  function BasicQOL.combo_partners.board_members()
    return BasicQOL.combo_partners.dock_members(BasicQOL.combo_partners.dock_no, BasicQOL.combo_partners.dock_type,
      BasicQOL.combo_partners.formation)
  end

  function BasicQOL.combo_partners.restore()
    pcall(BasicQOL.combo_partners.list_show, BasicQOL.combo_partners.board(), false, {}, 0, 0, 0)
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, BasicQOL.combo_partners.CURSOR, 0, true)
    VRFW.host.menu_command(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, BasicQOL.combo_partners.MENU, true)
    BasicQOL.combo_partners.last_idx = nil
    if type(UpdateFooterButtonGuide) == "function" then
      pcall(UpdateFooterButtonGuide, BasicQOL.combo_partners.mode or 0)
    end
  end

  function BasicQOL.combo_partners.board()
    return {
      player = BasicQOL.combo_partners.h,
      backdrop = true,
      members = BasicQOL.combo_partners.board_members,
      begin = function()
        funcLuaMenuCommand(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, BasicQOL.combo_partners.MENU, false)
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, BasicQOL.combo_partners.CURSOR, 0, false)
      end,
      finish = BasicQOL.combo_partners.restore,
      guide_menu = BasicQOL.combo_partners.parent_menu,
    }
  end

  -- the footer guide commands while the board draws a guide with the X «Compañeros» entry
  function BasicQOL.combo_partners.guide_commands()
    local P = BasicQOL.combo_partners
    return {menu = {
      [P.GUIDE_TEXTS] = function(nxt, cmd, menu, layer, a, b, c, ...)
        if layer ~= P.GUIDE or type(a) ~= "table" or type(b) ~= "table" or type(c) ~= "table" then
          return nxt(cmd, menu, layer, a, b, c, ...)
        end
        local t, g, o = {table.unpack(a)}, {table.unpack(b)}, {table.unpack(c)}
        t[#t + 1], g[#g + 1] = P.TX_BTN, P.GL_FUNC4
        o[#o + 1] = (#c > 0 and type(c[#c]) == "number") and (c[#c] + 18) or 18
        return nxt(cmd, menu, layer, t, g, o, ...)
      end,
      [P.GUIDE_KEYS] = function(nxt, cmd, menu, layer, a, ...)
        if layer ~= P.GUIDE or type(a) ~= "table" then
          return nxt(cmd, menu, layer, a, ...)
        end
        local k = {table.unpack(a)}
        k[#k + 1] = P.K_FUNC4
        return nxt(cmd, menu, layer, k, ...)
      end,
    }}
  end

  VRFW.host.wrap_once("UpdateFooterButtonGuide", OWNER, function(prev, a1, ...)
    local mode = a1 or 0
    BasicQOL.combo_partners.mode = mode
    local want = false
    if (mode == 0 or mode == 1) and BasicQOL.combo_partners.co == nil then
      local okc, f = pcall(BasicQOL.combo_partners.focused_combo)
      want = okc and f ~= nil
      BasicQOL.combo_partners.guide_idx = (okc and f ~= nil) and f.idx or nil
    end
    BasicQOL.combo_partners.guide_x = want
    if not want then
      return prev(a1, ...)
    end
    return VRFW.host.with_commands(BasicQOL.combo_partners.guide_commands(), prev, a1, ...)
  end)

  VRFW.host.wrap_once("ResetFooterButtonGuide", OWNER, function(prev, ...)
    BasicQOL.combo_partners.mode = nil
    BasicQOL.combo_partners.guide_x = false
    return prev(...)
  end)

  -- Polls every frame (Step).
  function BasicQOL.combo_partners.poll()
    if BasicQOL.combo_partners.co ~= nil then
      local ok, err = coroutine.resume(BasicQOL.combo_partners.co)
      if not ok then
        BasicQOL.combo_partners.log("picker error", tostring(err))
        pcall(BasicQOL.combo_partners.restore)
        BasicQOL.combo_partners.co = nil
      elseif coroutine.status(BasicQOL.combo_partners.co) == "dead" then
        BasicQOL.combo_partners.co = nil
      end
      return
    end
    if (BasicQOL.combo_partners.mode ~= 0 and BasicQOL.combo_partners.mode ~= 1) or BasicQOL.combo_partners.busy() then
      return
    end
    local idx = VRFW.host.menu_command(BasicQOL.combo_partners.FOCUS_INDEX, BasicQOL.combo_partners.RING)
    if idx == nil or idx == BasicQOL.combo_partners.last_idx then
      return
    end
    BasicQOL.combo_partners.last_idx = idx
    local okc, f = pcall(BasicQOL.combo_partners.focused_combo)
    local want = okc and f ~= nil
    if want ~= (BasicQOL.combo_partners.guide_x == true) and type(UpdateFooterButtonGuide) == "function" then
      pcall(UpdateFooterButtonGuide, BasicQOL.combo_partners.mode)
    end
  end

  -- frame-calls: loop left: reads the focus ring index (FOCUS_INDEX) each Step to follow the board cursor; the
  -- board's UpdateCursorPos / UpdateFocus callbacks may carry each move, not checked in game yet.
  VRFW.host.wrap_once("Step", OWNER, function(prev, ...)
    local r = table.pack(prev(...))
    local ok, err = pcall(BasicQOL.combo_partners.poll)
    if not ok then
      BasicQOL.combo_partners.log("poll failed", tostring(err))
    end
    return table.unpack(r, 1, r.n)
  end)

  VRFW.host.wrap_once("OnInit", OWNER, function(prev, ...)
    BasicQOL.combo_partners.h, BasicQOL.combo_partners.dock_no, BasicQOL.combo_partners.dock_type, BasicQOL.combo_partners.formation = nil, nil, nil, nil
    BasicQOL.combo_partners.co, BasicQOL.combo_partners.mode, BasicQOL.combo_partners.last_idx, BasicQOL.combo_partners.guide_x = nil, nil, nil, false
    pcall(function()
      BasicQOL.combo_partners.seen(BasicQOL.combo_partners.peek(BasicQOL.combo_partners.P_CHARA), BasicQOL.combo_partners.peek(BasicQOL.combo_partners.P_DOCK_NO), BasicQOL.combo_partners.peek(BasicQOL.combo_partners.P_DOCK_TYPE),
        BasicQOL.combo_partners.peek(BasicQOL.combo_partners.P_FORMATION))
    end)
    return prev(...)
  end)

  VRFW.host.wrap_once("OnChangeTargetChara", OWNER, function(prev, a1, ...)
    pcall(BasicQOL.combo_partners.seen, a1)
    BasicQOL.combo_partners.last_idx = nil
    return prev(a1, ...)
  end)

  -- (charaStHdl, showTeamDockNo, teamDockType, formationId, selectCharaIdx, ...)
  VRFW.host.wrap_once("UpdateAbilityLearningBoardCharaCard", OWNER, function(prev, a1, a2, a3, a4, ...)
    pcall(BasicQOL.combo_partners.seen, a1, a2, a3, a4)
    return prev(a1, a2, a3, a4, ...)
  end)

  VRFW.host.wrap_once("OnFunction", OWNER, function(prev, a1, a2, ...)
    if a1 == BasicQOL.combo_partners.FN_X and BasicQOL.combo_partners.co == nil and (BasicQOL.combo_partners.mode == 0 or BasicQOL.combo_partners.mode == 1) and not BasicQOL.combo_partners.busy() then
      local okc, f, info = pcall(BasicQOL.combo_partners.focused_combo)
      if okc and f ~= nil then
        BasicQOL.combo_partners.co = coroutine.create(function()
          BasicQOL.combo_partners.open(BasicQOL.combo_partners.board(), f.skill, info)
        end)
      end
    end
    return prev(a1, a2, ...)
  end)

  VRFW.host.wrap_once("OnSetupLayer", OWNER, function(prev, a1, a2, ...)
    if BasicQOL.combo_partners.ours(a1) then
      BasicQOL.combo_partners.setup_layer(a1, a2, BasicQOL.combo_partners.PRIO)
      return
    end
    return prev(a1, a2, ...)
  end)

  VRFW.host.wrap_once("OnOpenLayer", OWNER, function(prev, a1, a2, ...)
    if BasicQOL.combo_partners.ours(a1) then
      if BasicQOL.combo_partners.co == nil then
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2, false)
      end
      return
    end
    return prev(a1, a2, ...)
  end)
end
