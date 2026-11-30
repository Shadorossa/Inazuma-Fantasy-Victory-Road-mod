-- The lineup screen: the players wear the builds of the team it shows (VRFW.team_loadout.show), so a player edited in a
-- dock that is not the active one keeps the edit in that dock, and the same card in the active team keeps its own build.
if VRFW.host ~= nil and VRFW.team_loadout ~= nil then
  local STEM = "team_dock_formation_menu"
  local K = {
    PARAM_TEAM_SET = VRFW.menu_keys.LINEUP_TEAM_SET,  -- read and cleared by the game's OnInit
    SET_LOCAL = "n",                                  -- the retail local of the team set the screen shows (L1 / R1 change it)
    CHECK_EVERY = 30,                                 -- steps between two reads of the stored shown team
  }
  local TL = VRFW.team_loadout
  TL.in_lineup = true
  local S = { param = nil, shown = nil, steps = 0 }

  -- The team set the screen shows: its retail local, else the parameter it opened with; nil when neither is read.
  local function viewed()
    local host = VRFW.host.hosts ~= nil and VRFW.host.hosts[STEM] or nil
    local ok, set = pcall(function() return host.L[K.SET_LOCAL] end)
    if ok and type(set) == "number" then
      return set
    end
    return S.param
  end

  VRFW.host.on(STEM, "OnInit", {id = "VRFW.team_loadout.lineup", phase = "before", fn = function()
    S.param = VRFW.param.has(K.PARAM_TEAM_SET) and VRFW.param.get(K.PARAM_TEAM_SET) or nil
    S.shown, S.steps = nil, 0
  end})

  -- The team shown changed (the screen opened, L1 / R1), or another screen let the shown team go: the players wear it.
  VRFW.host.on(STEM, "Step", {id = "VRFW.team_loadout.lineup", phase = "after", fn = function()
    S.steps = S.steps + 1
    if S.shown ~= nil and S.steps % K.CHECK_EVERY == 0 and TL.playing_set() ~= S.shown then
      S.shown = nil
    end
    local set = viewed()
    if type(set) == "number" and set >= 0 and set ~= S.shown then
      S.shown = set
      local ok, e = pcall(TL.show, set, "lineup")
      if not ok then
        TL.log("lineup: the shown team was not worn:", tostring(e))
      end
    end
  end})
end
