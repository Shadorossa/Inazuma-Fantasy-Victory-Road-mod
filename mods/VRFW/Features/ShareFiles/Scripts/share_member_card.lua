-- vrfw: order = 780
-- VRFW's scripts of Teams ShareFiles: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
-- The card part of a shared file's member ([[VRFW.Share.MemberInfo]] of Features/ShareFiles/MemberInfo/card.toml, docs/framework/share-files.md):
-- what one owned card has reached, read from his save record. Information only: an import never writes it back.

ShareMember = ShareMember or {}

local u32 = VRFW.ids.unsigned
local _, warn = VRFW.logger("share member card")

-- The size of one i32 trained point and of one u32 equipment cell in the record.
local STAT_BYTES, CELL_BYTES = 4, 4
-- The equipment cells of a record (equip_inv_info: shoes, bracelet, pendant, special, costume).
local EQUIPMENT_CELLS = 5

-- The record offsets the answer reads (profile struct CharaData), read once; false when one is missing on this build.
local OFFSETS = nil
local function offsets()
  if OFFSETS == nil then
    local found, missing = VRFW.game.fields({
      experience = "CharaData.Experience", rarity_experience = "CharaData.RarityExperience", trained = "CharaData.TrainedPoints",
      equipment = "CharaData.Equipment", item = "InventoryRecord.Item",
    })
    if not found then warn("the game profile has no field " .. tostring(missing) .. ": team files carry no card progress") end
    OFFSETS = found or false
  end
  return OFFSETS or nil
end

-- The trained points of the record at `record` (one per game stat, engine order); nil when one is unreadable.
local function trained_points(record, at)
  local points, any = {}, false
  for i = 0, VRFW.character.stats.INDEX.speed do
    local v = VRFW.memory.read("i32", record + at + i * STAT_BYTES)
    if v == nil then return nil end
    points[i + 1] = v
    any = any or v ~= 0
  end
  return any and points or nil
end

-- The items the record at `record` wears, one per equipment cell (VRFW.share.id_ref, 0 = an empty cell); nil when he
-- wears none or the inventory cannot be read.
local function equipment(record, o)
  local ok, items = pcall(VRFW.game.board_items)
  if not ok or not items then return nil end
  local out, any = {}, false
  for i = 0, EQUIPMENT_CELLS - 1 do
    local inv = VRFW.memory.read("u32", record + o.equipment + i * CELL_BYTES) or 0
    local item = 0
    if inv ~= 0 then
      local okr, p = pcall(VRFW.call, "Board.InvRecord", items, inv)
      item = (okr and VRFW.memory.is_pointer(p)) and (VRFW.memory.read("u32", p + o.item) or 0) or 0
    end
    out[i + 1] = VRFW.share.id_ref("item", item)
    any = any or item ~= 0
  end
  return any and out or nil
end

--- The [exports] function ShareMember.Card(handle): what owned card `handle` has reached and wears, { level,
--- experience, rarity, rarity_experience, trained = { one per stat }, equipment = { one item per cell } }; nil when he
--- has no saved record.
function ShareMember.Card(handle)
  local o = offsets()
  local ok, rec = pcall(VRFW.character.record, u32(handle))
  if not o or not ok or type(rec) ~= "table" or not rec.addr then return nil end
  return {
    level = rec.level,
    experience = VRFW.memory.read("u32", rec.addr + o.experience),
    rarity = rec.rarity,
    rarity_experience = VRFW.memory.read("u32", rec.addr + o.rarity_experience),
    trained = trained_points(rec.addr, o.trained),
    equipment = equipment(rec.addr, o),
  }
end
