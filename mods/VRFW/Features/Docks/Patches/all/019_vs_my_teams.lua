-- lua_patch.scope: lazy
-- VRFW.vs_my_teams (docs/framework/team-templates.md «The pointed rival»): which team the screen «Compete against my
-- team» (soccer_vs_mydock_menu) points at now, for whoever draws beside its list (a 3D scene, a badge). The mod that
-- draws the list is the source; the others ask, never read the game's list focus: the list may show teams that are in
-- no dock.
if VRFW.vs_my_teams == nil then
  local V = { source = nil, listeners = {} }
  --- Advanced: The pointed rival of the screen «Compete against my team»: the list's mod sets it, any other mod reads it.
  VRFW.vs_my_teams = V

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.vs_my_teams")
    logger(...)
  end

  -- Runs listener `fn` of `owner` with the pointed rival; a failure is logged, the other listeners still run.
  local function tell(owner, fn, why)
    local ok, err = pcall(fn, V.rival(), why)
    if not ok then
      log("listener", owner, "failed:", tostring(err))
    end
  end

  --- Advanced: Sets the source: fn() -> the pointed rival as VRFW.vs_my_teams.rival answers it, nil before there is one.
  function V.set_source(fn)
    if type(fn) ~= "function" then
      return false, "a source is a function"
    end
    V.source = fn
    return true
  end

  --- Advanced: The pointed rival, or nil before the screen points at one (or without a source): { index, count (its place and
  --- how many the list goes over), template (its number, nil in a list of docks), empty, own_set (the team set of the own
  --- team) } and, when not empty, { set (its dock's team set, nil for a template in no dock), read_set (a team set number
  --- every team set command of this menu answers for it, docked or not), name, emblem, uniform, person (his captain for
  --- a menu scene: VRFW.menu_scene_team_captain) }. The same table until the rival or the own team changes: do not write it.
  function V.rival()
    if V.source == nil then
      return nil
    end
    return V.source()
  end

  --- Advanced: fn(rival, why) runs once each time the pointed rival ("rival") or the own team ("own") changes, and once
  --- now ("now") when there is a rival already; never while the player is still passing teams. One listener per owner: a
  --- nil fn removes it.
  function V.on_rival(owner, fn)
    V.listeners[owner] = fn
    if fn ~= nil and V.rival() ~= nil then
      tell(owner, fn, "now")
    end
  end

  --- Advanced: The source calls it after the pointed rival ("rival") or the own team ("own") changed.
  function V.changed(why)
    for owner, fn in pairs(V.listeners) do
      tell(owner, fn, why)
    end
  end
end
