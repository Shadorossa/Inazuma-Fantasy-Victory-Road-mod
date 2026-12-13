-- Advanced: The game's chara_param rows in memory (the game root + CharaParams.Table; offsets from the game profile's structs.toml).

local M = {}

local rd = VRFW.memory.read

local GAME_ROOT = "game_root"   -- the built-in game root global

local layout = nil     -- the profile offsets, read once
local index = nil      -- { base = row array pointer, rows = { [card id] = row address } }

local function u32(v)
  return math.floor(tonumber(v) or 0) % 0x100000000
end

-- Returns the profile offsets of the table, nil when one of them does not resolve on this build.
local function offsets()
  if layout ~= nil then return layout or nil end
  local f = VRFW.game.field
  local t = { table = f("CharaParams.Table"), rows = f("CharaParams.Rows"), count = f("CharaParams.Count"),
    size = f("CharaParamRow.Size"), element = f("CharaParamRow.Element") }
  for _, key in ipairs({ "table", "rows", "count", "size", "element" }) do
    if type(t[key]) ~= "number" then
      layout = false
      return nil
    end
  end
  layout = t
  return t
end

-- Returns the row address of every card, rebuilt when the game moved its row array; nil while the table is not loaded.
local function rows()
  local L = offsets()
  if not L then return nil end
  local root = VRFW.game.global(GAME_ROOT)
  local tbl = root and rd("ptr", root + L.table)
  local base = tbl and rd("ptr", tbl + L.rows)
  local n = tbl and rd("i32", tbl + L.rows + L.count)
  if not base or not n or n <= 0 then return nil end
  if index and index.base == base and index.n == n then return index.rows end
  local map = {}
  for i = 0, n - 1 do
    local at = base + i * L.size
    local id = rd("u32", at)
    if id then map[id] = at end
  end
  index = { base = base, n = n, rows = map }
  return map
end

--- Advanced: The element of card `card` in the game's memory; nil when the card or the table is not there.
function M.element(card)
  local map = rows()
  local at = map and map[u32(card)]
  return at and rd("u8", at + layout.element) or nil
end

return M
