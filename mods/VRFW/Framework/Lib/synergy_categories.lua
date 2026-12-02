-- Advanced: The synergy categories ([[VRFW.SynergyCategory]] of every mod's synergy files) and the rule that two equipped synergies are never of one category (docs/framework/synergy.md §10).
local M = {}

local Id = VRFW.ids
local u32 = Id.unsigned
local info, warn = VRFW.logger("synergy_categories")

-- the type of the synergy files: their [[VRFW.SynergyCategory]] records and the [[VRFW.SynergyRules]] equip rule
local SYNERGY_TYPE, SYNERGY_SCHEMA = "VRFW.Synergy", 1
-- The [[VRFW.SynergyRules]] `equip` value that activates the rule.
local RULE_DISTINCT = "distinct_category"
local KEYS = { id = true, extends = true, order = true, name = true, description = true, colour = true, sheet = true,
  plate = true, plate_active = true, plate_off = true, tab_icon = true, tab_icon_off = true, synergies = true }
-- The suffix of a list tab icon's unfocused sprite in the game's tab icon atlas.
local TAB_ICON_OFF_SUFFIX = "_off"
local EXTEND_KEYS = { extends = true, synergies = true }

local CATS = nil          -- every category in bar order
local BY_KEY = {}         -- "<mod>.<id>" -> category
local OF = {}             -- synergy id (= its item id) -> category
local RULE = nil          -- the mods that turn the rule on (nil: none)

local function hash(v)
  local id = Id.parse(v, { hash_names = true })
  return id and u32(id) or nil
end

-- "#RRGGBB" -> r, g, b (0-255); nil for anything else
local function rgb(v)
  if type(v) ~= "string" then return nil end
  local r, g, b = v:match("^#(%x%x)(%x%x)(%x%x)$")
  if not r then return nil end
  return tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
end

local function full_key(mod, name)
  if type(name) ~= "string" then return nil end
  if name:find("%.") then return name end
  return tostring(mod) .. "." .. name
end

local function read_category(mod, file, c, i)
  local where = string.format("mods/%s/%s: [[VRFW.SynergyCategory]] #%d", tostring(mod), tostring(file), i)
  local allowed = c.extends ~= nil and EXTEND_KEYS or KEYS
  for k in pairs(c) do
    if not allowed[k] then return nil, where .. ": unknown key `" .. tostring(k) .. "`" end
  end
  local synergies = {}
  for _, s in ipairs(VRFW.value.list(c.synergies, {})) do
    local id = hash(s)
    if not id then return nil, where .. ": synergy `" .. tostring(s) .. "` is not a key" end
    synergies[#synergies + 1] = { id = id, key = tostring(s) }
  end
  if c.extends ~= nil then
    return { extends = full_key(mod, c.extends), synergies = synergies, where = where }
  end
  if type(c.id) ~= "string" or not c.id:match("^[a-z0-9_]+$") then return nil, where .. ": id = \"<a-z 0-9 _>\" is required" end
  local r, g, b = rgb(c.colour)
  if not r then return nil, where .. ": colour = \"#RRGGBB\" is required" end
  for _, k in ipairs({ "name", "sheet", "plate" }) do
    if type(c[k]) ~= "string" or c[k] == "" then return nil, where .. ": " .. k .. " is required" end
  end
  for _, k in ipairs({ "tab_icon", "tab_icon_off" }) do
    if c[k] ~= nil and (type(c[k]) ~= "string" or c[k] == "") then return nil, where .. ": " .. k .. " must be a sprite name" end
  end
  local tab_icon_off = c.tab_icon_off or (c.tab_icon and c.tab_icon .. TAB_ICON_OFF_SUFFIX)
  return { key = full_key(mod, c.id), mod = tostring(mod), order = tonumber(c.order) or 0, name = hash(c.name),
    description = c.description and hash(c.description) or 0, r = r, g = g, b = b, sheet = hash(c.sheet),
    plate = hash(c.plate), plate_active = hash(c.plate_active or c.plate), plate_off = hash(c.plate_off or c.plate),
    tab_icon = c.tab_icon and hash(c.tab_icon) or 0, tab_icon_off = tab_icon_off and hash(tab_icon_off) or 0,
    synergies = synergies, where = where }
end

local function join(cat, synergies, where)
  for _, s in ipairs(synergies) do
    local had = OF[s.id]
    if had and had ~= cat then
      warn(string.format("%s: synergy %s is in %s already: left in %s", where, s.key, had.key, had.key))
    elseif not had then
      OF[s.id] = cat
      cat.count = cat.count + 1
    end
  end
end

local function rules_of(schema, d, f)
  for _, r in ipairs(VRFW.declarations.records(schema, d, "SynergyRules") or {}) do
    if r.equip == RULE_DISTINCT then
      RULE = RULE or {}
      RULE[#RULE + 1] = tostring(f.mod)
    elseif r.equip ~= nil then
      warn(string.format("mods/%s/%s: [[VRFW.SynergyRules]] equip = %q is not %q: ignored", tostring(f.mod), tostring(f.file), tostring(r.equip), RULE_DISTINCT))
    end
  end
end

-- every mod's categories, their synergies and the rule, read once
local function read()
  if CATS then return CATS end
  CATS = {}
  local extensions = {}
  local schema = VRFW.declarations.schema(SYNERGY_TYPE)
  local ok, files = pcall(VRFW.files.declarations, SYNERGY_TYPE)
  for _, f in ipairs((schema and ok and type(files) == "table") and files or {}) do
    local d = f.data or {}
    if tonumber(d.schema) == nil or tonumber(d.schema) == SYNERGY_SCHEMA then
      for i, c in ipairs(VRFW.declarations.records(schema, d, "SynergyCategory") or {}) do
        local x, why = read_category(f.mod, f.file, c, i)
        if not x then warn(why .. ": left out")
        elseif x.extends then extensions[#extensions + 1] = x
        elseif BY_KEY[x.key] then warn(x.where .. ": category " .. x.key .. " is declared twice: the second left out")
        else
          x.count = 0
          BY_KEY[x.key] = x
          CATS[#CATS + 1] = x
        end
      end
      rules_of(schema, d, f)
    end
  end
  table.sort(CATS, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.key < b.key
  end)
  for i, c in ipairs(CATS) do
    c.index = i
    join(c, c.synergies, c.where)
  end
  for _, x in ipairs(extensions) do
    local c = BY_KEY[x.extends]
    if c then join(c, x.synergies, x.where)
    else info(x.where .. ": extends " .. tostring(x.extends) .. ", which no active mod declares: skipped") end
  end
  if RULE then
    info(string.format("equip rule distinct_category (%s): %d categories", table.concat(RULE, ", "), #CATS))
  end
  return CATS
end

--- Internal: Every category in bar order: { key, mod, index, order, name, description (text ids), r, g, b, sheet, plate, plate_active, plate_off, tab_icon, tab_icon_off (sprite ids, 0 for no tab icon), count }.
function M.list()
  return read()
end

--- Internal: The category of synergy (item) `id`, or nil.
function M.of(id)
  read()
  return OF[u32(id or 0)]
end

--- Internal: Every categorized synergy: { [synergy id] = category }.
function M.items()
  read()
  return OF
end

--- Internal: True when a mod turns on the rule «two equipped synergies are never of one category».
function M.rule_on()
  read()
  return RULE ~= nil
end

--- Internal: The equip slots as VRFW.equip_rules reads them, for the synergy items `items` (one per slot, 0 = empty).
function M.held(items)
  local out = {}
  for i, item in ipairs(items) do
    local c = M.of(item)
    out[i] = { item = u32(item or 0), group = c and c.key or nil }
  end
  return out
end

--- Internal: The slots (1-based) of `items` whose synergy may not count under the rule ({ [slot] = true }); empty while the rule is off.
function M.inactive(items)
  local off = {}
  if not M.rule_on() then return off end
  for _, slot in ipairs(VRFW.equip_rules.inactive(M.held(items))) do off[slot] = true end
  return off
end

return M
