-- lua_patch.scope: menus (registers its host.on handlers at load, in every menu)
-- menu_scene (VRFW, docs/framework/menu-scene.md «A root menu over the kept map»): a root menu that the title opens as its
-- top menu over a menu scene's map ([[VRFW.Menu.SceneRootMenu]]) takes the scene up once its layers exist:
-- CMND_VRFW_MENU_SCENE_ROOT_MENU moves the camera to its shot and answers the layers it hides (its full-screen background: the map shows behind it, down to
-- the bottom edge) and the field menus the scene closes (the field HUD); this service hides them (again when the menu
-- opens one later, OnOpenLayer) and closes them. The scene's actors are kept by 072_menu_scene_actors.lua in the same menu.
-- A declared root menu the game opens itself with no scene up (the game's own way back to it after a match: a root menu
-- of the rpg MenuState) leaves at its OnInit, before its first frame, under a black cover: once the game's autosave of
-- its open is written it hands over to the scene loader in the same rpg scene (VRFW.reset.scene_hand_over: no reset, no
-- carry, no reload of the game); the leaving menu's own Steps and input do nothing meanwhile. A root menu declared with
-- `on_request` stays bare: it asks for its scene itself (VRFW.reset.hand_over with `scene`) and opens the screen fade over
-- it when it wants.
do
  local R = {
    ROOT_MENU = VRFW.commands.VRFW_MENU_SCENE_ROOT_MENU,   -- CMND_VRFW_MENU_SCENE_ROOT_MENU (menu) -> { key, hide_layers, close_menus } | ""
    HOSTS = VRFW.commands.VRFW_MENU_SCENE_HOSTS,           -- CMND_VRFW_MENU_SCENE_HOSTS (menu) -> a scene may be under it, it comes at every open
    FADE_LAYERS = VRFW.commands.VRFW_MENU_SCENE_FADE_LAYERS,  -- CMND_VRFW_MENU_SCENE_FADE_LAYERS () -> "layer alpha 0 a, 1 a, …"
    VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,             -- CMND_SET_LAYER_VISIBLE (layer, index, on)
    LAYER_EXISTS = VRFW.commands.IS_EXIST_LAYER,           -- CMND_IS_EXIST_LAYER (layer, index)
    MENU_EXISTS = VRFW.commands.IS_EXIST_MENU_OBJECT,      -- (menu) -> the menu object exists
    IS_MENU_OPEN = VRFW.commands.IS_EXIST_MENU,            -- CMND_IS_EXIST_MENU (menu) -> the menu is open
    CLOSE = VRFW.commands.CLOSE_MENU_OBJECT,               -- CMND_CLOSE_MENU_OBJECT (menu)
    MINIMAP = VRFW.commands.FIELD_MINIMAP_VISIBLE,         -- (on) the field's minimap shown / hidden
    INSTANCES = 16,                                        -- At most this many instances of a hidden layer are hidden.
    CLOSE_FRAMES = 120,                                    -- the frames the field menus are closed again as they open
    FADE = VRFW.commands.FADE,                             -- (1 to black | 0 in, seconds, bright-fade layer)
    ROOM_LAYER = 1,                                        -- the bright-fade layer the scene's black cover held (flow.md)
    SCREEN_BLACK = VRFW.commands.BRIGHT_IS_CLOSED,         -- () -> true while the screen fade holds black
    FADING = VRFW.commands.BRIGHT_IS_FADE,                 -- () -> true while a screen fade runs
    STATE = VRFW.commands.VRFW_MENU_SCENE_STATE,          -- () -> the scenes' state ("idle": no scene is up or on its way)
    CLOCK_MS = VRFW.commands.VRFW_CLOCK_MS,                -- () -> the framework's monotonic real-time milliseconds
    LEAVE_INPUT = { "OnEnter", "OnBack", "OnFunction", "OnDecideFocus" },  -- the input callbacks a leaving menu ignores
  }
  local st = { hosting = false, scene = nil, frames = 0, hidden = {}, reopened = {}, closed = {}, shown = false,
    room_in = false, room_frame = 0, up_ms = nil }
  local logger

  -- The service's log, made on its first line (a library only defines at load).
  local function log(...)
    logger = logger or VRFW.logger.new("menu_scene, root menu")
    logger(...)
  end

  local function warn(...)
    logger = logger or VRFW.logger.new("menu_scene, root menu")
    logger.warn(...)
  end

  -- every instance of layer `id` hidden
  local function HideLayer(id)
    local n = 0
    for k = 0, R.INSTANCES - 1 do
      if k > 0 and VRFW.host.menu_command(R.LAYER_EXISTS, id, k) ~= true then break end
      VRFW.host.menu_command(R.VISIBLE, id, k, false)
      n = n + 1
    end
    return n
  end

  -- the scene's field menus closed while they open (the field state brings its HUD up after the hand-over); each
  -- menu's close is logged once (a menu object that stays after its close is closed again, not logged again)
  local function CloseField(menus)
    for _, m in ipairs(menus) do
      if VRFW.host.menu_command(R.MENU_EXISTS, m) == true or VRFW.host.command(R.IS_MENU_OPEN, m) == true then
        VRFW.host.command(R.CLOSE, m)
        if not st.closed[m] then
          st.closed[m] = true
          log("field menu", m, "closed (the field HUD off under the root menu)")
        end
      end
    end
    if #menus > 0 then VRFW.host.command(R.MINIMAP, false) end
  end

  -- this menu's script name (the root menu's registry name), read once while the chunk loads
  local HERE = VRFW.host ~= nil and VRFW.host.script() or nil

  -- The room (the map and its people) faded in: at once, or, over a photo of scene actors, once its first set stands
  -- (072_menu_scene_actors.lua, VRFW.menu_scene.people_ready; at most its gate's frames) over the scene's
  -- actor_fade_seconds, so the team comes in with the stadium instead of popping in over it.
  local function RoomIn()
    local scene = st.scene
    local ms = VRFW.menu_scene or {}
    local why = "no people to wait for"
    if scene.people == 1 and type(ms.people_ready) == "function" then
      local ready = ms.people_ready(scene.key) == true
      if not ready and st.frames <= (ms.people_gate_frames or 0) then return end
      why = ready and "its people stand" or "its people still not all standing after the gate's frames"
    end
    st.room_in, st.room_frame = true, st.frames
    local seconds = tonumber(scene.room_fade_seconds) or 0
    VRFW.host.command(R.FADE, 0, seconds, R.ROOM_LAYER)
    -- the menu's own screen fade-in, held while its people were made (HoldScreen): with the room, the same seconds
    local screen = ""
    if st.screen_held then
      st.screen_held = false
      VRFW.host.command(R.FADE, 0, seconds)
      screen = " with the menu's held screen fade-in"
    end
    local now = tonumber(VRFW.host.command(R.CLOCK_MS))
    log(HERE, "room layer", R.ROOM_LAYER, "faded in over", seconds, "s" .. screen .. ": the map and its people are drawn under the menu;",
      why, "after", st.frames, "frame(s),",
      (now and st.up_ms) and string.format("%.0f ms", now - st.up_ms) or "? ms", "after the menu's first frame")
  end

  -- The menu's own screen fade-in (VRFW.reset.fade(false), the hub's StepOpen) held while the room waits for its people:
  -- the whole menu stays black, cards included, and RoomIn fades the screen and the room in together (owner
  -- 2026-12-03). Its input callbacks do nothing meanwhile (nothing to press on a black screen). Answers true when held.
  local function HoldScreen()
    local scene = st.scene
    if not st.hosting or scene == nil or scene.people ~= 1 or st.room_in or st.leaving then return false end
    if not st.screen_held then
      st.screen_held = true
      log(HERE, "screen fade-in held until its people stand, after", st.frames, "frame(s)")
    end
    if not st.input_hooked then
      st.input_hooked = true
      for _, point in ipairs(R.LEAVE_INPUT) do
        VRFW.host.on(HERE, point, { hosted_only = true, id = "VRFW.menu_scene.root_menu.held", phase = "around", fn = function(nxt, ...)
          if not st.screen_held then return nxt(...) end
        end })
      end
    end
    return true
  end
  VRFW.menu_scene = VRFW.menu_scene or {}
  --- Internal: true when this root menu's screen fade-in waits for its photo's people (VRFW.reset.fade asks it).
  VRFW.menu_scene.hold_screen_fade = HoldScreen
  --- Internal: true when this menu opened as a root menu over a menu scene's map (its field state runs under the menu).
  function VRFW.menu_scene.root_menu_up()
    return st.scene ~= nil
  end
  --- VRFW.menu_scene.on_state(owner, fn): runs fn() before the next frame entry of this menu after the menu scene's state (CMND_VRFW_MENU_SCENE_STATE: state and key) changed (also once at the first frame entry after it starts listening, when the state changed before in this session); `owner` names the listener within this script (VRFW.menu_event.listen). Answers false when the news cannot reach this script. Call only from OnInit, Step or another callback.
  function VRFW.menu_scene.on_state(owner, fn)
    return VRFW.menu_event.listen("VRFW.menu_scene.state", owner, function() fn() end)
  end
  --- VRFW.menu_scene.on_actors(owner, fn): runs fn() before the next frame entry of this menu after what CMND_VRFW_MENU_SCENE_ACTORS answers is made of changed besides the state (a scene's people list, its guests, the root menu's team photo); like on_state. Call only from OnInit, Step or another callback.
  function VRFW.menu_scene.on_actors(owner, fn)
    return VRFW.menu_event.listen("VRFW.menu_scene.actors", owner, function() fn() end)
  end

  -- The menu leaves for its scene (VRFW.reset.scene_hand_over took the way): its own Step and input callbacks do
  -- nothing from now until its close (no open, no fade-in, no press under the black); its Steps resume the way while it
  -- waits for the game's save job and the fade. A refused hand-over gives the menu back its Steps and input.
  -- Hooked only on this open, so no other menu pays for it.
  local function Leave(co)
    st.leaving, st.leave = true, co
    VRFW.host.on(HERE, "Step", { hosted_only = true, id = "VRFW.menu_scene.root_menu.leave", phase = "around", fn = function(nxt, ...)
      if not st.leaving then return nxt(...) end
      local way = st.leave
      if way == nil or coroutine.status(way) ~= "suspended" then return end
      local ok, took = coroutine.resume(way)
      if not ok then
        st.leave = nil
        warn(HERE, "the way into its scene failed while it waited:", tostring(took))
      elseif coroutine.status(way) == "dead" and took ~= true then
        st.leaving, st.leave = false, nil
        log(HERE, "the hand-over into its scene was refused: the menu stays, with no scene under it")
      end
    end })
    for _, point in ipairs(R.LEAVE_INPUT) do
      VRFW.host.on(HERE, point, { hosted_only = true, id = "VRFW.menu_scene.root_menu.leave", phase = "around", fn = function(nxt, ...)
        if not st.leaving then return nxt(...) end
      end })
    end
  end

  -- The handlers go to the host's queue, which the host runs once this menu's patches are loaded (host.settle): the
  -- chunk itself only defines.
  if HERE ~= nil then
    VRFW.host_queue = type(VRFW.host_queue) == "table" and VRFW.host_queue or {}
    table.insert(VRFW.host_queue, { "on", HERE, "OnInit", { hosted_only = true, id = "VRFW.menu_scene.root_menu.init", phase = "after", fn = function()
      local hosts, loads, bare = VRFW.host.command(R.HOSTS, HERE)
      st.hosting = hosts == true
      st.scene, st.frames, st.hidden, st.reopened, st.closed, st.shown = nil, 0, {}, {}, {}, false
      st.room_in, st.room_frame, st.up_ms, st.screen_held = false, 0, nil, false
      st.leaving, st.leave = false, nil
      -- (only a declared root menu: a scene's own menu, the main menu, opens with no scene up at every title and loads its
      -- scene itself, so it never hands over: its hand-over was refused at every title, "no scene loads for root menu")
      -- opened by the game with no scene up: into its scene before anything is drawn, the game's autosave (the menu's
      -- own, started at this open) waited for under the black in the menu's Steps, then handed over to the scene loader
      -- in this rpg scene (VRFW.reset.scene_hand_over; the reset way reloaded the whole game: owner log 2026-12-09)
      if st.hosting and loads == true and bare == true and VRFW.host.command(R.STATE) == "idle" then
        local co = coroutine.create(function() return VRFW.reset.scene_hand_over(HERE, log) end)
        local ok, took = coroutine.resume(co)
        if not ok then
          warn(HERE, "the way into its scene failed:", tostring(took))
        elseif took == true or coroutine.status(co) == "suspended" then
          st.hosting = false
          Leave(co)
        end
      end
    end } })
    -- A hidden layer the menu opens after the first frame (its group's own open, which shows the layer again: the
    -- «Game modes» hub's full-screen background covered the clubroom and its team photo, owner 2026-11-25) is hidden
    -- again as it opens, as the title's own scene does (title_menu_2 150_menu_scene.lua, OnOpenLayer).
    table.insert(VRFW.host_queue, { "on", HERE, "OnOpenLayer", { hosted_only = true, id = "VRFW.menu_scene.root_menu.layers", phase = "after", fn = function(_, a1, a2)
      if st.scene == nil or not st.hidden[a1] then return end
      VRFW.host.menu_command(R.VISIBLE, a1, a2 or 0, false)
      if not st.reopened[a1] then
        st.reopened[a1] = true
        log(HERE, "layer", a1, "instance", a2 or 0, "opened by the menu: hidden again (the map shows through)")
      end
    end } })
    -- Before the menu's own Step: the scene's black cover is released before the menu's first fade-in, which the cover
    -- would turn black again (the menu then stayed black after the cover's timeout).
    -- frame-calls: works only while st.hosting: the first CLOSE_FRAMES frames over a menu scene, then until the screen
    -- fade that RoomIn starts is over (at most CLOSE_FRAMES frames after it); then calls nothing
    table.insert(VRFW.host_queue, { "on", HERE, "Step", { hosted_only = true, id = "VRFW.menu_scene.root_menu", phase = "before", fn = function()
      if not st.hosting then return end
      st.frames = st.frames + 1
      if st.scene == nil then
        -- the first frame with the menu's layers: the scene answers once, when this menu opened over it
        st.hosting = false
        local scene = VRFW.host.command(R.ROOT_MENU, HERE)
        if type(scene) ~= "table" then return end
        st.scene, st.hosting = scene, true
        local hidden = 0
        for _, id in ipairs(scene.hide_layers or {}) do
          st.hidden[id] = true
          hidden = hidden + HideLayer(id)
        end
        log(HERE, "over the menu scene", scene.key, "(no reset):", hidden, "layer instance(s) hidden")
        -- The cover kept the room's bright-fade layer black through every fade-in of the load (the field's, the
        -- title's); released, the layer stays black until a fade-in of its own, which the scene's main menu makes when
        -- it goes up (title_menu_2 MS_GoUp) and a root menu never makes (the owner's black «Game modes» of
        -- 2026-11-25). RoomIn makes it: at once under the menu's own screen fade, or once the photo stands.
        st.up_ms = tonumber(VRFW.host.command(R.CLOCK_MS))
      end
      if not st.room_in then RoomIn() end
      if not st.shown and VRFW.host.command(R.SCREEN_BLACK) ~= true and VRFW.host.command(R.FADING) ~= true then
        -- the menu's own fade-in is over: its page and the scene behind it are on screen
        st.shown = true
        log(HERE, "on screen over", st.scene.key, "after", st.frames, "frame(s): screen fade open, room layer in;",
          tostring(VRFW.host.command(R.FADE_LAYERS)))
      end
      -- The menu is judged against the fade RoomIn starts, not against the menu's first frame: a room that waited
      -- for its people starts its fade-in after CLOSE_FRAMES, and that fade still ran when the check came (owner log
      -- 2026-12-03 21:01:30, the hub on screen a moment later).
      if st.frames <= R.CLOSE_FRAMES then
        CloseField(st.scene.close_menus or {})
      elseif st.shown then
        st.hosting = false
      elseif st.room_in and st.frames - st.room_frame >= R.CLOSE_FRAMES then
        st.hosting = false
        if st.scene.on_request ~= true then
          warn(HERE, "not on screen", R.CLOSE_FRAMES, "frame(s) after the room's fade-in began: the screen fade still holds black (closed",
            tostring(VRFW.host.command(R.SCREEN_BLACK)), ", fading", tostring(VRFW.host.command(R.FADING)), ")")
        end
      end
    end } })
  end
end
