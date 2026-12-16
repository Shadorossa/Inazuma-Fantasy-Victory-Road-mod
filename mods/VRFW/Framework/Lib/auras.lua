--- Advanced: Library: aura skill rows of aura_skill_config (spirit, armour, miximax moves).
local Id = VRFW.ids
local u32 = Id.unsigned

local STEM = "data/common/gamedata/skill/aura_skill_config"
local ARMOUR, MIXIMAX = 1, 2

local M = {}

local rows = {}        -- id -> { key, type, move, chara, cost, element, card }
local ids = {}         -- aura ids in table order
local by_key = {}      -- key -> id
local armours = nil    -- keshin id -> { armour ids }, from the transform run time (M.armours_of)
local spirit_moves = { [false] = {}, [true] = {} }
local loaded = false

--- Advanced: Reads the aura tables once; true when they are available.
function M.load()
  if loaded then
    return true
  end
  loaded = true
  -- col 0 id, 1 key, 4 cost, 6 own move ("change skill"), 7 aura character, 8 element, 10 auraType, 13 variant card
  local ok, list = pcall(VRFW.table.raw, VRFW.table_files.file_name(STEM), "AURA_CMD_INFO", { 1, 2, 5, 7, 8, 9, 11, 14 })
  if not ok or type(list) ~= "table" then
    VRFW.warn("auras: no aura_skill_config: " .. tostring(list))
    return false
  end
  for _, r in ipairs(list) do
    if type(r[1]) == "number" then
      local id = u32(r[1])
      local row = { key = tostring(r[2] or ""), type = tonumber(r[11]) or 255, move = u32(r[7]), chara = u32(r[8]),
                    cost = tonumber(r[5]) or 0, element = tonumber(r[9]) or 0, card = u32(r[14] or 0) }
      rows[id] = row
      ids[#ids + 1] = id
      if row.key ~= "" then
        by_key[row.key] = id
      end
    end
  end
  local miximax_moves = {}
  for _, id in ipairs(ids) do
    local r = rows[id]
    if r.type == MIXIMAX and r.move ~= 0 then
      miximax_moves[r.move] = true
    end
  end
  for _, id in ipairs(ids) do
    local r = rows[id]
    if r.type ~= MIXIMAX and r.move ~= 0 and not miximax_moves[r.move] then
      spirit_moves[true][r.move] = true
      if r.type ~= ARMOUR then
        spirit_moves[false][r.move] = true
      end
    end
  end
  return true
end

--- Advanced: The aura table row of move `id`; nil when it has none.
function M.row(id)
  return rows[id]
end

--- Advanced: Every move id of the aura table, as an array.
function M.ids()
  return ids
end

--- Advanced: The aura type of move `id`; nil when it has none.
function M.type(id)
  local r = rows[id or 0]
  return r and r.type or nil
end

--- Advanced: The element of move `id` (1 wind, 2 forest, 3 fire, 4 mountain, 5 void); 0 when it has none.
function M.element(id)
  local r = rows[id or 0]
  return r and r.element or 0
end

--- Advanced: The move id of aura key `key` (wsd000040); nil when the aura table has no such row.
function M.id(key)
  return by_key[key]
end

--- Internal: The text key of move `id`.
function M.key(id)
  local r = rows[id or 0]
  if r and r.key ~= "" then
    return r.key
  end
  return string.format("0x%08X", id or 0)
end

--- Internal: The spirit that armour `armour` belongs to, as the match pairs them; nil when it has none.
function M.spirit(armour)
  local spirit = VRFW.form.spirit_of(u32(armour or 0))
  return spirit ~= 0 and spirit or nil
end

--- Advanced: The armours of keshin `keshin`, as an array.
function M.armours_of(keshin)
  if armours == nil then
    local found = {}
    for _, id in ipairs(ids) do
      local spirit = rows[id].type == ARMOUR and M.spirit(id) or nil
      if spirit then
        found[spirit] = found[spirit] or {}
        table.insert(found[spirit], id)
      end
    end
    if next(found) == nil then return {} end     -- the run time has not read its tables yet: asked again next time
    armours = found
  end
  return armours[keshin] or {}
end

--- Advanced: The set of spirit moves (with armour moves when `with_armours` is true).
function M.spirit_moves(with_armours)
  return spirit_moves[with_armours == true]
end

--- Advanced: True when move `id` is a spirit move.
function M.is_spirit_move(id, with_armours)
  return id ~= nil and id ~= 0 and spirit_moves[with_armours == true][id] == true
end

--- Internal: The aura move row of move `id`; nil when it is none.
function M.aura_move(id)
  local r = rows[id or 0]
  if not r then
    return 0
  end
  if r.move ~= 0 then
    return r.move
  end
  local k = M.spirit(id)
  return (k and rows[k] and rows[k].move) or 0
end

return M
