--- Advanced: Library: the game tables the passive configuration service reads once at start (docs/framework/passive-config.md).
local M = {}

local Id = VRFW.ids
local TableFiles = VRFW.table_files

-- chara_param CHARA_PARAM_INFO columns (1-based): the param id, its chara_base id, the main position, the 5 own passives
local PARAM_COL, BASE_COL, POSITION_COL, OWN_FIRST_COL = 1, 2, 4, 62
-- PASSIVE_SKILL_INFO columns: the id, the kind, the key
local INFO_ID, INFO_KIND, INFO_KEY = 1, 5, 7
-- item_config ITEM_SPECIAL_SKILL_INFO columns: the item id, the item kind, the passive the item gives
local ITEM_ID, ITEM_KIND, ITEM_PASSIVE = 1, 7, 17
-- the rarity versions of a passive: idList[0..5]
local VERSION_COLUMNS = 6

local function file(path)
  return TableFiles.file_name(path)
end

--- Advanced: The chara_param facts: own = { [param] = 5 own passive ids }, position = { [param] = main position },
--- base = { [param] = chara_base id }, own_ids = { [passive] = true }, rows = how many rows were read.
function M.characters()
  local n_slots = VRFW.passive_config.rules.N_SLOTS
  local cols = { PARAM_COL, BASE_COL, POSITION_COL }
  for k = 0, n_slots - 1 do cols[#cols + 1] = OWN_FIRST_COL + k end
  local out = { own = {}, position = {}, base = {}, own_ids = {}, rows = 0 }
  for _, r in ipairs(VRFW.table.raw(file("data/common/gamedata/character/chara_param"), "CHARA_PARAM_INFO", cols)) do
    out.rows = out.rows + 1
    if type(r[PARAM_COL]) == "number" then
      local id = Id.unsigned(r[PARAM_COL])
      if type(r[POSITION_COL]) == "number" then out.position[id] = r[POSITION_COL] end
      if type(r[BASE_COL]) == "number" then out.base[id] = Id.unsigned(r[BASE_COL]) end
      if out.own[id] == nil then
        local s, any = {}, false
        for k = 1, n_slots do
          s[k] = Id.unsigned(r[OWN_FIRST_COL + k - 1])
          any = any or s[k] ~= 0
        end
        if any then
          out.own[id] = s
          for k = 1, n_slots do
            if s[k] ~= 0 then out.own_ids[s[k]] = true end
          end
        end
      end
    end
  end
  return out
end

--- Advanced: The passive rows of passive_skill_config: { id, kind, key, defs = { effect definition ids }, value = the
--- first effect's value }; an error when the file has none.
function M.passives()
  local ents = VRFW.table.entries(file("data/common/gamedata/skill/passive_skill_config"),
    { "PASSIVE_SKILL_EFFECT", "PASSIVE_SKILL_INFO", "PASSIVE_SKILL_INFO_REF_EFFECT" }, false)
  local effects, raws = {}, {}
  for _, e in ipairs(ents) do
    if e.name == "PASSIVE_SKILL_EFFECT" then effects[#effects + 1] = { Id.unsigned(e[1]), tonumber(e[2]) or 0 } end
  end
  for i, e in ipairs(ents) do
    if e.name == "PASSIVE_SKILL_INFO" and type(e[INFO_ID]) == "number" then
      local r = { id = Id.unsigned(e[INFO_ID]), kind = tonumber(e[INFO_KIND]) or 0, key = type(e[INFO_KEY]) == "string" and e[INFO_KEY] or "",
        defs = {}, value = 0 }
      -- its effect reference follows within the next two entries
      local ref = ents[i + 1]
      if ref and ref.name ~= "PASSIVE_SKILL_INFO_REF_EFFECT" then ref = ents[i + 2] end
      if ref and ref.name == "PASSIVE_SKILL_INFO_REF_EFFECT" then
        local first, count = tonumber(ref[1]) or 0, tonumber(ref[2]) or 0
        for k = 0, count - 1 do
          local ef = effects[first + k + 1]
          if ef then
            if k == 0 then r.value = ef[2] end
            r.defs[#r.defs + 1] = ef[1]
          end
        end
      end
      raws[#raws + 1] = r
    end
  end
  if #raws == 0 then error("passive_skill_config: no PASSIVE_SKILL_INFO rows") end
  M.rows = raws
  return raws
end

--- Advanced: The effect value of every game passive ({ [id] = value }: its first PASSIVE_SKILL_EFFECT row, the number
--- its text shows as <VALUE>), read once (from the rows M.passives already read, if any).
function M.values()
  if M.value_by_id then return M.value_by_id end
  local out = {}
  for _, r in ipairs(M.rows or M.passives()) do out[r.id] = r.value end
  M.value_by_id = out
  return out
end

-- the passive_skill_effect_config entries read, each with the part of a definition it holds
local DEFINITION_ENTRIES = {
  PASSIVE_SKILL_EFFECT_INFO = "start",
  PASSIVE_SKILL_EFFECT_INFO_EFFECT_DATA = "effect",
  PASSIVE_SKILL_EFFECT_INFO_GRAND_TOTAL_INFO_BUILD_TYPE_ICON_DATA = "build",
  PASSIVE_SKILL_EFFECT_INFO_LIST_END = "end",
}

--- Advanced: The effect definitions of passive_skill_effect_config: { [def] = { category, builds, effects } } (builds:
--- the game's build icons 0..n_archetypes - 1); an error when the file has none.
function M.definitions(n_archetypes)
  local names = {}
  for name in pairs(DEFINITION_ENTRIES) do names[#names + 1] = name end
  local defs, cur, n = {}, nil, 0
  for _, e in ipairs(VRFW.table.entries(file("data/common/gamedata/soccer/passive_skill_effect_config"), names)) do
    local part = DEFINITION_ENTRIES[e.name]
    if part == "start" then
      cur = { category = math.min(math.max(tonumber(e[2]) or 0, 0), 255), builds = {}, effects = {} }
      defs[Id.unsigned(e[1])] = cur
      n = n + 1
    elseif part == "end" then
      cur = nil
    elseif cur and part == "effect" and type(e[1]) == "number" then
      cur.effects[#cur.effects + 1] = Id.unsigned(e[1])
    elseif cur and part == "build" and type(e[1]) == "number" and e[1] >= 0 and e[1] < n_archetypes then
      cur.builds[#cur.builds + 1] = e[1]
    end
  end
  if n == 0 then error("passive_skill_effect_config: no definition rows") end
  return defs
end

-- the passive_skill_effect_config entries the side reader reads, each with the part of a definition it holds
local SIDE_ENTRIES = {
  PASSIVE_SKILL_EFFECT_INFO = "start",
  PASSIVE_SKILL_EFFECT_INFO_TARGET_DATA = "target",
  PASSIVE_SKILL_EFFECT_INFO_GRAND_TOTAL_INFO_BUFF_ICON_DATA = "icon",
  PASSIVE_SKILL_EFFECT_INFO_LIST_END = "end",
}

--- Advanced: Who each effect definition of passive_skill_effect_config reaches and where the match HUD shows it:
--- { [def] = { targets = { TARGET_DATA code, … }, icons = { buff icon type, … } } }, read once; an error when the file
--- has none.
function M.definition_targets()
  if M.targets_by_def then return M.targets_by_def end
  local names = {}
  for name in pairs(SIDE_ENTRIES) do names[#names + 1] = name end
  local defs, cur, n = {}, nil, 0
  for _, e in ipairs(VRFW.table.entries(file("data/common/gamedata/soccer/passive_skill_effect_config"), names)) do
    local part = SIDE_ENTRIES[e.name]
    if part == "start" then
      cur = { targets = {}, icons = {} }
      defs[Id.unsigned(e[1])] = cur
      n = n + 1
    elseif part == "end" then
      cur = nil
    elseif cur and part == "target" and type(e[1]) == "number" then
      cur.targets[#cur.targets + 1] = e[1]
    elseif cur and part == "icon" and type(e[1]) == "number" then
      cur.icons[#cur.icons + 1] = e[1]
    end
  end
  if n == 0 then error("passive_skill_effect_config: no definition rows") end
  M.targets_by_def = defs
  return defs
end

--- Advanced: The effect definitions of every game passive ({ [id] = { def, … } }), read once (from the rows M.passives
--- already read, if any).
function M.definitions_by_passive()
  if M.defs_by_id then return M.defs_by_id end
  local out = {}
  for _, r in ipairs(M.rows or M.passives()) do out[r.id] = r.defs end
  M.defs_by_id = out
  return out
end

--- Advanced: The basic effect ids whose function is one of `handlers` ({ [function] = true }), from
--- soccer_basic_effect_config: a set, or nil when the file is not readable or names none.
function M.reward_effects(handlers)
  local ok, list = pcall(VRFW.table.raw, file("data/common/gamedata/soccer/soccer_basic_effect_config"), "m_soccerBasicEffectInfoList")
  if not ok or type(list) ~= "table" then return nil end
  local function first(v)
    if type(v) == "table" then v = v[1] end
    return type(v) == "number" and Id.unsigned(v) or nil
  end
  local set, n = {}, 0
  for _, r in ipairs(list) do
    local effect, handler = first(r[1]), first(r[2])
    if effect and handler and handlers[handler] then set[effect], n = true, n + 1 end
  end
  return n > 0 and set or nil
end

--- Advanced: The passives each staff item kind gives ({ [item kind] = { passive ids } } for the kinds of `kinds`), or nil
--- and why item_config is not readable.
function M.staff_passives(kinds)
  local ok, items = pcall(VRFW.table.raw, file("data/common/gamedata/item/item_config"), "ITEM_SPECIAL_SKILL_INFO", { ITEM_ID, ITEM_KIND, ITEM_PASSIVE })
  if not ok or type(items) ~= "table" then return nil, tostring(items) end
  local out = {}
  for kind in pairs(kinds) do out[kind] = {} end
  for _, r in ipairs(items) do
    local list = type(r[ITEM_KIND]) == "number" and out[r[ITEM_KIND]] or nil
    if list and type(r[ITEM_PASSIVE]) == "number" and r[ITEM_PASSIVE] ~= 0 then list[#list + 1] = Id.unsigned(r[ITEM_PASSIVE]) end
  end
  return out
end

--- Advanced: The rarity versions of the passives ({ [idList[0]] = { 6 ids } }), or nil and why the table is not readable.
function M.rarity_versions()
  local ok, rows = pcall(VRFW.table.raw, file("data/common/gamedata/skill/passive_skill_rarity_table_config"), "m_passiveSkillRarityTableList")
  if not ok or type(rows) ~= "table" then return nil, tostring(rows) end
  local versions = {}
  for _, r in ipairs(rows) do
    local l = r.idList or r[1]
    if type(l) == "table" and type(l[1]) == "number" and l[1] ~= 0 then
      local row = {}
      for i = 1, VERSION_COLUMNS do row[i] = Id.unsigned(l[i]) end
      if versions[row[1]] == nil then versions[row[1]] = row end
    end
  end
  return versions
end

--- Advanced: The archetypes the mods declare ([[add]] of VRFW.Character.Archetype): archetype_of = { [passive] = number },
--- custom = { [number] = true } (numbers above the game's «no archetype»).
function M.declared_archetypes()
  local archetype_of, custom = {}, {}
  local none = VRFW.passive_config.rules.NO_ARCHETYPE
  local ok, files = pcall(VRFW.files.declarations, "VRFW.Character.Archetype")
  for _, f in ipairs(ok and type(files) == "table" and files or {}) do
    for _, a in ipairs(type(f.data) == "table" and type(f.data.add) == "table" and f.data.add or {}) do
      local n = tonumber(a.number)
      if n and n == math.floor(n) and n > none and not custom[n] then
        custom[n] = true
        for _, p in ipairs(type(a.passives) == "table" and a.passives or {}) do
          local id = Id.parse(p, { hash_names = true })
          if id then archetype_of[id] = n end
        end
      end
    end
  end
  return archetype_of, custom
end

return M
