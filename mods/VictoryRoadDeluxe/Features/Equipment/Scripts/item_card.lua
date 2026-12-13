-- vrfw: read_order = "Equipment"
-- The item card's data commands (Features/item_card.toml): every top-level .lua is an entry script.
-- The item card's data (graft victoryroaddeluxe_player_page, parts/item_card*.lua): the effect page and the set page of an
-- equipment item, read from VRFW.item and the item's passive; texts in equipment_keys.toml (item_card_*).

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.ItemCard = VictoryRoadDeluxe.ItemCard or {}
local ItemCard = VictoryRoadDeluxe.ItemCard

local _, warn = VRFW.logger("item_card")
local u32 = VRFW.ids.unsigned

-- The passive block lists a chip's qualifiers (move element, family, kind) can sit in.
local QUALIFIER_LISTS = { "filters", "conditions", "triggers", "counts" }
-- A rate (0..1) times this is its percent, as the chips show it.
local RATE_TO_PERCENT = 100

-- The text of a full text key, nil when it has none.
local function text_of(key)
  local ok, s = pcall(VRFW.text, key)
  return (ok and type(s) == "string" and s ~= "") and s or nil
end

-- The text of a key of this part, nil when it has none.
local function T(key)
  return text_of("VictoryRoadDeluxe." .. key)
end

local function signed(v)
  v = tonumber(v) or 0
  return (v > 0 and "+" or "") .. tostring(v)
end

-- "TechniquePower" -> "technique_power"
local function snake(name)
  return string.lower((string.gsub(name, "(%l)(%u)", "%1_%2")))
end

-- The first block of a type among a passive's qualifier lists.
local function qualifier(passive, type_name)
  for _, list in ipairs(QUALIFIER_LISTS) do
    for _, block in ipairs(passive[list] or {}) do
      if block.type == type_name then return block end
    end
  end
  return nil
end

-- The shown name of a technique family key.
local FAMILY_NAMES = nil
local function family_name(key)
  if FAMILY_NAMES == nil then
    FAMILY_NAMES = {}
    for _, family in ipairs(VRFW.move_families.list()) do
      FAMILY_NAMES[family.key] = (family.text ~= "" and text_of(family.text)) or family.name
    end
  end
  return FAMILY_NAMES[key] or string.match(key, "([^%.]+)$") or key
end

-- [move id] = its element in the game's skill table (1 wind .. 4 mountain, the order of the game's element balls), read
-- once at the first family chip.
local MOVE_ELEMENTS = nil
local function move_elements()
  if MOVE_ELEMENTS then return MOVE_ELEMENTS end
  MOVE_ELEMENTS = {}
  local ok, rows, position = pcall(VRFW.move_kinds.rows, { "skill_id", "element" })
  if not ok then
    warn("the skill table was not read (" .. tostring(rows) .. "): every family chip shows the neutral ball")
    return MOVE_ELEMENTS
  end
  for _, r in ipairs(rows or {}) do
    local id = r[position.skill_id or 0]
    if id then MOVE_ELEMENTS[u32(id)] = tonumber(r[position.element or 0]) or 0 end
  end
  return MOVE_ELEMENTS
end

-- The family of key `key` as VRFW.move_families lists it, nil when no active mod declares it.
local function family_of(key)
  for _, family in ipairs(VRFW.move_families.list()) do
    if family.key == key then return family end
  end
  return nil
end

-- The element every move of family `key` shares, 0 (the neutral ball) when its moves differ or it has none.
local function family_element(key)
  local family, shared = family_of(key), nil
  local elements = move_elements()
  for _, move in ipairs(family and family.moves or {}) do
    local element = elements[move] or 0
    if shared ~= nil and element ~= shared then return 0 end
    shared = element
  end
  return shared or 0
end

-- The moves an effect names: its own `kinds`, else a MoveKind block's.
local function move_name(passive, effect)
  local kinds = type(effect.v.kinds) == "table" and effect.v.kinds or nil
  if not kinds then
    local block = qualifier(passive, "MoveKind")
    kinds = block and block.v.kinds or nil
  end
  local kind = type(kinds) == "table" and kinds[1] or nil
  return (kind and T("item_card_move_" .. kind)) or T("item_card_move_any") or ""
end

local function stat_names(stats)
  local names = {}
  for _, stat in ipairs(type(stats) == "table" and stats or {}) do
    names[#names + 1] = T("item_card_stat_" .. stat) or stat
  end
  return table.concat(names, " / ")
end

-- A passive's chip: its first effect, as a move power by element (the element's technique ball) or family (the ball of
-- the element its moves share, else the neutral ball, and the family's name), or as the text item_card_chip_<block type>.
local function chip_of(passive)
  local effect = passive.effects[1]
  if not effect then return nil end
  local amount = effect.v.value or effect.v.percent or effect.v.units
  if effect.type == "TechniquePower" then
    local element = qualifier(passive, "MoveElement")
    if element and type(element.v.elements) == "table" then
      return { element = element.v.elements[1], value = signed(amount) .. " %" }
    end
    local family = qualifier(passive, "MoveFamily")
    if family and type(family.v.families) == "table" then
      local key = family.v.families[1]
      return { ball = family_element(key), family = family_name(key), value = signed(amount) .. " %" }
    end
  end
  -- A block that names what it changes (a GameEffect's `effect` word) has one text per name, and a text per target
  -- when it has one (item_card_chip_<type>_<word>_<target>, e.g. the team's focus); else the text of the name.
  local key = "item_card_chip_" .. snake(effect.type) .. (type(effect.v.effect) == "string" and ("_" .. effect.v.effect) or "")
  local target = type(effect.v.target) == "string" and effect.v.target ~= "self" and T(key .. "_" .. effect.v.target) or nil
  local template = target or T(key)
  if not template then return nil end
  -- {1} the signed amount, {2} the moves, {3} the stats, {4} the bare amount (a text that says the sign in words)
  return { text = VRFW.text_fold.fill_template(template, signed(amount), move_name(passive, effect), stat_names(effect.v.stats),
    tostring(math.abs(tonumber(amount) or 0))) }
end

-- The framework's export that copies the declared blocks of the passives named (VRFW/Scripts/passives.lua): the passive
-- data is built once in the framework's passive script, never again in this VM (seconds of work, megabytes of tables and
-- more than this script's CPU budget at load: loader.log 2026-11-25).
local FRAMEWORK, DECLARED = "VRFW", "PassiveValue.Declared"

-- [passive key] = its chip, for every passive an equipment item or a set tier names; built at the first card.
local CHIPS = nil
local function chips()
  if CHIPS then return CHIPS end
  local keys, named = {}, {}
  local function add(key)
    if key and not named[key] then named[key], keys[#keys + 1] = true, key end
  end
  for _, item in ipairs(VRFW.item.equipment_bonus_items()) do
    local record = VRFW.item.equipment_bonus(item)
    add(record and record.passive)
  end
  for _, set in ipairs(VRFW.item.equipment_sets()) do
    for _, tier in ipairs(VRFW.item.set_tiers(set.name) or {}) do
      for _, key in ipairs(tier.passives) do add(key) end
    end
  end
  local ok, passives = pcall(VRFW.call_export, FRAMEWORK, DECLARED, keys)
  if not ok or type(passives) ~= "table" then
    warn("the passives of the equipment were not read (" .. tostring(passives) .. "): the cards show no passive chips")
    passives = {}
  end
  local built = {}
  for _, key in ipairs(keys) do
    local passive = passives[key]
    if passive then built[key] = chip_of(passive) or false end
  end
  CHIPS = built
  return CHIPS
end

local function chip(key)
  return key and chips()[key] or nil
end

-- Every equipment set, read once.
local SETS = nil
local function sets()
  SETS = SETS or VRFW.item.equipment_sets()
  return SETS
end

local function set_name(set)
  return (set.text and text_of(set.text)) or string.match(set.name, "([^%.]+)$") or set.name
end

local function holds(set, item)
  for _, member in ipairs(set.members) do
    if u32(member) == item then return true end
  end
  return false
end

-- The sets of an item, and the one it counts for on the player (else the first), with his worn pieces of it.
local function sets_of(item, hdl)
  local all = {}
  for _, set in ipairs(sets()) do
    if holds(set, item) then all[#all + 1] = set end
  end
  if #all == 0 then return all, nil, nil end
  local counted, worn = nil, nil
  if hdl ~= 0 then
    local ok, name, pieces = pcall(VRFW.item.counted_set, hdl, item)
    if ok then counted, worn = name, pieces end
  end
  for _, set in ipairs(all) do
    if set.name == counted then return all, set, worn end
  end
  return all, all[1], nil
end

-- A tier's reward chip: its largest stat, else its first passive.
local function reward_of(tier)
  local best, points = nil, 0
  for stat, value in pairs(tier.stats) do
    if value > points or (value == points and best and stat < best) then best, points = stat, value end
  end
  if best then
    return { stat = best, stat_name = T("item_card_stat_" .. best) or best, value = signed(points) }
  end
  return chip(tier.passives[1])
end

-- The affinity row: position, element, the raised stats (largest first) and the rate chip's text.
local function affinity_of(item, record, hdl)
  if not (record.position or record.element) then return nil end
  local one_rate, both_rate = VRFW.item.affinity_rates()
  local one, both = math.floor(one_rate * RATE_TO_PERCENT + 0.5), math.floor(both_rate * RATE_TO_PERCENT + 0.5)
  local raised = {}
  for stat, value in pairs(record.stats) do
    if value > 0 then raised[#raised + 1] = { stat, value } end
  end
  table.sort(raised, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
  local stats = {}
  for i, raise in ipairs(raised) do stats[i] = raise[1] end
  local fit = nil
  if hdl ~= 0 then
    local ok, answer = pcall(VRFW.item.affinity, item, hdl)
    fit = ok and type(answer) == "table" and answer or nil
  end
  local pos_ok = fit ~= nil and fit.position == true
  local el_ok = fit ~= nil and fit.element == true
  local rate = (pos_ok and el_ok) and "both" or (pos_ok and "one" or "none")
  local shown = fit == nil and one or ((rate == "both") and both or (rate == "one" and one or 0))
  return { position = record.position, element = record.element, stats = stats, pos_ok = pos_ok, el_ok = el_ok, rate = rate,
    text = VRFW.text_fold.fill_template(T("item_card_chip_affinity"), shown, both) }
end

-- Ends a named step of the running command: its slow line (from 16 ms) lists the steps' times.
local mark_step = VRFW.time.mark_step

--- (item, charaStHdl) -> the effect page: { passive = chip, affinity = row, tiers = { { pieces, reward } }, page_names }.
function ItemCard.Page(item, hdl)
  item, hdl = u32(tonumber(item) or 0), u32(tonumber(hdl) or 0)
  local out = { tiers = {},
    page_names = { stats = T("item_card_page_stats"), effect = T("item_card_page_effect"), set = T("item_card_page_set") } }
  mark_step("page: names")
  if item == 0 then return out end
  local record = VRFW.item.equipment_bonus(item)
  mark_step("page: bonus record")
  if record then
    out.passive = chip(record.passive)
    mark_step("page: passive chip")
    out.affinity = affinity_of(item, record, hdl)
    mark_step("page: affinity")
  end
  local _, set = sets_of(item, hdl)
  mark_step("page: sets")
  for _, tier in ipairs(set and VRFW.item.set_tiers(set.name) or {}) do
    local reward = reward_of(tier)
    if reward then out.tiers[#out.tiers + 1] = { pieces = tier.pieces, reward = reward } end
  end
  mark_step("page: set tiers")
  return out
end

--- (item, charaStHdl) -> the set page: { name, count, members, worn, also, title, title_any }, nil for an item of no set.
function ItemCard.Set(item, hdl)
  item, hdl = u32(tonumber(item) or 0), u32(tonumber(hdl) or 0)
  if item == 0 then return nil end
  local all, set, worn = sets_of(item, hdl)
  if not set then return nil end
  local others = {}
  for _, other in ipairs(all) do
    if other ~= set then others[#others + 1] = set_name(other) end
  end
  local also = #others > 0 and VRFW.text_fold.fill_template(T("item_card_set_also"), table.concat(others, ", ")) or nil
  local members = {}
  for i, member in ipairs(set.members) do members[i] = u32(member) end
  return { name = set_name(set), count = #members, members = members, worn = worn, also = also,
    title = T("item_card_set_title"), title_any = T("item_card_set_title_any") }
end
