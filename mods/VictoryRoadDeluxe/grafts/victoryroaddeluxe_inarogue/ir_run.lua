-- everyone
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.InaRogue = VictoryRoadDeluxe.InaRogue or {}
-- Opens the screen of the next run's challenges (inarogue_challenges_menu). Answers whether the run starts: false when the
-- player went back.
local function ChooseChallenges()
  VRFW.param.clear(CHALLENGES.START)
  VRFW.menu_input.set(MENU, false)
  local bars = VRFW.bottom_bars.hide(VRFW.bottom_bars.guides())
  ShowOwnLayers(false)
  local opened = VRFW.opened_menu.open(CHALLENGES.MENU, VRFW.host.config("VictoryRoadDeluxe", "inarogue.challenges_screen.open_wait", "number"))
  RestoreOwnLayers()
  VRFW.bottom_bars.show(bars)
  VRFW.menu_input.set(MENU, true)
  if not opened then
    Log("challenges screen never shown: a run without them")
    Call(CHALLENGES.OPTIONS, 0, 0)
    Call(CHALLENGES.OPTIONS, 3, 0)
    Message(T(CHALLENGES.MISSING))
    return true
  end
  local start = VRFW.param.take(CHALLENGES.START) ~= nil
  Log("challenges screen closed: start", tostring(start))
  return start
end

-- Starts a new run and opens the map.
function IRM.NewRun()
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
    local code, phase, theme, opened = Call(RL_OUTRO, 1)
    Log("outro: endless -> code", Int(code), "phase", Int(phase))
    if Int(code) ~= 0 then
      Message(T(TXT.RUN_ERROR, Int(code)))   -- the run stays won and asks again
      return true
    end
    for _, text in ipairs({opened, theme}) do
      if type(text) == "string" and text ~= "" then
        Message(text)
      end
    end
    IRM.RefreshRun()
    if DK.materialise() then
      IRM.OpenMap()
    end
    return true
  end
  local code, text = Call(RL_OUTRO, 2)
  Log("outro: run ends -> code", Int(code))
  if Int(code) ~= 0 then
    Message(T(TXT.RUN_ERROR, Int(code)))
    return true
  end
  if type(text) == "string" and text ~= "" then
    Message(text)
  end
  Call(MT.SET_BYTE, MT.F_STATE, 0)
  IRM.RefreshRun()
  RefreshItems()
  return true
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
    local code, text = Call(RL_SPIRITS, 1, pick)
    Log("spirits spent on card", pick, "code", Int(code))
    if Int(code) == 0 then
      funcLuaCommand(C.SE, SE_OK)
      if type(text) == "string" and text ~= "" then
        Message(text)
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
    if ChooseChallenges() then
      IRM.NewRun()
    end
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
  -- before the run in progress is given up: going back from the challenges keeps it
  if not ChooseChallenges() then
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

-- Opens the map, and the VS preview of the match chosen on it (result 4).
function IRM.OpenMap()
  while true do
    VRFW.param.clear(KEY_MAP_RESULT)
    OpenChild(MAP_MENU, T(TXT.NO_MAP), function() return Int(VRFW.param.get(KEY_MAP_RESULT)) == 4 end)
    local r = Int(VRFW.param.get(KEY_MAP_RESULT))
    VRFW.param.clear(KEY_MAP_RESULT)
    if r ~= 4 or IRM.VsPreview() ~= "map" then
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

--@lib victoryroaddeluxe_inarogue_screen.lua#FormationName

-- Handles coming back from a match.
function IRM.AfterMatchBoard()
  funcLuaMenuCommand(VRFW.commands.MENU_HIDE, 1, MENU)
  IRM.AfterMatch()
  funcLuaMenuCommand(VRFW.commands.MENU_SHOW, MENU)
end

function IRM.AfterMatch()
  local res, gf, ga = Call(RL_RECORDED)
  res, gf, ga = Int(res), Int(gf), Int(ga)
  Call(RL_LAUNCH, 2)
  Call(MT.SET_BYTE, MT.F_STATE, 1)
  local _, _, _, _, _, game, diff, _, level, rival = Call(RL_RESUME)
  Log("after match: game", tostring(game), "diff", Int(diff), "recorded result", res, "goals", gf, ga)
  local code, outcome, boss, frags, players, fid, frar, fown, ftot, _, _, life = Call(RL_RESULT, res, gf, ga)
  code, outcome, frags = Int(code), Int(outcome), Int(frags)
  Log("result -> code", code, "outcome", outcome, "boss", tostring(boss), "frags", frags, "x", Int(players),
      "formation", tostring(fid))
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
    -- the map gives what the win left: a boss's prize and the next phase, then the offers
    Message(T(frags == 1 and TXT.MATCH_WON_ONE or TXT.MATCH_WON, frags))
    if Int(fid) ~= 0 then
      Message(T(TXT.FORMATION_WON, FormationName(fid), Int(frar), Int(fown), Int(ftot)))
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
  elseif life == true then
    local lives = select(20, Call(RL_RUN_INFO))
    Message(T(TXT.LIFE_SPENT, Int(lives)))
  elseif res == 2 then
    Message(T(TXT.MATCH_REVIVED))
  else
    Message(T(TXT.MATCH_AGAIN, T(res == 3 and TXT.MATCH_DRAW or TXT.MATCH_NO_RESULT)))
  end
  IRM.RefreshRun()
  IRM.OpenMap()
end
