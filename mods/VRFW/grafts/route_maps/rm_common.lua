-- VRFW route_maps BEGIN VRFW [[VRFW.RouteMap]]
-- New Chronicle board maps (docs/plans/mods/chronicle-portal-maps.md §7): the build adds each map's route row (its own
-- routeMapType) and its arrival warp. A map that shows a chain is entered through the chain's route node: selecting
-- that node is the map change (VRFW.route_maps.portal, the retail warp's own sequence); a map without a chain has an
-- entry warp. This file opens the warps once their prerequisites are won and swaps the map tiles while the character
-- stands on such a map.
VRFW.route_maps = VRFW.route_maps or {}
VRFW.route_maps.data = nil
VRFW.route_maps.CMD = {COUNT = @crc:CMND_VRFW_TEAM_ROUTE_MAP_COUNT@, GET = @crc:CMND_VRFW_TEAM_ROUTE_MAP_GET@}
VRFW.route_maps.CMD_CLEAR = @crc:CMND_GET_CHRONICLE_CLEAR_STATUS@     -- (slot, difficulty)
VRFW.route_maps.CMD_LOCK = @crc:CMND_GET_CHRONICLE_LOCK_STATUS@      -- (slot, difficulty)
VRFW.route_maps.CMD_SET_LOCK = @crc:CMND_SET_CHRONICLE_LOCK_STATUS@  -- (slot, locked, difficulty)
VRFW.route_maps.CMD_PIECE_IDX = 1064555639    -- pieceId -> ok, piece index
VRFW.route_maps.CMD_CHARA_PIECE = 2826407646  -- board command: the character's piece index
VRFW.route_maps.CMD_MAP_TYPE = 3069531246     -- board command (piece index) -> ok, routeMapType of its route
VRFW.route_maps.MAP_LAYER = 283637042         -- vsroute00_01_01_route_map
VRFW.route_maps.OPEN_DIFFICULTY = 1           -- a warp is shown and entered while this difficulty is unlocked (retail OnEnter)
VRFW.route_maps.TILES = 6                     -- the board map's tile grid (6 x 6)

function VRFW.route_maps.log(...)
  VRFW.route_maps.logger = VRFW.route_maps.logger or VRFW.logger.new("VRFW route_maps")
  VRFW.route_maps.logger(...)
end

local function csv(s)
  local out = {}
  for part in string.gmatch(type(s) == "string" and s or "", "[^,]+") do
    out[#out + 1] = tonumber(part)
  end
  return out
end

-- Every map once per VM: {type, entry, arrival, entrySlot, arrivalSlot, entryIsNode, parents, filler = {atlas, sprite}, tiles["r,c"] = {atlas, sprite}}
function VRFW.route_maps.load()
  if VRFW.route_maps.data ~= nil then
    return VRFW.route_maps.data
  end
  VRFW.route_maps.data = {maps = {}, byType = {}}
  local n = VRFW.host.command(VRFW.route_maps.CMD.COUNT)
  if type(n) ~= "number" then
    VRFW.route_maps.log("load: no route map data (count answer", tostring(n), ")")
    return VRFW.route_maps.data
  end
  for i = 0, n - 1 do
    local mapType, entry, arrival, entrySlot, arrivalSlot, parents, fillerAtlas, fillerSprite, tiles, entryIsNode = VRFW.host.command(VRFW.route_maps.CMD.GET, i)
    if type(mapType) == "number" and mapType > 0 then
      local map = {type = mapType, entry = entry, arrival = arrival, entrySlot = entrySlot, arrivalSlot = arrivalSlot, entryIsNode = entryIsNode == 1,
                   parents = {}, filler = {fillerAtlas, fillerSprite}, tiles = {}, tileCount = 0}
      for part in string.gmatch(parents or "", "[^;]+") do
        local s, d = string.match(part, "^(%d+):(.*)$")
        if s ~= nil then
          map.parents[#map.parents + 1] = {slot = tonumber(s), diffs = csv(d)}
        end
      end
      for part in string.gmatch(tiles or "", "[^;]+") do
        local r, c, atlas, sprite = string.match(part, "^(%d+),(%d+),([^,]+),([^,]+)$")
        if r ~= nil then
          map.tiles[r .. "," .. c] = {atlas, sprite}
          map.tileCount = map.tileCount + 1
        end
      end
      VRFW.route_maps.data.maps[#VRFW.route_maps.data.maps + 1] = map
      VRFW.route_maps.data.byType[mapType] = map
      VRFW.route_maps.log("load: map type", mapType, "entry", entry, map.entryIsNode and "(the chain's route node)" or "(entry warp)",
                          "arrival", arrival, "arrival slot", arrivalSlot, "own tiles", map.tileCount)
    end
  end
  VRFW.route_maps.log("load: maps", #VRFW.route_maps.data.maps)
  return VRFW.route_maps.data
end

-- The board index of a piece id, or nil.
function VRFW.route_maps.index_of(piece)
  if type(piece) ~= "number" or piece == 0 then
    return nil
  end
  local ok, found, idx = VRFW.host.try_command(VRFW.route_maps.CMD_PIECE_IDX, piece)
  if ok and found and type(idx) == "number" and idx >= 0 then
    return idx
  end
  return nil
end

-- The routeMapType of the route that holds board piece `idx`, or nil.
function VRFW.route_maps.type_of(idx)
  local ok, found, mapType = pcall(funcLuaMenuVSRouteTownCommand, VRFW.route_maps.CMD_MAP_TYPE, idx)
  if ok and found and type(mapType) == "number" then
    return mapType
  end
  return nil
end

function VRFW.route_maps.ready(map)
  for i = 1, #map.parents do
    local p, won = map.parents[i], false
    for k = 1, #p.diffs do
      if funcLuaCommand(VRFW.route_maps.CMD_CLEAR, p.slot, p.diffs[k]) == true then
        won = true
        break
      end
    end
    if not won then
      return false
    end
  end
  return true
end

-- Opens the warps of every map whose prerequisites are won (board OnInit, after the retail lock set-up): the arrival,
-- and the entry warp of a map without a chain (a chain's route node keeps its own lock rule).
function VRFW.route_maps.sync()
  local data = VRFW.route_maps.load()
  for i = 1, #data.maps do
    local map = data.maps[i]
    if VRFW.route_maps.ready(map) then
      for _, slot in ipairs({map.entrySlot, map.arrivalSlot}) do
        if type(slot) == "number" and slot > 0 and funcLuaCommand(VRFW.route_maps.CMD_LOCK, slot, VRFW.route_maps.OPEN_DIFFICULTY) == true then
          funcLuaCommand(VRFW.route_maps.CMD_SET_LOCK, slot, false, VRFW.route_maps.OPEN_DIFFICULTY)
          VRFW.route_maps.log("open warp: slot", slot, "map type", map.type)
        end
      end
    else
      VRFW.route_maps.log("map type", map.type, "stays closed: its After pieces are not won")
    end
  end
end

-- A chain's route node selected on the board (OpenCommandSelect): when it is the entry of a map whose prerequisites are
-- won, answers the arrival's index, the node's map type and the map's type (the caller runs the retail warp's map change);
-- nil otherwise (the node opens its chain board as before).
function VRFW.route_maps.portal(idx)
  local data = VRFW.route_maps.load()
  for i = 1, #data.maps do
    local map = data.maps[i]
    if map.entryIsNode and VRFW.route_maps.index_of(map.entry) == idx then
      local arrivalIdx = VRFW.route_maps.index_of(map.arrival)
      local fromType, toType = VRFW.route_maps.type_of(idx), VRFW.route_maps.type_of(arrivalIdx or -1)
      if arrivalIdx == nil or fromType == nil or toType == nil then
        VRFW.route_maps.log("portal: chain node", idx, "-> map type", map.type, "NOT entered: arrival", map.arrival, "index", tostring(arrivalIdx),
                            "map types", tostring(fromType), tostring(toType), "(the chain board opens instead)")
        return nil
      end
      if not VRFW.route_maps.ready(map) then
        VRFW.route_maps.log("portal: chain node", idx, "-> map type", map.type, "NOT entered: its After pieces are not won (the chain board opens instead)")
        return nil
      end
      VRFW.route_maps.log("portal: chain node", idx, "(map type", fromType, ") -> arrival", arrivalIdx, "on map type", toType, ": map change")
      return arrivalIdx, fromType, toType
    end
  end
  return nil
end

-- The map the character stands on, or nil on a retail map.
function VRFW.route_maps.active()
  local data = VRFW.route_maps.load()
  if #data.maps == 0 then
    return nil
  end
  local okP, piece = pcall(funcLuaMenuVSRouteTownCommand, VRFW.route_maps.CMD_CHARA_PIECE)
  if not okP or type(piece) ~= "number" or piece < 0 then
    VRFW.route_maps.log("active: no character piece yet (answer", tostring(piece), ")")
    return nil
  end
  local mapType = VRFW.route_maps.type_of(piece)
  VRFW.route_maps.log("active: character piece", piece, "map type", tostring(mapType))
  if mapType == nil then
    return nil
  end
  return data.byType[mapType]
end

-- The map layer's tiles (retail vsroute00_01_01_route_map): each tile its own picture or the filler. Called by the
-- layer's OnSetupLayer and again by SetupTownMap (OnOpenLayer), when the board surely knows the character's piece.
function VRFW.route_maps.setup_tiles(layer, inst)
  local map = VRFW.route_maps.active()
  if map == nil then
    return false
  end
  for i = 0, VRFW.route_maps.TILES - 1 do
    for i2 = 0, VRFW.route_maps.TILES - 1 do
      local pic = map.tiles[i .. "," .. i2] or map.filler
      local gridPath = string.format("#/menu/220_img/vsroute_map/grid_map%d%d.g4tx", i, i2)
      funcLuaMenuCommand(VRFW.commands.SET_SPRITE, layer, CALC_CRC(gridPath), CALC_CRC(string.format("grid_map%d%d", i, i2)), CALC_CRC(string.format("dmy_grid_map%d%d", i, i2)), 0, inst)
      funcLuaMenuCommand(VRFW.commands.SET_SPRITE, layer, CALC_CRC(pic[1]), CALC_CRC(pic[2]), CALC_CRC(string.format("dmy_route_map%d%d", i, i2)), 0, inst)
    end
  end
  VRFW.route_maps.log("tiles: map type", map.type, "layer", layer, "instance", tostring(inst), "own tiles", map.tileCount, "filler", map.filler[1], map.filler[2])
  return true
end
-- VRFW route_maps END
