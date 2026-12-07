do
  local KEY = VRFW.name_ids.vrfw_menu_scene_npcs --[[crc32 vrfw_menu_scene_npcs]]
  local NPC = 3492492454 --[[crc32 NPC: the object kind of the field's NPCs]]
  local UPDATE = 183670132 --[[(kind) request the update of a kind of field object]]
  local UPDATING = 4179060571 --[[(kind) -> the objects of that kind are updating]]
  local LOAD = 2983896291 --[[the field's load step after an NPC update (NPCUpdate)]]
  local LOADING = 3451717529 --[[-> true while that load step is busy]]
  local REPORT = VRFW.commands.VRFW_MENU_SCENE_NPCS --[[CMND_VRFW_MENU_SCENE_NPCS (step, info)]]
  local STATE = VRFW.commands.VRFW_MENU_SCENE_STATE --[[CMND_VRFW_MENU_SCENE_STATE () -> …, 6th: 1 = the scene's map is up]]
  -- The scene entry (setting_top_menu/150_menu_scene.lua) sets the param and sends this event: a window up then hears it,
  -- one that comes up later finds the param at its first frame; neither reads the param every frame.
  local EVENT = "VRFW.menu_scene.npcs"
  local co = nil
  local asked, listening = false, false
  -- true when the scene's state may have changed since the last look (CMND_VRFW_MENU_SCENE_STATE's feed); a menu the
  -- feed cannot reach looks every frame while asked
  local stale, hears_state = true, false
  local function heard()
    asked, stale = true, true
  end
  local function state_changed()
    stale = true
  end
  local function run()
    VRFW.host.command(UPDATE, NPC)
    VRFW.host.command(REPORT, "asked", "NPC update requested")
    local f = 0
    while VRFW.host.command(UPDATING, NPC) == true and f < 600 do
      f = f + 1
      coroutine.yield()
    end
    local g = 0
    VRFW.host.command(LOAD)
    while VRFW.host.command(LOADING) == true and g < 600 do
      g = g + 1
      coroutine.yield()
    end
    VRFW.host.command(REPORT, "ready", string.format("%d frame(s) updating, %d frame(s) loading%s", f, g, (f >= 600 or g >= 600) and ", gave up" or ""))
  end
  -- the asked update's scene, looked at once per state change: its map up starts the update; no scene up or on its way
  -- ("idle") drops the request (a scene that left before this window opened: the straight reset after the «Game
  -- modes» hub's pick left the param, and the window asked the state every frame for good)
  local function look()
    if hears_state then stale = false end
    local r = table.pack(VRFW.host.command(STATE))
    if r[6] == 1 then
      asked = false
      if VRFW.param.has(KEY) then
        VRFW.param.clear(KEY)
        co = coroutine.create(run)
      end
    elseif r[1] == "idle" then
      asked = false
      if VRFW.param.has(KEY) then
        VRFW.param.clear(KEY)
        VRFW.host.command(VRFW.commands.VRFW_LOG, "menu_scene", "rpg_info_window",
          "NPC update request dropped: no scene is up or on its way")
      end
    end
  end
  local post = PostStep
  if type(post) == "function" then
    -- frame-calls: asks the scene state only while an NPC update is asked (event or param at the first frame), once
    -- per change of that state (its feed), then steps the update coroutine; idle frames call nothing
    function PostStep(...)
      local r = table.pack(post(...))
      if not listening then
        listening = true
        if VRFW.menu_event ~= nil then
          VRFW.menu_event.on(EVENT, VRFW.crc32("rpg_info_window"), "VRFW.menu_scene.npcs", heard)
        end
        local scene = VRFW.menu_scene
        hears_state = scene ~= nil and type(scene.on_state) == "function"
          and scene.on_state("VRFW.menu_scene.npcs.state", state_changed) == true
        asked = VRFW.param.has(KEY)
      end
      if co == nil and asked and stale then
        look()
      end
      if co ~= nil and coroutine.status(co) ~= "dead" then
        local ok, err = coroutine.resume(co)
        if not ok then
          VRFW.host.command(VRFW.commands.VRFW_LOG, "menu_scene", "rpg_info_window", "NPC update error", tostring(err))
          VRFW.host.command(REPORT, "ready", "error " .. tostring(err))
        end
      end
      return table.unpack(r, 1, r.n)
    end
    -- the host sees its hook points still run under this wrapper
    VRFW.host.record_wrapper(PostStep, post)
  end
end
