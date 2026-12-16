
local MO = {
  STATE = VRFW.commands.VRFW_MENU_SCENE_STATE,        -- CMND_VRFW_MENU_SCENE_STATE () -> state, key, …
  SCENE = VRFW.commands.VRFW_MENU_SCENE,        -- CMND_VRFW_MENU_SCENE (key) -> table | ""
  SET = VRFW.commands.VRFW_MENU_SCENE_SET,          -- CMND_VRFW_MENU_SCENE_SET (state, arg) -> 1 | 0, state
  PEOPLE = VRFW.commands.VRFW_MENU_SCENE_PEOPLE,
  AVATAR = VRFW.commands.VRFW_MENU_SCENE_AVATAR,
  MOTION_SET = VRFW.commands.VRFW_CHARA_MOTION_SET,
  FIELD_ENTER = VRFW.commands.VRFW_FIELD_ENTER,  -- CMND_VRFW_FIELD_ENTER (key, walker, map) -> ok, code
  FIELD_LEAVE = VRFW.commands.VRFW_FIELD_LEAVE,  -- CMND_VRFW_FIELD_LEAVE ()
  FIELD_STATE = VRFW.commands.VRFW_FIELD_STATE,  -- CMND_VRFW_FIELD_STATE () -> on, key, play mode, walker, map, seq
  MAP_JUMP = VRFW.commands.RESERVE_MAP_JUMP,
  CLOSE = VRFW.commands.CLOSE_MENU_OBJECT,
  FIELD_START = VRFW.commands.SCENE_END_WAIT,   -- (seconds) the field start of the Kizuna dock list
  CURSOR_RPG = VRFW.commands.START_ARRAY_CURSOR_RPG,    -- CMND_START_ARRAY_CURSOR_RPG (on)
  OPTIONS = VRFW.name_ids.vrfw_menu_scene_options,      -- param vrfw_menu_scene_options
  HUD_OFF = VRFW.name_ids.vrfw_menu_scene_hud_off,
  NPCS = VRFW.name_ids.vrfw_menu_scene_npcs,
  FADE = VRFW.commands.FADE,          -- (1 to black | 0 in, seconds)
  FADE_DONE = 2259183189,
  MENU = 1936716961,         -- setting_top_menu
  BG = 1630405233,
  ID = "VRFW.menu_scene",
  -- walkable scenes (docs/framework/menu-scene.md, Walkable scenes)
  GAME_RESET = VRFW.commands.GAME_RESET,               -- CMND_GAME_RESET: the fail-safe, the game's title
  ARRIVE = VRFW.commands.VRFW_MENU_SCENE_ARRIVE,       -- CMND_VRFW_MENU_SCENE_ARRIVE (key, map) -> 1 | 0, why
}

local scene = { ours = false, co = nil, bg_ready = false, bg_idx = 0, open_end = nil, entered = false, hub = false }

local MO_Log = VRFW.logger.new("menu_scene, setting_top_menu")

-- a param cleared only when it is set (the retail way)
local function MO_Clear(k)
  if VRFW.param.has(k) then
    VRFW.param.clear(k)
  end
end

local function MO_Ask(cmd, ...)
  for _ = 1, 30 do
    local r = table.pack(VRFW.host.command(cmd, ...))
    if r.n > 0 and r[1] ~= nil then
      return table.unpack(r, 1, r.n)
    end
    coroutine.yield()
  end
  return nil
end

local function MO_Fail(why)
  MO_Log("FAILED:", why, "-> Options is shown (retail)")
  if scene.entered then
    VRFW.host.command(MO.FIELD_LEAVE)
    scene.entered = false
  end
  VRFW.host.command(MO.SET, "failed", "setting_top_menu: " .. tostring(why))
  if VRFW.param.has(MO.HUD_OFF) then
    MO_Clear(MO.HUD_OFF)
    VRFW.menu_event.emit("VRFW.menu_scene.hud")   -- the field HUD menus ask the hide param again (087_field_hud.lua)
  end
  scene.ours = false
  if scene.open_end ~= nil then
    pcall(scene.open_end, MO.BG, scene.bg_idx)
  else
    VRFW.host.command(MO.FADE, 0, 0.3)
  end
end

local function MO_Team()
  if type(VRFW.menu_scene_team) ~= "function" then return "", 0, "no team reader" end
  return VRFW.menu_scene_team()
end

local function MO_Jump(sc)
  local ok, r
  if type(sc.entry_point) == "number" and sc.entry_point ~= 0 then
    ok, r = pcall(funcLuaCommand, MO.MAP_JUMP, sc.map_id, sc.entry_point, false, true)
  else
    ok, r = pcall(funcLuaCommand, MO.MAP_JUMP, sc.map_id, sc.x, sc.y, sc.z, sc.rot, false, true, false, false, false, true)
  end
  return ok and r ~= false
end

-- a walkable scene's kept place (VRFW save, this slot): map id, x, y, z, facing (degrees) or nil
local function MO_Place(sc)
  return VRFW.menu_scene_place.read(sc)
end

-- The people of the scene's sources ([[VRFW.Menu.ScenePeopleSource]]): each one's game Lua function of this VM,
-- answered as "<source>=<items>|…" for CMND_VRFW_MENU_SCENE_PEOPLE. A function missing or failing gives nobody.
local function MO_Sources(sc)
  local parts = {}
  for _, src in ipairs(type(sc.sources) == "table" and sc.sources or {}) do
    local fn = _G
    for part in string.gmatch(tostring(src.people), "[^%.]+") do
      fn = type(fn) == "table" and fn[part] or nil
    end
    local ok, text = false, "not a function of this VM"
    if type(fn) == "function" then ok, text = pcall(fn, sc.key) end
    if ok and type(text) == "string" then
      parts[#parts + 1] = src.name .. "=" .. text
    else
      MO_Log("people source", src.name, "(", tostring(src.people), "): nobody:", tostring(text))
    end
  end
  return table.concat(parts, "|")
end


-- Start on a walkable scene's field: keep the walker's place, fade out, ask for the hand-over and close (the field's
-- next frame goes on to the title over the map). Any failure: the game's title (it reads the save).
local function MO_HubLeave()
  local sc = VRFW.menu_scene_hand_over(MO_Log)
  if sc == nil then return end
  scene.ours = false
  VRFW.host.command(MO.CLOSE, MO.MENU, true)
  MO_Log("Start on the walkable scene", sc.key, ": hand-over asked, Options closed (never shown)")
end

local function MO_Enter()
  local k = 0
  while not scene.bg_ready and k < 180 do
    k = k + 1
    coroutine.yield()
  end
  local state, key = MO_Ask(MO.STATE)
  if state ~= "options" and state ~= "entering" then
    MO_Fail("the scene is at " .. tostring(state) .. ", not at options")
    return
  end
  if MO_Ask(MO.SET, "entering", "setting_top_menu opened for the scene (black, never shown)") ~= 1 then
    MO_Fail("the framework refused the step entering")
    return
  end
  local sc = MO_Ask(MO.SCENE, key)
  if type(sc) ~= "table" or type(sc.map_id) ~= "number" or type(sc.field_mode) ~= "string" then
    MO_Fail("no scene data for " .. tostring(key))
    return
  end
  local members, uniform, why = "", 0, "people none"
  if sc.people == "active_team" or sc.people == "bank" then
    members, uniform, why = MO_Team()   -- bank: only the team's kit is used (the framework picks the bank's people)
  elseif sc.people == "provided" then
    members, uniform, why = sc.provided_members or "", sc.provided_uniform or 0, "scene-provided people"
  end
  local avatar = ""
  -- active_team: the avatar on its spot; bank: the avatar is never one of the people (he is the walker)
  if sc.people == "active_team" or sc.people == "bank" then
    local base = MO_Ask(MO.AVATAR)
    local mset = type(base) == "number" and base ~= 0 and VRFW.host.command(MO.MOTION_SET, base) or nil
    if type(mset) == "string" then
      avatar = string.format("%.0f:%s", VRFW.ids.unsigned(base), mset)
    end
  end
  local pmap, px, py, pz, prot = MO_Place(sc)
  if pmap and (pmap == sc.map_id or MO_Ask(MO.ARRIVE, key, pmap) == 1) then
    sc.map_id, sc.entry_point, sc.x, sc.y, sc.z, sc.rot = pmap, 0, px, py, pz, prot
    MO_Log(string.format("walkable scene: the walker arrives at the kept place: map 0x%08X (%.2f, %.2f, %.2f) facing %.1f",
      pmap, px, py, pz, prot))
  elseif pmap then
    MO_Log(string.format("walkable scene: the kept map 0x%08X is not a walk map: the scene's entry", pmap))
  end
  local sources = sc.people == "bank" and MO_Sources(sc) or ""
  local placed, text = MO_Ask(MO.PEOPLE, key, members, string.format("%.0f", uniform), avatar, sources)
  MO_Log("people:", why, "avatar", avatar ~= "" and avatar or "none", "->", tostring(placed), tostring(text))
  -- A walkable scene's main menu (Start) can start another walkable scene: the field mode of the walk that menu came
  -- from is still on (it ends at the game reset), so it is left first; else the new mode is refused as busy (code -3).
  local field_on, field_key = VRFW.host.command(MO.FIELD_STATE)
  if field_on == true and field_key ~= sc.field_mode then
    MO_Log("field mode", tostring(field_key), "of the last walk is still on: left before", sc.field_mode)
    VRFW.host.command(MO.FIELD_LEAVE)
  end
  local ok, code = VRFW.host.command(MO.FIELD_ENTER, sc.field_mode, 0, sc.map_id)
  if ok ~= true then
    MO_Fail("field mode " .. sc.field_mode .. " not entered (code " .. tostring(code) .. ")")
    return
  end
  scene.entered = true
  MO_Log("field mode", sc.field_mode, "on; map", sc.map, string.format("0x%08X", sc.map_id), "entry",
    (type(sc.entry_point) == "number" and sc.entry_point ~= 0) and string.format("layout point 0x%08X", sc.entry_point) or
    string.format("(%s, %s, %s) rot %s", tostring(sc.x), tostring(sc.y), tostring(sc.z), tostring(sc.rot)))
  VRFW.host.command(MO.FADE, 1, 0)                 -- already black (the title's fade): no wait
  VRFW.param.set(MO.HUD_OFF, 1)
  VRFW.menu_event.emit("VRFW.menu_scene.hud")   -- the field HUD menus ask the hide param again (087_field_hud.lua)
  if tonumber(placed) and tonumber(placed) > 0 then
    VRFW.param.set(MO.NPCS, 1)
    -- a field window already up hears it now (rpg_info_window/151_menu_scene_npcs.lua); a later one reads the param
    VRFW.menu_event.emit("VRFW.menu_scene.npcs")
  else
    MO_Clear(MO.NPCS)
  end
  if MO_Ask(MO.SET, "loading", "map " .. tostring(sc.map) .. " jump reserved") ~= 1 then
    MO_Fail("the framework refused the step loading")
    return
  end
  local r1 = MO_Jump(sc)
  if not r1 then
    MO_Fail("the map jump to " .. tostring(sc.map) .. " was refused")
    return
  end
  scene.ours = false
  VRFW.host.command(MO.CLOSE, MO.MENU, true)
  VRFW.host.command(MO.FIELD_START, 0)
  VRFW.host.command(MO.CURSOR_RPG, true)
  local r2 = MO_Jump(sc)
  MO_Log("map jump reserved (", tostring(r1), tostring(r2), "), Options closed, field started: the map", sc.map, "loads")
end

if VRFW.host ~= nil then
  VRFW.host.on("setting_top_menu", "OnInit", {
    id = MO.ID .. ".init",
    phase = "after",
    fn = function()
      scene.ours, scene.co, scene.bg_ready, scene.bg_idx, scene.open_end, scene.entered, scene.hub = false, nil, false, 0, nil, false, false
      local marked = VRFW.param.has(MO.OPTIONS)
      local status = VRFW.host.command(MO.STATE)
      if status == "walking" and not marked then
        -- Start on a walkable scene's field (its field mode routes Start here): kept black, never shown
        scene.ours = true
        scene.hub = true
        scene.co = coroutine.create(MO_HubLeave)
        MO_Log("opened by Start on a walkable scene: never shown, the hand-over follows")
      elseif marked or status == "options" or status == nil then
        MO_Clear(MO.OPTIONS)
        scene.ours = true
        scene.co = coroutine.create(function()
          if not marked and status == nil then
            status = MO_Ask(MO.STATE)
            if status ~= "options" then
              scene.ours = false
              if scene.open_end ~= nil then pcall(scene.open_end, MO.BG, scene.bg_idx) end
              return
            end
          end
          MO_Enter()
        end)
        MO_Log("opened for a menu scene: kept black, the field mode and the map follow")
      end
    end,
  })
  VRFW.host.on("setting_top_menu", "OnOpenEndLayer", {
    id = MO.ID .. ".no_fade_in",
    phase = "around",
    fn = function(nxt, a1, a2, ...)
      if scene.ours and a1 == MO.BG then
        scene.bg_ready, scene.bg_idx, scene.open_end = true, a2 or 0, nxt
        return
      end
      return nxt(a1, a2, ...)
    end,
  })
  -- frame-calls: steps the scene entry coroutine only while one runs (scene.co, made at OnInit for a menu scene); idle
  -- frames call nothing
  VRFW.host.on("setting_top_menu", "Step", {
    id = MO.ID .. ".step",
    phase = "after",
    fn = function()
      if scene.co == nil then
        return
      end
      local ok, err = coroutine.resume(scene.co)
      if not ok then
        scene.co = nil
        if scene.hub then
          MO_Log("FAILED: error " .. tostring(err) .. " while leaving a walkable scene -> the game's title")
          VRFW.host.command(MO.GAME_RESET)
        else
          MO_Fail("error " .. tostring(err))
        end
      elseif coroutine.status(scene.co) == "dead" then
        scene.co = nil
      end
    end,
  })
end
