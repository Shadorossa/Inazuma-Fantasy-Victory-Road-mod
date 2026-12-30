-- Advanced: The owned / shown rarity rule: at which rarity a card the player does not own is drawn, which rarities of an
-- owned copy count as «owned», which chara_param cards are a character's normal card, and which copy of a card is the best
-- one (docs/framework/rarity-rule.md). A copy's rarity is the one the game uses (VRFW.character.rarity_used).
-- A mod passes its own values (a table of its options.toml); the rule is checked and filled with the game's defaults.
--- Library: the owned / shown rarity rule of a mod.

local M = {}

--- Advanced: The highest rarity value a rule may name.
M.MAX_RARITY = 15
-- The rule a mod gets for every value it does not give: a Legendary card drawn, Legendary copies owned, the five
-- normal card values, the best copy by level, then by the rarity used, then the oldest.
local DEFAULTS = { display_rarity = 4, owned_rarities = { 4 }, card_values = { 0, 1, 2, 3, 4 },
  best_copy = { "level", "used_rarity", "oldest" } }

--- Advanced: The keys a best copy order names, each a comparison of two copies ({ h, rarity, level, stats }): true when
--- `a` is better than `b`. The rarity is the saved one; `used_rarity` compares the rarity the game uses for it; `stats`
--- compares the total of the copy's stats as the player page shows them (trained points included).
M.BEST_COPY_KEYS = {
  stats = function(a, b) return (a.stats or 0) > (b.stats or 0) end,
  used_rarity = function(a, b) return VRFW.character.rarity_used(a.rarity or 0) > VRFW.character.rarity_used(b.rarity or 0) end,
  saved_rarity = function(a, b) return (a.rarity or 0) > (b.rarity or 0) end,
  level = function(a, b) return (a.level or 0) > (b.level or 0) end,
  oldest = function(a, b) return a.h < b.h end,
}
-- The chara_param column (1-based) that tells a normal card from a special one (0..4 = the normal cards).
local CARD_VALUE_COLUMN = 42
local PARAM_COLUMN, BASE_COLUMN = 1, 2

local function is_rarity(x)
  return type(x) == "number" and x == math.floor(x) and x >= 0 and x <= M.MAX_RARITY
end

-- A list of rarity values, or nil when `v` is not one.
local function rarity_list(v)
  if type(v) ~= "table" or #v == 0 then return nil end
  local out = {}
  for _, x in ipairs(v) do
    if not is_rarity(x) then return nil end
    out[#out + 1] = x
  end
  return out
end

--- Advanced: The best copy order `value` (a list of M.BEST_COPY_KEYS names, the first decides first), or nil when it is
--- not one.
function M.best_copy_order(value)
  if type(value) ~= "table" or #value == 0 then return nil end
  local order = {}
  for _, key in ipairs(value) do
    if M.BEST_COPY_KEYS[key] == nil then return nil end
    order[#order + 1] = key
  end
  return order
end

--- Advanced: The comparison of a best copy order (M.best_copy_order): true when copy `a` is better than copy `b`; two
--- copies no key tells apart are equal (false).
function M.better(order)
  return function(a, b)
    for _, key in ipairs(order) do
      local compare = M.BEST_COPY_KEYS[key]
      if compare(a, b) then return true end
      if compare(b, a) then return false end
    end
    return false
  end
end

--- Advanced: The rule of values `values` ({ display_rarity, owned_rarities = list or "any", card_values, best_copy }),
--- and the notes on the values left at their defaults because they were wrong.
function M.from(values, who)
  values = type(values) == "table" and values or {}
  who = who or "rule"
  local notes = {}
  local rule = { display_rarity = DEFAULTS.display_rarity, owned_any = false, owned = {}, card_values = DEFAULTS.card_values,
    best_copy = DEFAULTS.best_copy }
  if values.display_rarity ~= nil then
    if is_rarity(values.display_rarity) then
      rule.display_rarity = values.display_rarity
    else
      notes[#notes + 1] = who .. ": display_rarity must be a whole number 0.." .. M.MAX_RARITY
    end
  end
  local owned = DEFAULTS.owned_rarities
  if values.owned_rarities == "any" then
    rule.owned_any = true
  elseif values.owned_rarities ~= nil then
    owned = rarity_list(values.owned_rarities) or owned
    if owned == DEFAULTS.owned_rarities then notes[#notes + 1] = who .. ": owned_rarities must be \"any\" or a list of rarities" end
  end
  for _, x in ipairs(owned) do rule.owned[x] = true end
  if values.card_values ~= nil then
    local list = rarity_list(values.card_values)
    if list then
      rule.card_values = list
    else
      notes[#notes + 1] = who .. ": card_values must be a list of whole numbers 0.." .. M.MAX_RARITY
    end
  end
  if values.best_copy ~= nil then
    local order = M.best_copy_order(values.best_copy)
    if order then
      rule.best_copy = order
    else
      notes[#notes + 1] = who .. ": best_copy must be a list of stats, used_rarity, saved_rarity, level, oldest"
    end
  end
  return rule, notes
end

--- Advanced: True when an owned copy saved at rarity `rarity` counts as owned under `rule` (by the rarity the game uses).
function M.qualifies(rule, rarity)
  return rule.owned_any or rule.owned[VRFW.character.rarity_used(rarity or 0)] == true
end

--- Advanced: The copies of `owned` ({ h, rarity, level }) that count under `rule`, best first (the rule's best_copy).
function M.candidates(rule, owned)
  local out = {}
  for _, c in ipairs(owned or {}) do
    if M.qualifies(rule, c.rarity) then out[#out + 1] = c end
  end
  table.sort(out, M.better(rule.best_copy))
  return out
end

-- Whether a mod leaves card `param` out of every list, or of the player album (character `hidden = true` / "album").
local function hidden(param)
  return VRFW.character.hidden(param) or VRFW.character.album_hidden(param)
end

--- Advanced: The normal card of each character under `rule`: { [chara_base] = chara_param } (the first row wins), and how
--- many characters have one. A card a mod hides (character `hidden = true` or `hidden = "album"`) is nobody's normal card.
function M.normal_cards(rule)
  local wanted = {}
  for _, v in ipairs(rule.card_values) do wanted[v] = true end
  local out, n = {}, 0
  for _, row in ipairs(VRFW.table.rows("character/chara_param")) do
    local param, base, value = row[PARAM_COLUMN], row[BASE_COLUMN], row[CARD_VALUE_COLUMN]
    if type(param) == "number" and type(base) == "number" and param ~= 0 and base ~= 0
        and wanted[type(value) == "number" and value or 0] then
      base, param = VRFW.ids.unsigned(base), VRFW.ids.unsigned(param)
      if out[base] == nil and not hidden(param) then
        out[base] = param
        n = n + 1
      end
    end
  end
  return out, n
end

--- Advanced: A text of the rule for logs ("display 4, owned 4, cards 0/1/2/3/4, best level/used_rarity/oldest").
function M.text(rule)
  local owned = {}
  if rule.owned_any then
    owned[1] = "any"
  else
    for k in pairs(rule.owned) do owned[#owned + 1] = tostring(k) end
    table.sort(owned)
  end
  local cards = {}
  for _, x in ipairs(rule.card_values) do cards[#cards + 1] = tostring(x) end
  return string.format("display %d, owned %s, cards %s, best %s", rule.display_rarity, table.concat(owned, "/"),
    table.concat(cards, "/"), table.concat(rule.best_copy, "/"))
end

-- The values of a rule a declaration record may set.
local RULE_VALUES = { "display_rarity", "owned_rarities", "card_values" }

--- Advanced: `values` with the values the active mods declare for the rule in files of kind `kind` over them (records
--- `[[<kind>]]` with display_rarity / owned_rarities / card_values; load order, a later mod's value wins). Give the
--- answer to `from`. Call: files only, safe at script load.
function M.with_declared(values, kind)
  local merged = {}
  for _, key in ipairs(RULE_VALUES) do merged[key] = type(values) == "table" and values[key] or nil end
  for _, file in ipairs(VRFW.files.declarations(kind)) do
    local records = type(file.data) == "table" and file.data or {}
    for word in string.gmatch(kind, "[^.]+") do
      records = type(records) == "table" and records[word] or nil
    end
    for _, record in ipairs(type(records) == "table" and records or {}) do
      for _, key in ipairs(RULE_VALUES) do
        if record[key] ~= nil then merged[key] = record[key] end
      end
    end
  end
  return merged
end

return M
