local SET_BIT = @crc:CMND_SET_GLOBAL_BIT_FLAG@
local SET_BYTE = @crc:CMND_SET_GLOBAL_BYTE_FLAG@
local LOG = @crc:CMND_VRFW_LOG@  -- loader; fails quietly without it
local CLOCK = @crc:CMND_VRFW_CLOCK_MS@  -- framework: monotonic real-time ms
local F_DONE = @crc:VICTORYROADDELUXE_TRIAL_{{v2}}@  -- bank-0 bit, declared in Framework/Flags/trial_flags.toml
local B_RESULT = @crc:VICTORYROADDELUXE_TRIAL_RESULT@  -- 1 running, 2 passed, 3 failed
local B_SECS = @crc:VICTORYROADDELUXE_TRIAL_SECS@  -- best seconds (hold) / goals / steals reached
local B_GAME = @crc:VICTORYROADDELUXE_TRIAL_GAME@  -- the trial being played
local TRIAL_INDEX = {{v3}}
local KEY_PLAYED = @crc:VICTORYROADDELUXE_TRIAL_PLAYED@
local TXT_OK = @crc:victoryroaddeluxe_trial_{{v2}}_ok@  -- menu_text (the office part declares it)
local JUDGE = @crc:CMND_VRFW_RULE_TRIAL_JUDGE@
local TEAM_USER, TEAM_RIVAL = 4108050209, 2212294583  -- trigger team keys "0" / "1"
local done, start_ms = false, 0
local function Log(...)
  pcall(funcLuaCommand, LOG, "{{name}}", ...)
end
local function Init()
  done, start_ms = false, funcLuaCommand(CLOCK)
  funcLuaCommand(SET_BYTE, B_RESULT, 1)
  funcLuaCommand(SET_BYTE, B_GAME, TRIAL_INDEX)
  Log("init")
end
local function Rules(no_shoot, hunt)
  if no_shoot then
    pcall(SetSoccerEnableNoShootExecTeam, TEAM_USER, true)
  end
  if hunt then
    pcall(SetRoughPlayTeamActRate, TEAM_RIVAL, 1, 1)
    pcall(SetSoccerAITeamSkillActRate, TEAM_RIVAL, 1)
  end
  Log("rules", "no_shoot", tostring(no_shoot), "hunt", tostring(hunt), type(SetSoccerEnableNoShootExecTeam))
end
local function FullTime(...)
  local okj, armed, _, _, _, result = pcall(funcLuaCommand, JUDGE, 2)
  if okj and armed == true and result == 2 then
    funcLuaCommand(SET_BIT, F_DONE, true)
    funcLuaCommand(SET_BYTE, B_RESULT, 2)
  end
  local ok, bit = pcall(funcLuaCommand, @crc:CMND_GET_GLOBAL_BIT_FLAG@, F_DONE)
  done = ok and bit == true
  if not done then
    funcLuaCommand(SET_BYTE, B_RESULT, 3)
  end
  Log("full time", done and "passed" or "failed", "ms", funcLuaCommand(CLOCK) - start_ms, ...)
end
function RunCmd_Soccer1()
  -- 249 match init
  Init()
  Rules({{t2}}, true)
end
function RunCmd_Soccer2()
  FullTime()
end
function RunCmd_Soccer3()
  Log("result 202: user won")
end
function RunCmd_Soccer4()
  Log("result 202: user lost")
end
function RunCmd_Soccer5()
  Log("result 202: draw")
end
