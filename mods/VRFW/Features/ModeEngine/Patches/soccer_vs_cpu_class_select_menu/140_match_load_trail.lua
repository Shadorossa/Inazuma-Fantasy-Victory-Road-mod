-- The match load trail of the class select (docs/framework/diagnostics.md «Match load trail»): retail OnDecideFocus
-- reserves the match (CMND_RESERVE_SOCCER), then closes soccer_vs_cpu_list_menu and itself; soccer_top_menu's OpenList
-- waits for the list to go before it closes the hub, and only then does the reserved match load. One line when the
-- reservation is asked and when it answers, one per close it asks (with the list's state right after the call), one when
-- the decide returns: a line that never comes names the step where the decide stopped. Hooks and wraps only; no engine
-- call at load; per frame only the five looks at 1, 2, 5, 30 and 120 frames after the list's close (the close waits in the
-- menu controller's event queue: CMND_VRFW_MENU_EVENTS).
-- After the graft vrfw_free_match (order 130): it writes OnDecideFocus anew, so a wrap made before it never runs.
if VRFW.host ~= nil then
  local C = VRFW.commands
  local LIST = VRFW.ids.crc32("soccer_vs_cpu_list_menu")
  local OBJECT_STATE = VRFW.crc32("CMND_VRFW_MENU_OBJECT_STATE")
  local EVENTS = VRFW.crc32("CMND_VRFW_MENU_EVENTS")
  local SELF = VRFW.ids.crc32("soccer_vs_cpu_class_select_menu")
  -- the frames after the list's close at which the trail looks again (the close waits in the controller's event queue)
  local LOOK_AT = { [1] = true, [2] = true, [5] = true, [30] = true, [120] = true }
  local since_close = nil
  local OWNER = "VRFW.match_load.class_select"
  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.match_load")
    logger(...)
  end
  -- the list menu's state through the real commands (no hook of this VM answers for it), and where its menu object's
  -- update stands (CMND_VRFW_MENU_OBJECT_STATE: a close without animation is dropped while its state is 2)
  local function list_state()
    local ok_e, up = pcall(VRFW.host.real_menu_command, C.IS_EXIST_MENU_OBJECT, LIST)
    local ok_c, closing = pcall(VRFW.host.real_command, C.IS_CLOSING_MENU_OBJECT, LIST)
    local ok_o, object = pcall(VRFW.host.real_command, OBJECT_STATE, LIST)
    local ok_q, events = pcall(VRFW.host.real_command, EVENTS, LIST)
    local ok_s, own = pcall(VRFW.host.real_command, OBJECT_STATE, SELF)
    return string.format("list exists %s, list closing %s, list object %s, list events %s, class select object %s",
      ok_e and tostring(up) or "unread", ok_c and tostring(closing) or "unread", ok_o and tostring(object) or "unread",
      ok_q and tostring(events) or "unread", ok_s and tostring(own) or "unread")
  end

  VRFW.host.hook_command(C.RESERVE_SOCCER, function(nxt, id, game, stadium, difficulty, ...)
    log("class select reserves the match:", VRFW.ids.hex_text(game), VRFW.ids.hex_text(stadium), tostring(difficulty))
    local r = table.pack(nxt(id, game, stadium, difficulty, ...))
    log("class select reservation answered", tostring(r[1]), ":", list_state())
    return table.unpack(r, 1, r.n)
  end, OWNER)

  VRFW.host.hook_command(C.CLOSE_MENU_OBJECT, function(nxt, id, menu, ...)
    local r = table.pack(nxt(id, menu, ...))
    log("class select closes menu", VRFW.ids.hex_text(menu), ": answered", tostring(r[1]), ";", list_state())
    if VRFW.ids.unsigned(menu) == LIST then since_close = 0 end
    return table.unpack(r, 1, r.n)
  end, OWNER)

  -- frame-calls: only at five frames after the list's close, then never again
  VRFW.host.wrap_once("Step", OWNER .. ".after_close", function(step, ...)
    if since_close ~= nil then
      since_close = since_close + 1
      if LOOK_AT[since_close] then
        log("class select, frame " .. since_close .. " after the list's close:", list_state())
      end
      if since_close >= 120 then since_close = nil end
    end
    return step(...)
  end, { create = true })

  VRFW.host.wrap_once("OnDecideFocus", OWNER, function(decide, ...)
    local r = table.pack(decide(...))
    log("class select decide returned:", list_state())
    return table.unpack(r, 1, r.n)
  end)
end
