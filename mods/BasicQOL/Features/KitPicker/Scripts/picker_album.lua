-- vrfw: after = "inventory_order.lua"
-- Picker albums: orders every kit, emblem and special tactic of the game once, at the first picker open.
-- Picker albums (docs/mods/basicqol.md, B3 «Missing kits and emblems»): the kit and emblem pickers also show the items
-- the player does not have yet, as dimmed tiles at their place (VRFW's missing tiles, docs/framework/emblem-grid.md).
-- The album of a picker is every item of the game (mod items included) in the inventory order (series, then the team's
-- number in it; inventory_order.lua): every emblem of the emblem table and one kit item per kit, without the updates'
-- away kit items (the picker shows them as their home kit's away look) and the kits of [config.kit_picker] hidden: the kit
-- picker shows neither, not even one the player has. The game's emblems nothing gives
-- (lib/picker_items.lua) keep their place but get no missing tile: only the player who has
-- one sees it. The tactics keep the order of their item table, and the ones nothing gives are left out the same way.
local Catalogue = VRFW.catalogue
local PickerItems = require "lib/picker_items"
local log, warn = VRFW.logger("picker_album")

local EMBLEM_TABLE = "item/item_emblem"
local TACTIC_TABLE = "item/item_special_tactics"
-- the tables read at load, not in a picker's first frame (owner log 2026-12-28: 324 ms for the emblems, 252 ms for the
-- tactics); one that fails is read again, and its error logged, when its picker asks for the album
pcall(PickerItems.of, EMBLEM_TABLE)
pcall(PickerItems.of, TACTIC_TABLE)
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

-- The kit items in their table order, one per kit, without the ones the picker never shows, and those as an array: the away
-- kit items and the kits of options.toml [config.kit_picker] hidden.
local function kit_ids()
  local away, why = VRFW.call_script("BasicQOL.away_kit_items")
  if away == nil then
    warn("away kit items not known (" .. tostring(why) .. "): the kit picker shows them too")
    away = {}
  end
  local listed = {}
  for _, key in ipairs(VRFW.config("kit_picker.hidden", {})) do
    listed[key] = true
  end
  local ids, hidden = {}, {}
  for _, kit in ipairs(VRFW.kits.items()) do
    local into = (away[kit.item] or listed[kit.key]) and hidden or ids
    into[#into + 1] = kit.item
  end
  return ids, hidden
end

-- The emblem ids in the emblem table's order.
local function emblem_ids()
  local ids, known = {}, Catalogue.emblem_ids() or {}
  for _, id in ipairs(PickerItems.of(EMBLEM_TABLE).ids) do
    if known[id] then
      ids[#ids + 1] = id
    end
  end
  return ids
end

-- Picker kind -> its album (items in order), the items of it that never get a missing tile, the items never shown (nil = none)
-- and the sorts under which the player's own items keep the game's order.
local ALBUMS = {
  kit = function(order)
    local ids, hidden = kit_ids()
    return in_order(ids, order.kits), nil, hidden, order.keep_sorts
  end,
  emblem = function(order)
    return in_order(emblem_ids(), order.emblems), PickerItems.of(EMBLEM_TABLE).unobtainable, nil, order.keep_sorts
  end,
  tactic = function()
    local tactics = PickerItems.of(TACTIC_TABLE)
    return tactics.ids, tactics.unobtainable
  end,
}

--- CMND_BASICQOL_PICKER_ALBUM (kind): hands the album of picker `kind` ("kit", "emblem", "tactic") to VRFW's missing tiles once;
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
  local ok, items, never, hidden, keep_sorts = pcall(make, order)
  if not ok then
    warn("album " .. kind .. " not made (" .. tostring(items) .. "): no missing tile")
    return 0
  end
  local okc, count = pcall(VRFW.call_export, "VRFW", "PickerMissing.Album", kind, items, keep_sorts, never, hidden)
  if not okc or type(count) ~= "number" then
    warn("album " .. kind .. " not handed over (" .. tostring(count) .. "): no missing tile")
    return 0
  end
  sent[kind] = count
  log(string.format("album %s: %d item(s)%s", kind, count, order.kits and "" or ", table order (inventory order off)"))
  return count
end
