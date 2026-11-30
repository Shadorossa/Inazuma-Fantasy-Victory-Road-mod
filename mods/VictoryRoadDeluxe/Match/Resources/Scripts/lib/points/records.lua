-- The native tables the Spirit plate's rules read (Characters/ExtraSlots/points_rules.toml): one record per key, written
-- only when a field changed, flushed once per frame.

local M = {}

-- Table names by role: per player, per player and move, per team, per aura.
M.PLAYER = VRFW.mod .. ".PointsPlayer"
M.PAIR = VRFW.mod .. ".PointsPair"
M.TEAM = VRFW.mod .. ".PointsTeam"
M.AURA = VRFW.mod .. ".PointsAura"

-- The team key whose fields hold the rules shared by both teams.
M.SHARED_TEAM = 255

local records = {}
local dirty = {}

local function record_of(name, key)
  local by_key = records[name]
  if by_key == nil then
    by_key = {}
    records[name] = by_key
  end
  local text = type(key) == "table" and table.concat(key, ":") or tostring(key)
  local r = by_key[text]
  if r == nil then
    r = { name = name, key = key, text = text, fields = {}, dirty = false }
    by_key[text] = r
  end
  return r
end

-- Sets one field of the record `key` of table `name` (nil removes it); the write waits for `flush`.
function M.set(name, key, field, value)
  local r = record_of(name, key)
  if r.fields[field] == value then return end
  r.fields[field] = value
  if not r.dirty then
    r.dirty = true
    dirty[#dirty + 1] = r
  end
end

-- Writes every changed record to its native table.
function M.flush()
  for i = #dirty, 1, -1 do
    local r = dirty[i]
    dirty[i] = nil
    local by_key = records[r.name]
    if r.dirty and by_key ~= nil and by_key[r.text] == r then
      r.dirty = false
      pcall(VRFW.native.table_set, r.name, r.key, next(r.fields) ~= nil and r.fields or nil)
    end
  end
end

-- Empties the per-match tables (player, move, team) and forgets their records.
function M.clear_match()
  dirty = {}
  for _, name in ipairs({ M.PLAYER, M.PAIR, M.TEAM }) do
    records[name] = {}
    pcall(VRFW.native.table_clear, name)
  end
end

-- Replaces the aura table: `rows` is a list of { aura, fields }.
function M.replace_auras(rows)
  pcall(VRFW.native.table_replace, M.AURA, nil, rows)
end

return M
