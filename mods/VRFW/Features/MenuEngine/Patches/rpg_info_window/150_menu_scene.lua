do
  local STATE, SCENE, FADE = VRFW.commands.VRFW_MENU_SCENE_STATE, VRFW.commands.VRFW_MENU_SCENE, VRFW.commands.FADE
  local W = {
    CTRL_POS = VRFW.commands.GET_CTRL_CHARA_POS,        -- CMND_GET_CTRL_CHARA_POS () -> x, y, z of the walker (0x5DAED2BD)
    NEAR = VRFW.commands.VRFW_MENU_SCENE_NEAR,          -- CMND_VRFW_MENU_SCENE_NEAR (key, x, y, z) -> handle | 0, metres, source, id, x, z | nil
    -- the talk input facing a person (mods/VRFW/Features/MenuEngine/Menus/Inputs/menu_scene_talk.toml: pad A, keyboard E)
    CHECK_INPUT = VRFW.commands.CHECK_INPUT_CMD, RPG_CTRL = VRFW.crc32("RPG_CTRL"),
    TALK_INPUT = VRFW.crc32("CMD_VRFW_MENU_SCENE_TALK"),
    WALK_MAP = VRFW.commands.VRFW_MENU_SCENE_WALK_MAP,  -- CMND_VRFW_MENU_SCENE_WALK_MAP (key) -> the walker's walk map | 0
    HEADING = VRFW.crc32("vrfw_menu_scene_heading"),    -- param: the walker's facing, tenths of a degree + 1 (setting_top_menu keeps it)
    STATUS = VRFW.commands.CHARA_STATUS,   -- character status (handle, field): 0 = level, 4 = chara_param card, 12 = rarity
    OPEN_MENU = VRFW.commands.OPEN_MENU_OBJECT, IS_MENU = VRFW.commands.IS_EXIST_MENU_OBJECT,
    PLATE = VRFW.crc32("personal_plate_menu"),
    P_PARAM = 3928123478, P_LEVEL = 3894267099, P_RARITY = 571278276, -- the plate's player, as the album page opens it
    CARD = VRFW.crc32("VRFW.plate_card"),
    MOVED = 0.05,              -- metres between two samples that count as a step (the facing follows the steps)
    NEAR_EVERY = 6,            -- frames between two asks for a bank person nearby
    -- the day / time badge (retail rpg_info_window: OnSetupLayer and UpdateDayTime(day, zone) draw it)
    BADGE = VRFW.crc32("rpg00_07_weekday_timezone_guide"),
    BADGE_DAY_MESH = VRFW.crc32("_gtxt_day_dmy01"),     -- its weekday text (the atlas has Monday..Friday only)
    WORKDAYS = 5,              -- weekdays 0..4 (Monday..Friday) have a day sprite (gtxt_day01..05)
    BADGE_EVERY = 60,          -- frames between two looks at the weekday and the time zone
    CLOCK = VRFW.commands.VRFW_MENU_SCENE_CLOCK,   -- CMND_VRFW_MENU_SCENE_CLOCK () -> local weekday (0 Monday), y, m, d
    TIME_ZONE = 656984730,     -- CMND_GET_GAME_TIME_ZONE () -> 0..4 from the game clock (the field mode's local clock)
    OPEN_LAYER = 629267548, CLOSE_LAYER = 1273612389,   -- CMND_OPEN_LAYER / CMND_CLOSE_LAYER (layer, index)
    MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE, -- (layer, mesh, on, index)
    -- The field's own buttons ask for their retail menus; the field mode routes them to nothing and the walk answers
    -- the ones its scene names (walk_overhead_requests, walk_travel_requests). Any other one (or the overhead view's
    -- request off its maps) plays the retail refused sound, never silence.
    -- the field menus routed to nothing: count so far, the last one's id, held (asked once), then their feed's news
    IGNORED = VRFW.commands.VRFW_FIELD_MENU_IGNORED,
    IGNORED_FEED = "VRFW.feed:VRFW.field_mode.ignored",
    PLAY_SE = VRFW.commands.SND_PLAY_SE,
    SE_REFUSED = VRFW.crc32("sy0003"),
    REFUSE_WAIT = 4,           -- frames a routed-to-nothing press waits: the same press may ask for an answered menu too
    REFUSE_GAP = 20,           -- frames between two refused sounds (one press can ask for two menus)
    TRAVEL_QUIET = 2,          -- more frames after a travel request in which a routed-to-nothing press stays quiet
    MENU_OPEN = VRFW.commands.VRFW_FIELD_MENU_OPEN,   -- (menu) -> ok, why: a field menu over the field
    -- The field's NPC update makes an entry only for a person whose model is in memory, so a walk map's people are
    -- asked again (CMND_RELOAD_NPC: the NPC manager rebuilds its table) the scene's walk_npc_reload_frames after the
    -- walker arrives on it, as the title asks after a scene's up (title_menu_2/151_menu_scene_npc_reload.lua).
    RELOAD_NPC = VRFW.commands.RELOAD_NPC,
    MAP_EVERY = 15,            -- frames between two looks at the walker's walk map
  }
  local faded = nil   -- the scene key a walkable scene's field was faded in for (once per run)
  local walk = { key = nil, x = nil, z = nil, heading = nil, frame = 0, page = nil, sc = nil, talk = nil, ignored = nil,
    refuse_at = nil, refused_at = nil, asked = nil, map = nil, map_frame = nil, near = nil, pressed = false }
  -- The overhead view of a walkable scene (scene keys walk_overhead_*; docs/framework/field-overhead.md): the field's
  -- own request (walk_overhead_requests) opens it, VRFW's Rust drives the camera and the ground cursor (CMND_VRFW_FIELD_OVERHEAD_*), this frame draws the
  -- ring and warps the walker where the cursor was confirmed.
  local OV = {
    OPEN = VRFW.commands.VRFW_FIELD_OVERHEAD_OPEN,   -- (map, x, y, z, height, pitch, fov, rise s, cursor m/s, ring m) -> ok, why
    STATE = VRFW.commands.VRFW_FIELD_OVERHEAD_STATE, -- () -> phase, result, x, y, z, on_screen, sx, sy, rx, ry
    CLOSE = VRFW.commands.VRFW_FIELD_OVERHEAD_CLOSE, -- () -> ok
    CONFIG = VRFW.commands.VRFW_CONFIG_GET,          -- (mod, path) -> the value(s) of the mod's [config]
    MENU_HOLD = VRFW.commands.VRFW_FIELD_MENU_HOLD,  -- every field menu request ignored for 0.5 s (Start, Esc)
    PLAYER_CTRL = VRFW.commands.SET_PLAYER_CTRL_ENABLE,  -- (on): the walker takes the pad and keys (retail prog_common)
    CTRL_HANDLE = VRFW.commands.CTRL_CHARA_HANDLE, PLACE = VRFW.commands.SCN_CHARA_PLACE,
    ROT = VRFW.commands.GET_SCN_CHARA_ROT,           -- (handle) -> ok, rx, ry, rz (radians)
    MAP_JUMP = VRFW.commands.RESERVE_MAP_JUMP,
    -- the ring: the retail quad of the HUD's cmn01_10_new_icon (instance 0) with VRFW's plain ring, tinted
    RING = VRFW.crc32("cmn01_10_new_icon"), RING_NODE = 1909474081 --[[icon_new01]], RING_MESH = 312193881 --[[_icon_new01]],
    RING_QUAD = 36,                                  -- the quad's own size (px)
    RING_CENTRE = { 132, 77 },                       -- the quad's centre from the layer's origin (px, y down)
    RING_ATLAS = "#/menu/220_img/vrfw_plain/vrfw_plain.g4tx", RING_SPRITE = VRFW.crc32("vrfw_plain_ring"),
    SCREEN_HALF = { 960, 540 },                      -- menu px of one screen unit (1920 x 1080)
    WARP_CHECK_FRAMES = 20,                          -- frames after the warp before the walker's place is checked
    WARP_METRES = 1.5,                               -- the walker this close to the point = warped
    -- the tunables a scene's [config.<walk_overhead_config>] may set (the Rust defaults when left out)
    TUNABLES = { "height", "pitch", "fov", "rise_seconds", "cursor_speed", "ring_radius" },
    RING_COLOUR = { 255, 255, 255 },
  }
  local ov = { active = false, ring = nil, colour = nil, warp = nil, refused = nil }

  local function ov_log(fmt, ...)
    VRFW.logger.new("menu_scene")("overhead view: " .. string.format(fmt, ...))
  end

  -- the walk map the walker is on, if the scene gives it the overhead view: its name
  local function ov_map(key)
    local sc = walk.sc
    if type(sc) ~= "table" or #(sc.walk_overhead_requests or {}) == 0 or type(sc.walk_overhead_maps) ~= "table" then return nil end
    local map = VRFW.host.command(W.WALK_MAP, key)
    for name, id in pairs(sc.walk_overhead_maps) do
      if id == map then return name, map end
    end
    return nil, map
  end

  local function ov_tunables(sc)
    local section = type(sc.walk_overhead_config) == "string" and sc.walk_overhead_config or ""
    local out = {}
    for i, k in ipairs(OV.TUNABLES) do
      local v = section ~= "" and VRFW.host.command(OV.CONFIG, sc.mod, section .. "." .. k) or nil
      out[i] = type(v) == "number" and v or nil
    end
    local colour = { OV.RING_COLOUR[1], OV.RING_COLOUR[2], OV.RING_COLOUR[3] }
    if section ~= "" then
      local r, g, b = VRFW.host.command(OV.CONFIG, sc.mod, section .. ".ring_colour")
      if type(r) == "number" and type(g) == "number" and type(b) == "number" then colour = { r, g, b } end
    end
    return out, colour
  end

  local function ring_hide()
    if ov.ring and ov.ring.shown then
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, OV.RING, 0, false)
      ov.ring.shown = false
    end
  end

  -- the ring's atlas came in: the ring's instance opened with its sprite
  local function ring_atlas_in(r)
    r.loading = false
    VRFW.host.menu_command(VRFW.commands.OPEN_LAYER, OV.RING, 0)
    local drawn = VRFW.host.menu_command(VRFW.commands.SET_SPRITE, OV.RING, VRFW.crc32(OV.RING_ATLAS), OV.RING_SPRITE, OV.RING_NODE, 0, 0)
    ov_log("ring atlas loaded, sprite %s", tostring(drawn))
  end

  -- Draws the ring at screen point (sx, sy) with half sizes (rx, ry) in screen units, once its atlas has loaded.
  local function ring_draw(sx, sy, rx, ry)
    local r = ov.ring
    if not r then
      r = { loading = true, shown = false }
      ov.ring = r
      VRFW.paint.texture(OV.RING_ATLAS, "VRFW.menu_scene.ring", function() ring_atlas_in(r) end)
    end
    if r.loading then return end
    local c = ov.colour or OV.RING_COLOUR
    VRFW.host.menu_command(VRFW.commands.SET_PRIM_COLOR, OV.RING, 0, OV.RING_MESH, c[1] / 255, c[2] / 255, c[3] / 255)
    local px, py = (sx + 1) * OV.SCREEN_HALF[1], (1 - sy) * OV.SCREEN_HALF[2]
    local kx, ky = 2 * rx * OV.SCREEN_HALF[1] / OV.RING_QUAD, 2 * ry * OV.SCREEN_HALF[2] / OV.RING_QUAD
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_LOCAL_SCALE, OV.RING, kx, ky, 1, 0)
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_LOCAL_POS, OV.RING, px - OV.RING_CENTRE[1], OV.RING_CENTRE[2] - py, 0, 0)
    if not r.shown then
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, OV.RING, 0, true)
      r.shown = true
      ov_log("ring shown at (%.0f, %.0f) px, scale %.2f x %.2f", px, py, kx, ky)
    end
  end

  local function ov_end()
    ring_hide()
    if ov.active then funcLuaCommand(OV.PLAYER_CTRL, true) end
    ov.active = false
  end

  local function ov_open(key, x, y, z)
    local name, map = ov_map(key)
    if not name then
      if ov.refused ~= map then
        ov.refused = map
        ov_log("no overhead view on map 0x%08X (not in walk_overhead_maps): the refused sound", VRFW.ids.unsigned(tonumber(map) or 0))
      end
      walk.refuse_at = walk.refuse_at or walk.frame
      return
    end
    local t, colour = ov_tunables(walk.sc)
    local ok, why = VRFW.host.command(OV.OPEN, name, x, y, z, t[1], t[2], t[3], t[4], t[5], t[6])
    if ok ~= true then
      ov_log("not opened on %s: %s", name, tostring(why))
      return
    end
    ov.active, ov.colour, ov.map, ov.map_id = true, colour, name, map
    funcLuaCommand(OV.PLAYER_CTRL, false)
    ov_log("opened on %s from (%.2f, %.2f, %.2f)", name, x, y, z)
  end

  -- the walker placed at (x, y, z) at once (the retail field placement of scene characters), checked a few frames later
  local function ov_warp(x, y, z)
    local h = funcLuaCommand(OV.CTRL_HANDLE)
    if type(h) ~= "number" or h == 0 then
      ov_log("warp: no controlled walker")
      return
    end
    local _, _, rot = funcLuaCommand(OV.ROT, h)
    rot = type(rot) == "number" and rot or 0
    funcLuaCommand(OV.PLACE, h, x, y, z, rot, true, false)
    ov.warp = { x = x, y = y, z = z, rot = rot, frames = 0 }
    walk.x, walk.z = nil, nil   -- the jump is no step: the kept facing stays the last walked one
    ov_log("warp of 0x%08X to (%.2f, %.2f, %.2f) asked", VRFW.ids.unsigned(h), x, y, z)
  end

  -- after the warp: the walker is there, else the map jump to the same map (a black load) puts him there
  local function ov_warp_check(x, z)
    local w = ov.warp
    w.frames = w.frames + 1
    if w.frames < OV.WARP_CHECK_FRAMES then return end
    ov.warp = nil
    local d = math.sqrt((x - w.x) ^ 2 + (z - w.z) ^ 2)
    if d <= OV.WARP_METRES then
      ov_log("warp done: the walker is %.2f m from the point", d)
      return
    end
    ov_log("warp not applied (the walker is %.1f m away): map jump to 0x%08X at the point instead", d, VRFW.ids.unsigned(ov.map_id or 0))
    VRFW.host.command(OV.MAP_JUMP, ov.map_id, w.x, w.y, w.z, math.deg(w.rot), false, true, false, false, false, true)
  end

  -- one walking frame of the overhead view; true while it holds the walker (no talk, no page)
  local function ov_frame(key, x, y, z)
    local pressed = walk.asked == "overhead"
    if not ov.active then
      if ov.warp then ov_warp_check(x, z) end
      if pressed and not ov.warp then ov_open(key, x, y, z) end
      return ov.active
    end
    VRFW.host.command(OV.MENU_HOLD)
    local phase, result, cx, cy, cz, shown, sx, sy, rx, ry = VRFW.host.command(OV.STATE)
    if pressed and (phase == "rising" or phase == "aiming") then
      VRFW.host.command(OV.CLOSE)
      ov_log("closed with its request")
    end
    if shown == true and phase ~= "returning" then ring_draw(sx, sy, rx, ry) else ring_hide() end
    if result == "confirm" then
      ov_warp(cx, cy, cz)
    elseif result == "cancel" then
      ov_log("cancelled: back to the walker")
    end
    if phase == "off" or phase == nil then ov_end() end
    return true
  end


  -- The travel map of a walkable scene (walk_travel_*): the field's own request (walk_travel_requests) opens the
  -- story's map menu over the field (CMND_VRFW_FIELD_MENU_OPEN, the field waits under it as under the story's Select).
  -- The menu is the one of the walker's town (walk_travel_map_menus: a town only the game's twin menu draws), else
  -- walk_travel_menu. True when it was asked.
  local function travel_menu_of(sc, key)
    local map = VRFW.ids.unsigned(tonumber(VRFW.host.command(W.WALK_MAP, key)) or 0)
    for _, m in ipairs(sc.walk_travel_map_menus or {}) do
      if m.map == map then return tonumber(m.menu) or 0 end
    end
    return tonumber(sc.walk_travel_menu_id) or 0
  end
  local function travel_frame(key)
    local sc = walk.sc
    if walk.asked ~= "travel" or type(sc) ~= "table" then return false end
    walk.travel_at = walk.frame
    local menu = travel_menu_of(sc, key)
    if menu == 0 or VRFW.host.menu_command(W.IS_MENU, menu) == true then return true end
    local ok, why = VRFW.host.command(W.MENU_OPEN, menu)
    VRFW.logger.new("menu_scene")(string.format("walking: the travel map 0x%08X %s", VRFW.ids.unsigned(menu),
      ok == true and "asked" or ("not opened: " .. tostring(why))))
    return true
  end

  -- the walk action a field menu request asks for: "overhead", "travel" or nil (the scene does not answer it)
  local function request_action(sc, id)
    if type(sc) ~= "table" then return nil end
    for action, list in pairs({ overhead = sc.walk_overhead_requests, travel = sc.walk_travel_requests }) do
      for _, v in ipairs(list or {}) do
        if v == id then return action end
      end
    end
    return nil
  end

  -- The field menu requests the field mode routed to nothing (the count so far, the last one's id, whether a menu hold
  -- took it): asked once when this HUD starts listening, then kept by their feed's news (no ask per frame).
  local heard = { n = nil, id = 0, held = false, listening = false }
  local function hear_ignored(n, id, held)
    heard.n, heard.id, heard.held = tonumber(n), tonumber(id) or 0, held == true or tonumber(held) == 1
  end
  local function listen_ignored()
    if heard.listening then return end
    heard.listening = true
    hear_ignored(VRFW.host.command(W.IGNORED))
    if not VRFW.menu_event.on(W.IGNORED_FEED, 0, "VRFW.menu_scene.walk.ignored", hear_ignored) then
      VRFW.logger.new("menu_scene")("walking: the field menu requests' news does not reach this HUD: X and Select open nothing")
    end
  end

  -- This frame's field menu request the walk answers (walk.asked): the field mode routed it to nothing. Any other one,
  -- unless a menu hold took it, waits REFUSE_WAIT frames for the refused sound. A walk starts from the count heard.
  local function request_frame()
    walk.asked = nil
    local n, id, held = heard.n, heard.id, heard.held
    if n == nil then return end
    if walk.ignored ~= nil and n ~= walk.ignored then
      id = VRFW.ids.unsigned(id)
      walk.asked = request_action(walk.sc, id)
      if walk.asked then
        VRFW.logger.new("menu_scene")(string.format("walking: the field's own request 0x%08X answered with the %s", id,
          walk.asked == "overhead" and "overhead view" or "travel map"))
      elseif held ~= true then
        walk.refuse_at = walk.refuse_at or (walk.frame + W.REFUSE_WAIT)
        walk.refuse_id = id
      end
    end
    walk.ignored = n
  end

  -- A press the walk answers with nothing gets the retail refused sound: a field menu request the scene does not
  -- answer (request_frame) or the overhead view's request off its maps.
  local function refuse_frame()
    if walk.refuse_at == nil or walk.frame < walk.refuse_at then return end
    walk.refuse_at = nil
    if ov.active or walk.talk or (walk.refused_at and walk.frame - walk.refused_at < W.REFUSE_GAP) then return end
    -- the same press opened the travel map
    if walk.travel_at and walk.frame - walk.travel_at <= W.REFUSE_WAIT + W.TRAVEL_QUIET then return end
    walk.refused_at = walk.frame
    funcLuaCommand(W.PLAY_SE, W.SE_REFUSED)
    VRFW.logger.new("menu_scene")(string.format("walking: a press with nothing to open (field menu 0x%08X): the refused sound",
      VRFW.ids.unsigned(tonumber(walk.refuse_id) or 0)))
    walk.refuse_id = nil
  end

  -- The people of the walk map the walker is on, asked again the scene's walk_npc_reload_frames after he arrived (the
  -- first map, then every door or travel pick).
  local function npc_reload_frame(key)
    local sc = walk.sc
    if type(sc) ~= "table" or (tonumber(sc.spots) or 0) == 0 or (sc.people or "") == "" or sc.people_as == "actors" then return end
    if walk.map_frame == nil or walk.frame % W.MAP_EVERY == 0 then
      local map = VRFW.host.command(W.WALK_MAP, key)
      if map ~= walk.map then walk.map, walk.map_frame = map, walk.frame end
    end
    local age = walk.frame - walk.map_frame
    for _, at in ipairs(type(sc.walk_npc_reload_frames) == "table" and sc.walk_npc_reload_frames or {}) do
      if age == at then
        local ok = VRFW.host.command(W.RELOAD_NPC)
        VRFW.logger.new("menu_scene")(string.format("walking: NPC reload asked %d frame(s) after the arrival on map 0x%08X: %s",
          at, VRFW.ids.unsigned(tonumber(walk.map) or 0), tostring(ok)))
      end
    end
  end

  -- the facing of the walker's last step (degrees, 0 = +z, 90 = +x), kept in a param for the hand-over
  local function track(x, z)
    if walk.x then
      local dx, dz = x - walk.x, z - walk.z
      if dx * dx + dz * dz < W.MOVED * W.MOVED then return end
      local deg = math.deg(math.atan2(dx, dz))
      if not walk.heading or math.abs(deg - walk.heading) >= 1 then
        walk.heading = deg
        VRFW.param.set(W.HEADING, math.floor((deg + 360) % 360 * 10 + 0.5) + 1)
      end
    end
    walk.x, walk.z = x, z
  end

  -- the scene's [[VRFW.Menu.ScenePeopleSource]] row named `source`, or nil
  local function source_row(source)
    for _, src in ipairs(type(walk.sc) == "table" and type(walk.sc.sources) == "table" and walk.sc.sources or {}) do
      if src.name == source then return src end
    end
    return nil
  end

  -- a source's talk function of this VM ([[VRFW.Menu.ScenePeopleSource]] talk), or nil
  local function talk_of(source)
    for _, src in ipairs(type(walk.sc) == "table" and type(walk.sc.sources) == "table" and walk.sc.sources or {}) do
      if src.name == source and type(src.talk) == "string" and src.talk ~= "" then
        local fn = _G
        for part in string.gmatch(src.talk, "[^%.]+") do
          fn = type(fn) == "table" and fn[part] or nil
        end
        return type(fn) == "function" and fn or nil, src.talk
      end
    end
    return nil
  end

  -- Walking up to a source's person: the walker's place is kept first (the talk may start a match, whose way back to
  -- the title walks in here again), then the source's talk runs in a coroutine of this menu's frames.
  local function talk(key, x, y, z, source, id)
    local fn, name = talk_of(source)
    local log = VRFW.logger.new("menu_scene")
    if not fn then
      log(string.format("walking: %s of %s: no talk function %s in this VM", tostring(id), tostring(source), tostring(name)))
      return
    end
    local map = VRFW.host.command(W.WALK_MAP, key)
    local kept = VRFW.menu_scene_place.keep(walk.sc, map, x, y, z, walk.heading)
    log(string.format("walking: talk to %s of %s (%s); the walker's place %s", tostring(id), tostring(source), name,
      kept and string.format("kept: map 0x%08X (%.2f, %.2f, %.2f)", map, x, y, z) or "not kept"))
    walk.talk = coroutine.create(function() fn(id, key) end)
    -- The walker stands still while the talk runs (its windows and list screens take the pad and the keys).
    funcLuaCommand(OV.PLAYER_CTRL, false)
  end

  -- One frame of a running talk: no field menu (Start, Esc) opens over its windows; the walker walks again once it ends.
  local function talk_step()
    VRFW.host.command(OV.MENU_HOLD)
    local ok, err = coroutine.resume(walk.talk)
    if not ok then VRFW.logger.new("menu_scene")("walking: the talk failed: " .. tostring(err)) end
    if not ok or coroutine.status(walk.talk) == "dead" then
      walk.talk = nil
      funcLuaCommand(OV.PLAYER_CTRL, true)
    end
  end

  -- Whether the walker faces the point (px, pz): its direction within the scene's walk_talk_facing_degrees of his last
  -- step's facing (degrees, 0 = +z, 90 = +x; no step yet = any direction).
  local function faces(x, z, px, pz)
    if not walk.heading or not px or not pz then return true end
    local to = math.deg(math.atan2(px - x, pz - z))
    local off = math.abs((to - walk.heading + 540) % 360 - 180)
    return off <= (tonumber(walk.sc.walk_talk_facing_degrees) or 180)
  end

  -- The talk input (pressed this frame, not held from the last one) facing the person kept by the last look around
  -- (a source with talk_on = "talk") runs his source's talk, as a retail NPC talk.
  local function talk_input(key, x, y, z)
    local pressed = funcLuaCommand(W.CHECK_INPUT, W.RPG_CTRL, W.TALK_INPUT) == true
    local edge = pressed and not walk.pressed
    walk.pressed = pressed
    local p = walk.near
    if not edge or not p then return end
    if not faces(x, z, p.x, p.z) then
      VRFW.logger.new("menu_scene")(string.format("walking: the talk input next to %s of %s, not facing him: nothing",
        tostring(p.id), tostring(p.source)))
      return
    end
    walk.near = nil
    talk(key, x, y, z, p.source, p.id)
  end

  -- walking up to a bank person opens his player page (a source's person: its talk); the same person again only after
  -- the walker went away
  local function page(key, x, y, z)
    local sc = walk.sc
    if type(sc) ~= "table" or (tonumber(sc.walk_page_metres) or 0) <= 0 then return end
    local p = walk.page
    if p then
      local rearm = math.max(tonumber(sc.walk_page_rearm_metres) or 0, sc.walk_page_metres)
      if (x - p.x) ^ 2 + (z - p.z) ^ 2 <= rearm * rearm then return end
      walk.page = nil
    end
    if VRFW.host.menu_command(W.IS_MENU, W.PLATE) == true then return end
    local h, _, source, id, px, pz = VRFW.host.command(W.NEAR, key, x, y, z)
    walk.near = nil
    if type(source) == "string" and source ~= "" then
      local src = source_row(source)
      if src and src.talk_on == "talk" then
        -- a retail-like talk: the person is kept and talked to when the walker faces him and presses the talk input
        walk.near = { source = source, id = id, x = tonumber(px), z = tonumber(pz) }
        return
      end
      walk.page = { x = x, z = z }
      talk(key, x, y, z, source, id)
      return
    end
    if type(h) ~= "number" or h == 0 then return end
    -- A scene with walk_player_page = false opens no page for a bank person: opened from the field, the plate draws
    -- only its header (soccer11_04pp_chara_status_info) over the walk and nothing ever closes it.
    if sc.walk_player_page == 0 then return end
    local card = VRFW.host.command(W.STATUS, h, 4)
    if type(card) ~= "number" or card == 0 then return end
    local level = math.max(1, tonumber((VRFW.host.command(W.STATUS, h, 0))) or 1)
    local rarity = tonumber((VRFW.host.command(W.STATUS, h, 12))) or 0
    VRFW.param.set(W.P_PARAM, card)
    VRFW.param.set(W.P_LEVEL, level)
    VRFW.param.set(W.P_RARITY, rarity)
    VRFW.param.set(W.CARD, card)
    VRFW.host.command(W.OPEN_MENU, W.PLATE)
    walk.page = { x = x, z = z }
    VRFW.logger.new("menu_scene")(string.format("walking: player page of 0x%08X (card %.0f, level %d) opened on approach",
      VRFW.ids.unsigned(h), card, level))
  end

  -- The field HUD layers a walkable scene keeps while walking (walk_hud_layers): open, and the day / time badge kept on
  -- the PC's local weekday (Monday..Friday drawn, the weekend without a day) and the game clock's time zone.
  local kept = { on = {}, last = nil }
  local function kept_layer(layer)
    local sc = walk.sc
    if type(sc) ~= "table" or type(sc.walk_hud_layers) ~= "table" then return false end
    for _, l in ipairs(sc.walk_hud_layers) do
      if l == layer then return true end
    end
    return false
  end
  local function badge_refresh()
    local weekday = VRFW.host.command(W.CLOCK)
    local zone = funcLuaCommand(W.TIME_ZONE)
    if type(weekday) ~= "number" or type(zone) ~= "number" then return end
    local seen = string.format("%d/%d", weekday, zone)
    if seen == kept.last then return end
    kept.last = seen
    local workday = weekday < W.WORKDAYS
    VRFW.host.menu_command(W.MESH_VISIBLE, W.BADGE, W.BADGE_DAY_MESH, workday, 0)
    if type(UpdateDayTime) == "function" then
      pcall(UpdateDayTime, workday and weekday or 0, zone)
    end
    VRFW.logger.new("menu_scene")(string.format("walking: the day / time badge: local weekday %d%s, time zone %d",
      weekday, workday and "" or " (weekend: no day drawn)", zone))
  end
  local function kept_frame(walking)
    local sc = walk.sc
    local layers = walking and type(sc) == "table" and type(sc.walk_hud_layers) == "table" and sc.walk_hud_layers or {}
    local want = {}
    for _, l in ipairs(layers) do want[l] = true end
    for l in pairs(kept.on) do
      if not want[l] then
        VRFW.host.menu_command(W.CLOSE_LAYER, l, 0)
        kept.on[l] = nil
      end
    end
    for l in pairs(want) do
      if not kept.on[l] then
        VRFW.host.menu_command(W.OPEN_LAYER, l, 0)
        VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, l, 0, true)
        kept.on[l] = true
        kept.last = nil
      end
    end
    if want[W.BADGE] and walk.frame % W.BADGE_EVERY == 0 then badge_refresh() end
  end

  -- The menu scene's state and key, asked again only after its state feed told a change (VRFW.menu_scene.on_state).
  local scene_state = { state = nil, key = nil, stale = true, listening = false }
  local function current_state()
    if not scene_state.listening then
      scene_state.listening = true
      local news = VRFW.menu_scene ~= nil and VRFW.menu_scene.on_state
      if not (news and news("VRFW.menu_scene.walk.state", function() scene_state.stale = true end)) then
        VRFW.logger.new("menu_scene")("walking: the menu scene's state news does not reach this HUD: its state is read once")
      end
    end
    if scene_state.stale then
      scene_state.stale = false
      scene_state.state, scene_state.key = VRFW.host.command(STATE)
    end
    return scene_state.state, scene_state.key
  end

  -- Each open of this HUD listens again (its subscriptions end with the menu) and asks the state and the count once.
  VRFW.host.wrap("OnInit", function(init_before)
    return function(...)
      scene_state.stale, scene_state.listening, heard.listening = true, false, false
      return init_before(...)
    end
  end, { id = "VRFW.menu_scene.walk.OnInit" })

  VRFW.field_hud.hide_under_menu_scene("rpg_info_window", function()
    listen_ignored()
    local state, key = current_state()
    if state ~= "walking" then
      -- the walk left (Start, a reset): an open overhead view goes back, the walker gets the pad again
      if ov.active then
        VRFW.host.command(OV.CLOSE)
        ov_log("the walk left its state (%s): closed", tostring(state))
        ov_end()
      end
      ov.warp = nil
    end
    if state == "loading" or state == "switching" then
      -- The retail field start fades in independently of the menu; a walkable scene's main menu with
      -- walk_menu_fade_seconds = 0 comes over the live field (no black)
      local sc = walk.sc
      local seamless = state == "switching" and type(sc) == "table" and tonumber(sc.walk_menu_fade_seconds) == 0
      if not seamless then VRFW.host.command(FADE, 1, 0) end
      faded = nil
      kept_frame(false)
    elseif state == "walking" then
      if faded ~= key then
        -- A walkable scene: the field is the scene, its fade-in comes once the map is up.
        faded = key
        local sc = VRFW.host.command(SCENE, key)
        walk.key, walk.sc, walk.x, walk.z, walk.heading, walk.page, walk.talk = key, sc, nil, nil, nil, nil, nil
        walk.ignored, walk.refuse_at, walk.refused_at, walk.travel_at, walk.asked = nil, nil, nil, nil, nil
        walk.map, walk.map_frame, walk.near, walk.pressed = nil, nil, nil, false
        VRFW.host.command(FADE, 0, type(sc) == "table" and tonumber(sc.walk_fade_seconds) or 0.5)
      end
      local x, y, z = funcLuaCommand(W.CTRL_POS)
      if type(x) == "number" and type(z) == "number" then
        walk.frame = walk.frame + 1
        request_frame()
        npc_reload_frame(key)
        if walk.talk then
          talk_step()
        elseif not ov_frame(key, x, y, z) and not travel_frame(key) then
          track(x, z)
          if walk.frame % W.NEAR_EVERY == 0 then page(key, x, y, z) end
          talk_input(key, x, y, z)
        end
        refuse_frame()
      end
      kept_frame(true)
    else
      kept_frame(false)
    end
  end, function(layer)
    return (layer == OV.RING and ov.active) or kept_layer(layer)
  end)
end
