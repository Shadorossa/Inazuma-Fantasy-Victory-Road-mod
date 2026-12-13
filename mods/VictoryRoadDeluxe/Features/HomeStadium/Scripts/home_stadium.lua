
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.HomeStadium = VictoryRoadDeluxe.HomeStadium or {}

local info, warn = VRFW.logger("home_stadium")
local crc32 = VRFW.crc32

local TABLE = "soccer/soccer_option_field_info"
local ITEM_FLAG = crc32("GetGlobalItemGetBitFlag")
local CALL, HASH = 0x35, 0x34       -- condition bytecode: a function call by hash, a hash argument

local stadiums = nil                -- { { map, item, order }, … } in list order
local listed = {}                   -- map -> true

local function read_be32(bytes, i)
  if i + 3 > #bytes then return nil end
  return ((bytes[i] * 256 + bytes[i + 1]) * 256 + bytes[i + 2]) * 256 + bytes[i + 3]
end

local function ticket_of(cell)
  if cell == nil or cell == 0 then return 0 end
  local text = type(cell) == "table" and cell.text or cell
  if type(text) ~= "string" or text == "" then return 0 end
  local raw = VRFW.shop.base64_bytes(text)
  local b = 6                        -- the body starts after 00 | u32 length
  if #raw ~= 29 or raw[1] ~= 0 or read_be32(raw, 2) ~= 24 then return -1 end
  if raw[b] ~= 5 or raw[b + 1] ~= CALL or read_be32(raw, b + 2) ~= ITEM_FLAG or raw[b + 13] ~= HASH then return -1 end
  if raw[b + 18] ~= 0x32 or read_be32(raw, b + 19) ~= 1 or raw[b + 23] ~= 0x78 then return -1 end
  return read_be32(raw, b + 14)
end

-- the stadium list's read, a job of the frames after the first slot load (the table read waits on a worker thread there)
local LIST_JOB = "home_stadium.list"

-- reads the stadium list once; it is kept only when complete (a job's table read may yield in between)
local function read_list()
  if stadiums ~= nil then return end
  local ok, rows = pcall(VRFW.table.rows, TABLE)
  if not ok or type(rows) ~= "table" then
    warn("no stadium list (" .. TABLE .. "): " .. tostring(rows))
    stadiums = {}
    return
  end
  local list, by_map, other = {}, {}, 0
  for index, r in ipairs(rows) do
    local map = tonumber(r.stadium or r[1])
    if map ~= nil and map ~= 0 then
      map = bit32.band(map, 0xFFFFFFFF)
      local entry = { map = map, item = ticket_of(r.condition or r[3]), order = tonumber(r.sort_order or r[2]) or 0, index = index }
      if entry.item < 0 then other = other + 1 end
      if by_map[map] ~= nil then
        list[by_map[map]] = entry
      else
        list[#list + 1] = entry
        by_map[map] = #list
      end
    end
  end
  table.sort(list, function(x, y)
    if x.order ~= y.order then return x.order < y.order end
    return x.index < y.index
  end)
  for _, st in ipairs(list) do listed[st.map] = true end
  stadiums = list
  info(string.format("%d stadium(s) in the list, %d with a condition other than a ticket (not offered)", #stadiums,
    other))
end

-- the stadium list; a read the slot load's job has not ended yet runs its rest first
local function load_list()
  if stadiums == nil and VRFW.job.running(LIST_JOB) then VRFW.job.finish(LIST_JOB) end
  read_list()
  return stadiums
end

local function set_key(set)
  local n = math.floor(tonumber(set) or -1)
  if n < 0 then return nil end
  return "dock." .. n
end

function VictoryRoadDeluxe.HomeStadium.List()
  local out = {}
  for _, st in ipairs(load_list()) do
    out[#out + 1] = { map = st.map, item = st.item }
  end
  return out
end

function VictoryRoadDeluxe.HomeStadium.Get(set)
  local key = set_key(set)
  if key == nil then return 0 end
  local ok, map = pcall(VRFW.save.get, key, 0)
  if not ok then
    warn(string.format("team %s: home stadium not read: %s", tostring(set), tostring(map)))
    return 0
  end
  map = tonumber(map) or 0
  if map == 0 then return 0 end
  load_list()
  if not listed[map] then
    info(string.format("team %s: home stadium 0x%08X is no longer in the stadium list: none", tostring(set), map))
    return 0
  end
  return map
end

function VictoryRoadDeluxe.HomeStadium.Set(set, map)
  local key = set_key(set)
  if key == nil then return false end
  map = bit32.band(math.floor(tonumber(map) or 0), 0xFFFFFFFF)
  load_list()
  if map ~= 0 and not listed[map] then
    warn(string.format("team %s: 0x%08X is not a stadium of the list: not saved", tostring(set), map))
    return false
  end
  local shown = map ~= 0 and string.format("0x%08X", map) or "none"
  local ok, stored = pcall(VRFW.save.set, key, map ~= 0 and map or nil)
  if not ok or stored ~= true then
    warn(string.format("team %s: home stadium %s not stored: %s", tostring(set), shown, tostring(stored)))
    return false
  end
  local okc, committed = pcall(VRFW.save.commit, key)
  if not okc or committed ~= true then
    warn(string.format("team %s: home stadium %s not written to disk: %s", tostring(set), shown, tostring(committed)))
    return false
  end
  info(string.format("team %s: home stadium %s", tostring(set), shown))
  return true
end

VRFW.on("save:slot_load", function()
  if stadiums == nil then
    VRFW.job.start(LIST_JOB, function()
      local ok, err = pcall(read_list)
      if not ok then warn("stadium list not read: " .. tostring(err)) end
    end)
  end
  return nil
end)
