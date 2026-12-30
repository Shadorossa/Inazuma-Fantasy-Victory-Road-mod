-- Advanced: Derives the uniform of a card's own team from game data (mod overlays included); names no character, team or kit.

local M = {}

local Id = VRFW.ids
local u32 = Id.unsigned

local D = nil          -- tables, read once
local CACHE = {}       -- card -> { uniform, flags, source }

-- the number of keys of table `t`
local function count(t)
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n
end

-- The kit tables (the prebuilt table `chara_kit`, built in Rust from the game tables): uniforms, kit items' models,
-- belong teams' kits per era, the team rosters' kits; the characters and cards come from the framework's index.
local function read_all()
  if D ~= nil then return D end
  local t0 = VRFW.now_ms()
  local K = VRFW.prebuilt("chara_kit")
  D = { uniform = K.uniform, item_uniform = K.item_uniform, kits = K.kits, type_era = K.type_era, eras = K.eras,
        team_uniform = K.team_uniform, roster = K.roster, n_uniform = K.n_uniform }
  D.chara = setmetatable({}, { __index = function(t, base)
    local ok, c = pcall(VRFW.character.character, base)
    if not ok or type(c) ~= "table" then return nil end
    local v = { u32(c.series), u32(c.teams[1]), u32(c.teams[2]), u32(c.teams[3]) }
    rawset(t, base, v)
    return v
  end })
  D.card = setmetatable({}, { __index = function(t, card)
    local ok, c = pcall(VRFW.character.card, card)
    if not ok or type(c) ~= "table" then return nil end
    local v = { u32(c.base), u32(c.position), c.coach == true, c.manager == true }
    rawset(t, card, v)
    return v
  end })
  VRFW.log(string.format("chara_kit: tables read in %d ms (%d uniforms, %d belong teams, %d eras, %d team kits, %d rostered cards; characters and cards: the framework's index)",
    math.floor(VRFW.now_ms() - t0), D.n_uniform, count(D.kits), D.eras, count(D.team_uniform), count(D.roster)))
  return D
end

-- A kit value -> a uniform_config id (itself or the model of a kit item); nil = none.
local function resolve(v)
  v = u32(v)
  if v == 0 then return nil end
  if D.uniform[v] then return v end
  local u = D.item_uniform[v]
  if u ~= nil and D.uniform[u] then return u end
  return nil
end

local team_kit

-- the stand-in kits of belong_team_config and the team whose kit replaces them (config.toml [character]); read once
local function stand_ins()
  if D.stand_in ~= nil then return D.stand_in end
  D.stand_in = { kits = {}, team = 0 }
  for _, k in ipairs(VRFW.config("character.stand_in_kits", {})) do D.stand_in.kits[u32(k)] = true end
  local team = VRFW.config("character.stand_in_kit_team", "")
  if team ~= "" then D.stand_in.team = VRFW.crc32(team) end
  return D.stand_in
end

local function belong_kit(base)
  local c = D.chara[base]
  if c == nil then return nil end
  local era = D.type_era[c[1]]
  for t = 2, 4 do
    local kits = c[t] ~= 0 and D.kits[c[t]] or nil
    if kits ~= nil then
      local v = era and u32(kits[era]) or 0
      local s = stand_ins()
      if s.kits[v] and s.team ~= 0 then
        local u = team_kit(s.team)
        if u then return u end
      end
      return resolve(v) or false
    end
  end
  return nil
end

-- card -> uniform of the first team_config team listing it
local function roster_kit(card)
  return read_all().roster[card]
end

-- team_config id -> its uniform
function team_kit(team)
  return read_all().team_uniform[team]
end

local ITEMS = nil      -- the kit items of item/item_fashion, read once

--- Advanced: The kit items of the game (mod items included), one per uniform: the first row of a uniform in the table
--- wins; a list of { item, uniform, key } in item key order (the same list on every call: read only).
function M.items()
  if ITEMS ~= nil then return ITEMS end
  local first, list = {}, {}
  for _, row in ipairs(VRFW.table.rows("item/item_fashion")) do
    local uniform = u32(row.uniform or 0)
    if uniform ~= 0 and first[uniform] == nil then
      first[uniform] = true
      list[#list + 1] = { item = u32(row.id or 0), uniform = uniform, key = type(row.key) == "string" and row.key or "" }
    end
  end
  table.sort(list, function(a, b)
    if a.key ~= b.key then return a.key < b.key end
    return a.uniform < b.uniform
  end)
  ITEMS = list
  return list
end

--- Internal: Reads the kit tables and the team rosters now, before their first use.
function M.prepare()
  read_all()
end

--- Advanced: The uniform `name` stands for: a uniform id as written, the item key of a kit (`uni_u051901`) or of an outfit
--- (`cos_u110018`), or the key of a mod's kit; nil when the game has none of that name now.
function M.uniform(name)
  local id = VRFW.ids.parse(name)
  if id ~= nil and id ~= 0 then return id end
  local named = VRFW.ids.kit(name)
  if M.exists(named) then return named end
  for _, row in ipairs(VRFW.table.rows("item/item_costume")) do
    local uniform = u32(row.uniform or 0)
    if row.key == name and uniform ~= 0 then return uniform end
  end
  return nil
end

--- Advanced: True when the game has kit `uniform` now (a mod's kit is gone while the mod is off).
function M.exists(uniform)
  read_all()
  return D.uniform[u32(uniform)] == true
end

--- Advanced: The kit of card `card` (in team `team` when given); nil when it has none.
function M.of(card, team)
  card, team = u32(card), u32(team)
  local cache_key = team ~= 0 and (card .. ":" .. team) or card
  local c = CACHE[cache_key]
  if c ~= nil then return c[1], c[2], c[3] end
  read_all()
  local u, src, flags = nil, "none", 0
  if team ~= 0 then
    u = team_kit(team)
    if u then src = "team" end
  end
  local p = D.card[card]
  local own = false
  if p ~= nil then
    if u == nil then
      local b = belong_kit(p[1])
      if b then
        u, src = b, "belong"
      elseif b == false then
        own, src = true, "own"
      end
    end
    if p[2] == 1 then flags = 2 end
  end
  if u == nil and not own and card ~= 0 then
    u = roster_kit(card)
    if u then src = "roster" end
  end
  if u == nil then flags = 0 end
  -- staff cards: the coach's / manager's own clothes, no team kit (uniform 0 with the coach / manager bit, as his face
  -- icon draws a fixed role: docs/framework/card-look.md «Fixed roles»); a team kit with that bit dressed every coach
  -- whose costume the game does not list for that kit in the generic staff tracksuit
  if p ~= nil and (p[3] or p[4]) then
    u, src, flags = nil, "own", p[3] and 16 or 32
  end
  CACHE[cache_key] = { u or 0, flags, src }
  return u or 0, flags, src
end

return M
