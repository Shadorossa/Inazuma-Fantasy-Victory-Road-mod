--- Library: the per-slot training save file (training.json): each player's committed luck delta and chosen position.

local Rules = require "lib/training_rules"
local J = VRFW.json

local M = {}

--- The save document's name inside the slot's VictoryRoadDeluxe folder.
M.DOCUMENT = "training.json"

-- the file's format version, and how many committed trainings of one player are remembered
local FILE_VERSION, HISTORY = 1, 8
local GAME_STATS = Rules.GAME_STATS

local function integer(v) return VRFW.value.integer(v, 0) end

-- the key of a player in the file: his handle as eight hex digits
local function player_key(handle)
  local v = VRFW.ids.unsigned(handle)
  return string.format("%04X%04X", math.floor(v / 65536), v % 65536)
end

local function same_points(a, b)
  for i = 1, GAME_STATS do
    if a[i] ~= b[i] then return false end
  end
  return true
end

--- An empty training file.
function M.empty() return { version = FILE_VERSION, chars = {} } end

-- one history entry of the file, or nil when it is malformed
local function read_entry(s)
  if type(s) ~= "table" or type(s.g) ~= "table" then return nil end
  local points = {}
  for i = 1, GAME_STATS do points[i] = integer(s.g[i]) end
  local pos = tonumber(s.pos)
  if not VRFW.rivals.POSITION_KEY[pos] then pos = nil end
  return { g = points, suerte = integer(s.suerte), pos = pos }
end

--- The training file of save slot `slot`, or nil and the reason it cannot be read.
function M.load(slot)
  local text, why = VRFW.save.doc.read_text(M.DOCUMENT, slot)
  if why then return nil, tostring(why) end
  if not text then return M.empty() end
  local j, bad = J.decode(text)
  if type(j) ~= "table" then return nil, "bad JSON: " .. tostring(bad) end
  local f = { version = tonumber(j.version) or FILE_VERSION, chars = {} }
  for key, e in pairs(type(j.chars) == "table" and j.chars or {}) do
    if type(key) == "string" and type(e) == "table" then
      local history = {}
      for _, s in ipairs(type(e.hist) == "table" and e.hist or {}) do
        history[#history + 1] = read_entry(s)
      end
      f.chars[key] = { param_id = integer(e.param_id), hist = history }
    end
  end
  return f
end

--- The JSON text of a training file (players in key order, fields in a fixed order).
function M.encode(f)
  local keys = {}
  for k in pairs(f.chars) do keys[#keys + 1] = k end
  table.sort(keys)
  local chars = {}
  for _, k in ipairs(keys) do
    local e = f.chars[k]
    local history = {}
    for i, s in ipairs(e.hist) do
      local fields = { { "g", J.array(s.g, GAME_STATS) }, { "suerte", s.suerte } }
      if s.pos then fields[#fields + 1] = { "pos", s.pos } end
      history[i] = J.object(fields)
    end
    chars[#chars + 1] = { k, J.object({ { "param_id", e.param_id }, { "hist", J.array(history, #history) } }) }
  end
  return J.encode_described(J.object({ { "version", f.version }, { "chars", J.object(chars) } }))
end

--- Writes training file `f` to save slot `slot`: true, or false and the reason.
function M.save(f, slot)
  local text, why = M.encode(f)
  if not text then return false, why end
  return VRFW.save.doc.write_text(M.DOCUMENT, text, slot)
end

-- the history entry of a player whose trained points are `points`, or nil
local function entry(f, handle, card, points)
  local e = f.chars[player_key(handle)]
  if not e or e.param_id ~= card then return nil end
  for _, s in ipairs(e.hist) do
    if same_points(s.g, points) then return s end
  end
  return nil
end

--- The committed luck delta of a player with trained points `points` (0 when none).
function M.luck(f, handle, card, points)
  local s = entry(f, handle, card, points)
  return s and s.suerte or 0
end

--- The chosen training position of a player with trained points `points`, or nil (his main position).
function M.position(f, handle, card, points)
  local s = entry(f, handle, card, points)
  return s and s.pos or nil
end

--- Records a committed training (newest first, at most HISTORY kept): true when the file changed.
function M.record(f, handle, card, points, luck, pos)
  local key = player_key(handle)
  local e = f.chars[key]
  local fresh = not (e and e.param_id == card)
  if fresh and luck == 0 and pos == nil then return false end
  if fresh then
    e = { param_id = card, hist = {} }
    f.chars[key] = e
  end
  local kept = {}
  for _, s in ipairs(e.hist) do
    if not same_points(s.g, points) then kept[#kept + 1] = s end
  end
  local copy = {}
  for i = 1, GAME_STATS do copy[i] = points[i] end
  table.insert(kept, 1, { g = copy, suerte = luck, pos = pos })
  while #kept > HISTORY do kept[#kept] = nil end
  e.hist = kept
  return true
end

return M
