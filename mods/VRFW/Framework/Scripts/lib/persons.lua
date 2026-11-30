-- Advanced: Persons: the versions of one character are every chara_base with the same name in each of NAME_LANGUAGES, then the mods' identity rules.

local M = {}

local u32 = VRFW.ids.unsigned
local Names = VRFW.names

-- Text languages whose names must all match for two cards to be the same person.
local NAME_LANGUAGES = { "ja", "en" }

local PERSON = nil       -- chara_base id -> the person's id (the first chara_base id of his versions)
local VERSIONS = nil     -- the person's id -> every chara_base id of the person
local OWN_PERSON = {}    -- declared cards that are no version of the others with their name
local SAME_PERSON = {}   -- declared groups of characters whose persons are one person

local function groups()
  local chars = VRFW.character.characters()
  local text_ids, seen = {}, {}
  for _, c in ipairs(chars) do
    local t = u32(c.name_text or 0)
    if t ~= 0 and not seen[t] then
      seen[t] = true
      text_ids[#text_ids + 1] = t
    end
  end
  local names = {}
  for i, lang in ipairs(NAME_LANGUAGES) do names[i] = Names.chara_names(text_ids, lang) end
  local by_key, out = {}, {}
  for _, c in ipairs(chars) do
    local t = u32(c.name_text or 0)
    local parts = {}
    for i = 1, #NAME_LANGUAGES do
      local s = t ~= 0 and names[i][t] or ""
      if s == "" then
        parts = nil
        break
      end
      parts[i] = s
    end
    if parts then
      local key = table.concat(parts, "\n")
      local g = by_key[key]
      if not g then
        g = {}
        by_key[key] = g
        out[#out + 1] = g
      end
      g[#g + 1] = u32(c.id)
    end
  end
  -- only the persons with two or more versions are kept (a lone character is his own person)
  local kept = {}
  for _, g in ipairs(out) do
    if #g > 1 then kept[#kept + 1] = g end
  end
  return { groups = kept }
end

-- the versions of `base` as built so far
local function versions_of(base)
  return VERSIONS[PERSON[base] or 0] or { base }
end

-- makes `list` one person (its first id names him); a list of one card is his own person
local function register(list)
  if #list < 2 then return end
  VERSIONS[list[1]] = list
  for _, b in ipairs(list) do PERSON[b] = list[1] end
end

-- takes every version of `base` out of his person, answers them
local function take_person(base)
  local list = versions_of(base)
  VERSIONS[PERSON[base] or 0] = nil
  for _, b in ipairs(list) do PERSON[b] = nil end
  return list
end

-- a declared own person: the card leaves the person his name gave him
local function separate(base)
  local rest = {}
  for _, b in ipairs(take_person(base)) do
    if b ~= base then rest[#rest + 1] = b end
  end
  register(rest)
end

-- a declared same-person group: the persons of its characters become one person
local function join(group)
  local union, seen = {}, {}
  for _, c in ipairs(group) do
    for _, b in ipairs(take_person(c)) do
      if not seen[b] then
        seen[b] = true
        union[#union + 1] = b
      end
    end
  end
  register(union)
end

local function build()
  if PERSON then return end
  PERSON, VERSIONS = {}, {}
  local ok, kept = pcall(VRFW.derived, "persons", { languages = NAME_LANGUAGES }, groups)
  if not ok or type(kept) ~= "table" or type(kept.groups) ~= "table" then
    VRFW.warn("persons: the character names could not be read (" .. tostring(kept) .. "): every character is his own person")
  else
    for _, g in ipairs(kept.groups) do
      local list = {}
      for i, b in ipairs(g) do list[i] = u32(b) end
      register(list)
    end
  end
  for _, b in ipairs(OWN_PERSON) do separate(b) end
  for _, g in ipairs(SAME_PERSON) do join(g) end
end

--- Internal: Declares the identity rules of the mods: `own` cards are no version of the others with their name, and each
--- group of `same` (lists of chara_base ids) is one person; the persons are built again on the next ask.
function M.declare(own, same)
  OWN_PERSON, SAME_PERSON = {}, {}
  for _, b in ipairs(own or {}) do OWN_PERSON[#OWN_PERSON + 1] = u32(b) end
  for _, g in ipairs(same or {}) do
    local group = {}
    for i, b in ipairs(g) do group[i] = u32(b) end
    SAME_PERSON[#SAME_PERSON + 1] = group
  end
  PERSON, VERSIONS = nil, nil
end

--- Advanced: The person of character `base`: the first chara_base id of his versions (base itself when he has no other).
function M.of_character(base)
  build()
  base = u32(base or 0)
  return PERSON[base] or base
end

--- Internal: Every version of character `base` (chara_base ids, chara_base order; { base } when he has no other).
function M.versions(base)
  build()
  base = u32(base or 0)
  return VERSIONS[PERSON[base] or 0] or { base }
end

--- Internal: True when characters `a` and `b` are versions of one person.
function M.same(a, b)
  return M.of_character(a) == M.of_character(b)
end

return M
