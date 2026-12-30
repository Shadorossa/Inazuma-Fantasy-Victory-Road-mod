-- vrfw: budget = 5000000, memory_kb = 65536
-- The player bank's list with the players the save does not have after the owned ones (docs/mods/basicqol.md, B5b): the
-- list side of Patches/chara_bank_menu/470_missing_players.lua, which says when it holds (missing_players.toml).
local Cards = require "lib/missing_cards"

BasicQOL = BasicQOL or {}
BasicQOL.MissingPlayers = BasicQOL.MissingPlayers or {}
local MP = BasicQOL.MissingPlayers

local info, warn = VRFW.logger("missing_players")
local Memory = VRFW.memory
local read = Memory.read

-- How many rows are written at once (options.toml [config.team_planner]).
local CHUNK = math.floor(VRFW.settings.get("team_planner.bank_chunk", 1, math.huge))
-- The character bank's list (Profiles structs.toml [struct.CardBankList]) and its capacity; nil when the profile lacks one.
local LIST, LIST_LACKS = VRFW.game.fields({ count = "CardBankList.Count", rows = "CardBankList.Rows", store = "CardBankList.Store",
  filter = "CardBankList.FilterState", capacity = "Card.BankListCapacity" })
-- A list row's size (its pointer, and its store entry: the handle, then the card param when the handle is 0).
local ROW_SIZE = 8
local PARAM_IN_ROW = 4
-- The wide space of Japanese (U+3000).
local WIDE_SPACE = "\227\128\128"
local STATE = "BasicQOL.bank_missing"
local SORT_HOOK, FILTER_FUNCTION = "BasicQOL.BankMissingSort", "BasicQOL.BankMissingFilter"
-- Card.BankListSort's sort type «name»; the other orders the bank offers (newest, rarity, level) say nothing about a
-- player the save does not have, so he keeps the catalogue's order there.
local SORT_NAME = 3

-- on; list: the open bank's list; owned, total: its rows; missing: M.missing(); search: the name searched ("" = none)
local bank = { on = false, list = nil, owned = 0, total = 0, missing = nil, search = "", logged = nil }

local function row_ptr(list, i)
  return Memory.read_pointer(list + LIST.rows + i * ROW_SIZE)
end

local function row_handle(list, i)
  local row = row_ptr(list, i)
  return row and read("u32", row) or nil
end

-- Before the bank sorts its list again: the rows of missing players leave it (they are added after the sort).
VRFW.on("hook:" .. SORT_HOOK, function(ev)
  local list = ev.args[1]
  if not bank.on or bank.list ~= list or bank.total <= bank.owned then return nil end
  if read("u32", list + LIST.count) == bank.total and row_handle(list, bank.owned) == 0 then
    Memory.write("u32", list + LIST.count, bank.owned)
  end
  bank.total = 0
  return nil
end)

-- Writes `rows` (store words) and `ptrs` (row pointers) ending at row `n`: true when written.
local function write_rows(list, n, rows, ptrs)
  if #ptrs == 0 then return true end
  local first = n - #ptrs
  local ok = Memory.write_array("u32", list + LIST.store + first * ROW_SIZE, rows)
    and Memory.write_array("u64", list + LIST.rows + first * ROW_SIZE, ptrs)
  if not ok then warn("rows not written: the list keeps its owned cards") end
  return ok
end

-- The missing players a list sorted by `sort` asks the game's filter about, in their order: by name in the name order, and
-- only the ones whose name (or its reading) holds the searched text, as the game's own search matches it.
local function candidates(sort)
  if sort ~= SORT_NAME and bank.search == "" then return bank.missing end
  local names = Cards.names()
  local list = bank.missing
  if sort == SORT_NAME then
    local wanted = {}
    for _, param in ipairs(bank.missing) do wanted[param] = true end
    list = {}
    for _, param in ipairs(names.sorted) do
      if wanted[param] then list[#list + 1] = param end
    end
  end
  if bank.search == "" then return list end
  local found = {}
  for _, param in ipairs(list) do
    local name, reading = names.name[param], names.reading[param]
    if (name and name:find(bank.search, 1, true)) or (reading and reading:find(bank.search, 1, true)) then
      found[#found + 1] = param
    end
  end
  return found
end

-- After the bank sorted its list: every missing player the bank's tab and filter let through is added after the owned cards.
VRFW.on("hook:" .. SORT_HOOK .. ":post", function(ev)
  local list = ev.args[1]
  if not bank.on or not bank.missing then return nil end
  if bank.list == nil then
    bank.list = list   -- the first list the open bank sorts is its list
  elseif bank.list ~= list then
    return nil
  end
  local n = read("u32", list + LIST.count)
  local buf = Memory.buffer("basicqol_bank_missing_param", ROW_SIZE)
  if not n or buf == nil then return nil end
  local began = VRFW.now_ms()
  local owned, filter = n, list + LIST.filter
  bank.owned, bank.total = n, n
  local rows, ptrs = {}, {}
  for _, param in ipairs(candidates(ev.args[2])) do
    if n >= LIST.capacity then break end
    Memory.write("u32", buf, param)
    local ok, pass = pcall(VRFW.call, FILTER_FUNCTION, list, 0, buf, filter)
    if ok and (pass == true or pass == 1) then
      rows[#rows + 1] = 0
      rows[#rows + 1] = param
      ptrs[#ptrs + 1] = list + LIST.store + n * ROW_SIZE
      n = n + 1
      if #ptrs >= CHUNK then
        if not write_rows(list, n, rows, ptrs) then return nil end
        rows, ptrs = {}, {}
      end
    end
  end
  if not write_rows(list, n, rows, ptrs) then return nil end
  Memory.write("u32", list + LIST.count, n)
  bank.total = n
  local counts = owned .. ":" .. (n - owned)
  if bank.logged ~= counts then
    bank.logged = counts
    info(string.format("bank: %d owned card(s) + %d missing player(s) listed (of %d) in %d ms%s", owned, n - owned,
      #bank.missing, VRFW.now_ms() - began, n >= LIST.capacity and ", the list is full" or ""))
  end
  return nil
end)

-- Publishes whether the bank's list is extended (VRFW.state); a refusal is logged with its reason, never swallowed.
local function publish(on)
  local ok, e = pcall(VRFW.state.set, STATE, on)
  if not ok then warn("state " .. STATE .. " = " .. on .. " not published: " .. tostring(e)) end
end

-- `text` as the game's search takes it: without the spaces around it, the wide ones of Japanese too.
local function trimmed(text)
  local before
  repeat
    before = text
    text = text:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^" .. WIDE_SPACE, ""):gsub(WIDE_SPACE .. "$", "")
  until text == before
  return text
end

--- CMND_BASICQOL_BANK_MISSING (on, search, again) -> how many players the save does not have: the bank's next lists hold
--- the ones its tab and filter let through, whose name holds `search` ("" = all). `again` = the owned players changed.
--- Off -> 0, and `again` = the bank closed. false when the list cannot be extended.
function MP.Bank(on, search, again)
  if on ~= true then
    if bank.on then publish(0) end
    bank.on, bank.owned, bank.total = false, 0, 0
    if again == true then bank.list, bank.missing, bank.logged = nil, nil, nil end
    return 0
  end
  if LIST == nil then
    warn("the game profile has no " .. tostring(LIST_LACKS) .. ": the bank lists only owned cards")
    return false
  end
  if again == true or bank.missing == nil then
    local began = VRFW.now_ms()
    Cards.forget()
    bank.missing = Cards.missing()
    info(string.format("bank: %d player(s) the save does not have, found in %d ms", #bank.missing, VRFW.now_ms() - began))
  end
  bank.search = trimmed(type(search) == "string" and search or "")
  if not bank.on then
    bank.on = true
    publish(1)
    if not VRFW.is_on(SORT_HOOK) or not VRFW.is_on(FILTER_FUNCTION) then
      warn("hook " .. SORT_HOOK .. " / function " .. FILTER_FUNCTION .. " off: the bank lists only owned cards")
    end
  end
  return #bank.missing
end

--- CMND_BASICQOL_BANK_MISSING_ROW (row) -> the card param of that row of the bank's list when he is missing, else 0.
function MP.Row(i)
  i = type(i) == "number" and math.floor(i) or -1
  if not bank.on or not bank.list or i < bank.owned or i >= bank.total then return 0 end
  local row = row_ptr(bank.list, i)
  if not row or read("u32", row) ~= 0 then return 0 end
  return read("u32", row + PARAM_IN_ROW) or 0
end

--- CMND_BASICQOL_BANK_MISSING_COUNTS () -> the owned cards and the missing players the bank lists now.
function MP.Counts()
  return bank.owned, bank.total - bank.owned
end
