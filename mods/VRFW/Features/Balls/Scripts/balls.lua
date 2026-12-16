-- Match balls: the declared VRFW.Ball, the one each team set plays with, and the native table that draws it in the match,
-- the events and the technique scenes (docs/framework/ball.md). Only the look on this PC changes: nothing is sent online.

Balls = Balls or {}

local D = VRFW.declarations
local LookPlayers = require "lib/team_loadout/look_players"

local info, warn = VRFW.logger("balls")

local HOOK = "Ball.Create"
-- The native answer table of that hook (Features/Balls/Code/balls.toml): what the game asks for -> the row drawn instead.
local MODEL_TABLE = "Ball.Model"
-- What the game asks for: the match ball's row of the model table, and the character its events play the ball with.
local GAME_BALLS = { VRFW.crc32("b000002"), VRFW.crc32("b000001") }
local WORN_SET_CHANGED = "state:changed:VRFW.team_loadout.worn_set"

local list = {}      -- the declared balls, in list order: { key, item, row }
local by_key = {}    -- ball key -> its entry of `list`
local drawn = nil    -- the key of the ball in the native table ("" = the game's), nil before the first write

-- the save key of team set `set`'s ball; nil for no team set
local function save_key(set)
  local n = math.floor(tonumber(set) or -1)
  return n >= 0 and "ball.team." .. n or nil
end

--- The balls the mods declare, in list order: { { key, item }, … }.
function Balls.List()
  local out = {}
  for i, ball in ipairs(list) do out[i] = { key = ball.key, item = ball.item } end
  return out
end

--- The key of the ball team set `set` plays with; "" = the game's. A saved ball no mod declares now stays in the save and
--- comes back with its mod: until then the team plays with the game's.
function Balls.Get(set)
  local at = save_key(set)
  if at == nil then return "" end
  local ok, key = pcall(VRFW.save.get, at, "")
  if not ok then
    warn(string.format("team %s: its ball could not be read: %s", tostring(set), tostring(key)))
    return ""
  end
  return by_key[key] ~= nil and key or ""
end

-- the native table draws the ball of the team set in use
local function draw()
  local key = Balls.Get(LookPlayers.worn_set())
  if key == drawn then return end
  local entries = {}
  if key ~= "" then
    for i, asked in ipairs(GAME_BALLS) do entries[i] = { asked, by_key[key].row } end
  end
  local ok, err = pcall(VRFW.native.table_replace, MODEL_TABLE, nil, entries)
  if not ok then
    warn("the ball was not changed: " .. tostring(err))
    return
  end
  drawn = key
  info("ball in play: " .. (key ~= "" and key or "the game's"))
end

--- Team set `set` plays with the ball `key` ("" = the game's) from its next match on; true when it is saved.
function Balls.Set(set, key)
  local at = save_key(set)
  if at == nil then return false end
  if key ~= "" and by_key[key] == nil then
    warn(string.format("team %s: no mod declares the ball %s: not saved", tostring(set), tostring(key)))
    return false
  end
  local ok, stored = pcall(VRFW.save.set, at, key ~= "" and key or nil)
  if ok and stored == true then ok, stored = pcall(VRFW.save.commit, at) end
  if not ok or stored ~= true then
    warn(string.format("team %s: its ball was not saved: %s", tostring(set), tostring(stored)))
    return false
  end
  draw()
  return true
end

local function start()
  local schema, why = D.schema("VRFW.Ball")
  if not schema then
    warn(why .. ": every team plays with the game's ball")
    return
  end
  for seq, d in ipairs(D.load(schema, warn)) do
    local ok, item = pcall(VRFW.ids.resolve, VRFW.ids.kinds.item, d.mod .. "." .. d.v.item)
    if ok and item ~= nil then
      list[#list + 1] = { key = d.key, item = item, row = VRFW.crc32(d.v.model), order = d.v.order, seq = seq }
    else
      warn(string.format("%s: no item %s.%s: the ball is left out", d.where, d.mod, d.v.item))
    end
  end
  if #list == 0 then return end
  table.sort(list, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.seq < b.seq
  end)
  for _, ball in ipairs(list) do by_key[ball.key] = ball end
  local ok, done, err = pcall(VRFW.hook.apply, HOOK)
  if not (ok and done == true) then
    warn(string.format("hook %s not installed (%s): every team plays with the game's ball", HOOK, tostring(ok and err or done)))
    return
  end
  info(#list .. " ball(s)")
  VRFW.on(WORN_SET_CHANGED, draw)
  VRFW.on("save:slot_load", draw)
end

start()
