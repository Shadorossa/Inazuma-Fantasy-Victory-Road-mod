-- Match balls: the declared VRFW.Ball, the one each team set plays with, and the native table that draws it in the match,
-- the events and the technique scenes (docs/framework/ball.md). Only the look on this PC changes: nothing is sent online.

Balls = Balls or {}

local D = VRFW.declarations
local LookPlayers = require "lib/team_loadout/look_players"
local ItemText = require "lib/item_text"

local info, warn = VRFW.logger("balls")

local HOOK = "Ball.Create"
-- The native answer table of that hook (Features/Balls/Code/balls.toml): what the game asks for -> the row drawn instead.
local MODEL_TABLE = "Ball.Model"
-- The hook that gives a ball the effects of the game's match ball, and its table: a ball's row -> the row they are filed under.
local EFFECTS_HOOK, EFFECTS_TABLE = "Ball.Effects", "Ball.Effects"
-- The hook that gives events and technique scenes the ball's own character, and its table: b000001 -> that character.
local SCENE_HOOK, SCENE_TABLE = "Ball.Scene", "Ball.Scene"
-- The characters of the game's ball: the match's, and the one its events and technique scenes play the ball with.
local MATCH_BALL, EVENT_BALL = VRFW.crc32("b000002"), VRFW.crc32("b000001")
local CHARACTERS = "character/chara_base"
local WORN_SET_CHANGED = "state:changed:VRFW.team_loadout.worn_set"

local list = {}      -- the declared balls, in list order: { key, item, row, scene }
local by_key = {}    -- ball key -> its entry of `list`
local asked = { MATCH_BALL, EVENT_BALL }    -- what the game asks its ball by; `start` adds the match ball's model row
local previewed = nil    -- the key of the ball a menu shows meanwhile (Balls.Preview), nil when none does
local described = nil    -- the game language the descriptions of `list` are in, nil before the first read
local drawn = nil    -- the key of the ball in the native table ("" = the game's), nil before the first write
local in_match = false    -- from a match's request to its end
local in_scenes = nil    -- the character in the scenes' table (0 = none), nil before the first write

-- the save key of team set `set`'s ball; nil for no team set
local function save_key(set)
  local n = math.floor(tonumber(set) or -1)
  return n >= 0 and "ball.team." .. n or nil
end

-- writes each ball's description in the game's language, read once per language
local function describe()
  local language = VRFW.files.game_language()
  if language == described then return end
  local items = {}
  for i, ball in ipairs(list) do items[i] = ball.item end
  local texts = ItemText.descriptions(items, language)
  for _, ball in ipairs(list) do ball.description = texts[VRFW.ids.unsigned(ball.item)] or "" end
  described = language
end

--- The balls the mods declare, in list order: { { key, item, model, description }, … } (`model`: its row of the game's
--- model table).
function Balls.List()
  describe()
  local out = {}
  for i, ball in ipairs(list) do
    out[i] = { key = ball.key, item = ball.item, model = ball.row, description = ball.description }
  end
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

-- a match's events and technique scenes load the ball drawn, any other scene the game's
local function draw_scenes()
  local ball = in_match and by_key[drawn] or nil
  local scene = ball ~= nil and ball.scene or 0
  if scene == in_scenes then return end
  local ok, err = pcall(VRFW.native.table_replace, SCENE_TABLE, nil, scene ~= 0 and { { EVENT_BALL, scene } } or {})
  if ok then
    in_scenes = scene
  else
    warn("the ball of the technique scenes was not changed: " .. tostring(err))
  end
end

local function set_match(on)
  in_match = on
  draw_scenes()
end

-- the native table draws the previewed ball, else the one of the team set in use; true when it holds it
local function draw()
  local key = previewed or Balls.Get(LookPlayers.worn_set())
  if key == drawn then return true end
  local entries = {}
  if key ~= "" then
    for i, id in ipairs(asked) do entries[i] = { id, by_key[key].row } end
  end
  local ok, err = pcall(VRFW.native.table_replace, MODEL_TABLE, nil, entries)
  if not ok then
    warn("the ball was not changed: " .. tostring(err))
    return false
  end
  drawn = key
  draw_scenes()
  info((previewed and "ball shown: " or "ball in play: ") .. (key ~= "" and key or "the game's"))
  return true
end

--- A menu shows the ball `key` ("" = the game's) as the character `b000001` until the next call: with no key, the ball
--- of the team set in use is drawn again. A match that starts ends it too. True when the ball is the one asked.
function Balls.Preview(key)
  if key ~= nil and key ~= "" and by_key[key] == nil then
    warn("no mod declares the ball " .. tostring(key) .. ": not shown")
    return false
  end
  previewed = key
  return draw()
end

--- The row of the game's model table of the ball drawn now (the previewed one, else the one of the team set in use); 0 =
--- the game's. A menu that holds the ball's model asks it: a menu model is not made by the hook's object request.
function Balls.Model()
  local ball = by_key[previewed or Balls.Get(LookPlayers.worn_set())]
  return ball ~= nil and ball.row or 0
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

-- The match ball's row of the model table: a match asks its ball by it, not by the character. nil when not found.
local function match_ball_row()
  local ok, rows = pcall(VRFW.table.game_rows, CHARACTERS, { "id", "model" })
  for _, row in ipairs(ok and type(rows) == "table" and rows or {}) do
    if VRFW.ids.unsigned(row.id) == MATCH_BALL then return VRFW.ids.unsigned(row.model) end
  end
  warn("the match ball has no row in " .. CHARACTERS .. (ok and "" or ": " .. tostring(rows)) .. ": matches keep the game's ball")
  return nil
end

-- Every declared ball loads the effects the game files under its own match ball's row `game_row`.
local function share_effects(game_row)
  local entries = {}
  for i, ball in ipairs(list) do entries[i] = { ball.row, game_row } end
  local ok, err = pcall(VRFW.native.table_replace, EFFECTS_TABLE, nil, entries)
  local done
  if ok then ok, done, err = pcall(VRFW.hook.apply, EFFECTS_HOOK) end
  if not ok or done ~= true then
    warn(string.format("hook %s not installed (%s): the declared balls play without shot effects", EFFECTS_HOOK, tostring(err or done)))
  end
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
      list[#list + 1] = { key = d.key, item = item, row = VRFW.crc32(d.v.model),
        scene = VRFW.crc32(d.v.scene), order = d.v.order, seq = seq }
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
  local game_row = match_ball_row()
  if game_row ~= nil then
    asked[#asked + 1] = game_row
    share_effects(game_row)
  end
  local scenes, set, why_not = pcall(VRFW.hook.apply, SCENE_HOOK)
  if not (scenes and set == true) then
    warn(string.format("hook %s not installed (%s): technique scenes may show the game's ball", SCENE_HOOK, tostring(scenes and why_not or set)))
  end
  info(#list .. " ball(s)")
  VRFW.on(WORN_SET_CHANGED, function() draw() end)
  VRFW.on("save:slot_load", function()
    in_match = false
    Balls.Preview(nil)
    draw_scenes()
  end)
  VRFW.on("match:start_request", function()
    if previewed ~= nil then Balls.Preview(nil) end
    set_match(true)
  end)
  VRFW.on("match:end", function() set_match(false) end)
end

start()
