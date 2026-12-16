-- vrfw: after = "inventory_order.lua"
-- Picker albums: orders every kit and emblem of the game once, at the first picker open.
-- Picker albums (docs/mods/basicqol.md, B3 «Missing kits and emblems»): the kit and emblem pickers also show the items
-- the player does not have yet, as dimmed tiles at their place (VRFW's missing tiles, docs/framework/emblem-grid.md).
-- The album of a picker is every item of the game (mod items included) in the inventory order (series, then the team's
-- number in it; inventory_order.lua): every emblem of the emblem table and one kit item per kit, without the updates'
-- away kit items (the picker shows them as their home kit's away look). The game's emblems nothing gives
-- (BasicQOL.unobtainable_emblems, emblem_picker.lua) keep their place but get no missing tile: only the player who has
-- one sees it.
local Catalogue = VRFW.catalogue
local u32 = VRFW.ids.unsigned
local log, warn = VRFW.logger("picker_album")

local EMBLEM_TABLE = "item/item_emblem"
local sent = {}        -- picker kind -> true once its album is handed over

-- Item ids of `ids` (in their table order) sorted by the order keys `keys` (item id -> { series, number }), stable.
local function in_order(ids, keys)
  local entries = {}
  for at, id in ipairs(ids) do
    entries[at] = { id = id, at = at, key = keys and keys[id] }
  end
  table.sort(entries, function(a, b)
    local ka, kb = a.key, b.key
    if ka ~= nil and kb ~= nil then
      for k = 1, #ka do
        if ka[k] ~= kb[k] then
          return ka[k] < kb[k]
        end
      end
    elseif ka ~= kb then
      return ka ~= nil
    end
    return a.at < b.at
  end)
  local out = {}
  for i, e in ipairs(entries) do
    out[i] = e.id
  end
  return out
end

-- The kit items in their table order, one per kit, without the away kit items.
local function kit_ids()
  local away, why = VRFW.call_script("BasicQOL.away_kit_items")
  if away == nil then
    warn("away kit items not known (" .. tostring(why) .. "): the kit album lists them too")
    away = {}
  end
  local ids = {}
  for _, kit in ipairs(VRFW.kits.items()) do
    if not away[kit.item] then
      ids[#ids + 1] = kit.item
    end
  end
  return ids
end

-- The emblem ids in the emblem table's order.
local function emblem_ids()
  local ids, known = {}, Catalogue.emblem_ids() or {}
  for _, row in ipairs(VRFW.table.rows(EMBLEM_TABLE)) do
    local id = u32(row.id or 0)
    if known[id] then
      ids[#ids + 1] = id
    end
  end
  return ids
end

-- The game's emblems no item table gives, as an array (none when they cannot be read).
local function unobtainable_emblems()
  local set, why = VRFW.call_script("BasicQOL.unobtainable_emblems")
  if type(set) ~= "table" then
    warn("unobtainable emblems not known (" .. tostring(why) .. "): every emblem gets a missing tile")
    return nil
  end
  local ids = {}
  for id in pairs(set) do
    ids[#ids + 1] = id
  end
  return ids
end

-- Picker kind -> its album (items in order) and the items of it that never get a missing tile (nil = none).
local ALBUMS = {
  kit = function(order) return in_order(kit_ids(), order.kits), nil end,
  emblem = function(order) return in_order(emblem_ids(), order.emblems), unobtainable_emblems() end,
}

--- CMND_BASICQOL_PICKER_ALBUM (kind): hands the album of picker `kind` ("kit", "emblem") to VRFW's missing tiles once;
--- answers its item count (0 when it could not be made).
function BasicQOL.PickerAlbum(kind)
  if sent[kind] then
    return sent[kind]
  end
  local make = ALBUMS[kind]
  if make == nil then
    warn("no album for picker " .. tostring(kind))
    return 0
  end
  local order = VRFW.call_script("BasicQOL.item_order")
  local ok, items, never = pcall(make, order)
  if not ok then
    warn("album " .. kind .. " not made (" .. tostring(items) .. "): no missing tile")
    return 0
  end
  local okc, count = pcall(VRFW.call_export, "VRFW", "PickerMissing.Album", kind, items, order.keep_sorts, never)
  if not okc or type(count) ~= "number" then
    warn("album " .. kind .. " not handed over (" .. tostring(count) .. "): no missing tile")
    return 0
  end
  sent[kind] = count
  log(string.format("album %s: %d item(s)%s", kind, count, order.kits and "" or ", table order (inventory order off)"))
  return count
end
