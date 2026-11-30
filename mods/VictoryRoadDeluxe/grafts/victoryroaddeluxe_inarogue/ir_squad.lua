local DK = {
  DELETE = 1893455737,
  GET_VS = @crc:CMND_GET_VS_USE_TEAM_SET@,         -- CMND_GET_VS_USE_TEAM_SET
  RL_CHARA = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_CHARA@,             -- (param) -> tier, cost, inPool, stat, card, element, position (1 GK)
  BANK_COUNT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_BANK_COUNT@,      -- () -> count, capacity, slot, budget, rosterLimit (nil = DK.MAX)
  BANK_GET = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_BANK_GET@,
  PICK_STATE = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_PICK_STATE@,      -- (uid) -> picked, starter cost (fragments applied)
  TEAM_RESET = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_TEAM_RESET@,      -- () -> budget
  TEAM_SET = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_TEAM_SET@,          -- (slot, uid) -> code, spent, budget
  TEAM_INFO = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_TEAM_INFO@,        -- () -> starters, bench, managers, coach, spent, budget, form, ready
  TEAM_COMMIT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_TEAM_COMMIT@,    -- (seed) -> code, seed
  SET_SLOT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_SET_SLOT@,      -- (slot, uid, hdl) -> code
  GET_BYTE = @crc:CMND_GET_GLOBAL_BYTE_FLAG@, SET_BYTE = @crc:CMND_SET_GLOBAL_BYTE_FLAG@,
  F_DOCK = 4108793520,
  R_START = 1, R_RUN = 2, R_MATCH = 3,
  R_PLAYED = 23,
  R_EDIT = 4,
  ORIGIN_MAP = {[3] = true, [5] = true},
  R_PLAY = 5,
                               -- Team commands that reserve a match at once (rogue_dock).
  GET_INFO = @crc:CMND_GET_TEAM_SET_INFO@, SET_INFO = @crc:CMND_SET_TEAM_SET_INFO@,   -- CMND_GET / SET_TEAM_SET_INFO (set, team, field, ...)
  UNIFORM = @crc:CMND_VRFW_TEAM_UNIFORM@,       -- CMND_VRFW_TEAM_UNIFORM (set, team) -> ok, uniformId
  ADD_ITEM = @crc:CMND_ADD_ITEM_ONLY@,       -- CMND_ADD_ITEM_ONLY (item, n)
  KIT_ITEM = 2621380092, KIT_UNIFORM = 2665184252, EMBLEM = 3485768072, NAME = "INAROGUE",
  TT = {
    SAVED = {@crc:inarogue_ir_team_saved@},
    FIX = {@crc:inarogue_ir_team_fix@},
    ASK_OPEN = {@crc:inarogue_ir_team_ask_open@},
  },
  AVATAR = 4096,
  MAX = 1000,                  -- most bank players created for the run start (the save holds ~5,300)
  -- the run team's texts (text\rows\rogue_screens.toml)
  T_NO_PARTY = {@crc:VictoryRoadDeluxe.InaRogue.dock.no_party@},
  T_NO_PLAYERS = {@crc:VictoryRoadDeluxe.InaRogue.dock.no_players@},
  T_DONE = {@crc:VictoryRoadDeluxe.InaRogue.dock.done@},
  T_ROSTER = {@crc:VictoryRoadDeluxe.InaRogue.dock.roster@},
  T_NOT_OPENED = {@crc:VictoryRoadDeluxe.InaRogue.dock.not_opened@},
  KEY_TRY = 835590157,
  T_FEW = {@crc:VictoryRoadDeluxe.InaRogue.dock.few@},
  T_FOREIGN = {@crc:VictoryRoadDeluxe.InaRogue.dock.foreign@},
  T_OVER = {@crc:VictoryRoadDeluxe.InaRogue.dock.over@},
  T_BACK = {@crc:VictoryRoadDeluxe.InaRogue.dock.back@},
  T_ASK_START_COACH = {@crc:VictoryRoadDeluxe.InaRogue.dock.ask_start_coach@},
  T_ASK_START = {@crc:VictoryRoadDeluxe.InaRogue.dock.ask_start@},
  T_CANCEL = {@crc:VictoryRoadDeluxe.InaRogue.dock.cancel@},
  T_ERROR = {@crc:VictoryRoadDeluxe.InaRogue.dock.error@},
}

local function DK_Byte(v)
  if v == nil then
    return Int(Call(DK.GET_BYTE, DK.F_DOCK))
  end
  Call(DK.SET_BYTE, DK.F_DOCK, v)
  return v
end

local function DK_Handles()
  local out = {}
  for bank = 0, 1 do
    local n = Int(Call(RL_PARTY_COUNT, bank))
    for i = 0, n - 1 do
      local h = Int(Call(RL_PARTY_HDL, bank, i))
      if h ~= 0 then
        table.insert(out, h)
      end
    end
  end
  return out
end

local function DK_Purge(keep)
  local deleted, kept = 0, 0
  for _, h in ipairs(DK_Handles()) do
    if Call(VRFW.commands.HAS_ATTRIBUTE, h, DK.AVATAR) == true or (keep ~= nil and keep[h]) then
      kept = kept + 1
    else
      Call(DK.DELETE, h)
      deleted = deleted + 1
      if deleted % 20 == 0 then
        coroutine.yield()
      end
    end
  end
  local left = #DK_Handles()
  Log("purge: deleted", deleted, "kept", kept, "owned now", left)
  return deleted
end

local function DK_Create(param)
  local h, answer = VictoryRoadDeluxe.InaRogue.RunPlayers.create(param)
  if h == 0 then
    Log("create", param, "ADD_PARTY FAILED", tostring(answer))
  end
  return h
end

-- Returns the handle at position `pos` of team `team` (0 is 11v11, 1 is 5v5) of `set` (19 is the coach, by index).
local function DK_HdlAt(set, team, pos)
  local idx = pos
  if pos ~= 19 then
    local ok, i = Call(VRFW.commands.TEAM_POSITION_MEMBER, set, team, pos)
    if ok ~= true or type(i) ~= "number" then
      return 0
    end
    idx = i
  end
  local ok2, h = Call(VRFW.commands.TEAM_SET_MEMBER, set, team, idx, 0)
  return (ok2 == true and type(h) == "number") and h or 0
end

-- Places a character with the retail SwapChara.
local function DK_Place(hdl, set, pos, team, from)
  from = from or 16
  local ok, code = Call(VRFW.commands.TEAM_PLACE_CHECK, hdl, set, pos, from, team)
  if ok ~= true then
    Log("place refused by the retail check: hdl", hdl, "set", set, "pos", pos, "team", team, "from", from, "code", tostring(code))
    return false
  end
  Call(VRFW.commands.TEAM_PLACE, set, pos, from, hdl, team)
  local got = DK_HdlAt(set, team, pos)
  if got ~= hdl then
    Log("place did not take: hdl", hdl, "set", set, "pos", pos, "team", team, "from", from, "now", got)
    return false
  end
  return true
end

-- Reads positions 0-18 (and the coach, index 19) of both teams.
local function DK_Teams(set)
  local T = {[0] = {pos = {}, where = {}}, [1] = {pos = {}, where = {}}}
  for team = 0, 1 do
    for pos = 0, 19 do
      local h = DK_HdlAt(set, team, pos)
      if h ~= 0 then
        T[team].pos[pos] = h
        T[team].where[h] = pos
      end
    end
  end
  return T
end

-- first free position of `team` in [a, b] (nil = none)
local function DK_Free(T, team, a, b)
  for p = a, b do
    if T[team].pos[p] == nil then
      return p
    end
  end
  return nil
end

-- Links the 5v5 team to the 11v11 team.
local function DK_Link5(set)
  if type(set) ~= "number" or set < 0 or set >= 16 then
    return 0
  end
  local T = DK_Teams(set)
  local n = 0
  for h, p in pairs(T[0].where) do
    if p ~= 19 and T[1].where[h] == nil then
      local q = p >= 16 and DK_Free(T, 1, 16, 18) or DK_Free(T, 1, 0, 15)
      if q ~= nil and DK_Place(h, set, q, 1, set) then
        T[1].pos[q], T[1].where[h] = h, q
        n = n + 1
        Log("link: 11v11 pos", p, "hdl", h, "-> 5v5 pos", q)
      end
    end
  end
  for h, p in pairs(T[1].where) do
    if p ~= 19 and T[0].where[h] == nil then
      local q = p >= 16 and DK_Free(T, 0, 16, 18) or DK_Free(T, 0, 0, 15)
      if q ~= nil and DK_Place(h, set, q, 0, set) then
        T[0].pos[q], T[0].where[h] = h, q
        Log("link: 5v5 pos", p, "hdl", h, "-> 11v11 pos", q)
      else
        Call(VRFW.commands.TEAM_PLACE, 16, p, set, h, 1)
        T[1].pos[p], T[1].where[h] = nil, nil
        Log("link: 5v5-only hdl", h, "has no room in the 11v11: back to the bank")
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
        -- Handles the goal position.
        if h ~= nil and (p >= 5 or (hole == 0 and p0 == 0)) then
          local r = 1000 + p                                  -- any other 5v5 bench player, by 5v5 position
          if hole == 0 and p0 == 0 then
            r = 0                                             -- the goalkeeper hole: the 11v11 goalkeeper
          elseif p0 ~= nil and p0 >= 1 and p0 <= 10 then
            r = 100 + p0                                      -- an 11v11 starter, in 11v11 position order
          end
          if rank == nil or r < rank then
            best, rank = h, r
          end
        end
      end
      if best ~= nil then
        local from = T[1].where[best]
        if DK_Place(best, set, hole, 1, set) then
          T[1].pos[from], T[1].pos[hole], T[1].where[best] = nil, best, hole
          n = n + 1
          Log("link: 5v5 hole", hole, "<- 5v5 pos", from, "hdl", best, "11v11 pos", tostring(T[0].where[best]))
        end
      end
    end
  end
  if n > 0 then
    Log("link: 11v11 / 5v5 of set", set, "linked,", n, "change(s)")
  end
  return n
end

local function DK_RosterLimit()
  local limit = select(5, Call(DK.BANK_COUNT))
  if type(limit) == "number" and limit > 0 then
    return limit
  end
  return DK.MAX
end

local function DK_BankMap()
  local m, list = {}, {}
  local n = Int(Call(DK.BANK_COUNT))
  for i = 0, n - 1 do
    local ok, uid, param = Call(DK.BANK_GET, i, 0)
    if ok == true and type(param) == "number" then
      local _, cost = Call(DK.PICK_STATE, uid)
      local e = {uid = Int(uid), param = param, cost = Int(cost)}
      m[param] = e
      table.insert(list, e)
    end
    if i % 200 == 199 then
      coroutine.yield()
    end
  end
  return m, list
end

local function DK_ReadTeam(vs, team, map)
  map = map or DK_BankMap()
  local t = {slots = {}, st = 0, be = 0, ma = 0, co = 0, spent = 0, foreign = 0, n = 0}
  for pos = 0, 19 do
    local idx = pos
    if pos ~= 19 then
      local ok, i = Call(VRFW.commands.TEAM_POSITION_MEMBER, vs, team or 0, pos)
      idx = (ok == true and type(i) == "number") and i or -1
    end
    local h = 0
    if idx >= 0 then
      local ok2, hh = Call(VRFW.commands.TEAM_SET_MEMBER, vs, team or 0, idx, 0)
      h = (ok2 == true and type(hh) == "number") and hh or 0
    end
    if h ~= 0 then
      local e = map[Call(VRFW.commands.CHARA_STATUS, h, 4) or 0]
      t.slots[pos] = {hdl = h, uid = e and e.uid or 0, cost = e and e.cost or 0}
      t.n = t.n + 1
      if e == nil then
        t.foreign = t.foreign + 1
      else
        t.spent = t.spent + e.cost
      end
      if pos <= 10 then
        t.st = t.st + 1
      elseif pos <= 15 then
        t.be = t.be + 1
      elseif pos <= 18 then
        t.ma = t.ma + 1
      else
        t.co = 1
      end
    end
  end
  return t
end

-- Builds a first eleven that fits the points (the user changes it in the dock).
local function DK_AutoFill(made, vs, budget)
  local gk, field = nil, {}
  for _, e in ipairs(made) do
    local pos = select(7, Call(DK.RL_CHARA, e.param))
    e.role = Int(pos)
    if e.role == 1 then
      if gk == nil or e.cost < gk.cost then
        if gk ~= nil then
          table.insert(field, gk)
        end
        gk = e
      else
        table.insert(field, e)
      end
    else
      table.insert(field, e)
    end
  end
  table.sort(field, function(a, b)
    if a.cost ~= b.cost then
      return a.cost < b.cost
    end
    return a.uid < b.uid
  end)
  local spent, pick = 0, {}
  if gk ~= nil and gk.cost <= budget then
    spent = gk.cost
  else
    gk = nil
  end
  for _, e in ipairs(field) do
    if #pick >= (gk and 10 or 11) then
      break
    end
    if spent + e.cost <= budget then
      spent = spent + e.cost
      table.insert(pick, e)
    end
  end
  local order = {[4] = 1, [3] = 2, [2] = 3}   -- DF, MF, FW
  table.sort(pick, function(a, b)
    return (order[a.role] or 4) < (order[b.role] or 4)
  end)
  if gk == nil and #pick > 0 then
    gk = table.remove(pick, 1)
  end
  local placed = 0
  for pos, e in ipairs(gk and {gk, table.unpack(pick)} or {}) do
    local ok = DK_Place(e.hdl, vs, pos - 1, 0)
    placed = placed + (ok and 1 or 0)
    Log("auto eleven pos", pos - 1, "uid", e.uid, "cost", e.cost, "role", e.role, "placed", tostring(ok))
  end
  Log("auto eleven:", placed, "placed,", spent, "of", budget, "points")
  DK_Link5(vs)
end

function DK.roster()
  if not SL.rogue then
    return false
  end
  if Int(Call(RL_PARTY_COUNT, 0)) < 0 then
    Log("roster refused: CMND_VICTORYROADDELUXE_INAROGUE_RL_PARTY_COUNT unavailable")
    Message(T(DK.T_NO_PARTY))
    return false
  end
  local deleted = DK_Purge()
  local _, list = DK_BankMap()
  local limit = DK_RosterLimit()
  local made = {}
  for i, e in ipairs(list) do
    if i > limit then
      Log("roster: bank has", #list, "players, only the first", limit, "are created")
      break
    end
    e.hdl = DK_Create(e.param)
    if e.hdl ~= 0 then
      table.insert(made, e)
    end
    if i % 10 == 0 then
      coroutine.yield()
    end
  end
  local vs = Int(Call(DK.GET_VS))
  local budget = Int(Call(RL_STARTER))
  Log("roster: created", #made, "of", #list, "bank players, purged", deleted, "vs set", vs, "budget", budget)
  if #made == 0 then
    Message(T(DK.T_NO_PLAYERS))
    return false
  end
  DK_AutoFill(made, vs, budget)
  Message(T(DK.T_ROSTER, #made, budget))
  return true
end

-- Opens the retail "Plantilla de equipo".
function DK.open(why)
  DK_Byte(why)
  VRFW.param.set(DK.KEY_TRY, why)
  Log("open the retail team dock, request", why)
  IRM.FadeOut()
  local how = type(VRFW.reset) == "table" and VRFW.reset.straight({ menu = "soccer_team_dock_menu", bgm_stop = true,
    need_carry = true, log = function(text) Log("team dock:", text) end }) or "refused"
  Log("team dock: straight reset", how)
  if how ~= "refused" then
    while true do
      coroutine.yield()
    end
  end
  VRFW.param.clear(DK.KEY_TRY)
  DK_Byte(0)
  funcLuaCommand(VRFW.commands.FADE, 0, 0.3)
  VRFW.menu_input.set(MENU, true)
  Message(T(DK.T_NOT_OPENED))
end

function DK.pending()
  if not SL.rogue then
    return 0
  end
  return DK_Byte()
end

local function DK_Problem(t, budget_on, need11)
  if t.foreign > 0 then
    return T(DK.T_FOREIGN, t.foreign)
  elseif need11 ~= false and t.st < 11 then
    return T(DK.T_FEW, t.st)
  elseif budget_on and t.spent > t.budget then
    return T(DK.T_OVER, t.spent, t.budget)
  end
  return nil
end

function DK.dress(vs)
  for team = 0, 1 do
    local okN, name = Call(DK.GET_INFO, vs, team, 6)
    if okN ~= true or type(name) ~= "string" or name == "" then
      Call(DK.SET_INFO, vs, team, 0, DK.NAME)
    end
    local okE, em = Call(DK.GET_INFO, vs, team, 5, 0)
    if okE ~= true or type(em) ~= "number" or em == 0 then
      Call(DK.SET_INFO, vs, team, 1, DK.EMBLEM)
      local _, em2 = Call(DK.GET_INFO, vs, team, 5, 0)
      Log("dress: team", team, "emblem", tostring(em), "->", tostring(em2))
    end
    local okU, uni = Call(DK.UNIFORM, vs, team)
    if okU == true and uni == 0 then
      Call(DK.SET_INFO, vs, team, 5, DK.KIT_ITEM)
      local _, u2 = Call(DK.UNIFORM, vs, team)
      if u2 ~= DK.KIT_UNIFORM then
        Call(DK.ADD_ITEM, DK.KIT_ITEM, 1)
        Call(DK.SET_INFO, vs, team, 5, DK.KIT_ITEM)
        _, u2 = Call(DK.UNIFORM, vs, team)
      end
      if u2 ~= DK.KIT_UNIFORM then
        local okw, u3 = Call(DK.UNIFORM, vs, team, DK.KIT_UNIFORM)
        Log("dress: team", team, "kit written by the loader", tostring(okw), tostring(u3))
        u2 = u3
      end
      Log("dress: team", team, "kit", tostring(uni), "->", tostring(u2))
    end
  end
end

-- Gets the automatic first eleven.
function DK.prepare(team_only)
  if not SL.rogue then
    return false
  end
  if Int(Call(RL_PARTY_COUNT, 0)) < 0 then
    Log("prepare refused: CMND_VICTORYROADDELUXE_INAROGUE_RL_PARTY_COUNT unavailable")
    Message(T(DK.T_NO_PARTY))
    return false
  end
  local map, list = DK_BankMap()
  local have, deleted = {}, 0
  for _, h in ipairs(DK_Handles()) do
    local param = Call(VRFW.commands.CHARA_STATUS, h, 4)
    if map[param] ~= nil and have[param] == nil then
      have[param] = h
    elseif Call(VRFW.commands.HAS_ATTRIBUTE, h, DK.AVATAR) ~= true then
      Call(DK.DELETE, h)
      deleted = deleted + 1
    end
  end
  if team_only then
    local vs0 = Int(Call(DK.GET_VS))
    local t0 = DK_ReadTeam(vs0, 0, map)
    t0.budget = Int(Call(RL_STARTER))
    if t0.n > 0 and DK_Problem(t0, true) == nil then
      Log("prepare: team of", t0.n, "members ready, roster not created, deleted", deleted, "vs set", vs0)
      DK_Link5(vs0)
      DK.dress(vs0)
      return true
    end
  end
  local limit = DK_RosterLimit()
  local made = {}
  for i, e in ipairs(list) do
    if i > limit then
      break
    end
    e.hdl = have[e.param]
    if e.hdl == nil then
      e.hdl = DK_Create(e.param)
      if i % 10 == 0 then
        coroutine.yield()
      end
    end
    if e.hdl ~= 0 then
      table.insert(made, e)
    end
  end
  local vs = Int(Call(DK.GET_VS))
  local t = DK_ReadTeam(vs, 0, map)
  Log("prepare: roster", #made, "of", #list, "bank players, team", t.n, "members, deleted", deleted, "vs set", vs)
  if #made == 0 then
    Message(T(DK.T_NO_PLAYERS))
    return false
  end
  if t.n == 0 then
    DK_AutoFill(made, vs, Int(Call(RL_STARTER)))
  else
    DK_Link5(vs)
  end
  DK.dress(vs)
  return true
end

function DK.edit()
  if Call(RL_RUN_INFO) == true then
    if DK.materialise() then
      DK.open(DK.R_RUN)
    end
    return
  end
  if DK.prepare() then
    DK.open(DK.R_EDIT)
  end
end

-- Lv 5 again (every run starts at Lv 5)
local function DK_Rebirth(vs, t)
  local done, kept = 0, 0
  for pos = 0, 19 do
    local s = t.slots[pos]
    if s ~= nil then
      local old = s.hdl
      local param = Call(VRFW.commands.CHARA_STATUS, old, 4)
      local h = type(param) == "number" and DK_Create(param) or 0
      if h ~= 0 and DK_Place(h, vs, pos, 0) and DK_HdlAt(vs, 0, pos) == h then
        Call(RL_ROLE_CARRY, old, h)        -- the role the user chose in the squad survives the Lv 5 rebirth
        local T = DK_Teams(vs)
        if T[0].where[old] == nil and T[1].where[old] == nil then
          Call(DK.DELETE, old)
        else
          Log("rebirth pos", pos, "old hdl", old, "still in a team after the replace: not deleted")
        end
        s.hdl = h
        done = done + 1
      else
        if h ~= 0 then
          Call(DK.DELETE, h)                 -- the new character is in no team: nothing else refers to it
        end
        kept = kept + 1
        Log("rebirth pos", pos, "param", tostring(param), "not replaced: the old character stays")
      end
    end
    if pos % 4 == 3 then
      coroutine.yield()
    end
  end
  Log("rebirth: team at Lv 5 again,", done, "replaced,", kept, "kept")
end

-- Starts the run with team t (read from the VS dock, checked).
function DK.start_run(t, vs)
  Call(DK.TEAM_RESET)
  for pos = 0, 19 do
    local s = t.slots[pos]
    if s ~= nil then
      local c = Int(Call(DK.TEAM_SET, pos, s.uid))
      if c ~= 0 then
        Log("TEAM_SET pos", pos, "uid", s.uid, "code", c)
      end
    end
  end
  local code, seed = Call(DK.TEAM_COMMIT, 0)
  code = Int(code)
  Log("team commit code", code, "seed", tostring(seed))
  if code ~= 0 then
    Message(T(DK.T_ERROR, code))
    return false
  end
  DK_Rebirth(vs, t)
  local keep = {}
  for pos = 0, 19 do
    local s = t.slots[pos]
    local c = Int(Call(DK.SET_SLOT, pos, s and s.uid or 0, s and s.hdl or 0))
    if c ~= 0 then
      Log("RUN_SET_SLOT pos", pos, "code", c)
    end
    if s ~= nil then
      keep[s.hdl] = true
    end
  end
  local left = DK_Purge(keep)
  DK_Link5(vs)
  DK.dress(vs)
  Log("team ready:", t.n, "players in the run,", left, "of the bank left out")
  return true
end

function DK.quick_start()
  if not DK.prepare(true) then
    return false
  end
  local vs = Int(Call(DK.GET_VS))
  local t = DK_ReadTeam(vs, 0)
  t.budget = Int(Call(RL_STARTER))
  local problem = DK_Problem(t, true)
  Log("quick start: starters", t.st, "points", t.spent, "/", t.budget, "problem", tostring(problem))
  if problem ~= nil then
    Message(T(DK.TT.FIX, problem))
    DK.open(DK.R_START)
    return false
  end
  local _ = DK.TT.ASK_OPEN
  return DK.start_run(t, vs)
end

function DK.drop_stale()
  local p = DK.pending()
  if p >= 1 and p <= 5 and not VRFW.param.has(DK.KEY_TRY) then
    Log("stale dock request", p, "from the save cleared (not sent in this session)")
    DK_Byte(0)
  end
end

function DK.finish()
  local p = DK.pending()
  DK_Byte(0)
  VRFW.param.clear(DK.KEY_TRY)
  if p >= 1 and p <= 5 then
    Log("dock request", p, "but the dock never opened")
    Message(T(DK.T_NOT_OPENED))
    return nil
  end
  local why = p - 10
  if why < 1 or why > 5 then
    return nil
  end
  local vs = Int(Call(DK.GET_VS))
  DK_Link5(vs)
  local t = DK_ReadTeam(vs, 0)
  local exists = Call(RL_RUN_INFO) == true
  local start = why == DK.R_START and not exists
  t.budget = Int(Call(RL_STARTER))
  Log("back from the dock: request", why, "run", tostring(exists), "starters", t.st, "bench", t.be, "managers", t.ma,
      "coach", t.co, "points", t.spent, "/", t.budget, "foreign", t.foreign)
  if why == DK.R_EDIT and not exists then
    DK.dress(vs)
    local problem = DK_Problem(t, true)
    if problem ~= nil then
      if Ask(T(DK.T_BACK, T(DK.TT.FIX, problem))) then
        DK.open(why)
        return "closed"
      end
      return nil
    end
    Message(T(DK.TT.SAVED, t.st, t.be, t.spent, t.budget))
    return nil
  end
  local problem = DK_Problem(t, start, start)
  if problem ~= nil then
    if Ask(T(DK.T_BACK, problem)) then
      DK.open(why)
      return "closed"
    end
    if start then
      Message(T(DK.T_CANCEL))
    end
    return nil
  end
  if start then
    if not Ask(T(t.co == 1 and DK.T_ASK_START_COACH or DK.T_ASK_START, t.st, t.be, t.ma, t.spent, t.budget)) then
      if Ask(T(DK.T_BACK, "")) then
        DK.open(why)
        return "closed"
      end
      Message(T(DK.T_CANCEL))
      return nil
    end
    if not DK.start_run(t, vs) then
      return nil
    end
    return "map"
  end
  -- the run gets every dock position (rewards and the Fichaje bench slot follow the dock)
  local keep = {}
  for pos = 0, 19 do
    local s = t.slots[pos]
    local c = Int(Call(DK.SET_SLOT, pos, s and s.uid or 0, s and s.hdl or 0))
    if c ~= 0 then
      Log("RUN_SET_SLOT pos", pos, "code", c)
    end
    if s ~= nil then
      keep[s.hdl] = true
    end
  end
  return DK.ORIGIN_MAP[why] and "map" or nil
end

-- Returns whether the pre-match dock reserved the match (byte 606 = 23).
function DK.take_played()
  if SL.rogue and DK_Byte() == DK.R_PLAYED then
    DK_Byte(0)
    return true
  end
  return false
end

-- The run's players as real characters of INAROGUE's slot.
function DK.materialise(quiet)
  if not SL.rogue then
    return true
  end
  local first_ok, _, _, first_hdl = Call(RL_SQUAD, 0)
  if first_ok ~= true then
    Log("materialise: the run has no squad (slot 0 empty): nothing to create")
    return true
  end
  if Int(Call(RL_PARTY_COUNT, 0)) < 0 then
    Log("materialise refused: CMND_VICTORYROADDELUXE_INAROGUE_RL_PARTY_COUNT unavailable")
    Message(T(DK.T_NO_PARTY))
    return false
  end
  local deleted = 0
  if Int(first_hdl) == 0 then
    deleted = DK_Purge()
  end
  local vs = Int(Call(DK.GET_VS))
  local made = 0
  for slot = 0, 19 do
    local ok, uid, param, hdl = Call(RL_SQUAD, slot)
    if ok == true and Int(hdl) == 0 and type(param) == "number" and param ~= 0 then
      local h = DK_Create(param)
      if h ~= 0 then
        Call(RL_SET_HDL, slot, h)
        local placed = DK_Place(h, vs, slot, 0)
        Log("create slot", slot, "uid", Int(uid), "param", param, "hdl", h, "placed", tostring(placed))
        made = made + 1
      end
    end
    if slot % 5 == 4 then
      coroutine.yield()
    end
  end
  Log("materialise done: created", made, "purged", deleted, "vs set", vs)
  DK_Link5(vs)
  if made == 0 and Int(first_hdl) == 0 then
    Message(T(DK.T_NO_PLAYERS))
    return false
  end
  if made > 0 and not quiet then
    Message(T(DK.T_DONE, made, vs, deleted))
  end
  return true
end
