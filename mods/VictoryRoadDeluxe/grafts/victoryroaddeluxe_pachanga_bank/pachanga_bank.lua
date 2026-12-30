-- shows, on the dock's own 5v5 pitch
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
@BONUS5@
do
  local PB = {
    KEY = @crc:victoryroaddeluxe_pb_dock@,
    LAYER = @crc:fr_bank5_field@,
    FRAME = @crc:team14_03_formation_frame@,
    FIELD_MESH = @crc:_formation_field01@,
    FIELD5_MESH = @crc:_formation_field02@,     -- fr_bank5_field's field
    -- Team-data commands (set, team, and so on).
    TEAMCMDS = {[@crc:CMND_GET_TEAM_SET_INFO@] = true, [@crc:CMND_SET_TEAM_SET_INFO@] = true, [@crc:CMND_REJECT_ALIGN_HUMAN@] = true, [VRFW.commands.TEAM_POSITION_MEMBER] = true,
                [@crc:CMND_GET_TEAM_CHARA_INDEX@] = true, [VRFW.commands.TEAM_DIRECTOR] = true,
                [VRFW.commands.TEAM_AI_ROLE] = true, [VRFW.commands.TEAM_BUILD_TYPE] = true},
    FRAME_LABELS = VRFW.menu_keys.FORMATION_FRAME_LABELS,
    FIELD5_LABELS = {VRFW.crc32("evt_b5_leader"), VRFW.crc32("evt_b5_leader_blank")},   -- the places' are added below
    LAST_PLACE = 18,     -- last place of a team: the third manager
    HIDE = {[@crc:soccer11_40_synergy_attachment_button_pillar@] = true,     -- soccer11_40_synergy_attachment_button_pillar
            [@crc:soccer11_40_synergy_attachment_button_flag@] = true},     -- soccer11_40_synergy_attachment_button_flag
    REFUSE = {[@crc:soccer11_12_formation_button@] = true, [@crc:soccer11_40_synergy_attachment_button_pillar@] = true, [@crc:soccer11_40_synergy_attachment_button_flag@] = true},
    STEM = "chara_bank_menu",
    on = false, dock = nil, logs = 0,
  }
  VictoryRoadDeluxe.friendly_bank = PB
  for place = 0, PB.LAST_PLACE do
    for _, label in ipairs({"evt_b5_card_%02d", "evt_b5_blank_%02d"}) do
      PB.FIELD5_LABELS[#PB.FIELD5_LABELS + 1] = VRFW.crc32(label:format(place))
    end
  end
  -- The 5v5 pitch opens and closes with the bank (its group row keeps the default flags) and stays hidden outside the
  -- 5v5 view. Retail's formation UI opens the formation layer by hand when it is not open yet (OpenCommonSoccerFormationUI)
  -- and the bank never closes it; outside the group the pitch would sit outside the bank's close and hold it.
  VRFW.paint.hidden({PB.LAYER})

  function PB.log(...)
    if PB.logs < 30 then
      PB.logs = PB.logs + 1
      PB.logger = PB.logger or VRFW.logger.new("EVT pachanga bank")
      PB.logger(...)
    end
  end

  -- The team-data commands of the 5v5 dock ask for its 5-player view (argument 3 = 1); a place / move on it too
  -- (argument 6 = 1). The arguments are forwarded exactly: the cross-call command counts trailing nils it never pushes,
  -- so a padded call breaks the called coroutine (crash under the bank's stats key).
  local team_commands = {VRFW.commands.TEAM_PLACE}
  for id in pairs(PB.TEAMCMDS) do
    team_commands[#team_commands + 1] = id
  end
  VRFW.host.hook_command(team_commands, function(nxt, h, ...)
    if PB.on then
      local a1, a2, a3, _, a5 = ...
      if PB.TEAMCMDS[h] and a1 == PB.dock and a2 == 0 then
        return VRFW.host.call_with_arg(nxt, 3, 1, h, ...)
      end
      if h == VRFW.commands.TEAM_PLACE and (a5 == 0 or a5 == nil) and PB.dock ~= 2 and (a1 == PB.dock or a3 == PB.dock) then
        PB.log("place / move on the 5v5 team", a1, a2, a3)
        return VRFW.host.call_with_arg(nxt, 6, 1, h, ...)
      end
    end
    return nxt(h, ...)
  end, "VictoryRoadDeluxe.pachanga_bank_team_commands")

  function PB.hide()
    for L in pairs(PB.HIDE) do
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, L, 0, false)
      VRFW.host.menu_command(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, L, false)
    end
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, PB.FRAME, PB.FIELD_MESH, false, 0)
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, PB.LAYER, PB.FIELD5_MESH, true, 0)
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_MODEL_ALPHA@, PB.LAYER, 0, 0, 1)
  end

--@lib victoryroaddeluxe_pachanga_kit.lua#KeepHidden
  function PB.guard()
    if type(VRFW.host) ~= "table" or type(VRFW.host.hook_command) ~= "function" then
      return
    end
    local menu = {menu = true}
    PachangaKeepHidden("VictoryRoadDeluxe.bank", PB.HIDE, function() return PB.on end, PB.hide)
    VRFW.host.hook_command(@crc:CMND_SET_MESH_VISIBLE@, function(nxt, id, layer, mesh, visible, ...)
      if PB.on and layer == PB.FRAME and mesh == PB.FIELD_MESH then
        return nxt(id, layer, mesh, false, ...)
      end
      if PB.on and layer == PB.LAYER and mesh == PB.FIELD5_MESH then
        return nxt(id, layer, mesh, true, ...)
      end
      return nxt(id, layer, mesh, visible, ...)
    end, "VictoryRoadDeluxe.bank_mesh_visible", menu)
    VRFW.host.hook_command(@crc:CMND_SET_LAYER_MODEL_ALPHA@, function(nxt, id, layer, index, a3, alpha, ...)
      if PB.on and layer == PB.LAYER then
        return nxt(id, layer, index, a3, 1, ...)
      end
      return nxt(id, layer, index, a3, alpha, ...)
    end, "VictoryRoadDeluxe.bank_field_alpha", menu)
  end

  function PB.free_slot(set)
    for pos = 0, PB.LAST_PLACE do
      local ok, idx = funcLuaCommand(VRFW.commands.TEAM_POSITION_MEMBER, set, 1, pos)
      if not ok or type(idx) ~= "number" then
        idx = pos
      end
      local ok2, h = funcLuaCommand(@crc:CMND_REJECT_ALIGN_HUMAN@, set, 1, idx, 0)
      if not ok2 or h == nil or h == 0 then
        return pos
      end
    end
    return -1
  end

--@lib victoryroaddeluxe_pachanga_kit.lua#WrapOnce
--@lib victoryroaddeluxe_pachanga_kit.lua#StoryPlay
  VictoryRoadDeluxe.friendly_bank_wrapped = VictoryRoadDeluxe.friendly_bank_wrapped or {}
  -- Global `name` becomes make(previous) once per function.
  local function wrapcb(name, make)
    PachangaWrapOnce(VictoryRoadDeluxe.friendly_bank_wrapped, name, make)
  end
  -- fn runs at `phase` ("before": fn(...); "after": fn(results, ...)) of the bank's function `name`.
  local function on(name, phase, fn)
    VRFW.host.on(PB.STEM, name, {id = "VictoryRoadDeluxe.pachanga_bank_" .. name .. "_" .. phase, phase = phase, fn = fn})
  end

  wrapcb("OnInit", function(orig)
    return function(...)
      PB.on, PB.dock = false, nil
      pcall(function()
        if VRFW.param.has(PB.KEY) then
          PB.dock = VRFW.param.get(PB.KEY)
          VRFW.param.clear(PB.KEY)
          PB.on = type(PB.dock) == "number" and not PachangaStoryPlay()
        end
      end)
      if PB.on then
        PB.guard()
      end
      VRFW.paint.show(PB.LAYER, 0, PB.on)
      local r = table.pack(orig(...))
      if PB.on and type(OnInitFormationCommon) == "function" and type(SetFormationLayer) == "function" then
        local got, fid = VRFW.host.command(@crc:CMND_GET_TEAM_SET_INFO@, PB.dock, 1, 4)
        local e = select(2, pcall(OnInitFormationCommon, got and fid or nil, nil, PB.dock, nil, nil, nil, true))
        SetFormationLayer(PB.LAYER)
        PB.log("5v5 bank of dock", PB.dock, "formation", tostring(fid), tostring(e))
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  wrapcb("ChangeTeamDock", function(orig)
    return function(a1, ...)
      if PB.on then
        PB.dock = a1
        PB.log("dock on screen", a1)
      end
      return orig(a1, ...)
    end
  end)

  wrapcb("SearchEmptyFormationPosition", function(orig)
    return function(a1, ...)
      if not PB.on or type(PB.dock) ~= "number" then
        return orig(a1, ...)
      end
      if type(IsCharaInTeam) == "function" and IsCharaInTeam(a1, PB.dock) then
        return -1, 255
      end
      local p = PB.free_slot(PB.dock)
      if p >= 0 then
        return PB.dock, p
      end
      return -1, 255
    end
  end)

  -- Both pitches of the bank are open and both hang the same card instances on their own locators, so the pitch not in
  -- use lets go of them; left on, the hidden 5v5 pitch pulls the 11v11 cards to its places.
  local function release(pitch, labels)
    for _, label in ipairs(labels) do
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, pitch, 0, label, false)
    end
  end
  -- At its setup, before it opens: its object does not detach a card already hung (no m_isDettachParentTraceOff).
  on("OnSetupLayer", "after", function(_, layer)
    if not PB.on and layer == PB.LAYER then
      release(PB.LAYER, PB.FIELD5_LABELS)
    end
  end)
  on("OnOpenLayer", "before", function(layer)
    if PB.on and layer == PB.FRAME then
      release(PB.FRAME, PB.FRAME_LABELS)
    end
  end)
  on("OnOpenLayer", "after", function(_, layer)
    if PB.on and (layer == PB.FRAME or layer == PB.LAYER or PB.HIDE[layer]) then
      PB.hide()
    end
    if PB.on and layer == PB.LAYER then
      pcall(function()
        PB.log("bank5 field open", tostring(VRFW.host.layers.open(PB.LAYER)),
          "visible", tostring(funcLuaMenuCommand(@crc:CMND_IS_LAYER_VISIBLE@, PB.LAYER, 0)),
          "field mesh", tostring(funcLuaMenuCommand(@crc:CMND_IS_MESH_VISIBLE@, PB.LAYER, PB.FIELD5_MESH, 0)))
      end)
    end
  end)

  for _, cb in ipairs({"OnDecideFocus", "OnEnter"}) do
    wrapcb(cb, function(orig)
      return function(a1, ...)
        if PB.on and PB.REFUSE[a1] then
          VRFW.host.command(@crc:CMND_SND_PLAY_SE@, @crc:sy0003@)
          return
        end
        return orig(a1, ...)
      end
    end)
  end

  -- Handles Z and C.
  on("UpdateTeamDockNoCommon", "after", function(_, a1, a2)
    if PB.on and type(a1) == "number" and type(a2) == "number" then
      pcall(function()
        local p = funcLuaMenuCommand(@crc:CMND_SEARCH_PRIM_INDEX@, PB.FRAME, 0, VRFW.menu_keys.PRIM_DOCK_NUMBER)
        funcLuaMenuCommand(VRFW.commands.SET_PRIM_NUMBER, PB.FRAME, 0, p, a1 - a2 + 1)
      end)
    end
  end)
  on("UpdateTeamNameCommon", "after", function(_, a1, a2)
    if PB.on then
      pcall(function()
        local ok, name = funcLuaCommand(@crc:CMND_GET_TEAM_SET_INFO@, a1, a2, 6)
        funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, PB.FRAME, @crc:_text_teamname01@,
          ok and name or "", 0)
      end)
    end
  end)

  function PB.open_bonus()
    MENU_DEF.SetPropertyValueForSoccerParameterMenu(PB.dock, 255, 1, false)
    VRFW.menu_input.set(@crc:chara_bank_menu@, false)
    if type(SetCharaBankInputEnabled) == "function" then
      SetCharaBankInputEnabled(false)
    end
    funcLuaCommand(@crc:CMND_OPEN_MENU_OBJECT@, @crc:soccer_parameter_menu@)
    coroutine.yield()
    waitFalse(function()
      return funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, @crc:soccer_parameter_menu@)
    end)
    coroutine.yield()
    VRFW.menu_input.set(@crc:chara_bank_menu@, true)
    if type(SetCharaBankInputEnabled) == "function" then
      SetCharaBankInputEnabled(true)
    end
  end
  wrapcb("OpenTeamBuildExplanationMenu", function(orig)
    return function(...)
      if PB.on and type(PB.dock) == "number" then
        PB.log("archetype button: 5v5 bonuses of dock", PB.dock)
        return select(2, VictoryRoadDeluxe.bonus5(PB.dock, "bank archetype", PB.open_bonus))
      end
      return orig(...)
    end
  end)

  wrapcb("OpenAndWaitTeamSkillParameterMenu", function(orig)
    return function(...)
      if PB.on and type(PB.dock) == "number" then
        return select(2, VictoryRoadDeluxe.bonus5(PB.dock, "bank", orig, ...))
      end
      return orig(...)
    end
  end)
end
