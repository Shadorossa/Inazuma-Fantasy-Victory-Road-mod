-- The lineup screen: the players wear the builds of the team it shows (VRFW.team_loadout.show), so a player edited in a
-- dock that is not the active one keeps the edit in that dock, and the same card in the active team keeps its own build.
if VRFW.host ~= nil and VRFW.team_loadout ~= nil then
  local STEM = "team_dock_formation_menu"
  local K = {
    PARAM_TEAM_SET = VRFW.menu_keys.LINEUP_TEAM_SET,  -- read and cleared by the game's OnInit
    SET_LOCAL = "n",                                  -- the retail local of the team set the screen shows (L1 / R1 change it)
    SHOWN_FEED = "VRFW.team_loadout_shown",  -- the shown team set (-1 = none), sent when it changes
    OWNER = "VRFW.team_loadout.lineup",
    MEMBERS = "SetupMemberCharaStHdlList",            -- the retail setup of the shown team's members, before its cards are drawn
  }
  local TL = VRFW.team_loadout
  VRFW.team_loadout_setup.in_lineup = true
  local S = { param = nil, shown = nil }

  -- The team set the screen shows: its retail local, else the parameter it opened with; nil when neither is read.
  local function viewed()
    local set = VRFW.host.local_value(STEM, K.SET_LOCAL)
    if type(set) == "number" then
      return set
    end
    return S.param
  end

  -- Another screen let the shown team go (the feed names another team set, or none): the players wear it again at the
  -- next step (the change of team itself is worn below).
  local function heard(shown)
    if S.shown ~= nil and shown ~= S.shown then
      S.shown = nil
    end
  end

  VRFW.host.on(STEM, "OnInit", {id = "VRFW.team_loadout.lineup", phase = "before", fn = function()
    S.param = VRFW.param.has(K.PARAM_TEAM_SET) and VRFW.param.get(K.PARAM_TEAM_SET) or nil
    S.shown = nil
    if not VRFW.menu_event.listen(K.SHOWN_FEED, K.OWNER, heard) then
      TL.log("lineup: the shown team feed does not reach this screen")
    end
  end})

  -- The players wear team set `set` when it is not the one they wear for this screen already.
  local function wear(set, why)
    if type(set) ~= "number" or set < 0 or set == S.shown then
      return
    end
    S.shown = set
    local ok, e = pcall(TL.show, set, why)
    if not ok then
      TL.log("lineup: the shown team was not worn:", tostring(e))
    end
  end

  -- The screen sets up the members of the team it shows (it opened, L1 / R1): the players wear that team before the
  -- game draws its cards and checks its staff slots, so every value a team set gives (builds, the roles its slots give
  -- through the roster signal) is in place for the draw.
  VRFW.host.on(STEM, K.MEMBERS, {id = "VRFW.team_loadout.lineup", phase = "before", fn = function(set)
    wear(type(set) == "number" and set or viewed(), "lineup")
  end})

  -- The team the screen shows now (L1 / R1 write its retail local): worn when it is not worn yet. Reads a local only.
  VRFW.host.on(STEM, "Step", {id = "VRFW.team_loadout.lineup", phase = "after", fn = function()
    wear(viewed(), "lineup")
  end})

  -- Another team goes into a dock: the players wear it again, also when it is the dock they wear already.
  VRFW.team_dock.on("page_changing", K.OWNER, function() S.shown = nil end)

  -- The screen closes: the players wear the active team's builds again (the shown team keeps its edits). The screen
  -- itself lets its team go, whatever opens next: a lineup left straight for a match (the dock closing with it) kept the
  -- shown team worn into the match, built with that team's builds, until the pre-match screen rewrote the players
  -- inside the match.
  VRFW.host.on(STEM, "FinalizeMenu", {id = "VRFW.team_loadout.lineup", phase = "before", create = true, fn = function()
    if S.shown == nil then
      return
    end
    S.shown = nil
    local ok, e = pcall(TL.show, nil, "lineup closed")
    if not ok then
      TL.log("lineup: the shown team was not let go:", tostring(e))
    end
  end})
end
