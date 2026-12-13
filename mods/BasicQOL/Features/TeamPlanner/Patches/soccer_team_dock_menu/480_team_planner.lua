-- Team dock: planned players join their squads on entry, ghosts are drawn in the squads, a squad with ghosts cannot
-- become the active one, X on a card hands the move to the lineup screen, and the planner's bank requests open the bank.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if VRFW.host ~= nil and BasicQOL.team_planner ~= nil and BasicQOL.team_planner.D == nil then
  local TP = BasicQOL.team_planner
  local ask = TP.ask
  local D = {
    screen = "soccer_team_dock_menu",
    SET_ACTIVE = VRFW.menu_keys.SET_ACTIVE_TEAM, -- OnFunction: make the shown squad the active one
    ATTACH_FORMATION = VRFW.crc32("team01_03_attach_formation"),
    LEFT = VRFW.crc32("left"),                  -- OnFunction's second argument of L1
    X_KEY = VRFW.menu_keys.NAME_FORM_KEY,       -- OnFunction: X on a card (the game's name form key)
  }
  TP.D = D

  local function squad()
    return TP.viewed_squad(D.screen)
  end

  TP.wrap(D.screen, "OnInit", function(orig)
    return function(...)
      TP.ghost = {}
      D.move_open = nil
      VRFW.param.clear(TP.KEY_AUTO_MOVE)
      local ok, n = pcall(TP.assign_all)
      D.assigned = ok and n or 0
      if not ok then TP.log("assignment failed:", tostring(n)) end
      return orig(...)
    end
  end)

  TP.wrap(D.screen, "Step", function(orig)
    return function(...)
      local r = table.pack(orig(...))
      if D.move_open ~= nil then
        local ok, err = coroutine.resume(D.move_open)
        if not ok then TP.log("formation open failed:", tostring(err)) end
        if not ok or coroutine.status(D.move_open) == "dead" then D.move_open = nil end
      end
      if (D.assigned or 0) > 0 then
        local n = D.assigned
        D.assigned = 0
        TP.msg("assigned", n)
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  TP.wrap_card_refresh(D.screen, squad)

  TP.wrap(D.screen, "UpdateFormationInfo", function(orig)
    return function(...)
      local r = table.pack(orig(...))
      local set, ty = squad()
      pcall(TP.ghosts, set, ty)
      return table.unpack(r, 1, r.n)
    end
  end)

  -- The lock view resets every card's alpha: the ghosts fade again.
  TP.wrap(D.screen, "UpdateViewMenuByLock", function(orig)
    return function(...)
      local r = table.pack(orig(...))
      if next(TP.ghost) ~= nil then
        local usable, alpha = TP.info()
        if usable then
          for slot in pairs(TP.ghost) do
            local layer, inst = TP.card_of(slot)
            TP.alpha(layer, inst, alpha)
          end
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  -- X on a card of a squad with ghosts: the lineup screen opens and takes the move (true when it does).
  local function open_for_move()
    if D.move_open ~= nil or ask("IsChangeMemberMode") ~= false then return false end
    local editor = VRFW.team_editor
    if type(editor) == "table" and type(editor.foreign) == "function" and editor.foreign() ~= nil then return false end
    local leader = VRFW.host.menu_command(TP.C.HAS_FOCUS, TP.LEADER) == true
    if not leader and VRFW.host.menu_command(TP.C.HAS_FOCUS, TP.CARD) ~= true then return false end
    local set, ty = squad()
    if not TP.has_ghosts(set, ty) then return false end
    local row = leader and 0 or VRFW.host.menu_command(VRFW.commands.FOCUS_INDEX, TP.CARD)
    if type(row) ~= "number" then return false end
    local slot = leader and VRFW.team_slots().COACH_SLOT or row
    if TP.occupant(set, ty, slot) == 0 and (leader or TP.plans(set, ty)[slot] == nil) then return false end
    VRFW.param.set(TP.KEY_AUTO_MOVE, 1)
    TP.log("X on squad", set, ty, "slot", slot, ": the lineup screen takes the move")
    local layer = leader and TP.LEADER or TP.CARD
    local co, main = coroutine.running()
    if co ~= nil and not main then
      OnEnter(layer, row)
    else
      D.move_open = coroutine.create(function() OnEnter(layer, row) end)
    end
    return true
  end

  TP.wrap(D.screen, "OnFunction", function(orig)
    return function(key, ...)
      if key == D.X_KEY and open_for_move() then return 1 end
      D.setting_active = key == D.SET_ACTIVE
      local r = table.pack(orig(key, ...))
      D.setting_active = false
      return table.unpack(r, 1, r.n)
    end
  end)

  -- A squad with ghosts cannot play.
  TP.wrap(D.screen, "CanActiveTeam", function(orig)
    return function(set, ...)
      local r = table.pack(orig(set, ...))
      local _, ty = squad()
      if r[1] and TP.has_ghosts(set, ty) then
        if D.setting_active then TP.msg("refuse_active") end
        return false
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  -- The dock cannot be left while the active squad has ghosts.
  TP.wrap(D.screen, "OnBack", function(orig)
    return function(key, ...)
      local moving = key == D.ATTACH_FORMATION and ask("IsChangeMemberMode") == true
      if not moving then
        local active = VRFW.host.command(TP.C.VS_TEAM)
        if type(active) == "number" and TP.has_ghosts(active, 0) then
          TP.snd(TP.SY_ERROR)
          TP.msg("refuse_leave")
          return 1
        end
      end
      return orig(key, ...)
    end
  end)

  -- Opens the game's bank (OpenCharaBank) for squad (set, ty); with `slot` the bank plans that slot.
  local function open_bank(set, ty, slot)
    VRFW.param.clear(TP.KEY_PLAN)
    if slot ~= nil then VRFW.param.set(TP.KEY_PLAN, TP.plan_code(set, ty, slot)) end
    OpenCharaBank()
    VRFW.param.clear(TP.KEY_PLAN)   -- the bank has closed
    if slot ~= nil then VRFW.host.command(TP.C.BANK_PLAN, false) end
  end

  -- Shows squad `set` on the dock: true when it moved there.
  local function take_squad(set)
    if not VRFW.host.set_local(D.screen, "n5", set) then return false end
    ask("SetShowTeamDockNo", set)
    pcall(function() SetFormationId(GetTeamDockFormationId()) end)
    return true
  end

  -- Redraws squad `set` through the dock's own L1 (its guards can refuse a direct redraw).
  local function redraw_squad(set)
    if TP.retail("OnFunction") == nil or not VRFW.host.set_local(D.screen, "n5", set + 1) then return end
    local ok, err = pcall(OnFunction, TP.NEXT_DOCK, D.LEFT)
    if not ok then TP.log("squad redraw failed:", tostring(err)) end
    if squad() ~= set then VRFW.host.set_local(D.screen, "n5", set) end
  end

  -- Runs a bank request of the lineup screen once the dock takes input again (inside a coroutine).
  local function bank_request(from)
    if not VRFW.param.has(TP.KEY_BANK) then return end
    local co, main = coroutine.running()
    if co == nil or main then return end
    local set = VRFW.param.get(TP.KEY_BANK)
    local slot = VRFW.param.has(TP.KEY_BANK_SLOT) and VRFW.param.get(TP.KEY_BANK_SLOT) or nil
    VRFW.param.clear(TP.KEY_BANK)
    VRFW.param.clear(TP.KEY_BANK_SLOT)
    local current, ty = squad()
    if TP.retail("OpenCharaBank") == nil or type(set) ~= "number" then
      TP.log("bank request of squad", tostring(set), "dropped")
      return
    end
    local moved = current ~= nil and current ~= set
    if moved and not take_squad(set) then
      TP.log("bank request of squad", tostring(set), "dropped (dock on", tostring(current), ", not movable)")
      return
    end
    TP.log("bank request of squad", set, slot ~= nil and ("plan of slot " .. tostring(slot)) or "add", "at", from)
    open_bank(set, ty, slot)
    if moved then redraw_squad(set) end
    -- the player chosen in the bank lands in the slot
    local redraw = TP.retail("UpdateFormationInfo")
    if redraw ~= nil then
      local ok, err = pcall(redraw)
      if not ok then TP.log("redraw after the bank failed:", tostring(err)) end
    end
    local active = VRFW.host.local_value(D.screen, "n4")
    ask("SetActiveDockBackground", active ~= nil and active == set)
  end

  for _, point in ipairs({ "OnEnter", "OnDecideFocus" }) do
    TP.wrap(D.screen, point, function(orig)
      return function(...)
        local r = table.pack(orig(...))
        bank_request(point)
        return table.unpack(r, 1, r.n)
      end
    end)
  end
  -- The screen closes: the plans whose slot the player filled by hand are dropped now, once (TP.drop_filled), never
  -- while cards are drawn.
  VRFW.host.wrap_once("FinalizeMenu", "BasicQOL.team_planner.dock_close", function(previous, ...)
    local ok, err = pcall(TP.drop_filled)
    if not ok then TP.log("dropping the filled plans failed:", tostring(err)) end
    return previous(...)
  end, { create = true })
end
