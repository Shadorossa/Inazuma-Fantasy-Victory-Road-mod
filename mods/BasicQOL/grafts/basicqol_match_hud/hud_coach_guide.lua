-- BasicQOL match HUD, Commander mode guide (soccer_inplay_menu and its twins): the «Modo Comandante» guide is hidden
-- while the game refuses the mode (a rival not beaten yet, or a ruleset without coach mode). Visibility only: the button
-- keeps the game's answer (docs/mods/basicqol.md B15).
local HCG_LAYER = @crc:soccer00_67_change_ai_mode_button@
-- Instance 1 is the Commander / Manual guide; 0 is the bench request, 2 the spectator guide.
local HCG_INSTANCE = 1
-- Retail commands whose names are not known: named here by what they answer.
local HCG_COMMANDER_ON = 3152556728 --[[() -> true while Commander mode runs]]
local HCG_SPECTATOR_ON = 1347206123 --[[() -> true while the spectator mode runs]]
local HCG_MATCH_GAME = 2183839596 --[[() -> valid, the running match's game id]]
local HCG_MATCH_DIFFICULTY = 402364773 --[[() -> valid, the running match's difficulty]]
-- BasicQOL's CPU vs CPU opens the game's gate with 0 at key 0 (Features/CpuVsCpu/cpu_vs_cpu.toml).
local HCG_GATE_TABLE = "BasicQOL/BasicQOL.AutoCommander"

--@lib vrfw_block_helpers.lua#Wrap,WrapAfter,HiddenLayer

-- True while the game refuses to enter Commander mode: not online, not already in it or spectating, and the running
-- match (game, difficulty) has no clear bit and no mod opened the gate. Any query without an answer keeps the guide.
-- The answer is kept until a menu changes (VRFW.menu.presence.version): the rule, the match and the gate change only
-- across menus, and while the game refuses, Commander mode cannot start (the guide's apply ran it ~120 times a second).
local HCG_Refused = (function()          -- its own function: its state takes none of the chunk's locals
  local kept, kept_under = false, nil
  local function ask()
    if VRFW.host.command(@crc:CMND_VRFW_RULE_ENGINE_GET@, "play.coach_mode") == 0 then
      return true
    end
    if type(CheckExistsObserver) == "function" and CheckExistsObserver() == true then
      return false
    end
    if VRFW.host.command(HCG_COMMANDER_ON) ~= false or VRFW.host.command(HCG_SPECTATOR_ON) ~= false then
      return false
    end
    local has_game, game = VRFW.host.command(HCG_MATCH_GAME)
    local has_difficulty, difficulty = VRFW.host.command(HCG_MATCH_DIFFICULTY)
    if not has_game or type(game) ~= "number" or game == 0 or not has_difficulty or type(difficulty) ~= "number" then
      return false
    end
    if VRFW.host.command(@crc:CMND_VRFW_NATIVE_TABLE_GET@, HCG_GATE_TABLE, 0) == 0 then
      return false
    end
    return VRFW.host.command(@crc:CMND_GET_SOCCER_GAME_CLEAR_FLAG@, game, difficulty) == false
  end
  return function()
    local presence = VRFW.menu ~= nil and VRFW.menu.presence or nil
    local key = presence ~= nil and presence.version() or nil
    if key == nil or key ~= kept_under then
      kept, kept_under = ask() == true, key
    end
    return kept
  end
end)()

local hcg_apply = KeepLayerHidden("BasicQOL.hud_layout.coach_guide", HCG_LAYER, {instances = {HCG_INSTANCE}, when = HCG_Refused})

-- The game re-shows the guide natively after its own set-up functions and on later frames.
-- frame-calls: kept on Step / PostStep (audit 2026-12-10 #2, main's word 2026-12-11): no sure hook marks the frames the
-- game shows the guide again, so an event-only version would be a guess; KeepLayerHidden writes only when it shows.
for _, name in ipairs({"SetupChangeCoachAIModeButton", "UpdateViewChangeCoachAIModeButton", "SetVisibleChangeCoachAIModeButton",
    "PostStep", "Step"}) do
  WrapAfter("BasicQOL.hud_layout.coach_guide", name, hcg_apply)
end
