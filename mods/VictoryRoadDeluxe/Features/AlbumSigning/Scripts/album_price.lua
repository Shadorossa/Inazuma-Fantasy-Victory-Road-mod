-- vrfw: if_mod = "BasicQOL"
-- the price and join level of an album signing ([config.album_signing], the AlbumValues files)
-- The price of an album signing: options.toml [config.album_signing] and the card values of the VictoryRoadDeluxe.AlbumValue
-- files (AlbumValues folder). Asked by Features/AlbumSigning/Patches/all/100_album_prices.lua.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}

local info, warn = VRFW.logger("VictoryRoadDeluxe.AlbumPrice")

local TYPE = "VictoryRoadDeluxe.AlbumValue"
local FIRST_LEVEL = 1
-- The factor of a rarity [config.album_signing.rarity_factor] does not list.
local PLAIN_FACTOR = 1

-- The price rule, built once while the script loads (off the game thread); nil when it could not be built.
local RULE
-- Why the rule could not be built (every signing is refused then), nil when it was built.
local RULE_ERROR

-- { [card] = value } of every active mod's files (load order, a later value wins), the median value and how many cards.
local function declared_values()
  local value_of = {}
  local files, notes = VRFW.declarations.tables(TYPE, "AlbumValue")
  for _, line in ipairs(notes) do warn(line) end
  for _, file in ipairs(files) do
    for _, record in ipairs(file.value) do
      local value = tonumber(record.value)
      for _, card in ipairs(value ~= nil and type(record.cards) == "table" and record.cards or {}) do
        if tonumber(card) ~= nil then value_of[VRFW.ids.unsigned(card)] = value end
      end
    end
  end
  local values = {}
  for _, value in pairs(value_of) do values[#values + 1] = value end
  table.sort(values)
  local median = #values > 0 and values[math.floor((#values + 1) / 2)] or 0
  return value_of, median, #values
end

local function rarity_factors(declared)
  local factor = {}
  for rarity, value in pairs(type(declared) == "table" and declared or {}) do
    local r, f = tonumber(rarity), tonumber(value)
    if r ~= nil and f ~= nil and f >= 0 then factor[math.floor(r)] = f end
  end
  return factor
end

-- the type each setting of [config.album_signing] must have (the values live only in options.toml); the currency is the
-- charging album action's (BasicQOL [config.album_recruit])
local SETTING_TYPES = { base = "number", per_value = "number", per_level = "number", level_cap = "number" }

-- The price rule of [config.album_signing] and the declared card values; an error when a setting is missing.
local function build_rule()
  local config, problems = VRFW.settings.section("album_signing", SETTING_TYPES)
  if config == nil then error(table.concat(problems, "; "), 0) end
  local value_of, median, count = declared_values()
  local built = {
    base = config.base,
    per_value = config.per_value,
    per_level = config.per_level,
    level_cap = config.level_cap,
    factor = rarity_factors(VRFW.config("album_signing.rarity_factor")),
    value_of = value_of,
    median = median,
  }
  info(string.format("album price: %s + %s per value point (%d card(s) valued, median %s) + %s per level",
    tostring(built.base), tostring(built.per_value), count, tostring(median), tostring(built.per_level)))
  return built
end

-- The rule is built while the script loads, so no price command walks the declarations on the game thread.
do
  local ok, built = pcall(build_rule)
  if ok then
    RULE = built
  else
    RULE_ERROR = tostring(built)
    warn("album price rule not built: " .. RULE_ERROR .. ": every album signing is refused")
  end
end

-- The level the price counts: whole, from the first level up to the cap (0 = no cap).
local function priced_level(price_rule, level)
  local whole = math.max(FIRST_LEVEL, math.floor(tonumber(level) or FIRST_LEVEL))
  return price_rule.level_cap > 0 and math.min(whole, price_rule.level_cap) or whole
end

-- The album price of one card at `level`: whole and through the framework's price (VRFW.price: 0 while a free-prices
-- row such as the «Free and unlocked shops» cheat is on).
local function card_price(r, rarity, level, card)
  local factor = r.factor[math.floor(tonumber(rarity) or 0)] or PLAIN_FACTOR
  local value = tonumber(card) ~= nil and r.value_of[VRFW.ids.unsigned(card)] or r.median
  local count = (r.base + r.per_value * value + r.per_level * priced_level(r, level)) * factor
  return VRFW.price(math.max(0, math.floor(count + 0.5)))
end

-- CMND_VICTORYROADDELUXE_ALBUM_PRICES(level, "rarity:card,...") -> { count per entry } (in the currency of the album
-- action that charges it); false and the reason when a price cannot be made (the signing is refused, never free).
function VictoryRoadDeluxe.AlbumPrices(level, cards)
  if RULE == nil then
    warn("album prices refused: " .. RULE_ERROR)
    return false, RULE_ERROR
  end
  local counts = {}
  for _, entry in ipairs(VRFW.strings.split(cards, ",")) do
    if entry ~= "" then
      local rarity, card = string.match(entry, "^(-?%d+):(-?%d+)$")
      local ok, count = pcall(card_price, RULE, tonumber(rarity), level, tonumber(card))
      if not ok then
        local why = "no album price for " .. tostring(entry) .. ": " .. tostring(count)
        warn(why .. ": signing refused")
        return false, why
      end
      counts[#counts + 1] = count
    end
  end
  return counts
end
