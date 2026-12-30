--- Internal: Library: the conditions of a player (`{ element = "fire", keshin = true }` of a synergy's pool, docs/framework/synergy.md §1d) and whether a member of a team meets them.
local M = {}

local Id = VRFW.ids
local u32 = Id.unsigned
local Auras = VRFW.auras
local Stats = VRFW.character.stats
local _, warn = VRFW.logger("player_facts")

-- the numbers of the words a condition is written with
local GENDER = { male = 1, female = 2 }
local POSITION = {}
for code, key in pairs(VRFW.rivals.POSITION_KEY) do POSITION[key:lower()] = code end
local CARD_WORDS = { element = VRFW.rivals.ELEMENT, position = POSITION }
-- the aura types a player carries, by their word (vrfw_base::game_data::aura_kinds)
local AURA_WORD = { [0] = "keshin", [1] = "armour", [2] = "miximax", [3] = "totem" }

local function list_of(v) return VRFW.value.list(v, {}) end

-- the set of the numbers `numbers` gives the words of `value`; nil, why when it has no such word
local function numbers_of(value, numbers)
  local out = {}
  for _, word in ipairs(list_of(value)) do
    local n = numbers[tostring(word)]
    if n == nil then return nil, string.format("no %q", tostring(word)) end
    out[n] = true
  end
  return out
end

local function aura_id(name)
  return Auras.id(name) or Id.parse(name, { hash_names = true })
end

--- Internal: Reads the conditions `written` of a player (the facts of himself: his teams, series and tags are sets of characters, which VRFW.teams.groups asks); answers them, or nil, why.
function M.read(written)
  local out = { card = {}, auras = {}, stats = {} }
  for key, numbers in pairs(CARD_WORDS) do
    if written[key] ~= nil then
      local set, why = numbers_of(written[key], numbers)
      if not set then return nil, key .. ": " .. why end
      out.card[key] = set
    end
  end
  if written.gender ~= nil then
    local set, why = numbers_of(written.gender, GENDER)
    if not set then return nil, "gender: " .. why end
    out.gender = set
  end
  if written.year ~= nil then
    out.year = {}
    for _, y in ipairs(list_of(written.year)) do out.year[tonumber(y) or 0] = true end
  end
  for _, word in pairs(AURA_WORD) do
    local v = written[word]
    if v == true then
      out.auras[word] = true
    elseif v ~= nil then
      Auras.load()
      out.auras[word] = {}
      for _, name in ipairs(list_of(v)) do
        local id = aura_id(name)
        if not id then return nil, word .. ": no aura " .. tostring(name) end
        out.auras[word][u32(id)] = true
      end
    end
  end
  for stat, least in pairs(type(written.stats) == "table" and written.stats or {}) do
    local index = Stats.INDEX[stat]
    if not index or not tonumber(least) then return nil, "stats: " .. tostring(stat) .. " = " .. tostring(least) end
    out.stats[index] = tonumber(least)
  end
  -- what of a team's state the conditions ask for: who carries what, and at which level each one is
  out.asks_auras = next(out.auras) ~= nil
  out.asks_level = next(out.stats) ~= nil
  return out
end

-- [aura word] = { aura ids } of what a member carries: an armour stands for its keshin too, and a keshin for the armour it
-- gives his card
local function carried_of(m)
  if m.carried and m.carried.of == m.auras then return m.carried end
  Auras.load()
  local out = { of = m.auras }
  local function add(word, id)
    if not id or id == 0 then return end
    out[word] = out[word] or {}
    out[word][#out[word] + 1] = u32(id)
  end
  for _, id in ipairs(m.auras or {}) do
    local word = AURA_WORD[Auras.type(u32(id)) or -1]
    if word then add(word, id) end
    if word == "armour" then
      add("keshin", Auras.spirit(id))
    elseif word == "keshin" then
      add("armour", VRFW.form.armour_for(id, m.param))
    end
  end
  m.carried = out
  return out
end

local function carries(m, wanted)
  local carried = carried_of(m)
  for word, names in pairs(wanted) do
    local hit = false
    for _, id in ipairs(carried[word] or {}) do
      if names == true or names[id] then hit = true end
    end
    if not hit then return false end
  end
  return true
end

--- Internal: Whether the member `m` of a team ({ base = character, param = card, level, auras = { aura ids } }) meets every condition of `c` (M.read).
function M.holds(c, m)
  if next(c.card) ~= nil then
    local card = VRFW.character.card(m.param)
    if not card then return false end
    for key, set in pairs(c.card) do
      if not set[card[key]] then return false end
    end
  end
  if c.gender or c.year then
    local chara = VRFW.character.character(m.base)
    if not chara then return false end
    if c.gender and not c.gender[chara.gender] or c.year and not c.year[chara.year] then return false end
  end
  if c.asks_auras and not carries(m, c.auras) then return false end
  for index, least in pairs(c.stats) do
    local value = m.level and Stats.published_at(m.param, index, m.level)
    if not value or value < least then return false end
  end
  return true
end

local NOT_READABLE = false

--- Internal: Sets on the members `ms` of the team at `team` what their conditions ask for (`auras`: who carries what; `level`: each one's level) and answers it as one text, which changes when any of it does.
function M.read_state(team, ms, auras, level)
  local parts = {}
  local carried = nil
  if auras then
    local ok, got = pcall(VRFW.extra_slot.carried, team)
    if ok and type(got) == "table" then
      carried = got
    elseif not NOT_READABLE then
      NOT_READABLE = true
      warn("what the players of a team carry is not readable (" .. tostring(got) .. "): the conditions that ask for it stay off")
    end
  end
  for _, m in ipairs(ms) do
    if auras then
      local text = table.concat(carried and carried[m.h] or {}, "+")
      if m.auras_text ~= text then m.auras_text, m.auras = text, carried and carried[m.h] or {} end
      parts[#parts + 1] = text
    end
    if level then
      -- a match copy plays at its saved player's level
      local ok, owner = pcall(VRFW.character.copy_owner, m.h)
      local rec_ok, rec = pcall(VRFW.character.record, ok and type(owner) == "number" and owner or m.h)
      m.level = rec_ok and type(rec) == "table" and tonumber(rec.level) or nil
      parts[#parts + 1] = tostring(m.level)
    end
  end
  return table.concat(parts, ",")
end

return M
