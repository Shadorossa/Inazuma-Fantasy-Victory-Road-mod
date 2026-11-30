-- everyone
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.InaRogue = VictoryRoadDeluxe.InaRogue or {}
local boss_loot = nil   -- a boss reward waiting for its item window
local function StartOptions()
  Call(RL_OPTIONS, 6)
  local week = nil
  if VRFW.daily ~= nil and VRFW.daily.period ~= nil then
    week = VRFW.daily.period("week")
  end
  if type(week) == "number" and week > 0 then
    local ok, q = Call(RL_OPTIONS, 4, week)
    if ok == true and type(q) == "string" and Ask(q) then
      Call(RL_OPTIONS, 5, week)
      Log("options: weekly run of week", week)
      return
    end
  end
  local open, _, n, ask_challenges = Call(RL_OPTIONS, 0)
  open, n = Int(open), Int(n)
  if open <= 0 then
    return
  end
  local level = nil
  if VRFW.pick_cards ~= nil and Call(RL_OPTIONS, 7) == true then
    local pick = VRFW.pick_cards.show()
    if pick ~= nil and pick > 0 then
      level = pick - 1
    end
  end
  if level ~= nil then
    Call(RL_OPTIONS, 1, level)
  else
    local ok, q = Call(RL_OPTIONS, 1, open)
    if not (ok == true and type(q) == "string" and Ask(q)) then
      Call(RL_OPTIONS, 1, 0)
    end
  end
  if n > 0 and type(ask_challenges) == "string" and ask_challenges ~= "" and Ask(ask_challenges) then
    for i = 1, n do
      local okc, qc = Call(RL_OPTIONS, 2, i)
      if okc == true and type(qc) == "string" and Ask(qc) then
        Call(RL_OPTIONS, 3, i)
      end
    end
  end
  Log("options: ascension up to", open, "challenges", n)
end

-- Starts a new run and opens the map.
function IRM.NewRun()
  StartOptions()
  IRM.SpiritSpend()
  local budget, _, gift, _, size, pick_on = Call(RL_STARTER)
  if pick_on == true then
    if gift == true then
      local n = Int(Call(RL_GIFT))
      Log("first-run gift", n)
      if n > 0 then
        Message(T(TXT.GIFT, n))
      end
    end
    if not DK.quick_start() then
      return
    end
  else
    local code, seed = Call(RL_RUN_START, 0)
    Log("new run code", Int(code), "seed", tostring(seed))
    if Int(code) ~= 0 then
      Message(T(TXT.RUN_ERROR, Int(code)))
      return
    end
  end
  if not DK.materialise() then
    return
  end
  funcLuaCommand(C.SE, SE_DECIDE)
  IRM.OpenMap()
end

-- the summary of the run that just ended (script text), when there is one
local function ShowSummary()
  local text = Call(RL_SUMMARY)
  if type(text) == "string" and text ~= "" then
    Message(text)
  end
end

-- Handles a won v2 run (the final boss beaten).
function IRM.RunOutro()
  local pending, title, ask = Call(RL_OUTRO, 0)
  if pending ~= true then
    return false
  end
  funcLuaCommand(C.SE, SE_OK)
  if type(title) == "string" and title ~= "" then
    Message(title)
  end
  if type(ask) == "string" and ask ~= "" and Ask(ask) then
    local code, phase = Call(RL_OUTRO, 1)
    Log("outro: endless -> code", Int(code), "phase", Int(phase))
    if Int(code) == 0 then
      IRM.RefreshRun()
      if DK.materialise() then
        IRM.OpenMap()
      end
      return true
    end
  end
  local code, text = Call(RL_OUTRO, 2)
  Log("outro: run ends -> code", Int(code))
  if type(text) == "string" and text ~= "" then
    Message(text)
  end
  Call(MT.SET_BYTE, MT.F_STATE, 0)
  IRM.RefreshRun()
  RefreshItems()
  return true
end

local function WithName(text, param)
  if type(text) ~= "string" then
    return ""
  end
  if type(param) ~= "number" or param == 0 then
    return text
  end
  local _, name = Call(RL_CHARA_NAME, param, 0)
  name = type(name) == "string" and name or "?"
  return (text:gsub("{name}", function() return name end))
end

local function OfferPicks(exclusive)
  if VRFW.pick_cards == nil then
    return false
  end
  local shown = false
  for _ = 1, 12 do
    if Call(RL_OFFER, 5) ~= true then
      return shown
    end
    local pick = VRFW.pick_cards.show()
    if pick == nil then
      return shown
    end
    shown = true
    if pick <= 0 then
      return true
    end
    local code, text, _, p2 = Call(RL_OFFER, 2, pick)
    Log("offer pick", pick, "code", Int(code))
    if Int(code) == 0 then
      funcLuaCommand(C.SE, SE_OK)
    end
    if type(text) == "string" and text ~= "" then
      Message(WithName(text, p2))
    end
    if exclusive == true and Int(code) == 0 then
      return true
    end
  end
  return shown
end

-- Handles the offers of the board waiting in the run (the players of the beaten rival, relics, talents).
function IRM.Offers()
  for _ = 1, 8 do
    local ok, kind, intro, n, exclusive = Call(RL_OFFER, 0)
    if ok ~= true then
      return
    end
    Log("offer", tostring(kind), "choices", Int(n))
    if Int(n) == 0 or not OfferPicks(exclusive) then
      if type(intro) == "string" and intro ~= "" then
        Message(intro)
      end
      for i = 1, Int(n) do
        local can, q, param = Call(RL_OFFER, 1, i)
        if can == true and Ask(WithName(q, param)) then
          local code, text, _, p2 = Call(RL_OFFER, 2, i)
          Log("offer choice", i, "code", Int(code))
          if Int(code) == 0 then
            funcLuaCommand(C.SE, SE_OK)
          end
          if type(text) == "string" and text ~= "" then
            Message(WithName(text, p2))
          end
          if exclusive == true and Int(code) == 0 then
            break
          end
        end
      end
    end
    local _, closing = Call(RL_OFFER, 3)
    if type(closing) == "string" and closing ~= "" then
      Message(closing)
    end
  end
end

-- Repeats until the player skips or nobody can buy more.
local RL_SPIRITS = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_SPIRITS@
function IRM.SpiritSpend()
  if VRFW.pick_cards == nil then
    return
  end
  for _ = 1, 30 do
    if Call(RL_SPIRITS, 0) ~= true then
      return
    end
    local pick = VRFW.pick_cards.show()
    if pick == nil or pick <= 0 then
      return
    end
    local code, text, param = Call(RL_SPIRITS, 1, pick)
    Log("spirits spent on card", pick, "code", Int(code))
    if Int(code) == 0 then
      funcLuaCommand(C.SE, SE_OK)
      if type(text) == "string" and text ~= "" then
        Message(WithName(text, param))
      end
    end
  end
end

local function StartOrContinue()
  if not HasRogueLoader() then
    Message(T(TXT.NO_LOADER_RUN))
    return
  end
  if Call(RL_RUN_INFO) ~= true then
    Log("start: no run in progress, a new one")
    IRM.NewRun()
    return
  end
  if IRM.RunOutro() then
    return
  end
  if not DK.materialise() then
    return
  end
  funcLuaCommand(C.SE, SE_DECIDE)
  IRM.OpenMap()
end

local function NewGame()
  if not HasRogueLoader() then
    Message(T(TXT.NO_LOADER_RUN))
    return
  end
  local exists, phase = Call(RL_RUN_INFO)
  if exists == true then
    if not Ask(T(RN.ASK, Int(phase))) then
      return
    end
    Log("run abandoned for a new one, code", Int(Call(RL_RUN_ABANDON)))
    IRM.RefreshRun()
    RefreshItems()
  end
  IRM.NewRun()
end

-- Opens the map and the match it may reserve (result 3).
function IRM.OpenMap()
  while true do
    VRFW.param.clear(KEY_MAP_RESULT)
    OpenChild(MAP_MENU, T(TXT.NO_MAP), function() return Int(VRFW.param.get(KEY_MAP_RESULT)) == 4 end)
    local r = Int(VRFW.param.get(KEY_MAP_RESULT))
    VRFW.param.clear(KEY_MAP_RESULT)
    if r == 3 then
      IRM.LaunchMatch()
      return
    elseif r ~= 4 or IRM.VsPreview() ~= "map" then
      return
    end
  end
end

-- Back returns to "map".
function IRM.VsPreview()
  local stage, node = Call(RL_RESUME)
  node = Int(node)
  if Int(stage) == 0 then
    Log("vs preview: no node in progress")
    return "map"
  end
  for _, k in ipairs({VS.KEY, VS.KEY_RESULT}) do
    VRFW.param.clear(k)
  end
  VRFW.param.set(VS.KEY, node + 1)
  VRFW.menu_input.set(MENU, false)
  ShowOwnLayers(false)
  funcLuaCommand(C.OPEN_MENU, VS.ENEMY_MENU)
  funcLuaCommand(C.OPEN_MENU, VS.TEAM_MENU)
  coroutine.yield()
  coroutine.yield()
  local shown = funcLuaMenuCommand(C.EXIST_MENU, VS.TEAM_MENU) == true
  Log("vs preview: node", node, "stage", Int(stage), "open", tostring(shown))
  while funcLuaMenuCommand(C.EXIST_MENU, VS.TEAM_MENU) do
    coroutine.yield()
  end
  if funcLuaMenuCommand(C.EXIST_MENU, VS.ENEMY_MENU) then
    funcLuaCommand(C.CLOSE_MENU, VS.ENEMY_MENU)
  end
  local go = shown and Int(VRFW.param.get(VS.KEY_RESULT)) == 1
  for _, k in ipairs({VS.KEY, VS.KEY_RESULT}) do
    VRFW.param.clear(k)
  end
  RestoreOwnLayers()
  VRFW.menu_input.set(MENU, true)
  if not shown then
    Log("vs preview missing: the pre-match dock instead")
    local code = Call(RL_RESERVE)
    if Int(code) == 0 then
      IRM.LaunchMatch()
    else
      Message(T(TXT.RUN_ERROR, Int(code)))
    end
    return
  end
  if not go then
    Log("vs preview: back to the map")
    return "map"
  end
  local code, game, diff, stadium, level, rival = Call(RL_RESERVE)
  Log("vs preview: Empezar partido -> reserve code", Int(code), "game", tostring(game), "rival", tostring(rival))
  if Int(code) ~= 0 then
    Message(T(TXT.RUN_ERROR, Int(code)))
    return "map"
  end
  funcLuaCommand(C.SE, SE_DECIDE)
  DK.open(DK.R_PLAY)
end

-- Handles any other rival.
local RL_RIVAL = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_RIVAL@
local RT_BUILD = @crc:CMND_VRFW_RANDOM_TEAM_BUILD@    -- (rule, seed, node, stage, slot) -> ok, team, level, members, why
function VictoryRoadDeluxe.InaRogue.build_rival(node)
  local rule, seed, key, stage, slot = VRFW.host.command(RL_RIVAL, node)
  local ok = rule ~= nil
  if not ok or type(rule) ~= "string" or rule == "" then
    return false
  end
  local built, team, level, members, why = VRFW.host.command(RT_BUILD, rule, seed, key, stage, slot)
  local ok2 = built ~= nil
  Log("random rival", rule, "node", tostring(node), "->", tostring(ok2), tostring(built), tostring(team), tostring(members), tostring(why))
  return ok2 and built == 1
end

function IRM.LaunchMatch(from_dock)
  VictoryRoadDeluxe.InaRogue.build_rival(-1)
  local stage, node, _, _, _, game, diff, stadium, level, rival = Call(RL_RESUME)
  if Int(stage) ~= 3 or type(game) ~= "number" or game == 0 then
    Log("launch refused: no reserved match (stage", Int(stage), ")")
    Message(T(TXT.MATCH_FAIL))
    return
  end
  rival = type(rival) == "string" and rival or "?"
  if not SL.rogue then
    Log("launch refused: the INAROGUE save is not the loaded game")
    Message(T(TXT.MATCH_FAIL))
    return
  end
  Log("match", Int(node), "game", game, "rival", rival, "level", Int(level), "-> the pre-match team dock")
  DK.open(DK.R_MATCH)
end

function IRM.GiveLoot(l)
  Log("loot", l.kind, tostring(l.id), l.tier, tostring(l.name))
  if l.kind == 3 then
    Message(T(LT.BOSS))
    Message(T(LT.FORM, tostring(l.name), l.tier, l.owned, l.total))
  elseif (l.kind == 1 or l.kind == 2) and type(l.id) == "number" and l.id ~= 0 then
    Message(T(LT.BOSS))
    if Call(LT.CAN_ADD, l.id, 1) == false then
      Message(T(LT.FULL))
      return
    end
    Call(LT.ADD, l.id, 1)
    RequestSave("boss loot")
    funcLuaCommand(C.SE, SE_OK)
    VRFW.menu_input.while_off(MENU, VRFW.question.item_get, l.id)
    Message(T(l.kind == 1 and LT.USE_GEAR or LT.USE_MOVE))
  end
end

-- Handles coming back from a match.
function IRM.AfterMatchBoard()
  funcLuaMenuCommand(VRFW.commands.MENU_HIDE, 1, MENU)
  IRM.AfterMatch()
  funcLuaMenuCommand(VRFW.commands.MENU_SHOW, MENU)
end

function IRM.AfterMatch()
  local res, gf, ga, probe = Int(Call(MT.GET_BYTE, MT.F_RESULT)), Int(Call(MT.GET_BYTE, MT.F_GF)),
                             Int(Call(MT.GET_BYTE, MT.F_GA)), Int(Call(MT.GET_BYTE, MT.F_PROBE))
  if res == 0 then
    local rr, rgf, rga = Call(RL_RECORDED)
    if Int(rr) ~= 0 then
      res, gf, ga = Int(rr), Int(rgf), Int(rga)
      Log("after match: recorded result", res)
    end
  end
  Call(RL_LAUNCH, 2)
  Call(MT.SET_BYTE, MT.F_STATE, 1)
  local _, _, _, _, _, game, diff, _, level, rival = Call(RL_RESUME)
  Log("after match: game", tostring(game), "diff", Int(diff), "result flag", res, "self>enemy", gf, "enemy>self", ga, "trigger", probe)
  local code, outcome, boss, frags, players, fid, fname, frar, fown, ftot = Call(RL_RESULT, res, gf, ga)
  code, outcome, frags = Int(code), Int(outcome), Int(frags)
  Log("result -> code", code, "outcome", outcome, "boss", tostring(boss), "frags", frags, "x", Int(players),
      "formation", tostring(fid), tostring(fname))
  for _, f in ipairs({MT.F_RESULT, MT.F_GF, MT.F_GA, MT.F_PROBE}) do
    Call(MT.SET_BYTE, f, 0)
  end
  if SL.rogue then
    RequestSave("after match")
  end
  if code ~= 0 then
    Message(T(TXT.MATCH_ERROR, code))
    return
  end
  local exists, phase = Call(RL_RUN_INFO)
  if outcome == 4 then
    -- Runs the v2 outro.
    IRM.RunOutro()
    return
  end
  if outcome == 1 then
    if boss == true then
      local done = Int(phase)
      local lk, lid, ltier, lname, lown, ltot = Call(LT.CMD, -1, LT.SALT_BOSS)
      boss_loot = {kind = Int(lk), id = lid, tier = Int(ltier), name = lname, owned = Int(lown), total = Int(ltot)}
      local c3, p2 = Call(RL_NEXT)
      Log("next phase code", Int(c3), "phase", Int(p2))
      Message(T(frags == 1 and TXT.MATCH_WON_BOSS_ONE or TXT.MATCH_WON_BOSS, done, frags))
    else
      Message(T(frags == 1 and TXT.MATCH_WON_ONE or TXT.MATCH_WON, frags))
    end
    if Int(fid) ~= 0 and type(fname) == "string" and fname ~= "" then
      Message(T(LT.FORM, fname, Int(frar), Int(fown), Int(ftot)))
    end
    IRM.Offers()
    if boss_loot ~= nil then
      IRM.GiveLoot(boss_loot)
      boss_loot = nil
    end
    if not DK.materialise(true) then
      return
    end
  elseif outcome == 2 then
    Message(T(TXT.MATCH_LOST, Int(phase)))
    ShowSummary()
    Call(MT.SET_BYTE, MT.F_STATE, 0)
    IRM.RefreshRun()
    RefreshItems()
    return
  else
    Message(T(TXT.MATCH_AGAIN, T(res == 3 and TXT.MATCH_DRAW or TXT.MATCH_NO_RESULT)))
  end
  IRM.RefreshRun()
  IRM.OpenMap()
end
