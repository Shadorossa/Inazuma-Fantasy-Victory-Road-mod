-- vrfw: order = 1060
-- Walks on maps (VRFW.Map.Walk, docs/framework/map-walk.md): the places, doors and exits the mods give each map, and the
-- gate a walker steps into. The field HUD asks (Patches/rpg_info_window/153_map_walk.lua) and makes the jump.

MapWalk = MapWalk or {}

local D = VRFW.declarations
local Id = VRFW.ids

local info, warn = VRFW.logger("map_walk")

local TYPE = "VRFW.Map.Walk"
local DEFAULTS = "map_walk"                  -- the [defaults.map_walk] table of the options files
local MAP_JUMP_IDLE, MAP_JUMP_DONE = 0, 3    -- ReserveManager.SceneState: no map jump asked, or the last one is over

local maps = nil      -- map id -> { name, entries = { place }, named = { [name] = place }, gates = { gate } }
local arrival = nil   -- where a walker arrives on a map without places: { x, y, z, facing }
local foot_room = 0   -- metres a walker's feet may be under a box and still be in it (uneven ground)
-- the walk and the map the walker was last seen on, and whether he still stands in a gate there: one he arrived in, or the one that
-- already answered, waits until he has left every gate
local seen = { walk = nil, map = 0, inside = true }

-- The `count` numbers of list `list`; an error naming `key` when it has others.
local function numbers(list, count, key)
  if type(list) ~= "table" or #list ~= count then error(string.format("`%s` needs %d numbers", key, count)) end
  return table.unpack(list, 1, count)
end

-- The box of record `r`, ready to test a place against; `what` is "door" or "exit".
local function gate_of(what, r)
  local x, y, z = numbers(r.at, 3, "at")
  local width, height, depth = numbers(r.size, 3, "size")
  if width <= 0 or height <= 0 or depth <= 0 then error("`size` has to be above zero") end
  local turn = math.rad(r.turn or 0)
  return { what = what, name = r.name or "", x = x, y = y, z = z, half_width = width / 2, height = height,
    half_depth = depth / 2, cos = math.cos(turn), sin = math.sin(turn) }
end

-- Whether the place (x, y, z) is in box `g` (turned as a VRFW.Map.Collision solid is).
local function holds(g, x, y, z)
  local dx, dy, dz = x - g.x, y - g.y, z - g.z
  return dy >= -foot_room and dy <= g.height
    and math.abs(dx * g.cos - dz * g.sin) <= g.half_width
    and math.abs(dx * g.sin + dz * g.cos) <= g.half_depth
end

-- Calls `read` for each record of `list`; one that cannot be read is left out with a warning.
local function each(d, key, list, read)
  for i, r in ipairs(list or {}) do
    local ok, why = pcall(read, r)
    if not ok then warn(string.format("%s: %s %d (%s): %s: left out", d.where, key, i, tostring(r.name or ""), tostring(why))) end
  end
end

local function read_record(d)
  local v = d.v
  local id = Id.unsigned(D.id_of(v.map))
  if id == 0 then error("`map` names no map") end
  local map = maps[id] or { name = v.map, entries = {}, named = {}, gates = {} }
  maps[id] = map
  each(d, "entry", v.entry, function(r)
    if map.named[r.name] then error("the map has a place of that name already") end
    local x, y, z = numbers(r.at, 3, "at")
    local place = { x, y, z, r.facing or 0 }
    map.entries[#map.entries + 1], map.named[r.name] = place, place
  end)
  each(d, "door", v.door, function(r)
    local gate = gate_of("door", r)
    gate.to, gate.to_name, gate.entry = Id.unsigned(D.id_of(r.to)), r.to, r.entry
    if gate.to == 0 then error("`to` names no map") end
    map.gates[#map.gates + 1] = gate
  end)
  each(d, "exit", v.exit, function(r) map.gates[#map.gates + 1] = gate_of("exit", r) end)
end

local function load()
  if maps then return end
  maps = {}
  for _, f in ipairs(D.defaults(DEFAULTS)) do
    arrival, foot_room = f.data.arrival or arrival, f.data.foot_room or foot_room
  end
  local schema, why = D.schema(TYPE)
  if not schema then
    warn(why .. ": no walks on maps")
    return
  end
  D.each(D.load(schema, warn), warn, read_record)
  for id, map in pairs(maps) do
    info(string.format("%s (0x%08X): %d place(s), %d door(s) and exit(s)", map.name, id, #map.entries, #map.gates))
  end
end

-- The map the field is on (its last map jump is over), 0 while a jump runs.
local function current_map()
  local manager = VRFW.memory.struct("ReserveManager", VRFW.game.global("menu_scene_reserve_manager"))
  local state = manager and manager.SceneState
  if state ~= MAP_JUMP_IDLE and state ~= MAP_JUMP_DONE then return 0 end
  return Id.unsigned(manager.SceneMap)
end

-- Where a walker arrives on map `id`: at its place `name`, else at its first one, else at the usual arrival.
local function place_of(id, name)
  local map = maps[id]
  if not map then return arrival end
  if name and not map.named[name] then warn(string.format("%s has no place %q: its usual one", map.name, name)) end
  return name and map.named[name] or map.entries[1] or arrival
end

--- CMND_VRFW_MAP_WALK_MAP() -> the id of the map the field is on, 0 while a map jump runs.
function MapWalk.Map()
  return current_map()
end

--- CMND_VRFW_MAP_WALK_GATES() -> how many doors and exits the map the field is on has.
function MapWalk.Gates()
  load()
  local map = maps[current_map()]
  return map and #map.gates or 0
end

--- CMND_VRFW_MAP_WALK_AT(x, y, z, walk) -> nil | "door", map, x, y, z, facing | "exit": the gate the walker just stepped into.
function MapWalk.At(x, y, z, walk)
  load()
  x, y, z = tonumber(x), tonumber(y), tonumber(z)
  local id = current_map()
  local map = maps[id]
  if not map or not (x and y and z) then return nil end
  if seen.map ~= id or seen.walk ~= walk then seen = { walk = walk, map = id, inside = true } end
  local gate
  for _, g in ipairs(map.gates) do
    if holds(g, x, y, z) then gate = g break end
  end
  local was_inside = seen.inside
  seen.inside = gate ~= nil
  if not gate or was_inside then return nil end
  if gate.what == "exit" then
    info(string.format("%s: exit %q", map.name, gate.name))
    return "exit"
  end
  local place = place_of(gate.to, gate.entry)
  if not place then
    warn(string.format("%s: door %q: no place on %s", map.name, gate.name, gate.to_name))
    return nil
  end
  info(string.format("%s: door %q to %s", map.name, gate.name, gate.to_name))
  return "door", gate.to, table.unpack(place, 1, 4)
end

--- CMND_VRFW_MAP_WALK_ENTRY(map, place | nil) -> x, y, z, facing: where a walker arrives on map `map` (an id or a name).
function MapWalk.Entry(map, name)
  load()
  local place = place_of(Id.unsigned(D.id_of(map)), type(name) == "string" and name ~= "" and name or nil)
  if not place then return nil end
  return table.unpack(place, 1, 4)
end

load()
