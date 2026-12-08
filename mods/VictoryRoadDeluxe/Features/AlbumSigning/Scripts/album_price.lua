-- The price of an album signing: options.toml [config.album] and the card values of the VictoryRoadDeluxe.AlbumValue
-- files (AlbumValues folder). Asked by Features/AlbumSigning/Patches/all/100_album_prices.lua.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}

local info, warn = VRFW.logger("VictoryRoadDeluxe.AlbumPrice")

local TYPE = "VictoryRoadDeluxe.AlbumValue"
local SCHEMA_VERSION = 1
local FIRST_LEVEL = 1
-- The factor of a rarity [config.album.rarity_factor] does not list.
local PLAIN_FACTOR = 1

-- The price rule, built once while the script loads (off the game thread); false = signing is free (no currency).
local RULE

-- { [card] = value } of every active mod's files (load order, a later value wins), the median value and how many cards.
local function declared_values()
  local value_of = {}
  for _, file in ipairs(VRFW.files.declarations(TYPE)) do
    local where = string.format("mods/%s/%s", tostring(file.mod), tostring(file.file))
    local data = type(file.data) == "table" and file.data or {}
    if data.type ~= TYPE or tonumber(data.schema) ~= SCHEMA_VERSION then
      warn(where .. ": type " .. tostring(data.type) .. " schema " .. tostring(data.schema) .. " is not " .. TYPE .. " schema " .. SCHEMA_VERSION .. ": file left out")
    else
      local own = type(data.VictoryRoadDeluxe) == "table" and data.VictoryRoadDeluxe.AlbumValue or nil
      for _, record in ipairs(type(own) == "table" and own or {}) do
        local value = tonumber(record.value)
        for _, card in ipairs(value ~= nil and type(record.cards) == "table" and record.cards or {}) do
          if tonumber(card) ~= nil then value_of[VRFW.ids.unsigned(card)] = value end
        end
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

-- The price rule of [config.album] and the declared card values; false when [config.album] names no currency.
local function build_rule()
  local config = VRFW.config("album")
  if type(config) ~= "table" or type(config.currency) ~= "string" or config.currency == "" then
    warn("options.toml [config.album] has no currency: album signings are free")
    return false
  end
  local value_of, median, count = declared_values()
  local built = {
    item = VRFW.crc32(config.currency),
    base = tonumber(config.base) or 0,
    per_value = tonumber(config.per_value) or 0,
    per_level = tonumber(config.per_level) or 0,
    level_cap = tonumber(config.level_cap) or 0,
    factor = rarity_factors(config.rarity_factor),
    value_of = value_of,
    median = median,
    icon_atlas = config.icon_atlas,
    icon_sprite = config.currency,
  }
  info(string.format("album price: %s, %s + %s per value point (%d card(s) valued, median %s) + %s per level",
    config.currency, tostring(built.base), tostring(built.per_value), count, tostring(median), tostring(built.per_level)))
  return built
end

-- The rule is built while the script loads, so no price command walks the declarations on the game thread.
do
  local ok, built = pcall(build_rule)
  if not ok then warn("album price rule not built: " .. tostring(built) .. ": album signings are free") end
  RULE = ok and built or false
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

-- CMND_VICTORYROADDELUXE_ALBUM_PRICES(level, "rarity:card,...") -> { count per entry }, the currency's icon atlas, its
-- sprite, its item id; nothing but an empty list when signing is free.
function VictoryRoadDeluxe.AlbumPrices(level, cards)
  local counts = {}
  local r = RULE
  if not r then return counts end
  for _, entry in ipairs(VRFW.strings.split(cards, ",")) do
    if entry ~= "" then
      local rarity, card = string.match(entry, "^(-?%d+):(-?%d+)$")
      local ok, count = pcall(card_price, r, tonumber(rarity), level, tonumber(card))
      if not ok then warn("no album price for " .. tostring(entry) .. ": " .. tostring(count)) end
      counts[#counts + 1] = ok and count or 0
    end
  end
  return counts, r.icon_atlas, r.icon_sprite, r.item
end
