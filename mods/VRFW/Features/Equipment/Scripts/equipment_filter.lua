-- vrfw: order = 230
-- The equipment facts a filter tab can ask for (docs/framework/equipment-bonus.md, «Filter tabs»): the serve command
-- CMND_VRFW_EQUIPMENT_ITEM_FILTER of the sections of type VRFW.Menu.ItemFilterSection. Glue only: every fact is a read
-- of VRFW.item or of the passive library.

VRFW.equipment_filter = VRFW.equipment_filter or {}

local _, warn = VRFW.logger("equipment_filter")
local unsigned = VRFW.ids.unsigned

local COMMAND = "CMND_VRFW_EQUIPMENT_ITEM_FILTER"
-- The block lists of a passive of the passive library.
local BLOCK_LISTS = { "triggers", "conditions", "filters", "counts", "effects" }

local function nothing() return false end

-- "a,b" -> { "a", "b" }
local function words_of(text)
  local words = {}
  for word in string.gmatch(text, "[^,]+") do words[#words + 1] = word end
  return words
end

-- The framework's passive script exports the declared blocks of the passives named (VRFW/Scripts/passives.lua): it
-- holds the passive data already, so this VM never builds the whole passive data (seconds of work on the game thread
-- at the first filter, megabytes of tables).
local DECLARED = "PassiveValue.Declared"

-- [item] = { blocks = { [block type] = true }, moves = { [move kind] = true } } of the passive the item carries.
local PASSIVE_FACTS = nil

local function passive_facts()
  if PASSIVE_FACTS then return PASSIVE_FACTS end
  local passive_of, keys, named = {}, {}, {}
  for _, item in ipairs(VRFW.item.equipment_bonus_items()) do
    local record = VRFW.item.equipment_bonus(item)
    local key = record and record.passive or nil
    if key then
      passive_of[unsigned(item)] = key
      if not named[key] then named[key], keys[#keys + 1] = true, key end
    end
  end
  local ok, passives = pcall(VRFW.call_script, DECLARED, keys)
  if not ok or type(passives) ~= "table" then
    warn("the passives of the equipment were not read (" .. tostring(passives) .. "): no item holds a passive filter")
    passives = {}
  end
  local facts_of = {}
  for item, key in pairs(passive_of) do
    local passive = passives[key]
    if passive then
      local facts = { blocks = {}, moves = {} }
      for _, list in ipairs(BLOCK_LISTS) do
        for _, block in ipairs(passive[list] or {}) do
          facts.blocks[block.type] = true
          local kinds = type(block.v) == "table" and type(block.v.kinds) == "table" and block.v.kinds or {}
          for _, kind in ipairs(kinds) do facts.moves[kind] = true end
        end
      end
      facts_of[item] = facts
    end
  end
  PASSIVE_FACTS = facts_of
  return PASSIVE_FACTS
end

-- (item) -> true when the item's passive has one of the words among its `field` facts.
local function passive_test(field, argument)
  local words = words_of(argument)
  return function(item)
    local facts = passive_facts()[item]
    if not facts then return false end
    for _, word in ipairs(words) do
      if facts[field][word] then return true end
    end
    return false
  end
end

local PASSIVE_FIELD = { passive_block = "blocks", passive_move = "moves" }

-- A row's test -> (item) -> true when the row holds for the item; `character` = the player the list is for (0 = none).
local function row_test(test, character, rows)
  local what, argument = string.match(test, "^([%a_]+):?(.*)$")
  if what == "set" then
    local members = VRFW.item.set_members(argument)
    if not members then return nil end
    local is_member = {}
    for _, id in ipairs(members) do is_member[unsigned(id)] = true end
    return function(item) return is_member[item] == true end
  elseif what == "element" or what == "position" then
    if argument == "player" then
      if character == 0 then return nothing end
      return function(item)
        local fit = VRFW.item.affinity(item, character)
        return fit ~= nil and fit[what] == true
      end
    end
    return function(item)
      local record = VRFW.item.equipment_bonus(item)
      return record ~= nil and record[what] == argument
    end
  elseif PASSIVE_FIELD[what] then
    return passive_test(PASSIVE_FIELD[what], argument)
  elseif what == "passive_rest" then
    local named = {}
    for _, row in ipairs(rows) do
      local other = type(row.test) == "string" and string.match(row.test, "^([%a_]+):") or nil
      if PASSIVE_FIELD[other] then named[#named + 1] = row_test(row.test, character, rows) end
    end
    return function(item)
      if not passive_facts()[item] then return false end
      for _, other in ipairs(named) do
        if other(item) then return false end
      end
      return true
    end
  elseif what == "set_completes" then
    if character == 0 then return nothing end
    return function(item) return VRFW.item.completes_set(character, item) == true end
  elseif what == "bonus_active" then
    if character == 0 then return nothing end
    return function(item) return VRFW.item.changes_bonus(character, item) == true end
  end
  return nil
end

-- The rows of an `each` list: "sets" = one row per equipment set, by name, shown in the lists of its pieces' slots.
local function row_list(name)
  if name ~= "sets" then return {} end
  local rows = {}
  for _, set in ipairs(VRFW.item.equipment_sets()) do
    local ok, label = pcall(VRFW.text, set.text or "")
    label = (ok and type(label) == "string" and label ~= "") and label or set.name
    rows[#rows + 1] = { name = set.name, label = label, test = "set:" .. set.name, inventories = set.inventories,
      order = VRFW.text_fold.fold(label) }
  end
  table.sort(rows, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.name < b.name
  end)
  return rows
end

-- An item's inventory type: its equip slot (boots 0, bracelet 1, pendant 2, special 3).
local function inventory_of(item)
  local record = VRFW.item.equipment_bonus(item)
  return record and record.slot - 1 or nil
end

if type(VRFW.item_filter) == "table" then
  VRFW.equipment_filter.serve = VRFW.item_filter.server({ command = COMMAND, items = VRFW.item.equipment_bonus_items, test = row_test,
    list = row_list, inventory_of = inventory_of })
else
  warn("VRFW.item_filter is missing: the equipment filter tabs answer nothing")
end
