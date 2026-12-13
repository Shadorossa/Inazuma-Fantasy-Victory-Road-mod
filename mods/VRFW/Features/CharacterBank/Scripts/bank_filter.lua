-- vrfw: order = 35
-- VRFW's scripts of Characters Bank: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
-- Bank player filter (docs/framework/bank-set-grid.md §2): while a bank grid is filtered on one player, the bank list
-- the game has just built and sorted holds only that player's row, repeated once per card the grid draws (his set
-- cards and the «+» card). The rows are written after the list's sort (Card.BankListSort post), where the game's list
-- view reads its rows and count; a list that no longer holds him (he left the bank) ends the filter.

BankFilter = BankFilter or {}

local Memory = VRFW.memory
local u32 = VRFW.ids.unsigned
local info, warn = VRFW.logger("bank_filter")

-- The character bank's list (Profiles structs.toml [struct.CardBankList]) and its capacity; nil when the profile lacks
-- one.
local LIST, LIST_MISSING = VRFW.game.fields({ count = "CardBankList.Count", rows = "CardBankList.Rows",
  store = "CardBankList.Store", capacity = "Card.BankListCapacity" })
-- One row of the list's store: { u32 card handle, u32 chara param id }.
local ROW_SIZE = 8
local ROW_WORDS = 2
local STATE = "VRFW.bank_filter"
local HOOK = "VRFW.BankFilterSort"

-- handle: the filtered card; rows: how many rows he stands in; list: the list he was found in (the bank's), nil until
-- its first sort.
local filter = nil

local function stop(why)
  if filter ~= nil then
    info(string.format("off (%s): the game's list", why))
  end
  filter = nil
  pcall(VRFW.state.set, STATE, 0)
end

-- The store words of card `handle`'s row in `list` ({ handle, param }); nil when the list does not hold him.
local function row_of(list, count, handle)
  local pointers = Memory.read_array("ptr", list + LIST.rows, count)
  if pointers == nil then
    return nil
  end
  for _, at in ipairs(pointers) do
    local words = Memory.read_array("u32", at, ROW_WORDS)
    if words ~= nil and u32(words[1]) == handle then
      return words
    end
  end
  return nil
end

-- After a bank list's sort: the filtered card's row, `filter.rows` times, as the whole list.
VRFW.on("hook:" .. HOOK .. ":post", function(ev)
  local list = ev.args[1]
  if filter == nil or (filter.list ~= nil and filter.list ~= list) then
    return nil
  end
  local count = Memory.read("u32", list + LIST.count)
  if count == nil or count > LIST.capacity then
    return nil
  end
  local words = count > 0 and row_of(list, count, filter.handle) or nil
  if words == nil then
    if filter.list ~= nil then
      stop(string.format("card 0x%08X is not in the bank list any more", filter.handle))
    end
    return nil
  end
  filter.list = list
  local rows, pointers = {}, {}
  local n = math.min(filter.rows, LIST.capacity)
  for i = 0, n - 1 do
    rows[#rows + 1], rows[#rows + 2] = words[1], words[2]
    pointers[i + 1] = list + LIST.store + i * ROW_SIZE
  end
  if not (Memory.write_array("u32", list + LIST.store, rows) and Memory.write_array("ptr", list + LIST.rows, pointers)
      and Memory.write("u32", list + LIST.count, n)) then
    warn(string.format("list 0x%X not writable: the filter ends", list))
    stop("the list was not written")
  end
  return nil
end)

--- CMND_VRFW_BANK_FILTER_ON (charaStHdl, rows) -> true, or false and why: from the bank list's next build on, the list
--- holds only that card, in `rows` rows.
function BankFilter.On(handle, rows)
  handle, rows = u32(tonumber(handle) or 0), math.floor(tonumber(rows) or 0)
  if LIST == nil then
    return false, "the game profile has no " .. tostring(LIST_MISSING)
  end
  if handle == 0 or rows < 1 then
    return false, "no card or no row"
  end
  if not VRFW.is_on(HOOK) then
    return false, "hook " .. HOOK .. " is off"
  end
  local same = filter ~= nil and filter.handle == handle
  filter = { handle = handle, rows = rows, list = same and filter.list or nil }
  pcall(VRFW.state.set, STATE, 1)
  info(string.format("card 0x%08X in %d row(s)", handle, rows))
  return true
end

--- CMND_VRFW_BANK_FILTER_OFF () -> the bank list is the game's again from its next build on.
function BankFilter.Off()
  stop("asked")
end

--- CMND_VRFW_BANK_FILTER_HANDLE () -> the card the bank list is filtered on; nil while none.
function BankFilter.Handle()
  return filter ~= nil and filter.handle or nil
end
