-- The lineup (pitch view): L1 / R1 walk every team template, as on the team dock (BasicQOL.template_walk). A player being
-- moved to another team walks the game's 11 docks: no template enters or leaves a dock under the move.
if VRFW.host ~= nil then
  local STEM = "team_dock_formation_menu"
  local OWNER = "team_lineup"
  local walked = false                          -- this opening keeps a template in a dock

  VRFW.host.on(STEM, "OnFunction", { id = "BasicQOL.template_walk", phase = "around", fn = function(retail, id, direction, ...)
    local W = BasicQOL.template_walk
    local step = W.step(id, direction)
    local locals = step ~= nil and VRFW.host.locals(STEM) or nil
    if locals == nil or VRFW.host.call_global("IsChangeMemberMode") == true then
      return retail(id, direction, ...)
    end
    local before, count = locals.n, W.count()
    local shown = count ~= nil and BasicQOL.template_numbers.of_team_set(before) or nil
    if shown == nil then
      return retail(id, direction, ...)
    end
    walked = true
    local target = nil
    local results = table.pack(W.show({ owner = OWNER, menu = VRFW.name_ids.soccer_formation_menu, step = step,
      set_shown = function(set)
        target = set + step
        locals.n = set
      end }, W.beside(shown, step, count), retail, id, direction, ...))
    if target ~= nil and locals.n ~= target then
      -- the screen did not take the key (its cards are still opening): it shows the team it showed
      locals.n = before
      VRFW.host.command(W.USE, shown, OWNER, 0)
    end
    return table.unpack(results, 1, results.n)
  end })

  VRFW.host.on(STEM, "FinalizeMenu", { id = "BasicQOL.template_walk", phase = "before", create = true, fn = function()
    if walked then
      walked = false
      BasicQOL.template_walk.let_go(OWNER)
    end
  end })
end
