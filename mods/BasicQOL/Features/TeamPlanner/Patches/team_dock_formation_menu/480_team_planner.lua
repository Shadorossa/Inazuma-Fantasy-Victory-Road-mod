-- Lineup screen: A on an empty slot opens the planner window («Add from the bank», «Plan team», «Remove planned
-- player»); X picks a ghost up and drops it on another slot (a real card there swaps places); L1 / R1 redraw the ghosts.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if VRFW.host ~= nil and BasicQOL.team_planner ~= nil and BasicQOL.team_planner.F == nil then
  local TP = BasicQOL.team_planner
  local Crc = VRFW.crc32
  local ask = TP.ask
  local F = {
    screen = "team_dock_formation_menu",
    SUB_WINDOW = Crc("sub_window"),
    CURSOR = Crc("cmn05_01_cursor"),
    DOCK_MENU = Crc("soccer_team_dock_menu"),
    TITLE_SPRITE = Crc("gtxt_character01"),     -- the one-column window's title sprite
    WINDOW_POSITION = VRFW.commands.SET_SUB_WINDOW_POSITION,
    WINDOW_X = 500, WINDOW_Y = -260,            -- beside the lineup, clear of the pitch
    PARAM_DOCK = VRFW.menu_keys.LINEUP_TEAM_SET,
    PARAM_TYPE = VRFW.menu_keys.LINEUP_TEAM_TYPE,
    MOVE_KEY = 1565342223,                      -- OnFunction: X on a card
    ROW_ARG = Crc("0"),                         -- the second argument of a row without one
    MOVE_CARD = Crc("team00_01_chara_card_for_move"),
    SKILL_GUIDE = Crc("soccer11_15_skill_detail_check_button_guide"),
    SY_PICK = Crc("sy0007"),
    HOLD_TOKEN = -1,                            -- the «handle» of a carried ghost
    CALLBACK = "BasicQOL_TeamPlannerMenu",      -- the global below: the sub window calls it by name
    -- the game's sub window size code by row count (the settings script's GetSubWinSizeAnimeType)
    SIZE = { [1] = 0, [2] = 5, [3] = 1 },
    ROWS = {
      bank = Crc("basicqol_tp_add_bank"),
      plan = Crc("basicqol_tp_plan"),
      unplan = Crc("basicqol_tp_unplan"),
    },
  }
  TP.F = F

  --- The squad on screen: team set, type.
  function F.squad()
    if type(F.set) ~= "number" then return nil, 0 end
    local set, ty = TP.viewed_squad(F.screen)
    if type(set) ~= "number" then return F.set, F.type or 0 end
    return set, ty
  end

  local function closed(menu)
    return VRFW.host.menu_command(VRFW.commands.IS_EXIST_MENU_OBJECT, menu) == false
  end

  local function busy()
    return ask("IsChangeMemberMode") == true or ask("IsSubMenuBusy") == true or VRFW.host.local_value(F.screen, "flag2") == true
  end

  -- Opens the planner window on empty slot `slot`: true when it opened.
  local function open_menu(slot)
    local set, ty = F.squad()
    if type(set) ~= "number" or not TP.info() then return false end
    local rows = {}
    if not closed(F.DOCK_MENU) and TP.retail("FuncCloseFormationMenu") ~= nil then
      rows[#rows + 1] = "bank"
      rows[#rows + 1] = "plan"
    end
    if TP.plans(set, ty)[slot] ~= nil then rows[#rows + 1] = "unplan" end
    if #rows == 0 then return false end
    local ids, enabled, new = {}, {}, {}
    for i, act in ipairs(rows) do ids[i], enabled[i], new[i] = F.ROWS[act], 1, 0 end
    F.rows, F.slot, F.choice = rows, slot, nil
    ask("SetSubMenuBusy", true)
    TP.snd(TP.SY_OK)
    VRFW.host.menu_command(TP.C.LAYER_VISIBLE, F.CURSOR, 0, false)   -- hidden until the window closes
    MENU_DEF.OpenSubWindow(F.CALLBACK, "", #rows, ids, F.SIZE[#rows], F.TITLE_SPRITE, enabled, 0, false, false, 0, 0, new)
    F.state = "menu_opening"
    TP.log("menu: squad", set, ty, "slot", slot, #rows, "row(s)")
    return true
  end

  -- The sub window's answer: the chosen row (0-based), or a negative number when cancelled; the game calls it by its
  -- global name.
  rawset(_ENV, F.CALLBACK, function(row)
    if F.state ~= "menu_opening" and F.state ~= "menu" then return end
    F.choice = type(row) == "number" and row >= 0 and F.rows[row + 1] or nil
    if F.choice ~= nil then VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, F.SUB_WINDOW) end
    F.state = "menu_closing"
  end)

  -- After the window closed: the chosen row's action.
  local function menu_done()
    ask("SetSubMenuBusy", false)
    local act = F.choice
    F.choice, F.state = nil, nil
    VRFW.host.menu_command(TP.C.LAYER_VISIBLE, F.CURSOR, 0, true)
    if act == nil then return end
    local set, ty = F.squad()
    if act == "bank" or act == "plan" then
      -- the dock opens the bank once this screen has closed (its file TP.bank_request)
      VRFW.param.clear(TP.KEY_BANK_SLOT)
      VRFW.param.set(TP.KEY_BANK, set)
      if act == "plan" then VRFW.param.set(TP.KEY_BANK_SLOT, F.slot) end
      TP.log("bank request (" .. act .. "): squad", set, "slot", F.slot)
      ask("FuncCloseFormationMenu")
    else
      TP.set_plan(set, ty, F.slot, 0)
      TP.ghosts(set, ty, F.slot)
      TP.snd(TP.SY_OK)
    end
  end

  -- The focused slot (the coach card is VRFW.team_slots().COACH_SLOT).
  local function focus_slot()
    if ask("IsSelectLeaderCard") == true then return VRFW.team_slots().COACH_SLOT end
    return ask("GetFormationSelectCharaIdx")
  end

  -- X on a ghost of the pitch or the bench: the player carries it (true when picked up).
  local function try_hold()
    if type(F.set) ~= "number" or F.state ~= nil or busy() or ask("IsUniverseCharaMode") == true
        or ask("IsSelectLeaderCard") == true or VRFW.host.menu_command(TP.C.HAS_FOCUS, TP.CARD) ~= true then
      return false
    end
    local set, ty = F.squad()
    if type(set) ~= "number" or not TP.info() then return false end
    local slot = focus_slot()
    local param = TP.plans(set, ty)[slot]
    if param == nil or TP.occupant(set, ty, slot) ~= 0 then return false end
    TP.unghost(slot)
    TP.hold = { set = set, ty = ty, slot = slot, param = param }
    SetFormationHoldCharaIdx(slot)
    SetFormationHoldCharaTeamDockNo(set)
    SetHoldCharaStHandle(F.HOLD_TOKEN)
    StartMemberChangeMode(set)
    VRFW.host.menu_command(TP.C.LAYER_VISIBLE, F.SKILL_GUIDE, 0, false)
    TP.snd(F.SY_PICK)
    TP.log("picked up: squad", set, ty, "slot", slot)
    return true
  end

  -- A real card back on the screen, as the game's SwapChara redraws one.
  local function draw_real(set, ty, h, slot)
    UpdateMemberCharaIconInfoByChrStHdl(h, slot, GetApplyFormationId(), GetCharaFaceType(), 0, IsCaptainChara(h), nil, nil,
      nil, nil, nil, nil, nil, nil, GetCharaTitleAttr(set, ty, h))
  end

  -- Ends the carry of a ghost dropped on slot `target` (`real`: the real card that went to the ghost's old slot).
  local function end_hold(set, ty, target, real)
    local held = TP.hold
    TP.hold = nil
    if held.set == set and held.ty == ty and target ~= held.slot then
      SetFormationHoldCharaIdx(target)
      UpdateHoldCharaOriginPos()
      ResetBlankLayerView(held.slot, false)
      if real ~= nil then
        draw_real(set, ty, real, held.slot)
      else
        UpdateMemberCharaBlankSlot(held.slot, true)
      end
    end
    TerminateMemberChangeMode(rawget(_ENV, "_teamDockTop"))
    TP.alpha(F.MOVE_CARD, 0, 1)
    TP.log("dropped: squad", held.set, held.ty, "slot", held.slot, "-> squad", set, ty, "slot", target,
      real ~= nil and "(real card swapped)" or "")
  end

  -- A real card on the drop slot goes to the carried ghost's old slot and the plan to the drop slot: true when done.
  local function swap_with_real(set, ty, held, target, real)
    if held.set ~= set or held.ty ~= ty then return false end
    if not VRFW.host.command(TP.C.PLACE_CHECK, real, set, held.slot, set, ty) then return false end
    VRFW.host.command(TP.C.PLACE, set, held.slot, set, real, ty)
    if TP.occupant(set, ty, held.slot) ~= real or TP.occupant(set, ty, target) ~= 0 then
      TP.log("squad", set, ty, "real card", real, "not placed on slot", held.slot)
      return false
    end
    if VRFW.host.command(TP.C.MOVE, set, ty, held.slot, set, ty, target) ~= true then
      VRFW.host.command(TP.C.PLACE, set, target, set, real, ty)   -- the plan stayed: the real card goes back
      return false
    end
    return true
  end

  -- The drop of a carried ghost: 0 when it landed, 1 when refused (SwapChara's results).
  local function drop_held()
    local held = TP.hold
    local set, ty = F.squad()
    local target = focus_slot()
    if type(set) ~= "number" or target == VRFW.team_slots().COACH_SLOT then return 1 end
    if held.set == set and held.ty == ty and held.slot == target then
      end_hold(set, ty, target, nil)
      return 0
    end
    local real = TP.occupant(set, ty, target)
    if real == 0 then
      if VRFW.host.command(TP.C.MOVE, held.set, held.ty, held.slot, set, ty, target) ~= true then return 1 end
      end_hold(set, ty, target, nil)
      return 0
    end
    if not swap_with_real(set, ty, held, target, real) then return 1 end
    end_hold(set, ty, target, real)
    return 0
  end

  -- A real card dropped on a ghost: the card takes the slot and the plan moves to the slot it left.
  local function drop_on_plan(orig, a1, a2, set, ty, target)
    local from_set = GetFormationHoldCharaTeamDockNo()
    local from_slot = IsHoldLeaderCard() and VRFW.team_slots().COACH_SLOT or GetFormationHoldCharaIdx()
    if from_set ~= set or from_slot == VRFW.team_slots().COACH_SLOT or target == VRFW.team_slots().COACH_SLOT or TP.occupant(set, ty, from_slot) ~= a1 then
      TP.log("squad", set, ty, "slot", target, "holds a plan with nowhere to go: the drop is refused")
      return 1
    end
    local r = table.pack(orig(a1, a2))
    if r[1] == 0 and TP.occupant(set, ty, target) == a1 and TP.occupant(set, ty, from_slot) == 0 then
      VRFW.host.command(TP.C.MOVE, set, ty, target, set, ty, from_slot)
    end
    pcall(TP.ghosts, set, ty)
    return table.unpack(r, 1, r.n)
  end

  -- Each frame while the dock's X waits for this screen, or the planner window opens or closes.
  local function step()
    local state = F.state
    if state == "auto_move" then
      local layer = ask("IsSelectLeaderCard") == true and TP.LEADER or TP.CARD
      if F.auto_wait:over() then
        F.state = nil
        TP.log("the dock's X was not taken: the screen did not end opening within", F.auto_wait.seconds, "s")
      elseif ask("IsEndOpenAnimeAllDelayInLayers") == true and VRFW.host.menu_command(TP.C.HAS_FOCUS, layer) == true then
        F.state = nil
        OnFunction(F.MOVE_KEY, F.ROW_ARG)
      end
    elseif state == "menu_opening" then
      if VRFW.host.command(VRFW.commands.IS_OPEN_MENU_OBJECT, F.SUB_WINDOW, F.CURSOR) == true then
        VRFW.host.command(F.WINDOW_POSITION, F.WINDOW_X, F.WINDOW_Y)
        F.state = "menu"
      end
    elseif state == "menu_closing" and closed(F.SUB_WINDOW) then
      menu_done()
    end
  end

  TP.wrap(F.screen, "OnInit", function(orig)
    return function(...)
      TP.ghost, F.state = {}, nil
      TP.hold = nil
      F.set, F.type = nil, 0
      if VRFW.param.has(TP.KEY_AUTO_MOVE) then
        VRFW.param.clear(TP.KEY_AUTO_MOVE)
        -- the opening screen gets options.toml [config.team_planner] auto_move_seconds (real seconds) to take the X
        F.state = "auto_move"
        F.auto_wait = VRFW.key_repeat.wait_seconds(VRFW.host.config("BasicQOL", "team_planner.auto_move_seconds", "number"))
        F.auto_wait:start()
      end
      if VRFW.param.has(F.PARAM_DOCK) then F.set = VRFW.param.get(F.PARAM_DOCK) end
      if VRFW.param.has(F.PARAM_TYPE) then F.type = VRFW.param.get(F.PARAM_TYPE) or 0 end
      VRFW.param.clear(TP.KEY_BANK)        -- a request nobody took
      VRFW.param.clear(TP.KEY_BANK_SLOT)
      return orig(...)
    end
  end)

  -- X picks a ghost up; L1 / R1 redraw the ghosts of the next squad.
  TP.wrap(F.screen, "OnFunction", function(orig)
    return function(key, ...)
      if key == F.MOVE_KEY and try_hold() then return 1 end
      local before = key == TP.NEXT_DOCK and F.squad() or nil
      local r = table.pack(orig(key, ...))
      if before ~= nil then
        local set, ty = F.squad()
        if set ~= before then pcall(TP.ghosts, set, ty) end
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  -- frame-calls: works only while F.state names a wait (auto move, planner window opening or closing); idle frames
  -- call nothing
  TP.wrap(F.screen, "Step", function(orig)
    return function(...)
      local r = table.pack(orig(...))
      if F.state ~= nil then
        local ok, err = pcall(step)
        if not ok then
          TP.log("step failed:", tostring(err))
          F.state = nil
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  -- A on an empty slot opens the planner window.
  TP.wrap(F.screen, "OnEnter", function(orig)
    return function(layer, inst, ...)
      if F.state ~= nil then return 1 end
      if (layer == TP.CARD or layer == TP.LEADER) and type(F.set) == "number" and not busy()
          and VRFW.host.menu_command(TP.C.HAS_FOCUS, layer, inst) == true and ask("GetFormationSelectCharaStHdl") == 0 then
        local slot = focus_slot()
        if type(slot) == "number" and open_menu(slot) then return 1 end
      end
      return orig(layer, inst, ...)
    end
  end)

  TP.wrap(F.screen, "SwapChara", function(orig)
    return function(a1, a2, ...)
      if TP.hold ~= nil or a1 == F.HOLD_TOKEN then
        if TP.hold == nil then return 1 end
        return drop_held()
      end
      local set, ty = F.squad()
      if type(set) ~= "number" then return orig(a1, a2, ...) end
      local target = focus_slot()
      if TP.plans(set, ty)[target] ~= nil and TP.occupant(set, ty, target) == 0 then
        return drop_on_plan(orig, a1, a2, set, ty, target)
      end
      local r = table.pack(orig(a1, a2, ...))
      if r[1] == 0 then pcall(TP.ghosts, set, ty) end   -- the game's end of a move sets every card's alpha to 1
      return table.unpack(r, 1, r.n)
    end
  end)

  TP.wrap(F.screen, "TerminateMemberChangeMode", function(orig)
    return function(...)
      local held = TP.hold ~= nil
      TP.hold = nil
      local r = table.pack(orig(...))
      if held then TP.alpha(F.MOVE_CARD, 0, 1) end
      local set, ty = F.squad()
      pcall(TP.ghosts, set, ty)
      return table.unpack(r, 1, r.n)
    end
  end)

  -- The card in the hand: a carried ghost is drawn faded.
  TP.wrap(F.screen, "UpdateMoveHoldCharaChardLayer", function(orig)
    return function(hide, ...)
      local held = TP.hold
      if held == nil then return orig(hide, ...) end
      orig(true)
      if hide ~= true then
        local _, alpha, rarity = TP.info()
        TP.draw_card(F.MOVE_CARD, 0, held.slot, held.param, rarity, alpha)
      end
    end
  end)

  TP.wrap(F.screen, "IsEquipDirectorBadge", function(orig)
    return function(h, ...)
      if h == F.HOLD_TOKEN then return false end
      return orig(h, ...)
    end
  end)

  TP.wrap_card_refresh(F.screen, F.squad)
  -- The screen closes: the plans whose slot the player filled by hand are dropped now, once (TP.drop_filled), never
  -- while cards are drawn.
  VRFW.host.wrap_once("FinalizeMenu", "BasicQOL.team_planner.lineup_close", function(previous, ...)
    local ok, err = pcall(TP.drop_filled)
    if not ok then TP.log("dropping the filled plans failed:", tostring(err)) end
    return previous(...)
  end, { create = true })
end
