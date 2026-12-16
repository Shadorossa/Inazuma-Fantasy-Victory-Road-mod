-- BasicQOL pre-match lineups, team editor side (soccer_formation_menu): opened from a lineup screen with «Edit» it
-- commits the own lineup as the pre-kick-off editor does; with «Data» it shows the rival's lineup read-only and
-- commits nothing (lineup_buttons.lua sets the mode in the parameter store). The rival lineup is drawn when the
-- editor's own open check (IsEndOpenAnimeAllDelayInLayers, which retail asks each Step until it answers true) first
-- answers true; the team-parameter guide is hidden from its open and from retail's SET_LAYER_VISIBLE.
BasicQOL = BasicQOL or {}
BasicQOL.prematch = BasicQOL.prematch or {}
local P = BasicQOL.prematch
P.MOD = "BasicQOL"
P.SUB_KEY = @crc:BasicQOL.prematch_sub_mode@
P.EDIT_OWN, P.RIVAL_DATA = 1, 2
-- Stages of the rival view: none, rival drawn, closed, waiting for the editor to finish opening.
P.NONE, P.RIVAL, P.CLOSED, P.WAITING = 0, 1, 2, 3
-- A lineup holds the 20 positions 0..19 (11 starters, the bench and the coach).
P.LAST_POSITION = 19
-- Team handle the game answers when a side has no team.
P.NO_TEAM = 255
P.CLOSE_TEXT = 3032739625
P.CLOSE_BUTTON = @crc:cmn03_05_cmn_button_formation_close@
P.TEAM_PARAM_GUIDE = @crc:mainmenu01_18_team_parameter_button_guide@
P.FORMATION_MENU = @crc:soccer_formation_menu@
P.CMD_ENTER = @crc:CMD_ENTER@
-- The editor's move detail key (CMD_FUNC6's function; its name is not known).
P.FUNCTION_DETAIL = 3108586762
-- Functions the read-only view still answers: left, right, detail, close.
P.ALLOWED_FUNCTIONS = {[@crc:left@] = true, [@crc:right@] = true, [P.FUNCTION_DETAIL] = true, [@crc:close@] = true}
-- Unnamed game commands: the chara handle at a lineup position; put a handle at a position; two busy
-- checks of the editor; the team's chara at a position; the editor's member lists; the pre-kick-off lineup commit;
-- the team's formation write.
P.CHARA_AT = 3043510230
P.PUT_CHARA = 2099522852
P.BUSY_A, P.BUSY_B = 4121193818, 3422043367
P.TEAM_CHARA_AT = 3690462912
P.MEMBER_LISTS = 2235236614
P.COMMIT_LINEUP = 3762929863
P.SET_FORMATION = 4004409795
P.stage = P.NONE
P.sub = 0
-- True once the editor finished opening while the rival view waits (set by the open check, used by the next Step).
P.opened = false
P.own = 0
P.own_formation = 0
P.snapshot = {}

function P.log(...)
  P.logger = P.logger or VRFW.logger.new("BasicQOL prematch:")
  P.logger(...)
end

function P.rival_view()
  return P.stage == P.RIVAL or P.stage == P.WAITING
end

function P.read_only()
  return P.sub == P.RIVAL_DATA or P.rival_view()
end

-- Draws the rival's lineup in the editor; the own lineup is kept to be put back at the close.
function P.to_rival()
  local own_ok, own = GetSoccerTeamInfo(0)
  local rival_ok, rival = GetSoccerTeamInfo(1)
  if not own_ok or not rival_ok or own == P.NO_TEAM or rival == P.NO_TEAM then
    P.log("no rival team handle: the own team stays shown", own_ok, own, rival_ok, rival)
    return false
  end
  local ok, formation = funcLuaCommand(@crc:CMND_GET_SOCCER_FORMATION_INFO@, 0, rival)
  if not ok then
    formation = 0
  end
  P.own = own
  P.own_formation = GetApplyFormationId()
  P.snapshot = {}
  for i = 0, P.LAST_POSITION do
    local chara = funcLuaCommand(P.CHARA_AT, i)
    P.snapshot[i] = IsInvalidSoccerCharaHdl(chara) and 0 or chara
  end
  P.stage = P.RIVAL
  ChangeTeamInfo(rival, formation, true)
  pcall(UpdateFormationNameCommon)
  pcall(UpdateSelectCharaInfo)
  pcall(UpdatePageInfo)
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0005@)
  P.log("rival lineup shown read-only: team", rival, "formation", formation)
  return true
end

function P.restore_own()
  if P.own == 0 then
    return
  end
  ChangeTeamInfo(P.own, P.own_formation, true)
  for i = 0, P.LAST_POSITION do
    funcLuaCommand(P.PUT_CHARA, P.snapshot[i] or 0, i)
  end
  pcall(UpdateFormationNameCommon)
end

-- The tail of the game's CloseFormationMenu (its pause path).
function P.close_menus()
  CloseCommonTimer()
  SetupFormationMenuLimitTime(0)
  funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, @crc:team_build_explanation_menu@)
  funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, @crc:soccer_parameter_menu@)
  funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, P.FORMATION_MENU)
  funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, @crc:personal_plate_menu@, true)
end

function P.data_close()
  P.stage = P.CLOSED
  P.restore_own()
  P.log("rival data closed (nothing committed)")
  P.close_menus()
end

-- Commits the edited own lineup as the pre-kick-off close of the game does (no substitution recorded).
function P.edit_close()
  local busy = funcLuaCommand(P.BUSY_A) or funcLuaCommand(P.BUSY_B)
  local ok, team = GetSoccerTeamInfo(0)
  if busy == false and ok and team ~= P.NO_TEAM then
    local charas, places = {}, {}
    for i = 0, P.LAST_POSITION do
      local chara = funcLuaCommand(P.TEAM_CHARA_AT, team, i)
      charas[i + 1] = IsInvalidSoccerCharaHdl(chara) and 0 or chara
      places[i + 1] = SearchSoccerCharaHdlByScPosNo(i)
    end
    funcLuaMenuCommand(P.MEMBER_LISTS, charas, places)
    SetDisableForceCharaInvalidUseTarget()
    funcLuaCommand(P.COMMIT_LINEUP, charas, places, false, true, team, true)
    if GetApplyFormationId() ~= 0 then
      funcLuaCommand(P.SET_FORMATION, team, GetApplyFormationId())
    end
    P.log("edited lineup committed: team", team, "formation", GetApplyFormationId())
  else
    P.log("edited lineup NOT committed: busy", busy, "team", team)
  end
  P.close_menus()
end

-- The read-only view: the close button says «Close», the guide keeps only Enter, the team bonus guide is hidden.
function P.close_label()
  if P.sub ~= P.RIVAL_DATA then
    return
  end
  local s = VRFW.host.text(P.CLOSE_TEXT)
  if s == "" then
    return
  end
  VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, P.CLOSE_BUTTON, @crc:_text_cmd_on01@, s, 0)
  VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, P.CLOSE_BUTTON, @crc:_text_cmd_off01@, s, 0)
end

function P.read_only_look()
  if P.read_only() then
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, P.TEAM_PARAM_GUIDE, 0, false, P.FORMATION_MENU)
  end
end

-- Runs fn(...) and logs its error as `what`.
function P.try(what, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then
    P.log(what, "failed:", tostring(err))
  end
  return ok and err
end

-- The editor finished opening: the rival lineup replaces the own one.
function P.show_rival()
  P.opened = false
  if not P.to_rival() then
    -- Still read-only: the own team is shown, nothing to put back.
    P.stage = P.RIVAL
    P.own = 0
  end
  P.close_label()
  P.try("button guide", SetupDefaultFormationButtonGuide)
  P.read_only_look()
end

-- Retail asks its open check each Step until it answers true; the first true answer while the rival view waits opens it.
VRFW.host.wrap_once("IsEndOpenAnimeAllDelayInLayers", "BasicQOL.prematch", function(orig, ...)
  local done = orig(...)
  if done == true and P.stage == P.WAITING then
    P.opened = true
  end
  return done
end)

-- While the view is read-only, retail's own show of the team-parameter guide becomes a hide.
VRFW.host.hook_command(@crc:CMND_SET_LAYER_VISIBLE@, function(nxt, id, layer, inst, on, ...)
  if on == true and layer == P.TEAM_PARAM_GUIDE and P.read_only() then
    return nxt(id, layer, inst, false, ...)
  end
  return nxt(id, layer, inst, on, ...)
end, "BasicQOL.prematch", {menu = true})

-- An open of the guide shows it again: hidden after it while read-only.
for _, callback in ipairs({"OnOpenLayer", "OnOpenEndLayer"}) do
  VRFW.host.wrap_once(callback, "BasicQOL.prematch", function(orig, layer, ...)
    local r = table.pack(orig(layer, ...))
    if layer == P.TEAM_PARAM_GUIDE then
      P.read_only_look()
    end
    return table.unpack(r, 1, r.n)
  end)
end

VRFW.host.wrap_once("SetupOpenFromBeforeSoccerStart", "BasicQOL.prematch", function(orig, ...)
  P.stage = P.NONE
  return orig(...)
end)

VRFW.host.wrap_once("SetupFormationMenuCommon", "BasicQOL.prematch", function(orig, ...)
  local r = table.pack(orig(...))
  if VRFW.param.has(P.SUB_KEY) then
    P.sub = VRFW.param.get(P.SUB_KEY) or 0
    VRFW.param.clear(P.SUB_KEY)
    if VRFW.online_play() or (P.sub ~= P.EDIT_OWN and P.sub ~= P.RIVAL_DATA) then
      P.sub = 0
    end
    if P.sub == P.RIVAL_DATA then
      P.stage = P.WAITING
      -- an editor already open (retail no longer asks its check) is told by one ask now
      P.opened = false
      P.try("open check", IsEndOpenAnimeAllDelayInLayers)
    end
    P.log("team editor opened from the lineup, mode", P.sub)
    P.close_label()
    P.read_only_look()
  end
  return table.unpack(r, 1, r.n)
end)

-- frame-calls: draws the rival lineup once, in the Step after the editor's own open check answered true (P.opened,
-- set by that check's wrap above); every other frame reads two Lua fields and calls nothing
VRFW.host.wrap_once("Step", "BasicQOL.prematch", function(orig, ...)
  local r = table.pack(orig(...))
  if P.opened and P.stage == P.WAITING then
    P.try("rival lineup", P.show_rival)
  end
  return table.unpack(r, 1, r.n)
end)

VRFW.host.wrap_once("CloseFormationMenu", "BasicQOL.prematch", function(orig, ...)
  if P.sub ~= P.RIVAL_DATA and P.sub ~= P.EDIT_OWN then
    return orig(...)
  end
  if P.stage == P.CLOSED or not IsEnableProcStateEvent() then
    return
  end
  if P.sub == P.RIVAL_DATA then
    return P.data_close()
  end
  P.stage = P.CLOSED
  return P.edit_close()
end)

VRFW.host.wrap_once("OnSetupCloseButtonLayer", "BasicQOL.prematch", function(orig, ...)
  local r = table.pack(orig(...))
  P.close_label()
  return table.unpack(r, 1, r.n)
end)

VRFW.host.wrap_once("AddButtonGuideInfo", "BasicQOL.prematch", function(orig, a1, a2, a3, a4, a5, command, ...)
  if P.read_only() and command ~= P.CMD_ENTER then
    return
  end
  return orig(a1, a2, a3, a4, a5, command, ...)
end)

-- The read-only view refuses every choice but the close button.
for _, callback in ipairs({"OnEnter", "OnDecideFocus"}) do
  VRFW.host.wrap_once(callback, "BasicQOL.prematch", function(orig, layer, ...)
    if P.rival_view() and layer ~= P.CLOSE_BUTTON then
      funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0003@)
      return 1
    end
    return orig(layer, ...)
  end)
end

VRFW.host.wrap_once("OnFunction", "BasicQOL.prematch", function(orig, id, ...)
  if P.rival_view() and not P.ALLOWED_FUNCTIONS[id] then
    return 1
  end
  return orig(id, ...)
end)
