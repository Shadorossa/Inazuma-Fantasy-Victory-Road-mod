-- Card keys: a per-card store keys its entries by the stable card id, never by handle (docs/framework/card-id.md).
--- Library: the card id keys of per-card stores, the live handles they publish to, and their migration from handle keys.

local Keys = {}

local u32 = VRFW.ids.unsigned

-- The handle an old store key names ("%08X" or "0x%08X"); nil for another text.
local function handle_of_key(key)
  local h = tonumber((tostring(key):gsub("^0[xX]", "")), 16)
  return h ~= nil and u32(h) or nil
end

--- VRFW.save.card_keys.of(handle): the card id key of saved club card `handle`; nil for a match copy, a stale handle or a record without a get order. Call: in a handler (not while the script loads).
function Keys.of(handle)
  if type(handle) ~= "number" or handle == 0 then return nil end
  local ok, id = pcall(VRFW.character.card_id, u32(handle))
  return ok and id or nil
end

--- VRFW.save.card_keys.handle(card_id): the handle the bank card `card_id` holds now; nil when no bank card has it (boxed, gone, or no card id). Call: in a handler (not while the script loads).
function Keys.handle(card_id)
  if type(card_id) ~= "string" then return nil end
  local ok, h = pcall(VRFW.character.card_handle, card_id)
  return ok and h or nil
end

--- VRFW.save.card_keys.handles_of(keys): card id -> live handle of the bank cards whose ids are the keys of table `keys` (a store's map keyed by card id; the values are not read), one walk of the bank in Rust: for a store of a few cards, instead of handles() (a text for each of the club's thousands of cards). Call: in a handler (not while the script loads).
function Keys.handles_of(keys)
  local ids = {}
  for k in pairs(type(keys) == "table" and keys or {}) do
    if type(k) == "string" then ids[#ids + 1] = k end
  end
  if #ids == 0 then return {} end
  local ok, live = pcall(VRFW.character.card_handles, ids)
  return ok and type(live) == "table" and live or {}
end

--- VRFW.save.card_keys.handles(): card id -> live handle of every bank card, read once for a whole publish (empty while the bank cannot be read). Call: in a handler (not while the script loads).
function Keys.handles()
  local ok, ids = pcall(VRFW.character.bank_card_ids)
  local out = {}
  for h, id in pairs(ok and type(ids) == "table" and ids or {}) do out[id] = u32(h) end
  return out
end

--- VRFW.save.card_keys.ready(): true when the cards in memory are the active slot's, so a card id resolves to that slot's card. Call: in a handler (not while the script loads).
function Keys.ready()
  local ok, ready = pcall(VRFW.character.card_ids_ready)
  return ok and ready == true
end

--- VRFW.save.card_keys.club(): handle -> card id of every handle the loaded slot knows a card by (bank, hidden card box, cards it moved), for a migration from handle keys; nil and why while the active slot's cards are not in memory. Call: in a handler (not while the script loads).
function Keys.club()
  local ok, ids, why = pcall(VRFW.character.club_card_ids)
  if not ok then return nil, tostring(ids) end
  if type(ids) ~= "table" then return nil, tostring(why or "no club") end
  return ids
end

--- VRFW.save.card_keys.rekey(map, club, orphans): the entries of `map` keyed by a handle text ("%08X" or "0x%08X") keyed by card id instead (`club` from club()); an entry whose handle `club` does not know, or whose card already has an entry, goes to `orphans` under its old key (an orphan already there is kept). Answers the new map, how many entries moved and how many became orphans.
function Keys.rekey(map, club, orphans)
  local out, moved, lost = {}, 0, 0
  for k, v in pairs(type(map) == "table" and map or {}) do
    local text = tostring(k)
    local h = handle_of_key(text)
    local id = h ~= nil and club[h] or nil
    if id ~= nil and out[id] == nil then
      out[id] = v
      moved = moved + 1
    else
      if orphans[text] == nil then orphans[text] = v end
      lost = lost + 1
    end
  end
  return out, moved, lost
end

--- VRFW.save.card_keys.fixed(): handle -> card id of the club characters whose handle names them for the save's whole life (the personal avatars), read once for a reclaim; empty while it cannot be read. Call: in a handler (not while the script loads).
function Keys.fixed()
  local ok, ids = pcall(VRFW.character.fixed_card_ids)
  local out = {}
  for h, id in pairs(ok and type(ids) == "table" and ids or {}) do out[u32(h)] = id end
  return out
end

--- VRFW.save.card_keys.reclaim(map, orphans, fixed[, convert]): moves into `map` every entry of `orphans` kept under a handle key that `fixed` (from fixed()) names now, unless that card already has an entry; `convert` turns an orphan's stored value into the map's (none = as it is). Answers how many moved.
function Keys.reclaim(map, orphans, fixed, convert)
  if type(map) ~= "table" or type(orphans) ~= "table" then return 0 end
  local moved = 0
  for k, v in pairs(orphans) do
    local h = handle_of_key(k)
    local id = h ~= nil and fixed[h] or nil
    if id ~= nil and map[id] == nil then
      local value = v
      if convert then value = convert(v) end
      if value ~= nil then
        map[id] = value
        orphans[k] = nil
        moved = moved + 1
      end
    end
  end
  return moved
end

--- VRFW.save.card_keys.reclaim_list(list, orphans, fixed): appends to `list` the card id of every handle word of `orphans` that `fixed` names now (once), taking the word out of `orphans`. Answers how many moved.
function Keys.reclaim_list(list, orphans, fixed)
  if type(list) ~= "table" or type(orphans) ~= "table" then return 0 end
  local listed = {}
  for _, id in ipairs(list) do listed[id] = true end
  local moved, kept = 0, {}
  for _, word in ipairs(orphans) do
    local h = handle_of_key(word)
    local id = h ~= nil and fixed[h] or nil
    if id ~= nil then
      if not listed[id] then
        list[#list + 1] = id
        listed[id] = true
      end
      moved = moved + 1
    else
      kept[#kept + 1] = word
    end
  end
  for i = #orphans, 1, -1 do orphans[i] = nil end
  for i, word in ipairs(kept) do orphans[i] = word end
  return moved
end

return Keys
