-- The mode change the game itself gives a card: the one of its learn list whose row is in the game's own aura table (a
-- mod's mode change is not). The one time fill of the Mix of the players saved before their cards had it back (owner
-- 2026-12-15) reads it: the Spirit and Mix store (spirit_slots.lua) and the kept builds (player_sets.lua).
local M = {}

local u32 = VRFW.ids.unsigned
local TABLE, ID, TYPE = "skill/aura_skill", "id", "c10"

local game_rows = nil    -- the game's mode change rows (id -> true), read once
local of_param = {}      -- chara_param id -> his mode change, 0 = none

local function rows()
  if game_rows then return game_rows end
  local ok, list = pcall(VRFW.table.game_rows, TABLE, { ID, TYPE })
  if not ok or type(list) ~= "table" then return nil end
  local mode_change, found = VRFW.aura_type("mode_change"), {}
  for _, r in ipairs(list) do
    if r[TYPE] == mode_change then found[u32(r[ID])] = true end
  end
  game_rows = found
  return found
end

--- The game's mode change in the learn list of card `param` (a chara_param id); 0 when it has none, nil while the tables
--- cannot be read.
function M.of(param)
  param = u32(param)
  if of_param[param] then return of_param[param] end
  local game, list = rows(), VRFW.learn.learnset(param)
  if game == nil or list == nil then return nil end
  local move = 0
  for _, entry in ipairs(list or {}) do
    local id = u32(entry.move or 0)
    if game[id] then
      move = id
      break
    end
  end
  of_param[param] = move
  return move
end

return M
