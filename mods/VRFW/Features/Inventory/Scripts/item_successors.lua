-- vrfw: order = 415
-- Item successors: what an item id the save migrations changed is now (docs/framework/item-successors.md). A
-- `game_save_crc` step of number space `item` turns every owned copy of one item into another in the game save, and a
-- `game_save_remove_items` step takes one away; the save is all they rewrite. The stores that keep item ids of their
-- own (a player set's equipment, a shared set file) read them through ItemSuccessors.Of, made from those same steps:
-- one source, so a set never keeps an item the save no longer has. ItemSuccessors.OfPassive is the same for the passive
-- ids: the `game_save_crc` steps that rewrite the passives of the players.

ItemSuccessors = ItemSuccessors or {}

local u32 = VRFW.ids.unsigned
local info, warn = VRFW.logger("item_successors")

local MIGRATION_TYPE = "VRFW.Framework.Migration"
local STEP_PATH = "VRFW.Framework.MigrationStep"
local ITEM_SPACE = "item"
local TURN = "game_save_crc"
local REMOVE = "game_save_remove_items"
-- The save records of a player's passives: a step that names one of them turns passives.
local PASSIVE_RECORD = "lotPassiveSkillID"

-- An id text of a step with registry number `n` filled into its `#` run (the migrations' fill_number): `0x` + `#`s is
-- the number itself, a name is its crc32, `0x<hex>` is that id. nil when the text has another shape.
local function stored_id(text, n)
  if type(text) ~= "string" or text == "" then return nil end
  local hashes = text:match("^0[xX](#+)$")
  if hashes ~= nil then
    return n ~= nil and u32(n % (16 ^ #hashes)) or nil
  end
  if text:find("#", 1, true) then return nil end
  local hex = text:match("^0[xX](%x+)$")
  if hex ~= nil then return u32(tonumber(hex, 16)) end
  return u32(VRFW.crc32(text))
end

-- The pairs of passive step `s` (its `pairs`, else its `from` and `to`) into `passives`; answers how many.
local function passive_pairs(s, passives)
  local list = type(s.pairs) == "table" and s.pairs or { { s.from, s.to } }
  local count = 0
  for _, pair in ipairs(list) do
    local from, to = stored_id(pair[1]), stored_id(pair[2])
    if from ~= nil and to ~= nil then
      passives[from] = to
      count = count + 1
    end
  end
  return count
end

-- `items` and `passives`, each { [old id] = new id (0 = removed) }, of every step of the active mods' migrations, read
-- once.
local MAPS = nil
local function maps()
  if MAPS ~= nil then return MAPS end
  local MAP, PASSIVES = {}, {}
  MAPS = { items = MAP, passives = PASSIVES }
  local ok, files = pcall(VRFW.files.declarations, MIGRATION_TYPE, STEP_PATH)
  if not ok then
    warn("the migrations are not readable (" .. tostring(files) .. "): stored ids are read as they are")
    return MAPS
  end
  local count, passive_count = 0, 0
  for _, f in ipairs(type(files) == "table" and files or {}) do
    local d = type(f) == "table" and f.data or nil
    local steps = type(d) == "table" and type(d.VRFW) == "table" and type(d.VRFW.Framework) == "table" and d.VRFW.Framework.MigrationStep or nil
    for _, s in ipairs(type(steps) == "table" and steps or {}) do
      if type(s) == "table" and s.space == ITEM_SPACE and (s.kind == TURN or s.kind == REMOVE) then
        local n = nil
        if type(s.registry_key) == "string" and s.registry_key ~= "" then
          n = VRFW.ids.resolve(VRFW.ids.kinds.item, s.registry_key)
        end
        local from = stored_id(s.from, n)
        local to = s.kind == REMOVE and 0 or stored_id(s.to, n)
        if from ~= nil and to ~= nil then
          MAP[from] = to
          count = count + 1
        elseif n ~= nil or s.registry_key == nil then
          warn(string.format("%s (%s): step %s of %s is not an item id pair this reader knows: left out",
            tostring(f.file), tostring(f.mod), tostring(s.kind), tostring(s.registry_key or s.from)))
        end
      elseif type(s) == "table" and s.kind == TURN and VRFW.lists.contains(s.records, PASSIVE_RECORD) then
        passive_count = passive_count + passive_pairs(s, PASSIVES)
      end
    end
  end
  info(string.format("%d item id(s) and %d passive id(s) the migrations turned or removed", count, passive_count))
  return MAPS
end

-- The id that stands for `stored` now in `m`, followed to the last one.
local function now_of(m, stored)
  local id = u32(tonumber(stored) or 0)
  local seen = {}
  while id ~= 0 and m[id] ~= nil and not seen[id] do
    seen[id] = true
    id = m[id]
  end
  return id
end

--- The [exports] function ItemSuccessors.Of(item) -> the item id that stands for `item` now: what the migrations turned
--- it into (followed to the last one), 0 when they removed it, `item` itself when they never touched it.
function ItemSuccessors.Of(item)
  return now_of(maps().items, item)
end

--- The [exports] function ItemSuccessors.OfPassive(passive) -> the same for a passive id.
function ItemSuccessors.OfPassive(passive)
  return now_of(maps().passives, passive)
end
