  -- the mode, so the retail dock of INAROGUE's slot is the run's squad screen.
  local IRD = {
    SLOT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_SLOT@,           -- () -> rogueSlot, active, returnSlot, rogueHasGame
    BANK_COUNT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_BANK_COUNT@,  -- () -> count, capacity, slot, budget
    BANK_GET = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_BANK_GET@,
    PICK_STATE = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_PICK_STATE@,  -- (uid) -> picked, starter cost (fragments applied), ...
    STARTER = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_STARTER_INFO@,   -- () -> budget, ...
    RUN_INFO = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_INFO@,      -- () -> exists, ...
    RESUME = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_RESUME@,
    SET_SLOT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_SET_SLOT@,  -- (slot, uid, hdl) -> code
    GET_VS = @crc:CMND_GET_VS_USE_TEAM_SET@,                  -- CMND_GET_VS_USE_TEAM_SET
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,                    -- CMND_SET_MENU_TEXT_STRING (layer, node, text, idx)
    SE = @crc:CMND_SND_PLAY_SE@, SE_NG = @crc:sy0003@,  -- sy0003
    GET_BYTE = @crc:CMND_GET_GLOBAL_BYTE_FLAG@, SET_BYTE = @crc:CMND_SET_GLOBAL_BYTE_FLAG@,
    F_DOCK = @crc:VictoryRoadDeluxe.InaRogue.layer@,
    on = false, run = false, set = 0, frames = 0, text = "", spent = 0, budget = 0, foreign = 0, logs = 0, map = nil,
    why = 0,
    T = {
      MATCH11 = {@crc:inarogue_ird_match11@},
      MATCH5 = {@crc:inarogue_ird_match5@},
      POINTS = {@crc:inarogue_ird_points@},
      OVER = {@crc:inarogue_ird_over@},
      FOREIGN = {@crc:inarogue_ird_foreign@},
      BACK_MAP = {@crc:inarogue_ird_back_map@},
      BACK_PLAY = {@crc:inarogue_ird_back_play@},
      NEXT = {@crc:inarogue_ird_next@},
    },
  }

  -- Returns a menu_text row in the game's language ("" when missing).
  function IRD.tx(t, ...)
    local s = VRFW.host.command(@crc:CMND_TEXT_GET@, t[1])
    local ok = s ~= nil
    if not ok or type(s) ~= "string" then
      s = ""
    end
    return VRFW.text_fold.fill_template(s, ...)
  end

  function IRD.log(...)
    IRD.flush_unwrapped()
    if IRD.logs < 80 then
      IRD.logs = IRD.logs + 1
      VRFW.logger.new("inarogue dock")(...)
    end
  end

  --@lib vrfw_menu_kit.lua#call

  function IRD.check()
    IRD.flush_unwrapped()
    local rs, act = call(IRD.SLOT)
    IRD.on = type(rs) == "number" and rs == act
    IRD.checked = true
    if IRD.on then
      IRD.run = call(IRD.RUN_INFO) == true
      IRD.set = call(IRD.GET_VS) or 0
    end
    return IRD.on
  end

  function IRD.seen()
    local p = call(IRD.GET_BYTE, IRD.F_DOCK)
    if type(p) == "number" and p >= 1 and p <= 5 then
      call(IRD.SET_BYTE, IRD.F_DOCK, p + 10)
      IRD.why = p
    elseif type(p) == "number" and p >= 11 and p <= 15 then
      IRD.why = p - 10
    end
    IRD.log("seen, request", p, "run", IRD.run, "vs set", IRD.set)
  end

  -- Returns the script stem of this patch file.
  IRD.STEM = (function()
    local f = type(VRFW.patch) == "table" and VRFW.patch.file or nil
    local dir = type(f) == "string" and f:match("([^/]+)/[^/]+$") or nil
    return dir ~= nil and (dir:gsub("_%d+%.%d+[%.%d]*$", "")) or nil
  end)()
  IRD.unwrapped = {}   -- names IRD.wrap could not wrap, logged once by IRD.flush_unwrapped

  function IRD.flush_unwrapped()
    if IRD.unwrapped[1] ~= nil and type(funcLuaCommand) == "function" then
      local names = table.concat(IRD.unwrapped, ", ")
      IRD.unwrapped = {}
      VRFW.logger.new("inarogue dock")(tostring(IRD.STEM), "not wrapped (not a function here):", names)
    end
  end

  function IRD.wrap(name, make)
    local ok = VRFW.host.wrap(name, make, {level = 2})
    if not ok then
      IRD.unwrapped[#IRD.unwrapped + 1] = name
    end
    return ok
  end

  function IRD.bank()
    if IRD.map ~= nil then
      return IRD.map
    end
    local m = {}
    local n = call(IRD.BANK_COUNT)
    n = type(n) == "number" and n or 0
    for i = 0, n - 1 do
      local ok, uid, param = call(IRD.BANK_GET, i, 0)
      if ok == true and type(param) == "number" then
        local _, cost = call(IRD.PICK_STATE, uid)
        m[param] = {uid = uid, cost = type(cost) == "number" and cost or 0}
      end
    end
    IRD.map = m
    IRD.log("bank map", n, "players")
    return m
  end

  function IRD.entry(hdl)
    if type(hdl) ~= "number" or hdl == 0 then
      return nil
    end
    local param = call(VRFW.commands.CHARA_STATUS, hdl, 4)
    if type(param) ~= "number" then
      return nil
    end
    return IRD.bank()[param]
  end

  function IRD.hdl(pos, team)
    local idx = pos
    if pos ~= 19 then
      local ok, i = call(VRFW.commands.TEAM_POSITION_MEMBER, IRD.set, team or 0, pos)
      if ok ~= true or type(i) ~= "number" then
        return 0
      end
      idx = i
    end
    local ok2, h = call(VRFW.commands.TEAM_SET_MEMBER, IRD.set, team or 0, idx, 0)
    if ok2 ~= true or type(h) ~= "number" then
      return 0
    end
    return h
  end

  function IRD.place(hdl, pos, team, from)
    from = from or 16
    local ok, code = call(VRFW.commands.TEAM_PLACE_CHECK, hdl, IRD.set, pos, from, team)
    if ok ~= true then
      IRD.log("place refused by the retail check", hdl, "pos", pos, "team", team, "code", tostring(code))
      return false
    end
    call(VRFW.commands.TEAM_PLACE, IRD.set, pos, from, hdl, team)
    return IRD.hdl(pos, team) == hdl
  end

  function IRD.link5()
    if not IRD.on or type(IRD.set) ~= "number" or IRD.set < 0 or IRD.set >= 16 then
      return 0
    end
    local T = {[0] = {pos = {}, where = {}}, [1] = {pos = {}, where = {}}}
    for team = 0, 1 do
      for pos = 0, 19 do
        local h = IRD.hdl(pos, team)
        if h ~= 0 then
          T[team].pos[pos], T[team].where[h] = h, pos
        end
      end
    end
    local function free(team, a, b)
      for p = a, b do
        if T[team].pos[p] == nil then
          return p
        end
      end
      return nil
    end
    local n = 0
    for h, p in pairs(T[0].where) do
      if p ~= 19 and T[1].where[h] == nil then
        local q = p >= 16 and free(1, 16, 18) or free(1, 0, 15)
        if q ~= nil and IRD.place(h, q, 1, IRD.set) then
          T[1].pos[q], T[1].where[h] = h, q
          n = n + 1
          IRD.log("link: 11v11 pos", p, "-> 5v5 pos", q)
        end
      end
    end
    for h, p in pairs(T[1].where) do
      if p ~= 19 and T[0].where[h] == nil then
        local q = p >= 16 and free(0, 16, 18) or free(0, 0, 15)
        if q ~= nil and IRD.place(h, q, 0, IRD.set) then
          T[0].pos[q], T[0].where[h] = h, q
          IRD.log("link: 5v5 pos", p, "-> 11v11 pos", q)
        else
          call(VRFW.commands.TEAM_PLACE, 16, p, IRD.set, h, 1)
          T[1].pos[p], T[1].where[h] = nil, nil
          IRD.log("link: 5v5-only player without room in the 11v11: back to the bank", h)
        end
        n = n + 1
      end
    end
    for hole = 0, 4 do
      if T[1].pos[hole] == nil then
        local best, rank = nil, nil
        for p = 1, 15 do
          local h = T[1].pos[p]
          local p0 = h ~= nil and T[0].where[h] or nil
          if h ~= nil and (p >= 5 or (hole == 0 and p0 == 0)) then
            local r = 1000 + p
            if hole == 0 and p0 == 0 then
              r = 0
            elseif p0 ~= nil and p0 >= 1 and p0 <= 10 then
              r = 100 + p0
            end
            if rank == nil or r < rank then
              best, rank = h, r
            end
          end
        end
        if best ~= nil then
          local from = T[1].where[best]
          if IRD.place(best, hole, 1, IRD.set) then
            T[1].pos[from], T[1].pos[hole], T[1].where[best] = nil, best, hole
            n = n + 1
            IRD.log("link: 5v5 hole", hole, "<- 5v5 pos", from, "11v11 pos", tostring(T[0].where[best]))
          end
        end
      end
    end
    return n
  end

  IRD.FORM11_DEFAULT, IRD.FORM5_DEFAULT = @crc:btl_fm000001@, 712431653
  IRD.GET_INFO, IRD.SET_INFO = @crc:CMND_GET_TEAM_SET_INFO@, @crc:CMND_SET_TEAM_SET_INFO@            -- CMND_GET / SET_TEAM_SET_INFO (set, team, field, ...)
  function IRD.fix_forms()
    if not IRD.on or type(IRD.set) ~= "number" or IRD.set < 2 or IRD.set > 12 then
      return 0
    end
    local n = 0
    local got, f = VRFW.host.command(IRD.GET_INFO, IRD.set, 0, 4)
    local ok = got ~= nil
    if ok and got == true and (type(f) ~= "number" or f == 0 or VRFW.formation.is_five_a_side(f)) then
      VRFW.host.command(IRD.SET_INFO, IRD.set, 0, 3, IRD.FORM11_DEFAULT)
      IRD.log("11v11 team had formation", tostring(f), "-> 4-4-2 Diamante")
      n = n + 1
    end
    got, f = VRFW.host.command(IRD.GET_INFO, IRD.set, 1, 4)
    ok = got ~= nil
    if ok and got == true and VRFW.formation.is_five_a_side(f) == false then
      VRFW.host.command(IRD.SET_INFO, IRD.set, 1, 3, IRD.FORM5_DEFAULT)
      IRD.log("5v5 team had formation", tostring(f), "-> Formacion en Y")
      n = n + 1
    end
    return n
  end

  -- counts and points of the VS team (positions 0-10 starters, 11-15 bench, 16-18 managers, 19 coach)
  function IRD.points()
    local st, be, ma, co, spent, foreign = 0, 0, 0, 0, 0, 0
    for pos = 0, 19 do
      local h = IRD.hdl(pos)
      if h ~= 0 then
        local e = IRD.entry(h)
        if e ~= nil then
          spent = spent + e.cost
        else
          foreign = foreign + 1
        end
        if pos <= 10 then
          st = st + 1
        elseif pos <= 15 then
          be = be + 1
        elseif pos <= 18 then
          ma = ma + 1
        else
          co = 1
        end
      end
    end
    local budget = call(IRD.STARTER)
    IRD.spent, IRD.foreign = spent, foreign
    IRD.budget = type(budget) == "number" and budget or 0
    return st, be, ma, co, spent, IRD.budget
  end

  function IRD.budget_on()
    return IRD.on and not IRD.run
  end

  function IRD.points_text()
    if not IRD.budget_on() then
      return "INAROGUE"
    end
    return IRD.tx(IRD.spent > IRD.budget and IRD.T.OVER or IRD.T.POINTS, IRD.spent, IRD.budget)
  end

  function IRD.pachanga()
    return (FootballReforged ~= nil and type(FootballReforged.friendly_dock) == "table") and type(FootballReforged.friendly_dock.pachanga) == "function" and FootballReforged.friendly_dock.pachanga() == true
  end

  -- starters of the 5v5 team (positions 0-4 of team 1)
  function IRD.starters5()
    local n = 0
    for pos = 0, 4 do
      if IRD.hdl(pos, 1) ~= 0 then
        n = n + 1
      end
    end
    return n
  end

  function IRD.summary()
    local st, be = IRD.points()
    local s
    if IRD.pachanga() then
      s = IRD.tx(IRD.T.MATCH5, IRD.starters5(), st + be)
    else
      s = IRD.tx(IRD.T.MATCH11, st, st + be)
    end
    if IRD.budget_on() then
      s = s .. " · " .. IRD.points_text()
    end
    if IRD.foreign > 0 then
      s = s .. " · " .. IRD.tx(IRD.T.FOREIGN)
    end
    if IRD.why == 3 and IRD.rival ~= nil then
      s = s .. " · " .. IRD.tx(IRD.T.NEXT, IRD.rival, IRD.level or 0)
    end
    return s .. " · " .. IRD.tx(IRD.why == 3 and IRD.T.BACK_PLAY or IRD.T.BACK_MAP)
  end
