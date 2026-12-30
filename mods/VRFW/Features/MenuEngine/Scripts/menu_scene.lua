-- vrfw: order = 560

MenuScene = MenuScene or {}

local D = VRFW.declarations
-- the script's fixed values in one table (the chunk's main function stays under Lua's 200-local limit)
local K = {
  STADIUM_TYPE = "VRFW.Stadium",  -- the stadium picker rows ([[add]] map), read by their type: a scene may travel to their maps
  SUPPORTED_MENUS = { title_menu_2 = true },
  ARMED_KEY = "VRFW.menu_scene.armed",
  RPG_STATE_TITLE = 0x19,  -- rpg state 25: TitleMenuState (state factory 0x142DA20)
  RPG_STATE_FIELD = 0x03,  -- rpg state 3: MoveMainState, the field (the same factory)
  RESUME_KEY = "VRFW.menu_scene.resume",
  TITLE_STEP_WAIT_SCENE = 3,  -- TitleMenuState's step that waits for its title scene to end
  NO_SCENE_SLOT = 0xFF,  -- TitleMenuState's scene slot when it has none (-1)
  MAP_JUMP_PENDING = 1,  -- map jump reservation status: 0 idle, 1 pending, 3 done
  DOOR_PEOPLE_PROBE_MS = 3000,  -- a door's map is counted this long after the door (its load and NPC update done)
  NO_PRESS_START_FIELD = "Route.RpgNoPressStart",
  CAPTAIN_MARK = "captain",  -- the last field of the team captain's member item (072_menu_scene_team.lua writes it)
  MODEL_FILES = { ".g4pkm", ".g4mg" },  -- a map model's two files: the package (its meshes' records) and its vertex / index buffers
  TEAM_PAINT_FOLDER = "team_paint",  -- a team-painted atlas is served in this folder, beside the map atlas
  POSE_CHANGED_METRES = 0.001,
  POSE_HELD_METRES = 0.0001,  -- a camera field this close to the shot's pose holds it (float32 storage of the pose)
  SHOT_POSE_SECONDS = 0.35,
  PENDING_MS = 30000,  -- a pending action older than this is dropped
  RESET_COVER_MS = 15000,  -- the longest a straight reset's black cover waits for the menu it opens
  -- the native table the menu redirect's root side reads (menu_redirects.lua): the crc32 of every declared scene root
  -- menu while the scenes are on and idle, so a root reservation of one loads its scene first; empty otherwise
  ROOT_LOAD_TABLE = "VRFW.MenuScene.RootLoad",
}
-- the script's vector and blend helpers in one table, as its fixed values in K (the same 200-local limit)
local Maths = {}
local Memory = VRFW.memory
local Id = VRFW.ids

local function info(...) VRFW.log("menu_scene:", ...) end
local function warn(...) VRFW.warn("menu_scene:", ...) end

K.HOOK = "MenuScene.MoveMainUpdate"
K.TITLE_HOOK = "MenuScene.TitleStateUpdate"   -- TitleMenuState::Update: Back walks on without the reset
K.SCENE_SLOTS_AT, K.SCENE_SLOT_SIZE = 0x10, 8   -- the scene manager's running scenes: a pointer per slot, 0 = ended
-- The walk map's people checked against the engine's parse: the first map load after the game starts parses no
-- people (docs/framework/menu-scene.md), so a walk map up with 0 config rows reads its served people again.
local WALK_PEOPLE = {
  CHECK_MS = 500,         -- a walk map's parse is checked this long after it is up (its load done)
  RETRY_MS = 250,         -- a busy NPC system is asked again after this long
  GIVE_UP_MS = 5000,      -- the check stops this long after the map is up (logged as not read)
  SPOT_METRES = 1.0,      -- an engine NPC entry this close to a person's spot is that person
  SPAWN_METRES = 65,      -- the engine makes a map's NPCs within this distance of the walker (retail)
}
-- The field HUD while walking: the walk's own HUD step (talks, the overhead view, the travel map, the kept layers) runs
-- in rpg_info_window. Retail closes it under a caption (caption_menu) and opens it again when the caption ends; a
-- caption left open after a door (owner's test of 2026-11-20) left the walk without its HUD for the rest of the run.
local FIELD_HUD, CAPTION = "rpg_info_window", "caption_menu"
local FIELD_HUD_ID, CAPTION_ID = VRFW.crc32(FIELD_HUD), VRFW.crc32(CAPTION)

-- the step each reported state must follow
local PREVIOUS = { requested = "idle", options = "requested", entering = "options", loading = "entering", up = "switching", leaving = "up" }
-- (resuming follows up and walking follows resuming: set by the framework itself, never reported by the game's Lua)

local scenes, by_key, by_menu = {}, {}, {}
-- the root menu a scene is loading for (MenuScene.RootEnter): { key, rm }; the title that opens over the loaded map opens
-- that root menu as its top menu (MenuScene.RootPending)
local root_entry = nil
-- the ways MenuScene.RootEnter opens the scene loader without the title (its `way` argument, the commands' words)
local ROOT_WAY = { hand_over = "hand_over", reset = "reset" }
local selected, travel_target = {}, nil -- applied only after the previous RPG scene has ended
local people_served = 0                    -- serves this session (a fresh key each time)
local redirected = {}                      -- filter -> true while the map's npc_setting is redirected
local live = false                  -- the detour is installed
-- The team photo (docs/framework/menu-scene.md «The team photo»): the [[VRFW.Menu.ScenePhotoBank]] rows (skeleton ->
-- the motion set whose packs it plays), the clips each motion pack was found to hold (path -> { [name] = true } |
-- false), the characters already logged without the photo bank, and its functions (defined below).
local Photo = { banks = {}, packs = {}, logged = {} }
local run = {
  state = "idle", key = nil, since = 0, requested = 0,
  failed = nil,                     -- why the scene failed this session (nil = not failed)
  settle = 0, last = nil, calls = 0, switches = 0,
  field_at = nil,                   -- when the field state ran its first frame of this load (nil = not yet)
  placed = 0,                       -- people served for this run
  covered = nil,                    -- the bright-fade object held black while the field settles
  entry_cover = nil,                -- { key, at }: the cover a main menu entry holds through its reset, until requested
  up_at = 0,
  root_load = nil,                  -- K.ROOT_LOAD_TABLE is filled (publish_root_load)
}

local function now() return VRFW.now_ms() end

-- Ends a named step of the running command: its slow line (from 16 ms) lists the steps' times.
local mark_step = VRFW.time.mark_step

local function scene() return run.key and by_key[run.key] or nil end

local function arm(on)
  pcall(VRFW.state.set, K.ARMED_KEY, on and 1 or 0)
end

-- The menu feed the menus hear a change of CMND_VRFW_MENU_SCENE_STATE's answer by (VRFW.menu_scene.on_state,
-- 072_menu_scene_root_menu.lua): its one number counts the changes, so every change is news: the state (the key
-- changes only together with it) and the loading scene's map coming up (the answer's 6th value).
run.state_feed, run.state_changes = "VRFW.menu_scene.state", 0

local function state_news()
  run.state_changes = run.state_changes + 1
  local ok, err = pcall(VRFW.menu_feed.set, run.state_feed, { run.state_changes })
  if not ok then warn("the state feed failed: " .. tostring(err)) end
end

-- The menu feed the title hears a served people block waiting to be read again by (CMND_VRFW_MENU_SCENE_NPC_READ,
-- title_menu_2/151_menu_scene_npc_reload.lua): its one number counts the blocks, so the title asks only after news.
run.people_feed, run.people_changes = "VRFW.menu_scene.people_read", 0

local function people_news()
  run.people_changes = run.people_changes + 1
  local ok, err = pcall(VRFW.menu_feed.set, run.people_feed, { run.people_changes })
  if not ok then warn("the people feed failed: " .. tostring(err)) end
end

-- The menu feed the scene's actor service hears a change of CMND_VRFW_MENU_SCENE_ACTORS's answer by
-- (VRFW.menu_scene.on_actors, 072_menu_scene_actors.lua): its one number counts the changes of what the answer is made
-- of besides the state (a scene's people list, its guests, the root menu's team photo), so the menu asks for the list
-- only after news, never every frame.
run.actors_feed, run.actors_changes = "VRFW.menu_scene.actors", 0

local function actors_news()
  run.actors_changes = run.actors_changes + 1
  local ok, err = pcall(VRFW.menu_feed.set, run.actors_feed, { run.actors_changes })
  if not ok then warn("the actors feed failed: " .. tostring(err)) end
end

-- K.ROOT_LOAD_TABLE filled while the scenes are on and idle (the same test as MenuScene.RootEnter's), emptied as soon
-- as they are not: written only when that changes.
local function publish_root_load()
  local on = live and not run.failed and run.state == "idle"
  if on == run.root_load then return end
  run.root_load = on
  pcall(VRFW.native.table_clear, K.ROOT_LOAD_TABLE)
  if not on then return end
  for _, s in ipairs(scenes) do
    for name, rm in pairs(s.root_menus) do
      if not rm.on_request then pcall(VRFW.native.table_set, K.ROOT_LOAD_TABLE, Id.unsigned(D.id_of(name) or 0), 1) end
    end
  end
end

local function set_state(s, why)
  local was, t = run.state, now()
  info(string.format("%s -> %s%s (%d ms in %s, %d ms since the request)", was, s, why and (": " .. why) or "",
    math.floor(t - run.since), was, run.requested > 0 and math.floor(t - run.requested) or 0))
  run.state, run.since = s, t
  publish_root_load()
  state_news()
end

-- A redirect of scene `s`'s files. A selectable scene's (loaded only on request) holds for this session only: kept for
-- the next start, a game closed while the scene ran started with the scene's files in place everywhere (the «Game
-- modes» stadium's pitch-only meshes and black light in every match there, 2026-11-26). The main menu's own scenes
-- keep theirs for the next start's early phase, before the title loads their map.
local function scene_redirect(s, filter, key)
  return VRFW.files.redirect(filter, key, s.selectable and "session" or nil)
end

local cover_release_early      -- (defined with the cover)
local spawn_radius_early       -- (defined with the people)

local function fail(why)
  arm(false)
  if MenuScene.CameraStop then MenuScene.CameraStop("failed") end
  run.entry_cover = nil
  if cover_release_early then cover_release_early("failed") end
  for f in pairs(redirected) do pcall(VRFW.files.redirect, f, nil) end
  redirected = {}
  for _, s in ipairs(scenes) do MenuScene.FilesOff(s, "failed") end
  run.failed = string.format("%s at %s", tostring(why), run.state)
  warn(string.format("FAILED at %s: %s -> the retail main menu for the rest of the session", run.state, tostring(why)))
  set_state("idle", "failed")
  run.key = nil
end

local HOTSPOT_ACTIONS = { story_continue = true, story_new_game = true, story_plus = true, story_extended = true,
  chronicle_map = true, menu_pick = true, open_group = true, call = true, tile = true }
-- the actions a tile may run ([[VRFW.MenuSceneAction]])
local TILE_ACTIONS = { continue_story = true, chronicle_map = true }

-- every model the patterns of a [[VRFW.MenuSceneMapMeshes]] row name, from the game's file list: { base, filter, key }
-- (base: its game path without the extension; filter: <folder>/<name>; key: the folder + the scene's own folder)
local function scene_models(scene_key, patterns)
  local out = {}
  for _, pattern in ipairs(patterns) do
    local ok, keys = pcall(VRFW.files.game_keys, pattern .. K.MODEL_FILES[1])
    for _, k in ipairs(ok and type(keys) == "table" and keys or {}) do
      local base = string.sub(k, 1, #k - #K.MODEL_FILES[1])
      local dir, name = string.match(base, "^(.*)/([^/]+)$")
      local folder = dir and string.match(dir, "([^/]+)$")
      if folder then
        out[#out + 1] = { base = base, filter = folder .. "/" .. name, key = dir .. "/" .. scene_key .. "/" .. name }
      end
    end
  end
  return out
end

-- the rules of a [[VRFW.Menu.ScenePaint]] row
local PAINT_RULES = { recolour = true, erase = true, shirt = true, crest = true, logo = true }

-- a scene declaration's team paint: its atlas, the open filter redirected, the key the painted copy is served under
local function team_paint_of(v)
  local atlas = v.paint_atlas or ""
  if atlas == "" then return nil end
  local dir, file = atlas:match("^(.*)/([^/]+)$")
  local folder = dir and dir:match("([^/]+)$")
  local reference = (v.paint_reference_kit or "") ~= "" and D.id_of(v.paint_reference_kit) or nil
  if not folder or not reference then
    warn(string.format("scene %s: paint_atlas %q needs a game key with a folder and a paint_reference_kit: no team paint", tostring(v.id), atlas))
    return nil
  end
  return { atlas = atlas, filter = folder .. "/" .. file, key = dir .. "/" .. K.TEAM_PAINT_FOLDER .. "/" .. file, reference = reference,
    tolerance = { hue = v.paint_hue_tolerance, min_saturation = v.paint_min_saturation, min_value = v.paint_min_value },
    rows = {}, logo_rows = {}, kit = nil, emblem = nil, logos = nil, dress = nil, on = false }
end

-- A retail NPC block as a declaration writes it, "[<map>:]<name>" -> { map, name }; nil when empty. Its id is read from
-- the game with the spots' (read_npc_blocks).
local function npc_ref(text, map)
  if type(text) ~= "string" or text == "" then return nil end
  local m, name = text:match("^(%w+):(.+)$")
  return { map = m or map, name = name or text }
end

-- The game file key of a map's npc_setting (the version the game reads), nil when the map has none.
local function npc_setting_file(m)
  return VRFW.files.game_file(VRFW.table_files.key(string.format("data/common/gamedata/map/%s/%s_npc_setting", m, m)))
end

-- The retail NPC blocks `refs` (npc_ref) name, read from their maps' people files (VRFW.files.npc_blocks) and kept
-- between starts: each ref gets `id`, `place` and `motions`; one the game does not have is a warning and gets none.
local function read_npc_blocks(s, refs)
  local of_map, wanted = {}, {}
  for _, r in ipairs(refs) do
    local w = of_map[r.map]
    if not w then
      w = { map = r.map, names = {}, seen = {} }
      of_map[r.map] = w
      wanted[#wanted + 1] = w
    end
    if not w.seen[r.name] then
      w.seen[r.name] = true
      w.names[#w.names + 1] = r.name
    end
  end
  if #wanted == 0 then return end
  local parts = {}
  for i, w in ipairs(wanted) do parts[i] = { w.map, w.names } end
  local found = VRFW.derived("menu_scene.npc_blocks." .. s.key, parts, function()
    local out = {}
    for _, w in ipairs(wanted) do
      local file = npc_setting_file(w.map)
      local blocks, why
      if file then blocks, why = VRFW.files.npc_blocks(file, w.names) end
      if not blocks then warn(string.format("scene %s: the people of map %s not read: %s", s.key, w.map, tostring(why or "it has no npc_setting"))) end
      out[w.map] = blocks or {}
    end
    return out
  end)
  for _, r in ipairs(refs) do
    local b = (found[r.map] or {})[r.name]
    if b then
      r.id, r.place, r.motions = b.id, b.place, b.motions
    else
      warn(string.format("scene %s: map %s has no NPC %q", s.key, r.map, r.name))
    end
  end
end

-- the story sequence (<mod>.<id>) a walkable scene's main menu entry plays before the walk, "" when none
local function entry_story_of(v, mod)
  local key = v.entry_story or ""
  if v.walk ~= true or v.selectable ~= true or key == "" or key:find(".", 1, true) then return key end
  return mod .. "." .. key
end

-- A scene's walk_menu_tabs, checked: each item a retail tab of the story's Start menu (`tab`) or a scene tab
-- (`opens` with its icon and title); a bad item is left out with a warning. Answers the tabs in order.
local function walk_tabs_of(list, where)
  local needs = { menu = "menu", travel = false, rows = "rows", notice = "notice" }
  local tabs, retail_seen, focus_seen = {}, {}, false
  for i, t in ipairs(list or {}) do
    local tab, why = { tab = math.floor(tonumber(t.tab) or 0), key = tostring(t.key or ""), focus = false, rows = {} }, nil
    if tab.tab > 0 then
      if t.opens ~= nil then why = "a retail tab (tab) opens what the game opens, not opens"
      elseif retail_seen[tab.tab] then why = "retail tab " .. tab.tab .. " is listed twice" end
      retail_seen[tab.tab] = true
    elseif needs[t.opens] == nil then
      why = "neither a retail tab (tab) nor opens = menu, travel, rows or notice"
    elseif (t.icon or "") == "" or (t.title or "") == "" then
      why = "a scene tab needs its icon and title"
    elseif needs[t.opens] and t[needs[t.opens]] == nil then
      why = "opens = " .. t.opens .. " needs " .. needs[t.opens]
    else
      tab.opens, tab.icon, tab.title, tab.notice = t.opens, t.icon, t.title, t.notice or ""
      if t.opens == "menu" then
        tab.menu, tab.menu_id = t.menu, Id.unsigned(D.id_of(t.menu) or 0)
        if tab.menu_id == 0 then why = "menu " .. tostring(t.menu) .. " is not a menu name or id" end
      end
      for r, row in ipairs(t.rows or {}) do
        local menu_id = row.action == "menu" and Id.unsigned(D.id_of(row.menu or "") or 0) or 0
        if (row.label or "") == "" or (row.action ~= "leave" and row.action ~= "menu") or (row.action == "menu" and menu_id == 0) then
          why = string.format("rows item %d needs a label and action = leave, or action = menu with a menu", r)
          break
        end
        tab.rows[#tab.rows + 1] = { label = row.label, action = row.action, menu = row.menu or "", menu_id = menu_id }
      end
      if t.opens == "rows" and why == nil and #tab.rows == 0 then why = "opens = rows needs at least one row" end
    end
    if why then
      warn(string.format("%s: walk_menu_tabs item %d (%s): %s: left out", where, i, tab.key ~= "" and tab.key or tostring(tab.tab), why))
    else
      if t.focus == true then
        if focus_seen then warn(string.format("%s: walk_menu_tabs item %d: a second focus, the first one stays", where, i)) end
        tab.focus, focus_seen = not focus_seen, true
      end
      tabs[#tabs + 1] = tab
    end
  end
  return tabs
end

-- the ids of a list of clip names
local function clip_ids(list)
  local out = {}
  for i, c in ipairs(list or {}) do out[i] = D.id_of(c) end
  return out
end

-- The spots of a scene from its [[VRFW.Menu.SceneSpots]] lists, numbered in the order of the scene's maps (its own, then
-- its walk maps as declared) and of the lines. A spot that copies a retail NPC (npc) stands where he does, faces where he
-- does and has his motion rows; a spot without clips has its pose's (its [[VRFW.Menu.ScenePeopleKind]]).
local function read_spots(s)
  local at = {}
  for i, m in ipairs(s.map_order) do at[m] = at[m] or i end
  local rows, refs = s.spot_rows, {}
  for i, row in ipairs(rows) do
    row.index, row.at = i, at[row.map] or #s.map_order + 1
    for _, v in ipairs(row.spots) do
      for _, key in ipairs({ "npc", "effects" }) do
        local ref = npc_ref(v[key], row.map)
        row[key] = row[key] or {}
        row[key][v] = ref
        refs[#refs + 1] = ref
      end
    end
  end
  table.sort(rows, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.index < b.index end)
  refs[#refs + 1] = s.people_block
  read_npc_blocks(s, refs)
  for _, row in ipairs(rows) do
    for i, v in ipairs(row.spots) do
      local npc, effects = (row.npc or {})[v], (row.effects or {})[v]
      local place, kind = v.at or (npc and npc.place), s.kinds[v.pose or "stand"] or {}
      local names = v.clips or kind.names
      if not place or #place < 3 then
        warn(string.format("%s: spot %d: no place (at = [x, y, z], or npc = a retail NPC of %s): left out", row.where, i, row.map))
      elseif not names then
        warn(string.format("%s: spot %d: no clips, and the scene has no kind %q to take them from: left out", row.where, i, tostring(v.pose or "stand")))
      else
        local slot = #s.spots + 1
        s.spots[slot] = { slot = slot, pose = v.pose or "stand", who = v.who or "team", clips = v.clips and clip_ids(names) or kind.stand,
          names = names, position = { place[1], place[2], place[3] }, rot = v.rot or (npc and npc.place and npc.place[4]) or 0,
          group = v.group or "", map = row.map, map_id = D.id_of(row.map), role = v.role or "",
          block = npc and npc.id and npc or nil, motions = npc and npc.motions or {}, marker = effects and effects.id and effects or nil }
      end
    end
  end
end

-- the maps whose npc_setting the scene's people are served on: its own, and the maps of its spots
local function people_maps(s)
  local maps, seen = { s.map }, { [s.map] = true }
  for _, sp in pairs(s.spots) do
    if sp.map and not seen[sp.map] then
      seen[sp.map] = true
      maps[#maps + 1] = sp.map
    end
  end
  return maps
end

-- One [[VRFW.Menu.SceneWalkMap]] row joins its map to a walkable scene: the map is walked, the row names the maps one
-- door away (doors), and it may make the map a place of the travel map (place), name the town the travel map's town
-- change shows with it (town) and list the warp spots on it the travel map may pick (warps).
local function add_walk_map(s, v, where)
  local id = D.id_of(v.map)
  if not id then
    warn(string.format("%s: walk map %q is not a map name: left out", where, tostring(v.map)))
    return
  end
  s.walk_maps[v.map] = id
  s.map_order[#s.map_order + 1] = v.map
  -- the area it belongs to (its own name for a town area, the area map for a room): a people source's area_share
  s.walk_areas = s.walk_areas or {}
  s.walk_areas[v.map] = (v.area or "") ~= "" and v.area or v.map
  -- the maps its retail doors lead to: the people of a map and of its neighbours are built when the walker heads there
  if #(v.doors or {}) > 0 then
    s.walk_doors = s.walk_doors or {}
    s.walk_doors[v.map] = v.doors
  end
  if v.place == true then s.walk_travel_places[#s.walk_travel_places + 1] = Id.unsigned(id) end
  if (v.town or "") ~= "" then
    local town = D.id_of(v.town)
    if town then
      s.walk_travel_towns[#s.walk_travel_towns + 1] = { town = Id.unsigned(town), map = v.map, map_id = Id.unsigned(id) }
    else
      warn(string.format("%s: walk map %s: town %q is not an id: no town change to it", where, v.map, v.town))
    end
  end
  for i, n in ipairs(v.warps or {}) do
    local warp = D.id_of(n)
    if warp then
      s.walk_travel_warps[#s.walk_travel_warps + 1] = Id.unsigned(warp)
    else
      warn(string.format("%s: walk map %s: warps item %d: not an id", where, v.map, i))
    end
  end
end

-- Once every walk map of a scene is known (its own walk_maps and its [[VRFW.Menu.SceneWalkMap]] rows): the overhead
-- view's maps are checked against them, and the overhead view and the travel map are logged.
K.MAP_NAME_COL, K.MAP_TYPE_COL = 2, 5   -- map_data m_MapInfoList: map_name, mapType (schemas/map/map.toml, 1-based)

-- The game's maps whose map_data mapType is one of `kinds` (map_type keys of schemas/enums.toml, e.g. "field"):
-- map name -> true. `where` names the declaration in the warnings.
local function maps_of_kinds(kinds, where)
  local want, out = {}, {}
  for i, k in ipairs(kinds) do
    local v = VRFW.enum_value("map_type", tostring(k))
    if v then want[v] = true else warn(string.format("%s: walk_overhead_kinds item %d (%s): not a map_type key", where, i, tostring(k))) end
  end
  if next(want) == nil then return out end
  local key = VRFW.table_files.file_name(VRFW.table_files.MAP_DATA)
  local ok, rows = pcall(VRFW.table.raw, key, "m_MapInfoList", { K.MAP_NAME_COL, K.MAP_TYPE_COL })
  if not ok or type(rows) ~= "table" then
    warn(string.format("%s: walk_overhead_kinds: the game's map table %s not read (%s): no map of those kinds", where, key, tostring(rows)))
    return out
  end
  for _, r in ipairs(rows) do
    local name, kind = r[K.MAP_NAME_COL], r[K.MAP_TYPE_COL]
    if type(name) == "table" then name = name[1] end
    if type(kind) == "table" then kind = kind[1] end
    if type(name) == "string" and want[tonumber(kind)] then out[name] = true end
  end
  return out
end

-- The field menu of each town of the travel map (walk_travel_town_menus, else walk_travel_menu: the game's twin of a
-- town that only it draws, e.g. map_menu_raimon) and the one the travel map opens on each walk map: the menu of the
-- town whose map is the walk map's area (a room: its grounds). Logged when a town has a menu of its own.
local function travel_menus(s, where)
  local of_area = {}
  for _, t in ipairs(s.walk_travel_towns) do
    t.menu = s.walk_travel_town_menus[t.town] or s.walk_travel_menu
    t.menu_id = Id.unsigned(D.id_of(t.menu) or 0)
    of_area[t.map] = t
  end
  for town, menu in pairs(s.walk_travel_town_menus) do
    local found = false
    for _, t in ipairs(s.walk_travel_towns) do found = found or t.town == town end
    if not found then warn(string.format("%s: walk_travel_town_menus: town 0x%08X is no town of the travel map: %s unused", where, town, menu)) end
  end
  for name, id in pairs(s.walk_maps) do
    local t = of_area[s.walk_areas and s.walk_areas[name] or name] or of_area[name]
    if t and t.menu ~= s.walk_travel_menu then
      s.walk_travel_map_menus[Id.unsigned(id)] = t.menu_id
      info(string.format("scene %s: travel map on %s: %s (town 0x%08X)", s.key, name, t.menu, t.town))
    end
  end
end

local function check_walk_maps(s)
  local c = s.walk_check
  local nmaps = 0
  for _ in pairs(s.walk_maps) do nmaps = nmaps + 1 end
  info(string.format("scene %s: %d walk map(s)", s.key, nmaps))
  if #s.walk_overhead_requests > 0 then
    local names = {}
    for i, m in ipairs(c.overhead_maps) do
      if s.walk_maps[m] then
        s.walk_overhead_maps[s.walk_maps[m]] = m
        names[#names + 1] = m
      else
        warn(string.format("%s: walk_overhead_maps item %d (%s): not the scene's map or one of its walk maps", c.where, i, tostring(m)))
      end
    end
    -- walk_overhead_kinds: every walk map of those map_data kinds (in walk map order of the names, for the log)
    if #c.overhead_kinds > 0 then
      local of_kind, found = maps_of_kinds(c.overhead_kinds, c.where), {}
      for name, id in pairs(s.walk_maps) do
        if of_kind[name] and not s.walk_overhead_maps[id] then found[#found + 1] = name end
      end
      table.sort(found)
      for _, name in ipairs(found) do
        s.walk_overhead_maps[s.walk_maps[name]] = name
        names[#names + 1] = name
      end
    end
    info(string.format("scene %s: overhead view on %d map(s) %s (kinds %s; the field's own %s request(s), tunables [config.%s] of %s)", s.key,
      #names, #names > 0 and table.concat(names, ", ") or "no map", #c.overhead_kinds > 0 and table.concat(c.overhead_kinds, ", ") or "none",
      table.concat(c.overhead_requests, " / "), s.walk_overhead_config, c.mod))
  end
  if #s.walk_travel_requests > 0 then
    travel_menus(s, c.where)
    info(string.format("scene %s: travel map %s (%s view) on the field's own %s request(s), %d town(s) to change between, %d place(s), %d warp spot(s) (0 = all), %d layer(s) hidden, story quests %s",
      s.key, s.walk_travel_menu, s.walk_travel_view, table.concat(c.travel_requests, " / "), #s.walk_travel_towns, #s.walk_travel_places, #s.walk_travel_warps,
      #s.walk_travel_hide_layers, s.walk_travel_quests and "on" or "off"))
  end
  s.walk_check = nil
end

-- The maps a people source's people stand on: the ones it names, or every walk map with spots when it names none (the
-- scene's maps in slot order of their first spot).
local function source_maps(s, src)
  if #src.maps > 0 then return src.maps end
  local out, seen = {}, {}
  for slot = 1, #s.spots do
    local m = s.spots[slot].map
    if m and not seen[m] then
      seen[m] = true
      out[#out + 1] = m
    end
  end
  return out
end

-- The maps an emptied or settled row applies to: the maps it names, or every walk map of the scene when it names none.
local function maps_of_row(s, row)
  if #row.maps > 0 then return row.maps end
  local all = {}
  for m in pairs(s.walk_maps) do all[#all + 1] = m end
  table.sort(all)
  return all
end

-- The fields a scene never takes from the scene it is `like`: its name, the `like` itself and its own conditions.
local LIKE_KEEPS = { id = true, name = true, like = true, when = true, menu_when = true }

-- `like = "<scene id>"` (docs/framework/menu-scene.md §1.1): a MenuScene takes every field it does not write itself
-- from that MenuScene of the same mod, as checked (the schema's defaults included), so two scenes share their common
-- fields and each writes only what differs. The fields a scene writes are the keys of its unchecked record
-- (VRFW.declarations.entries). One step only: the named scene's own `like` is not followed (logged).
local function inherit_like(decls)
  local checked, written = {}, {}
  for _, d in ipairs(decls) do
    if d.entry == "MenuScene" then checked[d.key] = d end
  end
  for _, e in ipairs(D.entries("VRFW.Menu.Scene", "MenuScene")) do
    if e.record.id ~= nil then written[e.mod .. "." .. tostring(e.record.id)] = e.record end
  end
  for _, d in ipairs(decls) do
    local like = d.entry == "MenuScene" and d.v.like or ""
    if like ~= "" then
      local base, own = checked[d.mod .. "." .. like], written[d.key]
      if base == nil then
        warn(string.format("%s: like = %q: no such scene of %s is declared: the scene keeps its own fields and the defaults",
          d.where, like, d.mod))
      elseif own == nil then
        warn(string.format("%s: like = %q: the scene's own record was not found: it keeps its own fields and the defaults",
          d.where, like))
      else
        if (base.v.like or "") ~= "" then
          warn(string.format("%s: like = %q: that scene is like %q itself, which is not followed", d.where, like, base.v.like))
        end
        local taken = 0
        for k, value in pairs(base.v) do
          if own[k] == nil and not LIKE_KEEPS[k] then
            d.v[k] = value
            taken = taken + 1
          end
        end
        info(string.format("scene %s: like %s.%s: %d field(s) taken from it", d.key, d.mod, like, taken))
      end
    end
  end
end

local function start()
  local schema, why = D.schema("VRFW.Menu.Scene")
  if not schema then
    warn(why .. ": no menu scenes")
    return
  end
  local decls, skipped = D.load(schema, warn)
  inherit_like(decls)
  -- A row that cannot be read is a warning for that row (D.each), never the end of the script.
  D.each(decls, warn, function(d)
    local v = d.v
    if d.entry ~= "MenuScene" then
      -- every other entry: read below, once the scenes are known
    elseif not K.SUPPORTED_MENUS[v.menu] then
      warn(string.format("%s: menu = %q is not supported (title_menu_2): left out", d.where, v.menu))
    else
      local hide = {}
      for i, l in ipairs(v.hide_layers or {}) do
        local id = D.id_of(l)
        if id then hide[#hide + 1] = id else warn(string.format("%s: hide_layers item %d: not a name or an id", d.where, i)) end
      end
      local tags_on, tags_off = {}, {}
      for _, pair in ipairs({ { v.map_tags_on, tags_on, "map_tags_on" }, { v.map_tags_off, tags_off, "map_tags_off" } }) do
        for i, t in ipairs(pair[1] or {}) do
          local id = D.id_of(t)
          if id then pair[2][#pair[2] + 1] = id else warn(string.format("%s: %s item %d: not a tag or an id", d.where, pair[3], i)) end
        end
      end
      local close = {}
      for i, l in ipairs(v.close_menus or {}) do
        local id = D.id_of(l)
        if id then close[#close + 1] = id else warn(string.format("%s: close_menus item %d: not a name or an id", d.where, i)) end
      end
      local s = {
        key = d.key, mod = d.mod, menu = v.menu, map = v.map, map_id = D.id_of(v.map), selectable = v.selectable,
        declared_map = v.map, map_from = v.map_from or "",
        travel_maps = v.travel_maps or {},
        field_mode = d.mod .. "." .. v.field_mode,
        x = v.entry_x, y = v.entry_y, z = v.entry_z, rot = v.entry_rot,
        entry_point = (v.entry_point ~= "" and D.id_of(v.entry_point)) or 0,
        hide_layers = hide, close_menus = close, map_tags_on = tags_on, map_tags_off = tags_off, title_play_mode = v.title_play_mode,
        pitch = v.pitch or "none",
        settle_frames = v.settle_frames, timeout_ms = math.floor(v.timeout_seconds * 1000),
        stuck_margin_ms = math.floor(v.stuck_margin_seconds * 1000),
        npc_spawn_radius = v.npc_spawn_radius or 0, people_reread = v.people_reread == true,
        guests_as = (v.guests == "actors" or v.people_as == "actors") and "actors" or "npc",
        people_as = (v.people_as == "actors") and "actors" or "npc",
        actor_type = (v.actor_type == 2) and 2 or 1,
        actor_face = v.actor_face == "default" and "default" or "clip", actor_hold_face = v.actor_hold_face == true,
        actor_fade_seconds = tonumber(v.actor_fade_seconds) or 0, actor_stagger_frames = v.actor_stagger_frames,
        people = v.people, people_kit = v.people_kit, people_seconds = v.people_seconds, people_min_seconds = v.people_min_seconds, people_quiet_seconds = v.people_quiet_seconds, spots = {}, spot_rows = {}, clip_sets = {}, files = {},
        camera = v.camera, camera_crc = v.camera ~= "" and D.id_of(v.camera) or 0, default_shot = v.default_shot,
        shot_seconds = v.shot_seconds, shot_ease = v.shot_ease, drift_metres = v.drift_metres, drift_seconds = v.drift_seconds,
        cut_metres = v.cut_metres or 0, shot_turn = v.shot_turn or "slerp",
        shot_seconds_min = v.shot_seconds_min or 0, shot_seconds_max = v.shot_seconds_max or 0,
        shot_seconds_metres = v.shot_seconds_metres or 8,
        shots = {}, tile_shot = {}, shot_list = {}, actions = {}, root_menus = {},
        shots_select_modes = v.shots_select_modes, mode_label = v.mode_label ~= false, mode_label_x = v.mode_label_x, mode_label_y = v.mode_label_y,
        mode_label_scale = v.mode_label_scale,
        home_shot = v.home_shot or "",
        hotspots = {},                  -- shot name -> its hotspots, by order
        paint = team_paint_of(v),       -- the team paint of the map atlas, nil = none
        screens = {},                   -- [[VRFW.MenuSceneScreen]], in declaration order
        walk = v.walk == true,          -- a walkable scene: the field stays until the game Lua asks for the hand-over
        walk_fade_seconds = v.walk_fade_seconds or 0.5,
        walk_pause_rows = v.walk_pause_rows or {},
        walk_menu_tabs = walk_tabs_of(v.walk_menu_tabs, d.where),   -- the story's Start menu tabs while walking
        walk_entry_fade_seconds = v.walk_entry_fade_seconds or 0.3,
        walk_resume_ms = math.floor((v.walk_resume_seconds or 5) * 1000),
        -- a map whose people were built on the way is read again this long after its door; the NPC table of the map
        -- the walker arrives on is asked again these frames after the arrival (the field HUD's reload)
        walk_late_people_ms = math.floor((v.walk_late_people_seconds or 0.5) * 1000),
        walk_npc_reload_frames = v.walk_npc_reload_frames or { 30, 120, 300 },
        entry_story = entry_story_of(v, d.mod),
        remember_position = v.walk == true and v.remember_position == true,
        walk_maps = {},                 -- map name -> its id: the maps the walker may walk (the scene's own first)
        map_order = { v.map },          -- those maps in the order they are declared: the spots are numbered in it
        walk_relight_ms = math.floor((v.walk_relight_seconds or 0) * 1000),
        walk_page_metres = v.walk_page_metres or 0, walk_page_rearm_metres = v.walk_page_rearm_metres or 0,
        walk_talk_facing_degrees = v.walk_talk_facing_degrees or 60,
        walk_player_page = v.walk_player_page ~= false,
        people_max = v.people_max or 0,
        people_per_map_option = v.people_per_map_option or "",
        -- with people = "bank": the active team's players take the spots nearest this point (x, z), the bank the rest
        people_team_near = (type(v.people_team_near) == "table" and #v.people_team_near == 2) and v.people_team_near or nil,
        walk_menu_fade_seconds = v.walk_menu_fade_seconds or 0.3,
        walk_hud_layers = {},           -- layer ids of the field HUD kept while walking (the day / time badge)
        -- the overhead view (docs/framework/field-overhead.md): the retail field menu request that opens it, its maps
        -- (id -> name), its tunables
        walk_overhead_requests = {},
        walk_overhead_maps = {},
        walk_overhead_config = v.walk_overhead_config or "",
        -- the travel map (walk_travel_*): the retail field menu request that opens it, the field menu it opens, the towns
        -- its town change visits
        walk_travel_requests = {},
        walk_travel_menu = (v.walk_travel_menu or "") ~= "" and v.walk_travel_menu or "map_menu",
        walk_travel_view = v.walk_travel_view == "area" and "area" or "town",
        walk_travel_towns = {},         -- { town = id, map = name, map_id = id, menu = name, menu_id = id }, in order
        walk_travel_town_menus = {},    -- town id -> the field menu showing it (walk_travel_town_menus; else walk_travel_menu)
        walk_travel_map_menus = {},     -- walk map id -> the field menu the travel map opens on it (its town's)
        walk_travel_places = {},        -- map ids of the town markers shown (empty = all)
        walk_travel_warps = {},         -- warp spot ids that may be picked (empty = all)
        walk_travel_hide_layers = {},   -- layer ids of the travel menu kept hidden (the story's tab row, objective, badge)
        walk_travel_quests = v.walk_travel_quests == true,
        edited = {},                    -- [[VRFW.MenuSceneEdited]] rows: { file, rows, rule }
        emptied = {},                   -- [[VRFW.MenuSceneEmptied]] rows: { maps, files, keep }
        map_meshes = {},                -- [[VRFW.MenuSceneMapMeshes]] rows: { models, keep }
        props = {},                     -- [[VRFW.MenuSceneProps]] rows: { filter, base, params }
        settled = {},                   -- [[VRFW.MenuSceneSettled]] rows: { maps, files, rule }
        -- people shown as map NPCs (VRFW.files.serve_people): the retail idle block they copy; nil = no one, or actors
        people_block = v.people_as ~= "actors" and v.people ~= "none" and v.people ~= "map" and npc_ref(v.people_block, v.map) or nil,
        people_pack = v.people_pack or "p060",
        people_reserve = v.people_reserve or 0,
        sources = {},                   -- [[VRFW.Menu.ScenePeopleSource]] rows, in declaration order
        kinds = {},                     -- [[VRFW.Menu.ScenePeopleKind]] rows: kind -> { stand, names, move, move_acts }
      }
      for i, l in ipairs(v.walk_hud_layers or {}) do
        local id = D.id_of(l)
        if id then s.walk_hud_layers[#s.walk_hud_layers + 1] = id else warn(string.format("%s: walk_hud_layers item %d: not a name or an id", d.where, i)) end
      end
      if s.walk then
        s.walk_maps[v.map] = s.map_id
        for i, m in ipairs(v.walk_maps or {}) do
          local id = D.id_of(m)
          if id then
            s.walk_maps[m] = id
            s.map_order[#s.map_order + 1] = m
          else
            warn(string.format("%s: walk_maps item %d: not a map name", d.where, i))
          end
        end
        -- the retail field menu requests the walk answers (the field mode routes them to nothing): their ids
        for what, list in pairs({ walk_overhead_requests = s.walk_overhead_requests, walk_travel_requests = s.walk_travel_requests }) do
          for i, n in ipairs(v[what] or {}) do
            local id = D.id_of(n)
            if id then list[#list + 1] = Id.unsigned(id) else warn(string.format("%s: %s item %d: not a field menu name", d.where, what, i)) end
          end
        end
        -- The overhead maps and the travel map's summary are checked once every walk map is known: the
        -- [[VRFW.Menu.SceneWalkMap]] rows (read with the spots below) add maps to the scene's own walk_maps.
        s.walk_check = { where = d.where, mod = d.mod, overhead_maps = v.walk_overhead_maps or {}, overhead_kinds = v.walk_overhead_kinds or {},
          overhead_requests = v.walk_overhead_requests or {}, travel_requests = v.walk_travel_requests or {} }
        if #s.walk_travel_requests > 0 then
          local towns, maps = v.walk_travel_towns or {}, v.walk_travel_town_maps or {}
          if #towns ~= #maps then
            warn(string.format("%s: walk_travel_towns has %d item(s), walk_travel_town_maps %d: no town change of its own", d.where, #towns, #maps))
          else
            for i, t in ipairs(towns) do
              local id, map_id = D.id_of(t), D.id_of(maps[i])
              if id and map_id then
                s.walk_travel_towns[#s.walk_travel_towns + 1] = { town = Id.unsigned(id), map = maps[i], map_id = Id.unsigned(map_id) }
              else
                warn(string.format("%s: walk_travel_towns item %d (%s, %s): not an id and a map", d.where, i, tostring(t), tostring(maps[i])))
              end
            end
          end
          for i, r in ipairs(v.walk_travel_town_menus or {}) do
            local town = type(r) == "table" and D.id_of(r.town)
            if town and (r.menu or "") ~= "" and D.id_of(r.menu) then
              s.walk_travel_town_menus[Id.unsigned(town)] = r.menu
            else
              warn(string.format("%s: walk_travel_town_menus item %d: needs a town id and a field menu", d.where, i))
            end
          end
          for what, list in pairs({ walk_travel_places = s.walk_travel_places, walk_travel_warps = s.walk_travel_warps,
              walk_travel_hide_layers = s.walk_travel_hide_layers }) do
            for i, n in ipairs(v[what] or {}) do
              local id = D.id_of(n)
              if id then list[#list + 1] = Id.unsigned(id) else warn(string.format("%s: %s item %d: not a name or an id", d.where, what, i)) end
            end
          end
        end
      end
      -- the menu's own scene: not a selectable one, and only while its menu_when holds (else only its root menus load it)
      local own = not s.selectable and (v.menu_when == nil or D.holds(d.mod, v.menu_when))
      if not s.selectable and not own then
        info(string.format("scene %s: menu_when does not hold: not %s's own scene (its root menus load it)", s.key, v.menu))
      end
      if own and by_menu[v.menu] then
        info(string.format("%s replaces %s on %s (later mod wins)", s.key, by_menu[v.menu], v.menu))
      end
      scenes[#scenes + 1] = s
      by_key[s.key] = s
      if own then by_menu[v.menu] = s.key end
      info(string.format("scene %s (%s): menu %s, map %s (0x%08X), field mode %s, entry (%.2f, %.2f, %.2f) rot %.1f, %d layer(s) hidden, %d menu(s) closed, title play mode %d, settle %d frames, timeout %d ms",
        s.key, d.file, s.menu, s.map, s.map_id, s.field_mode, s.x, s.y, s.z, s.rot, #hide, #close, s.title_play_mode, s.settle_frames, s.timeout_ms))
    end
  end)
  -- the other entries of the declared scenes
  D.each(decls, warn, function(d)
    local owner = (d.v.of_mod or "") ~= "" and d.v.of_mod or d.mod   -- a shot may join another mod's scene
    local s = by_key[owner .. "." .. tostring(d.v.scene)]
    if d.entry == "MenuSceneWalkMap" and s then
      if not s.walk then
        warn(string.format("%s: a walk map row for scene %s, which is not walkable: left out", d.where, s.key))
      else
        add_walk_map(s, d.v, d.where)
      end
    elseif d.entry == "MenuSceneSpots" and s then
      s.spot_rows[#s.spot_rows + 1] = { map = (d.v.map or "") ~= "" and d.v.map or s.map, spots = d.v.spots, where = d.where }
    elseif d.entry == "MenuScenePeopleKind" and s then
      local acts = {}
      for _, a in ipairs(d.v.move_acts or {}) do acts[a] = true end
      s.kinds[d.v.kind] = { stand = clip_ids(d.v.stand), names = d.v.stand, move = clip_ids(d.v.move), move_acts = acts }
    elseif d.entry == "MenuScenePeopleSource" and s then
      s.sources[#s.sources + 1] = { name = d.mod .. "." .. d.v.id, people = d.v.people, talk = d.v.talk or "",
        talk_on = d.v.talk_on or "near",
        spot_role = d.v.spot_role or "", spot_fallback = d.v.spot_fallback or "",
        share = tonumber(d.v.share) or 0, area_share = type(d.v.area_share) == "table" and d.v.area_share or {},
        maps = d.v.maps or {} }
    elseif d.entry == "MenuSceneGroup" and s then
      s.groups = s.groups or {}
      s.groups[d.v.id] = { x = d.v.x, z = d.v.z }
    elseif d.entry == "MenuSceneAction" and s then
      local id = D.id_of(d.v.tile)
      if not TILE_ACTIONS[d.v.action] then
        warn(string.format("%s: action %q is not known (continue_story, chronicle_map): left out", d.where, d.v.action))
      elseif id then
        s.actions[#s.actions + 1] = { tile = id, action = d.v.action, shot = d.v.shot, seconds = d.v.seconds,
          leave_white = d.v.leave_fade == "white", back_to = d.v["return"] or "" }
      end
    elseif d.entry == "MenuSceneRootMenu" and s then
      local hide = {}
      for i, l in ipairs(d.v.hide_layers or {}) do
        local id = D.id_of(l)
        if id then hide[#hide + 1] = id else warn(string.format("%s: root menu %s: hide_layers item %d: not a name or an id", d.where, d.v.menu, i)) end
      end
      s.root_menus[d.v.menu] = { menu = d.v.menu, shot = d.v.shot or "", hide_layers = hide, play_mode = d.v.play_mode,
        photo = d.v.photo or "", on_request = d.v.on_request == true }
      info(string.format("scene %s: root menu %s opens over it without a reset (shot %s, %d layer(s) hidden, play mode %d%s)",
        s.key, d.v.menu, d.v.shot ~= "" and d.v.shot or "kept", #hide, d.v.play_mode,
        ((d.v.photo or "") ~= "" and (", photo " .. d.v.photo) or "") .. (d.v.on_request == true and ", only when it asks" or "")))
    elseif d.entry == "MenuScenePhoto" and s then
      s.photos = s.photos or {}
      if #d.v.rows ~= #d.v.row_z or #d.v.rows == 0 then
        warn(string.format("%s: photo %s: rows has %d row(s) and row_z %d z value(s): left out", d.where, d.v.id, #d.v.rows, #d.v.row_z))
      else
        s.photos[d.v.id] = d.v
        info(string.format("scene %s: photo %s: rows %s, spacing %.2f m, centre (%.2f, %.2f), own poses %s", s.key, d.v.id,
          table.concat(d.v.rows, "+"), d.v.spacing, d.v.centre_x, d.v.centre_z,
          (d.v.own_pose_table or "") ~= "" and table.concat(d.v.own_pose_columns or {}, "/") or "off"))
      end
    elseif d.entry == "MenuSceneDuel" and s then
      local v = d.v
      v.places = v.places or {}
      local why
      for i, place in ipairs(v.places) do
        if place.x == nil or place.z == nil or place.rot == nil then
          why = string.format("place %d needs x, z and rot", i)
        elseif (place.clip or v.clip) == nil or v.pack == nil then
          why = string.format("place %d has no clip or no pack", i)
        end
      end
      if why ~= nil then
        warn(string.format("%s: face-off %s: %s: left out", d.where, v.id, why))
      else
        s.duels = s.duels or {}
        s.duels[v.id] = v
        info(string.format("scene %s: face-off %s: %s, shot %s", s.key, v.id,
          #v.places > 0 and string.format("%d place(s)", #v.places) or "nobody (the camera only)",
          v.shot ~= "" and v.shot or "kept"))
      end
    elseif d.entry == "MenuScenePhotoBank" then
      Photo.banks[d.v.skeleton] = d.v.bank
    elseif d.entry == "MenuSceneShot" and s then
      local sh = { name = d.v.id, eye = { d.v.eye_x, d.v.eye_y, d.v.eye_z }, target = { d.v.target_x, d.v.target_y, d.v.target_z }, fov = d.v.fov,
        move_seconds = d.v.move_seconds, ease = d.v.ease, then_shot = d.v.then_shot or "",
        hotspot_keys = d.v.hotspot_keys or "left_right",
        then_after_seconds = d.v.then_after_seconds or 0, tags_on = {}, tags_off = {} }
      for _, pair in ipairs({ { d.v.map_tags_on, sh.tags_on, "map_tags_on" }, { d.v.map_tags_off, sh.tags_off, "map_tags_off" } }) do
        for i, t in ipairs(pair[1] or {}) do
          local id = D.id_of(t)
          if id then pair[2][#pair[2] + 1] = id else warn(string.format("%s: shot %s: %s item %d: not a tag or an id", d.where, d.v.id, pair[3], i)) end
        end
      end
      sh.order, sh.decl = d.v.order, #s.shot_list + 1
      s.shots[d.v.id] = sh
      s.shot_list[#s.shot_list + 1] = sh
      for _, t in ipairs(d.v.tiles or {}) do s.tile_shot[t] = d.v.id end
    elseif d.entry == "MenuSceneHotspot" and s then
      local v = d.v
      local known = true
      for _, a in ipairs(v.actions) do
        if not HOTSPOT_ACTIONS[a] then known = false end
      end
      if not known or #v.actions == 0 then
        warn(string.format("%s: hotspot %s: actions must be some of story_continue, story_new_game, story_plus, story_extended, chronicle_map, menu_pick, open_group, call, tile: left out", d.where, v.id))
      elseif v.surface ~= "wall" and v.surface ~= "floor" then
        warn(string.format("%s: hotspot %s: surface %q is not wall or floor: left out", d.where, v.id, v.surface))
      else
        local list = s.hotspots[v.shot] or {}
        s.hotspots[v.shot] = list
        list[#list + 1] = { name = v.id, order = v.order, decl = #list + 1, centre = { v.x, v.y, v.z },
          width = v.width, height = v.height, surface = v.surface, rot = v.rot, actions = v.actions, text = v.text,
          push_shot = v.push_shot, seconds = v.seconds, start = v.start, light_flood_seconds = v.light_flood_seconds,
          open_door = v.open_door, open_door_id = v.open_door ~= "" and D.id_of(v.open_door) or 0,
          open_door_after_seconds = v.open_door_after_seconds, open_door_reverse = v.open_door_reverse,
          leave_white = v.leave_fade == "white",
          pick_layer = (v.pick_layer or "") ~= "" and D.id_of(v.pick_layer) or 0, pick_index = v.pick_index or 0,
          pick_option = v.pick_option or -1, group = v.group or "", open_group = v.open_group or "",
          open_group_if = v.open_group_if or "",
          back_to = v["return"] or "", draw = v.draw ~= false,
          outline_tag = (v.outline_tag or "") ~= "" and (D.id_of(v.outline_tag) or 0) or 0,
          edge_actor = v.edge_actor or 0, call = v.call or "",
          tile = (v.tile or "") ~= "" and (D.id_of(v.tile) or 0) or 0 }
        local tile = list[#list].tile
        if tile ~= 0 then s.tile_shot[tile] = s.tile_shot[tile] or v.shot end
        if (v.tile or "") ~= "" and tile == 0 then
          warn(string.format("%s: hotspot %s: tile %q is not an id: it stands for no tile", d.where, v.id, v.tile))
        end
        if (v.outline_tag or "") ~= "" and list[#list].outline_tag == 0 then
          warn(string.format("%s: hotspot %s: outline_tag %q is not a tag or an id: the rectangle is drawn", d.where, v.id, v.outline_tag))
        end
      end
    elseif d.entry == "MenuSceneScreen" and s then
      local v = d.v
      local ids = {}
      for i, l in ipairs(v.layers) do
        local id = D.id_of(l)
        if id then ids[#ids + 1] = id else warn(string.format("%s: screen %s: layers item %d: not a name or an id", d.where, v.id, i)) end
      end
      if #ids == 0 then
        warn(string.format("%s: screen %s: no layers: left out", d.where, v.id))
      else
        s.screens[#s.screens + 1] = { name = v.id, shot = v.shot, centre = { v.x, v.y, v.z }, width = v.width,
          height = v.height, surface = "wall", rot = v.rot, layers = ids, keep = {},
          design = { v.design_x, v.design_y, v.design_width, v.design_height }, fade_ms = math.floor(v.fade_seconds * 1000) }
        for _, k in ipairs(v.keep_shots or {}) do s.screens[#s.screens].keep[k] = true end
      end
    elseif d.entry == "MenuScenePaint" and s then
      if not s.paint then
        warn(string.format("%s: a paint row for scene %s, which has no paint_atlas: left out", d.where, s.key))
      elseif not PAINT_RULES[d.v.rule] then
        warn(string.format("%s: paint rule %q is not recolour, erase, shirt, crest or logo: left out", d.where, d.v.rule))
      elseif #(d.v.rect or {}) == 0 or #d.v.rect % 4 ~= 0 or (d.v.rule == "shirt" and #(d.v.from or {}) ~= 4) then
        warn(string.format("%s: paint row of %s: rect (and from, for shirt) must be 4 numbers (rect: or 4 for each of several rectangles): left out", d.where, d.v.texture))
      else
        local rows = s.paint.rows
        for k = 1, #d.v.rect, 4 do
          local row = { texture = d.v.texture, rule = d.v.rule, rect = { table.unpack(d.v.rect, k, k + 3) }, from = d.v.from,
            colour = d.v.colour, turn = d.v.turn }
          if row.rule == "logo" then
            -- drawn as a crest, in a pass of its own for each logo (paint_team)
            row.rule = "crest"
            s.paint.logo_rows[#s.paint.logo_rows + 1] = row
          else
            rows[#rows + 1] = row
          end
        end
      end
    elseif d.entry == "MenuSceneFile" and s then
      if d.v.filter == "" or d.v.key == "" or string.find(string.lower(d.v.key), string.lower(d.v.filter), 1, true) then
        warn(string.format("%s: file %q -> %q: empty, or the key contains the filter (it would redirect itself): left out", d.where, d.v.filter, d.v.key))
      else
        s.files[#s.files + 1] = { filter = d.v.filter, key = d.v.key, hex = d.v.hex or "" }
      end
    elseif d.entry == "MenuSceneMapMeshes" and s then
      if #(d.v.models or {}) == 0 then
        warn(string.format("%s: map meshes row of scene %s without models: left out", d.where, s.key))
      else
        s.map_meshes[#s.map_meshes + 1] = { models = d.v.models, keep = d.v.keep or {} }
      end
    elseif d.entry == "MenuSceneProps" and s then
      local base = d.v.base or ""
      if d.v.filter == "" or base == "" or next(d.v.params or {}) == nil then
        warn(string.format("%s: props row of scene %s without filter, base or params: left out", d.where, s.key))
      else
        s.props[#s.props + 1] = { filter = d.v.filter, base = base, params = d.v.params }
      end
    elseif d.entry == "MenuSceneEmptied" and s then
      -- a scene that is not walkable has one map, its own (map_from may change it per load): the row names no map
      if not s.walk and #(d.v.maps or {}) > 0 then
        warn(string.format("%s: an emptied-files row naming maps for scene %s, which is not walkable (its own map only): left out", d.where, s.key))
      else
        s.emptied[#s.emptied + 1] = { maps = d.v.maps or {}, files = d.v.files or {}, keep = d.v.keep or {} }
      end
    elseif d.entry == "MenuSceneSettled" and s then
      if not s.walk then
        warn(string.format("%s: a settled-files row for scene %s, which is not walkable: left out", d.where, s.key))
      else
        local v = d.v
        local function ids(list, what)
          local out = {}
          for i, n in ipairs(list or {}) do
            local id = D.id_of(n)
            if id then out[#out + 1] = Id.unsigned(id) else warn(string.format("%s: %s item %d: not a name or an id", d.where, what, i)) end
          end
          return out
        end
        s.settled[#s.settled + 1] = { maps = v.maps or {}, files = v.files or {}, rule = {
          phase = v.phase, flags = ids(v.flags, "flags"), temp_flags = v.temp_flags or 0,
          keep_ids = ids(v.keep_ids, "keep_ids"), id_column = v.id_column or 1 } }
      end
    elseif d.entry == "MenuSceneEdited" and s then
      local v = d.v
      if not s.walk then
        warn(string.format("%s: an edited-table row for scene %s, which is not walkable: left out", d.where, s.key))
      elseif (v.file or "") == "" or #(v.rows or {}) == 0 then
        warn(string.format("%s: an edited-table row with no file or no rows: left out", d.where))
      else
        local rule = nil
        if (v.phase or -1) >= 0 then
          local flags = {}
          for i, n in ipairs(v.flags or {}) do
            local id = D.id_of(n)
            if id then flags[#flags + 1] = Id.unsigned(id) else warn(string.format("%s: flags item %d: not a name or an id", d.where, i)) end
          end
          rule = { phase = v.phase, flags = flags, temp_flags = v.temp_flags or 0 }
        end
        s.edited[#s.edited + 1] = { file = v.file, rows = v.rows, rule = rule }
      end
    end
  end)
  -- a selectable scene's files restored from an earlier session (kept before its redirects were session-only, or by a
  -- game closed while it ran) go: they are the scene's only while it runs (scene_redirect)
  local ok_r, restored = pcall(VRFW.files.redirects)
  for _, r in ipairs(ok_r and type(restored) == "table" and restored or {}) do
    for _, s in ipairs(scenes) do
      if s.selectable and not r.session and string.find(string.lower(r.key), "/" .. string.lower(s.key) .. "/", 1, true) then
        pcall(VRFW.files.redirect, r.filter, nil)
        info(string.format("scene %s: file %s of an earlier session: the game's again (the scene's files hold only while it runs)", s.key, r.filter))
        break
      end
    end
  end
  for _, s in ipairs(scenes) do
    if s.walk_check then check_walk_maps(s) end
    local read, why = pcall(read_spots, s)
    if not read then warn(string.format("scene %s: its spots could not be read: %s", s.key, tostring(why))) end
    local nshots, ntiles = 0, 0
    for _ in pairs(s.shots) do nshots = nshots + 1 end
    table.sort(s.shot_list, function(a, b) if a.order ~= b.order then return a.order < b.order end return a.decl < b.decl end)
    for _ in pairs(s.tile_shot) do ntiles = ntiles + 1 end
    for name, sh in pairs(s.shots) do
      if sh.then_shot ~= "" and not s.shots[sh.then_shot] then
        warn(string.format("scene %s: shot %s: then_shot %q is not declared: it stays", s.key, name, sh.then_shot))
        sh.then_shot = ""
      end
    end
    for shot, list in pairs(s.hotspots) do
      table.sort(list, function(a, b) if a.order ~= b.order then return a.order < b.order end return a.decl < b.decl end)
      if not s.shots[shot] then warn(string.format("scene %s: hotspots on shot %q, which is not declared", s.key, shot)) end
      info(string.format("scene %s: %d hotspot(s) on shot %s", s.key, #list, shot))
    end
    for _, sc in ipairs(s.screens) do
      if not s.shots[sc.shot] then warn(string.format("scene %s: screen %s on shot %q, which is not declared", s.key, sc.name, sc.shot)) end
      info(string.format("scene %s: screen %s on shot %s, %d layer(s)", s.key, sc.name, sc.shot, #sc.layers))
    end
    if s.home_shot ~= "" and (not s.shots_select_modes or not s.shots[s.home_shot]) then
      warn(string.format("scene %s: home_shot %q left out (%s)", s.key, s.home_shot,
        s.shots_select_modes and "not a declared shot" or "needs shots_select_modes"))
      s.home_shot = ""
    end
    if s.home_shot ~= "" then info(string.format("scene %s: home entry on shot %s (the menu opens on it)", s.key, s.home_shot)) end
    if s.camera_crc ~= 0 and not s.shots[s.default_shot] then
      warn(string.format("scene %s: default_shot %q is not declared: no shots", s.key, s.default_shot))
      s.camera_crc = 0
    end
    info(string.format("scene %s: camera %s, %d shot(s) for %d tile(s), default %s, %.2f s %s, drift %.2f m / %.0f s", s.key,
      s.camera_crc ~= 0 and s.camera or "none (no shots)", nshots, ntiles, s.default_shot, s.shot_seconds, s.shot_ease,
      s.drift_metres, s.drift_seconds))
    -- a spot that copies a retail walker moves (a motion row of its kind's moving acts): sources' people never take it
    for _, sp in pairs(s.spots) do
      local kind = s.kinds[sp.pose or ""]
      for _, m in ipairs(sp.motions) do
        if kind and kind.move_acts[m.act] then sp.moves = true end
      end
    end
    -- a spot of a group faces the group's centre (0 = +z, 90 = +x)
    for _, sp in pairs(s.spots) do
      if sp.group ~= "" then
        local g = (s.groups or {})[sp.group]
        if g then
          sp.rot = math.deg((math.atan2 or math.atan)(g.x - sp.position[1], g.z - sp.position[3]))
        else
          warn(string.format("scene %s: spot %d: group %q is not declared (its rot is kept)", s.key, sp.slot, sp.group))
        end
      end
    end
    info(string.format("scene %s: people %s (kit %s), %d spot(s) on %d map(s), %s, %d source(s)", s.key, s.people,
      s.people_kit, #s.spots, #people_maps(s), s.people_block and string.format("as map NPCs (block %s:%s, pack %s, %d object(s) kept free per map)",
        s.people_block.map, s.people_block.name, s.people_pack, s.people_reserve) or "as scene actors",
      #s.sources))
  end
  local okf, files = pcall(VRFW.files.declarations, schema.kind)
  local cleared = {}
  for _, f in ipairs(okf and type(files) == "table" and files or {}) do
    local list = type(f.data) == "table" and D.records(schema, f, "MenuScene") or {}
    for _, e in ipairs(type(list) == "table" and list or {}) do
      local m = type(e) == "table" and e.map
      if type(m) == "string" and m ~= "" and not cleared[m] then
        cleared[m] = true
        pcall(VRFW.files.redirect, m .. "_npc_setting", nil)
      end
    end
    local served = type(f.data) == "table" and D.records(schema, f, "MenuSceneFile") or {}
    for _, e in ipairs(type(served) == "table" and served or {}) do
      if type(e) == "table" and type(e.filter) == "string" and e.filter ~= "" then
        pcall(VRFW.files.redirect, e.filter, nil)
      end
    end
    local props = type(f.data) == "table" and D.records(schema, f, "MenuSceneProps") or {}
    for _, e in ipairs(type(props) == "table" and props or {}) do
      if type(e) == "table" and type(e.filter) == "string" and e.filter ~= "" then
        pcall(VRFW.files.redirect, e.filter, nil)
      end
    end
    local meshes = type(f.data) == "table" and D.records(schema, f, "MenuSceneMapMeshes") or {}
    for _, e in ipairs(type(meshes) == "table" and meshes or {}) do
      for _, m in ipairs(type(e) == "table" and type(e.models) == "table" and scene_models("", e.models) or {}) do
        for _, ext in ipairs(K.MODEL_FILES) do pcall(VRFW.files.redirect, m.filter .. ext, nil) end
      end
    end
  end
  -- A selectable scene (a main menu entry walks into it) is no menu's default, so the declared scenes decide, not by_menu.
  if #scenes == 0 then
    info(string.format("off: no menu scene declared (%d left out by `when`): the retail menus", skipped or 0))
    return
  end
  local ok, done, e = pcall(VRFW.hook.apply, K.HOOK)
  live = ok and done == true
  arm(false)
  if not live then
    warn(string.format("detour %s not installed (%s): the menu scenes stay off", K.HOOK, tostring(ok and e or done)))
    by_menu = {}
    return
  end
  info(string.format("on: %d scene(s) (%d left out by `when`), detour %s installed", #scenes, skipped or 0, K.HOOK))
  publish_root_load()
end

local global = VRFW.game.global

local struct = Memory.struct

local function field(view, name) return view and view[name] end

local function write(s, f, v)
  if not s then return false end
  return (pcall(function() s[f] = v end))
end

local function write_play_mode(v)
  local pd = struct("PlayData", global("menu_scene_play_data"))
  local old = field(pd, "RpgMode")
  if v < 0 or old == nil then return old, false end
  return old, write(pd, "RpgMode", v)
end

local function write_no_press_start()
  local rpg = global("menu_scene_rpg")
  local off = VRFW.game.field(K.NO_PRESS_START_FIELD)
  if not rpg or type(off) ~= "number" or off <= 0 then return false end
  local cur = Memory.read("u8", rpg + off)
  if cur == nil or cur > 1 then return false end
  return Memory.write("u8", rpg + off, 1)
end

-- The black cover (Flow.ExitCover, flow.toml): this script's key 2 of the shared table (key 1 = the match exit of
-- flow.lua). While a key is held every fade of the bright-fade object leaves its layer 1 opaque black, the object a game
-- reset builds included: the screen stays black from the hold (the next fade, e.g. VRFW.reset.cover's cut) to the release.
local COVER = { HOOK = "Flow.ExitCover", TABLE = "VRFW.Flow.ExitCover", KEY = 2, MATCH_EXIT_KEY = 1 }

local function cover_hold()
  local obj = VRFW.game.flow_bright_fade()
  if not Memory.is_pointer(obj) then return false, "no bright-fade object" end
  local oka, done, why = pcall(VRFW.hook.apply, COVER.HOOK)
  if not oka or done ~= true then return false, "detour " .. COVER.HOOK .. ": " .. tostring(oka and why or done) end
  pcall(VRFW.native.table_set, COVER.TABLE, COVER.KEY, 1)
  run.covered = obj
  return true
end

-- The bright-fade object's layers as the engine draws them now (Render.BrightFadeColor, nie.exe v7.3.1 0x174F740):
-- per layer FADE_LAYER_SIZE bytes, the start colour at +0x00, the target at +0x10, the progress (u16, 65535 = done) at
-- +0x28; FadeInAll (0x174FA50) walks FADE_LAYERS layers. "layer alpha 0 a, 1 a, …" (1 = black): logged when a root
-- menu opens over the scene (docs/framework/menu-scene.md «Black under the root menu: the title's start»).
K.FADE_LAYER_SIZE, K.FADE_LAYERS, K.FADE_DONE = 0x3C, 4, 65535

local function fade_alphas()
  local obj = VRFW.game.flow_bright_fade()
  if not Memory.is_pointer(obj) then return "no bright-fade object" end
  local out = {}
  for i = 0, K.FADE_LAYERS - 1 do
    local at = obj + i * K.FADE_LAYER_SIZE
    local a0, a1, p = Memory.read("f32", at + 0x0C), Memory.read("f32", at + 0x1C), Memory.read("u16", at + 0x28)
    if type(a0) ~= "number" or type(a1) ~= "number" or type(p) ~= "number" then
      out[#out + 1] = string.format("%d ?", i)
    else
      out[#out + 1] = string.format("%d %.2f", i, p >= K.FADE_DONE and a1 or (a0 + (a1 - a0) * p / K.FADE_DONE))
    end
  end
  return "layer alpha " .. table.concat(out, ", ")
end

-- Layer 1 of the bright-fade object made transparent at once (start and target alpha 0), as before the hold: the
-- screen shows whatever the other layers and the menus' own fades show. Kept black while the match exit holds it.
function COVER.clear_layer()
  local okm, held = pcall(VRFW.native.table_get, COVER.TABLE, COVER.MATCH_EXIT_KEY)
  if okm and held ~= nil then return "layer 1 kept black: the match exit holds it" end
  local obj = VRFW.game.flow_bright_fade()
  if not Memory.is_pointer(obj) then return "no bright-fade object" end
  local at = obj + K.FADE_LAYER_SIZE
  local ok = Memory.write("f32", at + 0x0C, 0) and Memory.write("f32", at + 0x1C, 0)
  return ok and "layer 1 cleared" or "layer 1 not writable"
end

-- `keep_black`: the menu going up fades layer 1 in itself (a root menu over a photo of scene actors, once they stand:
-- 072_menu_scene_root_menu.lua RoomIn), so the release leaves it black; a cleared layer showed the empty stadium for
-- the second the team took to stand (owner 2026-12-03).
local function cover_release(why, keep_black)
  if run.covered then
    pcall(VRFW.native.table_clear, COVER.TABLE, COVER.KEY)
    run.covered = nil
    local layer = keep_black and "layer 1 kept black: the menu fades it in once its people stand" or COVER.clear_layer()
    info("black cover released (" .. tostring(why) .. "; " .. layer .. ")")
  end
end

-- what the last engine open of the map's npc_setting got: the served key, "game" (its own file) or "not opened"
local function npc_open(s)
  local ok, key, n = pcall(VRFW.files.opened, s.map .. "_npc_setting")
  if not ok then return "unknown" end
  if key == nil then return "not opened" end
  return string.format("%s (%s open(s))", key == "" and "game file" or key, tostring(n))
end

-- The NPC manager's counts on the loaded map (config rows, the NPC table, the entries made so far and how many have
-- a character, are active and have a model), without the entry list: the people of a walk map seen from the game.
local function npc_entry_counts()
  local api = VRFW.map_npcs
  if not api or not api.entries then return "not readable (an older framework DLL)" end
  local ok, r, err = pcall(api.entries)
  if not ok or type(r) ~= "table" then return "not readable: " .. tostring(ok and err or r) end
  return string.format("config rows %s, table %s, entry bound %s, %d entries (%d with a character, %d active, %d with a model)",
    tostring(r.config_rows), tostring(r.table), tostring(r.entry_bound), r.n, r.with_chara, r.active, r.with_model)
end

local function back_to_title(why)
  local nps = write_no_press_start()
  fail(why)
  info(string.format("back to the retail title: GameReset (no press-start %s)", tostring(nps)))
  local ok, err = pcall(VRFW.call, "MenuScene.GameReset")
  if not ok then warn("GameReset failed: " .. tostring(err)) end
end

local function walk_map_name(s, id)
  for m, v in pairs(s.walk_maps) do
    if v == id then return m end
  end
  return nil
end

-- One field frame of a walkable scene: the field runs as the game's own until the game Lua asks for the hand-over.
-- A door to one of the walk maps moves the walker's map; any other map jump (a story jump) means his place is not kept.
-- Every walk_relight_seconds the light and sky are applied again for the game clock (a local clock moves them on).
-- Whether the game holds menu object `id` (Menu.Find, the menu input diagnostics' function).
local function menu_alive(id)
  local ok, m = pcall(VRFW.call, "MenuFind", id)
  return ok and type(m) == "number" and m ~= 0
end

-- Each group's people on walk map `map_id` against the engine's NPC entries: how many were placed there, how many of
-- them stand within the engine's spawn distance of the walker, and how many of those have an entry at their spot.
local function walk_people_groups(s, map_id, entries)
  local at = {}
  for item in tostring(entries.list or ""):gmatch("[^;]+") do
    local x, z = item:match("@(%-?[%d%.]+),%-?[%d%.]+,(%-?[%d%.]+)")
    if x then at[#at + 1] = { tonumber(x), tonumber(z) } end
  end
  local groups, order = {}, {}
  for _, p in ipairs(s.placed_people or {}) do
    if p.map_id == map_id then
      local g = groups[p.group]
      if not g then
        g = { placed = 0, near = 0, spawned = 0 }
        groups[p.group], order[#order + 1] = g, p.group
      end
      g.placed = g.placed + 1
      local wx, wz = run.walker_x, run.walker_z
      if not wx or (p.x - wx) ^ 2 + (p.z - wz) ^ 2 <= WALK_PEOPLE.SPAWN_METRES ^ 2 then g.near = g.near + 1 end
      for _, e in ipairs(at) do
        if not p.moves and (e[1] - p.x) ^ 2 + (e[2] - p.z) ^ 2 <= WALK_PEOPLE.SPOT_METRES ^ 2 then
          g.spawned = g.spawned + 1
          break
        end
      end
    end
  end
  local out = {}
  for _, name in ipairs(order) do
    local g = groups[name]
    out[#out + 1] = string.format("%s placed %d, near the walker %d, with an NPC entry %d%s", name, g.placed, g.near,
      g.spawned, g.spawned > 0 and "" or (g.near == 0 and " (none near the walker)" or
        (tonumber(entries.config_rows) == 0 and " (the map parsed no people)" or " (no entry yet: models still loading)")))
  end
  return #out > 0 and table.concat(out, "; ") or "nobody placed on this map"
end

-- The walk map's people against the engine, once the map is up (WALK_PEOPLE): a parse with no config rows while
-- people were built for the map reads its served people again (the engine's empty first parse), then each group's
-- people are logged against the NPC entries. Answers true when the check of this arrival is over.
function MenuScene.WalkPeopleCheck(s, check)
  local api = VRFW.map_npcs
  local m = walk_map_name(s, check.map_id) or tostring(check.map_id)
  if not api or not api.entries or not api.reload then
    info(string.format("walking: the people of %s not checked (no VRFW.map_npcs: an older framework DLL)", m))
    return true
  end
  local r, err = api.entries()
  if type(r) ~= "table" then
    info(string.format("walking: the people of %s not checked (the NPC entries are not readable: %s)", m, tostring(err)))
    return true
  end
  local built = s.built and s.built[m]
  local wanted = built and built.n or 0
  if wanted > 0 and tonumber(r.config_rows) == 0 and not check.read and built.bytes then
    local ok, done, why = pcall(api.reload, built.bytes)
    if ok and done == false then
      if now() - check.up_at >= WALK_PEOPLE.GIVE_UP_MS then
        warn(string.format("walking: the people of %s: the map parsed none of its %d people and the NPC system stayed busy: not read again", m, wanted))
        return true
      end
      check.next_at = now() + WALK_PEOPLE.RETRY_MS
      return false
    end
    check.read = true
    if not ok or not done then
      warn(string.format("walking: the people of %s: the map parsed none of its %d people and reading them again failed (%s)",
        m, wanted, tostring(ok and why or done)))
      return true
    end
    info(string.format("walking: the people of %s: the map parsed none of its %d people (config rows 0): the served people read again (%d bytes)",
      m, wanted, #built.bytes))
    check.next_at = now() + WALK_PEOPLE.CHECK_MS
    return false
  end
  info(string.format("walking: the people of %s: %d built (%s), config rows %s, %d NPC entries (%d with a model)%s; groups: %s",
    m, wanted, built and "served" or "none built: the map waits for the walker or has no spots", tostring(r.config_rows),
    r.n or 0, r.with_model or 0, check.read and ", after the read again" or "", walk_people_groups(s, check.map_id, r)))
  return true
end

local function walking_frame(s, mgr, this)
  local status, map = field(mgr, "SceneState"), field(mgr, "SceneMap")
  if status == K.MAP_JUMP_PENDING and type(map) == "number" and map ~= 0 and map ~= run.map_id then
    local name = walk_map_name(s, map)
    if name then
      run.map_id = map
      run.door_to, run.door_at = name, now()
      run.people_check = { map_id = map, up_at = run.door_at + K.DOOR_PEOPLE_PROBE_MS, next_at = run.door_at + K.DOOR_PEOPLE_PROBE_MS }
      info(string.format("walking: a door to %s", name))
      -- the people of that map and of its neighbours are built now when they were waiting (MenuScene.HeadFor)
      local late = MenuScene.HeadFor(s, name)
      if late then run.late_people = { map = name, bytes = late } end
    elseif not run.away then
      run.away = true
      info(string.format("walking: a map jump to 0x%08X (not one of the walk maps): the walker's place is not kept", map))
    end
  end
  -- A door's arrival or a caption over the walk asked for the field HUD back: once no map jump is pending, the caption
  -- goes (a walk shows no story caption) and rpg_info_window is opened again (the game's own CMND_OPEN_MENU_OBJECT;
  -- an open HUD stays as it is), as retail prog_common does after its screens (IS_CLOSE_MENU_OBJECT, then OPEN).
  if run.hud_fix and status ~= K.MAP_JUMP_PENDING then
    local why = run.hud_fix
    run.hud_fix = nil
    if menu_alive(CAPTION_ID) then
      local okc, closed, whyc = pcall(VRFW.ui.close_menu, CAPTION, false)
      info(string.format("walking: %s closed after %s (%s)", CAPTION, why,
        okc and closed and "done" or tostring(okc and whyc or closed)))
    end
    if not menu_alive(FIELD_HUD_ID) then
      local oko, opened, whyo = pcall(VRFW.ui.open_menu, FIELD_HUD)
      info(string.format("walking: the field HUD (%s) opened again after %s: %s", FIELD_HUD, why,
        oko and opened and "done" or ("refused: " .. tostring(oko and whyo or opened))))
    end
  end
  -- People built while the walker was already on his way: once the map is up, its npc_setting is read again with them
  -- (it may have loaded the empty fallback first); a busy NPC system is asked again at the next frame.
  if run.late_people and status ~= K.MAP_JUMP_PENDING and now() - run.door_at >= s.walk_late_people_ms then
    local late = run.late_people
    local api = VRFW.map_npcs
    local ok, done, why = true, true, nil
    if api and api.reload then ok, done, why = pcall(api.reload, late.bytes) end
    if not (ok and done == false) then
      run.late_people = nil
      info(string.format("walking: the people of %s built on the way, read again on arrival (%s)", late.map,
        not api and "no VRFW.map_npcs" or (ok and done and "done") or tostring(ok and why or done)))
    end
  end
  -- The people of the map a door led to, once it has been up for a while (the NPC manager made those near the walker).
  if run.door_to and status ~= K.MAP_JUMP_PENDING and now() - run.door_at >= K.DOOR_PEOPLE_PROBE_MS then
    info(string.format("walking: the people of %s: %s", run.door_to, npc_entry_counts()))
    -- A door's map is up: the field HUD is looked at once (opened again if anything closed it on the way).
    run.hud_fix = run.hud_fix or ("the door to " .. run.door_to)
    run.door_to = nil
  end
  -- the walk map's people against the engine's parse (the first load after the game starts parses none)
  local check = run.people_check
  if check and not run.late_people and status ~= K.MAP_JUMP_PENDING and now() >= check.next_at then
    local ok, over = pcall(MenuScene.WalkPeopleCheck, s, check)
    if not ok then warn("walking: the people check failed: " .. tostring(over)) end
    if not ok or over then run.people_check = nil end
  end
  if s.walk_relight_ms > 0 and status ~= K.MAP_JUMP_PENDING and now() - (run.lit_at or 0) >= s.walk_relight_ms
      and field(struct("MoveMainState", this), "Entered") == 1 then
    run.lit_at = now()
    local ok, err = pcall(VRFW.call, "MenuScene.LightApply")
    if not ok and not run.light_warned then
      run.light_warned = true
      warn("walking: the light could not be applied again: " .. tostring(err))
    end
  end
  return run.hand_over == true
end

-- The field HUD and the caption while walking (the bus events menu:open / menu:close of Menu.Open / Menu.Close): a
-- caption opening over the walk, or the HUD closing under a caption, asks for the HUD back at the next field frame
-- (walking_frame); any other close of the HUD is only logged (a screen of the walk may own it).
local function walking_now()
  return run.state == "walking" and not run.hand_over
end
VRFW.on("menu:close:post", function(ev)
  if type(ev) ~= "table" or type(ev.args) ~= "table" or not walking_now() then return nil end
  if tonumber(ev.args[1]) ~= FIELD_HUD_ID then return nil end   -- Menu.Close(hash, animate)
  local under = menu_alive(CAPTION_ID)
  info(string.format("walking: the field HUD (%s) closed%s", FIELD_HUD, under and (" under " .. CAPTION) or ""))
  if under then run.hud_fix = run.hud_fix or CAPTION end
  return nil
end)
VRFW.on("menu:open", function(ev)
  if type(ev) ~= "table" or type(ev.args) ~= "table" or not walking_now() then return nil end
  local okh, h = pcall(VRFW.memory.read, "u32", ev.args[2])   -- Menu.Open(controller, hash_ptr, param)
  if okh and h == CAPTION_ID then
    run.hud_fix = run.hud_fix or CAPTION
    info(string.format("walking: %s opened over the walk: it goes, the field HUD comes back", CAPTION))
  end
  return nil
end)

local function on_field_frame(ev)
  if run.state == "resuming" then
    pcall(VRFW.state.set, K.RESUME_KEY, 0)
    run.hand_over, run.lit_at = false, 0
    set_state("walking", string.format("the field state is back over the kept map after %d ms (%d title frame(s), %s): no reset",
      math.floor(now() - run.resume.at), run.resume.frames, tostring(run.resume.machine_seen)))
    return nil
  end
  if run.state ~= "loading" and run.state ~= "walking" then
    arm(false)
    return nil
  end
  local s = scene()
  if not s then
    arm(false)
    return nil
  end
  run.calls = run.calls + 1
  local this, machine = ev.args[1], ev.args[2]
  local age = now() - run.since
  -- timeout_seconds counts from the field state's first frame: before it the game is still loading the map's files (on
  -- a busy PC that alone took 10 s, 2026-12-19, and the scene failed for the session on the field's very first frame)
  if run.state == "loading" and run.field_at == nil then run.field_at = now() end
  local mgr = struct("ReserveManager", global("menu_scene_reserve_manager"))
  if run.state == "walking" then
    if not walking_frame(s, mgr, this) then return nil end
    return MenuScene.HandOverNow(s, machine, "asked while walking")
  end
  local status, map = field(mgr, "SceneState"), field(mgr, "SceneMap")
  local entered = field(struct("MoveMainState", this), "Entered")
  local seen = string.format("map jump status %s, map 0x%08X, field entered %s", tostring(status), tonumber(map) or 0, tostring(entered))
  if seen ~= run.last then
    run.last = seen
    info(string.format("field state frame %d (%d ms after loading): %s", run.calls, math.floor(age), seen))
  end
  local other_map = type(map) == "number" and map ~= 0 and map ~= (run.map_id or s.map_id)
  if status == nil or status == K.MAP_JUMP_PENDING or other_map or entered ~= 1 then
    if (run.settle or 0) >= 1 then state_news() end   -- the map is no longer up
    run.settle = 0
    if now() - run.field_at > s.timeout_ms then
      back_to_title(string.format("the map %s was not up within %d ms of the field's first frame (%d ms after loading; %s)",
        s.map, s.timeout_ms, math.floor(age), seen))
    end
    return nil
  end
  run.settle = run.settle + 1
  local t = now()
  local settle_ms = s.settle_frames * 1000 / 60
  local people = run.placed > 0 or s.people == "map"
  if run.settle == 1 then
    state_news()   -- the map is up (MenuScene.State's 6th value)
    run.up_at = t
    if spawn_radius_early then spawn_radius_early(s) end
    MenuScene.PitchSet(s)
    MenuScene.CameraStart(s)
    info(string.format("map %s up (frame %d, %d ms after loading): %s (%d people); npc_setting read: %s",
      s.map, run.calls, math.floor(age), people and string.format("settle %d..%d ms: until the field's NPC update is done + %d ms",
        math.floor(s.people_min_seconds * 1000), math.floor(s.people_seconds * 1000), math.floor(s.people_quiet_seconds * 1000))
        or string.format("settle %d ms", math.floor(settle_ms)), run.placed, npc_open(s)))
  end
  local up = t - run.up_at
  if not people then
    if up < settle_ms then return nil end
  else
    local min_ms = math.max(settle_ms, s.people_min_seconds * 1000)
    local ready = run.npcs_ready_at and t - run.npcs_ready_at >= s.people_quiet_seconds * 1000
    if up < s.people_seconds * 1000 and (up < min_ms or not ready) then return nil end
  end
  if s.walk then
    run.hand_over, run.away, run.lit_at, run.door_to, run.late_people = false, false, 0, nil, nil
    run.map_id = run.map_id or s.map_id
    run.people_check = people and { map_id = run.map_id, up_at = now(), next_at = now() + WALK_PEOPLE.CHECK_MS } or nil
    set_state("walking", string.format("the map %s is up after %d ms: the field stays, the walker walks", s.map, math.floor(now() - run.up_at)))
    cover_release("walking: the field is the scene")
    if people then info(string.format("walking: the people of the map the walker arrives on: %s", npc_entry_counts())) end
    return nil
  end
  return MenuScene.HandOverNow(s, machine, nil)
end

-- The scene's `pitch` on its stadium map, once when the map is up (docs/framework/menu-scene.md «The pitch»): the
-- match's own field setup (Field.VisualSetup) with a match start's arguments. full = (0, 0, 1), what the game passes for
-- an 11-a-side match: line1 and goal1 / goal2 shown, line2 and goal3 / goal4 hidden, goal5..goal12 hidden; small =
-- (0, 1, 0), what a small match passes. The setup writes its small-match byte into [Field.VisualState] + 0x579 without a
-- check, so it runs only while that global holds its object (made at game start, kept for the session).
function MenuScene.PitchSet(s)
  if s.pitch ~= "full" and s.pitch ~= "small" then return end
  local at = Memory.global_addr("menu_scene_field_visual_state")
  local state = at and Memory.read_pointer(at)
  if not state or state == 0 then
    warn(string.format("%s: pitch %s not set on %s: Field.VisualState holds no object", s.key, s.pitch, s.map))
    return
  end
  local small = s.pitch == "small" and 1 or 0
  local ok, err = pcall(VRFW.call, "MenuScene.PitchSetup", 0, small, 1 - small)
  if ok then
    info(string.format("%s: pitch %s set on %s (%s shown, the other lines and goals hidden)", s.key, s.pitch, s.map,
      small == 1 and "line2, goal3 / goal4" or "line1, goal1 / goal2"))
  else
    warn(string.format("%s: pitch %s not set on %s: %s", s.key, s.pitch, s.map, tostring(err)))
  end
end

-- A root menu over the scene opens as the title's top menu (title_main, MenuScene.RootPending), never through the rpg
-- scene's MenuState (rpg state 8): MenuState::Enter (0x141EA20) builds `SceneMenu` and pauses the field (the rpg scene's
-- byte +0x1004), so the kept map is not drawn under it (loader.log 2026-11-25 14:44: «Game modes» on a flat grey screen);
-- TitleMenuState (25) builds `SceneTitle`, under which the map is drawn and its people move, as under the main menu.
-- Its team photo is the scene's actor list from the hand-over on (MenuScene.Actors while switching): the root menu's
-- actor service makes the team at the menu's OnInit, before its first frame (owner 2026-12-03: the team as early as
-- possible, under the black).
local function pend_root_menu(s, rm)
  run.root_menu, run.root_pending = rm, rm.menu
  run.photo = (rm.photo ~= "" and s.photos and s.photos[rm.photo]) and rm.photo or nil
  Photo.prepare(s, rm)
  actors_news()
end

-- The hand-over: the rpg state machine goes on to the title state over the loaded map (nothing is unloaded); when the
-- scene was loaded for a root menu (MenuScene.RootEnter) the title opens that menu as its top menu.
function MenuScene.HandOverNow(s, machine, why)
  local m = struct("RpgMachine", machine)
  local before = field(m, "NextState")
  local rm = root_entry and root_entry.key == s.key and root_entry.rm or nil
  root_entry = nil
  if not write(m, "NextState", K.RPG_STATE_TITLE) then
    back_to_title("the rpg state machine is not writable")
    return nil
  end
  if rm then
    if selected[s.menu] == s.key and by_menu[s.menu] ~= s.key then selected[s.menu] = nil end
    pend_root_menu(s, rm)
  end
  local play_mode = s.title_play_mode
  local mode, wrote = write_play_mode(play_mode)
  local nps = write_no_press_start()
  arm(false)
  run.switches = run.switches + 1
  -- a walkable scene's Back walks on over this map (MenuScene.Resume): the same machine, the field's play mode again
  run.machine, run.field_play_mode = machine, mode
  local people = run.placed > 0 or s.people == "map"
  info(string.format("hand-over%s after %d ms and %d field update(s) with the map up: NPC update %s%s; npc_setting read: %s",
    why and (" (" .. why .. ")") or "", math.floor(now() - run.up_at), run.settle,
    run.npcs_ready_at and string.format("done %d ms after the map was up (%s)", math.floor(run.npcs_ready_at - run.up_at), tostring(run.npcs_info))
      or (run.npcs_asked_at and "asked, not done" or "not asked"),
    (not why and now() - run.up_at >= s.people_seconds * 1000 and people) and " (the people_seconds limit)" or "", npc_open(s)))
  set_state("switching", string.format("field state -> %s (next state was %s), map kept; play mode %s -> %s, no press-start %s [%d]",
    "title state " .. K.RPG_STATE_TITLE .. (rm and (", its top menu " .. rm.menu) or ""), tostring(before), tostring(mode), wrote and tostring(play_mode) or "kept", tostring(nps), run.switches))
  return { skip = true, ret = 1 }
end

local function u32le(v)
  v = Id.unsigned(v)
  return string.char(v % 256, math.floor(v / 256) % 256, math.floor(v / 65536) % 256, math.floor(v / 16777216) % 256)
end

local function unhex(h)
  return (h:gsub("%x%x", function(x) return string.char(tonumber(x, 16)) end))
end

-- CMND_VRFW_MENU_SCENE_DRESS(key, kit, emblem, logos) -> 1 | 0, why: scene `key` is painted for this team from its next
-- entry on (kit: a uniform_config nameId, emblem: an emblem id, 0 = the crest of the team that wears the kit, logos: the
-- pictures of the `logo` rows, names of the emblem folder with commas between); kit 0 = the active team again.
function MenuScene.Dress(key, kit, emblem, logos)
  local s = by_key[tostring(key or "")]
  if not s then return 0, "unknown scene" end
  if not s.paint then return 0, "the scene has no paint_atlas" end
  kit = Id.unsigned(tonumber(kit) or 0)
  s.paint.dress = kit ~= 0 and { kit = kit, emblem = Id.unsigned(tonumber(emblem) or 0),
    logos = tostring(logos or "") } or nil
  return 1
end

-- The logos (names with commas between) laid over the atlas `paint_team` just served: the k-th rectangle of the logo rows
-- shows the k-th logo, the list again from its start when it is shorter. One pass over the served copy for each logo; one that
-- fails is a warning and leaves its rectangles as the map draws them.
local function paint_logos(s, kit, logos)
  local names, p = {}, s.paint
  for name in logos:gmatch("[^,]+") do names[#names + 1] = name end
  for i, name in ipairs(names) do
    local rows = {}
    for k = i, #p.logo_rows, #names do rows[#rows + 1] = p.logo_rows[k] end
    if #rows > 0 then
      local ok, n, why = pcall(VRFW.files.serve_team_paint, p.key, p.key, rows, p.tolerance, p.reference, kit, name)
      if not ok or n == nil then
        warn(string.format("team paint %s: logo %s not painted: %s", s.key, name, tostring(ok and why or n)))
      end
    end
  end
end

-- the scene's atlas painted in kit `kit` (a uniform_config nameId; the scene's own team comes first, MenuScene.Dress),
-- with its team's crest, and served for this run; kit 0 = the game's atlas
local function paint_team(s, kit)
  local p = s.paint
  if not p or #p.rows == 0 then return end
  local emblem, logos = 0, ""
  if p.dress then kit, emblem, logos = p.dress.kit, p.dress.emblem, p.dress.logos end
  if emblem == 0 then emblem = VRFW.catalogue.uniform_crest(kit) end
  if kit == 0 then
    if p.on then pcall(VRFW.files.redirect, p.filter, nil) p.on = false end
    info(string.format("team paint %s: no team kit, the game's atlas", s.key))
    return
  end
  if p.kit ~= kit or p.emblem ~= emblem or p.logos ~= logos then
    local started_ms = VRFW.now_ms()
    local ok, n, why = pcall(VRFW.files.serve_team_paint, p.key, p.atlas, p.rows, p.tolerance, p.reference, kit,
      VRFW.catalogue.emblem_key(emblem) or "")
    if not ok or n == nil then
      warn(string.format("team paint %s: kit 0x%08X not painted (%s): the game's atlas", s.key, kit, tostring(ok and why or n)))
      if p.on then pcall(VRFW.files.redirect, p.filter, nil) p.on = false end
      return
    end
    paint_logos(s, kit, logos)
    p.kit, p.emblem, p.logos = kit, emblem, logos
    info(string.format("team paint %s: %s painted for kit 0x%08X, %d pixels, %.0f ms", s.key, p.atlas, kit, n, VRFW.now_ms() - started_ms))
  end
  local ok, done, why = pcall(scene_redirect, s, p.filter, p.key)
  p.on = ok and done ~= false
  info(string.format("team paint %s: %s -> %s (%s)", s.key, p.filter, p.key, tostring(ok and (done ~= false or why) or done)))
end

local function clear_redirect(s)
  for _, m in ipairs(people_maps(s)) do
    local f = m .. "_npc_setting"
    if redirected[f] then
      redirected[f] = nil
      local ok, why = pcall(VRFW.files.redirect, f, nil)
      info(string.format("people: %s: the game's npc_setting again (%s)", m, tostring(ok and why == nil or why)))
    end
  end
end

-- A walkable scene's maps while it runs: every door to a map outside walk_maps turned back to its way-back point, and
-- the [[VRFW.MenuSceneEmptied]] / [[VRFW.MenuSceneSettled]] / [[VRFW.MenuSceneEdited]] data tables served (the people's
-- npc_settings are served by the people). The tables depend only on the declarations and the game files.

-- The map folder of every map that has a layout table (data/common/map/<kind>/<map>/config/<map>_layout): one glob over
-- the game's keys for every map, not one per map (a mod's room can live under map/s/)
local map_folders
local function map_folder(m)
  if not map_folders then
    map_folders = {}
    local suffix = VRFW.table_files.key("_layout")
    local found = VRFW.table.keys(VRFW.table_files.key("data/common/map/*/*/config/*_layout"))
    for _, k in ipairs(type(found) == "table" and found or {}) do
      if k:sub(-#suffix) == suffix then
        local folder, map, file = k:sub(1, -#suffix - 1):match("^(data/common/map/[^/]+/)([^/]+)/config/([^/]+)$")
        if folder and map == file and not map_folders[map] then map_folders[map] = folder end
      end
    end
  end
  return map_folders[m] or "data/common/map/w/"
end

-- Every walk table of a scene as the jobs of one serve batch (VRFW.files.serve_batch_start: made and served on a
-- background thread, kept between starts while the jobs and the game files they read are unchanged), with what each
-- job's table is for: { jobs = { { kind, key, ... } }, uses = { { filter, key, label, describe(answer), fallback = the
-- map whose people's fallback it is, not redirected } }, notes = { failures } }. Planning reads no game file.
local function walk_jobs(s)
  local jobs, uses, notes = {}, {}, {}
  local function add(job, filter, label, describe, fallback)
    jobs[#jobs + 1] = job
    uses[#uses + 1] = { filter = filter, key = job.key, label = label, describe = describe, fallback = fallback }
  end
  local open = {}
  for m in pairs(s.walk_maps) do open[#open + 1] = m end
  table.sort(open)
  for _, m in ipairs(open) do
    local folder = map_folder(m)
    local dir = folder .. m .. "/config/" .. m
    add({ kind = "doors", key = VRFW.table_files.key(folder .. m .. "/config/vrfw_menu_scene_doors_of_" .. m),
        funcpt = VRFW.table_files.key(dir .. "_funcpt"), layout = VRFW.table_files.key(dir .. "_layout"), map = m, open = open },
      VRFW.table_files.key(m .. "_funcpt"), m .. " doors",
      function(r) return string.format("%s: %d door(s) turned back, %d left", m, r.turned or 0, r.left or 0) end)
  end
  -- each table once: emptied ([[VRFW.MenuSceneEmptied]]), settled ([[VRFW.MenuSceneSettled]]) or both (settled first,
  -- then emptied but for its kept lists)
  local tables, order = {}, {}
  local function table_of(m, f)
    local k = m .. "/" .. f
    if not tables[k] then
      tables[k] = { map = m, file = f }
      order[#order + 1] = k
    end
    return tables[k]
  end
  for _, row in ipairs(s.emptied) do
    for _, m in ipairs(maps_of_row(s, row)) do
      for _, f in ipairs(row.files) do table_of(m, f).keep = row.keep end
    end
  end
  for _, row in ipairs(s.settled) do
    for _, m in ipairs(maps_of_row(s, row)) do
      for _, f in ipairs(row.files) do table_of(m, f).rule = row.rule end
    end
  end
  for _, m in ipairs(people_maps(s)) do
    local k = m .. "/npc_setting"
    if tables[k] then tables[k].people_map = true end
  end
  for _, k in ipairs(order) do
    local t = tables[k]
    local m, f = t.map, t.file
    -- a people map's npc_setting is the people's: its emptied copy is only the fallback a map waiting for its people
    -- shows (MenuScene.HeadFor); the scene's own map with scene actors keeps the game's
    local fallback = f == "npc_setting" and s.people_block and t.people_map and m or nil
    if fallback or not (f == "npc_setting" and m == s.map) then
      -- the version the game reads; the filter is its whole file name (never the trigger's script <…>.lua.bin)
      local base = VRFW.files.game_file(VRFW.table_files.key("data/common/gamedata/map/" .. m .. "/" .. m .. "_" .. f))
      local filter = base and base:match("[^/]+$")
      if filter then
        local key = VRFW.table_files.key("data/common/gamedata/map/" .. m .. "/vrfw_menu_scene_" .. f .. "_of_" .. m)
        if t.rule then
          add({ kind = "settled", key = key, base = base, rule = t.rule, empty = t.keep }, filter, filter, function(r)
            return string.format("%s settled: %d condition(s) true, %d false, %d left to the game, %d row(s) dropped%s",
              filter, r.true_count or 0, r.false_count or 0, r.open_count or 0, r.dropped or 0, t.keep and ", then emptied" or "")
          end)
        else
          add({ kind = "emptied", key = key, base = base, keep = t.keep }, filter, filter, function(r)
            return string.format("%s emptied, %d row(s)%s", filter, r.rows or 0, fallback and " (the fallback while its people wait)" or "")
          end, fallback)
        end
      end
    end
  end
  -- the [[VRFW.MenuSceneEdited]] tables (any game table: the story map's places, a menu's layers)
  for i, row in ipairs(s.edited) do
    local base = VRFW.files.game_file(VRFW.table_files.key(row.file))
    local filter = base and base:match("[^/]+$")
    if not filter then
      notes[#notes + 1] = string.format("%s: not a game file", row.file)
    else
      local name = row.file:match("([^/]+)$")
      local key = VRFW.table_files.key(row.file:gsub("[^/]+$", "") .. "vrfw_menu_scene_" .. name .. "_of_" .. s.key:gsub("%.", "_"))
      add({ kind = "edited", key = key, base = base, edits = row.rows, rule = row.rule }, filter,
        string.format("edited table %d (%s)", i, filter), function(r)
          return string.format("%s edited: %d row(s) changed, %d edit(s) matched nothing%s", filter, r.rows or 0, r.unmatched or 0,
            row.rule and string.format(", conditions %d true, %d false, %d left to the game", r.true_count or 0, r.false_count or 0, r.open_count or 0) or "")
        end)
    end
  end
  return { jobs = jobs, uses = uses, notes = notes }
end

-- The serve batch of a walkable scene's walk tables.
local function walk_batch(s)
  return "menu_scene.walk." .. s.key
end

-- A walkable scene's walk tables planned and their batch started (a cold build of the tables took 3.7 s of the
-- scripts' load in Lua, loader.log 2026-12-04 09:06:19, and was redone after every install: its kept copy was keyed by
-- every mod file); the plan is kept on the scene until its first walk asks the batch for its answer.
local function start_walk_batch(s)
  local t0 = now()
  local plan = walk_jobs(s)
  local ok, started, why = pcall(VRFW.files.serve_batch_start, walk_batch(s), plan.jobs)
  if not (ok and started) then
    warn(string.format("walkable scene %s: walk tables not started (%s)", s.key, tostring(ok and why or started)))
  end
  info(string.format("walkable scene %s: %d walk table(s) planned in %d ms, made on a background thread", s.key, #plan.jobs,
    math.floor(now() - t0)))
  return plan
end

-- At script load: every walkable scene's walk tables started (the first walk waits only for what is not made yet).
local function prepare_walk_files()
  for _, s in ipairs(scenes) do
    if s.walk then s.walk_plan = start_walk_batch(s) end
  end
end

local function walk_files(s)
  -- built once per session, redirected again after
  if s.walk_kept then
    local t0, n = now(), 0
    for _, f in ipairs(s.walk_kept) do
      local ok, done = pcall(scene_redirect, s, f.filter, f.key)
      if ok and done ~= false then
        n = n + 1
        s.files[#s.files + 1] = { filter = f.filter, key = f.key, hex = "", on = true, walk = true }
      end
    end
    info(string.format("walkable scene %s: %d map file(s) of this session redirected again in %d ms (built at the first walk)",
      s.key, n, math.floor(now() - t0)))
    return
  end
  local t_walk = now()
  -- started at script load (prepare_walk_files), else here
  local plan = s.walk_plan or start_walk_batch(s)
  s.walk_plan = nil
  local served, kept = {}, {}
  local function on(filter, key, what)
    local ok, done, why = pcall(scene_redirect, s, filter, key)
    if ok and done ~= false then
      kept[#kept + 1] = { filter = filter, key = key }
      local have = false
      for _, f in ipairs(s.files) do have = have or (f.walk and f.filter == filter) end
      if not have then s.files[#s.files + 1] = { filter = filter, key = key, hex = "", on = true, walk = true } end
    end
    served[#served + 1] = string.format("%s (%s)", what, tostring(ok and (done ~= false or why) or done))
  end
  s.npc_fallback = {}
  local ok, report, why = pcall(VRFW.files.serve_batch, walk_batch(s))
  local made
  if ok and type(report) == "table" then
    made = string.format("tables %s in %d ms", report.kept and "read from the start cache" or "built", math.floor(report.ms or 0))
    for i, u in ipairs(plan.uses) do
      local r = report.results[i] or { why = "no answer" }
      if r.why then
        served[#served + 1] = string.format("%s: %s", u.label, r.why)
      elseif r.served then
        local what = u.describe(r)
        if u.fallback then
          s.npc_fallback[u.fallback] = { filter = u.filter, key = u.key }
          served[#served + 1] = what
        else
          on(u.filter, u.key, what)
        end
      end
    end
  else
    made = string.format("tables not made: %s", tostring(ok and why or report))
  end
  for _, n in ipairs(plan.notes) do served[#served + 1] = n end
  s.walk_kept = kept
  info(string.format("walkable scene %s (%d ms, %s): %s", s.key, math.floor(now() - t_walk), made,
    #served > 0 and table.concat(served, "; ") or "no map file changed"))
end

-- [[VRFW.MenuSceneMapMeshes]] and [[VRFW.MenuSceneProps]]: copies of game files the scene edits at run time
-- (docs/framework/menu-scene.md, «Map meshes kept», «A scene's own light»), served under the edited file's folder +
-- the scene's own folder, and every filter of the scene redirected to them from the request to the reset
local function own_key(scene_key, path)
  local dir, name = string.match(path, "^(.*)/([^/]+)$")
  return dir and (dir .. "/" .. scene_key .. "/" .. name)
end

local function built_on(s, filter, key, what)
  if string.find(string.lower(key), string.lower(filter), 1, true) then
    warn(string.format("scene %s: %s: the key %s contains the filter %s: not redirected", s.key, what, key, filter))
    return
  end
  local ok, done, why = pcall(scene_redirect, s, filter, key)
  if ok and done ~= false then
    s.built[#s.built + 1] = filter
  else
    warn(string.format("scene %s: %s: %s -> %s not redirected (%s)", s.key, what, filter, key, tostring(ok and why or done)))
  end
end

local function built_files_on(s)
  s.built = {}
  if #s.map_meshes == 0 and #s.props == 0 then return end
  local t0, models, kept, emptied, failed = now(), 0, 0, 0, {}
  for _, row in ipairs(s.map_meshes) do
    for _, m in ipairs(scene_models(s.key, row.models)) do
      local ok, k, e, why = pcall(VRFW.files.serve_map_meshes, m.key, m.base, row.keep)
      if ok and k then
        models, kept, emptied = models + 1, kept + k, emptied + e
        for _, ext in ipairs(K.MODEL_FILES) do built_on(s, m.filter .. ext, m.key .. ext, m.base) end
      else
        failed[#failed + 1] = string.format("%s (%s)", m.base, tostring(ok and why or k))
      end
    end
  end
  for _, row in ipairs(s.props) do
    local key = own_key(s.key, row.base)
    local ok, n, why = pcall(VRFW.files.serve_props, key, row.base, row.params)
    if ok and n then
      built_on(s, row.filter, key, row.base)
      info(string.format("scene %s: %s served as %s, %d parameter(s) set, for %s", s.key, row.base, key, n, row.filter))
    else
      failed[#failed + 1] = string.format("%s (%s)", row.base, tostring(ok and why or n))
    end
  end
  info(string.format("scene %s: %d map model(s) served with %d mesh(es) kept, %d emptied (%d ms)", s.key, models, kept, emptied,
    math.floor(now() - t0)))
  if #failed > 0 then warn(string.format("scene %s: not served: %s", s.key, table.concat(failed, "; "))) end
end

-- [[VRFW.MenuSceneEmptied]] of a scene that is not walkable: the tables of the map this load shows (its own map, or the
-- home stadium of map_from) served emptied from the request to the reset, every load (the map may change between
-- loads). The npc_setting of a scene with actors is always one of them: the map's own people (the story's players on a
-- retail stadium, owner 2026-11-27) stay out. With people as map NPCs the npc_setting is the people's and stays out.
function MenuScene.OwnMapTablesOn(s)
  local actors = s.people_as == "actors"
  if s.walk or (#s.emptied == 0 and not actors) then return end
  local done, failed = {}, {}
  local rows = { table.unpack(s.emptied) }
  if actors then rows[#rows + 1] = { files = { "npc_setting" }, keep = {} } end
  for _, row in ipairs(rows) do
    for _, f in ipairs(row.files) do
      if f == "npc_setting" and not actors and next(s.spots) ~= nil then
        failed[#failed + 1] = "npc_setting: the people's (people_as npc)"
      else
        local base = VRFW.files.game_file(VRFW.table_files.key("data/common/gamedata/map/" .. s.map .. "/" .. s.map .. "_" .. f))
        local filter = base and base:match("[^/]+$")
        if not filter then
          -- a map without this table already holds none of its rows (a stadium with no npc_setting makes no people):
          -- nothing to serve, and the scene's ask is met
          done[#done + 1] = string.format("%s: none on this map, already empty", f)
        else
          local key = VRFW.table_files.key("data/common/gamedata/map/" .. s.map .. "/vrfw_menu_scene_" .. f .. "_of_" .. s.map)
          local ok, rows, why = pcall(VRFW.files.serve_emptied, key, base, row.keep)
          if ok and rows ~= nil then
            built_on(s, filter, key, base)
            done[#done + 1] = string.format("%s emptied, %d row(s)", filter, rows)
          else
            failed[#failed + 1] = string.format("%s: %s", filter, tostring(ok and why or rows))
          end
        end
      end
    end
  end
  info(string.format("scene %s: map %s: %s", s.key, s.map, #done > 0 and table.concat(done, "; ") or "no table emptied"))
  if #failed > 0 then warn(string.format("scene %s: not emptied: %s", s.key, table.concat(failed, "; "))) end
end

function MenuScene.FilesOn(s)
  if not s then return end
  built_files_on(s)
  MenuScene.OwnMapTablesOn(s)
  for _, f in ipairs(s.files) do
    if f.hex ~= "" and not f.served then
      local oks, done_s, why_s = pcall(VRFW.files.serve, f.key, unhex(f.hex))
      f.served = oks and done_s ~= false
      info(string.format("file %s served from its declaration, %d bytes (%s)", f.key, math.floor(#f.hex / 2), tostring(oks and (done_s ~= false or why_s) or done_s)))
    end
    local ok, done, why = pcall(scene_redirect, s, f.filter, f.key)
    f.on = ok and done ~= false
    info(string.format("file %s -> %s (%s)", f.filter, f.key, tostring(ok and (done ~= false or why) or done)))
  end
  if s.walk then walk_files(s) end
end

function MenuScene.FilesOff(s, why)
  if not s then return end
  local p = s.paint
  if p and p.on then
    p.on = false
    pcall(VRFW.files.redirect, p.filter, nil)
    info(string.format("team paint %s: the game's atlas again (%s)", p.filter, tostring(why)))
  end
  for _, filter in ipairs(s.built or {}) do pcall(VRFW.files.redirect, filter, nil) end
  if s.built and #s.built > 0 then info(string.format("scene %s: %d built file(s): the game's again (%s)", s.key, #s.built, tostring(why))) end
  s.built = {}
  local kept = {}
  for _, f in ipairs(s.files) do
    if f.on then
      f.on = false
      pcall(VRFW.files.redirect, f.filter, nil)
      info(string.format("file %s: the game's again (%s)", f.filter, tostring(why)))
    end
    if not f.walk then kept[#kept + 1] = f end
  end
  s.files = kept
end

-- The clip names of motion set `set`'s NPC pack (a list), false when it has no pack: VRFW.files.game_names, the pack's
-- tables and name tables only, not its animation data. The no-pack note is written once per set.
local function pack_clips(s, set)
  local path = string.format("data/common/chr/%s/%s_%s.g4pk", set, set, s.people_pack)
  local ok, found, why = pcall(VRFW.files.game_names, path)
  if not ok or type(found) ~= "table" then
    info(string.format("people: %s: motion set %s has no NPC pack %s (%s)", s.key, set, s.people_pack, tostring(ok and why or found)))
    return false
  end
  return found
end

-- The clips motion set `set`'s NPC pack holds ({ [clip hash] = true }), nil = no NPC pack: from the scene's kept pack
-- table (s.pack_table, npc_pack_table), else the pack itself, read once per session (a set the table does not hold yet).
local function clips_of(s, set)
  if not set then return nil end
  local have = s.clip_sets[set]
  if have ~= nil then return have or nil end
  local found = s.pack_table and s.pack_table[set]
  if found == nil then found = pack_clips(s, set) end
  if found == false then
    s.clip_sets[set] = false
    return nil
  end
  have = {}
  for _, n in ipairs(found) do have[D.id_of(n)] = true end
  s.clip_sets[set] = next(have) and have or false
  return s.clip_sets[set] or nil
end

-- The NPC pack table of a scene, kept between starts (VRFW.derived, rebuilt when the game files, the mods or the pack
-- name change): motion set -> the clip names its pack holds (false: no pack). A bank scene builds it for every character
-- of the club's bank when it was built (`sets`); a set it does not hold (a player signed later) is read live once per
-- session by clips_of. An actor scene (`by_sets`) keeps one entry per motion set (actor_pack_table).
local function actor_pack_table(s, sets)
  s.pack_table = s.pack_table or {}
  local t0, read, kept = now(), 0, 0
  for _, set in ipairs(sets) do
    if s.pack_table[set] == nil then
      local ok, found = pcall(VRFW.derived, "menu_scene.actor_packs." .. s.key .. "." .. set, { s.people_pack }, function()
        read = read + 1
        return pack_clips(s, set)
      end)
      -- not kept: clips_of reads the pack live once this session
      if ok and (type(found) == "table" or found == false) then
        s.pack_table[set] = found
        kept = kept + 1
      else
        info(string.format("people: %s: motion set %s: pack entry not kept (%s)", s.key, set, tostring(found)))
      end
    end
  end
  if kept > 0 then
    info(string.format("people: %s: NPC pack entries of %d motion set(s) ready in %d ms (%d pack(s) read, the rest kept)",
      s.key, kept, math.floor(now() - t0), read))
  end
end

-- An actor scene's entries are kept one per motion set (a motion set is a body type, c000101: few of them), so a new
-- team reads only the sets no start read before; until 2026-12-03 the members' set list was part of one table's key,
-- so every team with another mix of sets read all its packs again on the game thread (`derived
-- menu_scene.actor_packs.VictoryRoadDeluxe 99.8 ms`, loader.log 2026-12-03 21:01:27).
local function npc_pack_table(s, sets, by_sets)
  if by_sets then return actor_pack_table(s, sets) end
  if s.pack_table then return end
  local t0 = now()
  local ok, t = pcall(VRFW.derived, "menu_scene.npc_packs." .. s.key, { s.people_pack }, function()
    local out = {}
    for _, set in ipairs(sets) do
      if out[set] == nil then out[set] = pack_clips(s, set) end
    end
    return out
  end)
  s.pack_table = ok and type(t) == "table" and t or {}
  local n = 0
  for _ in pairs(s.pack_table) do n = n + 1 end
  info(string.format("people: %s: NPC pack table of %d motion set(s) ready in %d ms%s", s.key, n, math.floor(now() - t0),
    ok and "" or (" (not kept: " .. tostring(t) .. ")")))
end


-- The clips a member whose NPC pack holds `have` plays on `spot`: his idle (the first of the spot's clips he holds)
-- and, for a spot that copies a retail block, one clip per motion row: the row's retail clip when he holds it, else the
-- first he holds of the spot kind's move list (a moving act) or stand list, else (a standing row) his idle. Nil when
-- he cannot take the spot (no idle, or a row with none of its clips: a walker without a walk would slide).
local function spot_clips(s, spot, have)
  local idle
  for _, c in ipairs(spot.clips) do
    if have[c] then idle = c break end
  end
  if #spot.motions == 0 then return idle, nil end
  local kind = s.kinds[spot.pose or ""] or {}
  local function first(list)
    for _, c in ipairs(list or {}) do
      if have[c] then return c end
    end
    return nil
  end
  local rows = {}
  for k, m in ipairs(spot.motions) do
    local moving = kind.move_acts and kind.move_acts[m.act]
    local c = have[m.clip] and m.clip or first(moving and kind.move or kind.stand) or (not moving and idle) or nil
    if not c then return nil, nil end
    rows[k] = c
  end
  return idle or rows[1], rows
end

-- Whether a team role is a staff slot's (a manager or the coach), whoever sits there.
local function staff_role(role)
  return role == "manager" or role == "coach"
end

-- The kit kind a scene actor's uniform is made in: the staff slot's role (its kit flag makes the game dress him as
-- that role: his own staff outfit, else the kit's staff outfit), the keeper version, or the outfield one.
local function actor_uniform_kind(p)
  if staff_role(p.role) then return p.role end
  return p.keeper and "keeper" or "field"
end

local function assign_people(s, members, avatar)
  local placed, notes = {}, {}
  local team = {}
  for item in tostring(members or ""):gmatch("[^,]+") do team[#team + 1] = item end
  local avatar_item = tostring(avatar or "")
  local role_spots = { player = {}, manager = {}, coach = {}, guest = {} }
  local avatar_spot
  for _, spot in ipairs(s.spots) do
    if spot.who == "avatar" then
      avatar_spot = spot
    else
      local role = (spot.who == "manager" or spot.who == "coach" or spot.who == "guest") and spot.who or "player"
      role_spots[role][#role_spots[role] + 1] = spot
    end
  end
  local role_cursors, plain_slot = { player = 0, manager = 0, coach = 0, guest = 0 }, avatar_item ~= "" and 1 or 0
  -- own_kit: a guest's uniform (nil = the chara's own look); own_keeper: a guest's uniform kind is the keeper's
  -- captain: the team's captain (his member item ends in K.CAPTAIN_MARK): his kit carries the armband
  local function add_person(item, role, spot, own_kit, own_keeper, captain)
    if not item then return end
    local base, set = item:match("^(%d+):(%w+)$")
    base = tonumber(base)
    local have = set and clips_of(s, set)
    local clip, clips
    if have and spot then clip, clips = spot_clips(s, spot, have) end
    if not spot then
      notes[#notes + 1] = string.format("%s skipped (no %s spot)", item, tostring(role))
    elseif not base or base == 0 or not have or not clip then
      notes[#notes + 1] = string.format("%s skipped (%s)", item, not have and ("motion set " .. tostring(set) .. " has no NPC pack") or "no clip of the spot")
    else
      placed[#placed + 1] = { base = base, set = set, clip = clip, clips = clips, spot = spot, role = role,
        kit = role == "player" or role == "keeper" or own_kit ~= nil, keeper = role == "keeper" or own_keeper == true,
        own_kit = own_kit, captain = captain == true }
    end
  end
  if avatar_item ~= "" then
    add_person(avatar_item, "avatar", avatar_spot)
    avatar_item = ""
  end
  for _, item in ipairs(team) do
    local gbase, gset, gkit, gkeeper, gplace = item:match("^guest:(%d+):(%w+):(%w+):(%w+)(.*)$")
    local at_slot, at_role, at_base, at_set, at_mark = item:match("^spot(%d+):(%a+):(%d+):(%w+):?(%a*)$")
    local src_slot, src_base, src_set, src_kit, src_keeper = item:match("^spot(%d+):src:(%d+):(%w+):(%d+):([01]):%d+$")
    if src_slot then
      -- a source's person (bank_members): his own spot, kit and keeper flag
      local spot = s.spots[tonumber(src_slot)]
      add_person(src_base .. ":" .. src_set, "guest", spot, tonumber(src_kit), src_keeper == "1")
      -- the spot's marker (effects): a source's person carries its effect rows, the team and bank do not
      local last = placed[#placed]
      if last and last.spot == spot then last.marker = spot.marker end
    elseif at_slot then
      -- a person given his own spot (people = "bank": the team near people_team_near, the bank on the others)
      add_person(at_base .. ":" .. at_set, at_role, s.spots[tonumber(at_slot)], nil, nil, at_mark == K.CAPTAIN_MARK)
    elseif gbase then
      role_cursors.guest = role_cursors.guest + 1
      local spot = role_spots.guest[role_cursors.guest]
      local px, pz, pturn = tostring(gplace or ""):match("^@(%-?[%d%.]+),(%-?[%d%.]+),(%-?[%d%.]+)$")
      if spot and px then
        local moved = {}
        for k, v in pairs(spot) do moved[k] = v end
        moved.position = { tonumber(px), spot.position[2], tonumber(pz) }
        moved.rot = tonumber(pturn)
        spot = moved
      end
      add_person(gbase .. ":" .. gset, "guest", spot, tonumber(gkit), gkeeper == "1" or gkeeper == "keeper")
    else
      -- the last field: the captain's mark
      local role, base, set, last = item:match("^(%a+):(%d+):(%w+):?(%w*)$")
      if role == "player" or role == "keeper" or role == "manager" or role == "coach" then
        local group = role == "keeper" and "player" or role
        role_cursors[group] = role_cursors[group] + 1
        add_person(base and (base .. ":" .. set) or item, role, role_spots[group][role_cursors[group]], nil, nil,
          last == K.CAPTAIN_MARK)
      else
        -- Older callers pass untagged members; keep their original slot order.
        plain_slot = plain_slot + 1
        local spot = s.spots[plain_slot]
        add_person(item, spot and ((spot.who == "manager" or spot.who == "coach") and spot.who or "player") or "player", spot)
      end
    end
  end
  return placed, notes
end

-- people = "bank": the club's bank players whose skeleton has an NPC pack, in a new order each local day (the date
-- seeds the shuffle), one per spot up to people_max; a bank smaller than the spots fills fewer spots. The handles of
-- the members are kept in member order for the page on approach.
local bank_handles = {}            -- scene key -> { [base] = { handle, … } } of the last bank members
local bank_sources = {}            -- scene key -> { [slot] = { source, id } } of the last sources' people
local bank_groups = {}             -- scene key -> { [slot] = "team" | "bank" | a source's name } of the last people
local bank_touches = {}            -- scene key -> { { source, id, map_id, x, z } … }: the sources' touch points

-- the PC's local date (never UTC): the people's order changes at the local midnight
local function day_seed()
  local ok, y, m, d = pcall(VRFW.time.local_date)
  if not ok then y, m, d = 0, 0, 0 end
  return (tonumber(y) or 0) * 10000 + (tonumber(m) or 0) * 100 + (tonumber(d) or 0)
end

-- The active team's players of a members text ("player:<base>:<set>[:captain]", "keeper:…"; staff left out), in team
-- order.
local function team_players(members)
  local out = {}
  for item in tostring(members or ""):gmatch("[^,]+") do
    local role, base, set, mark = item:match("^(%a+):(%d+):(%w+):?(%a*)$")
    if (role == "player" or role == "keeper") and tonumber(base) then
      out[#out + 1] = { base = Id.unsigned(tonumber(base)), set = set, captain = mark == K.CAPTAIN_MARK }
    end
  end
  return out
end

-- The spots of the scene's own map in the order the team fills them: nearest people_team_near first (nil = slot order).
local function team_spot_order(s)
  local list = {}
  for slot = 1, #s.spots do
    if s.spots[slot].map == s.map then list[#list + 1] = slot end
  end
  local near = s.people_team_near
  if near then
    local function d2(slot)
      local p = s.spots[slot].position
      return (p[1] - near[1]) ^ 2 + (p[3] - near[2]) ^ 2
    end
    table.sort(list, function(a, b) return d2(a) < d2(b) end)
  end
  return list
end

-- people = "bank": one person per character. The people of the scene's sources ([[VRFW.Menu.ScenePeopleSource]],
-- `sources` = their texts by source) that name a place of their own take the free spot of that map nearest it; the
-- active team's players (members, their NPC pack checked) take the spots nearest people_team_near; the sources' other
-- people take spots of their maps, spread; the club's bank players, in the day's order, take the other spots. A
-- source's person is never one of the team's players. The save's avatar (avatar_base) and the characters in `taken` (another source's people, e.g. a mod's
-- guests) never show twice. With people built at run time a map holds at most people_limit - people_reserve people.
-- The number a "<mod>.<option id>" names: the mod's stored value of that option, else the default its option file
-- declares; nil when neither is a number.
local function option_number(spec)
  local mod, id = tostring(spec or ""):match("^([^.]+)%.(.+)$")
  if not mod then return nil end
  local ok, stored = pcall(VRFW.options.values, mod)
  local v = ok and type(stored) == "table" and tonumber(stored[id]) or nil
  if v then return v end
  local okd, files = pcall(VRFW.files.declarations, "VRFW.Option")
  for _, f in ipairs(okd and type(files) == "table" and files or {}) do
    if f.mod == mod and type(f.data) == "table" and type(f.data.add) == "table" then
      for _, row in ipairs(f.data.add) do
        if row.id == id then return tonumber(row.default) end
      end
    end
  end
  return nil
end

local function bank_members(s, members, avatar_base, taken, sources)
  local ok, cols = pcall(VRFW.character.saved_columns, { "handle", "param" }, { kind = VRFW.character.bank_kind })
  if not ok or type(cols) ~= "table" or type(cols.param) ~= "table" then
    return "", "the bank is not readable: " .. tostring(cols)
  end
  local seen = {}
  if avatar_base and avatar_base ~= 0 then seen[Id.unsigned(avatar_base)] = true end
  for base in pairs(taken or {}) do seen[Id.unsigned(base)] = true end
  local handle_of, sets = {}, {}
  for i, param in ipairs(cols.param) do
    local base = VRFW.character.base_of(param)
    if base then handle_of[Id.unsigned(base)] = handle_of[Id.unsigned(base)] or cols.handle[i] end
    local set = base and VRFW.character.motion_set(base)
    if set then sets[#sets + 1] = set end
  end
  if s.people_block then npc_pack_table(s, sets) end
  -- the spots each map may still fill (people built at run time: the engine's character objects per map)
  local room = {}
  local limit = tonumber(VRFW.files.people_limit)   -- nil: an older framework DLL (no per-map ceiling known)
  local per_map = (s.people_block and limit) and (limit - s.people_reserve) or #s.spots
  -- the player's cap of people per map (people_per_map_option): the placing order keeps the sources' people and the
  -- team within it, the bank fills what is left
  local cap = s.people_per_map_option ~= "" and option_number(s.people_per_map_option) or nil
  if cap and cap > 0 and cap < per_map then
    per_map = math.floor(cap)
    info(string.format("people: %s: at most %d people per map (%s)", s.key, per_map, s.people_per_map_option))
  end
  local n = #s.spots
  if s.people_max > 0 and s.people_max < n then n = s.people_max end
  local parts, handles, used, sourced, group_of = {}, {}, {}, {}, {}
  local function free(slot)
    local sp = s.spots[slot]
    return sp and not used[slot] and (room[sp.map] or per_map) > 0
  end
  local function put(p, slot, item, group)
    used[slot] = true
    group_of[slot] = group
    local m = s.spots[slot].map
    room[m] = (room[m] or per_map) - 1
    seen[Id.unsigned(p.base)] = true
    parts[#parts + 1] = item or string.format("spot%d:player:%.0f:%s%s", slot, Id.unsigned(p.base), p.set,
      p.captain and (":" .. K.CAPTAIN_MARK) or "")
    if p.handle then
      handles[p.base] = handles[p.base] or {}
      table.insert(handles[p.base], p.handle)
    end
  end
  -- A source's person: the first of his cards whose character shows nowhere else (the team's players included).
  local team = team_players(members)
  local team_bases = {}
  for _, p in ipairs(team) do team_bases[p.base] = true end
  local function source_pick(cards)
    for card, keeper in tostring(cards or ""):gmatch("(%d+)(k?)") do
      local base = VRFW.character.base_of(tonumber(card))
      local set = base and VRFW.character.motion_set(base)
      local b = base and Id.unsigned(base)
      if b and not seen[b] and not team_bases[b] and clips_of(s, set) then
        return { base = base, set = set, keeper = keeper == "k" }
      end
    end
    return nil
  end
  -- The free spot of map `m` nearest (x, z), the first in slot order when x is nil: of `role` when it is not empty, or,
  -- with `pose`, a spot of that pose that has no role; nil when none is left there.
  local function nearest_free(m, x, z, role, pose)
    local best, best_d
    for slot = 1, #s.spots do
      local sp = s.spots[slot]
      local fits
      if pose then
        fits = (sp.role or "") == "" and sp.pose == pose
      else
        fits = role == "" or sp.role == role
      end
      if sp.map == m and free(slot) and not sp.moves and fits then
        local d = x and ((sp.position[1] - x) ^ 2 + (sp.position[3] - z) ^ 2) or slot
        if not best or d < best_d then best, best_d = slot, d end
      end
    end
    return best
  end
  -- The most people of source `src` map `m` holds: that share of its people cap (area_share for the maps of an area,
  -- share for the others), no limit without a share.
  local function source_most(src, m)
    local part = tonumber(src.area_share[(s.walk_areas or {})[m] or m]) or src.share
    return part > 0 and math.floor(per_map * part) or math.huge
  end
  local source_notes, source_items, touches, pinned = {}, {}, {}, {}
  for k, src in ipairs(s.sources) do
    local list = {}
    for item in tostring((sources or {})[src.name] or ""):gmatch("[^,]+") do
      local pid, kit, cards, place = item:match("^([^:]+):(%d+):([^@]+)@?(.*)$")
      if pid then
        local pm, px, pz = place:match("^(%w+);(%-?[%d%.]+);(%-?[%d%.]+)$")
        if not pm then pm = place:match("^(%w+)$") end
        if cards == "touch" then
          -- a touch point (a prop, a door): nobody stands there; walking up to it runs the source's talk
          if pm and px then
            touches[#touches + 1] = { source = src.name, id = pid, map_id = D.id_of(pm), x = tonumber(px), z = tonumber(pz) }
          end
        else
          list[#list + 1] = { id = pid, kit = kit, cards = cards, map = pm, x = tonumber(px), z = tonumber(pz) }
        end
      end
    end
    source_items[k] = list
    source_notes[k] = { placed = 0, none = 0, no_spot = 0 }
  end
  bank_touches[s.key] = touches
  local function put_source(k, src, it, pick, slot)
    sourced[slot] = { source = src.name, id = it.id }
    put(pick, slot, string.format("spot%d:src:%.0f:%s:%s:%d:%d", slot, Id.unsigned(pick.base), pick.set, it.kit,
      pick.keeper and 1 or 0, k), src.name)
    source_notes[k].placed = source_notes[k].placed + 1
  end
  -- the sources' people with a map of their own first: each on the free spot of his map nearest his place (the
  -- source's role spots, then its spot_fallback spots), within the source's share of that map
  for k, src in ipairs(s.sources) do
    pinned[k] = {}
    for _, it in ipairs(source_items[k]) do
      if it.map then
        local pick = source_pick(it.cards)
        local placed = pinned[k][it.map] or 0
        local slot = pick and #parts < n and placed < source_most(src, it.map)
          and (nearest_free(it.map, it.x, it.z, src.spot_role)
            or (src.spot_role ~= "" and src.spot_fallback ~= "" and nearest_free(it.map, it.x, it.z, "", src.spot_fallback)))
        if not pick then
          source_notes[k].none = source_notes[k].none + 1
        elseif not slot then
          source_notes[k].no_spot = source_notes[k].no_spot + 1
        else
          pinned[k][it.map] = placed + 1
          put_source(k, src, it, pick, slot)
        end
      end
    end
  end
  -- the team, each on the next spot nearest the club
  local order, next_spot, team_out, team_n = team_spot_order(s), 1, 0, 0
  for _, p in ipairs(team) do
    if clips_of(s, p.set) and not seen[p.base] and #parts < n then
      while next_spot <= #order and not free(order[next_spot]) do next_spot = next_spot + 1 end
      if next_spot > #order then break end
      put({ handle = handle_of[p.base], base = p.base, set = p.set, captain = p.captain }, order[next_spot], nil, "team")
      team_n = team_n + 1
    else
      team_out = team_out + 1
    end
  end
  -- the sources' other people: on the free spot of the map with the lowest share taken (the maps' spots in slot order:
  -- the source's role spots first, then its spot_fallback spots); a source's person is talked to where he stands, so
  -- he never takes a spot that walks a route. With a share, a map holds at most that share of its people cap
  -- (area_share for the maps of an area, share for the others), its people with a map of their own counted.
  for k, src in ipairs(s.sources) do
    local maps = source_maps(s, src)
    local by_map, share, most = {}, {}, {}
    for _, m in ipairs(maps) do
      by_map[m] = {}
      share[m] = pinned[k][m] or 0
      most[m] = source_most(src, m)
    end
    for _, fallback in ipairs({ false, true }) do
      for slot = 1, #s.spots do
        local sp = s.spots[slot]
        local list = by_map[sp.map]
        local fits = src.spot_role == "" or (fallback and src.spot_fallback ~= "" and (sp.role or "") == ""
          and sp.pose == src.spot_fallback) or (not fallback and sp.role == src.spot_role)
        if list and not used[slot] and not sp.moves and fits and (src.spot_role ~= "" or not fallback) then
          list[#list + 1] = slot
        end
      end
    end
    for _, it in ipairs(source_items[k]) do
      if not it.map then
        local pick = source_pick(it.cards)
        local best, best_share
        for _, m in ipairs(maps) do
          local list = by_map[m]
          while list and #list > 0 and not free(list[1]) do table.remove(list, 1) end
          local total = list and math.min(#list + share[m], most[m]) or 0
          if total > share[m] and #list > 0 and (not best or share[m] / total < best_share) then best, best_share = m, share[m] / total end
        end
        if not pick then
          source_notes[k].none = source_notes[k].none + 1
        elseif not best or #parts >= n then
          source_notes[k].no_spot = source_notes[k].no_spot + 1
        else
          share[best] = share[best] + 1
          put_source(k, src, it, pick, table.remove(by_map[best], 1))
        end
      end
    end
  end
  local source_counts = {}
  for k, src in ipairs(s.sources) do
    local c = source_notes[k]
    source_counts[k] = c
    source_notes[k] = string.format("%s: %d placed (%d with no free character, %d with no free spot)", src.name,
      c.placed, c.none, c.no_spot)
  end
  -- the bank: its players with an NPC pack, in the day's order, on the spots left
  local pool, no_pack, twice = {}, 0, 0
  for i, param in ipairs(cols.param) do
    local base = VRFW.character.base_of(param)
    local set = base and VRFW.character.motion_set(base)
    if not set then
      no_pack = no_pack + 1
    elseif seen[Id.unsigned(base)] then
      twice = twice + 1
    else
      seen[Id.unsigned(base)] = true
      pool[#pool + 1] = { handle = cols.handle[i], base = base, set = set }
    end
  end
  -- the day's order: a Fisher-Yates shuffle on a linear congruential sequence seeded by the date
  local x = day_seed() % 2147483647
  if x == 0 then x = 1 end
  for i = #pool, 2, -1 do
    x = (x * 48271) % 2147483647
    local j = x % i + 1
    pool[i], pool[j] = pool[j], pool[i]
  end
  -- a player without an NPC pack is passed over when his turn comes (only the players the spots need are checked)
  local next_bank, bank_n = 1, 0
  for slot = 1, #s.spots do
    if #parts >= n then break end
    while next_bank <= #pool and not clips_of(s, pool[next_bank].set) do
      no_pack, next_bank = no_pack + 1, next_bank + 1
    end
    if next_bank > #pool then break end
    if free(slot) then
      put(pool[next_bank], slot, nil, "bank")
      next_bank, bank_n = next_bank + 1, bank_n + 1
    end
  end
  -- the players after the last one placed were never checked
  local unchecked = #pool - next_bank + 1
  bank_handles[s.key] = handles
  bank_sources[s.key] = sourced
  bank_groups[s.key] = group_of
  -- each group: how many were wanted, how many got a spot, and why none did
  local groups = { string.format("team wanted %d, placed %d%s", #team, team_n, team_n > 0 and "" or
    (#team == 0 and " (no team members read)" or (team_out == #team and " (no NPC pack, or already shown)" or " (no free spot near the club)"))) }
  for k, src in ipairs(s.sources) do
    local c, wanted = source_counts[k], #source_items[k]
    groups[#groups + 1] = string.format("%s wanted %d, placed %d%s", src.name, wanted, c.placed, c.placed > 0 and "" or
      (wanted == 0 and " (its people function gave nobody)" or (c.none == wanted and " (no free character)" or " (no free spot)")))
  end
  groups[#groups + 1] = string.format("bank wanted %d, placed %d%s", #pool, bank_n, bank_n > 0 and "" or
    (#cols.param == 0 and " (the bank is empty)" or (#pool == 0 and " (no bank player with an NPC pack left)" or
      (#parts >= n and " (every spot taken)" or " (no free spot under the per-map cap)"))))
  info(string.format("people: %s: groups: %s", s.key, table.concat(groups, "; ")))
  return table.concat(parts, ","), string.format("the team: %d players near the club (%d left out: no NPC pack or twice); %s%sthe bank: %d players (%d without an NPC pack, %d already shown, %d not needed), %d on the %d spots (local day %d)",
    team_n, team_out, table.concat(source_notes, "; "), #source_notes > 0 and "; " or "", #pool, no_pack, twice,
    unchecked, bank_n, n, day_seed())
end

-- the placed people of a walkable scene: their places, their handles (the bank's player page) or their source (its
-- talk), for the walk up (CMND_VRFW_MENU_SCENE_NEAR)
local bank_people = {}             -- scene key -> { { handle | source + id, map_id, x, y, z } … }

local function bank_placed(s, placed)
  local queue, out = {}, {}
  for base, list in pairs(bank_handles[s.key] or {}) do
    queue[base] = { table.unpack(list) }
  end
  local sourced, group_of = bank_sources[s.key] or {}, bank_groups[s.key] or {}
  -- every placed person with his group, for the check of the walk map's people against the engine's NPC entries
  s.placed_people = {}
  for _, p in ipairs(placed) do
    s.placed_people[#s.placed_people + 1] = { group = group_of[p.spot.slot] or "other", map_id = p.spot.map_id,
      x = p.spot.position[1], z = p.spot.position[3], moves = p.spot.moves }
    local q = queue[p.base]
    local h = q and table.remove(q, 1)
    local src = sourced[p.spot.slot]
    if h or src then
      out[#out + 1] = { handle = h, source = src and src.source, id = src and src.id, map_id = p.spot.map_id,
        x = p.spot.position[1], y = p.spot.position[2], z = p.spot.position[3], moves = p.spot.moves }
    end
  end
  for _, t in ipairs(bank_touches[s.key] or {}) do
    out[#out + 1] = { source = t.source, id = t.id, map_id = t.map_id, x = t.x, z = t.z }
  end
  bank_people[s.key] = out
end

-- One text naming a map's people exactly (character, kit, keeper, clips, block, place): equal texts build equal files.
local function people_signature(list)
  local parts = {}
  for i, q in ipairs(list or {}) do
    parts[i] = string.format("%.0f:%.0f:%d:%.0f:%s:%s:%s:%s:%.3f:%.3f:%.3f:%.1f", q.chara, q.uniform, q.keeper and 1 or 0, q.clip,
      table.concat(q.clips or {}, "/"), q.block_name, q.effects_name or "", q.set, q.x, q.y, q.z, q.rot)
  end
  return table.concat(parts, ",")
end

-- The people as map NPCs: one npc_setting per map that has spots, served and redirected; a map
-- whose spots got nobody is served with no people (its story NPCs never show). A map whose people are the same as at
-- its last build this session (Back to walking on the same day with the same team) gets those bytes again, unbuilt.
-- Answers the bytes of the scene's map.
local near_maps, build_map_people   -- defined after serve_built (they share its people state)
local function serve_built(s, placed, kit)
  local by_map, maps = {}, {}
  for slot = 1, #s.spots do
    local m = s.spots[slot].map
    if not by_map[m] then by_map[m] = {} maps[#maps + 1] = m end
  end
  -- the retail blocks each map's people copy: the scene's people_block first, then the spots' own blocks
  local files = {}
  local function block_file(b)
    if files[b.map] == nil then files[b.map] = npc_setting_file(b.map) or false end
    if not files[b.map] then error("the block map " .. b.map .. " has no npc_setting") end
    return files[b.map]
  end
  local blocks, block_index = {}, {}
  local function block_of(m, b)
    local name = string.format("%s:%08x", b.map, b.id)
    blocks[m] = blocks[m] or { { key = block_file(s.people_block), id = s.people_block.id } }
    block_index[m] = block_index[m] or { [string.format("%s:%08x", s.people_block.map, s.people_block.id)] = 1 }
    if not block_index[m][name] then
      blocks[m][#blocks[m] + 1] = { key = block_file(b), id = b.id }
      block_index[m][name] = #blocks[m]
    end
    return block_index[m][name], name
  end
  for _, p in ipairs(placed) do
    local m = p.spot.map
    local list = by_map[m]
    if list then
      local index, name = block_of(m, (p.clips and p.spot.block) or s.people_block)
      local effects, effects_name
      if p.marker then effects, effects_name = block_of(m, p.marker) end
      list[#list + 1] = { chara = p.base, uniform = p.own_kit or (p.kit and kit) or 0, keeper = p.keeper, clip = p.clip,
        clips = p.clips, block = index, block_name = name, effects = effects, effects_name = effects_name or "", set = p.set,
        x = p.spot.position[1], y = p.spot.position[2], z = p.spot.position[3], rot = p.spot.rot }
    end
  end
  local own, notes = nil, {}
  s.built = s.built or {}
  -- The maps built now: the walker's map and the maps one retail door from it (the scene's walk map doors); the others
  -- wait in s.pending until the walker heads for one of them (MenuScene.HeadFor). A scene without door data builds
  -- every map now.
  local now_maps = near_maps(s, walk_map_name(s, run.map_id or s.map_id) or s.map)
  s.pending = {}
  for _, m in ipairs(maps) do
    local sig = people_signature(by_map[m])
    local kept = s.built[m]
    local job = { map = m, sig = sig, people = by_map[m],
      blocks = blocks[m] or { { key = block_file(s.people_block), id = s.people_block.id } },
      base = npc_setting_file(m) or block_file(s.people_block) }
    if now_maps and not now_maps[m] and not (kept and kept.sig == sig) then
      s.pending[m] = job
      notes[#notes + 1] = string.format("%s %d (waits for the walker)", m, #by_map[m])
    else
      local t0 = now()
      local bytes, n, was_kept = build_map_people(s, job)
      if m == s.map then own = bytes end
      local marked = 0
      for _, q in ipairs(by_map[m]) do
        if q.effects then marked = marked + 1 end
      end
      notes[#notes + 1] = string.format("%s %d (%d marked, %d bytes, %s in %d ms)", m, n, marked, bytes and #bytes or 0,
        was_kept and "kept" or "built", math.floor(now() - t0))
    end
  end
  -- a map waiting for the walker shows nobody until then: its retail npc_setting (the story's NPCs) never loads
  for m in pairs(s.pending) do
    local f = s.npc_fallback and s.npc_fallback[m]
    if f then
      local okr = pcall(scene_redirect, s, f.filter, f.key)
      if okr then redirected[f.filter] = true end
    end
  end
  return own, table.concat(notes, ", ")
end

-- The maps whose people are built at once for a walker on map `m`: `m` and the maps one retail door from it; nil when
-- the scene has no door data (every map is built at once).
near_maps = function(s, m)
  if not s.walk_doors or not next(s.walk_doors) then return nil end
  local out = { [m] = true }
  for _, to in ipairs(s.walk_doors[m] or {}) do out[to] = true end
  return out
end

-- One map's people served and its npc_setting redirected to them: their bytes, how many, whether the bytes were the
-- ones of an earlier build (the same people). The job: { map, sig, people, blocks, base } (serve_built).
build_map_people = function(s, job)
  local m, kept = job.map, s.built[job.map]
  local key, n, bytes
  if kept and kept.sig == job.sig then
    key, n, bytes = kept.key, kept.n, kept.bytes
  else
    people_served = people_served + 1
    key = VRFW.table_files.key(string.format("data/common/gamedata/map/%s/vrfw_menu_scene_people_%d", m, people_served))
    local why
    n, why, bytes = VRFW.files.serve_people(key, job.base, { map = m, pack = s.people_pack, blocks = job.blocks, people = job.people })
    if not n then error(string.format("map %s: %s", m, tostring(why))) end
    s.built[m] = { sig = job.sig, key = key, n = n, bytes = bytes }
  end
  local f = m .. "_npc_setting"
  local okr, whyr = scene_redirect(s, f, key)
  if not okr then error(string.format("map %s: redirect refused: %s", m, tostring(whyr))) end
  redirected[f] = true
  return bytes, n, kept and kept.sig == job.sig
end

-- The walker heads for walk map `m` (a door or a travel pick under way, or a kept place at the entry): the waiting
-- people of `m` and of the maps one door from it are built now. When `m` itself was waiting, its bytes are read again
-- once the walker is there (the map may have loaded the empty fallback first): answers them, or nil.
function MenuScene.HeadFor(s, m)
  if not s or not s.pending or not next(s.pending) then return nil end
  local late
  for to in pairs(near_maps(s, m) or {}) do
    local job = s.pending[to]
    if job then
      s.pending[to] = nil
      local t0 = now()
      local ok, bytes, n = pcall(build_map_people, s, job)
      if ok then
        info(string.format("people: %s: %s built as the walker heads for %s: %d people, %d bytes in %d ms", s.key, to, m,
          n or 0, bytes and #bytes or 0, math.floor(now() - t0)))
        if to == m then late = bytes end
      else
        warn(string.format("people: %s: %s not built: %s", s.key, to, tostring(bytes)))
      end
    end
  end
  return late
end

-- The people of a scene that shows them as map NPCs, served: how many stand, and a text.
local function serve_people(s, members, uniform, avatar)
  local placed, notes = assign_people(s, members, avatar)
  local kit = s.people_kit == "team" and (tonumber(uniform) or 0) or 0
  local bytes, maps = serve_built(s, placed, kit)
  s.people_bytes = bytes
  s.unparsed_checked = false
  if s.people == "bank" then bank_placed(s, placed) end
  if s.people_reread and run.state == "up" and run.key == s.key and bytes then
    s.npc_reread = bytes
    people_news()
  end
  -- how many people of each kind (the spots' pose) copy a retail block, how many play the plain idle block
  local kinds, kind_names = {}, {}
  for _, p in ipairs(placed) do
    local k = p.clips and (p.spot.pose or "?") or "idle"
    if not kinds[k] then kinds[k] = 0 kind_names[#kind_names + 1] = k end
    kinds[k] = kinds[k] + 1
  end
  table.sort(kind_names)
  for i, k in ipairs(kind_names) do kind_names[i] = string.format("%s %d", k, kinds[k]) end
  info(string.format("people: %s: %d placed (kit 0x%08X; %s), built per map: %s; %s", s.key, #placed, kit,
    table.concat(kind_names, ", "), maps, table.concat(notes, "; ")))
  run.placed = #placed
  return #placed, string.format("%d placed", #placed)
end

-- CMND_VRFW_MENU_SCENE_PEOPLE(key, members, uniform, avatar) -> placed, text.
local people_args = {}
local guests = {}        -- scene key -> the guests' member text ("" = none)

function MenuScene.Guests(key, list)
  key = tostring(key or "")
  local s = by_key[key]
  if not s then return 0, "unknown scene" end
  guests[key] = tostring(list or "")
  actors_news()
  -- people_as = "actors": the guests join the scene's actor list with the team
  if s.people_as == "actors" then
    local a = people_args[key] or {}
    return MenuScene.People(key, a.members or "", a.uniform or 0, a.avatar or "")
  end
  -- guests = "actors": the title's actor service makes them (CMND_VRFW_MENU_SCENE_ACTORS); the people stay as served
  if s.guests_as == "actors" then
    local n = 0
    for _ in guests[key]:gmatch("[^,]+") do n = n + 1 end
    info(string.format("guests: %s: %d guest(s) as scene actors: %s", key, n, guests[key]))
    return n, string.format("%d actor(s)", n)
  end
  local a = people_args[key]
  if not a then return 0, "no people served yet" end
  return MenuScene.People(key, a.members, a.uniform, a.avatar)
end

local actor_lists = {}   -- scene key -> { [i] = person } of its last People call
local function actor_people(s, all, uniform, avatar)
  -- The motion sets of a people text's members whose clips scene `s` has not read yet (each item's "<base>:<set>"),
  -- sorted, each once.
  local function member_sets(text)
    local seen, out = {}, {}
    for item in tostring(text or ""):gmatch("[^,]+") do
      local set = item:match("^spot%d+:%a+:%d+:(%w+)") or item:match("^%a+:%d+:(%w+)") or item:match("^%d+:(%w+)")
      if set and not seen[set] and s.clip_sets[set] == nil then
        seen[set] = true
        out[#out + 1] = set
      end
    end
    table.sort(out)
    return out
  end
  -- a bank scene keeps the table of its whole bank (bank_members)
  if not s.people_block then npc_pack_table(s, member_sets(tostring(all or "") .. "," .. tostring(avatar or "")), true) end
  mark_step("people: pack table")
  local placed, notes = assign_people(s, all, avatar)
  mark_step("people: assign")
  local kit = s.people_kit == "team" and (tonumber(uniform) or 0) or 0
  -- the staff wear the team's kit too, with their role as its kit kind (actor_uniform_kind): the game dresses them
  for _, p in ipairs(placed) do p.kit_id = p.own_kit or ((p.kit or staff_role(p.role)) and kit) or 0 end
  actor_lists[s.key] = placed
  actors_news()
  mark_step("people: actors news")
  Photo.read_ahead(s, placed)
  mark_step("people: photo read ahead")
  run.placed = 0
  info(string.format("people: %s: %d as scene actors (kit 0x%08X); %s", s.key, #placed, kit, table.concat(notes, "; ")))
  return #placed, string.format("%d actor(s)", #placed)
end

-- the sources' people texts of CMND_VRFW_MENU_SCENE_PEOPLE: "<source>=<items>|<source>=<items>" -> { [source] = items }
local function source_texts(text)
  local out = {}
  for name, items in tostring(text or ""):gmatch("([^|=]+)=([^|]*)") do out[name] = items end
  return out
end

-- CMND_VRFW_MENU_SCENE_PEOPLE(key, members, uniform, avatar[, sources]) -> placed, text; sources: the people of the
-- scene's [[VRFW.Menu.ScenePeopleSource]] rows as their game Lua functions answered them (people = "bank")
function MenuScene.People(key, members, uniform, avatar, sources)
  local s = by_key[tostring(key or "")]
  if not s then return 0, "unknown scene" end
  local t_people = now()
  paint_team(s, tonumber(uniform) or 0)
  mark_step("people: paint team")
  if s.people == "map" then
    run.placed = 0
    info(string.format("people: %s: the map's own npc_setting (people = \"map\", a control test): nothing served", s.key))
    return 0, "the map's own NPCs"
  end
  if s.people == "bank" then
    local text
    local avatar_base = tonumber(tostring(avatar or ""):match("^(%d+):"))
    local taken = {}
    for item in tostring(guests[s.key] or ""):gmatch("[^,]+") do
      local b = tonumber(item:match("^guest:(%d+):"))
      if b then taken[Id.unsigned(b)] = true end
    end
    members, text = bank_members(s, members, avatar_base, taken, source_texts(sources))
    mark_step("people: bank members")
    info(string.format("people: %s: %s", s.key, text))
  elseif s.people ~= "active_team" and s.people ~= "provided" then
    members = ""
  end
  if s.people ~= "active_team" then avatar = "" end
  people_args[s.key] = { members = members, uniform = uniform, avatar = avatar }
  local all = members
  if (guests[s.key] or "") ~= "" then
    all = (tostring(members or "") ~= "" and (tostring(members) .. ",") or "") .. guests[s.key]
  end
  if s.people_as == "actors" then return actor_people(s, all, uniform, avatar) end
  local t_built = now()
  local ok, n, why = pcall(serve_people, s, all, uniform, avatar)
  if not ok then
    warn("people: " .. tostring(n))
    return 0, tostring(n)
  end
  if n == 0 and why ~= "0 placed" then warn("people: " .. tostring(why)) end
  info(string.format("people: %s: %d ms in all (placing %d ms, the npc_settings %d ms)", s.key, math.floor(now() - t_people),
    math.floor(t_built - t_people), math.floor(now() - t_built)))
  return n, why
end

-- Whether motion pack `pack` of motion set `set` holds every clip of `names`: the pack file where the game's character
-- tables place it (VRFW.character.pack_file), its bytes looked through. Each clip's answer is kept by pack file, and
-- one read looks for every clip not yet known: the photo's own poses (one clip per person) were a read of the whole
-- back pack each (MenuScene.MoveMainUpdate 273 ms at the hand-over, loader_fps.log 2026-11-29 18:49), so
-- Photo.actors asks every own pose of a pack in one call first.
function Photo.holds(set, pack, names)
  local path = VRFW.character.pack_file(set, pack)
  if type(path) ~= "string" then return false, "no pack file for " .. tostring(set) end
  local known = Photo.packs[path]
  if not known then
    known = {}
    Photo.packs[path] = known
  end
  local ask, seen = {}, {}
  for _, n in ipairs(names) do
    if known[n] == nil and not seen[n] then
      seen[n] = true
      ask[#ask + 1] = n
    end
  end
  if #ask > 0 then
    local ok, found = pcall(VRFW.files.contains, "data/" .. path, ask)
    local held = {}
    if ok and type(found) == "table" then
      for _, n in ipairs(found) do held[n] = true end
    end
    for _, n in ipairs(ask) do known[n] = held[n] == true end
  end
  for _, n in ipairs(names) do
    if not known[n] then return false, path end
  end
  return true, path
end

-- The photo's file facts of one player (chara_base `base`, motion set `set`): his motion bank, whether its photo pack
-- holds the front clips, his own pose per own-pose column with whether the bank's back pack holds it, his height and
-- depth (Photo.holds keeps the back pack answers Photo.ask_own_poses asked beforehand).
function Photo.player_facts(ph, base, set, front)
  local skeleton = VRFW.character.skeleton(base)
  local bank = (skeleton and Photo.banks[skeleton]) or set
  local f = { skeleton = skeleton, bank = bank, own = {} }
  if (ph.height_scale_table or "") ~= "" then
    f.height, f.height_why = VRFW.photo.height(base, ph.height_scale_table, ph.height_scale_columns or {})
    f.depth_back, f.depth_front = VRFW.photo.depth(base, ph.height_scale_table, ph.height_scale_columns or {})
  end
  f.photo_bank = Photo.holds(bank, ph.photo_pack, front) == true
  if f.photo_bank and (ph.own_pose_table or "") ~= "" then
    for _, column in ipairs(ph.own_pose_columns or {}) do
      local clip, why = VRFW.photo.own_pose(ph.own_pose_table, base, ph.own_pose_performance, column)
      local held = type(clip) == "number" and Photo.holds(bank, ph.back_pack, { u32le(clip) }) == true
      f.own[column] = { clip = type(clip) == "number" and clip or nil, held = held, why = why }
    end
  end
  return f
end

-- Every own pose of the players `players` ({ { base, set } ... }), asked of each bank's back pack in one Photo.holds call
-- per pack, before Photo.player_facts asks them one by one.
function Photo.ask_own_poses(ph, players)
  if (ph.own_pose_table or "") == "" or #(ph.own_pose_columns or {}) == 0 then return end
  local by_bank, banks = {}, {}
  for _, pl in ipairs(players) do
    local skeleton = VRFW.character.skeleton(pl[1])
    local bank = (skeleton and Photo.banks[skeleton]) or pl[2]
    if bank ~= nil then
      local list = by_bank[bank]
      if not list then
        list = {}
        by_bank[bank] = list
        banks[#banks + 1] = bank
      end
      for _, column in ipairs(ph.own_pose_columns) do
        local clip = VRFW.photo.own_pose(ph.own_pose_table, pl[1], ph.own_pose_performance, column)
        if type(clip) == "number" then list[#list + 1] = u32le(clip) end
      end
    end
  end
  for _, bank in ipairs(banks) do
    if #by_bank[bank] > 0 then Photo.holds(bank, ph.back_pack, by_bank[bank]) end
  end
end

-- The photo's file facts of the players of `placed` ({ [chara_base] = Photo.player_facts }). They come from the game's files
-- only (motion packs, the pose table, head meshes and scales) and the mods' bank rows, so they are kept between starts
-- for this photo and these players (VRFW.derived): until 2026-11-30 every start read them again at the hand-over
-- (`hook:MenuScene.MoveMainUpdate took 261.6 ms`, loader.log 2026-11-30 00:59:33).
-- The players of `placed` the facts are about ({ { base, set } ... }, by base), the front clips the photo bank must
-- hold and the parts the kept facts are keyed by.
function Photo.fact_parts(ph, placed)
  local players, seen = {}, {}
  for _, p in ipairs(placed) do
    if (p.role == "player" or p.role == "keeper") and not seen[p.base] then
      seen[p.base] = true
      players[#players + 1] = { p.base, p.set }
    end
  end
  table.sort(players, function(a, b) return a[1] < b[1] end)
  -- the photo bank holds the front row's clips, and the captain's when he plays one of that pack (no captain_pack)
  local front = { ph.front_clip_left, ph.front_clip_right }
  if (ph.captain_pack or "") == "" or ph.captain_pack == ph.photo_pack then table.insert(front, 1, ph.captain_clip) end
  local parts = { ph.photo_pack, ph.back_pack, front, ph.own_pose_table or "", ph.own_pose_performance or 0,
    ph.own_pose_columns or {}, ph.height_scale_table or "", ph.height_scale_columns or {}, players }
  return players, front, parts
end

function Photo.facts(ph, placed)
  local players, front, parts = Photo.fact_parts(ph, placed)
  local function build()
    Photo.ask_own_poses(ph, players)
    local out = {}
    for _, pl in ipairs(players) do out[pl[1]] = Photo.player_facts(ph, pl[1], pl[2], front) end
    return out
  end
  local ok, facts = pcall(VRFW.derived, "menu_scene.photo." .. ph.id, parts, build)
  Photo.read_ahead_done(ph)
  if ok and type(facts) == "table" then return facts end
  warn(string.format("photo: %s: facts not kept (%s): read now", ph.id, tostring(facts)))
  return build()
end

-- The photo's file facts read ahead off the game thread (owner 2026-12-03: the first layout per team was one frame of
-- about 530 ms at the hand-over, loader.log 09:45:34 `derived menu_scene.photo.champions built 531.3 ms`): started as
-- soon as the scene's people are placed (the entry, before the map loads), so the background thread reads the pose
-- table, the head meshes and scales and the motion pack files while the map loads; the layout at the hand-over then
-- finds them read (VRFW.photo.prefetch). Nothing to do when the facts are kept for this start.
function Photo.read_ahead(s, placed)
  local rm = root_entry and root_entry.key == s.key and root_entry.rm or nil
  local ph = rm and rm.photo ~= "" and s.photos and s.photos[rm.photo] or nil
  if not ph or s.people_as ~= "actors" then return end
  local players, _, parts = Photo.fact_parts(ph, placed)
  local okk, kept = pcall(VRFW.derived_kept, "menu_scene.photo." .. ph.id, parts)
  if okk and kept == true then return end
  local files, seen, charas = {}, {}, {}
  for _, pl in ipairs(players) do
    charas[#charas + 1] = pl[1]
    local skeleton = VRFW.character.skeleton(pl[1])
    local bank = (skeleton and Photo.banks[skeleton]) or pl[2]
    for _, pack in ipairs({ ph.photo_pack, ph.back_pack }) do
      local path = bank and VRFW.character.pack_file(bank, pack)
      if type(path) == "string" and not seen[path] then
        seen[path] = true
        files[#files + 1] = "data/" .. path
      end
    end
  end
  local ok, started, why = pcall(VRFW.photo.prefetch, { pose_table = ph.own_pose_table or "",
    scale_table = ph.height_scale_table or "", scale_columns = ph.height_scale_columns or {}, charas = charas, files = files })
  Photo.reading_ahead = ok and started == true
  info(string.format("photo: %s: %s read ahead on a background thread (%d player(s), %d pack file(s)): %s", s.key, ph.id,
    #charas, #files, Photo.reading_ahead and "started" or tostring(ok and why or started)))
end

-- The pack files the read-ahead holds dropped once the layout read them.
function Photo.read_ahead_done(ph)
  if not Photo.reading_ahead then return end
  Photo.reading_ahead = false
  local ok, n = pcall(VRFW.photo.prefetch_done)
  info(string.format("photo: %s: read-ahead done (%s pack file(s) dropped)", ph.id, ok and tostring(n) or ("? " .. tostring(n))))
end

-- A staff member's motion bank (his skeleton's [[VRFW.Menu.ScenePhotoBank]] set, else his motion set) and whether its
-- staff_pack holds staff_clip: the staff pose is a per-body clip (c000201 / c000202 have no NPC腕組み立ち1L in p060), and
-- a clip the bank lacks leaves the body in its bind pose (docs/framework/menu-scene.md "Staff T-pose").
function Photo.staff_bank(s, ph, p)
  local skeleton = VRFW.character.skeleton(p.base)
  local bank = (skeleton and Photo.banks[skeleton]) or p.set
  local held, path = Photo.holds(bank, ph.staff_pack, { ph.staff_clip })
  if not held and not Photo.logged["staff:" .. tostring(p.base)] then
    Photo.logged["staff:" .. tostring(p.base)] = true
    info(string.format("photo: %s: staff %s (skeleton %s, motion set %s): %s has no %s: %s %s", s.key, Id.hex_text(p.base),
      tostring(skeleton), tostring(bank), tostring(path), ph.staff_clip, ph.missing_bank_pack, ph.missing_bank_clip))
  end
  return bank, held == true
end

-- The scene's people as the team photo of the root menu that is up (run.photo): the players and the staff of the actor
-- list laid out by the retail photo rule (VRFW.photo.layout), each with the clip and the motion pack of his spot. A
-- body without the photo pack (the skeleton's [[VRFW.Menu.ScenePhotoBank]] row names the set whose packs it plays)
-- stands in a back row in missing_bank_clip; each such person is logged once.
function Photo.actors(s, ph, placed)
  -- the actor service asks every frame: one layout per photo and actor list
  local last = Photo.last
  if last and last.ph == ph and last.placed == placed then return last.out end
  local people, who = {}, {}
  local facts = Photo.facts(ph, placed)
  local columns = ph.own_pose_columns or {}
  for _, p in ipairs(placed) do
    local role = (p.role == "player" or p.role == "keeper") and "player" or ((p.role == "manager" or p.role == "coach") and "staff" or nil)
    if role then
      local f = role == "player" and facts[p.base] or {}
      local bank = f.bank
      local person = { role = role, photo_bank = false }
      if role == "player" and (ph.height_scale_table or "") ~= "" then
        person.height = f.height
        if not f.height and not Photo.logged["height:" .. tostring(p.base)] then
          Photo.logged["height:" .. tostring(p.base)] = true
          warn(string.format("photo: %s: height of %s not read (%s): he stands at the back", s.key, Id.hex_text(p.base), tostring(f.height_why)))
        end
        -- his reach along his facing: the captain steps forward out of the models behind him (captain_clearance)
        person.depth_back, person.depth_front = f.depth_back, f.depth_front
      end
      if role == "player" then
        person.photo_bank = f.photo_bank == true
        if not person.photo_bank and not Photo.logged[p.base] then
          Photo.logged[p.base] = true
          info(string.format("photo: %s: chara_base %s (skeleton %s, motion set %s) has no %s with the photo clips: back row, %s",
            s.key, Id.hex_text(p.base), tostring(f.skeleton), tostring(bank), ph.photo_pack, ph.missing_bank_clip))
        end
        if person.photo_bank and (ph.own_pose_table or "") ~= "" and #columns > 0 then
          local own = f.own and f.own[columns[(#who % #columns) + 1]] or {}
          local clip, why = own.clip, own.why
          -- the own pose only from a back pack that holds it (its crc32): c000102_p010 holds no status pose, and a
          -- clip the bank lacks leaves the body in its bind pose (the T-pose of the owner's photo, 2026-11-26)
          local held = own.held == true
          if clip and not held then
            if not Photo.logged["own:" .. tostring(bank) .. ":" .. tostring(clip)] then
              Photo.logged["own:" .. tostring(bank) .. ":" .. tostring(clip)] = true
              info(string.format("photo: %s: own pose 0x%08X of %s is not in motion set %s's %s: the fallback %s", s.key,
                Id.unsigned(clip), Id.hex_text(p.base), tostring(bank), ph.back_pack, ph.back_clip_fallback))
            end
          elseif held then
            person.own_hash, person.own_clip, person.own_pack = clip, "#own", ph.back_pack
          elseif why then
            warn(string.format("photo: %s: own pose of %s not read (%s): the fallback", s.key, Id.hex_text(p.base), tostring(why)))
          end
        end
      end
      if role == "staff" then
        bank, person.staff_held = Photo.staff_bank(s, ph, p)
      end
      people[#people + 1], who[#who + 1] = person, { p = p, bank = (role == "staff" or person.photo_bank) and bank or p.set }
    end
  end
  local ok, laid = pcall(VRFW.photo.layout, ph, people)
  if not ok or type(laid) ~= "table" then
    warn(string.format("photo: %s: %s not laid out (%s): the scene's own spots", s.key, ph.id, tostring(laid)))
    return nil
  end
  local out, ids = { n = 0 }, {}
  for _, spot in ipairs(laid.spots) do
    local w, person = who[spot.person], people[spot.person]
    local p = w.p
    -- a staff body whose bank lacks staff_clip plays the plain stand every body holds (a missing clip is the bind pose)
    if spot.place == "staff" and not person.staff_held then spot.clip, spot.pack = ph.missing_bank_clip, ph.missing_bank_pack end
    local clip = spot.clip == "#own" and person.own_hash or D.id_of(spot.clip)
    local set = spot.place == "missing_bank" and p.set or w.bank
    local id = string.format("photo:%s:%.0f:%s:%s:%.0f:%.0f%s@%.2f,%.2f", ph.id, p.base, set, spot.pack, p.kit_id, clip,
      p.captain and (":" .. K.CAPTAIN_MARK) or "", spot.x, spot.z)
    out.n = out.n + 1
    ids[#ids + 1] = id
    local uniform = (p.role ~= "guest" or p.own_kit ~= nil) and p.kit_id or nil
    out[out.n] = { id = id, base = p.base, set = set, pack = spot.pack, kit = p.kit_id, keeper = p.keeper, role = p.role,
      uniform = uniform, uniform_kind = actor_uniform_kind(p), captain = p.captain, face = s.actor_face, hold_face = s.actor_hold_face,
      slot = 1000 + out.n, x = spot.x, y = ph.y or 0, z = spot.z, rot = spot.rot, clip = clip, clip_list = { clip },
      clips = spot.clip, photo = spot.place }
  end
  -- the captain's prop (the trophy): one more scene character, held on his bone by the engine's own link
  local captain = nil
  for i = 1, out.n do
    if out[i].photo == "captain" then captain = out[i] end
  end
  -- an item model (data/common/chr/_item/<model>) is no character: the actors' character create made a stand-in
  -- person of it, in mixed clothes, on the captain's wrist (2026-11-26); such a prop waits for an item model create
  local item_prop = captain and (ph.captain_prop or "") ~= "" and VRFW.files.game_exists(
    string.format("data/common/chr/_item/%s/%s.g4mg", ph.captain_prop, ph.captain_prop))
  if item_prop then
    if not Photo.logged["prop:" .. ph.captain_prop] then
      Photo.logged["prop:" .. ph.captain_prop] = true
      warn(string.format("photo: %s: captain_prop %s is an item model (chr/_item), which the scene actors cannot create: no prop", s.key, ph.captain_prop))
    end
  elseif captain and (ph.captain_prop or "") ~= "" then
    local model, bone = D.id_of(ph.captain_prop), D.id_of(ph.captain_prop_bone or "")
    if model and bone then
      out.n = out.n + 1
      local id = string.format("photo:%s:prop:%s@%s", ph.id, ph.captain_prop, captain.id)
      ids[#ids + 1] = id
      out[out.n] = { id = id, base = model, prop = true, parent_slot = captain.slot, bone = bone, role = "prop",
        slot = 1000 + out.n, x = captain.x, y = captain.y, z = captain.z, rot = captain.rot, clip = 0, clip_list = {},
        photo = "prop" }
    else
      warn(string.format("photo: %s: captain_prop %q on bone %q: not a name: no prop", s.key, tostring(ph.captain_prop), tostring(ph.captain_prop_bone)))
    end
  end
  if #laid.left_out > 0 then
    info(string.format("photo: %s: %d person(s) beyond the rows left out", s.key, #laid.left_out))
  end
  out.sig = table.concat(ids, ",")
  Photo.last = { ph = ph, placed = placed, out = out }
  if captain then
    info(string.format("photo: %s: %s: the captain %s at z %.2f (declared %.2f, captain_clearance %.2f)", s.key, ph.id,
      Id.hex_text(captain.base), captain.z, ph.centre_z, ph.captain_clearance))
  end
  info(string.format("photo: %s: %s: %d person(s) placed (%s)", s.key, ph.id, out.n, Photo.summary(out)))
  return out
end

-- The team photo of root menu `rm` laid out at the hand-over, under the black cover: the layout reads the game's
-- motion packs and pose table (about 200 ms on the game thread, loader.log 2026-11-25: `slow script call …
-- MenuScene.Actors … 213.6 ms`, the root menu's first frame), so the root menu's first CMND_VRFW_MENU_SCENE_ACTORS
-- answers the kept layout (Photo.last) and its first frame stays short.
function Photo.prepare(s, rm)
  local ph = rm and rm.photo ~= "" and s.photos and s.photos[rm.photo] or nil
  local placed = actor_lists[s.key]
  if not ph or s.people_as ~= "actors" or not placed then return end
  local t = now()
  local out = Photo.actors(s, ph, placed)
  info(string.format("photo: %s: %s laid out at the hand-over for root menu %s in %d ms (%s)", s.key, ph.id, rm.menu,
    math.floor(now() - t), out and "kept for its first frame" or "not laid out"))
end

-- Probes (log only: they read the game's memory and change nothing; docs/framework/menu-scene.md «The trophy create
-- probe», «Pitch lines probe»). PROBE_LINES caps the create probe's lines per photo.
Photo.PROBE_HOOK, Photo.PROBE_KEY, Photo.PROBE_LINES = "MenuScene.CreateProbe", "VRFW.menu_scene.create_probe", 48

-- A C string of the game (at most 64 bytes), or nil.
function Photo.text_at(p)
  local bytes = Memory.is_pointer(p) and Memory.read_bytes(p, 64)
  return type(bytes) == "string" and (bytes:match("^([^%z]*)")) or nil
end

-- The create probe on or off: while on, every scene object create (Scene.ObjectCreate) logs its request.
function Photo.create_probe(on, why)
  if (Photo.probe_on == true) == on then return end
  if on then
    local ok, done, e = pcall(VRFW.hook.apply, Photo.PROBE_HOOK)
    if not ok or done ~= true then
      warn(string.format("probe: %s not installed (%s): no create lines", Photo.PROBE_HOOK, tostring(ok and e or done)))
      return
    end
    Photo.probe_lines = 0
  end
  Photo.probe_on = on
  pcall(VRFW.state.set, Photo.PROBE_KEY, on and 1 or 0)
  info(string.format("probe: scene object creates %s (%s)", on and "logged" or "no longer logged", why))
end

-- hook:MenuScene.CreateProbe (pre, the request read only): `create probe: <name> kind K id 0x… (model name …) class 0x…`.
function Photo.on_create(ev)
  if not Photo.probe_on then return nil end
  Photo.probe_lines = Photo.probe_lines + 1
  local r = ev.args and ev.args[3] and Memory.read_struct("SceneCreateRequest", ev.args[3])
  if not r then
    info("create probe: the request is not readable")
  else
    info(string.format("create probe: %s kind %s id %s%s class %s +2C %s +44 %s flags48 %s flags4C %s +6C %s",
      tostring(Photo.text_at(r.Name)), tostring(r.Kind), Id.hex_text(r.Model),
      r.Kind == 2 and (" (model name " .. tostring(Photo.text_at(r.ModelName)) .. ")") or "", Id.hex_text(r.Class),
      Id.hex_text(r.Unknown2C), Id.hex_text(r.Unknown44), Id.hex_text(r.Flags48), Id.hex_text(r.Flags4C), Id.hex_text(r.Unknown6C)))
  end
  if Photo.probe_lines >= Photo.PROBE_LINES then Photo.create_probe(false, "its " .. Photo.PROBE_LINES .. " lines logged") end
  return nil
end

-- The pitch lines probe: whether the globals of the match's field setup (line1 / line2, one goal pair) exist outside a
-- match: `lines probe: Field.StadiumModel at 0x… holds 0x… | 0; Field.VisualState … (small match byte N)`.
function Photo.lines_probe(s)
  local parts = {}
  for _, g in ipairs({ { "menu_scene_stadium_model", "Field.StadiumModel" }, { "menu_scene_field_visual_state", "Field.VisualState" } }) do
    local at = Memory.global_addr(g[1])
    local held = at and Memory.read_pointer(at)
    local text = string.format("%s at %s holds %s", g[2], at and string.format("0x%X", at) or "(not resolved)",
      held and string.format("0x%X", held) or "0 (none)")
    if held and g[2] == "Field.VisualState" then
      local v = Memory.read_struct("FieldVisualState", held)
      text = text .. string.format(" (small match byte %s)", v and tostring(v.SmallMatch) or "not readable")
    end
    parts[#parts + 1] = text
  end
  info(string.format("lines probe: %s: %s", s.key, table.concat(parts, "; ")))
end

-- How many people of a laid-out photo stand in each place, in the order the places first come: "1 captain, 6 front…".
function Photo.summary(out)
  local counts, order = {}, {}
  for i = 1, out.n do
    local k = out[i].photo
    if not counts[k] then order[#order + 1] = k end
    counts[k] = (counts[k] or 0) + 1
  end
  for i, k in ipairs(order) do order[i] = string.format("%d %s", counts[k], k) end
  return table.concat(order, ", ")
end

-- A face-off ([[VRFW.Menu.SceneDuel]], docs/framework/menu-scene.md «People before the team photo»): the people a screen
-- over the root menu names (CMND_VRFW_MENU_SCENE_DUEL), one per declared place, before the root menu's team photo.
local Duel = {}
Duel.SLOT = 2001       -- the actor slot of the first place; place n stands on SLOT + n - 1

-- The person of a face-off: "<chara_base>:<motion set>:<uniform>:<field|keeper>[:captain][:away]" -> table, or nil.
function Duel.person(text)
  local base, set, uniform, kind, rest = tostring(text or ""):match("^(%d+):(%w+):(%d+):(%a+)(.*)$")
  if not base or tonumber(base) == 0 or (kind ~= "field" and kind ~= "keeper") then return nil end
  local marks = {}
  for m in rest:gmatch(":(%a+)") do marks[m] = true end
  return { base = tonumber(base), set = set, uniform = tonumber(uniform) or 0, keeper = kind == "keeper",
    captain = marks.captain == true, away = marks.away == true }
end

-- Person `p` of face-off `du` as the actor of its place number `n`.
function Duel.actor(s, du, p, n)
  local d, place = du.d, du.d.places[n]
  local clips = place.clip or d.clip
  local clip = D.id_of(clips) or 0
  local id = string.format("duel:%s:%d:%.0f:%s:%.0f:%s%s%s", du.id, n, p.base, p.set, p.uniform,
    p.keeper and "keeper" or "field", p.captain and ":captain" or "", p.away and ":away" or "")
  return { id = id, base = p.base, set = p.set, pack = d.pack, kit = p.uniform, keeper = p.keeper,
    role = p.keeper and "keeper" or "player", uniform = p.uniform, uniform_kind = p.keeper and "keeper" or "field",
    captain = p.captain, away = p.away, face = s.actor_face, hold_face = s.actor_hold_face,
    slot = Duel.SLOT + n - 1, x = place.x, y = place.y or 0, z = place.z, rot = place.rot,
    clip = clip, clip_list = { clip }, clips = clips }
end

-- Scene `s`'s team photo actor list `photo` as the actor service gets it: with the shown face-off's people added on slots
-- of their own (a new person takes the slot: the old one leaves as he comes), `only` = the slots drawn while the face-off
-- hides the photo, `cut` = the seconds of a cut through black that waits for the service (MenuScene.DuelCut). The photo's
-- own list is not touched (it is kept for the next asks).
function Duel.actors(s, photo)
  local du = run.duel_shown
  if not du and not run.cut then return photo end
  local out = {}
  for k, v in pairs(photo) do out[k] = v end
  out.cut = run.cut
  if not du then return out end
  local d, only = du.d, {}
  for n = 1, #d.places do
    local p = du.people[n]
    if p then
      local a = Duel.actor(s, du, p, n)
      out.n = out.n + 1
      out[out.n] = a
      out.sig = (out.sig or "") .. "," .. a.id
      only[#only + 1] = a.slot
    end
  end
  if d.alone == true then out.only = only end
  if du.logged ~= out.sig then
    du.logged = out.sig
    for i = photo.n + 1, out.n do
      local a = out[i]
      info(string.format("face-off %s actors: %s at (%.2f, %.2f, %.2f) rot %.1f", du.id, a.id, a.x, a.y, a.z, a.rot))
    end
    if #only == 0 then info(string.format("face-off %s actors: nobody", du.id)) end
  end
  return out
end

-- No face-off any more, with nothing moved (the root menu or the scene itself ends).
function Duel.clear() run.duel, run.duel_shown, run.cut = nil, nil, nil end

function MenuScene.Actors(key)
  local s = by_key[tostring(key or "")]
  if not s or s.guests_as ~= "actors" then return "" end
  if s.people_as == "actors" then
    local live = run.state == "up" or run.state == "switching"
    -- the root menu handed over to (switching: its OnInit) or up stands the people as its team photo
    local ph = run.photo and run.key == s.key and s.photos and s.photos[run.photo] or nil
    local photo = ph and live and Photo.actors(s, ph, actor_lists[s.key] or {}) or nil
    if photo then
      photo.people, photo.actor_type, photo.fade_seconds = 1, s.actor_type, s.actor_fade_seconds
      -- the root menu keeps the room black until this first set stands (MenuScene.RootMenu `people`) and its fade-in
      -- shows them: the first set is shown at once
      photo.stagger_frames, photo.room_waits = s.actor_stagger_frames, 1
      -- a face-off asked by a screen over the root menu (MenuScene.Duel): its people join the photo or hide it
      return Duel.actors(s, photo)
    end
    local out, ids = { n = 0 }, {}
    for _, p in ipairs(actor_lists[s.key] or {}) do
      local have, list = s.clip_sets[p.set] or {}, {}
      for _, c in ipairs(p.spot.clips) do
        if have[c] then list[#list + 1] = c end
      end
      if #list == 0 then list[1] = p.clip end
      out.n = out.n + 1
      -- id: what makes this actor; an actor whose id stays is kept as it is when the list changes
      local id = string.format("%d:%.0f:%s:%.0f:%d:%d:%.0f@%.2f,%.2f", p.spot.slot, p.base, p.set, p.kit_id, p.keeper and 1 or 0,
        p.captain and 1 or 0, p.clip, p.spot.position[1], p.spot.position[3])
      ids[#ids + 1] = id
      local uniform = (p.role ~= "avatar" and (p.role ~= "guest" or p.own_kit ~= nil)) and p.kit_id or nil
      out[out.n] = { id = id, base = p.base, set = p.set, pack = s.people_pack, kit = p.kit_id, keeper = p.keeper, role = p.role,
        uniform = uniform, uniform_kind = actor_uniform_kind(p), captain = p.captain, face = s.actor_face, hold_face = s.actor_hold_face,
        slot = p.spot.slot, x = p.spot.position[1], y = p.spot.position[2], z = p.spot.position[3], rot = p.spot.rot,
        clip = p.clip, clip_list = list, clips = table.concat(p.spot.names or {}, "|") }
    end
    out.sig = table.concat(ids, ",")
    out.people = 1
    out.actor_type, out.fade_seconds, out.stagger_frames = s.actor_type, s.actor_fade_seconds, s.actor_stagger_frames
    return out
  end
  local list = guests[s.key] or ""
  local spots = {}
  for _, spot in ipairs(s.spots) do
    if spot.who == "guest" then spots[#spots + 1] = spot end
  end
  local out = { sig = list, n = 0, actor_type = s.actor_type, fade_seconds = s.actor_fade_seconds,
    stagger_frames = s.actor_stagger_frames }
  for item in list:gmatch("[^,]+") do
    local base, set, kit, keeper = item:match("^guest:(%d+):(%w+):(%w+):(%w+)")
    local spot = spots[out.n + 1]
    if base and spot then
      local have = s.clip_sets[set] or {}
      local clip = 0
      for _, c in ipairs(spot.clips) do
        if have[c] then clip = c break end
      end
      if clip == 0 then clip = spot.clips[1] or 0 end
      out.n = out.n + 1
      out[out.n] = { base = tonumber(base), set = set, kit = tonumber(kit) or 0, keeper = keeper == "1" or keeper == "keeper",
        face = s.actor_face, hold_face = s.actor_hold_face,
        x = spot.position[1], y = spot.position[2], z = spot.position[3], rot = spot.rot, clip = clip, pack = s.people_pack,
        clip_list = spot.clips, clips = table.concat(spot.names or {}, "|") }
    end
  end
  return out
end

local actor_handles = {}
function MenuScene.ActorHandles(key, text)
  key = tostring(key or "")
  if text ~= nil then actor_handles[key] = tostring(text) end
  return actor_handles[key] or ""
end

function MenuScene.CharaEdge(handle, on, r, g, b, a, pixel)
  local api = VRFW.map_npcs
  if not api or not api.edge then return nil, "no VRFW.map_npcs.edge (an older framework DLL)" end
  local ok, text, why = pcall(api.edge, tonumber(handle) or 0, on == true or on == 1, r, g, b, a, pixel)
  if not ok or text == nil then
    warn(string.format("scene character %s: edge not set (%s)", Id.hex_text(handle), tostring(ok and why or text)))
    return nil, tostring(ok and why or text)
  end
  return text
end

function MenuScene.CharaFaceHold(handle, on)
  local api = VRFW.map_npcs
  if not api or not api.face_hold then return nil, "no VRFW.map_npcs.face_hold (an older framework DLL)" end
  local ok, text, why = pcall(api.face_hold, tonumber(handle) or 0, on == true or on == 1)
  if not ok or text == nil then return nil, tostring(ok and why or text) end
  return text
end

-- CMND_VRFW_SCN_CHARA_MOTION_PACK(handle, set, pack): motion pack `pack` (p060, p500…, or a bank of a mod's
-- `[[VRFW.AnimationClip]] bank`) of motion set `set` loaded onto a scene character, from where the game's character
-- tables place it (VRFW.character.pack_file).
function MenuScene.CharaMotionPack(handle, set, pack)
  set, pack = tostring(set or ""), tostring(pack or "")
  if not set:match("^%w+$") then return false, "no motion set" end
  if not pack:match("^[%l%d_]+$") then return false, "no motion pack (" .. pack .. ")" end
  local api = VRFW.map_npcs
  if not api or not api.attach_motion_pack then return false, "no VRFW.map_npcs.attach_motion_pack (an older framework DLL)" end
  local path = VRFW.character.pack_file(set, pack)
  if type(path) ~= "string" then return false, "no pack file for " .. set .. " " .. pack end
  local ok, done, why = pcall(api.attach_motion_pack, tonumber(handle) or 0, path)
  if not ok or done == nil then
    warn(string.format("scene character %s: %s not attached (%s)", Id.hex_text(handle), path, tostring(ok and why or done)))
    return false, tostring(ok and why or done)
  end
  return done == true, path
end

-- CMND_VRFW_SCN_CHARA_ATTACH(child, parent, bone) -> true | false, why: scene character `child` held on bone `bone` (its
-- name or crc32) of scene character `parent` by the engine's own link (VRFW.map_npcs.attach_to_bone): the engine
-- places it on that bone every frame.
function MenuScene.CharaAttach(child, parent, bone)
  local api = VRFW.map_npcs
  if not api or not api.attach_to_bone then return false, "no VRFW.map_npcs.attach_to_bone (an older framework DLL)" end
  local id = type(bone) == "number" and bone or D.id_of(tostring(bone or ""))
  if not id then return false, "no bone" end
  local ok, done, why = pcall(api.attach_to_bone, tonumber(child) or 0, tonumber(parent) or 0, Id.unsigned(id))
  if not ok or done == nil then
    warn(string.format("scene character %s: not held on bone %s of %s (%s)", Id.hex_text(child), Id.hex_text(id), Id.hex_text(parent), tostring(ok and why or done)))
    return false, tostring(ok and why or done)
  end
  return done == true, done == true and "held" or "the engine refused the link"
end

function MenuScene.CharaFaceProbe(handle, why)
  local api = VRFW.map_npcs
  if not api or not api.face_probe then return false, "no VRFW.map_npcs.face_probe (an older framework DLL)" end
  local ok, text, err = pcall(api.face_probe, tonumber(handle) or 0)
  if not ok or text == nil then
    warn(string.format("face probe %s (%s): %s", Id.hex_text(handle), tostring(why), tostring(ok and err or text)))
    return false, tostring(ok and err or text)
  end
  return text
end

function MenuScene.CharaFacialDefault(handle)
  local api = VRFW.map_npcs
  if not api or not api.facial_default then return false, "no VRFW.map_npcs.facial_default (an older framework DLL)" end
  local ok, lip, err = pcall(api.facial_default, tonumber(handle) or 0)
  if not ok or lip == nil then return false, tostring(ok and err or lip) end
  return lip
end

function MenuScene.NpcEntries(why)
  local api = VRFW.map_npcs
  if not api or not api.entries then return "no VRFW.map_npcs.entries (an older framework DLL)" end
  local r, err = api.entries()
  local text = type(r) == "table" and string.format("config rows %s / %s, table %s, entry bound %s | %d entries, %d with a character, %d active, %d with a model: %s",
    tostring(r.config_rows), tostring(r.config_groups), tostring(r.table), tostring(r.entry_bound),
    r.n, r.with_chara, r.active, r.with_model, r.list) or ("not readable: " .. tostring(err))
  info(string.format("NPC entries %s: %s", tostring(why or ""), text))
  return text
end

-- CMND_VRFW_MENU_SCENE_NPC_READ() -> "read" | "busy" (ask again next frame) | "wait" (the parse check is due once the
-- scene is up half a second: ask again next frame) | "failed" | "none" (nothing to do until the state or people feed moves).
function MenuScene.NpcRead()
  local s = scene()
  if not s or run.state ~= "up" then return "none" end
  if not s.npc_reread and not s.unparsed_checked and s.people_bytes and run.placed > 0 and VRFW.map_npcs
      and VRFW.map_npcs.entries then
    if now() - run.since <= 500 then return "wait" end
    s.unparsed_checked = true
    local r = VRFW.map_npcs.entries()
    if type(r) == "table" and tonumber(r.config_rows) == 0 then
      info(string.format("people: %s: the map load parsed no people (config rows 0): the served people are read again", s.key))
      s.npc_reread = s.people_bytes
    end
  end
  if not s.npc_reread then return "none" end
  local api = VRFW.map_npcs
  if not api then
    s.npc_reread = nil
    warn("people: VRFW.map_npcs is missing (an older framework DLL): the people change at the next map load")
    return "failed"
  end
  local ok, done, why = pcall(api.reload, s.npc_reread)
  if ok and done == false then return "busy" end
  local bytes = #s.npc_reread
  s.npc_reread = nil
  if not ok or not done then
    warn(string.format("people: %s: the served npc_setting was not read again (%s): the people change at the next map load",
      s.key, tostring(ok and why or done)))
    return "failed"
  end
  info(string.format("people: %s: the served npc_setting read again while the map is up (%d bytes)", s.key, bytes))
  return "read"
end

local radius_set = false
local function spawn_radius(s)
  local api = VRFW.map_npcs
  if not api then return end
  if s and (s.npc_spawn_radius or 0) > 0 then
    local spawn, despawn, why = api.spawn_radius(s.npc_spawn_radius)
    radius_set = spawn ~= nil
    info(string.format("NPC spawn radius around the walker: %s", spawn and string.format("%.0f m, despawn %.0f m", spawn, despawn)
      or ("not set (" .. tostring(why) .. ")")))
  elseif radius_set then
    radius_set = false
    pcall(api.spawn_radius, nil)
  end
end

spawn_radius_early = spawn_radius

-- A run of scene `s` starts (the title's request, a scene travel, a root menu's entry straight into the scene loader):
-- its counters cleared, a main menu entry's black cover handed to the run (held again: the title may have built a new
-- bright-fade object; the run's own cover takes over at loading), the last run's guests and actors dropped (the map is
-- loaded again), its files served.
local function begin_run(s)
  run.key, run.requested, run.settle, run.last, run.calls, run.field_at = s.key, now(), 0, nil, 0, nil
  if run.entry_cover then
    run.entry_cover = nil
    cover_hold()
  end
  run.map_id = nil
  guests[s.key] = nil
  actor_handles[s.key] = nil
  actors_news()
  MenuScene.FilesOn(s)
  run.npcs_asked_at, run.npcs_ready_at, run.npcs_info = nil, nil, nil
end

VRFW.on("game:reset", function(ev)
  spawn_radius(nil)
  MenuScene.CameraStop("game reset")
  for _, s in ipairs(scenes) do clear_redirect(s) MenuScene.FilesOff(s, "game reset") end
  if run.entry_cover then
    -- A main menu entry's reset: the screen stays black through it (the engine clears to grey while no scene draws):
    -- the cover is not keyed by the object, so the bright-fade object the reset builds is black from its first fade.
    local okc, why = cover_hold()
    info(okc and "black cover kept through the entry's reset" or ("the entry's black cover lost at the reset (" .. tostring(why) .. ")"))
  elseif run.reset_cover and not run.reset_cover.kept then
    run.reset_cover.kept = true
    local okc, why = cover_hold()
    if not okc then warn("the straight reset's black cover lost at the reset (" .. tostring(why) .. ")") end
  else
    run.reset_cover = nil
    cover_release("game reset")
  end
  run.placed = 0
  arm(false)
  pcall(VRFW.state.set, K.RESUME_KEY, 0)
  run.machine = nil                  -- the old rpg scene ends: its state machine with it
  if run.state ~= "idle" then
    set_state("idle", "game reset")
  end
  run.key, run.settle, run.last, run.calls, run.field_at = nil, 0, nil, 0, nil
  run.hand_over, run.away, run.map_id = false, false, nil
  run.hud_fix, run.people_check = nil, nil
  run.root_menu, run.root_pending = nil, nil   -- a root menu over the scene's map ends with it
  run.photo = nil                    -- and its team photo
  Duel.clear()                       -- and a face-off
  actors_news()
  Photo.create_probe(false, "the game reset")
  if travel_target then
    local target = travel_target
    travel_target = nil
    local s = by_key[target.key]
    if s then
      if target.map then s.map, s.map_id = target.map, target.map_id end
      s.provided_members, s.provided_uniform = target.members, target.uniform
      selected[s.menu] = s.key
      -- The caller resets directly into Options with SlotCarry.
      begin_run(s)
      set_state("options", "scene travel: the carried RPG opens Options directly")
      info(string.format("travel: next %s uses %s, map %s", s.menu, s.key, s.map))
    end
  end
  local entry = root_entry
  if entry and entry.at_reset then
    -- a root menu's entry by the carried game's straight reset (MenuScene.RootEnter, ROOT_WAY.reset): the new rpg
    -- scene's InitState loads the kept game and opens Options, which loads the scene's map (no title)
    entry.at_reset = false
    local s = by_key[entry.key]
    if s then
      begin_run(s)
      set_state("options", "root menu " .. entry.rm.menu .. ": the carried game's straight reset opens Options")
    end
  end
end)

K.CAMERA_KEY, K.CAMERA_TABLE = "VRFW.menu_scene.camera", "VRFW.MenuScene.Cameras"
-- the pose a camera holds in this frame (MenuScene.CameraView's pre_when key): the hook skips the script for it
K.HELD_TABLE = "VRFW.MenuScene.HeldPoses"
K.WORD = 4294967296
local following = {}
local clip_logged = {}              -- name crc -> true: the clip planes copy logged
local own_pose = {}
local written_pose = {}             -- name crc -> the pose the shots wrote into it last
K.CAM_HOOK = "MenuScene.CameraView"
local cam = { on = false, scene = nil, from = nil, to = nil, at = 0, name = nil, writes = 0, hook = false, seconds = 0, ease = "smooth",
  home = false }

local function pose_of(sh)
  return { eye = { sh.eye[1], sh.eye[2], sh.eye[3] }, target = { sh.target[1], sh.target[2], sh.target[3] }, fov = sh.fov }
end

function Maths.mix(a, b, t)
  return a + (b - a) * t
end

-- 0..1 of a move -> 0..1 eased: smooth (ease in and out), smoother (softer start and stop), linear
local function eased(k, ease)
  if ease == "linear" then return k end
  if ease == "smoother" then return k * k * k * (k * (k * 6 - 15) + 10) end
  return k * k * (3 - 2 * k)
end

-- a pose between two poses at k (0..1, eased by the caller).
local function blend_pose(a, b, k, turn)
  local eye = { Maths.mix(a.eye[1], b.eye[1], k), Maths.mix(a.eye[2], b.eye[2], k), Maths.mix(a.eye[3], b.eye[3], k) }
  local fov = Maths.mix(a.fov, b.fov, k)
  if turn ~= "slerp" then
    return { eye = eye, fov = fov,
      target = { Maths.mix(a.target[1], b.target[1], k), Maths.mix(a.target[2], b.target[2], k), Maths.mix(a.target[3], b.target[3], k) } }
  end
  local fa = { a.target[1] - a.eye[1], a.target[2] - a.eye[2], a.target[3] - a.eye[3] }
  local fb = { b.target[1] - b.eye[1], b.target[2] - b.eye[2], b.target[3] - b.eye[3] }
  local la = math.sqrt(fa[1] ^ 2 + fa[2] ^ 2 + fa[3] ^ 2)
  local lb = math.sqrt(fb[1] ^ 2 + fb[2] ^ 2 + fb[3] ^ 2)
  if la < 1e-6 or lb < 1e-6 then return { eye = eye, fov = fov, target = b.target } end
  local ua = { fa[1] / la, fa[2] / la, fa[3] / la }
  local ub = { fb[1] / lb, fb[2] / lb, fb[3] / lb }
  local c = math.max(-1, math.min(1, ua[1] * ub[1] + ua[2] * ub[2] + ua[3] * ub[3]))
  local w = math.acos(c)
  local dir
  if w < 1e-4 then
    dir = ub
  else
    local sa, sb = math.sin((1 - k) * w) / math.sin(w), math.sin(k * w) / math.sin(w)
    dir = { ua[1] * sa + ub[1] * sb, ua[2] * sa + ub[2] * sb, ua[3] * sa + ub[3] * sb }
  end
  local len = Maths.mix(la, lb, k)
  return { eye = eye, fov = fov, target = { eye[1] + dir[1] * len, eye[2] + dir[2] * len, eye[3] + dir[3] * len } }
end

-- the time of a move from pose a to pose b: the scene's shot_seconds_min ..
local function auto_seconds(s, a, b)
  local lo, hi = s.shot_seconds_min or 0, s.shot_seconds_max or 0
  if hi <= 0 or hi < lo then return nil end
  local fa = { a.target[1] - a.eye[1], a.target[2] - a.eye[2], a.target[3] - a.eye[3] }
  local fb = { b.target[1] - b.eye[1], b.target[2] - b.eye[2], b.target[3] - b.eye[3] }
  local la = math.sqrt(fa[1] ^ 2 + fa[2] ^ 2 + fa[3] ^ 2)
  local lb = math.sqrt(fb[1] ^ 2 + fb[2] ^ 2 + fb[3] ^ 2)
  local turn = 0
  if la > 1e-6 and lb > 1e-6 then
    turn = math.acos(math.max(-1, math.min(1, (fa[1] * fb[1] + fa[2] * fb[2] + fa[3] * fb[3]) / (la * lb))))
  end
  local travel = math.sqrt((b.eye[1] - a.eye[1]) ^ 2 + (b.eye[2] - a.eye[2]) ^ 2 + (b.eye[3] - a.eye[3]) ^ 2)
  local x = math.max(math.min(turn / (math.pi / 2), 1), math.min(travel / math.max(s.shot_seconds_metres or 8, 0.1), 1))
  return lo + (hi - lo) * x
end

-- a move whose eye travels farther than the scene's cut_metres (> 0) is a cut: no flight through what lies between
local function is_cut(s, from, to)
  if not from or not to or (s.cut_metres or 0) <= 0 then return false end
  local dx, dy, dz = to.eye[1] - from.eye[1], to.eye[2] - from.eye[2], to.eye[3] - from.eye[3]
  return math.sqrt(dx * dx + dy * dy + dz * dz) > s.cut_metres
end

local function follow_on(s, t)
  local sh = cam.name and s.shots[cam.name]
  if not sh or not cam.to or (sh.then_shot or "") == "" then return end
  local nxt = s.shots[sh.then_shot]
  if not nxt or nxt.name == sh.name then return end
  if t - cam.at < (cam.seconds + (sh.then_after_seconds or 0)) * 1000 then return end
  cam.from, cam.to, cam.at, cam.name = cam.to, pose_of(nxt), t, nxt.name
  cam.seconds = (nxt.move_seconds and nxt.move_seconds >= 0) and nxt.move_seconds or s.shot_seconds
  if is_cut(s, cam.from, cam.to) then cam.from = nil end
  cam.ease = (nxt.ease and nxt.ease ~= "") and nxt.ease or s.shot_ease
  info(string.format("shot %s (then_shot of %s): eye (%.2f, %.2f, %.2f) -> target (%.2f, %.2f, %.2f), fov %.0f, move %.2f s %s",
    nxt.name, sh.name, nxt.eye[1], nxt.eye[2], nxt.eye[3], nxt.target[1], nxt.target[2], nxt.target[3], nxt.fov,
    cam.seconds, cam.ease))
end

local function pose_now(s, t)
  follow_on(s, t)
  local p = cam.to
  local d = cam.seconds * 1000
  if cam.from and d > 0 and t - cam.at < d then
    local k = eased((t - cam.at) / d, cam.ease)
    p = blend_pose(cam.from, cam.to, k, s.shot_turn)
  end
  if s.drift_metres > 0 then
    local w = 2 * math.pi * t / (s.drift_seconds * 1000)
    local m = s.drift_metres
    return { eye = { p.eye[1] + m * math.sin(w), p.eye[2] + m * 0.5 * math.sin(2 * w), p.eye[3] + m * 0.5 * math.cos(w) },
      target = p.target, fov = p.fov }
  end
  return p
end

local function set_shot(s, name, why)
  local sh = s.shots[name] or s.shots[s.default_shot]
  if not sh then return nil end
  if cam.name == sh.name then return sh.name end
  local t = now()
  cam.from = cam.to and pose_now(s, t) or nil
  cam.left = cam.name
  pcall(VRFW.native.table_clear, K.HELD_TABLE)
  local came = cam.came
  cam.to, cam.at, cam.name = pose_of(sh), t, sh.name
  if came and came.to == cam.left and came.from == sh.name then
    -- the way back to the shot the camera came from: the same move reversed (its time and ease), never a cut into a
    -- shot whose own move is instant (owner 2026-12-13: the way back as smooth as the way in)
    cam.seconds, cam.ease = came.seconds, came.ease
  else
    -- the move into a shot: its own time and ease, else the scene's
    cam.seconds = (sh.move_seconds and sh.move_seconds >= 0) and sh.move_seconds
      or (cam.from and auto_seconds(s, cam.from, cam.to)) or s.shot_seconds
    cam.ease = (sh.ease and sh.ease ~= "") and sh.ease or s.shot_ease
  end
  cam.came = { from = cam.left, to = sh.name, seconds = cam.seconds, ease = cam.ease }
  if is_cut(s, cam.from, cam.to) then
    cam.from = nil
    why = why .. ", a cut"
  end
  info(string.format("shot %s (%s): eye (%.2f, %.2f, %.2f) -> target (%.2f, %.2f, %.2f), fov %.0f, move %.2f s %s", sh.name, why,
    sh.eye[1], sh.eye[2], sh.eye[3], sh.target[1], sh.target[2], sh.target[3], sh.fov, cam.seconds, cam.ease))
  return sh.name
end

function MenuScene.CameraStart(s)
  if s.camera_crc == 0 or not cam.hook then return end
  cam.on, cam.scene, cam.name, cam.to, cam.from, cam.writes, cam.object, cam.view_logged = true, s, nil, nil, nil, 0, nil, {}
  cam.came = nil
  cam.kept = 0
  cam.home = s.home_shot ~= ""
  set_shot(s, cam.home and s.home_shot or s.default_shot, cam.home and "the scene's home entry" or "the scene's default")
  pcall(VRFW.native.table_set, K.CAMERA_TABLE, s.camera_crc, 1)
  pcall(VRFW.state.set, K.CAMERA_KEY, 1)
  info(string.format("shots on: camera %s (0x%08X)", s.camera, s.camera_crc))
end

function MenuScene.CameraStop(why)
  if not cam.on then return end
  cam.on, cam.object, cam.home = false, nil, false
  pcall(VRFW.state.set, K.CAMERA_KEY, 0)
  pcall(VRFW.native.table_clear, K.CAMERA_TABLE)
  pcall(VRFW.native.table_clear, K.HELD_TABLE)
  following, own_pose, written_pose = {}, {}, {}
  info(string.format("shots off (%s) after %d camera write(s), %d call(s) that found the pose held", tostring(why), cam.writes,
    cam.kept or 0))
  cam.kept = 0
end

-- Where a camera's pose is in its struct: the eye (PosX, Y, Z), the look-at point (TargetX, Y, Z), three floats in a row
-- each, and the vertical fov. Asked once; nil while the game profile names none of them.
local function pose_at()
  if cam.offsets == nil then
    local eye, target, fov = Memory.field_of("Camera", "PosX"), Memory.field_of("Camera", "TargetX"), Memory.field_of("Camera", "Fov")
    if eye == nil or target == nil or fov == nil then return nil end
    cam.offsets = { eye = eye, target = target, fov = fov }
  end
  return cam.offsets
end

-- The pose of the camera at `at` as values of `kind` ("f32", or "u32" for the raw words): eye, look-at point, fov
-- (radians); nil when it cannot be read.
local function read_pose(at, kind)
  local offsets = pose_at()
  if offsets == nil then return nil end
  local eye, target = Memory.read_array(kind, at + offsets.eye, 3), Memory.read_array(kind, at + offsets.target, 3)
  local fov = Memory.read(kind, at + offsets.fov)
  if eye == nil or target == nil or fov == nil then return nil end
  return eye, target, fov
end

local function remember_own_pose(name, eye, target, fov)
  if eye == nil or fov ~= fov then return end
  for k = 1, 3 do
    if eye[k] ~= eye[k] or target[k] ~= target[k] then return end
  end
  local read = { eye = eye, target = target, fov = fov * 180 / math.pi }
  local last = written_pose[name]
  if last then
    local moved = 0
    for k = 1, 3 do
      moved = math.max(moved, math.abs(read.eye[k] - last.eye[k]), math.abs(read.target[k] - last.target[k]))
    end
    if moved < K.POSE_CHANGED_METRES and math.abs(read.fov - last.fov) < 0.01 then return end
  end
  if read.fov <= 0.5 or read.fov >= 170 then return end
  local before = own_pose[name]
  own_pose[name] = read
  if before and math.abs(before.eye[1] - read.eye[1]) + math.abs(before.eye[2] - read.eye[2]) + math.abs(before.eye[3] - read.eye[3])
    + math.abs(before.target[1] - read.target[1]) + math.abs(before.target[2] - read.target[2])
    + math.abs(before.target[3] - read.target[3]) < K.POSE_CHANGED_METRES and math.abs(before.fov - read.fov) < 0.01 then
    return
  end
  info(string.format("camera 0x%08X: its own pose eye (%.2f, %.2f, %.2f) -> target (%.2f, %.2f, %.2f), fov %.1f (kept for REFRAME)",
    name, read.eye[1], read.eye[2], read.eye[3], read.target[1], read.target[2], read.target[3], read.fov))
end

-- True when the pose a camera was read with (read_pose) is pose `p` already (eye, target within float precision, fov in
-- radians).
local function holds_pose(p, eye, target, fov)
  if eye == nil then return false end
  for k = 1, 3 do
    -- (a NaN fails both tests)
    if not (math.abs(eye[k] - p.eye[k]) <= K.POSE_HELD_METRES and math.abs(target[k] - p.target[k]) <= K.POSE_HELD_METRES) then
      return false
    end
  end
  return math.abs(fov - p.fov * math.pi / 180) <= 1e-5
end

-- Tell the hook that camera `c` holds this frame's pose: its pre_when key (eye x|y, look-at x|y, eye z|look-at z,
-- frame|fov as raw words) goes into HELD_TABLE as the only entry, so the calls left in this frame that find the camera
-- unchanged run no script; the next frame's key differs, so its first call comes here and moves the shot on.
local function mark_held(at)
  local frame = VRFW.frame_number()
  if frame == 0 then return end   -- no frame clock: every call asks the script
  local eye, target, fov = read_pose(at, "u32")
  if eye == nil then return end
  local key = { { eye[2], eye[1] }, { target[2], target[1] }, { eye[3], target[3] }, { frame % K.WORD, fov } }
  pcall(VRFW.native.table_replace, K.HELD_TABLE, nil, { { key, 1 } })
end

local function on_camera_view(ev)
  if not cam.on or not cam.to then return nil end
  local s = cam.scene
  local c = struct("Camera", ev.args[1])
  if not c then return nil end
  -- the scene's own camera is the one the hotspots are projected with; a following camera only takes the pose
  local name = field(c, "Name")
  if name == nil or name == s.camera_crc then cam.object = c end
  -- one pose per game frame: the many calls of a frame share it, so a drifting shot (drift_metres) also writes at most
  -- once a frame
  local frame = VRFW.frame_number()
  if frame == 0 then frame = -now() end   -- no frame clock: one pose per millisecond
  if cam.pose_at ~= frame or cam.pose_to ~= cam.to then cam.pose, cam.pose_at, cam.pose_to = pose_now(s, now()), frame, cam.to end
  local p = cam.pose
  local at = ev.args[1]
  local eye, target, cur = read_pose(at, "f32")
  if name ~= nil and name ~= s.camera_crc then remember_own_pose(name, eye, target, cur) end
  -- The game asks Camera.UpdateView many times a frame (about 190 for RpgCamera: 135136 calls in 12 s of the modes hub,
  -- loader.log 2026-12-05 03:01:50), and each call wrote the pose and made the camera's matrices stale again
  -- (`menu_scene.lua hook 73.71 ms/s (3532/s)`). A camera that already holds the pose is left as it is: only a call
  -- that finds another pose (the shot moved on, or the engine wrote its own) writes and marks the matrices stale.
  if holds_pose(p, eye, target, cur) then
    cam.kept = (cam.kept or 0) + 1
    mark_held(at)
    return nil
  end
  local offsets = pose_at()
  local ok = offsets ~= nil and Memory.write_array("f32", at + offsets.eye, p.eye)
    and Memory.write_array("f32", at + offsets.target, p.target)
  local fov = p.fov * math.pi / 180
  if type(cur) == "number" and math.abs(cur - fov) > 1e-5 then
    ok = write(c, "Fov", fov) and write(c, "ProjDirty", 1) and ok
  end
  -- World and view versions made stale: the engine rebuilds the matrices from position + look-at.
  local parent = Memory.read("u32", field(c, "ParentVersion")) or 0
  for _, f in ipairs({ "WorldVersion", "ViewVersion" }) do
    local v = field(c, f)
    if type(v) == "number" then
      local mine = v - bit32.band(v, 0x10000)
      ok = write(c, f, mine + bit32.band(bit32.bnot(parent), 0x10000)) and ok
    end
  end
  if name ~= nil and name ~= s.camera_crc then
    written_pose[name] = { eye = { p.eye[1], p.eye[2], p.eye[3] }, target = { p.target[1], p.target[2], p.target[3] }, fov = p.fov }
    local src = cam.object
    local near, far = src and field(src, "ClipNear"), src and field(src, "ClipFar")
    if type(near) == "number" and type(far) == "number" and near > 0 and far > near then
      local mine_near, mine_far = field(c, "ClipNear"), field(c, "ClipFar")
      if mine_near ~= near or mine_far ~= far then
        ok = write(c, "ClipNear", near) and write(c, "ClipFar", far) and write(c, "ProjDirty", 1) and ok
        if not clip_logged[name] then
          clip_logged[name] = true
          info(string.format("camera 0x%08X: clip planes %s .. %s -> the scene camera's %.3f .. %.1f", name,
            tostring(mine_near), tostring(mine_far), near, far))
        end
      end
    end
  end
  cam.writes = cam.writes + 1
  if ok then mark_held(at) end
  if cam.writes == 1 then
    info(string.format("first camera write (%s); its clip planes %s .. %s", tostring(ok), tostring(field(c, "ClipNear")),
      tostring(field(c, "ClipFar"))))
  end
  return nil
end

function Maths.sub(a, b) return { a[1] - b[1], a[2] - b[2], a[3] - b[3] } end
function Maths.dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
function Maths.cross(a, b) return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] } end
function Maths.unit(a)
  local l = math.sqrt(Maths.dot(a, a))
  if l < 1e-9 then return { 0, 0, 1 } end
  return { a[1] / l, a[2] / l, a[3] / l }
end

local function corners(h)
  local a = math.rad(h.rot)
  local across = { math.cos(a), 0, -math.sin(a) }
  local second = h.surface == "floor" and { math.sin(a), 0, math.cos(a) } or { 0, 1, 0 }
  local c, hw, hh = h.centre, h.width / 2, h.height / 2
  local out = {}
  for _, k in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
    out[#out + 1] = { c[1] + across[1] * hw * k[1] + second[1] * hh * k[2], c[2] + across[2] * hw * k[1] + second[2] * hh * k[2],
      c[3] + across[3] * hw * k[1] + second[3] * hh * k[2] }
  end
  return out
end

-- the view the hotspots are projected with: eye, forward, right, up, vertical fov (degrees)
local function view_of(eye, f, up, fov)
  local r = Maths.unit(Maths.cross(f, up))
  return { eye = eye, f = f, r = r, u = Maths.cross(r, f), fov = fov }
end

-- the declared pose's view (eye, target, vertical fov; the world's up)
local function pose_view(p)
  return view_of(p.eye, Maths.unit(Maths.sub(p.target, p.eye)), { 0, 1, 0 }, p.fov)
end

function Maths.finite(v) return type(v) == "number" and v == v and v > -1e6 and v < 1e6 end

local function engine_view(p)
  local c = cam.object
  if not c then return nil end
  local v = {}
  for _, f in ipairs({ "ViewEyeX", "ViewEyeY", "ViewEyeZ", "ViewAxisX", "ViewAxisY", "ViewAxisZ",
      "ViewUpX", "ViewUpY", "ViewUpZ", "Fov" }) do
    v[f] = field(c, f)
    if not Maths.finite(v[f]) then return nil end
  end
  local eye = { v.ViewEyeX, v.ViewEyeY, v.ViewEyeZ }
  local axis = Maths.sub({ v.ViewAxisX, v.ViewAxisY, v.ViewAxisZ }, eye)
  local up = { v.ViewUpX, v.ViewUpY, v.ViewUpZ }
  if Maths.dot(axis, axis) < 1e-6 or Maths.dot(up, up) < 1e-6 or v.Fov <= 0.01 or v.Fov >= 3.0 then return nil end
  local declared = pose_view(p)
  local f = Maths.unit(axis)
  -- the z axis points along the view or against it, depending on the engine's convention: the one near the pose
  if Maths.dot(f, declared.f) < 0 then f = { -f[1], -f[2], -f[3] } end
  local d = Maths.sub(eye, declared.eye)
  if Maths.dot(d, d) > 1.0 or Maths.dot(f, declared.f) < math.cos(math.rad(10)) then return nil end
  return view_of(eye, f, Maths.unit(up), v.Fov * 180 / math.pi)
end

-- this frame's view: the engine's when it can be read, else the declared pose's
local function view_now(s, t)
  local p = pose_now(s, t)
  return engine_view(p) or pose_view(p), p
end

-- menu px (1920 x 1080, y down) of a point seen with view `v`, nil behind the eye
K.MENU_W, K.MENU_H = 1920, 1080
local function project(v, pt)
  local d = Maths.sub(pt, v.eye)
  local z = Maths.dot(d, v.f)
  if z < 0.05 then return nil end
  local scale = (K.MENU_H / 2) / math.tan(math.rad(v.fov) / 2)
  return K.MENU_W / 2 + scale * Maths.dot(d, v.r) / z, K.MENU_H / 2 - scale * Maths.dot(d, v.u) / z
end

-- a scene person's box for the outline (a standing person; a seated one is lower, the box still covers it)
K.PERSON_HEIGHT, K.PERSON_WIDTH = 1.6, 0.5   -- metres

-- the people on the spots (the run's placed ones fill spots 1..N): { depth, x0, y0, x1, y1 } on screen for this camera
local function people_boxes(s, v)
  local out = {}
  if run.key ~= s.key or (run.placed or 0) < 1 then return out end
  local right = Maths.unit(Maths.cross(v.f, { 0, 1, 0 }))
  for i = 1, run.placed do
    local spot = s.spots[i]
    local at = spot and spot.position
    if at then
      local depth = Maths.dot(Maths.sub(at, v.eye), v.f)
      local x0, y0, x1, y1, seen = math.huge, math.huge, -math.huge, -math.huge, true
      for _, k in ipairs({ { -1, 0 }, { 1, 0 }, { -1, K.PERSON_HEIGHT }, { 1, K.PERSON_HEIGHT } }) do
        local x, y = project(v, { at[1] + right[1] * K.PERSON_WIDTH / 2 * k[1], at[2] + k[2], at[3] + right[3] * K.PERSON_WIDTH / 2 * k[1] })
        if not x then seen = false break end
        x0, y0, x1, y1 = math.min(x0, x), math.min(y0, y), math.max(x1, x), math.max(y1, y)
      end
      if seen then out[#out + 1] = { depth, x0, y0, x1, y1 } end
    end
  end
  return out
end

function MenuScene.Hotspots(key, of_shot)
  local s = by_key[tostring(key or "")]
  if not s or not cam.on or cam.scene ~= s or not cam.name then return "" end
  local shot = (type(of_shot) == "string" and of_shot ~= "") and of_shot or cam.name
  local list = s.hotspots[shot]
  if not list or #list == 0 then return "" end
  local t = now()
  local v, p = view_now(s, t)
  local out = { shot = shot, settled = (t - cam.at >= cam.seconds * 1000) and 1 or 0, n = #list,
    keys = s.shots[shot] and s.shots[shot].hotspot_keys or "left_right" }
  local people = people_boxes(s, v)
  for i, h in ipairs(list) do
    local hidden = {}
    local depth = Maths.dot(Maths.sub(h.centre, v.eye), v.f)
    for _, b in ipairs(people) do
      if b[1] < depth then
        for k = 2, 5 do hidden[#hidden + 1] = b[k] end
      end
    end
    local x0, y0, x1, y1, seen = math.huge, math.huge, -math.huge, -math.huge, 1
    local outline = {}
    for _, c in ipairs(corners(h)) do
      local x, y = project(v, c)
      if not x then
        seen = 0
      else
        x0, y0, x1, y1 = math.min(x0, x), math.min(y0, y), math.max(x1, x), math.max(y1, y)
        outline[#outline + 1] = x
        outline[#outline + 1] = y
      end
    end
    local actions = {}
    for k, a in ipairs(h.actions) do actions[k] = a end
    out[i] = { name = h.name, actions = actions, text = h.text, push_shot = h.push_shot, ms = math.floor(h.seconds * 1000),
      flood_ms = math.floor((h.light_flood_seconds or 0) * 1000),
      door = h.open_door or "", door_id = h.open_door_id or 0, door_ms = math.floor((h.open_door_after_seconds or 0) * 1000),
      door_reverse = h.open_door_reverse and 1 or 0, leave_white = h.leave_white and 1 or 0,
      pick_layer = h.pick_layer or 0, pick_index = h.pick_index or 0, draw = h.draw == false and 0 or 1,
      pick_option = h.pick_option or -1, group = h.group or "", open_group = h.open_group or "",
      open_group_if = h.open_group_if or "", back_to = h.back_to or "", outline_tag = h.outline_tag or 0,
      edge_actor = h.edge_actor or 0, call = h.call or "", tile = h.tile or 0,
      start = h.start and 1 or 0, seen = seen,
      x = seen == 1 and (x0 + x1) / 2 or 0, y = seen == 1 and (y0 + y1) / 2 or 0,
      w = seen == 1 and x1 - x0 or 0, h = seen == 1 and y1 - y0 or 0,
      outline = seen == 1 and outline or {}, hidden = hidden }
  end
  if out.settled == 1 and cam.view_logged and not cam.view_logged[shot] then
    cam.view_logged[shot] = true
    local first = out[1]
    info(string.format("hotspots of %s: view eye (%.2f, %.2f, %.2f) forward (%.3f, %.3f, %.3f) fov %.1f (%s; declared eye "
      .. "(%.2f, %.2f, %.2f) -> (%.2f, %.2f, %.2f) fov %.1f); %s at x %.0f .. %.0f, y %.0f .. %.0f", shot, v.eye[1], v.eye[2],
      v.eye[3], v.f[1], v.f[2], v.f[3], v.fov, engine_view(p) and "the engine's" or "the declared pose", p.eye[1], p.eye[2],
      p.eye[3], p.target[1], p.target[2], p.target[3], p.fov, first.name, first.x - first.w / 2, first.x + first.w / 2,
      first.y - first.h / 2, first.y + first.h / 2))
  end
  return out
end

function MenuScene.Screens(key)
  local s = by_key[tostring(key or "")]
  if not s or not cam.on or cam.scene ~= s or not cam.name or #s.screens == 0 then return "" end
  local t = now()
  local v = view_now(s, t)
  local settled = t - cam.at >= cam.seconds * 1000
  local out = { n = #s.screens }
  for i, sc in ipairs(s.screens) do
    local x0, y0, x1, y1, seen = math.huge, math.huge, -math.huge, -math.huge, 1
    for _, c in ipairs(corners(sc)) do
      local x, y = project(v, c)
      if not x then
        seen = 0
      else
        x0, y0, x1, y1 = math.min(x0, x), math.min(y0, y), math.max(x1, x), math.max(y1, y)
      end
    end
    local layers = {}
    for k, id in ipairs(sc.layers) do layers[k] = id end
    local on = (settled and cam.name == sc.shot) or sc.keep[cam.name] == true
    out[i] = { name = sc.name, on = on and 1 or 0, fade_ms = sc.fade_ms, seen = seen,
      x0 = seen == 1 and x0 or 0, y0 = seen == 1 and y0 or 0, x1 = seen == 1 and x1 or 0, y1 = seen == 1 and y1 or 0,
      layers = layers, design = { sc.design[1], sc.design[2], sc.design[3], sc.design[4] } }
  end
  return out
end

function MenuScene.Shot(key, tile)
  local s = by_key[tostring(key or "")]
  local id = D.id_of(tile) or 0
  if not s or not cam.on or cam.scene ~= s then
    info(string.format("focus report: tile 0x%08X of %s ignored (shots %s)", id, tostring(key), cam.on and "on another scene" or "off"))
    return ""
  end
  -- a shot named directly (a tile action's push-in) wins over a tile id
  if type(tile) == "string" and s.shots[tile] then
    local direct = set_shot(s, tile, "asked by name") or ""
    info(string.format("shot asked by name: %s", direct))
    return direct
  end
  if cam.home and s.home_shot ~= "" then
    local home = set_shot(s, s.home_shot, "home entry") or ""
    info(string.format("focus report: tile 0x%08X while on the home entry -> shot %s", id, home))
    return home
  end
  local name = s.tile_shot[id]
  local now_name = set_shot(s, name or s.default_shot, name and string.format("tile 0x%08X", id) or string.format("tile 0x%08X: no shot of its own", id)) or ""
  info(string.format("focus report: tile 0x%08X -> shot %s", id, now_name))
  return now_name
end

-- The face-off asked last stands now (none: the photo alone again): its people from the next list on, and the camera at
-- its shot, or back at the root menu's. `cut`: at once, else by the shot's own move.
function Duel.apply(cut)
  local s, rm = scene(), run.root_menu
  local was, is = run.duel_shown, run.duel
  run.duel_shown, run.cut = is, nil
  if s and rm and cam.on and cam.scene == s and (was and was.id) ~= (is and is.id) then
    local shot = is and (is.d.shot or "") or (rm.shot ~= "" and rm.shot or s.default_shot)
    local why = is and ("face-off " .. is.id) or ("face-off " .. was.id .. " ended")
    if shot ~= "" then
      set_shot(s, shot, cut and (why .. ", a cut through black") or why)
      if cut then cam.from = nil end
    end
  end
  actors_news()
end

-- The face-off asked last (run.duel) comes: at once, or through black when it declares cut_seconds (the actor service
-- fades the room out, calls MenuScene.DuelCut under the black and fades the room in once the people stand).
function Duel.change(d)
  local cut = tonumber(d.cut_seconds) or 0
  if cut > 0 and run.photo then
    run.cut = run.cut or cut
    actors_news()
  else
    Duel.apply(false)
  end
end

-- CMND_VRFW_MENU_SCENE_DUEL(duel, person...) -> true | false, why: face-off `duel` of the scene under the root menu up
-- now, with one Duel.person text per declared place, in their order ("" or nil = nobody there); `duel` = "" ends it
-- (they leave, the root menu's shot comes back). The camera moves to the face-off's shot when it starts, not at each
-- change of people, who all change at once.
function MenuScene.Duel(duel, ...)
  local s, rm = scene(), run.root_menu
  if run.state ~= "up" or not s or not rm then return false, "no root menu is up over a scene" end
  duel = tostring(duel or "")
  if duel == "" then
    if run.duel then
      local was = run.duel
      run.duel = nil
      Duel.change(was.d)
      info(string.format("face-off %s ended: the root menu %s's photo stands alone again", was.id, rm.menu))
    end
    return true
  end
  local d = s.duels and s.duels[duel]
  if not d then
    warn(string.format("face-off %s: scene %s declares no such [[VRFW.Menu.SceneDuel]]", duel, s.key))
    return false, "no such face-off"
  end
  local texts, people = {}, {}
  for n = 1, select("#", ...) do
    local text = tostring((select(n, ...)) or "")
    if text ~= "" and d.places[n] == nil then
      warn(string.format("face-off %s: person %d was asked (%s) but it declares %d place(s)", duel, n, text, #d.places))
      return false, "no place for a person"
    end
    if d.places[n] ~= nil then texts[n], people[n] = text, Duel.person(text) or false end
  end
  local text = table.concat(texts, " / ")
  local starts = not run.duel or run.duel.id ~= duel
  if not starts and run.duel.text == text then return true end
  run.duel = { id = duel, d = d, text = text, people = people }
  info(string.format("face-off %s: %s", duel, text ~= "" and text or "nobody"))
  if starts then
    Duel.change(d)
  elseif run.duel_shown and run.duel_shown.id == duel then
    run.duel_shown = run.duel
    actors_news()
  end
  return true
end

-- CMND_VRFW_MENU_SCENE_DUEL_CUT() -> 1 | 0: the actor service's room is black: the face-off that waited for it stands now.
function MenuScene.DuelCut()
  if not run.cut then return 0 end
  Duel.apply(true)
  return 1
end

function MenuScene.Home(key, on)
  local s = by_key[tostring(key or "")]
  if not s or s.home_shot == "" or not cam.on or cam.scene ~= s then return 0 end
  if on ~= nil then
    local want = on == true or on == 1
    if want ~= cam.home then
      cam.home = want
      info(want and "home entry: on" or "home entry: off (a mode is shown)")
    end
    if want then set_shot(s, s.home_shot, "home entry") end
  end
  return cam.home and 1 or 0
end

function MenuScene.ShotStep(key, step)
  local s = by_key[tostring(key or "")]
  if not s or not cam.on or cam.scene ~= s or #s.shot_list == 0 then return "" end
  local i = 0
  for k, sh in ipairs(s.shot_list) do
    if sh.name == cam.name then i = k end
  end
  local n = #s.shot_list
  local d = (tonumber(step) or 1) < 0 and -1 or 1
  local j = ((i - 1 + d) % n) + 1
  return set_shot(s, s.shot_list[j].name, d < 0 and "previous shot key" or "next shot key") or ""
end

function MenuScene.Npcs(step, extra)
  step = tostring(step or "")
  if (run.state == "switching" or run.state == "up") and step == "ready" and run.npcs_asked_at and not run.npcs_ready_at then
    -- the hand-over did not wait for it (people_seconds): the people show when their update is done
    run.npcs_ready_at, run.npcs_info = now(), tostring(extra)
    info(string.format("NPC update done after the hand-over, at %s (%s), %d ms after it was asked, %d ms after the map was up",
      run.state, tostring(extra), math.floor(now() - run.npcs_asked_at), math.floor(now() - (run.up_at or now()))))
    return 1
  end
  if run.state ~= "loading" then return 0 end
  if step == "asked" then
    run.npcs_asked_at = now()
    info(string.format("NPC update asked by the field (%s)", tostring(extra)))
  elseif step == "ready" and (run.settle or 0) < 1 then
    info(string.format("NPC update reported ready before the map was up (%s): ignored", tostring(extra)))
  elseif step == "ready" then
    run.npcs_ready_at, run.npcs_info = now(), tostring(extra)
    info(string.format("NPC update done (%s), %d ms after it was asked", tostring(extra),
      math.floor(now() - (run.npcs_asked_at or now()))))
  end
  return 1
end

function MenuScene.FollowCamera(name, on)
  if not cam.on then return 0 end
  local crc = D.id_of(name)
  if not crc or crc == 0 or crc == cam.scene.camera_crc then return 0 end
  local follow = on == true or on == 1
  if (following[crc] ~= nil) == follow then return 1 end
  local ok = pcall(VRFW.native.table_set, K.CAMERA_TABLE, crc, follow and 1 or nil)
  following[crc] = follow and tostring(name) or nil
  info(string.format("camera %s %s the shots (%s)", tostring(name), follow and "follows" or "no longer follows", tostring(ok)))
  if not follow then own_pose[crc], written_pose[crc] = nil, nil end
  return ok and 1 or 0
end

Maths.atan2 = math.atan2 or math.atan   -- Lua 5.2 has math.atan2
function Maths.heading(f) return math.deg(Maths.atan2(f[1], f[3])) end
function MenuScene.ShotPose(key, name, ex, ey, ez, tx, ty, tz, fov)
  local s = by_key[tostring(key or "")]
  local sh = s and s.shots[tostring(name or "")]
  local v = { tonumber(ex), tonumber(ey), tonumber(ez), tonumber(tx), tonumber(ty), tonumber(tz) }
  if not sh or #v < 6 then return 0 end
  for i = 1, 6 do if not v[i] then return 0 end end
  sh.eye, sh.target = { v[1], v[2], v[3] }, { v[4], v[5], v[6] }
  if tonumber(fov) and tonumber(fov) > 1 then sh.fov = tonumber(fov) end
  if cam.on and cam.name == sh.name and cam.to then
    local t = now()
    cam.from, cam.to, cam.at, cam.seconds = pose_now(s, t), pose_of(sh), t, K.SHOT_POSE_SECONDS
  end
  info(string.format("shot %s posed at run time: eye (%.2f, %.2f, %.2f) -> target (%.2f, %.2f, %.2f), fov %.0f", sh.name,
    v[1], v[2], v[3], v[4], v[5], v[6], sh.fov))
  return 1
end

function MenuScene.Reframe(name, x, y, z, near)
  if not cam.on or not cam.to then return "" end
  local crc = D.id_of(name)
  local own = crc and own_pose[crc]
  x, y, z = tonumber(x), tonumber(y), tonumber(z)
  if not own or not x or not y or not z then return "" end
  local from = pose_view(own)
  local to = view_now(cam.scene, now())
  local d = Maths.sub({ x, y, z }, from.eye)
  local depth = Maths.dot(d, from.f)
  if depth < 0.05 then return "" end
  local across, up = Maths.dot(d, from.r), Maths.dot(d, from.u)
  local scaled = depth * math.tan(math.rad(from.fov) / 2) / math.tan(math.rad(to.fov) / 2)
  local px = to.eye[1] + to.f[1] * scaled + to.r[1] * across + to.u[1] * up
  local py = to.eye[2] + to.f[2] * scaled + to.r[2] * across + to.u[2] * up
  local pz = to.eye[3] + to.f[3] * scaled + to.r[3] * across + to.u[3] * up
  local k = tonumber(near)
  if k and k > 0 and k < 1 then
    px, py, pz = to.eye[1] + (px - to.eye[1]) * k, to.eye[2] + (py - to.eye[2]) * k, to.eye[3] + (pz - to.eye[3]) * k
  end
  local turn = Maths.heading(to.f) - Maths.heading(from.f)
  if turn > 180 then turn = turn - 360 elseif turn < -180 then turn = turn + 360 end
  local half = depth * math.tan(math.rad(from.fov) / 2)
  local sx = K.MENU_W / 2 + across / (half * K.MENU_W / K.MENU_H) * (K.MENU_W / 2)
  local sy = K.MENU_H / 2 - up / half * (K.MENU_H / 2)
  local dx, dy, dz = px - to.eye[1], py - to.eye[2], pz - to.eye[3]
  return px, py, pz, turn, sx, sy, 2 * half, math.sqrt(dx * dx + dy * dy + dz * dz)
end

function MenuScene.Avatar()
  local kz = struct("Kizuna", global("menu_scene_kizuna"))
  local hdl = field(kz, "Avatar")
  if type(hdl) ~= "number" or hdl == 0 then return 0, 0, 0 end
  local okr, rec = pcall(VRFW.character.record, hdl)
  local card = okr and type(rec) == "table" and tonumber(rec.param) or 0
  local okb, base = pcall(VRFW.character.base_of, card)
  base = okb and tonumber(base) or 0
  info(string.format("avatar: handle 0x%08X, card 0x%08X, chara_base 0x%08X", hdl, card, base))
  return base, card, hdl
end

local pending = nil                 -- { action, at, back_to }
-- the menu an action ends in, whose Back may be sent elsewhere (the declaration's `return`)
local ACTION_MENU = { chronicle_map = "chronicle_mode_top_menu" }
local back_to = {}

-- the `return` of the running scene's declarations of an action (a tile action or a hotspot), "" = none
local function declared_return(action)
  local s = by_key[run.key or ""]
  if not s then return "" end
  for _, a in ipairs(s.actions or {}) do
    if a.action == action and (a.back_to or "") ~= "" then return a.back_to end
  end
  for _, list in pairs(s.hotspots or {}) do
    for _, h in ipairs(list) do
      for _, a in ipairs(h.actions or {}) do
        if a == action and (h.back_to or "") ~= "" then return h.back_to end
      end
    end
  end
  return ""
end

function MenuScene.Pending(action, to)
  action = tostring(action or "")
  if action == "" then
    if pending then info(string.format("pending action %s dropped", pending.action)) end
    pending = nil
    return 1
  end
  pending = { action = action, at = now(), back_to = to ~= nil and tostring(to) or declared_return(action) }
  info(string.format("pending action %s: for the menu after the leave%s", action,
    pending.back_to ~= "" and (", its Back to the " .. pending.back_to) or ""))
  return 1
end

function MenuScene.Take(action)
  action = tostring(action or "")
  if not pending or pending.action ~= action then return 0 end
  local age = now() - pending.at
  local to = pending.back_to or ""
  pending = nil
  if age > K.PENDING_MS then
    info(string.format("pending action %s too old (%d ms): dropped", action, math.floor(age)))
    return 0
  end
  local menu = ACTION_MENU[action]
  if to ~= "" and menu then
    back_to[menu] = to
    info(string.format("pending action %s taken after %d ms; the next %s goes back to the %s", action, math.floor(age), menu, to))
  else
    info(string.format("pending action %s taken after %d ms", action, math.floor(age)))
  end
  return 1
end

function MenuScene.Return(menu)
  menu = tostring(menu or "")
  local to = back_to[menu]
  if not to then return "" end
  back_to[menu] = nil
  info(string.format("%s: back to the %s (the action's return)", menu, to))
  return to
end

local come_back = nil
function MenuScene.ComeBack(key, mode)
  key = tostring(key or "")
  if mode ~= nil then
    come_back = { key = key, mode = tonumber(mode) or -1 }
    info(string.format("%s: a return to the title opens on mode %s", key, tostring(mode)))
    return come_back.mode
  end
  if not come_back or come_back.key ~= key then return -1 end
  local m = come_back.mode
  come_back = nil
  return m
end

-- CMND_VRFW_MENU_SCENE_FOR(menu) -> key | ""
function MenuScene.For(menu)
  if run.failed or not live then return "" end
  menu = tostring(menu or "")
  return selected[menu] or by_menu[menu] or ""
end

-- the scenes a press walked into (CMND_VRFW_MENU_SCENE_WALK): menu -> key, until the main menu over it leaves for a mode
local walked = {}

-- The black cover of a reset into walkable scene `key` (a main menu entry, Back to walking): held now, kept through the
-- reset (the game:reset handler), handed to the run when the title asks for the scene. Answers the log's words.
local function entry_cover_hold(key)
  local okc, why = cover_hold()
  run.entry_cover = okc and { key = key, at = now() } or nil
  if run.entry_cover then state_news() end   -- its time limit runs: the pollers watch it (MenuScene.State's 7th value)
  return okc and "black cover held through the reset" or ("no black cover: " .. tostring(why))
end

-- The black cover of a straight reset into a menu without a scene (VRFW.reset.straight `cover`): a plain fade to black
-- ends with the bright-fade object the reset replaces, and the engine's grey clear colour showed until the menu's first
-- fade. Held now, kept through that one reset, released by the menu ("uncover_reset") or after K.RESET_COVER_MS.
local function reset_cover_release(why)
  if run.reset_cover == nil then return end
  run.reset_cover = nil
  cover_release(why)
end

local function reset_cover_hold()
  local okc, why = cover_hold()
  if not okc then
    warn("no black cover for the straight reset: " .. tostring(why))
    return false
  end
  run.reset_cover = { at = now() }
  if VRFW.job.running("menu_scene_reset_cover") then return true end
  VRFW.job.start("menu_scene_reset_cover", function()
    while run.reset_cover ~= nil do
      if now() - run.reset_cover.at > K.RESET_COVER_MS then
        reset_cover_release("the menu of the straight reset never lifted it")
        return
      end
      VRFW.job.step()
    end
  end)
  return true
end

-- CMND_VRFW_MENU_SCENE_WALK(key, faded) -> 1 | 2, seconds | 0, why: a main menu entry walks into a selectable walkable
-- scene. The scene is its menu's for this session (a match started while walking comes back to it) until its main menu
-- leaves for another mode; the game resets straight to the title (no press start), which asks the scene and walks in.
-- Pressed on the main menu over that same scene, it walks again (as Back). Answered 2, seconds (the scene's
-- walk_entry_fade_seconds) when faded is not 1: the press fades the main menu to black over that long and sends it again
-- with faded = 1. The black cover is held before the reset and kept through it (the game:reset handler), so the reset,
-- the title and the load are never seen: the field fades in once it is up, as the retail field entries.
-- With on_title = 1 the caller is the scene's own main menu (title_menu_2), whose title can take the scene's request
-- at once: the answer is 3 and the menu goes on itself, with no reset (2026-11-21, the owner's «straight to the hub»).
-- On the plain main menu (idle) the scene becomes the menu's for the session, the black cover is held and the menu asks
-- its own title for the scene (Options, the save in memory, the map), as after a reset but without the reset, the
-- title and the save read. On the main menu over that same scene (up) no fade comes first: the menu walks on where the
-- walker stood, as Back does. The menu that cannot go on sends the command again without on_title: the reset.
-- Every refusal is a WARN with its reason (a press that does nothing must say why in the log).
function MenuScene.Walk(key, faded, on_title)
  key = tostring(key or "")
  local function refuse(why)
    warn(string.format("CMND_VRFW_MENU_SCENE_WALK(%s) refused: %s", key, why))
    return 0, why
  end
  local s = by_key[key]
  if not s then
    return refuse("no such scene (never declared, or its declaration was left out at load: see the warnings above)")
  end
  if not s.walk or not s.selectable then return refuse("not a selectable walkable scene") end
  if run.failed then return refuse("the menu scenes failed this session: " .. run.failed) end
  if not live then return refuse(string.format("detour %s not installed: no walkable scene can run", K.HOOK)) end
  if run.state ~= "idle" and run.state ~= "up" then return refuse(string.format("a scene is at %s", run.state)) end
  local own_title = tonumber(on_title) == 1
  if own_title and run.state == "up" and run.key == key then
    info(string.format("%s entered from its main menu entry over the scene: the menu walks on (no fade, no reset)", key))
    return 3
  end
  if tonumber(faded) ~= 1 and s.walk_entry_fade_seconds > 0 then return 2, s.walk_entry_fade_seconds end
  if run.state == "up" and run.key == key then return MenuScene.Rewalk(key) end
  selected[s.menu], walked[s.menu] = key, key
  if own_title and run.state == "idle" then
    local covered = entry_cover_hold(key)
    info(string.format("%s entered from its main menu entry: the menu asks its own title for the scene (no reset; %s)", key,
      covered))
    return 3
  end
  local nps = write_no_press_start()
  local covered = entry_cover_hold(key)
  info(string.format("%s entered from its main menu entry: the game resets to walk it (no press-start %s; %s)", key,
    tostring(nps), covered))
  local ok, err = pcall(VRFW.call, "MenuScene.GameReset")
  if not ok then
    run.entry_cover = nil
    cover_release("the entry's reset failed")
    selected[s.menu], walked[s.menu] = nil, nil
    return refuse("GameReset failed: " .. tostring(err))
  end
  return 1
end

-- CMND_VRFW_MENU_SCENE_WALK_END(key) -> 1 | 0, why: a walkable scene entered by CMND_VRFW_MENU_SCENE_WALK is left for
-- somewhere else than its main menu (a mod's way out of the walk, e.g. back to the Chronicle board): the walk session
-- ends, so the next title is its menu's own again and does not walk back in. The caller then resets to where it goes.
function MenuScene.WalkEnd(key)
  key = tostring(key or "")
  local s = by_key[key]
  if not s then
    warn(string.format("CMND_VRFW_MENU_SCENE_WALK_END(%s) refused: no such scene", key))
    return 0, "no such scene"
  end
  if walked[s.menu] ~= key then return 0, "not walked into" end
  walked[s.menu] = nil
  if selected[s.menu] == key then selected[s.menu] = nil end
  info(string.format("%s: the walk ends (left for another place; the next %s is the menu's own)", key, s.menu))
  return 1
end

-- CMND_VRFW_MENU_SCENE_CLOCK() -> weekday (0 Monday .. 6 Sunday), year, month, day: the PC's local date (never UTC)
function MenuScene.Clock()
  local ok, y, m, d = pcall(VRFW.time.local_date)
  if not ok or not y then return nil end
  -- Sakamoto's day of the week (0 = Sunday), turned to 0 = Monday
  local t = { 0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4 }
  local yy = m < 3 and y - 1 or y
  local f = math.floor
  local w = (yy + f(yy / 4) - f(yy / 100) + f(yy / 400) + t[m] + d) % 7
  return (w + 6) % 7, y, m, d
end

-- Queue a scene for the next normal title reset.
function MenuScene.Travel(key, map_id, members, uniform)
  if key == nil or key == "" then
    local s = scene()
    return { key = s and s.key or "", map_id = s and s.map_id or 0, pending = travel_target ~= nil }
  end
  if key == "cancel" then
    -- the straight reset was refused (or never made): the title runs; a root menu's entry stays selected, so the title
    -- loads the scene for it the title's way, its black cover held until the title asks for it
    travel_target = nil
    if root_entry then root_entry.at_reset = false end
    if run.state == "options" then
      if root_entry and run.covered then run.entry_cover = { key = root_entry.key, at = now() } end
      run.key = nil
      set_state("idle", "direct scene reset cancelled")
    end
    return true
  end
  local s = by_key[tostring(key)]
  if not s or run.failed or (run.state ~= "up" and run.state ~= "idle") then return false, "scene unavailable" end
  local map
  map_id = tonumber(map_id) or 0
  if map_id ~= 0 then
    if not s.selectable then return false, "only alternate scenes accept a map override" end
    local names = { s.map }
    for _, name in ipairs(s.travel_maps) do names[#names + 1] = name end
    for _, file in ipairs(VRFW.files.declarations(K.STADIUM_TYPE)) do
      for _, row in ipairs(type(file.data) == "table" and type(file.data.add) == "table" and file.data.add or {}) do
        if type(row.map) == "string" then names[#names + 1] = row.map end
      end
    end
    for _, name in ipairs(names) do
      if D.id_of(name) == Id.unsigned(map_id) then map = name break end
    end
    if not map or map == "" then return false, "unknown map" end
  end
  if s.people == "provided" and (type(members) ~= "string" or members == "") then
    return false, "no people supplied"
  end
  travel_target = { key = s.key, map = map, map_id = map_id, members = members or "", uniform = tonumber(uniform) or 0 }
  return true
end

function MenuScene.ShotTags(key)
  local s = by_key[tostring(key or "")]
  if not s or not cam.on or cam.scene ~= s or not cam.name then return "" end
  local sh = s.shots[cam.name]
  if not sh then return "" end
  local on, off = {}, {}
  for i, id in ipairs(sh.tags_on or {}) do on[i] = id end
  for i, id in ipairs(sh.tags_off or {}) do off[i] = id end
  local left = cam.left and s.shots[cam.left]
  if left and cam.from and now() - cam.at < cam.seconds * 1000 then
    for _, id in ipairs(left.tags_off or {}) do off[#off + 1] = id end
  end
  return { shot = sh.name, on = on, off = off }
end

-- CMND_VRFW_MENU_SCENE(key) -> table | ""
function MenuScene.Get(key)
  local s = by_key[tostring(key or "")]
  if not s then return "" end
  local hide, close = {}, {}
  for i, id in ipairs(s.hide_layers) do hide[i] = id end
  for i, id in ipairs(s.close_menus) do close[i] = id end
  local tags_on, tags_off = {}, {}
  for i, id in ipairs(s.map_tags_on) do tags_on[i] = id end
  for i, id in ipairs(s.map_tags_off) do tags_off[i] = id end
  -- every hotspot's outline tag: off unless its hotspot is selected (the menu switches it)
  local outline_tags, seen_tag = {}, {}
  for _, list in pairs(s.hotspots) do
    for _, h in ipairs(list) do
      if (h.outline_tag or 0) ~= 0 and not seen_tag[h.outline_tag] then
        seen_tag[h.outline_tag] = true
        outline_tags[#outline_tags + 1] = h.outline_tag
      end
    end
  end
  return { outline_tags = outline_tags, key = s.key, map = s.map, map_id = s.map_id, field_mode = s.field_mode, x = s.x, y = s.y, z = s.z, rot = s.rot,
    entry_point = s.entry_point, provided_members = s.provided_members or "", provided_uniform = s.provided_uniform or 0,
    shots_select_modes = s.shots_select_modes and 1 or 0, mode_label = s.mode_label and 1 or 0, mode_label_x = s.mode_label_x, mode_label_y = s.mode_label_y,
    mode_label_scale = s.mode_label_scale, home_shot = s.home_shot,
    hide_layers = hide, close_menus = close, map_tags_on = tags_on, map_tags_off = tags_off, timeout_ms = s.timeout_ms, people = s.people, people_as = s.people_as, guests_as = s.guests_as, spots = #s.spots,
    walk = s.walk and 1 or 0, walk_fade_seconds = s.walk_fade_seconds, remember_position = s.remember_position and 1 or 0,
    entry_story = s.entry_story,
    walk_page_metres = s.walk_page_metres, walk_page_rearm_metres = s.walk_page_rearm_metres,
    walk_talk_facing_degrees = s.walk_talk_facing_degrees,
    walk_player_page = s.walk_player_page and 1 or 0,
    walk_menu_fade_seconds = s.walk_menu_fade_seconds,
    walk_npc_reload_frames = (function()
      local l = {}
      for i, f in ipairs(s.walk_npc_reload_frames) do l[i] = f end
      return l
    end)(),
    walk_pause_rows = (function()
      local r = {}
      for i, n in ipairs(s.walk_pause_rows) do r[i] = n end
      return r
    end)(),
    walk_menu_tabs = (function()
      local l = {}
      for i, t in ipairs(s.walk_menu_tabs) do
        local rows = {}
        for r, row in ipairs(t.rows) do rows[r] = { label = row.label, action = row.action, menu = row.menu, menu_id = row.menu_id } end
        l[i] = { tab = t.tab, key = t.key, opens = t.opens or "", icon = t.icon or "", title = t.title or "", menu = t.menu or "",
          menu_id = t.menu_id or 0, notice = t.notice or "", focus = t.focus and 1 or 0, rows = rows }
      end
      return l
    end)(),
    walk_hud_layers = (function()
      local l = {}
      for i, id in ipairs(s.walk_hud_layers) do l[i] = id end
      return l
    end)(),
    walk_maps = (function()
      local m = {}
      for name, id in pairs(s.walk_maps) do m[name] = id end
      return m
    end)(),
    mod = s.mod,
    walk_overhead_requests = (function()
      local l = {}
      for i, id in ipairs(s.walk_overhead_requests) do l[i] = id end
      return l
    end)(),
    walk_overhead_config = s.walk_overhead_config,
    walk_overhead_maps = (function()
      local m = {}
      for id, name in pairs(s.walk_overhead_maps) do m[name] = id end   -- name -> id, as walk_maps
      return m
    end)(),
    walk_travel_requests = (function()
      local l = {}
      for i, id in ipairs(s.walk_travel_requests) do l[i] = id end
      return l
    end)(),
    walk_travel_menu = s.walk_travel_menu, walk_travel_view = s.walk_travel_view,
    walk_travel_menu_id = Id.unsigned(D.id_of(s.walk_travel_menu) or 0),
    walk_travel_towns = (function()
      local l = {}
      for i, t in ipairs(s.walk_travel_towns) do l[i] = { town = t.town, map = t.map, map_id = t.map_id, menu_id = t.menu_id } end
      return l
    end)(),
    walk_travel_map_menus = (function()
      local l = {}
      for i, m in pairs(s.walk_travel_map_menus) do l[#l + 1] = { map = i, menu = m } end
      return l
    end)(),
    walk_travel_places = (function()
      local l = {}
      for i, id in ipairs(s.walk_travel_places) do l[i] = id end
      return l
    end)(),
    walk_travel_warps = (function()
      local l = {}
      for i, id in ipairs(s.walk_travel_warps) do l[i] = id end
      return l
    end)(),
    walk_travel_hide_layers = (function()
      local l = {}
      for i, id in ipairs(s.walk_travel_hide_layers) do l[i] = id end
      return l
    end)(),
    walk_travel_quests = s.walk_travel_quests and 1 or 0,
    -- the [[VRFW.Menu.ScenePeopleSource]] rows: their game Lua functions (people before the map loads, talk on the walk up)
    sources = (function()
      local l = {}
      for i, src in ipairs(s.sources) do l[i] = { name = src.name, people = src.people, talk = src.talk, talk_on = src.talk_on } end
      return l
    end)(),
    actions = (function()
      local a = {}
      for i, x in ipairs(s.actions) do
        a[i] = { tile = x.tile, action = x.action, shot = x.shot, ms = math.floor(x.seconds * 1000),
          leave_white = x.leave_white and 1 or 0 }
      end
      return a
    end)() }
end

-- CMND_VRFW_MENU_SCENE_HAND_OVER(key) -> 1, map (the walk map the walker is on; 0 = his place is not kept) | 0, why
-- A walkable scene's menu is asked for: the next field frame hands the field over to the title state.
function MenuScene.HandOver(key)
  local s = scene()
  if run.state ~= "walking" or not s or s.key ~= tostring(key or "") then
    return 0, string.format("not walking (state %s, scene %s)", run.state, tostring(run.key))
  end
  if not run.hand_over then
    run.hand_over = true
    arm(true)
    info(string.format("hand-over asked while walking%s", run.away and " (the walker left the walk maps)" or ""))
  end
  return 1, run.away and 0 or (run.map_id or s.map_id)
end

-- CMND_VRFW_MENU_SCENE_NEAR(key, x, y, z) -> handle | 0, metres, source, id, person x, person z | nil: the person of a
-- walkable scene within walk_page_metres of the walker (the nearest) on the walk map he is on: a bank player (his
-- handle) or a source's person (0, then the source's name and the person's id), then where that person stands.
function MenuScene.Near(key, x, y, z)
  local s = scene()
  x, y, z = tonumber(x), tonumber(y), tonumber(z)
  if not s or s.key ~= tostring(key or "") or run.state ~= "walking" or s.walk_page_metres <= 0 or not x or not z then
    return nil
  end
  run.walker_x, run.walker_z = x, z   -- the walker's last place, for the people check (MenuScene.WalkPeopleCheck)
  local map = run.map_id or s.map_id
  local best, best_d
  for _, p in ipairs(bank_people[s.key] or {}) do
    local d = math.sqrt((p.x - x) ^ 2 + (p.z - z) ^ 2)
    -- a person walking a route is not where his spot starts: no page on approach
    -- a touch point has no height: only its ground distance counts
    if not p.moves and (p.map_id or s.map_id) == map and d <= s.walk_page_metres
        and (p.y == nil or math.abs(p.y - (y or 0)) <= s.walk_page_metres)
        and (not best_d or d < best_d) then
      best, best_d = p, d
    end
  end
  if not best then return nil end
  return best.handle or 0, best_d, best.source, best.id, best.x, best.z
end

-- CMND_VRFW_MENU_SCENE_WALK_MAP(key) -> the walk map the walker is on (its id) | 0 (not walking, or he left the walk
-- maps): the map of a place kept from the field (a match started there)
function MenuScene.WalkMap(key)
  local s = scene()
  if run.state ~= "walking" or not s or s.key ~= tostring(key or "") or run.away then return 0 end
  return run.map_id or s.map_id
end

-- CMND_VRFW_MENU_SCENE_ARRIVE(key, map) -> 1 | 0, why: a walkable scene's run arrives on that walk map (a kept place)
-- instead of the scene's own; asked before the map jump.
function MenuScene.Arrive(key, map)
  local s = scene()
  map = tonumber(map)
  if not s or s.key ~= tostring(key or "") or run.state ~= "entering" then
    return 0, string.format("no scene entering (state %s, scene %s)", run.state, tostring(run.key))
  end
  if not map or not walk_map_name(s, map) then
    return 0, string.format("0x%08X is not a walk map of %s", map or 0, s.key)
  end
  run.map_id = map
  info(string.format("arrival on %s (a kept place)", walk_map_name(s, map)))
  -- the people of a kept place's map: built now when they wait (the map loads after this)
  MenuScene.HeadFor(s, walk_map_name(s, map))
  return 1
end

-- CMND_VRFW_MENU_SCENE_REWALK(key) -> 1 | 0, why: Back on the main menu of a walkable scene: the game resets straight
-- to the title (no press start), which asks the scene again; the walker arrives at the place kept at the hand-over.
function MenuScene.Rewalk(key)
  local s = scene()
  if (run.state ~= "up" and run.state ~= "resuming") or not s or not s.walk or s.key ~= tostring(key or "") then
    return 0, string.format("no walkable scene up (state %s, scene %s)", run.state, tostring(run.key))
  end
  local nps = write_no_press_start()
  local covered = entry_cover_hold(s.key)
  info(string.format("Back on the main menu of %s: back to walking (GameReset, no press-start %s; %s)", s.key,
    tostring(nps), covered))
  local ok, err = pcall(VRFW.call, "MenuScene.GameReset")
  if not ok then
    run.entry_cover = nil
    cover_release("the reset failed")
    warn("GameReset failed: " .. tostring(err))
    return 0, tostring(err)
  end
  return 1
end

-- Back walks on and fails: the reset walks again (the way back of MenuScene.Rewalk); no more tries this session.
local function resume_failed(why)
  pcall(VRFW.state.set, K.RESUME_KEY, 0)
  run.resume_failed = why
  warn(string.format("Back without the reset FAILED (%s): the reset walks again; the reset is the way back for the rest of the session", why))
  local nps = write_no_press_start()
  local ok, err = pcall(VRFW.call, "MenuScene.GameReset")
  if not ok then fail("GameReset failed after the failed way back: " .. tostring(err)) end
  info(string.format("back to walking by the reset (no press-start %s)", tostring(nps)))
end

-- TitleMenuState::Update while Back walks on: once its title scene has ended (the step that waits for it, its scene
-- slot empty) the next state of the rpg state machine is the field (rpg state 3), written before the game's own Update
-- decides (it answers true once the save jobs are idle, and the machine then enters MoveMainState over the kept map).
-- Not back within walk_resume_seconds: the reset walks again.
local function on_title_frame(ev)
  if run.state ~= "resuming" then
    pcall(VRFW.state.set, K.RESUME_KEY, 0)
    return nil
  end
  local s, r = scene(), run.resume
  r.frames = r.frames + 1
  if now() - r.at > (s and s.walk_resume_ms or 0) then
    resume_failed(string.format("the field state was not back within %d ms (%d title frame(s), title scene %s)",
      s and s.walk_resume_ms or 0, r.frames, r.wrote and "ended" or "not ended"))
    return nil
  end
  if r.machine_seen == nil then
    r.machine_seen = ev.args[2] == run.machine and "the title state's machine is the kept one"
      or string.format("the title state's machine 0x%X, kept 0x%X", tonumber(ev.args[2]) or 0, tonumber(run.machine) or 0)
  end
  local st = struct("TitleMenuState", ev.args[1])
  local step, slot = field(st, "Step"), field(st, "SceneSlot")
  local mgr = global("menu_scene_scene_manager")
  local gone = slot == K.NO_SCENE_SLOT
    or (slot ~= nil and mgr ~= nil and Memory.read("ptr", mgr + K.SCENE_SLOTS_AT + slot * K.SCENE_SLOT_SIZE) == 0)
  if step ~= K.TITLE_STEP_WAIT_SCENE or not gone then return nil end
  if not write(struct("RpgMachine", run.machine), "NextState", K.RPG_STATE_FIELD) then
    resume_failed("the rpg state machine is not writable")
    return nil
  end
  if not r.wrote then
    r.wrote = true
    local mode, wrote = nil, false
    if run.field_play_mode then mode, wrote = write_play_mode(run.field_play_mode) end
    info(string.format("Back walks on: the title scene ended after %d ms (%d title frame(s)): next state %d (the field); play mode %s -> %s",
      math.floor(now() - r.at), r.frames, K.RPG_STATE_FIELD, tostring(mode), wrote and tostring(run.field_play_mode) or "kept"))
  end
  return nil
end

-- CMND_VRFW_MENU_SCENE_RESUME(key) -> 1 | 0, why: Back on the main menu of a walkable scene, without the reset. The
-- title's Lua ends the title after a 1 (title_main: Continue, the title menus closed, nothing else); its TitleMenuState
-- then hands the rpg state machine back to the field state (MoveMainState) over the map it kept: the walker where he
-- stood, the people, the field HUD (kept open, hidden, under the main menu) and the field mode as they were. 0: the
-- caller resets (MenuScene.Rewalk).
function MenuScene.Resume(key)
  local s = scene()
  if run.state ~= "up" or not s or not s.walk or s.key ~= tostring(key or "") then
    return 0, string.format("no walkable scene up (state %s, scene %s)", run.state, tostring(run.key))
  end
  if run.resume_failed then return 0, "it failed this session: " .. run.resume_failed end
  if not run.machine then return 0, "no rpg state machine kept at the hand-over" end
  if not run.title_hook then
    local ok, done, why = pcall(VRFW.hook.apply, K.TITLE_HOOK)
    if not ok or done ~= true then return 0, string.format("detour %s not installed: %s", K.TITLE_HOOK, tostring(ok and why or done)) end
    run.title_hook = true
  end
  run.resume = { at = now(), frames = 0, wrote = false }
  run.hand_over = false
  set_state("resuming", "Back on the main menu: the title ends, the field state comes back over the kept map (no reset)")
  pcall(VRFW.state.set, K.RESUME_KEY, 1)
  arm(true)
  return 1
end

-- CMND_VRFW_MENU_SCENE_HAND_TO(key, menu) -> 1 | 0, why: a menu of the scene's own menu (the title row's root_menu mode)
-- opens root menu `menu` over the scene's kept map, without the reset: the title closes its main menu and opens `menu` as
-- its top menu, as it opens the Story mode top menu (title_main, MenuScene.RootPending), so the title state and its map
-- stay. The scene must declare that root menu ([[VRFW.Menu.SceneRootMenu]]). 0: the caller takes its own way (the
-- straight reset).
function MenuScene.HandTo(key, menu)
  local s = scene()
  menu = tostring(menu or "")
  if run.state ~= "up" or not s or s.key ~= tostring(key or "") then
    return 0, string.format("no scene up (state %s, scene %s)", run.state, tostring(run.key))
  end
  local rm = s.root_menus[menu]
  if not rm then return 0, string.format("%s declares no root menu %s", s.key, menu) end
  if run.root_menu then return 0, string.format("root menu %s is open over the scene", run.root_menu.menu) end
  pend_root_menu(s, rm)
  info(string.format("%s asked for: the title opens it as its top menu over the kept map (no reset)", menu))
  return 1
end

-- CMND_VRFW_MENU_SCENE_FADE_LAYERS() -> text: the bright-fade layers' alpha now ("layer alpha 0 a, 1 a, …"), for the
-- root menu service's «on screen» line.
function MenuScene.FadeLayers()
  return fade_alphas()
end

-- CMND_VRFW_MENU_SCENE_ROOT_PENDING() -> menu | "": the root menu the title opens as its top menu now (title_main, once,
-- in place of its main menu), with the root menu's play mode written; "" when none is pending.
function MenuScene.RootPending()
  local s, rm, menu = scene(), run.root_menu, run.root_pending
  run.root_pending = nil
  if not s or not rm or menu ~= rm.menu then return "" end
  local mode, wrote = write_play_mode(rm.play_mode)
  info(string.format("root menu %s: the title opens it as its top menu; play mode %s -> %s; bright fade before its open: %s",
    menu, tostring(mode), wrote and tostring(rm.play_mode) or "kept", fade_alphas()))
  return menu
end

-- CMND_VRFW_MENU_SCENE_ROOT_CLOSED(menu) -> 1 | 2 | 0: the title's top menu `menu` closed with the title still up. 1:
-- the scene is the main menu's own (by_menu): its people, shot and play mode come back and the main menu opens again
-- over it. 2: the scene was loaded for the root menu only (MenuScene.RootEnter): the main menu never shows over it, the
-- title leaves the scene (title_main: into the menu a hand-over wrote, else the reset to the game's title). 0: `menu`
-- is no root menu over the scene.
function MenuScene.RootClosed(menu)
  local s, rm = scene(), run.root_menu
  if not s or not rm or rm.menu ~= tostring(menu or "") then return 0 end
  run.root_menu, run.root_pending, run.photo = nil, nil, nil
  Duel.clear()
  actors_news()
  Photo.create_probe(false, "root menu " .. rm.menu .. " closed")
  if by_menu[s.menu] ~= s.key and selected[s.menu] ~= s.key then
    info(string.format("root menu %s closed: %s is not %s's own scene, the title leaves it", rm.menu, s.key, s.menu))
    return 2
  end
  write_play_mode(s.title_play_mode)
  set_shot(s, s.home_shot ~= "" and s.home_shot or s.default_shot, "root menu " .. rm.menu .. " closed")
  info(string.format("root menu %s closed: the main menu opens again over the scene", rm.menu))
  return 1
end

-- CMND_VRFW_MENU_SCENE_HOSTS(menu) -> hosts, loads: hosts = a menu scene may be drawn under menu `menu`: the menu of a
-- scene (its own, or one a main menu entry selected) or a root menu a scene declares ([[VRFW.Menu.SceneRootMenu]]);
-- loads = that scene comes at every open of the menu (false for a root menu declared only with `on_request`);
-- bare = the menu is a declared root menu the game may open with no scene up (the way back after a match), so its scene
-- is handed over to at its open; false for a scene's own menu (the main menu loads its scene itself, never by a
-- hand-over) and for an `on_request` root menu.
function MenuScene.Hosts(menu)
  menu = tostring(menu or "")
  if by_menu[menu] or selected[menu] then return true, true, false end
  local hosts, own, root = false, false, false
  for _, s in ipairs(scenes) do
    local rm = s.root_menus[menu]
    if s.menu == menu then own = true end
    if rm and not rm.on_request then root = true end
    hosts = hosts or rm ~= nil
  end
  if own then return true, true, false end
  if root then return true, true, true end
  return hosts, false, false
end

-- The game's map names by id (map_data m_MapInfoList): "%08X" of the map id -> map name. Kept between starts
-- (VRFW.derived, rebuilt when the game files or the mods change) and held for the session: until 2026-12-05 every
-- root entry parsed the map table and hashed every map name on the game thread (`MenuScene.RootEnter took 49.8 ms`,
-- loader.log 03:01:36). Nil when the table cannot be read.
local map_names
local function game_map_names()
  if map_names ~= nil then return map_names or nil end
  local key = VRFW.table_files.file_name(VRFW.table_files.MAP_DATA)
  local ok, t = pcall(VRFW.derived, "menu_scene.map_names", { key }, function()
    local rows = VRFW.table.raw(key, "m_MapInfoList", { K.MAP_NAME_COL })
    local out = {}
    for _, r in ipairs(rows) do
      local name = r[K.MAP_NAME_COL]
      if type(name) == "table" then name = name[1] end
      if type(name) == "string" then out[string.format("%08X", Id.unsigned(D.id_of(name) or 0))] = name end
    end
    return out
  end)
  if not ok or type(t) ~= "table" then
    warn(string.format("the game's map table %s not read (%s): no home stadium map this session", tostring(key), tostring(t)))
    map_names = false
    return nil
  end
  map_names = t
  return t
end

-- The name of the game's map whose id is `map_id` (map_data m_MapInfoList), nil when no map of the game has it.
local function game_map_name(map_id)
  local names = game_map_names()
  return names and names[string.format("%08X", Id.unsigned(map_id))] or nil
end

-- `map_from = "home_stadium"`: this load's map is the active team's home stadium (`home`, the map id the main menu read
-- from VRFW.home_stadium.of), else the declared `map`. The spots on the scene's map move with it.
local function apply_map_from(s, home)
  if s.map_from ~= "home_stadium" then return end
  local want, why = s.declared_map, "no home stadium set: the declared map"
  home = Id.unsigned(tonumber(home) or 0)
  if home ~= 0 then
    local name = game_map_name(home)
    if name then
      want, why = name, string.format("the active team's home stadium 0x%08X", home)
    else
      why = string.format("home stadium 0x%08X is no map of the game's map table: the declared map", home)
    end
  end
  local old = s.map
  s.map, s.map_id = want, D.id_of(want)
  for _, sp in pairs(s.spots) do
    if sp.map == old then sp.map, sp.map_id = s.map, s.map_id end
  end
  info(string.format("%s: map %s (%s)", s.key, s.map, why))
end

-- CMND_VRFW_MENU_SCENE_ROOT_ENTER(menu[, home]) -> key | "", why: with no scene up, the main menu (title_menu_2) loads the scene
-- that declares root menu `menu` ([[VRFW.Menu.SceneRootMenu]], the first in load order) as its own scene for this once:
-- its title asks for it (Options, the map), the black cover held, and the field hands over to the title, which opens
-- `menu` as its top menu (MenuScene.HandOverNow, MenuScene.RootPending). "" when no scene declares it or a scene is not idle: the caller takes its own way (the reset).
-- `home`: the active team's home stadium (map id, 0 = none), for a scene with `map_from = "home_stadium"`.
-- `menu`: the root menu's registry name or its crc32 (a way back knows only the crc32 of its host's root menu).
-- `way`: how the scene loader (Options, `setting_top_menu`) opens without the title (docs/framework/menu-scene.md «A way
-- back into a scene's root menu»): ROOT_WAY.hand_over = the open root menu hands over to it now (no reset: the run is at
-- `options` at once), ROOT_WAY.reset = the carried game's straight reset opens it (the run goes to `options` at that
-- reset); none = the title loads the scene (it reads the save). MenuScene.Travel("cancel") takes a straight way back.
-- `asked` = true: the menu itself asks for its scene; a root menu declared with `on_request` is refused without it. A
-- scene's key: the menu asks for that scene (a root menu more than one scene declares).
function MenuScene.RootEnter(menu, home, way, asked)
  local wanted = tonumber(menu)
  menu = tostring(menu or "")
  if run.failed or not live then return "", "the menu scenes are off this session" end
  if run.state ~= "idle" then return "", string.format("a scene is at %s", run.state) end
  for _, s in ipairs(scenes) do
    local rm = s.root_menus[menu]
    if rm == nil and wanted ~= nil then
      for name, r in pairs(s.root_menus) do
        if Id.unsigned(D.id_of(name) or 0) == Id.unsigned(wanted) then rm, menu = r, name end
      end
    end
    if rm and (asked == s.key or asked == true or not asked and not rm.on_request) then
      apply_map_from(s, home)
      selected[s.menu], root_entry = s.key, { key = s.key, rm = rm, at_reset = way == ROOT_WAY.reset }
      local covered = entry_cover_hold(s.key)
      if way == ROOT_WAY.hand_over then
        info(string.format("%s loads for root menu %s: handed over to the scene loader (no reset, no title; %s)", s.key, menu, covered))
        begin_run(s)
        set_state("options", "root menu " .. menu .. ": the hand-over opens Options straight")
      elseif way == ROOT_WAY.reset then
        info(string.format("%s loads for root menu %s: the carried game's straight reset opens the scene loader (no title; %s)", s.key, menu, covered))
      else
        info(string.format("%s loads for root menu %s: the main menu asks for it (%s)", s.key, menu, covered))
      end
      return s.key
    end
  end
  return "", "no scene loads for root menu " .. menu .. " now"
end

-- CMND_VRFW_MENU_SCENE_ROOT_MENU(menu) -> table | "": the root menu `menu` the title opened over the scene as its top menu
-- (MenuScene.HandTo or MenuScene.RootEnter), asked by the menu once its layers exist (Features/MenuEngine/Patches/all/072_menu_scene_root_menu.lua):
-- { key, hide_layers } with the scene taken up and the camera on the root menu's shot; "" when `menu` is not such a
-- root menu now. The root menu calls it once, when its layers exist.
function MenuScene.RootMenu(menu)
  local s, rm = scene(), run.root_menu
  if (run.state ~= "switching" and run.state ~= "up") or not s or not rm or rm.menu ~= tostring(menu or "") then return "" end
  if run.state == "switching" then
    set_state("up", string.format("root menu %s up over the kept map", rm.menu))
  end
  -- its team photo: the scene's actors stand as it while the menu is up (MenuScene.Actors)
  run.photo = nil
  Duel.clear()
  if rm.photo ~= "" then
    if s.photos and s.photos[rm.photo] then
      run.photo = rm.photo
      Photo.lines_probe(s)
      Photo.create_probe(true, "root menu " .. rm.menu .. ", photo " .. rm.photo)
    else
      warn(string.format("%s: root menu %s names photo %s, which the scene does not declare: the people keep their spots", s.key, rm.menu, rm.photo))
    end
  end
  actors_news()
  info(string.format("root menu %s up: bright fade at its first frame (the cover's layer 1 still held): %s", rm.menu,
    fade_alphas()))
  -- a photo of scene actors: the menu keeps the room (bright-fade layer 1) black until its first set stands, then fades
  -- it in over actor_fade_seconds (072_menu_scene_root_menu.lua): the team comes in with the stadium
  local people = run.photo ~= nil and s.people_as == "actors"
  cover_release("the root menu is up", people)
  if rm.shot ~= "" and s.shots[rm.shot] then
    set_shot(s, rm.shot, "root menu " .. rm.menu)
  end
  -- the light once, for the clock now (the field mode's `clock`: a local clock gives the PC's hour); no relight after
  local lit, lit_err = pcall(VRFW.call, "MenuScene.LightApply")
  info(string.format("root menu %s up: light applied for the clock now%s", rm.menu, lit and "" or (" (failed: " .. tostring(lit_err) .. ")")))
  local hide, close = {}, {}
  for i, id in ipairs(rm.hide_layers) do hide[i] = id end
  for i, id in ipairs(s.close_menus) do close[i] = id end
  return { key = s.key, hide_layers = hide, close_menus = close, people = people and 1 or 0,
    room_fade_seconds = people and s.actor_fade_seconds or 0, on_request = rm.on_request }
end

-- The states of an entry that are black (the title closed, the field not handed over yet).
local ENTRY_STATES = { requested = true, options = true, entering = true, loading = true }

-- The longest the run may stay in an entry state: the scene's timeout_seconds + stuck_margin_seconds, and in loading
-- also the wait once the map is up (settle_frames, or people_seconds with people). In loading it counts again from the
-- field state's first frame once that came (the map's files are loaded by then; timeout_seconds counts from it too).
local function entry_limit_ms(s, state)
  local limit = s.timeout_ms + s.stuck_margin_ms
  if state == "loading" then
    limit = limit + math.max(s.settle_frames * 1000 / 60, s.people_seconds * 1000)
  end
  return limit
end

-- The last way out of a black entry, whatever else runs (the field detour may never fire): a run past its limit is
-- failed for the session, the black cover released and the game reset to the retail title. Every MenuScene.State
-- poll calls it (title_menu_2 every frame while the answer's 7th value says a limit runs; title_main, setting_top_menu
-- and the field HUD while they run).
local function leave_if_stuck(t)
  local s = scene()
  if not s or not ENTRY_STATES[run.state] then return end
  local from = run.state == "loading" and run.field_at or run.since
  local age, limit = math.floor(t - from), entry_limit_ms(s, run.state)
  if age <= limit then return end
  cover_release(string.format("stuck at %s", run.state))
  back_to_title(string.format("uncovered after %d ms (limit %d ms: timeout_seconds + stuck_margin_seconds%s)",
    age, math.floor(limit), run.state == "loading" and " + the map-up wait" or ""))
end

function MenuScene.State()
  local t = now()
  if run.covered and run.state == "switching" and t - run.since > 6000 then
    cover_release(string.format("%s did not open within 6 s of the hand-over", run.root_menu and run.root_menu.menu or "the main menu"))
  end
  local ec = run.entry_cover
  if ec and run.state == "idle" and by_key[ec.key] and t - ec.at > by_key[ec.key].timeout_ms then
    run.entry_cover = nil
    cover_release(string.format("the title did not ask for %s within timeout_seconds of the entry's reset", ec.key))
  end
  leave_if_stuck(t)
  -- 7th value: 1 while a time limit above runs (an entry state, the hand-over, an entry's black cover): only then must
  -- a poller ask every frame; else the state feed tells each change (VRFW.menu_scene.on_state)
  local watch = (ENTRY_STATES[run.state] or run.state == "switching" or run.entry_cover ~= nil) and 1 or 0
  return run.state, run.key or "", math.floor(t - run.since), run.requested > 0 and math.floor(t - run.requested) or 0,
    run.failed and 1 or 0, (run.state == "loading" and (run.settle or 0) >= 1) and 1 or 0, watch
end

-- CMND_VRFW_MENU_SCENE_SET(state, arg) -> 1 | 0, state
function MenuScene.Set(s, arg)
  s = tostring(s or "")
  if s == "failed" then
    fail(arg or "reported by the game's Lua")
    return 1, run.state
  end
  if s == "cover_reset" then return reset_cover_hold() and 1 or 0, run.state end
  if s == "uncover_reset" then
    reset_cover_release(tostring(arg))
    return 1, run.state
  end
  if s == "uncover" then
    -- The title gave up on the scene (the retail main menu this time): a main menu entry's black cover goes.
    if run.entry_cover and run.state == "idle" then
      run.entry_cover = nil
      cover_release("the title shows the retail main menu: " .. tostring(arg))
    end
    if root_entry and run.state == "idle" then
      -- a scene loaded for a root menu (MenuScene.RootEnter) is not loaded after all: the next title is its menu's own
      local s = by_key[root_entry.key]
      if s and selected[s.menu] == s.key and by_menu[s.menu] ~= s.key then selected[s.menu] = nil end
      info(string.format("%s: not loaded for root menu %s (%s)", root_entry.key, root_entry.rm.menu, tostring(arg)))
      root_entry = nil
    end
    return 1, run.state
  end
  if s == run.state then return 1, run.state end
  local prev = PREVIOUS[s]
  if prev == nil then
    warn(string.format("unknown step %q (arg %s): refused", s, tostring(arg)))
    return 0, run.state
  end
  if run.state ~= prev then
    warn(string.format("step %s refused: the run is at %s (expected %s)", s, run.state, prev))
    return 0, run.state
  end
  if s == "requested" then
    local key = tostring(arg or "")
    if run.failed or not by_key[key] then
      warn(string.format("request for %q refused (%s)", key, run.failed and ("failed this session: " .. run.failed) or "unknown scene"))
      return 0, run.state
    end
    begin_run(by_key[key])
  end
  set_state(s, arg ~= nil and tostring(arg) or nil)
  if s == "leaving" then
    -- the main menu over a walked-into scene leaves for another mode: that mode ends on the plain main menu
    local sc = scene()
    if sc and walked[sc.menu] == sc.key then
      walked[sc.menu] = nil
      if selected[sc.menu] == sc.key then selected[sc.menu] = nil end
      info(string.format("%s: its main menu left for another mode: the walk ends (the next %s is the menu's own)", sc.key,
        sc.menu))
    end
  end
  if s == "up" then
    if next(back_to) then
      info("returns dropped: a scene is up")
      back_to = {}
    end
    cover_release("the main menu is up")
    spawn_radius(scene())
  end
  if s == "loading" then
    arm(true)
    local okc, why = cover_hold()
    info(okc and "black cover held while the field settles" or ("no black cover (" .. tostring(why) .. "): the field may show before the menu"))
  end
  return 1, run.state
end

cover_release_early = cover_release

start()
prepare_walk_files()

-- the field's frames are heard only while the detour is installed (a scene is declared)
if live then
  VRFW.on("hook:" .. K.HOOK, on_field_frame)
  -- the photo's create probe (installed at its first use, Photo.create_probe)
  VRFW.on("hook:" .. Photo.PROBE_HOOK, Photo.on_create)
  -- Back walks on (MenuScene.Resume applies the detour at its first use)
  VRFW.on("hook:" .. K.TITLE_HOOK, on_title_frame)
  -- the camera detour only when a scene declares shots
  local shots = false
  for _, s in ipairs(scenes) do
    if s.camera_crc ~= 0 then shots = true end
  end
  if shots then
    local ok, done, why = pcall(VRFW.hook.apply, K.CAM_HOOK)
    cam.hook = ok and done == true
    if cam.hook then
      VRFW.on("hook:" .. K.CAM_HOOK, on_camera_view)
    else
      warn(string.format("detour %s not installed (%s): no shots", K.CAM_HOOK, tostring(ok and why or done)))
    end
  end
end
