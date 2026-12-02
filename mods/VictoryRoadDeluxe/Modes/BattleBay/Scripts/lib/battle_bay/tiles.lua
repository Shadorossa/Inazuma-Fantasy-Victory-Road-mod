-- Victory Road Deluxe, Battle Bay part: the team ids of the grid's mode tiles of Teams/Tiles (the Draft, the Active team, the
-- Personal Teams and the Random team), named by their declaration ids in the part's options. No tile is ever a Campaign rival.
local Tiles = {}

local _, warn = VRFW.logger("VictoryRoadDeluxe.BattleBayTiles")

-- Declaration id -> { team = id or 0, record = the built team (VRFW.teams.members) or nil, why = text when not found }, read once.
local resolved = {}

-- The built team of tile `id` of this mod (VRFW.teams.members: its id, key, formation, level and members); team 0 and
-- the reason when the build made none.
function Tiles.resolve(id)
  local known = resolved[id]
  if known then
    return known
  end
  local team, why = VRFW.teams.members(VRFW.mod .. "." .. tostring(id))
  if type(team) ~= "table" then
    known = { team = 0, why = tostring(why or "no team") }
  else
    known = { team = team.id, record = team, key = team.internal }
  end
  if known.team == 0 then
    warn(string.format("tile %s: %s", tostring(id), known.why))
  end
  resolved[id] = known
  return known
end

-- The Draft tile's declaration id ([config.draft] team).
function Tiles.draft_id()
  return VRFW.strings.trim(tostring(VRFW.config("draft.team", "draft")))
end

-- The Active team tile's declaration id ([config.active_team] team).
function Tiles.active_id()
  return VRFW.strings.trim(tostring(VRFW.config("active_team.team", "active_team")))
end

-- The Random team tile's declaration id ([config.random_tile] team).
function Tiles.random_id()
  return VRFW.strings.trim(tostring(VRFW.config("random_tile.team", "random_team")))
end

-- The dock of a Personal Teams tile that has no team dock and shows only saved team templates.
Tiles.NO_DOCK = -1

-- The Personal Teams tiles: { { id, dock } }, the dock_tiles of [config.active_team] in declaration id order, then its
-- template_tiles in their order with dock Tiles.NO_DOCK.
function Tiles.personal()
  local list = {}
  local docks = VRFW.config("active_team.dock_tiles", {})
  for id, dock in pairs(type(docks) == "table" and docks or {}) do
    if type(dock) == "number" then
      list[#list + 1] = { id = id, dock = math.floor(dock) }
    end
  end
  table.sort(list, function(a, b) return a.id < b.id end)
  local templates = VRFW.config("active_team.template_tiles", {})
  for _, id in ipairs(type(templates) == "table" and templates or {}) do
    if type(id) == "string" then
      list[#list + 1] = { id = id, dock = Tiles.NO_DOCK }
    end
  end
  return list
end

-- The team id of the Draft tile; 0 when it is not declared.
function Tiles.draft_team()
  return Tiles.resolve(Tiles.draft_id()).team
end

-- The team id of the Active team tile; 0 when it is not declared.
function Tiles.active_team()
  return Tiles.resolve(Tiles.active_id()).team
end

-- The set of every tile's team id (team id -> true).
function Tiles.all()
  local set = {}
  local function add(team)
    if team ~= 0 then
      set[team] = true
    end
  end
  add(Tiles.draft_team())
  add(Tiles.active_team())
  add(Tiles.resolve(Tiles.random_id()).team)
  for _, tile in ipairs(Tiles.personal()) do
    add(Tiles.resolve(tile.id).team)
  end
  return set
end

return Tiles
