-- Album unlocks (docs/mods/basicqol.md, B11): the teams and players of the player album a save has revealed. A row is
-- revealed once a team whose roster holds him was beaten by a source of options.toml [config.album_unlock] `sources`
-- (the team and every player of its roster), or once he was in the club (source "club"). The teams are the team
-- table's (the ones a match is played against). Kept per save slot in album_unlocks.json and never taken back: a later
-- loss, a release or a changed source list locks nothing again. A save with no document yet starts from its own
-- progress (the Chronicle and story wins and the club the album reads at its next opening), so old saves count what
-- they already did.

local Unlocks = {}

local DOC_NAME = "album_unlocks.json"
local DOC_VERSION = 1
-- the sources the album knows: "chronicle" and "story" are read by the album page (VRFW.team_beaten), "match" (any
-- won match, VRFW.match.results) and "club" by the album script
local KNOWN_SOURCES = { chronicle = true, story = true, match = true, club = true }

local u32 = VRFW.ids.unsigned
local _, warn = VRFW.logger("album")

local sources = nil
local teams_per_frame = nil

--- The set of sources of [config.album_unlock] `sources`; an error names the key when it is missing.
function Unlocks.sources()
  if sources == nil then
    local c = VRFW.config("album_unlock")
    if type(c) ~= "table" or type(c.sources) ~= "table" then
      error("options.toml [config.album_unlock] lacks sources (list of text)")
    end
    local set = {}
    for _, name in ipairs(c.sources) do
      if KNOWN_SOURCES[name] then
        set[name] = true
      else
        warn("[config.album_unlock] sources: unknown source " .. tostring(name) .. " left out")
      end
    end
    sources = set
  end
  return sources
end

--- [config.album_unlock] `teams_per_frame`: the teams the album page asks VRFW.team_beaten about in one frame; an error
--- names the key when it is missing.
function Unlocks.teams_per_frame()
  if teams_per_frame == nil then
    local c = VRFW.config("album_unlock")
    local n = type(c) == "table" and tonumber(c.teams_per_frame) or nil
    if n == nil or n < 1 then
      error("options.toml [config.album_unlock] lacks teams_per_frame (a whole number from 1)")
    end
    teams_per_frame = math.floor(n)
  end
  return teams_per_frame
end

-- a list of ids -> a set keyed by the unsigned id (a number: a text key per id allocated a string for each of the
-- thousands of ids at every slot load's decode)
local function set_of(list)
  local out = {}
  for _, v in ipairs(type(list) == "table" and list or {}) do
    local id = u32(v)
    if id ~= 0 then out[id] = true end
  end
  return out
end

-- a set keyed by the unsigned id -> a sorted list of ids
local function list_of(set)
  local out = {}
  for k in pairs(set) do out[#out + 1] = k end
  table.sort(out)
  return out
end

local DOC = VRFW.save.doc.new(DOC_NAME, {
  version = DOC_VERSION,
  stage = true,
  keep_unchanged = true,   -- every change goes through Unlocks.keep: a slot load of the same file keeps the decoded sets
  log = "album unlocks",
  default = function() return { version = DOC_VERSION, teams = {}, players = {} } end,
  decode = function(j) return { version = DOC_VERSION, teams = set_of(j.teams), players = set_of(j.players) } end,
  encode = function(d) return { version = DOC_VERSION, teams = list_of(d.teams), players = list_of(d.players) } end,
})

--- The active save's unlocks: { teams = set, players = set } (keys: the unsigned id, a number).
function Unlocks.doc()
  return (DOC:get())
end

--- True when team `team` is revealed in `doc`.
function Unlocks.team(doc, team)
  return doc.teams[u32(team)] == true
end

--- True when the player whose row is chara_base `base` is revealed in `doc`.
function Unlocks.player(doc, base)
  return doc.players[u32(base)] == true
end

-- the number of ids added to any doc this session: what the album keeps from an opening is read again when it grows
local revision = 0

--- The number of teams and players added to the unlocks this session (a cache of what they reveal is current while
--- this and the doc are the same).
function Unlocks.revision()
  return revision
end

-- adds `id` to `set`; true when it was not there
local function add(set, id)
  local k = u32(id)
  if k == 0 or set[k] then return false end
  set[k] = true
  revision = revision + 1
  return true
end

-- Adds beaten team `team` and the players of its roster (chara_base ids `bases`); the number added.
local function add_team_and_roster(doc, team, bases)
  local added = add(doc.teams, team) and 1 or 0
  for _, b in ipairs(bases) do
    if add(doc.players, b) then added = added + 1 end
  end
  return added
end

--- Adds the teams of `spec` ("team:chronicle won:story won,…", 1 / 0, from the album page) that a source in force
--- reveals, each with the players of its roster (`bases_of(team)`: chara_base ids); the number of teams and players
--- added.
function Unlocks.add_teams(doc, spec, bases_of)
  local src, added = Unlocks.sources(), 0
  for team, chronicle, story in tostring(spec or ""):gmatch("(%d+):(%d):(%d)") do
    if (src.chronicle and chronicle == "1") or (src.story and story == "1") then
      local id = tonumber(team)
      added = added + add_team_and_roster(doc, id, bases_of(id))
    end
  end
  return added
end

--- Adds the players whose rows are the chara_base ids of `bases` when source `source` is in force; the number added.
function Unlocks.add_players(doc, bases, source)
  if not Unlocks.sources()[source] then return 0 end
  local added = 0
  for _, b in ipairs(bases) do
    if add(doc.players, b) then added = added + 1 end
  end
  return added
end

--- Adds team `team` beaten in a match and the players of its roster (chara_base ids `bases`) when the source "match"
--- is in force; the number added.
function Unlocks.add_beaten(doc, team, bases)
  if not Unlocks.sources().match then return 0 end
  return add_team_and_roster(doc, team, bases)
end

--- Keeps `doc` with the active save (staged: it is written with the game's next save); logs a refusal.
function Unlocks.keep(doc)
  local ok, where = DOC:put(doc)
  if not ok then warn("unlocks not kept: " .. tostring(where)) end
  return ok == true
end

return Unlocks
