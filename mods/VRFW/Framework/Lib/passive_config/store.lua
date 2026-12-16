--- Advanced: Library: the per-save-slot store of passive choices (document passive_config.json, docs/framework/passive-config.md).
--- A store is { version, slot, watermark, old_avatars, players = { [card id] = { param, player = { 5 ids }, staff = { 5 ids } } },
--- orphans }: `old_avatars` lists the card ids of the personal avatars the save held when the watermark was set (an avatar has
--- no get order, so the watermark alone cannot date him); `player` holds the choices of the player layout (a pitch, bench or reserve place), `staff` those of the
--- staff layout (a coach or manager place); a layout with no choice is absent. The layout keys the choices, not the
--- card's badge, so a role that follows the place never swaps them. A player with no choice left in either is removed.
--- `orphans` keeps, as read, the version 1 players whose handle named no card at the migration (docs/framework/card-id.md).
local M = {}

local Keys = VRFW.save.card_keys

local Rules = VRFW.passive_config.rules

--- Advanced: The save document's name and format version.
M.DOCUMENT = "passive_config.json"
M.VERSION = 3

--- Advanced: The two layouts the choices are kept under.
M.PLAYER, M.STAFF = "player", "staff"

--- Advanced: The store layout of card kind `card` (rules.STAFF -> staff, any other -> player).
function M.layout_of(card)
  return card == Rules.STAFF and M.STAFF or M.PLAYER
end

local function other(layout)
  return layout == M.STAFF and M.PLAYER or M.STAFF
end

--- Advanced: The store key of a character handle: his card id; nil for a card without one.
function M.key(hdl)
  return Keys.of(hdl)
end

--- Advanced: An empty store of save slot `slot`.
function M.new(slot)
  return { version = M.VERSION, slot = slot, watermark = nil, old_avatars = nil, players = {}, orphans = {} }
end

-- Version 1 (players by handle) -> 2 (players by card id); a player whose handle the slot no longer knows goes to
-- `orphans`. nil, "waiting" while the slot's cards are not in memory.
local function v1_to_v2(doc, slot)
  local club, why = Keys.club()
  if not club then
    VRFW.log(string.format("passive_config: slot %s: %s version 1 waits for the slot's cards (%s)", tostring(slot), M.DOCUMENT, tostring(why)))
    return nil, "waiting"
  end
  local orphans = {}
  local players, moved, lost = Keys.rekey(doc.players, club, orphans)
  VRFW.log(string.format("passive_config: slot %s: %s version 1 -> 2: %d player(s) keyed by card id, %d kept as orphans",
    tostring(slot), M.DOCUMENT, moved, lost))
  doc.players, doc.orphans, doc.version = players, orphans, 2
  return doc
end

-- Version 2 (`slots` = the card's own layout, `cross` = the other one) -> 3 (`player` / `staff`). `natural(handle)`
-- answers the layout the card's own kind gave him (M.STAFF for a coach or manager badge); a card not in the bank was
-- read as a player.
local function v2_to_v3(doc, slot, natural)
  local live = Keys.handles()
  local players, staff_own, absent = {}, 0, 0
  for key, e in pairs(doc.players or {}) do
    if type(e) == "table" then
      local hdl = live[key]
      local own = hdl and natural(hdl) or M.PLAYER
      if hdl == nil then absent = absent + 1 elseif own == M.STAFF then staff_own = staff_own + 1 end
      players[key] = { param = e.param, [own] = e.slots, [other(own)] = e.cross }
    else
      players[key] = e
    end
  end
  VRFW.log(string.format("passive_config: slot %s: %s version 2 -> 3: choices keyed by layout, %d staff card(s), %d card(s) not in the bank read as players",
    tostring(slot), M.DOCUMENT, staff_own, absent))
  doc.players, doc.version = players, M.VERSION
  return doc
end

--- Advanced: Document `doc` of save slot `slot` in an older version -> the current one (1 -> 2 -> 3). `natural(handle)`
--- answers the layout a card's own kind gave him before version 3 (M.STAFF for a coach or manager badge, else
--- M.PLAYER). nil, "waiting" while the slot's cards are not in memory.
function M.migrate(doc, slot, natural)
  local v = tonumber(doc.version)
  if v ~= 1 and v ~= 2 then return nil, "version " .. tostring(doc.version) .. " is unknown" end
  if v == 1 then
    local d, why = v1_to_v2(doc, slot)
    if not d then return nil, why end
  end
  return v2_to_v3(doc, slot, natural)
end

local function empty(slots)
  if slots == nil then return true end
  for j = 1, Rules.N_SLOTS do
    if slots[j] ~= 0 then return false end
  end
  return true
end

--- Advanced: The stored slots of a character in layout `layout` (M.PLAYER / M.STAFF); nil when none, or when the
--- handle now holds another chara_param.
function M.get(st, hdl, param, layout)
  local key = M.key(hdl)
  local e = key and st.players[key]
  if not e or e.param ~= param then return nil end
  return e[layout == M.STAFF and M.STAFF or M.PLAYER]
end

--- Advanced: Stores passive `id` in slot k (1-5) of a character's layout `layout` (M.PLAYER / M.STAFF); answers true
--- when the store changed.
function M.set(st, hdl, param, k, id, layout)
  local key = M.key(hdl)
  if k < 1 or k > Rules.N_SLOTS or not key then return false end
  local field = layout == M.STAFF and M.STAFF or M.PLAYER
  local e = st.players[key]
  if not e or e.param ~= param then
    e = { param = param }
    st.players[key] = e
  end
  e[field] = e[field] or { 0, 0, 0, 0, 0 }
  local changed = e[field][k] ~= id
  e[field][k] = id
  if empty(e[field]) then e[field] = nil end
  if e[M.PLAYER] == nil and e[M.STAFF] == nil then st.players[key] = nil end
  return changed
end

--- Advanced: Removes a character's choices; answers true when he had some.
function M.reset(st, hdl)
  local key = M.key(hdl)
  if not key then return false end
  local had = st.players[key] ~= nil
  st.players[key] = nil
  return had
end

--- Advanced: True when a character obtained in `get_order` (card id `key`) is older than the store's watermark (or none
--- is set yet). A personal avatar (get order 0) is old when the save held him at the watermark (`old_avatars`).
function M.is_old(st, get_order, key)
  if st.watermark == nil then return true end
  if get_order ~= 0 then return get_order <= st.watermark end
  return st.old_avatars == nil or (key ~= nil and st.old_avatars[key] == true)
end

--- Advanced: The `old_avatars` set of `handles` (the personal avatars' handles): { [card id] = true }.
function M.avatar_keys(handles)
  local set = {}
  for _, h in ipairs(handles) do
    local key = M.key(h)
    if key then set[key] = true end
  end
  return set
end

--- Advanced: The handles the configured characters hold now ({ [hdl] = true }; a card not in the bank is left out).
function M.handles(st)
  local set, live = {}, Keys.handles()
  for key in pairs(st.players) do
    local hdl = live[key]
    if hdl then set[hdl] = true end
  end
  return set
end

local function ids_of(list)
  if list == nil then return nil end
  local out = {}
  for j = 1, Rules.N_SLOTS do out[j] = VRFW.ids.unsigned(tonumber(list[j]) or 0) end
  if empty(out) then return nil end
  return out
end

--- Advanced: A player entry as the document stores it, read: { param, player, staff }; false when it holds no choice;
--- nil and why when it is not { param[, player][, staff] }. A version 1 orphan given back to its card ({ param, slots,
--- cross }) reads its `slots` as player choices and its `cross` as staff choices.
function M.entry(e)
  if type(e) ~= "table" or type(e.param) ~= "number" then return nil, "not { param, player, staff }" end
  local p, x = e[M.PLAYER], e[M.STAFF]
  if e.slots ~= nil or e.cross ~= nil then p, x = e.slots, e.cross end
  if p ~= nil and type(p) ~= "table" then return nil, "player: not a list" end
  if x ~= nil and type(x) ~= "table" then return nil, "staff: not a list" end
  p, x = ids_of(p), ids_of(x)
  if not p and not x then return false end
  return { param = VRFW.ids.unsigned(e.param), [M.PLAYER] = p, [M.STAFF] = x }
end

--- Advanced: The store of a decoded document of save slot `slot`, or nil and why it is unusable.
function M.from_doc(doc, slot)
  if type(doc) ~= "table" then return nil, "not a JSON object" end
  local st = M.new(slot)
  if type(doc.watermark) == "number" then st.watermark = doc.watermark end
  if type(doc.orphans) == "table" then st.orphans = doc.orphans end
  if type(doc.old_avatars) == "table" then
    st.old_avatars = {}
    for _, key in ipairs(doc.old_avatars) do
      if type(key) == "string" then st.old_avatars[key] = true end
    end
  end
  if doc.players ~= nil and type(doc.players) ~= "table" then return nil, "players: not an object" end
  for k, e in pairs(doc.players or {}) do
    if type(k) ~= "string" then return nil, "players." .. tostring(k) .. ": not { param, player, staff }" end
    local entry, why = M.entry(e)
    if entry == nil then return nil, "players." .. k .. ": " .. tostring(why) end
    if entry then st.players[k] = entry end
  end
  return st
end

--- Advanced: The JSON document of a store.
function M.to_doc(st)
  local players = {}
  local function copy(x) return x and { x[1], x[2], x[3], x[4], x[5] } or nil end
  for k, e in pairs(st.players) do
    players[k] = { param = e.param, [M.PLAYER] = copy(e[M.PLAYER]), [M.STAFF] = copy(e[M.STAFF]) }
  end
  local avatars = nil
  if st.old_avatars ~= nil then
    avatars = {}
    for key in pairs(st.old_avatars) do avatars[#avatars + 1] = key end
    table.sort(avatars)
  end
  return { version = M.VERSION, slot = st.slot, watermark = st.watermark, old_avatars = avatars, players = players, orphans = st.orphans }
end

local function same_slots(a, b)
  if a == nil or b == nil then return a == b end
  for j = 1, Rules.N_SLOTS do
    if (a[j] or 0) ~= (b[j] or 0) then return false end
  end
  return true
end

--- Advanced: The handles the cards hold now whose choices differ between stores `old` and `new` (the same slot read
--- again, as after a game reset): { [hdl] = true }; a card not in the bank is left out.
function M.changed_handles(old, new)
  local set, live = {}, nil
  local function mark(key)
    live = live or Keys.handles()
    local hdl = live[key]
    if hdl then set[hdl] = true end
  end
  for key, e in pairs(new.players) do
    local o = old.players[key]
    if not o or o.param ~= e.param or not same_slots(o[M.PLAYER], e[M.PLAYER]) or not same_slots(o[M.STAFF], e[M.STAFF]) then
      mark(key)
    end
  end
  for key in pairs(old.players) do
    if new.players[key] == nil then mark(key) end
  end
  return set
end

return M
