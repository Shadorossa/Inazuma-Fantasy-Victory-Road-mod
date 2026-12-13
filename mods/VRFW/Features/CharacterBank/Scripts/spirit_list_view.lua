-- vrfw: order = 36
-- Spirit list view (docs/framework/spirit-list-view.md): while a mod's view is open, the spirit list the game has just
-- built and sorted (Card.SpiritListSort post) holds the view's cards instead of the player's spirit stock, one row each
-- at rarity 0 and stock 1. The game's rebuild then counts the rows, sends UpdateItemNum and draws the cells from them,
-- so the cells, the scrolling and the counters are the game's. Row i gets handle HANDLE_BASE + i, of container kind 0
-- and held by no spirit record: the game decodes such a row from its card and rarity alone, and the view's menu
-- answers the handle's card itself (CMND_VRFW_SPIRIT_LIST_VIEW_ON answers HANDLE_BASE).

SpiritListView = SpiritListView or {}

local Memory = VRFW.memory
local u32 = VRFW.ids.unsigned
local info, warn = VRFW.logger("spirit_list_view")

local LIST, LIST_MISSING = VRFW.game.fields({ count = "SpiritList.Count", rows = "SpiritList.Rows",
  store = "SpiritList.Store", capacity = "Card.SpiritListCapacity" })
local ROW_SIZE = 0x24
-- +0x18 element 4, +0x19 2, +0x1A 2 (the builder's defaults), +0x1B 0
local ROW_DEFAULTS = 0x00020204
local HANDLE_BASE = 0x40000000
local STATE = "VRFW.spirit_list_view"
local HOOK = "VRFW.SpiritListViewSort"

local cards = nil   -- the view's cards while it is on

local function stop(why)
  if cards ~= nil then
    info(string.format("off (%s): the game's list", why))
  end
  cards = nil
  pcall(VRFW.state.set, STATE, 0)
end

-- After a spirit list's sort: the view's rows as the whole list.
VRFW.on("hook:" .. HOOK .. ":post", function(ev)
  local store = ev.args[1]
  if cards == nil or type(store) ~= "number" or store == 0 then
    return nil
  end
  local n = math.min(#cards, LIST.capacity)
  local words, pointers = {}, {}
  for i = 0, n - 1 do
    local w = #words
    words[w + 1] = HANDLE_BASE + i                -- +0x00 handle
    words[w + 2] = cards[i + 1]                   -- +0x04 card
    words[w + 3] = 0                              -- +0x08 sort key
    words[w + 4] = 1                              -- +0x0C stock 1
    words[w + 5] = 0                              -- +0x10
    words[w + 6] = 0                              -- +0x14 rarity 0
    words[w + 7] = ROW_DEFAULTS                   -- +0x18
    words[w + 8] = 0                              -- +0x1C flags, mark, variant, egg
    words[w + 9] = 0                              -- +0x20 gray, used, record
    pointers[i + 1] = store + LIST.store + i * ROW_SIZE
  end
  local ok = Memory.write("u32", store + LIST.count, 0)
  if ok and n > 0 then
    ok = Memory.write_array("u32", store + LIST.store, words) and Memory.write_array("ptr", store + LIST.rows, pointers)
  end
  ok = ok and Memory.write("u32", store + LIST.count, n)
  if not ok then
    warn(string.format("list 0x%X not writable: the view ends", store))
    stop("the list was not written")
  end
  return nil
end)

--- CMND_VRFW_SPIRIT_LIST_VIEW_ON (card, card, ...) -> true and the handle of row 0 (row i = it + i), or false and why:
--- from the spirit list's next build on, the list holds those cards (chara_param ids), one row each at rarity 0, stock 1.
function SpiritListView.On(...)
  if LIST == nil then
    return false, "the game profile has no " .. tostring(LIST_MISSING)
  end
  if not VRFW.is_on(HOOK) then
    return false, "hook " .. HOOK .. " is off"
  end
  local out = {}
  for _, c in ipairs({ ... }) do
    local card = u32(tonumber(c) or 0)
    if card ~= 0 then out[#out + 1] = card end
  end
  cards = out
  pcall(VRFW.state.set, STATE, 1)
  info(string.format("on: %d card(s)", #out))
  return true, HANDLE_BASE
end

--- CMND_VRFW_SPIRIT_LIST_VIEW_OFF () -> the spirit list is the game's again from its next build on.
function SpiritListView.Off()
  stop("asked")
end
