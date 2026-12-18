--- Advanced: Library: the slot rules and the policy of the passive configuration service (docs/framework/passive-config.md).
local M = {}

--- Advanced: The passive slots of a player (the game's 5); Lua slots are 1-based, the game's slot is k - 1.
M.N_SLOTS = 5
--- Advanced: The archetype number that means «no archetype» (the game's «Libertad»).
M.NO_ARCHETYPE = 6

--- Advanced: Slot kinds; KIND_CODE is the number CMND_VRFW_PASSIVE_CONFIG_SLOT answers for each. A `none` slot is
--- always empty and locked for a player (a staff card still uses it).
M.ANY, M.SPECIAL, M.GENERAL, M.ARCHETYPE, M.NONE = "any", "special", "general", "archetype", "none"
M.KIND_CODE = { any = 0, special = 1, general = 2, archetype = 3, none = 4 }

--- Advanced: Card kinds: a declared [[VRFW.Passive.ConfigCard]] kind, else full; a badge makes a staff or blocked card.
M.FULL, M.BLOCKED, M.STAFF = "full", "blocked", "staff"
M.HERO, M.DIAMOND, M.PRIME = "hero", "diamond", "prime"

--- Advanced: Roster places: a card in a player place of a team (pitch, bench, reserve), in a staff place (a manager or
--- the coach), or in no team at all (the album, the card lists).
M.PLACE_PLAYER, M.PLACE_STAFF, M.PLACE_OUTSIDE = "player", "staff", "outside"
M.PLACES = { M.PLACE_PLAYER, M.PLACE_STAFF, M.PLACE_OUTSIDE }

--- Advanced: Passive layouts a place gives: the player layout (the slot kinds), the staff layout (every slot, the
--- role's passives), the card's own (a staff card the staff layout, any other the player layout), none (no
--- passive at all: every slot empty, closed and of kind none, so a plate offers no passive page; owner 2026-11-26), or
--- locked (no passive either, but a saved card keeps the slots of its own layout, shown empty with the lock; owner
--- 2026-12-16).
M.LAYOUT_PLAYER, M.LAYOUT_STAFF, M.LAYOUT_CARD, M.LAYOUT_NONE = "player", "staff", "card", "none"
M.LAYOUT_LOCKED = "locked"
M.LAYOUTS = { M.LAYOUT_PLAYER, M.LAYOUT_STAFF, M.LAYOUT_CARD, M.LAYOUT_NONE, M.LAYOUT_LOCKED }

--- Advanced: Unlock rules: only configured slots work, or every non-empty slot of a configurable player.
M.UNLOCK_CONFIGURED, M.UNLOCK_ALL = "configured", "all"

-- the editor list's rows are pseudo character handles from + row index, at most to: VRFW's options.toml
-- [config.passive_config] list_handles = [from, to], the one source (the CommandFilter answers rule reads it too)
local LIST_HANDLES = "passive_config.list_handles"
local list_from, list_to

local function list_range()
  if list_from == nil then
    local r = VRFW.config(LIST_HANDLES, {}, nil, nil, "VRFW")
    list_from, list_to = tonumber(r[1]) or -1, tonumber(r[2]) or -2
  end
  return list_from, list_to
end

--- Advanced: The 0-based row of an editor list row handle, nil for any other handle.
function M.list_index(hdl)
  local from, to = list_range()
  if hdl >= from and hdl <= to then return hdl - from end
  return nil
end

local DEFAULT_KINDS = { M.GENERAL, M.GENERAL, M.GENERAL, M.ARCHETYPE, M.ARCHETYPE }

local function contains(list, x)
  for _, v in ipairs(list or {}) do
    if v == x then return true end
  end
  return false
end

--- Advanced: The policy of the configuring mod's [config.<name>] table `raw`: { max, unlock, always_unlocked,
--- allow_duplicates }, or nil and the missing / wrong key.
function M.policy(raw)
  if type(raw) ~= "table" then return nil, "the config table is missing" end
  local p = {}
  local max = raw.max_slots
  if type(max) ~= "number" or max ~= math.floor(max) or max < 1 or max > M.N_SLOTS then
    return nil, string.format("max_slots: a whole number 1..%d", M.N_SLOTS)
  end
  p.max = max
  if raw.unlock ~= nil and raw.unlock ~= M.UNLOCK_ALL and raw.unlock ~= M.UNLOCK_CONFIGURED then
    return nil, "unlock: \"all\" or \"configured\""
  end
  p.unlock = raw.unlock
  for _, k in ipairs({ "always_unlocked", "allow_duplicates" }) do
    if type(raw[k]) ~= "boolean" then return nil, k .. ": true / false" end
    p[k] = raw[k]
  end
  return p
end

--- Advanced: The game's own slot rules (no declaration): free choice, general slots 1-3, archetype slots 4-5.
function M.default_rules()
  return { kinds = { table.unpack(DEFAULT_KINDS) }, order = nil, archetype = false, unlock = M.UNLOCK_CONFIGURED, locked = {},
    special_tile = 0, place_layouts = nil, origin = "" }
end

-- the place layouts of a [VRFW.Passive.ConfigSlots] record: { [place] = layout } (a place not named: the card's),
-- nil when it names none; a wrong place or layout is a warning
local function place_layouts(t, warn)
  if t == nil then return nil end
  local out, any = {}, false
  for place, layout in pairs(t) do
    if not contains(M.PLACES, place) then
      warn[#warn + 1] = string.format("place_layouts.%s: not a roster place (%s; ignored)", tostring(place), table.concat(M.PLACES, ", "))
    elseif not contains(M.LAYOUTS, layout) then
      warn[#warn + 1] = string.format("place_layouts.%s: %s is not a layout (%s; ignored)", place, tostring(layout), table.concat(M.LAYOUTS, ", "))
    else
      out[place], any = layout, true
    end
  end
  return any and out or nil
end

--- Advanced: The slot rules of a validated [VRFW.Passive.ConfigSlots] record `t` of mod `origin`: rules, warnings.
function M.slot_rules(t, origin)
  local r, warn = M.default_rules(), {}
  r.origin = origin
  if t.kinds ~= nil then
    if #t.kinds == M.N_SLOTS then r.kinds = { table.unpack(t.kinds) } else warn[#warn + 1] = "kinds: 5 kinds expected (ignored)" end
  end
  if t.order ~= nil then
    local seen, n = {}, 0
    for _, x in ipairs(t.order) do
      if not seen[x] then seen[x], n = true, n + 1 end
    end
    if #t.order == M.N_SLOTS and n == M.N_SLOTS then r.order = { table.unpack(t.order) } else warn[#warn + 1] = "order: the slots 1-5, each once (ignored: free choice)" end
  end
  if t.archetype ~= nil then
    r.archetype = t.archetype
    if r.archetype and #M.archetype_slots(r) == 0 then
      warn[#warn + 1] = "archetype = true needs at least one archetype slot in kinds (archetype mode off)"
    end
  end
  if t.unlock ~= nil then r.unlock = t.unlock end
  if t.special_tile ~= nil then
    local x = VRFW.ids.parse(t.special_tile, { hash_names = true })
    if x and x ~= 0 then r.special_tile = x else warn[#warn + 1] = "special_tile: a sprite name (ignored)" end
  end
  r.place_layouts = place_layouts(t.place_layouts, warn)
  return r, warn
end

--- Advanced: Adds a validated [[VRFW.Passive.ConfigLock]] record to the rules `r`.
function M.add_lock(r, t)
  r.locked[#r.locked + 1] = { rarities = t.rarities, slots = t.slots }
end

--- Advanced: The layout of the configurable slots: at most `max` of them, counted in `order` (nil = free choice).
function M.layout(max, order)
  return { max = max, order = order }
end

--- Advanced: True when slot k may be configured under the layout.
function M.allows(l, k)
  if l.order then
    for i = 1, l.max do
      if l.order[i] == k then return true end
    end
    return false
  end
  return k >= 1 and k <= M.N_SLOTS
end

--- Advanced: The configured slots that apply ({ [k] = true }): non-empty, open, allowed and within the limit.
function M.active(l, cfg, open)
  local out, n = {}, 0
  for k = 1, M.N_SLOTS do
    if (cfg[k] or 0) ~= 0 and open[k] and M.allows(l, k) then
      if l.order then
        out[k] = true
      elseif n < l.max then
        n = n + 1
        out[k] = true
      end
    end
  end
  return out
end

--- Advanced: The configured slots kept stored but not applied (beyond the limit), in slot order.
function M.inactive(l, cfg, open)
  local a, v = M.active(l, cfg, open), {}
  for k = 1, M.N_SLOTS do
    if (cfg[k] or 0) ~= 0 and open[k] and not a[k] then v[#v + 1] = k end
  end
  return v
end

--- Advanced: True when slot k may take a new choice with `cfg` stored (the limit not reached, or k already counted).
function M.can_set(l, cfg, open, k)
  if not M.allows(l, k) then return false end
  if l.order or not cfg then return true end
  local a, n = M.active(l, cfg, open), 0
  for i = 1, M.N_SLOTS do
    if a[i] then n = n + 1 end
  end
  return a[k] or n < l.max
end

--- Advanced: True when the rules use archetype mode (archetype = true with at least one archetype slot): a player
--- obtained after the store's watermark starts without archetype passives.
function M.archetype_mode(r)
  return r.archetype == true and #M.archetype_slots(r) > 0
end

--- Advanced: True when the rules reshape every player's slots (archetype mode, a special slot or a none slot): the
--- defaults are derived from the slot kinds instead of the game's own slots.
function M.reshapes(r)
  if M.archetype_mode(r) then return true end
  for k = 1, M.N_SLOTS do
    if r.kinds[k] == M.SPECIAL or r.kinds[k] == M.NONE then return true end
  end
  return false
end

--- Advanced: The kind of slot k.
function M.kind(r, k)
  return r.kinds[k] or M.ANY
end

--- Advanced: True when a lock keeps slot k of a card of `rarity` the game's.
function M.locks(r, rarity, k)
  for _, l in ipairs(r.locked) do
    if contains(l.rarities, rarity) and contains(l.slots, k) then return true end
  end
  return false
end

--- Advanced: True when some roster place gives a layout of its own (the service then follows the roster places).
function M.follows_places(r)
  return r.place_layouts ~= nil
end

--- Advanced: The layout roster place `place` (nil = outside) gives.
function M.place_layout(r, place)
  return r.place_layouts and r.place_layouts[place or M.PLACE_OUTSIDE] or M.LAYOUT_CARD
end

--- Advanced: True when roster place `place` (nil = outside) gives no passive at all (the none and locked layouts): its
--- cards read every slot empty and closed.
function M.place_hides(r, place)
  return M.place_layout(r, place) == M.LAYOUT_NONE or M.place_locks(r, place)
end

--- Advanced: True when roster place `place` (nil = outside) gives the locked layout: a saved card there shows the
--- slots of its own layout, empty and with the lock.
function M.place_locks(r, place)
  return M.place_layout(r, place) == M.LAYOUT_LOCKED
end

--- Advanced: The card kind and staff role a card of kind `card` (role `role`, rarity `rarity`; `kinds` the rarity card
--- kinds) has in roster place `place`: the place's layout decides, not the card (owner 2026-11-25). A card in a place
--- of the staff layout is a staff card of the place's role `place_role` (a player card too); a staff card in a place of
--- the player layout is a player card of its rarity; a card in a place of the none or locked layout is blocked (nothing of his
--- is configurable; M.place_hides tells that his slots read empty). A blocked card stays blocked.
function M.card_in_place(r, kinds, card, rarity, role, place, place_role)
  local layout = M.place_layout(r, place)
  if M.place_hides(r, place) then return M.BLOCKED, nil end
  if card == M.BLOCKED or layout == M.LAYOUT_CARD then return card, role end
  if layout == M.LAYOUT_STAFF then
    if card == M.STAFF or place_role == nil then return card, role end
    return M.STAFF, place_role
  end
  if card ~= M.STAFF then return card, role end
  return kinds[rarity] or M.FULL, nil
end

--- Advanced: The special slot (1-5), nil when the rules have none.
function M.special_slot(r)
  for k = 1, M.N_SLOTS do
    if r.kinds[k] == M.SPECIAL then return k end
  end
  return nil
end

--- Advanced: One log line describing the rules.
function M.describe(r)
  local order = r.order and ("fixed order " .. table.concat(r.order, " ")) or "free choice of slots"
  local layouts = {}
  for _, place in ipairs(M.PLACES) do layouts[#layouts + 1] = place .. " " .. M.place_layout(r, place) end
  return string.format("slots [%s], %s, archetype %s, unlock %s, layouts by place [%s], %d rarity lock(s)%s", table.concat(r.kinds, ", "), order,
    M.archetype_mode(r) and "from the archetype slots" or "untouched", r.unlock, table.concat(layouts, ", "), #r.locked,
    r.origin == "" and " (the game's own slots)" or (" (declared by " .. r.origin .. ")"))
end

--- Advanced: The card kind of each rarity from the validated [[VRFW.Passive.ConfigCard]] records: { [rarity] = kind }.
function M.card_kinds(records)
  local out = {}
  for _, t in ipairs(records) do
    for _, rarity in ipairs(t.rarities) do out[rarity] = t.kind end
  end
  return out
end

--- Advanced: The card kind of a character: blocked or staff with a badge (staff when the badge has a role), else by rarity.
function M.card_of(kinds, rarity, badge, role)
  if badge ~= 0 then return role and M.STAFF or M.BLOCKED end
  return kinds[rarity] or M.FULL
end

--- Advanced: True when slot k of a card is open to a choice (a staff card follows no slot rule; a none slot is
--- closed to everyone else).
function M.slot_open(r, card, rarity, k)
  if card == M.BLOCKED or k < 1 or k > M.N_SLOTS then return false end
  if card == M.STAFF then return true end
  return r.kinds[k] ~= M.NONE and not M.locks(r, rarity, k)
end

--- Advanced: The kind of slot k of a card (any for a staff card).
function M.slot_kind(r, card, k)
  if card == M.STAFF then return M.ANY end
  return M.kind(r, k)
end

--- Advanced: { [k] = open } for the 5 slots of a card.
function M.open_slots(r, card, rarity)
  local o = {}
  for k = 1, M.N_SLOTS do o[k] = M.slot_open(r, card, rarity, k) end
  return o
end

--- Advanced: True when slot k is open and allowed by the layout.
function M.slot_open_in(r, card, rarity, k, l)
  return M.allows(l, k) and M.slot_open(r, card, rarity, k)
end

--- Advanced: The own passive that replaces slot k of a card (nil = the slot's game passive): never on a badge card.
function M.slot_override(own, k, badge)
  local id = own and own[k] or 0
  if id == 0 or badge ~= 0 then return nil end
  return id
end

--- Advanced: The slots (1-5, in order) whose kind is archetype.
function M.archetype_slots(r)
  local v = {}
  for k = 1, M.N_SLOTS do
    if r.kinds[k] == M.ARCHETYPE then v[#v + 1] = k end
  end
  return v
end

--- Advanced: The player archetype rule { slots, without, avatars, origin } (nil = the game's own archetype): archetype mode
--- derives it with no fallback; else a [VRFW.Passive.ConfigPlayerArchetype] with derive = true. avatars = "none": the
--- personal avatars start with no archetype passive and, without one, have no archetype.
function M.player_rule(r, p)
  local slots = M.archetype_slots(r)
  if #slots == 0 then return nil end
  local avatars = p and p.avatars or "game"
  if M.archetype_mode(r) then return { slots = slots, without = "none", avatars = avatars, origin = r.origin } end
  if p and p.derive then return { slots = slots, without = p.without or "game", avatars = avatars, origin = p.origin } end
  return nil
end

--- Advanced: One log line describing the player archetype rule.
function M.describe_player_rule(pr)
  if not pr then return "the game's own (untouched)" end
  return string.format("from the archetype passives of slot(s) %s, none = %s, avatars = %s (declared by %s)", table.concat(pr.slots, " "),
    pr.without == "game" and "the game's own archetype" or "no archetype",
    pr.avatars == "none" and "no archetype passive to start, none without one" or "as every player", pr.origin)
end

return M
