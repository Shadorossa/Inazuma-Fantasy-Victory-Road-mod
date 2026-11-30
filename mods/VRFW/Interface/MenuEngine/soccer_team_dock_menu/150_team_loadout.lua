-- The team dock: the team made active gets its players' values back (VRFW.team_loadout); a lineup screen opened from it
-- lends its team's builds to the players only while it is up; the team set the list shows is the team set in use while
-- the list is up (VRFW.team_loadout.view).
if VRFW.host ~= nil and VRFW.team_loadout ~= nil then
  local STEM = "soccer_team_dock_menu"
  local SHOW_DOCK = "SetShowTeamDockNo"            -- the retail setter of the dock the list shows, before it draws it
  local LINEUP = VRFW.name_ids.team_dock_formation_menu
  local EXISTS = VRFW.commands.IS_EXIST_MENU       -- a funcLuaCommand command: VRFW.menu.presence.ask sends funcLuaCommand
  local seen = nil
  local lineup = false

  VRFW.host.on(STEM, "OnInit", {id = "VRFW.team_loadout", phase = "after", fn = function()
    seen = VRFW.team_loadout.active_set()
    lineup = false
    VRFW.team_loadout.show(nil, "team dock")
  end})

  -- The list turns to a dock (its opening, L1 / R1, the lineup's opening): that dock is the team set in use before the
  -- game draws its cards, so the roster signal's scripts (the roles its staff slots give) are in place for the draw.
  VRFW.host.on(STEM, SHOW_DOCK, {id = "VRFW.team_loadout.list_view", phase = "before", fn = function(set)
    if type(set) == "number" then
      VRFW.team_loadout.view(set)
    end
  end})

  -- The list closes: the worn team is the team set in use again.
  VRFW.host.on(STEM, "FinalizeMenu", {id = "VRFW.team_loadout.list_view", phase = "before", create = true, fn = function()
    VRFW.team_loadout.view(nil)
  end})

  -- The retail dock redraws its active background after the active team changes.
  VRFW.host.on(STEM, "SetActiveDockBackground", {id = "VRFW.team_loadout", phase = "after", fn = function()
    local now = VRFW.team_loadout.active_set()
    if now ~= nil and now ~= seen then
      seen = now
      VRFW.team_loadout.sync("active team")
    end
  end})

  -- Back from the lineup screen: the players wear the active team's builds again (the shown team keeps its edits).
  -- frame-calls: the lineup's presence comes from VRFW.menu.presence, asked again only after a menu opened or closed
  VRFW.host.on(STEM, "Step", {id = "VRFW.team_loadout.lineup_closed", phase = "after", fn = function()
    local up = VRFW.menu.presence.ask(EXISTS, LINEUP)
    if lineup and not up then
      VRFW.team_loadout.show(nil, "lineup closed")
    end
    lineup = up
  end})
end
