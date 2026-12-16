-- The walk of a Chronicle route node ([VRFW.RouteNode.Walk], docs/framework/route-board.md §14), on the field HUD's
-- frames while the field mode VRFW.route_walk is on.
-- * `Board = "board"` (default): walking onto the node's point asks whether to open the node; yes = back to the
--   Chronicle board, which opens the node (the board's rw_walk.lua).
-- * `Board = "overhead"`: the node's host (`Npc`, a scene character) stands on the point; the talk input next to him
--   raises the camera to the 2D board's angle (CMND_VRFW_FIELD_OVERHEAD_OPEN, a fixed view) and opens the chain board
--   over the map (its overlay form, vrfw_chain_overlay); B closes both, a picked tile goes back to the board with the
--   pick (vrfw_route_walk_pick), which plays it as a chain match. The view opens at the arrival when the board asked
--   for it (vrfw_route_walk_view: the walk again after a chain match).
do
  local RW = {
    KEY = "VRFW.route_walk",                       -- the field mode (mods/VRFW/Features/FieldModes/field_modes.toml)
    MAP = VRFW.commands.VRFW_MAP_WALK_MAP,         -- () -> the id of the map the field is on, 0 during a map jump
    RETURN = VRFW.commands.VRFW_FIELD_RETURN,      -- () -> true when the board is reserved (the field mode left)
    MENU_HOLD = VRFW.commands.VRFW_FIELD_MENU_HOLD, -- every frame of a question or the view: Start / Select wait
    WALK = VRFW.commands.VRFW_TEAM_ROUTE_NODE_WALK, -- (node index) -> map, entry, "x,z,radius", hour, map name, npc, kit, facing, overhead, spacing, view
    POS = VRFW.commands.GET_CTRL_CHARA_POS,         -- () -> x, y, z of the walker
    TEXT = VRFW.commands.TEXT_GET,                 -- (text id) -> string
    -- the view from above (docs/framework/field-overhead.md)
    OV_OPEN = VRFW.commands.VRFW_FIELD_OVERHEAD_OPEN,   -- (map, x, y, z, height, pitch, fov, rise, speed, ring, yaw, fixed) -> ok, why
    OV_STATE = VRFW.commands.VRFW_FIELD_OVERHEAD_STATE, -- () -> phase, …
    OV_CLOSE = VRFW.commands.VRFW_FIELD_OVERHEAD_CLOSE,
    PLAYER_CTRL = VRFW.commands.SET_PLAYER_CTRL_ENABLE, -- (on): the walker takes the pad and keys
    CHECK_INPUT = VRFW.commands.CHECK_INPUT_CMD, RPG_CTRL = VRFW.crc32("RPG_CTRL"),
    TALK_INPUT = VRFW.crc32("CMD_VRFW_MENU_SCENE_TALK"), -- the field's one talk input (mods/VRFW/Features/MenuEngine/Menus/Inputs/menu_scene_talk.toml)
    OPEN_MENU = VRFW.commands.OPEN_MENU_OBJECT, IS_MENU = VRFW.commands.IS_EXIST_MENU_OBJECT,
    -- the host: a scene character (the menu scenes' actor path, menu-scene.md «Scene actors with the NPC pack»)
    CREATE = VRFW.commands.CREATE_SCN_CHARA, KIT_CREATE = 3201418067, BUILDING = 72150831, FADE = 2558183053,
    SHOW = 1890282463, MOTION = 3429940381, DELETE = 2054212170,
    SCALE_COLUMN = 1,                              -- create argument 15, the chara_scale column with the game's fallbacks (072_menu_scene_actors_body.lua)
    MOTION_PACK = VRFW.commands.VRFW_SCN_CHARA_MOTION_PACK, MOTION_SET = VRFW.commands.VRFW_CHARA_MOTION_SET,
    HOST_CLIPS = { VRFW.crc32("NPC腕組み立ち1L"), VRFW.crc32("NPC立ち1L") }, -- his NPC pack's stand, the plain stand
    HOST_PACK = "p060",                            -- the NPC pack that holds HOST_CLIPS
    HOST_BUILD_FRAMES = 600,                       -- a host not built after these frames is dropped (the point alone stays)
    HOST_POSE_FRAMES = 12,                         -- frames between the pose and the fade in (the face set)
    P_NODE = VRFW.crc32("vrfw_route_walk_node"),   -- params the board sets before the walk: the node index, its piece
    P_PIECE = VRFW.crc32("vrfw_route_walk_piece"),
    P_OPEN = VRFW.crc32("vrfw_route_walk_open"),   -- set: the board opens the node when it comes back
    P_PICK_BACK = VRFW.crc32("vrfw_route_walk_pick"), -- the tile picked over the map (the board plays it)
    P_VIEW = VRFW.crc32("vrfw_route_walk_view"),   -- set by the board: the view opens at the arrival
    P_OVERLAY = 2339267890,                        -- crc32 vrfw_chain_overlay: the chain board's overlay form (node + 1)
    TEXT_PLAY = VRFW.crc32("vrfw_route_walk_play"), -- «Play «{1}»?» (the node's chain title)
    TEXT_OPEN = VRFW.crc32("vrfw_route_walk_open_node"), -- a node without a chain
    EVERY = 6,                                     -- frames between two looks at the walker's place
    REARM = 2,                                     -- the question again only after this many radii away
    AIM_SETTLE_FRAMES = 20,                                   -- aiming frames before the chain board is laid over the view
    ARRIVAL = 30,                                  -- frames after the host shows before the view opens at the arrival
  }
  local st = { walk = nil, armed = true, co = nil, frame = 0, host = nil, view = nil, at_arrival = false, away = false }
  local log = VRFW.logger.new("route_walk")

  local function F(cmd, ...)
    return funcLuaCommand(cmd, ...)
  end

  -- The walking node's walk: {node, map, x, z, r, map_name, npc, kit, facing, overhead, view = {pitch, yaw, fov, height}}, or nil.
  local function walk_of()
    if not VRFW.param.has(RW.P_NODE) then return nil end
    local node = VRFW.param.get(RW.P_NODE)
    local map, _, p, _, name, npc, kit, facing, overhead, _, view = VRFW.host.command(RW.WALK, node)
    if type(map) ~= "number" or map == 0 or type(p) ~= "string" then return nil end
    local x, z, r = string.match(p, "^([^,]+),([^,]+),([^,]+)$")
    x, z, r = tonumber(x), tonumber(z), tonumber(r)
    if x == nil or z == nil or r == nil then return nil end
    local w = { node = node, map = VRFW.ids.unsigned(map), x = x, z = z, r = r, map_name = tostring(name or ""), npc = tonumber(npc) or 0,
      kit = tonumber(kit) or 0, facing = tonumber(facing) or 180, overhead = overhead == true }
    local v = {}
    for n in string.gmatch(tostring(view or ""), "[^,]+") do v[#v + 1] = tonumber(n) end
    if #v == 4 then w.view = { pitch = v[1], yaw = v[2], fov = v[3], height = v[4] } end
    if w.overhead and (w.map_name == "" or w.view == nil) then
      log("overhead walk of node", node, "without its map name or view: the point asks instead")
      w.overhead = false
    end
    return w
  end

  -- The host: made once on the point, posed, faded in.
  local function host_make(w)
    local rot = math.rad(w.facing)
    local h, how
    if w.kit ~= 0 then
      h = F(RW.KIT_CREATE, w.npc, 1, w.x, 0, w.z, 0, rot, 0, 9, true, false, 0, false, 1, RW.SCALE_COLUMN, false, 255, w.kit,
        0xFFFF, 0, false, 0, 0, false, false, true, false)
      how = string.format("kit 0x%08X", VRFW.ids.unsigned(w.kit))
    end
    if type(h) ~= "number" or h == 0 then
      h = F(RW.CREATE, w.npc, 1, w.x, 0, w.z, 0, rot, 0, 9, true, false, 0, false, 0, RW.SCALE_COLUMN)
      how = (how and how .. " gave nothing: " or "") .. "his own clothes"
    end
    if type(h) ~= "number" or h == 0 then
      log(string.format("walk host 0x%08X not created (%s): the point alone opens the node", VRFW.ids.unsigned(w.npc), how))
      st.host = { phase = "failed" }
      return
    end
    F(RW.FADE, h, 0, 0, true)
    local set = VRFW.host.command(RW.MOTION_SET, w.npc)
    local okp, why = nil, "no motion set"
    if type(set) == "string" and set ~= "" then okp, why = F(RW.MOTION_PACK, h, set, RW.HOST_PACK) end
    st.host = { handle = h, phase = "building", age = 0 }
    log(string.format("walk host 0x%08X made at (%.2f, %.2f) facing %.0f, %s, motion pack %s", VRFW.ids.unsigned(w.npc),
      w.x, w.z, w.facing, how, okp == true and tostring(set) or ("not attached: " .. tostring(why))))
  end

  local function host_step(w)
    if w.npc == 0 then return end
    if st.host == nil then return host_make(w) end
    local a = st.host
    if a.phase == "failed" or a.phase == "shown" then return end
    a.age = a.age + 1
    if a.phase == "building" then
      if F(RW.BUILDING, a.handle) == true then
        if a.age >= RW.HOST_BUILD_FRAMES then
          F(RW.DELETE, a.handle)
          a.phase = "failed"
          log("walk host not built after", a.age, "frames: dropped")
        end
        return
      end
      F(RW.MOTION, a.handle, RW.HOST_CLIPS[1], 0, 0, 0, 0, 0.5)
      a.phase, a.posed_at = "posing", a.age
    elseif a.phase == "posing" and a.age - a.posed_at >= RW.HOST_POSE_FRAMES then
      F(RW.SHOW, a.handle, true)
      F(RW.FADE, a.handle, 1, 1, true)
      a.phase, a.shown_at = "shown", st.frame
      log("walk host shown after", a.age, "frames")
    end
  end

  local function host_drop()
    if st.host ~= nil and st.host.handle ~= nil and st.host.phase ~= "failed" then pcall(F, RW.DELETE, st.host.handle) end
    st.host = nil
  end

  -- the plain point's question (Board = "board")
  local function ask()
    local b = VRFW.chain ~= nil and VRFW.param.has(RW.P_PIECE) and VRFW.chain.of_piece(VRFW.param.get(RW.P_PIECE)) or nil
    local text
    if b ~= nil and b.title ~= "" then
      text = VRFW.text_fold.fill_template(VRFW.host.text(RW.TEXT_PLAY), b.title)
    else
      text = tostring(VRFW.host.command(RW.TEXT, RW.TEXT_OPEN) or "")
    end
    if not VRFW.question.ask(text) then
      log("the node's point: no, the walk goes on")
      return
    end
    VRFW.param.set(RW.P_OPEN, 1)
    if VRFW.host.command(RW.RETURN) == true then
      log("the node's point: yes, back to the board, which opens the node")
    else
      VRFW.param.clear(RW.P_OPEN)
      log("the node's point: yes, but the board was NOT reserved: the walk goes on")
    end
  end

  -- the view from above over the host (Board = "overhead")
  local function view_open(w, y)
    local v = w.view
    local ok, why = VRFW.host.command(RW.OV_OPEN, w.map_name, w.x, y or 0, w.z, v.height, v.pitch, v.fov, nil, nil, nil, v.yaw, 1)
    if ok ~= true then
      log("view from above not opened on", w.map_name, ":", tostring(why))
      return
    end
    F(RW.PLAYER_CTRL, false)
    st.view = { phase = "rising", aiming = 0 }
    log(string.format("view from above opened on %s over (%.2f, %.2f): pitch %.0f, yaw %.0f, fov %.0f, height %.0f",
      w.map_name, w.x, w.z, v.pitch, v.yaw, v.fov, v.height))
  end

  local function view_end(why)
    if st.view ~= nil then
      VRFW.host.command(RW.OV_CLOSE)
      F(RW.PLAYER_CTRL, true)
      log("view from above closed:", why)
    end
    st.view = nil
  end

  -- one frame of the open view: the chain board laid over it once the camera stands, its result once it closed
  local function view_step(w)
    local v = st.view
    VRFW.host.command(RW.MENU_HOLD)
    local phase = VRFW.host.command(RW.OV_STATE)
    if v.board then
      if VRFW.host.menu_command(RW.IS_MENU, VRFW.chain.MENU) == true then return end
      local t = VRFW.param.has(VRFW.chain.P_PICK) and (tonumber(VRFW.param.get(VRFW.chain.P_PICK)) or 0) or 0
      VRFW.param.clear(VRFW.chain.P_PICK)
      if t <= 0 then
        view_end("the chain board closed with no pick: walking again")
        st.armed = false
        return
      end
      VRFW.param.set(RW.P_PICK_BACK, t)
      if VRFW.host.command(RW.RETURN) == true then
        log("tile", t, "picked over the map: back to the board, which plays it")
        st.view = nil
      else
        VRFW.param.clear(RW.P_PICK_BACK)
        view_end("tile " .. t .. " picked but the board was NOT reserved")
      end
      return
    end
    if phase == "off" or phase == "returning" then
      view_end("the view went back by itself (" .. tostring(phase) .. ")")
      return
    end
    if phase ~= "aiming" then return end
    v.aiming = v.aiming + 1
    if v.aiming < RW.AIM_SETTLE_FRAMES then return end
    local b = VRFW.chain ~= nil and VRFW.param.has(RW.P_PIECE) and VRFW.chain.of_piece(VRFW.param.get(RW.P_PIECE)) or nil
    if b == nil then
      view_end("the node has no chain board")
      return
    end
    VRFW.param.clear(VRFW.chain.P_PICK)
    VRFW.param.clear(VRFW.chain.P_HUB)
    VRFW.param.clear(VRFW.chain.P_PICK_CHAIN)
    VRFW.param.set(VRFW.chain.P_CHAIN, b.i)
    VRFW.param.set(RW.P_OVERLAY, w.node + 1)
    VRFW.host.command(RW.OPEN_MENU, VRFW.chain.MENU)
    v.board = true
    log("chain board", b.key, "laid over the view from above")
  end

  local function reset()
    if st.view ~= nil then view_end("the walk ended") end
    host_drop()
    st.walk, st.armed, st.co, st.frame, st.at_arrival, st.away = nil, true, nil, 0, false, false
  end

  -- Whether the walker is on another map than the node's (a door of VRFW.Map.Walk): the node's point and host wait there.
  local function away(w)
    if st.frame % RW.EVERY == 0 and st.view == nil then
      local map = VRFW.ids.unsigned(VRFW.host.command(RW.MAP))
      local was = st.away
      if map ~= 0 then st.away = map ~= w.map end   -- 0: a map jump runs, the next look knows
      if st.away and not was then host_drop() end
    end
    return st.away
  end

  local function step()
    if VRFW.field_walk.mode() ~= RW.KEY then
      if st.walk ~= nil or st.host ~= nil or st.view ~= nil then reset() end
      st.frame = 0
      return
    end
    st.frame = st.frame + 1
    if st.co ~= nil then
      VRFW.host.command(RW.MENU_HOLD)
      local ok, err = coroutine.resume(st.co)
      if not ok then log("the question failed: " .. tostring(err)) end
      if not ok or coroutine.status(st.co) == "dead" then st.co = nil end
      return
    end
    if st.walk == nil then
      st.walk = walk_of()
      if st.walk == nil then return end
      st.at_arrival = st.walk.overhead and VRFW.param.has(RW.P_VIEW)
      VRFW.param.clear(RW.P_VIEW)
    end
    local w = st.walk
    if away(w) then return end
    if w.overhead then host_step(w) end
    if st.view ~= nil then return view_step(w) end
    local x, y, z = funcLuaCommand(RW.POS)
    if type(x) ~= "number" or type(z) ~= "number" then return end
    local d2 = (x - w.x) ^ 2 + (z - w.z) ^ 2
    if w.overhead then
      if st.at_arrival and (st.host == nil or st.host.phase ~= "building" and st.host.phase ~= "posing")
          and st.frame >= RW.ARRIVAL then
        st.at_arrival = false
        log("the view opens at the arrival (after a chain match)")
        return view_open(w, y)
      end
      local near = d2 <= w.r * w.r
      if near and funcLuaCommand(RW.CHECK_INPUT, RW.RPG_CTRL, RW.TALK_INPUT) == true then
        log(string.format("the walker talks to the host at (%.2f, %.2f)", x, z))
        return view_open(w, y)
      end
      return
    end
    if st.frame % RW.EVERY ~= 0 then return end
    if st.armed and d2 <= w.r * w.r then
      st.armed = false
      log(string.format("the walker on the node's point (%.2f, %.2f): the question", x, z))
      st.co = coroutine.create(ask)
    elseif not st.armed and d2 > (w.r * RW.REARM) ^ 2 then
      st.armed = true
    end
  end

  -- frame-calls: off the route walk the field mode is asked only after a menu change (VRFW.field_walk.mode); during the walk it
  -- follows the walker's place and the talk key each frame: no engine event for either
  VRFW.host.wrap("PostStep", function(post)
    return function(...)
      local r = table.pack(post(...))
      local ok, err = pcall(step)
      if not ok then log("step failed: " .. tostring(err)) end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "VRFW.route_walk.PostStep" })
end
