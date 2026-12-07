-- Advanced: Library: the facts about players a player filter lists (VRFW.chara_facts): for each fact kind, its rows and
-- the rows each card holds. Read by the player filter tab of the bank (Features/CharacterBank/Scripts/chara_filter_tab.lua) and by any mod's
-- own player list (an album, for one), so a kind means the same everywhere (docs/framework/chara-filter-tab.md).
local M = {}

local u32 = VRFW.ids.unsigned
local _, warn = VRFW.logger("chara_facts")

-- chara_body.body_group -> the body build (1..6): the game's own grouping (nie.exe v7.2.1 0x1123250, the build of a
-- body its album filter shows), 0 = a group the game does not place.
local BODY_BUILD = { [0] = 1, 1, 2, 6, 4, 5, 3, 5, 5, 3, 2, 6, 3, 3, 4, 5, 5, 5 }
-- the game's text ids of the six builds (the rows of its album filter's build section), in build order
local BUILD_TEXTS = { 954158314, 1129813381, 3884979346, 276111538, 3930799585, 2253578851 }
-- the key of the base game's row of the `mods` kind
local BASE_GAME_TEXT = "VRFW.chara_facts_base_game"
-- the keys of the `club` kind's rows: in the player's club, not in it yet
local CLUB_TEXTS = { "VRFW.chara_facts_club_in", "VRFW.chara_facts_club_out" }

-- [id] = row of a served table, only the columns named (whole rows of the character tables do not fit a script's memory)
local function by_id(table_id, columns)
  local out = {}
  local ok, rows = pcall(VRFW.table.rows, table_id, columns)
  if ok and type(rows) == "table" then
    for _, r in ipairs(rows) do out[u32(r.id)] = r end
  else
    warn("table not read: " .. table_id .. ": " .. tostring(rows))
  end
  return out
end

-- [chara_base id] = { card ids }, built once per VM from the character index
local cards_by_base = nil
local function cards_of(base)
  if cards_by_base == nil then
    cards_by_base = {}
    local ok, cards = pcall(VRFW.character.cards)
    for _, card in ipairs(ok and type(cards) == "table" and cards or {}) do
      local b = u32(card.base)
      cards_by_base[b] = cards_by_base[b] or {}
      table.insert(cards_by_base[b], u32(card.id))
    end
  end
  return cards_by_base[u32(base)] or {}
end

--- Advanced: VRFW.chara_facts.base_builds(): [chara_base id] = his body build (1..6, the game's own grouping of his
--- model's body; 0 = none), from the served chara_base, chara_model and chara_body tables (mods' characters included).
function M.base_builds()
  local bases = by_id("character/chara_base", { "id", "model" })
  local models, bodies = by_id("character/chara_model", { "id", "body" }), by_id("character/chara_body", { "id", "body_group" })
  local out = {}
  for id, base in pairs(bases) do
    local model = models[u32(base.model or 0)]
    local body = model and bodies[u32(model.body or 0)] or nil
    local group = body and VRFW.value.integer(body.body_group, nil)
    out[id] = group and BODY_BUILD[group] or 0
  end
  return out
end

-- one kind: rows() -> { { name, text = text key | text_id = game text id | label = string } } in a fixed order;
-- bases() -> [chara_base id] = { [row index] = true }
local KINDS = {}

KINDS.body_build = {
  rows = function()
    local rows = {}
    for i, id in ipairs(BUILD_TEXTS) do rows[i] = { name = "build_" .. i, text_id = id } end
    return rows
  end,
  bases = function()
    local out = {}
    for base, build in pairs(M.base_builds()) do
      if build > 0 then out[base] = { [build] = true } end
    end
    return out
  end,
}

-- the archetype tags ([[VRFW.Tag]] of any active mod) by tag name; a character holds the rows his
-- [[VRFW.CharacterTags]] list
local function tag_rows()
  local list = {}
  for name, t in pairs(VRFW.passives.tag_data().tags) do
    local key = t.text or ""
    if key ~= "" and not string.find(key, ".", 1, true) then key = tostring(t.mod) .. "." .. key end
    list[#list + 1] = { name = name, text = key }
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

KINDS.passive_tags = {
  rows = tag_rows,
  bases = function()
    local index_of = {}
    for i, r in ipairs(tag_rows()) do index_of[r.name] = i end
    local out = {}
    for _, e in ipairs(VRFW.passives.tag_data().character_tags) do
      local base = VRFW.passives.character_id(e.character)
      if base and base ~= 0 then
        local set = out[u32(base)] or {}
        for _, t in ipairs(e.tags) do
          if index_of[t] then set[index_of[t]] = true end
        end
        out[u32(base)] = set
      end
    end
    return out
  end,
}

-- the base game, then each mod that holds a character id, in load order, named as in its mod.toml
local mod_rows = nil
local function mods_rows()
  if mod_rows then return mod_rows end
  local ok, owners = pcall(VRFW.ids.owners, "character")
  owners = ok and type(owners) == "table" and owners or {}
  local held = {}
  for _, mod in pairs(owners) do held[mod] = true end
  local rows = { { name = "base_game", text = BASE_GAME_TEXT, mod = "" } }
  local okm, manifests = pcall(VRFW.files.declarations, "mod.toml", "name")
  for _, f in ipairs(okm and type(manifests) == "table" and manifests or {}) do
    local id = tostring(f.mod)
    if held[id] then
      held[id] = nil
      local label = type(f.data) == "table" and type(f.data.name) == "string" and f.data.name ~= "" and f.data.name or id
      rows[#rows + 1] = { name = id, label = label, mod = id }
    end
  end
  mod_rows = { rows = rows, owners = owners }
  return mod_rows
end

KINDS.mods = {
  rows = function() return mods_rows().rows end,
  bases = function()
    local m = mods_rows()
    local index_of = {}
    for i, r in ipairs(m.rows) do index_of[r.mod] = i end
    local out = {}
    for base in pairs(by_id("character/chara_base", { "id" })) do
      out[base] = { [index_of[m.owners[base] or ""] or 1] = true }
    end
    return out
  end,
}

-- the player's club: row 1 = a card in the club, row 2 = not in it yet; the save decides it, so the kind has rows
-- only (no bases): a list that lists it tests its own club
KINDS.club = {
  rows = function()
    local rows = {}
    for i, key in ipairs(CLUB_TEXTS) do rows[i] = { name = i == 1 and "in_club" or "not_in_club", text = key } end
    return rows
  end,
}

--- Advanced: VRFW.chara_facts.kinds(): the fact kinds, sorted by name.
function M.kinds()
  local out = {}
  for name in pairs(KINDS) do out[#out + 1] = name end
  table.sort(out)
  return out
end

--- Advanced: VRFW.chara_facts.known(kind): true when `kind` is a fact kind.
function M.known(kind)
  return KINDS[kind] ~= nil
end

--- Advanced: VRFW.chara_facts.rows(kind): the rows of a kind, { { name, text | text_id | label } } (text = a text key,
--- text_id = a game text id, label = a ready string), in a fixed order; nil for an unknown kind.
function M.rows(kind)
  local k = KINDS[kind]
  if not k then return nil end
  return k.rows()
end

--- Advanced: VRFW.chara_facts.bases(kind): [chara_base id] = { [row index] = true }, the rows each character holds; nil
--- for an unknown kind and for a kind the save decides (`club`).
function M.bases(kind)
  local k = KINDS[kind]
  if not k or not k.bases then return nil end
  return k.bases()
end

--- Advanced: VRFW.chara_facts.cards(kind): [card id] = { [row index] = true }, the rows of each card's character.
function M.cards(kind)
  local bases = M.bases(kind)
  if not bases then return nil end
  local out = {}
  for base, set in pairs(bases) do
    for _, card in ipairs(cards_of(base)) do out[card] = set end
  end
  return out
end

return M
