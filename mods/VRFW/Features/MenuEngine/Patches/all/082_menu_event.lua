-- Menu events between menus and mods: on, emit, off. Call only from OnInit, Step or another callback.
-- lua_patch.scope: used
-- handlers[name][owner] = fn: one script can hold several subscriptions to the same event, one per owner.
VRFW.menu_event = VRFW.menu_event or {handlers = {}, owners = {}}
do
  local E = VRFW.menu_event
  E.pending = E.pending or {}    -- subscriptions asked before the framework's commands answered (VRFW_menu_event_ready)
  --- Internal: command hashes of the menu event plugin (EVENT, ON, OFF).
  E.CMD = {EVENT = VRFW.commands.VRFW_MENU_EVENT, ON = VRFW.commands.VRFW_MENU_EVENT_ON,
    OFF = VRFW.commands.VRFW_MENU_EVENT_OFF}
  --- Internal: the why of VRFW.menu_event.on when the framework's commands do not answer yet (the loader turns them on
  --- at the end of its start, after the first menus ran): the subscription is made when they do (VRFW_menu_event_ready).
  E.LATER = "later"
  --- VRFW.menu_event.MODEL_BUILT: the event the 3D model view sends each time a menu model is built.
  E.MODEL_BUILT = "VRFW.menu_model_built"

  --- Internal: the feed subscriptions VRFW.menu_event.listen made in this menu, by owner: what the first call answered.
  E.listening = E.listening or {}

  --- VRFW.menu_event.listen(feed, tag, fn[, ready]): subscribes this Lua state to the menu feed `feed` (the key a script gives VRFW.menu_feed.set) while it lives, as owner "<tag>@<this state>", so fn(...) gets each delivery. Asked once per state: a later call only sets fn and answers what the first one did. Returns true when subscribed or waiting for the framework's commands (VRFW.menu_event.LATER: ready() runs once they answer); false when no feed reaches this state. Call only from OnInit, Step or another callback.
  function E.listen(feed, tag, fn, ready)
    local owner = tag .. "@" .. tostring(E):gsub("^table: ", "")
    local known = E.listening[owner]
    if known ~= nil then
      E.handlers["VRFW.feed:" .. feed][owner] = fn
      return known
    end
    local ok, why = E.on("VRFW.feed:" .. feed, 0, owner, fn, ready)
    known = ok or why == E.LATER
    E.listening[owner] = known
    return known
  end

  --- VRFW.menu_event.on(name, menu, owner, fn[, ready]): runs fn when another script emits event `name`, while menu `menu` (the CRC-32 of the receiving script's menu name) is open; `menu` 0 = a script that is no menu object (title_main): as long as its Lua state lives. Returns true when registered; false, VRFW.menu_event.LATER when the framework's commands do not answer yet: the subscription is then made as soon as they do, and ready() runs then (events sent before were not heard). Call only from OnInit, Step or another callback.
  function E.on(name, menu, owner, fn, ready)
    E.handlers[name] = E.handlers[name] or {}
    E.handlers[name][owner] = fn
    E.owners[owner] = true
    local ok, r = pcall(funcLuaCommand, E.CMD.ON, name, menu, owner)
    if not E.finalize_wrapped then
      E.finalize_wrapped = true
      local game_finalize = FinalizeMenu
      --- Retail override: drops this menu's subscriptions, then finalizes.
      function FinalizeMenu(...)
        for o in pairs(E.owners) do
          VRFW.host.command(E.CMD.OFF, o)
        end
        E.owners, E.handlers, E.listening = {}, {}, {}
        if type(game_finalize) == "function" then
          return game_finalize(...)
        end
      end
      VRFW.host.record_wrapper(FinalizeMenu, game_finalize)
    end
    if ok and r == nil then
      E.pending[#E.pending + 1] = {name = name, menu = menu, owner = owner, ready = ready}
      return false, E.LATER
    end
    return ok and r == true
  end

  --- VRFW.menu_event.off(owner): drops every event subscription of owner. Call only from OnInit, Step or another callback.
  function E.off(owner)
    E.owners[owner], E.listening[owner] = nil, nil
    for _, by_owner in pairs(E.handlers) do
      by_owner[owner] = nil
    end
    pcall(funcLuaCommand, E.CMD.OFF, owner)
  end

  --- VRFW.menu_event.emit(name, ...): sends a menu event. Returns how many listeners got it. Call only from OnInit, Step or another callback.
  function E.emit(name, ...)
    local n = VRFW.host.command(E.CMD.EVENT, name, ...)
    return tonumber(n) or 0
  end
end

--- Called by the framework in this script's state at its first frame after the framework's commands answer: makes the subscriptions asked before (VRFW.menu_event.LATER) that are still wanted, then runs their ready().
function VRFW_menu_event_ready()
  local E = VRFW.menu_event
  local waiting = E.pending
  E.pending = {}
  for _, p in ipairs(waiting) do
    local by_owner = E.handlers[p.name]
    if by_owner ~= nil and by_owner[p.owner] ~= nil then
      local ok, r = pcall(funcLuaCommand, E.CMD.ON, p.name, p.menu, p.owner)
      if ok and r == true and type(p.ready) == "function" then
        pcall(p.ready)
      end
    end
  end
end

--- Called by the framework in this script's state once per subscription `owner` to event `name`.
function VRFW_menu_event_deliver(name, owner, ...)
  local by_owner = VRFW.menu_event.handlers[name]
  local fn = by_owner ~= nil and by_owner[owner] or nil
  if type(fn) == "function" then
    fn(...)
  end
end
