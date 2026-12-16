-- The one way to read a game id (a crc, a chara_param, a handle) as a number in a mod script.
local TWO_32 = 4294967296
local TWO_31 = 2147483648
local MAX_U32 = TWO_32 - 1

local function number_of(v)
  local t = type(v)
  if t == "boolean" then
    return v and 1 or 0
  end
  if t ~= "number" and t ~= "string" then
    return nil
  end
  v = tonumber(v)
  if v == nil or v ~= v or v == math.huge or v == -math.huge then
    return nil
  end
  return v
end

local M = {}

--- VRFW.ids.TWO_32: 2^32, the count of 32-bit values (the modulus of an unsigned id). Call: at load or in a handler.
M.TWO_32 = TWO_32

--- VRFW.ids.unsigned_or(v, none): v as an unsigned 32-bit id, or `none` when v is not a number. Call: at load or in a handler.
function M.unsigned_or(v, none)
  local n = number_of(v)
  if n == nil then
    return none
  end
  return math.floor(n) % TWO_32
end

--- VRFW.ids.unsigned(v): v as an unsigned 32-bit id (0 when v is not a number). Call: at load or in a handler.
function M.unsigned(v)
  return M.unsigned_or(v, 0)
end

--- VRFW.ids.signed(v): v as a signed 32-bit number. Call: at load or in a handler.
function M.signed(v)
  local n = M.unsigned(v)
  if n >= TWO_31 then
    return n - TWO_32
  end
  return n
end

--- VRFW.ids.is_none(v): whether v means "no id" (nil, -1 or 0xFFFFFFFF). Returns a boolean. Call: at load or in a handler.
function M.is_none(v)
  if v == nil then
    return true
  end
  local n = number_of(v)
  return n == -1 or n == TWO_32 - 1
end

--- VRFW.ids.high_word(v): the high 32 bits of a whole number v of up to 53 bits (a u64 mask), 0 when v is not a number. Call: at load or in a handler.
function M.high_word(v)
  local n = number_of(v)
  if n == nil or n < 0 then
    return 0
  end
  return math.floor(n / TWO_32) % TWO_32
end

--- VRFW.ids.from_words(high, low): the number high * 2^32 + low (exact while high stays below 2^21). Call: at load or in a handler.
function M.from_words(high, low)
  return M.unsigned(high) * TWO_32 + M.unsigned(low)
end

--- VRFW.ids.hex_text(v): id v as 0xXXXXXXXX text. Call: at load or in a handler.
function M.hex_text(v)
  local n = M.unsigned(v)
  return string.format("0x%04X%04X", math.floor(n / 65536), n % 65536)
end

--- VRFW.ids.decimal_text(v): id v as unsigned decimal text; string.format("%d") refuses ids from 2^31 up (its C long is 32 bits). Call: at load or in a handler.
function M.decimal_text(v)
  return string.format("%.0f", M.unsigned(v))
end

-- a whole number in -2^31..2^32-1 -> its u32; nil otherwise (fractions, NaN, infinities, more than 32 bits)
local function whole_id(n)
  if n ~= math.floor(n) or n < -TWO_31 or n > MAX_U32 then
    return nil
  end
  return n % TWO_32
end

-- digits of one class with single "_" between them -> the digits alone; nil when written otherwise
local function digits_of(s, class)
  if s == "" or s:find("^_") or s:find("_$") or s:find("__", 1, true) or s:find("[^" .. class .. "_]") then
    return nil
  end
  return (s:gsub("_", ""))
end

--- VRFW.ids.parse(v[, options]): a number, "0x..." or decimal text as an id; with options.hash_names, a published name (VRFW.published_id) its id and other text its crc32. Call: at load or in a handler.
function M.parse(v, options)
  local t = type(v)
  if t == "number" then
    return whole_id(v)
  end
  if t ~= "string" then
    return nil
  end
  local s = v:match("^%s*(.-)%s*$")
  if s == "" then
    return nil
  end
  local hex = s:match("^0[xX](.*)$")
  if hex ~= nil then
    local digits = digits_of(hex, "%x")
    if digits ~= nil then
      return whole_id(tonumber(digits, 16))
    end
  else
    local sign, decimal = s:match("^(%-?)(.*)$")
    local digits = digits_of(decimal, "%d")
    if digits ~= nil then
      local n = tonumber(digits)
      if sign == "-" then
        n = -n
      end
      return whole_id(n)
    end
  end
  if options ~= nil and options.hash_names then
    -- a published name of the built-in catalog game_names (VRFW.story_cleared) is its id, any other name its crc32
    return M.unsigned(VRFW.published_id(s) or VRFW.crc32(s))
  end
  return nil
end

-- the id a framework resolver gives a key (0 or no answer = unknown), else Id.parse(ref, options)
local function resolved(resolver_name, ref, options)
  -- Hex or decimal text is already an id, so it is never sent to a name resolver that would hash it as a name.
  local written = M.parse(ref)
  if written ~= nil then
    return written
  end
  local resolver = type(VRFW) == "table" and VRFW[resolver_name] or nil
  if type(ref) == "string" and ref ~= "" and resolver ~= nil then
    local ok, id = pcall(resolver, ref)
    local n = ok and (type(id) == "number" or type(id) == "string") and M.unsigned_or(id, nil) or nil
    if n ~= nil and n ~= 0 then
      return n
    end
  end
  return M.parse(ref, options)
end

--- VRFW.ids.character(ref[, options]): the chara_base id of a character reference (number, key or name). Call: at load or in a handler.
function M.character(ref, options)
  return resolved("character", ref, options)
end

--- VRFW.ids.technique(ref[, options]): the move id of a technique reference (number, key or name). Call: at load or in a handler.
function M.technique(ref, options)
  return resolved("technique", ref, options)
end

--- VRFW.ids.item(ref): the item id of an item reference: a number or its text; a mod's item by its key or name, the number its declaration got; a game item by its name or its key (item_config column 11, whose crc32 is the id). nil for a mod's item no active mod declares. Scripts only (not menu Lua). Call: at load or in a handler.
function M.item(ref)
  local written = M.parse(ref)
  if written ~= nil or type(ref) ~= "string" or ref == "" then
    return written
  end
  local id = VRFW.ids.resolve(VRFW.ids.kinds.item, ref) or VRFW.published_id(ref)
  if id == nil and not ref:find(".", 1, true) then
    id = VRFW.crc32(ref)
  end
  return id ~= nil and M.unsigned(id) or nil
end

--- VRFW.ids.per_card(per_character): the function of a card (chara_param id) that answers per_character(its character id), nil when the card is unknown. Call: at load or in a handler.
function M.per_card(per_character)
  return function(card)
    local ok, base = pcall(VRFW.character.base_of, M.unsigned(card))
    if not ok or type(base) ~= "number" then
      return nil
    end
    return per_character(base)
  end
end

--- VRFW.ids.name_crc(name): the id of a game name (a sprite, a row named by text): its crc32; 0 for none (nil or ""). Call: at load or in a handler.
function M.name_crc(name)
  return (name ~= nil and name ~= "") and VRFW.crc32(name) or 0
end

--- VRFW.ids.model_body(model): the menu body (chara_base id) of a VRFW.Model `<mod>.<name>`: crc32 of `<name>` (the row a mod ships named like its model); 0 for none. Call: at load or in a handler.
function M.model_body(model)
  local name = tostring(model or ""):match("^[^.]+%.(.+)$") or tostring(model or "")
  return M.name_crc(name)
end

return M
