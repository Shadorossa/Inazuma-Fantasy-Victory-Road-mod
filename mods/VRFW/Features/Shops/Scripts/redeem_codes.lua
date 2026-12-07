-- A code matches without case and without the spaces around it.

RedeemCodes = RedeemCodes or {}

-- the redeem code files, read by their type wherever they sit, and their format version
local TYPE, SCHEMA = "VRFW.Shop.RedeemCode", 1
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
    if tonumber(data.schema) ~= nil and tonumber(data.schema) ~= SCHEMA then
      warn(where .. ": schema " .. tostring(data.schema) .. " of " .. TYPE .. " is not " .. SCHEMA .. ": file left out")
    else
      local list = data.add
      for _, e in ipairs(type(list) == "table" and list or {}) do
        local code = normal_code(e.code)
        local flag = id_of(e.flag)
        local rewards, left_out = {}, {}
        for _, r in ipairs(type(e.rewards) == "table" and e.rewards or {}) do
          local item, n = id_of(r.item), math.floor(tonumber(r.count) or 0)
          if item ~= nil and hidden[item] then
            left_out[#left_out + 1] = tostring(r.item)
          elseif item ~= nil and n > 0 then
            rewards[#rewards + 1] = { item, n }
          end
        end
        local name = tostring(e.id)
        if #left_out > 0 then
          info(where .. ": " .. name .. ": hidden item(s) " .. table.concat(left_out, ", ") .. " not given")
        end
        if #left_out > 0 and #rewards == 0 then
          info(where .. ": " .. name .. ": every reward is hidden: code left out")
        elseif code == nil or flag == nil or #rewards == 0 then
          warn(where .. ": " .. name .. ": needs code, flag and at least one reward: left out")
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
