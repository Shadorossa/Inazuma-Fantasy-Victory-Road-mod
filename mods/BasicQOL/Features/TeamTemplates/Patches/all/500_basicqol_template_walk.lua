-- lua_patch.scope: lazy
-- L1 / R1 over every team template on the screens that show one team (the team dock and its lineup): the next template
-- goes into one of the game's docks and the screen's own step draws that dock (docs/mods/basicqol.md B4).
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.template_walk == nil then
  local W = {
    USE = VRFW.crc32("CMND_BASICQOL_TEMPLATE_USE"),         -- (template, owner, 1 = online squad) -> team set; nil, refusal code
    LET_GO = VRFW.crc32("CMND_BASICQOL_TEMPLATE_LET_GO"),   -- (owner)
    STEPS = { [VRFW.crc32("left")] = -1, [VRFW.crc32("right")] = 1 },   -- the key's direction argument
  }

  --- How many templates L1 / R1 can walk now: the player's own offline docks, of a save that has them; nil otherwise.
  function W.count()
    if VRFW.team_dock.is_owned() or VRFW.team_dock.online() then
      return nil
    end
    return BasicQOL.template_bank.count()
  end

  --- The step (-1 / 1) of OnFunction's (id, direction) when it is L1 / R1 of a team screen; nil otherwise.
  function W.step(id, direction)
    return id == VRFW.menu_keys.NEXT_DOCK and W.STEPS[direction] or nil
  end

  --- The template `step` away from `shown` among `count`, round both ends.
  function W.beside(shown, step, count)
    return (shown - 1 + step) % count + 1
  end

  --- Draws dock `team_set` with the game's own step: `set_shown` writes the screen's shown team set one step before it,
  --- then retail(...) steps onto it and draws.
  function W.draw(team_set, step, set_shown, retail, ...)
    set_shown(team_set - step)
    local results = table.pack(retail(...))
    VRFW.team_dock.emit("page_changed")
    return table.unpack(results, 1, results.n)
  end

  --- Shows template `template` on the screen `walk` = { owner (keeps the template in its dock), menu (its input waits for
  --- the refusal notice), step, set_shown }; `retail`(...) = the game's OnFunction. Call only from that callback.
  function W.show(walk, template, retail, ...)
    VRFW.team_dock.emit("page_changing")
    local team_set, code = VRFW.host.command(W.USE, template, walk.owner, 0)
    if type(team_set) ~= "number" then
      BasicQOL.template_bank.refuse(template, code, walk.menu)
      return
    end
    return W.draw(team_set, walk.step, walk.set_shown, retail, ...)
  end

  --- `owner` keeps no template in a dock any more (its screen closed).
  function W.let_go(owner)
    VRFW.host.command(W.LET_GO, owner)
  end

  --- Advanced: Walk over every team template for the screens that show one team.
  BasicQOL.template_walk = W
end
