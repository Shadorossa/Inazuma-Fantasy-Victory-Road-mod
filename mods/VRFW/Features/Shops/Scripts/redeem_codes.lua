-- vrfw: order = 730
-- A code matches without case and without the spaces around it. A file's keys are its codes, each with the items it
-- gives and how many (`FANTASY26 = { "VR.Currency.Passion_Points" = 1000 }`); its flag is `<mod>.redeemed_<code>`, the
-- flag the walk declares for it (vrfw_base::mods::v2::redeem_code::flag_key).

RedeemCodes = RedeemCodes or {}

-- the redeem code files, read by their type wherever they sit, and their format version
local TYPE = "VRFW.Shop.RedeemCode"
local FLAG_START = "redeemed_"  -- a code's flag: <mod>.redeemed_<code in lower case>
local MAX_REWARDS = 2           -- rows the retail password dialog reads per code

local Id = VRFW.ids

local function warn(...) VRFW.warn("redeem_codes:", ...) end
local function info(...) VRFW.log("redeem_codes:", ...) end

local CODES = nil

-- a code as typed: no spaces around it, upper case
local function normal_code(text)
  if type(text) ~= "string" then return nil end
  local code = VRFW.strings.trim(text):upper()
  if code == "" then return nil end
  return code
end

-- a game id: a number, "0x…" text, or a name (its crc32)
local function id_of(v)
  if type(v) == "number" then return Id.unsigned(v) end
  if type(v) ~= "string" or v == "" then return nil end
  if v:match("^0[xX]%x+$") then return Id.unsigned(tonumber(v)) end
  return VRFW.crc32(v)
end

local function build()
  local codes = {}
  local hidden = VRFW.item.hidden_set()  -- items a mod takes out of the game: no code gives them
  local ok, files = pcall(VRFW.files.declarations, TYPE)
  if not ok or type(files) ~= "table" then return codes end
  local count = 0
  for _, f in ipairs(files) do
    local data = type(f.data) == "table" and f.data or {}
    local where = string.format("mods/%s/%s", tostring(f.mod), tostring(f.file))
    local written = {}
    for key, gives in pairs(data) do
      if type(gives) == "table" then written[#written + 1] = key end
    end
    table.sort(written)
    for _, key in ipairs(written) do
      local code = normal_code(key)
      local flag = code and VRFW.crc32(string.format("%s.%s%s", tostring(f.mod), FLAG_START, code:lower())) or nil
      local items = {}
      for item in pairs(data[key]) do items[#items + 1] = item end
      table.sort(items)
      local rewards, left_out = {}, {}
      for _, item_name in ipairs(items) do
        local item, n = id_of(item_name), math.floor(tonumber(data[key][item_name]) or 0)
        if item ~= nil and hidden[item] then
          left_out[#left_out + 1] = tostring(item_name)
        elseif item ~= nil and n > 0 then
          rewards[#rewards + 1] = { item, n }
        end
      end
      local name = tostring(key)
      if #left_out > 0 then
        info(where .. ": " .. name .. ": hidden item(s) " .. table.concat(left_out, ", ") .. " not given")
      end
      if #left_out > 0 and #rewards == 0 then
        info(where .. ": " .. name .. ": every reward is hidden: code left out")
      elseif code == nil or flag == nil or #rewards == 0 then
        warn(where .. ": " .. name .. ": needs at least one item to give: left out")
      elseif #rewards > MAX_REWARDS then
        warn(where .. ": " .. name .. ": more than " .. MAX_REWARDS .. " rewards: left out")
      elseif codes[code] ~= nil then
        warn(where .. ": " .. name .. ": code " .. code .. " already declared by " .. codes[code].NAME .. ": left out")
      else
        codes[code] = { NAME = name, FLAG = flag, REWARDS = rewards }
        count = count + 1
      end
    end
  end
  if count > 0 then VRFW.log("redeem_codes:", count, "code(s)") end
  return codes
end

-- CMND_VRFW_REDEEM_CODE_FIND
function RedeemCodes.Find(text)
  if CODES == nil then CODES = build() end
  local code = normal_code(text)
  local entry = code and CODES[code] or nil
  if entry == nil then return nil end
  local rewards = {}
  for i, r in ipairs(entry.REWARDS) do rewards[i] = { r[1], r[2] } end
  return { FLAG = entry.FLAG, REWARDS = rewards }
end
