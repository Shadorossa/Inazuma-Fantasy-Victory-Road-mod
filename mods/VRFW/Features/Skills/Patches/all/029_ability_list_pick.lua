-- lua_patch.scope: lazy
-- menu_engine: the move list picking a move for another screen, VRFW.ability_list_pick (docs/framework/ability-list-pick.md).
-- A mod whose screen opens the move list (ability_list_menu) to pick a move says so here (start / stop); other mods learn
-- of the pick (on_change, current) and refuse rows of it (refuse / refused) without knowing which mod picks. The order the
-- mods register in does not matter: a listener added while a pick runs hears it at once, and a refusal counts from the
-- moment it is registered.
if VRFW.ability_list_pick == nil then
  local Pick = { active = nil, listeners = {}, refusers = {}, log = nil }
  --- Advanced: The move list's pick for another screen, shared by the mod that picks and the mods that follow it.
  VRFW.ability_list_pick = Pick

  -- One log line of the library (VRFW.logger, made at the first line: no call while the file loads).
  local function log(...)
    Pick.log = Pick.log or VRFW.logger.new("VRFW.ability_list_pick")
    Pick.log(...)
  end

  local function sorted_keys(t)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys)
    return keys
  end

  local function tell(pick)
    for _, id in ipairs(sorted_keys(Pick.listeners)) do
      local ok, err = pcall(Pick.listeners[id], pick)
      if not ok then
        log("listener " .. id .. " failed: " .. tostring(err))
      end
    end
  end

  --- Advanced: VRFW.ability_list_pick.start(owner, info): the list now picks for `owner` (the picking mod's name).
  --- `info` (a table, may be nil): `chara` (the status handle of the player picked for, 0 = none), `slot` (the
  --- picker's own slot number) and any field of the owner. Tells every listener. Call: in a handler, before the game's
  --- OnInit builds the list.
  function Pick.start(owner, info)
    local pick = {}
    for k, v in pairs(type(info) == "table" and info or {}) do pick[k] = v end
    pick.owner = tostring(owner)
    pick.chara = tonumber(pick.chara) or 0
    Pick.active = pick
    tell(pick)
  end

  --- Advanced: VRFW.ability_list_pick.stop(): the pick ended (the list closes or no longer picks). Tells every
  --- listener with nil. Call: in a handler.
  function Pick.stop()
    if Pick.active == nil then return end
    Pick.active = nil
    tell(nil)
  end

  --- Advanced: VRFW.ability_list_pick.current(): the running pick ({ owner, chara, slot, ... }), nil when the list
  --- does not pick for another screen. Call: in a handler.
  function Pick.current()
    return Pick.active
  end

  --- Advanced: VRFW.ability_list_pick.on_change(id, fn): fn(pick or nil) runs when a pick starts or stops; added while
  --- a pick runs, it runs at once with it. Same id again replaces it; fn = nil removes it. Call: in a handler or at load.
  function Pick.on_change(id, fn)
    Pick.listeners[tostring(id)] = type(fn) == "function" and fn or nil
    if type(fn) == "function" and Pick.active ~= nil then
      local ok, err = pcall(fn, Pick.active)
      if not ok then
        log("listener " .. tostring(id) .. " failed: " .. tostring(err))
      end
    end
  end

  --- Advanced: VRFW.ability_list_pick.refuse(id, fn): fn(move, pick) answers a reason (a string) when move `move`
  --- cannot be picked in the running pick, nil when it can. Same id again replaces it; fn = nil removes it. Call: in a
  --- handler or at load.
  function Pick.refuse(id, fn)
    Pick.refusers[tostring(id)] = type(fn) == "function" and fn or nil
  end

  --- Advanced: VRFW.ability_list_pick.refused(move): the first refusal of move `move` in the running pick (refusers in
  --- id order), nil when none refuses or no pick runs. The picking mod asks it with its own test of a row. Call: in a
  --- handler.
  function Pick.refused(move)
    local pick = Pick.active
    if pick == nil then return nil end
    for _, id in ipairs(sorted_keys(Pick.refusers)) do
      local ok, why = pcall(Pick.refusers[id], move, pick)
      if not ok then
        log("refuser " .. id .. " failed: " .. tostring(why))
      elseif type(why) == "string" and why ~= "" then
        return why
      end
    end
    return nil
  end
end
