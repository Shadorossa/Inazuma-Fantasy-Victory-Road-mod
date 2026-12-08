-- The Training Field part, script side: the rooms, mazes and levels of Rooms/, Mazes/ and Levels/, the player's spot
-- and progress in the mod's save data, and the commands the field menu (Menus/training_field) and the board node call.

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.TrainingField = VictoryRoadDeluxe.TrainingField or {}
local info, warn = VRFW.logger("training_field")

-- The declaration types the part reads (Framework/Schemas).
local ROOM_TYPE, MAZE_TYPE, LEVEL_TYPE = "VictoryRoadDeluxe.TrainingField.Room", "VictoryRoadDeluxe.TrainingField.Maze",
  "VictoryRoadDeluxe.TrainingField.Level"
-- The keys of the part in the mod's save data, which every part of Victory Road Deluxe shares.
local SPOT_KEY, LEVEL_KEY, FIGHT_KEY = "training_field_spot", "training_field_level", "training_field_fight"
local SCOUTS_KEY = "training_field_scouts"   -- Items/scout_spirits.toml reads it in WhenSaved
local BEATEN_KEY, OVER_KEY, PAID_KEY = "training_field_beaten", "training_field_run_over", "training_field_paid"
-- The walkable rooms' rival of this visit: { level, game } (one of the level's rival games, kept until the next entry).
local WALK_RIVAL_KEY = "training_field_walk_rival"
-- Sets a key of the part and writes it at once: the walkable room's friendly returns to the title, which loads the slot
-- from its file and drops the mod data the game has not saved (the walk back reads the spot, the marks, the fight).
local function keep(key, value)
  VRFW.save.set(key, value)
  VRFW.save.commit(key)
end
local ACE_SLOT = 9   -- the roster slot of the number 10, who stands for his team in the walkable room
local ROSTER_JOB = "training_field_rosters"   -- the team rosters' warm-up (the end of this file)
local ROOMS, MAZES, LEVELS, MATCH = nil, nil, nil, nil

-- Every [[VictoryRoadDeluxe.<kind>]] entry of the files of one declaration type is handed to `take`.
local function read_declarations(type_name, kind, take)
  local ok, files = pcall(VRFW.files.declarations, type_name)
  if not ok then
    warn(type_name .. " could not be read (" .. tostring(files) .. ")")
    return
  end
  for _, file in ipairs(type(files) == "table" and files or {}) do
    local root = type(file.data) == "table" and file.data.VictoryRoadDeluxe or nil
    if type(root) == "table" then
      for _, entry in ipairs(type(root[kind]) == "table" and root[kind] or {}) do
        take(entry, file, root)
      end
    end
  end
end

local function load_rooms()
  if ROOMS ~= nil then return ROOMS end
  ROOMS = {}
  -- the walk cycles every room shares (Rooms/walk_cycles.toml); a room's own cycle list wins
  local cycles = {}
  read_declarations(ROOM_TYPE, "TrainingWalkCycle", function(cycle) cycles[#cycles + 1] = cycle end)
  read_declarations(ROOM_TYPE, "TrainingRoom", function(room)
    if type(room.id) == "string" then
      room.cycle = room.cycle or cycles
      ROOMS[room.id] = room
    end
  end)
  return ROOMS
end

local function load_mazes()
  if MAZES ~= nil then return MAZES end
  MAZES = {}
  read_declarations(MAZE_TYPE, "TrainingMaze", function(maze)
    if type(maze.level) ~= "number" or type(maze.cell) ~= "table" then return end
    local cells = {}
    for _, cell in ipairs(maze.cell) do
      if type(cell.id) == "string" then cells[cell.id] = cell end
    end
    MAZES[maze.level] = { first = maze.first, cells = cells, scout = maze.scout }
  end)
  info("mazes read")
  return MAZES
end

local ENTRY = nil

local function load_levels()
  if LEVELS ~= nil then return LEVELS end
  LEVELS, MATCH = {}, {}
  local n = 0
  read_declarations(LEVEL_TYPE, "TrainingLevel", function(level, file, root)
    if type(root.TrainingMatch) == "table" then MATCH = root.TrainingMatch end
    if type(root.TrainingEntry) == "table" then ENTRY = root.TrainingEntry end
    if type(level.level) == "number" and type(level.rivals) == "table" and #level.rivals > 0 then
      LEVELS[level.level] = level
      n = n + 1
    else
      warn(tostring(file.file) .. ": a level without a number or rivals: left out")
    end
  end)
  info(n .. " level(s) read")
  return LEVELS
end

local function chosen()
  local c = VRFW.save.get(LEVEL_KEY, nil)
  if type(c) ~= "table" then return { level = 1, min = 1 } end
  return c
end

local function beaten_of(level)
  local all = VRFW.save.get(BEATEN_KEY, {})
  local mine = type(all) == "table" and all[tostring(level)] or nil
  return type(mine) == "table" and mine or {}
end

local function cell_of(level, id)
  local maze = load_mazes()[level]
  if maze ~= nil then
    if id == "" then id = maze.first end
    return maze.cells[id], maze
  end
  for _, other in pairs(load_mazes()) do
    local reception = other.cells[other.first]
    if reception ~= nil then
      return { id = "l" .. level .. "_reception", map = reception.map, kind = "reception", depth = -1, doors = {} }, nil
    end
  end
  return nil
end

-- The walkable 3D rooms of a level: the reception's field map and the field map of the level's first room (the room
-- the reception's ride leads to, Mazes/level_N.toml), from the rooms' walk_map (Rooms/). nil, nil without a maze.
local function walk_rooms(maze)
  local reception = maze ~= nil and maze.cells[maze.first] or nil
  local first = reception ~= nil and maze.cells[reception.ride] or nil
  local rooms = load_rooms()
  local hall, room = reception ~= nil and rooms[reception.map] or nil, first ~= nil and rooms[first.map] or nil
  return hall ~= nil and hall.walk_map or nil, room ~= nil and room.walk_map or nil
end

local function door_state(cell, maze, side, beaten)
  local to = type(cell.doors) == "table" and cell.doors[side] or nil
  if to == nil or maze == nil or maze.cells[to] == nil then return nil, "closed" end
  if maze.cells[to].depth < cell.depth or beaten[cell.id] == true then return to, "open" end
  return to, "locked"
end

-- The walkable rooms' rival of this visit (Modes/SouthCirrus/TrainingField/Patches): a game of the level's rival games, picked
-- once and kept in the save, its team at the level's difficulty and the player who stands for it (the number 10, else
-- the last field player of the roster). game, team, card; nil when the level has no rival games.
local function walk_rival(level_no, level)
  local games = type(level) == "table" and level.rivals or nil
  if type(games) ~= "table" or #games == 0 then return nil end
  local kept = VRFW.save.get(WALK_RIVAL_KEY, nil)
  local game = type(kept) == "table" and kept.level == level_no and kept.game or nil
  local known = false
  for _, g in ipairs(games) do known = known or g == game end
  if not known then
    game = games[math.random(1, #games)]
    keep(WALK_RIVAL_KEY, { level = level_no, game = game })
  end
  VRFW.job.finish(ROSTER_JOB)   -- the rosters' warm-up, if a room is asked for before it ended
  local difficulty = type(MATCH) == "table" and MATCH.difficulty or 1
  local team = VRFW.table_files.team(VRFW.crc32(game), difficulty)
  if type(team) ~= "number" or team == 0 then return game, nil, nil end
  local ace, last = nil, nil
  for _, member in ipairs(VRFW.catalogue.members(team)) do
    if member.card ~= 0 and member.slot > 0 and not VRFW.teams.config.is_staff(member.slot) then
      if member.slot == ACE_SLOT then ace = member.card end
      if last == nil or member.slot > last.slot then last = member end
    end
  end
  return game, team, ace or (last and last.card) or nil
end

function VictoryRoadDeluxe.TrainingField.CommandRoom(id)
  local c = chosen()
  local spot = VRFW.save.get(SPOT_KEY, nil)
  if type(spot) ~= "table" or spot.level ~= c.level then spot = nil end
  id = tostring(id or "")
  if id == "" and spot ~= nil then id = spot.room end
  local cell, maze = cell_of(c.level, id)
  if cell == nil then
    warn("no cell " .. tostring(id) .. " in level " .. tostring(c.level))
    return nil
  end
  local room = load_rooms()[cell.map]
  if room == nil then
    warn("no room " .. tostring(cell.map))
    return nil
  end
  local answer = {}
  for k, v in pairs(room) do answer[k] = v end
  answer.cell, answer.kind, answer.ride_to = cell.id, cell.kind, cell.ride
  local beaten = beaten_of(c.level)
  answer.door = {}
  for _, door in ipairs(room.door or {}) do
    local to, state = door_state(cell, maze, door.side, beaten)
    answer.door[#answer.door + 1] = { side = door.side, rect = door.rect, lane = door.lane, gate_sprite = door.gate_sprite,
      to = to, state = state }
  end
  answer.spot = (spot ~= nil and spot.room == cell.id) and spot or nil
  answer.level = c.level
  -- the walkable rooms (Modes/SouthCirrus/TrainingField/Patches): the reception's entrance door leads to the level's first room
  answer.walk_reception, answer.walk_room = walk_rooms(maze)
  answer.level_min = c.min or 1
  answer.level_max = c.max or 999
  local level = load_levels()[c.level]
  answer.match = MATCH
  answer.entry, answer.paid = ENTRY, VRFW.save.get(PAID_KEY, false) == true
  answer.rival_at = nil
  if level ~= nil then
    -- the scout card: the walkable room's rival (Modes/SouthCirrus/TrainingField/Patches)
    answer.rival_games, answer.final_game, answer.scout = level.rivals, level.final, level.scout
    -- the walkable room's rival: the visit's game, its team and the player who stands for it
    answer.walk_game, answer.walk_team, answer.walk_card = walk_rival(c.level, level)
  end
  if cell.kind == "friendly" or cell.kind == "final" then
    if beaten[cell.id] ~= true then answer.rival_at, answer.rival = room.rival_at, cell.kind end
  end
  -- the level's scout replaces his room's rival until he is beaten
  if maze ~= nil and maze.scout == cell.id and level ~= nil and type(level.scout) == "table" then
    local scouts = VRFW.save.get(SCOUTS_KEY, {})
    if type(scouts) ~= "table" or scouts[tostring(c.level)] ~= true then
      answer.rival_at, answer.rival = room.rival_at, "scout"
    end
  end
  local over = VRFW.save.get(OVER_KEY, nil)
  if over == c.level then
    keep(OVER_KEY, nil)
    answer.run_over = true
  end
  return answer
end

-- The reception's robot was paid: its door stays open until the next entry from the board.
function VictoryRoadDeluxe.TrainingField.CommandPay()
  keep(PAID_KEY, true)
  return true
end

-- The walkable room's match was started: the walk it returns to (the friendly's return to the title walks back in)
-- goes on to the Chronicle board at once, as the retail Training Field's match returns to the board. Held by the
-- script, which outlives the match and the game reset; the field HUD takes it on its first walking frame.
local walk_back = false

function VictoryRoadDeluxe.TrainingField.CommandWalkBack(op)
  op = tonumber(op)
  if op == 1 or op == 0 then
    walk_back = op == 1
    return true
  end
  local armed = walk_back
  walk_back = false
  return armed
end

function VictoryRoadDeluxe.TrainingField.CommandSpot(id, x, y, direction)
  keep(SPOT_KEY, { room = tostring(id), level = chosen().level, x = tonumber(x) or 0, y = tonumber(y) or 0,
    direction = tonumber(direction) or 4 })
  return true
end

function VictoryRoadDeluxe.TrainingField.CommandLeave()
  keep(SPOT_KEY, nil)
  return true
end

function VictoryRoadDeluxe.TrainingField.CommandLevel(level, lowest, highest)
  level = math.floor(tonumber(level) or 1)
  keep(LEVEL_KEY, { level = level, min = tonumber(lowest) or 1, max = tonumber(highest) or 999 })
  keep(SPOT_KEY, nil)
  keep(PAID_KEY, nil)
  keep(WALK_RIVAL_KEY, nil)
  info("level " .. level .. ", rival level " .. tostring(lowest) .. "-" .. tostring(highest))
  return true
end

function VictoryRoadDeluxe.TrainingField.CommandFight(kind)
  local spot = VRFW.save.get(SPOT_KEY, nil)
  keep(FIGHT_KEY, { kind = tostring(kind), level = chosen().level, cell = type(spot) == "table" and spot.room or "" })
  return true
end

VRFW.on("script:signal:VRFW.match_result", function()
  local fight = VRFW.save.get(FIGHT_KEY, nil)
  if type(fight) ~= "table" then return end
  keep(FIGHT_KEY, nil)
  local last = VRFW.match.results.last()
  if type(last) ~= "table" then return end
  info("match result (" .. tostring(fight.kind) .. ", " .. tostring(fight.cell) .. "): " .. tostring(last.home_score)
    .. " - " .. tostring(last.away_score))
  if last.won ~= true then return end
  local key = tostring(fight.level)
  if fight.kind == "friendly" then
    local all = VRFW.save.get(BEATEN_KEY, {})
    if type(all) ~= "table" then all = {} end
    all[key] = type(all[key]) == "table" and all[key] or {}
    all[key][fight.cell] = true
    keep(BEATEN_KEY, all)
  elseif fight.kind == "final" then
    local all = VRFW.save.get(BEATEN_KEY, {})
    if type(all) == "table" then
      all[key] = nil
      keep(BEATEN_KEY, all)
    end
    keep(OVER_KEY, fight.level)
    info("level " .. key .. ": final won, the run is over")
  elseif fight.kind == "scout" then
    local scouts = VRFW.save.get(SCOUTS_KEY, {})
    if type(scouts) ~= "table" then scouts = {} end
    scouts[key] = true
    keep(SCOUTS_KEY, scouts)
    local scout = (load_levels()[fight.level] or {}).scout
    info("scout of level " .. key .. " beaten, player " .. tostring(type(scout) == "table" and scout.player))
  end
end)

pcall(load_rooms)
pcall(load_mazes)
pcall(load_levels)

-- The walkable rooms' rival reads the games' table (soccer_game_info) and the team rosters, built ahead so
-- CMND_VICTORYROADDELUXE_TRAINING_FIELD_ROOM only looks them up (built inside that call they used up its CPU budget,
-- 2026-11-21). The games' table is built at the script load; the rosters as a job, a window of member rows a frame (at
-- the load they used up the load's budget and switched the script off, every TRAINING_FIELD command with it, 2026-11-22).
pcall(VRFW.table_files.prepare_games)
VRFW.job.start(ROSTER_JOB, function() VRFW.catalogue.members(0) end)
