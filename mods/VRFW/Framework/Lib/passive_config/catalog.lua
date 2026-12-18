--- Advanced: Library: the catalog of choosable passives of the passive configuration service (docs/framework/passive-config.md).
local M = {}

local Rules = VRFW.passive_config.rules

--- Advanced: List categories: 0 = all; 1-5 the game's passive categories (shot, focus, duel, wall, team); archetype
--- categories are CAT_ARCH_FIRST + archetype number; CAT_REWARD = the reward passives' own category.
M.CAT_ALL, M.CAT_TEAM = 0, 5
M.CAT_ARCH_FIRST = 6
M.CAT_REWARD = 12
M.GENERAL_CATS = { 1, 2, 3, 4, 5, 12 }
--- Advanced: The game's archetypes (0-5); declared archetypes take the numbers above NO_ARCHETYPE.
M.N_ARCHETYPES = 6
--- Advanced: The passive kind (PASSIVE_SKILL_INFO column 5) of the match passives.
M.KIND_MATCH = 6

-- the game's own passive keys (ps1NNNN) are offered from the tables
local RETAIL_KEY = "^ps1%d%d%d%d$"

local function sort_by_category(c, list)
  table.sort(list, function(a, b)
    local x, y = c.by_id[a], c.by_id[b]
    if x.category ~= y.category then return x.category < y.category end
    return x.key < y.key
  end)
end

-- best[def] keeps the strongest value, then the lowest key
local function keep_best(best, def, value, key, id)
  local b = best[def]
  if b == nil or value > b[1] or (value == b[1] and key < b[2]) then best[def] = { value, key, id } end
end

-- the ids of `ids` in category `cat` (CAT_ALL = any) whose definition is not in `exclude`
local function in_category(c, ids, cat, exclude)
  local v = {}
  for _, id in ipairs(ids) do
    local p = c.by_id[id]
    if (cat == M.CAT_ALL or p.category == cat) and not exclude[p.def] then v[#v + 1] = id end
  end
  return v
end

-- CAT_ALL and every general / archetype category for which pick(cat) is not empty
local function non_empty_categories(c, pick)
  local v = { M.CAT_ALL }
  for _, cats in ipairs({ M.GENERAL_CATS, c.arch_cats }) do
    for _, cat in ipairs(cats) do
      if #pick(cat) > 0 then v[#v + 1] = cat end
    end
  end
  return v
end

--- Advanced: True for a general list category.
function M.is_general_category(cat)
  return (cat >= 1 and cat <= M.CAT_TEAM) or cat == M.CAT_REWARD
end

--- Advanced: The archetype of a list category, nil for a general one.
function M.category_archetype(c, cat)
  if cat >= M.CAT_ARCH_FIRST and cat < M.CAT_ARCH_FIRST + M.N_ARCHETYPES then return cat - M.CAT_ARCH_FIRST end
  if cat ~= M.CAT_REWARD and c.custom[cat - M.CAT_ARCH_FIRST] then return cat - M.CAT_ARCH_FIRST end
  return nil
end

--- Advanced: The passives the declaring mods mark exclusive: declared exclusive, or auto and a character's own passive.
function M.exclusive(offered, own_ids)
  local out = {}
  for id, ex in pairs(offered) do
    if ex == true or (ex == "auto" and own_ids[id]) then out[id] = true end
  end
  return out
end

--- Advanced: Who may hold a passive a mod offers: its declared holders, else by its kind (an archetype passive the
--- players, a general one the staff); answers { [word] = true } of player, staff (every staff role) and the names of the
--- staff roles.
function M.holders_of(declared, archetype)
  if declared == nil then return { player = archetype ~= nil, staff = archetype == nil } end
  local out = {}
  for _, h in ipairs(declared) do out[h] = true end
  return out
end

--- Advanced: A new catalog from the passive rows `raws` ({ id, kind, key, defs, value }), their definitions `defs`
--- ({ category, builds, effects }) and `offer` ({ mods, exclusive, rewards, archetype_of, custom, hidden, holders });
--- `diamond` = the Diamond rarities (their passives are kept apart for staff cards). `offer.hidden` ({ [id] = true },
--- optional): the passives whose required option row is off; they are offered nowhere and read as an empty slot
--- (M.is_hidden). `offer.holders` ({ [id] = { words } }, optional): who holds a mod's passive (M.holders_of); a
--- staff-held one goes to its staff roles (M.staff_offers), a player-held one to the player lists.
function M.build(raws, defs, offer, diamond)
  local c = { by_id = {}, list = {}, exclusive = offer.exclusive, specials = {}, restricted = {}, custom_defs = {},
    custom = offer.custom, arch_cats = {}, diamond = diamond, hidden = {}, staff_offers = {} }
  for id in pairs(offer.hidden or {}) do c.hidden[id] = true end
  for a = 0, M.N_ARCHETYPES - 1 do c.arch_cats[#c.arch_cats + 1] = M.CAT_ARCH_FIRST + a end
  local numbers = {}
  for n in pairs(offer.custom) do numbers[#numbers + 1] = n end
  table.sort(numbers)
  for _, n in ipairs(numbers) do c.arch_cats[#c.arch_cats + 1] = M.CAT_ARCH_FIRST + n end
  local best = {}
  for _, r in ipairs(raws) do
    local def = r.defs[1]
    local d = def and defs[def]
    if r.kind == M.KIND_MATCH and d then
      local arch
      local declared = offer.archetype_of[r.id]
      if declared and c.custom[declared] then arch = declared end
      if arch == nil then
        for _, b in ipairs(d.builds) do
          if b < M.N_ARCHETYPES then arch = b break end
        end
      end
      if arch == nil then arch = M.category_archetype(c, d.category) end
      local reward = false
      if arch == nil and M.is_general_category(d.category) then
        for _, e in ipairs(d.effects) do reward = reward or offer.rewards[e] == true end
      end
      local category = reward and M.CAT_REWARD or d.category
      if declared and arch == declared then
        category = M.CAT_ARCH_FIRST + declared
        c.custom_defs[def] = declared
      end
      c.by_id[r.id] = { id = r.id, key = r.key, def = def, category = category, archetype = arch, value = r.value }
      local pickable = r.key:match(RETAIL_KEY) ~= nil
      if offer.mods[r.id] then
        local h = M.holders_of(offer.holders and offer.holders[r.id], arch)
        pickable = h.player
        c.staff_offers[#c.staff_offers + 1] = { id = r.id, holders = h }
      end
      if pickable and not offer.exclusive[r.id] and not c.hidden[r.id] and (M.is_general_category(category) or M.category_archetype(c, category) ~= nil) then
        keep_best(best, def, r.value, r.key, r.id)
      end
    end
  end
  for _, b in pairs(best) do c.list[#c.list + 1] = b[3] end
  sort_by_category(c, c.list)
  return c
end

local function remove_from_list(c, set)
  local v = {}
  for _, id in ipairs(c.list) do
    if not set[id] then v[#v + 1] = id end
  end
  c.list = v
end

--- Advanced: True when passive `id` is hidden: its required option row is off. A hidden passive is offered in no list
--- and every slot that holds it reads empty, while the stored choices and the cards keep it.
function M.is_hidden(c, id)
  return id ~= nil and id ~= 0 and c.hidden[id] == true
end

--- Advanced: Hides the rarity versions of the hidden passives too (a slot holds the version of its card's rarity); call
--- it after M.set_versions.
function M.hide_versions(c)
  for id in pairs(c.hidden) do
    local row = c.versions and c.versions[id]
    for _, v in ipairs(row or {}) do
      if v ~= 0 then c.hidden[v] = true end
    end
  end
end

--- Advanced: Sets the specials anyone may pick (they leave the general list); answers the ids that are no passives.
function M.set_shared_specials(c, ids)
  local unknown, set = {}, {}
  c.specials = {}
  for _, id in ipairs(ids) do
    if not c.by_id[id] then
      unknown[#unknown + 1] = id
    elseif not set[id] and not c.hidden[id] then
      set[id] = true
      c.specials[#c.specials + 1] = id
    end
  end
  remove_from_list(c, set)
  return unknown
end

--- Advanced: Sets the specials only some characters may pick ({ id, who }); answers the ids that are no passives.
function M.set_restricted_specials(c, rows)
  local unknown, set = {}, {}
  c.restricted = {}
  for _, r in ipairs(rows) do
    if not c.by_id[r.id] then
      unknown[#unknown + 1] = r.id
    elseif not c.hidden[r.id] then
      local found
      for _, x in ipairs(c.restricted) do
        if x.id == r.id then found = x end
      end
      if not found then
        found = { id = r.id, who = {} }
        c.restricted[#c.restricted + 1] = found
      end
      for _, w in ipairs(r.who) do found.who[w] = true end
      set[r.id] = true
    end
  end
  remove_from_list(c, set)
  return unknown
end

--- Advanced: The archetype of a passive, nil for a general one.
function M.archetype(c, id)
  local p = c.by_id[id]
  return p and p.archetype
end

--- Advanced: True for an archetype passive.
function M.is_archetype(c, id)
  return M.archetype(c, id) ~= nil
end

--- Advanced: The effect definition of a passive.
function M.def_of(c, id)
  local p = c.by_id[id]
  return p and p.def
end

--- Advanced: True when the passive is in the general / archetype lists.
function M.is_pickable(c, id)
  for _, x in ipairs(c.list) do
    if x == id then return true end
  end
  return false
end

--- Advanced: The passives of an archetype slot (archetype passives) or of a general slot, in category `cat`.
function M.pick_list(c, archetype_slot, cat, exclude)
  local v = {}
  for _, id in ipairs(c.list) do
    local p = c.by_id[id]
    local class_ok
    if archetype_slot then class_ok = p.archetype ~= nil else class_ok = p.archetype == nil and M.is_general_category(p.category) end
    if class_ok and (cat == M.CAT_ALL or p.category == cat) and not exclude[p.def] then v[#v + 1] = id end
  end
  return v
end

--- Advanced: The categories of a slot class with at least one passive (CAT_ALL first).
function M.categories(c, archetype_slot, exclude)
  local v = { M.CAT_ALL }
  for _, cat in ipairs(archetype_slot and c.arch_cats or M.GENERAL_CATS) do
    if #M.pick_list(c, archetype_slot, cat, exclude) > 0 then v[#v + 1] = cat end
  end
  return v
end

--- Advanced: The passives a slot of kind `kind` lists in category `cat`.
function M.pick(c, kind, cat, exclude)
  if kind == Rules.GENERAL then return M.pick_list(c, false, cat, exclude) end
  if kind == Rules.ARCHETYPE then return M.pick_list(c, true, cat, exclude) end
  return in_category(c, c.list, cat, exclude)
end

--- Advanced: The categories a slot of kind `kind` offers.
function M.kind_categories(c, kind, exclude)
  if kind == Rules.GENERAL then return M.categories(c, false, exclude) end
  if kind == Rules.ARCHETYPE then return M.categories(c, true, exclude) end
  if kind == Rules.SPECIAL then return { M.CAT_ALL } end
  return non_empty_categories(c, function(cat) return M.pick(c, kind, cat, exclude) end)
end

local function restricted_to(c, id, who)
  for _, r in ipairs(c.restricted) do
    if r.id == id then
      for _, w in ipairs(who) do
        if w ~= 0 and r.who[w] then return true end
      end
    end
  end
  return false
end

--- Advanced: True when the special slot of a character (own passive `own`, ids `who`) may hold passive `id`.
function M.special_allowed(c, own, who, id)
  if id == 0 then return false end
  if own ~= 0 and id == own then return true end
  for _, x in ipairs(c.specials) do
    if x == id then return true end
  end
  return restricted_to(c, id, who)
end

--- Advanced: The passives the special slot of a character lists (his own first).
function M.special_list(c, own, who, exclude)
  local v, has = {}, {}
  if own ~= 0 then v[1] = own has[own] = true end
  local function add(id)
    if has[id] then return end
    local d = M.def_of(c, id)
    if d == nil or not exclude[d] then
      v[#v + 1] = id
      has[id] = true
    end
  end
  for _, id in ipairs(c.specials) do add(id) end
  for _, r in ipairs(c.restricted) do
    if restricted_to(c, r.id, who) then add(r.id) end
  end
  return v
end

--- Advanced: The listed passives of archetype `a`, in list order.
function M.archetype_defaults(c, a)
  local v = {}
  for _, id in ipairs(c.list) do
    if c.by_id[id].archetype == a then v[#v + 1] = id end
  end
  return v
end

--- Advanced: Sets the rarity version rows (passive_skill_rarity_table: idList[0..5] keyed by idList[0]) and the resolver.
function M.set_versions(c, rows, resolve)
  c.versions, c.resolve_version = rows, resolve
end

--- Advanced: The version of `id` a card of `rarity` uses (the id itself when it has no rarity row).
function M.version_at(c, id, rarity)
  if c.resolve_version then return c.resolve_version(id, rarity or 0) end
  return id
end

--- Advanced: The value of passive `id` at `rarity`.
function M.value_at(c, id, rarity)
  local p = c.by_id[M.version_at(c, id, rarity)] or c.by_id[id]
  return p and p.value or 0
end

-- a passive with a Diamond version (its 6th rarity column) is a Diamond passive
local function is_diamond_passive(c, id)
  local row = c.versions and c.versions[id]
  return row ~= nil and (row[6] or 0) ~= 0
end

--- Advanced: Sets the passives of a staff role (its items' passives); answers the ids that are no passives.
function M.set_staff(c, role, ids)
  c.staff_all = c.staff_all or {}
  c.staff_cache = {}
  local v, has, unknown = {}, {}, {}
  for _, id in ipairs(ids) do
    if not c.by_id[id] then
      unknown[#unknown + 1] = id
    elseif not has[id] then
      has[id] = true
      v[#v + 1] = id
    end
  end
  c.staff_all[role] = v
  return unknown
end

--- Advanced: The mods' passives the staff role `role` holds besides its items' passives.
function M.staff_offers(c, role)
  local ids = {}
  for _, o in ipairs(c.staff_offers) do
    if o.holders.staff or o.holders[role] then ids[#ids + 1] = o.id end
  end
  return ids
end

--- Advanced: How many passives a staff role has.
function M.staff_count(c, role)
  return c.staff_all and c.staff_all[role] and #c.staff_all[role] or 0
end

--- Advanced: The list and the set of a staff role's passives at `rarity` (the strongest of each definition; Diamond
--- passives only on a Diamond card), cached per role and rarity.
function M.staff_list(c, role, rarity)
  rarity = rarity or 0
  c.staff_cache = c.staff_cache or {}
  c.staff_cache[role] = c.staff_cache[role] or {}
  local hit = c.staff_cache[role][rarity]
  if hit then return hit[1], hit[2] end
  local best = {}
  for _, id in ipairs(c.staff_all and c.staff_all[role] or {}) do
    if not M.is_hidden(c, id) and (c.diamond[rarity] or not is_diamond_passive(c, id)) then
      local p = c.by_id[id]
      keep_best(best, p.def, M.value_at(c, id, rarity), p.key, id)
    end
  end
  local list, set = {}, {}
  for _, b in pairs(best) do
    list[#list + 1] = b[3]
    set[b[3]] = true
  end
  sort_by_category(c, list)
  c.staff_cache[role][rarity] = { list, set }
  return list, set
end

--- Advanced: True when a staff card of `role` and `rarity` may hold passive `id`.
function M.staff_allowed(c, role, rarity, id)
  if id == 0 or role == nil then return false end
  local _, set = M.staff_list(c, role, rarity)
  return set[id] == true
end

--- Advanced: A staff role's passives in category `cat`.
function M.staff_pick(c, role, rarity, cat, exclude)
  return in_category(c, (M.staff_list(c, role, rarity)), cat, exclude)
end

--- Advanced: The categories a staff card offers.
function M.staff_categories(c, role, rarity, exclude)
  return non_empty_categories(c, function(cat) return M.staff_pick(c, role, rarity, cat, exclude) end)
end

return M
