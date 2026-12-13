-- vrfw: order = 420
-- Kit variants (docs/framework/kit-variants.md): the pairs of team kits mods declare and the choice per kit kept in the
-- save. A VRFW.Team.KitVariant record without `group` is a group (the X prompts); the walk makes a record with `group`
-- of each kit that writes `variant_of`: its pairs (the kit of the game and the variant, and the twins of the two).

KitVariants = KitVariants or {}

local D = VRFW.declarations
local u32 = VRFW.ids.unsigned
local hex = VRFW.ids.hex_text

local info, warn = VRFW.logger("kit_variants")

-- the save document of the choices: { version, chosen = { [base kit hex] = true } }
local BLOB = "vrfw_kit_variants.json"
local FILE_VERSION = 1

-- kit id (base or variant) -> { base, variant, label, variant_label }; read at the script load (the end of this file)
local by_kit = nil

local STORE = VRFW.save.doc.new(BLOB, {
  aside = false,
  pretty = true,
  log = "kit variants",
  default = function() return { version = FILE_VERSION, chosen = {} } end,
  decode = function(f)
    f.chosen = type(f.chosen) == "table" and f.chosen or {}
    f.version = FILE_VERSION
    return f
  end,
})

-- The key of group `name` of mod `mod`: "<mod>.<name>" in lower case; a name with its mod (`BasicQOL.No_Sponsors`) is whole.
local function group_key(mod, name)
  name = tostring(name)
  if not string.find(name, ".", 1, true) then name = tostring(mod) .. "." .. name end
  return string.lower(name)
end

-- The groups of `list` by key: the records without `group`.
local function groups_of(list)
  local out = {}
  for _, d in ipairs(list) do
    local v = d.v
    if v.group == nil then
      if v.kits ~= nil or v.variants ~= nil then
        warn(string.format("%s: a group of kit variants lists no kits (each kit says `variant_of` and `group`; vrfw upgrade-files writes them)", d.where))
      end
      if v.label == nil or v.variant_label == nil then
        warn(string.format("%s: a group of kit variants writes `label` and `variant_label`: left out", d.where))
      else
        out[group_key(d.mod, v.id)] = v
      end
    end
  end
  return out
end

local function read_pairs()
  local out, count = {}, 0
  local schema, why = D.schema("VRFW.Team.KitVariant")
  if not schema then
    warn(tostring(why))
    return out
  end
  local list = D.load(schema, warn)
  local groups = groups_of(list)
  for _, d in ipairs(list) do
    local v = d.v
    local g = v.group ~= nil and groups[group_key(d.mod, v.group)] or nil
    if v.group == nil then
      -- a group: read by groups_of
    elseif g == nil then
      warn(string.format("%s: no group of kit variants `%s` in mod %s: left out", d.where, tostring(v.group), tostring(d.mod)))
    elseif #(v.kits or {}) ~= #(v.variants or {}) then
      warn(string.format("%s: %d kits and %d variants: left out", d.where, #(v.kits or {}), #(v.variants or {})))
    else
      for i = 1, #v.kits do
        local base, variant = u32(v.kits[i]), u32(v.variants[i])
        if base == 0 or variant == 0 or base == variant then
          warn(string.format("%s: pair %d (%s, %s) is no pair: left out", d.where, i, hex(base), hex(variant)))
        elseif out[base] or out[variant] then
          warn(string.format("%s: pair %d: %s or %s is already in a pair: left out", d.where, i, hex(base), hex(variant)))
        else
          local e = { base = base, variant = variant, label = g.label, variant_label = g.variant_label }
          out[base], out[variant] = e, e
          count = count + 1
        end
      end
    end
  end
  info(string.format("%d kit variant pair(s)", count))
  return out
end

local function pair_of(kit)
  if by_kit == nil then by_kit = read_pairs() end
  return by_kit[u32(kit)]
end

--- kit -> base kit, variant kit, text key of the base's prompt, text key of the variant's prompt (0, 0, "", "": no pair).
function KitVariants.Pair(kit)
  local e = type(kit) == "number" and pair_of(kit) or nil
  if not e then return 0, 0, "", "" end
  return e.base, e.variant, e.label, e.variant_label
end

--- kit[, on] -> true when the variant of the kit's pair is chosen; with `on` the choice is set and saved first.
function KitVariants.Choice(kit, on)
  local e = type(kit) == "number" and pair_of(kit) or nil
  if not e then return false end
  local f = STORE:get()
  if type(f) ~= "table" then return false end
  local key = hex(e.base)
  if on ~= nil then
    local want = on == true or on == 1
    if (f.chosen[key] == true) ~= want then
      f.chosen[key] = want or nil
      local ok, where = STORE:put(f, nil, true)
      if ok then
        info(string.format("kit %s: variant %s -> %s", key, tostring(want), tostring(where)))
      else
        warn(string.format("kit %s: choice not saved (%s)", key, tostring(where)))
      end
    end
  end
  return f.chosen[key] == true
end

-- The pairs are read here, at the script load (off the game thread): read in the first CMND_VRFW_KIT_VARIANT, the
-- declaration files took 74 ms of a menu frame (2026-11-22). A failed read leaves them to the first use.
local read, pairs_read = pcall(read_pairs)
if read then by_kit = pairs_read end
