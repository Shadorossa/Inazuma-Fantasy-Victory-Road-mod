--- Advanced: Library: a player's default, effective and settable passive slots (docs/framework/passive-config.md).
--- A subject `s` is { card, role, rarity, base, rolled, old, bare, main_position, special, who }: base = the 5 slots without
--- configuration, rolled = the archetype the game rolled (nil = none), old = obtained before the archetype watermark,
--- bare = starts with no archetype passive (a personal avatar under the rule's avatars = "none").
local M = {}

local Rules = VRFW.passive_config.rules
local Catalog = VRFW.passive_config.catalog

--- Advanced: Refusal codes of CMND_VRFW_PASSIVE_CONFIG_SET (0 = done).
M.E_NOT_ALLOWED, M.E_LOCKED, M.E_WRONG_CLASS, M.E_DUPLICATE, M.E_UNKNOWN, M.E_BAD_SLOT, M.E_LIMIT = 1, 2, 3, 4, 5, 6, 7

local function copy5(a)
  return { a[1], a[2], a[3], a[4], a[5] }
end

--- Advanced: A general passive for general slot index g (0-based) of a player at position `pos`, not of a definition in
--- `used`; `positions` = { [position] = categories } (position 0 = any other); 0 when none fits.
function M.general_default(c, positions, g, pos, used)
  local prefs = positions[pos] or positions[0] or {}
  local order = { prefs[g + 1] or prefs[1] }
  for _, cat in ipairs(prefs) do order[#order + 1] = cat end
  for _, cat in ipairs(order) do
    local l = Catalog.pick_list(c, false, cat, used)
    if l[1] then return l[1] end
  end
  return 0
end

--- Advanced: The archetype passives `seed` (in order, one per definition) filled up to `n` from the list of archetype
--- `a` (catalog order; nil or NO_ARCHETYPE = no fill), skipping the definitions of `used` ({ [def] = true }, updated).
function M.fill_archetypes(c, seed, n, a, used)
  local out = {}
  local function add(id)
    local d = Catalog.def_of(c, id)
    if #out >= n or id == 0 or d == nil or used[d] then return end
    used[d] = true
    out[#out + 1] = id
  end
  for _, id in ipairs(seed) do add(id) end
  if a ~= nil and a ~= Rules.NO_ARCHETYPE then
    for _, id in ipairs(Catalog.archetype_defaults(c, a)) do add(id) end
  end
  return out
end

-- the archetype passives a card starts with in its archetype slots: his base archetype passives (any slot), then the
-- list of his archetype (the first of them, else the one the game rolled). Archetype mode: a card obtained after the
-- watermark starts with none, an old card keeps those of the archetype the game rolled for him.
local function default_archetypes(c, s, r, n, used)
  if s.bare then return {} end
  local mode = Rules.archetype_mode(r)
  if mode and not s.old and s.card ~= Rules.DIAMOND and s.card ~= Rules.PRIME then return {} end
  local seed = {}
  for k = 1, Rules.N_SLOTS do
    local x = Catalog.archetype(c, s.base[k])
    if x ~= nil and (not mode or s.rolled == nil or x == s.rolled) then seed[#seed + 1] = s.base[k] end
  end
  local a = s.rolled
  if not mode and seed[1] then a = Catalog.archetype(c, seed[1]) end
  return M.fill_archetypes(c, seed, n, a, used)
end

-- the defaults of rules that reshape every player (rules.reshapes): each slot from its kind
local function reshaped_defaults(c, positions, s, r)
  local out = { 0, 0, 0, 0, 0 }
  local used = {}
  local function use(id)
    local d = Catalog.def_of(c, id)
    if d then used[d] = true end
  end
  local slots = Rules.archetype_slots(r)
  for k = 1, Rules.N_SLOTS do
    if Rules.kind(r, k) == Rules.SPECIAL then
      out[k] = s.special
      use(s.special)
    end
  end
  for i, id in ipairs(default_archetypes(c, s, r, #slots, used)) do out[slots[i]] = id end
  local general = {}
  for k = 1, Rules.N_SLOTS do
    local kind = Rules.kind(r, k)
    if kind == Rules.GENERAL then
      general[#general + 1] = k
      if not Catalog.is_archetype(c, s.base[k]) then use(s.base[k]) end
    elseif kind == Rules.ANY then
      out[k] = s.base[k]
      use(s.base[k])
    end
  end
  -- a general slot keeps the game's general passive; else a general passive displaced from another slot, else a
  -- position default
  local displaced = {}
  for k = 1, Rules.N_SLOTS do
    local id = s.base[k]
    if Rules.kind(r, k) ~= Rules.GENERAL and Rules.kind(r, k) ~= Rules.ANY and id ~= 0 and not Catalog.is_archetype(c, id) and Catalog.def_of(c, id) then
      displaced[#displaced + 1] = id
    end
  end
  for g, k in ipairs(general) do
    local b = s.base[k]
    if b == 0 or not Catalog.is_archetype(c, b) then
      out[k] = b
    else
      local keep = {}
      for _, id in ipairs(displaced) do
        if not used[Catalog.def_of(c, id)] then keep[#keep + 1] = id end
      end
      displaced = keep
      local id = #displaced == 0 and M.general_default(c, positions, g - 1, s.main_position, used) or table.remove(displaced, 1)
      use(id)
      out[k] = id
    end
  end
  return out
end

--- Advanced: The stored choices `cfg` as they count: a hidden passive (catalog.is_hidden) counts as no choice, so its slot
--- shows its default and it takes no place under max_slots; the store keeps it. nil stays nil.
function M.visible_choices(c, cfg)
  if not cfg or next(c.hidden) == nil then return cfg end
  local out = copy5(cfg)
  for k = 1, Rules.N_SLOTS do
    if Catalog.is_hidden(c, out[k]) then out[k] = 0 end
  end
  return out
end

--- Advanced: The hidden passives among the stored choices `cfg` ({ [k] = id }; empty when none).
function M.hidden_choices(c, cfg)
  local out = {}
  for k = 1, Rules.N_SLOTS do
    if cfg and Catalog.is_hidden(c, cfg[k]) then out[k] = cfg[k] end
  end
  return out
end

--- Advanced: A copy of the 5 slots with the hidden passives emptied, and the emptied slots ({ [k] = true }).
function M.mask_hidden(c, slots)
  local out, masked = copy5(slots), {}
  for k = 1, Rules.N_SLOTS do
    if Catalog.is_hidden(c, out[k]) then out[k], masked[k] = 0, true end
  end
  return out, masked
end

--- Advanced: The 5 slots of a subject without configuration under the rules `r`.
function M.default_slots(c, positions, s, r)
  if s.card == Rules.BLOCKED or s.card == Rules.STAFF then return copy5(s.base) end
  if Rules.reshapes(r) then return reshaped_defaults(c, positions, s, r) end
  return copy5(s.base)
end

--- Advanced: True when slot k of the subject accepts passive `id` by its kind.
function M.kind_accepts(c, s, r, k, id)
  if s.card == Rules.STAFF then return Catalog.staff_allowed(c, s.role, s.rarity, id) end
  local kind = Rules.kind(r, k)
  if kind == Rules.SPECIAL then return Catalog.special_allowed(c, s.special, s.who, id) end
  if kind == Rules.GENERAL then return not Catalog.is_archetype(c, id) end
  if kind == Rules.ARCHETYPE then return Catalog.is_archetype(c, id) end
  return kind ~= Rules.NONE
end

--- Advanced: The 5 choices `ids` of a player re-placed under the rules `r` (0 = none): a choice stays in its slot when
--- that slot is open and its kind accepts it, else it takes the first free open slot that accepts it (in slot order);
--- a choice no slot takes is dropped. A staff or blocked card keeps his choices as they are. Answers the new slots and
--- whether they differ from `ids`.
function M.place(c, s, r, ids)
  if s.card == Rules.STAFF or s.card == Rules.BLOCKED then return copy5(ids), false end
  local out, rest = { 0, 0, 0, 0, 0 }, {}
  local function fits(k, id)
    return Rules.slot_open(r, s.card, s.rarity, k) and M.kind_accepts(c, s, r, k, id)
  end
  for k = 1, Rules.N_SLOTS do
    local id = ids[k] or 0
    if id ~= 0 then
      if fits(k, id) then out[k] = id else rest[#rest + 1] = id end
    end
  end
  for _, id in ipairs(rest) do
    for k = 1, Rules.N_SLOTS do
      if out[k] == 0 and fits(k, id) then
        out[k] = id
        break
      end
    end
  end
  local changed = false
  for k = 1, Rules.N_SLOTS do changed = changed or out[k] ~= (ids[k] or 0) end
  return out, changed
end

--- Advanced: The 5 slots that apply: the defaults with the active configured slots `cfg` on them.
function M.effective(c, positions, s, cfg, l, r)
  local out = M.default_slots(c, positions, s, r)
  if cfg then
    local act = Rules.active(l, cfg, Rules.open_slots(r, s.card, s.rarity))
    for k = 1, Rules.N_SLOTS do
      if act[k] and M.kind_accepts(c, s, r, k, cfg[k]) then out[k] = cfg[k] end
    end
  end
  return out
end

--- Advanced: Why slot k of the subject may not take passive `id` (a refusal code), nil when it may.
function M.check_set(c, s, eff, stored, k, id, l, r, allow_duplicates)
  if s.card == Rules.BLOCKED then return M.E_NOT_ALLOWED end
  if k < 1 or k > Rules.N_SLOTS then return M.E_BAD_SLOT end
  if not Rules.slot_open_in(r, s.card, s.rarity, k, l) then return M.E_LOCKED end
  if id == 0 then return nil end
  if not Rules.can_set(l, stored, Rules.open_slots(r, s.card, s.rarity), k) then return M.E_LIMIT end
  local kind = Rules.kind(r, k)
  local p = c.by_id[id]
  if not p then return M.E_UNKNOWN end
  if s.card == Rules.STAFF then
    if not Catalog.staff_allowed(c, s.role, s.rarity, id) then return M.E_WRONG_CLASS end
  elseif kind == Rules.SPECIAL then
    if not Catalog.special_allowed(c, s.special, s.who, id) then return M.E_WRONG_CLASS end
  else
    if not Catalog.is_pickable(c, id) then return M.E_UNKNOWN end
    if (kind == Rules.GENERAL and p.archetype ~= nil) or (kind == Rules.ARCHETYPE and p.archetype == nil) then return M.E_WRONG_CLASS end
  end
  if allow_duplicates then return nil end
  for j = 1, Rules.N_SLOTS do
    if j ~= k and eff[j] ~= 0 and Catalog.def_of(c, eff[j]) == p.def then return M.E_DUPLICATE end
  end
  return nil
end

--- Advanced: The 1-based index in `ids` of the passive of the same definition as `current`, nil when none.
function M.current_index(c, ids, current)
  local d = Catalog.def_of(c, current)
  if d == nil then return nil end
  for i, id in ipairs(ids) do
    if Catalog.def_of(c, id) == d then return i end
  end
  return nil
end

--- Advanced: The definitions held by the other slots (empty when duplicates are allowed).
function M.other_defs(c, eff, k, allow_duplicates)
  local v = {}
  if allow_duplicates then return v end
  for j = 1, Rules.N_SLOTS do
    if j ~= k and eff[j] ~= 0 then
      local d = Catalog.def_of(c, eff[j])
      if d then v[d] = true end
    end
  end
  return v
end

--- Advanced: The archetypes of the passives of `slots` in `eff`: first, second (NO_ARCHETYPE when none) and whether
--- one was found.
function M.derive(c, eff, slots)
  local got = {}
  for _, k in ipairs(slots) do
    local x = Catalog.archetype(c, eff[k])
    if x and #got < 2 then got[#got + 1] = x end
  end
  local a, b = got[1], got[2]
  if a and b and a ~= b then return a, b, true end
  if a then return a, Rules.NO_ARCHETYPE, true end
  return Rules.NO_ARCHETYPE, Rules.NO_ARCHETYPE, false
end

return M
