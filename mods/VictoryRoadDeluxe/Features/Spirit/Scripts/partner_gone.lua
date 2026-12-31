-- vrfw: library = true
-- A Mix pair (miximax or change mode) whose partner card left the club by another path (transfer, story, release):
-- the pair is forgotten, the base's Mix slot is emptied and a notice waits for the menus
-- (CMND_VICTORYROADDELUXE_MIX_NOTICE, shown by the skill board and the team dock through VRFW.pending_notice). Checked
-- each time the game copies the live club into the save data.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
local Gone = {}
VictoryRoadDeluxe.PartnerGone = Gone

local Id = VRFW.ids
local u32, hex = Id.unsigned, Id.hex_text
local info, warn = VRFW.logger("mix partner gone")

-- the per-slot file of the notices no menu has shown yet; version 2 names the base card by card id
local STORE_FILE = "mix_notices.json"
local STORE_VERSION = 2
local Keys = VRFW.save.card_keys
-- A miximax of base card `base`'s set `set` undone (owner 2026-12-21, rule 5 of docs/plans/bank-sets.md §5b): the set
-- without the pair; his miximax build stays as a normal set (owner 2026-12-30).
local function miximax_clear(base, set)
  local ok, own_build = VictoryRoadDeluxe.Miximax.Clear(base, set)
  if ok and (tonumber(own_build) or -1) >= 0 then
    local okk, kept = pcall(VRFW.call_export, "VRFW", "TeamLoadout.ExtraKeep", base, own_build)
    if not okk or (tonumber(kept) or -1) < 0 then
      warn(string.format("miximax build %d of %s not kept as a set (%s)", own_build, hex(base), tostring(kept)))
    end
  end
  return ok
end

-- The pair systems: the command answer of each, how to list its pairs ({ base, base_set, partner, partner_chara }) and
-- how to forget one (each set of the base: a miximax belongs to a set).
local SYSTEMS = {
  { name = "miximax", code = 1,
    pairs = function() return VictoryRoadDeluxe.Miximax.Pairs() end,
    clear = miximax_clear },
  { name = "change", code = 2,
    pairs = function() return VictoryRoadDeluxe.ChangeMode.Pairs() end,
    clear = function(base) return VictoryRoadDeluxe.ChangeMode.Clear(base) end },
}

-- the text every notice shows
local NOTICE_TEXT = "VictoryRoadDeluxe.mix_partner_left"
-- the text of the notice of moves taken off because their mod is gone (the skill board's text)
local MOVES_REMOVED_TEXT = "VictoryRoadDeluxe.SkillBoardMovesRemoved"

-- a notice: a forgotten Mix pair (base card id, partner character, system), or a board notice queued with its own text key
local function decode_notice(n)
  if type(n) ~= "table" then return nil end
  local text = type(n.text) == "string" and n.text ~= "" and n.text or nil
  local base = type(n.base_card) == "string" and n.base_card or nil
  if not base and not text then return nil end
  return { number = tonumber(n.number) or 0, base_card = base, partner_chara = u32(n.partner_chara),
    system = tonumber(n.system) or 0, text = text }
end

-- Version 1 named the base card by handle: it becomes the card id; a notice whose base the slot no longer knows is kept
-- in `orphans`, never dropped.
local function migrate(v, slot)
  if tonumber(v.version) ~= 1 then return nil, "version " .. tostring(v.version) .. " is unknown" end
  local club, why = Keys.club()
  if not club then
    info(string.format("slot %s: %s version 1 waits for the slot's cards (%s)", tostring(slot), STORE_FILE, tostring(why)))
    return nil, "waiting"
  end
  local notices, orphans = {}, {}
  for _, n in ipairs(type(v.notices) == "table" and v.notices or {}) do
    local base = type(n) == "table" and u32(n.base or 0) or 0
    if type(n) ~= "table" or base == 0 then
      notices[#notices + 1] = n
    elseif club[base] then
      n.base_card, n.base = club[base], nil
      notices[#notices + 1] = n
    else
      orphans[#orphans + 1] = n
    end
  end
  info(string.format("slot %s: %s version 1 -> 2: %d notice(s) kept, %d kept as orphans", tostring(slot), STORE_FILE,
    #notices, #orphans))
  return { version = STORE_VERSION, next_number = v.next_number, notices = notices, orphans = orphans }
end

-- The moves of `list` (ids) the skill table lacks: the ones the user stays told of.
local function still_gone(list)
  local out = {}
  for _, m in ipairs(type(list) == "table" and list or {}) do
    m = u32(m)
    if m ~= 0 and not VRFW.move_kinds.exists(m) then out[#out + 1] = m end
  end
  return out
end

-- Every notice gets a number above all the others (a notice stored before numbers existed gets one here).
local function number_notices(st)
  for _, n in ipairs(st.notices) do
    if n.number <= 0 then
      st.next_number = st.next_number + 1
      n.number = st.next_number
    end
    st.next_number = math.max(st.next_number, n.number)
  end
  return st
end

local STORE = VRFW.save.doc.new(STORE_FILE, {
  log = "mix partner gone",
  version = STORE_VERSION,
  card_keys = true,
  migrate = migrate,
  default = function() return { version = STORE_VERSION, next_number = 0, notices = {}, orphans = {}, told = {} } end,
  decode = function(v)
    local notices = {}
    for _, n in ipairs(type(v.notices) == "table" and v.notices or {}) do
      notices[#notices + 1] = decode_notice(n)
    end
    return number_notices({ version = STORE_VERSION, next_number = tonumber(v.next_number) or 0, notices = notices,
      orphans = type(v.orphans) == "table" and v.orphans or {},
      -- the moves of a mod that is gone whose notice was queued: said once, until the move is back (still_gone)
      told = still_gone(v.told) })
  end,
})

-- True when the partner of a pair is no longer the card the pair was made with: the card is gone, or its handle now
-- names another character.
local function partner_left(pair)
  local card = VictoryRoadDeluxe.Pairing.Card(pair.partner)
  return card == nil or (pair.partner_chara ~= 0 and card.chara ~= pair.partner_chara)
end

-- The pairs of `system` to forget. A pair whose base card cannot be read either is left alone: the club is not
-- readable (or the base left too), and nothing is unequipped on a doubt.
local function orphans_of(system)
  local out = {}
  for _, pair in ipairs(system.pairs()) do
    if pair.partner ~= 0 and VictoryRoadDeluxe.Pairing.Card(pair.base) and partner_left(pair) then
      out[#out + 1] = pair
    end
  end
  return out
end

--- Forgets every pair whose partner left the club and queues its notice: the number of pairs forgotten.
function Gone.Sweep()
  local forgotten, st = 0, nil
  for _, system in ipairs(SYSTEMS) do
    for _, pair in ipairs(orphans_of(system)) do
      if system.clear(pair.base, pair.base_set) then
        st = st or STORE:get()
        st.next_number = st.next_number + 1
        st.notices[#st.notices + 1] = { number = st.next_number, base_card = Keys.of(pair.base), partner_chara = pair.partner_chara,
          system = system.code }
        forgotten = forgotten + 1
        info(string.format("%s of %s forgotten: partner %s left the club", system.name, hex(pair.base), hex(pair.partner)))
      else
        warn(string.format("%s of %s not forgotten (partner %s left the club): the store refused", system.name, hex(pair.base), hex(pair.partner)))
      end
    end
  end
  if st then
    local ok, why = STORE:put(st, nil, true)
    if not ok then warn("notices not saved (" .. tostring(why) .. ")") end
  end
  return forgotten
end

--- Queues one notice with text `key` (a text id of the mod), unless one with that text waits already: true when it
--- waits now. The skill board queues its notices here, so the menus show them through the same source. `write`: the store
--- changed besides, so it is written though the notice waits already.
function Gone.Queue(key, write)
  if type(key) ~= "string" or key == "" then return false end
  local st = STORE:get()
  for _, n in ipairs(st.notices) do
    if n.text == key then return not write or STORE:put(st, nil, true) == true end
  end
  st.next_number = st.next_number + 1
  st.notices[#st.notices + 1] = { number = st.next_number, partner_chara = 0, system = 0, text = key }
  local ok, why = STORE:put(st, nil, true)
  if not ok then warn(string.format("notice %s not saved (%s)", key, tostring(why))) end
  return ok == true
end

--- Queues the one notice of moves taken off because their mod is gone (Gone.Queue of the skill board's text) when `moves`
--- ("HEX;HEX") has one the user was not told of: the skill board and the player builds queue it here. The told moves are
--- written with the notice at once: what took them off may be dropped with an unsaved game and done again (owner 2026-12-28:
--- the notice came back at every start).
function Gone.QueueMovesRemoved(moves)
  local st = STORE:get()
  local known, new = {}, false
  for _, m in ipairs(st.told) do known[m] = true end
  for word in tostring(moves or ""):gmatch("%x+") do
    local m = u32(tonumber(word, 16) or 0)
    if m ~= 0 and not known[m] then
      st.told[#st.told + 1], known[m], new = m, true, true
    end
  end
  return new and Gone.Queue(MOVES_REMOVED_TEXT, true)
end

--- () -> number of the oldest notice not shown yet (0 = none), its text, base card (the handle it holds now, 0 when it
--- is not in the bank), partner character, system (1 miximax, 2 change mode): the pending side of VRFW.pending_notice.
function Gone.Pending()
  local first = STORE:get().notices[1]
  if not first then return 0 end
  local ok, text = pcall(VRFW.text, first.text or NOTICE_TEXT)
  local base = first.base_card and Keys.handle(first.base_card) or 0
  return first.number, ok and type(text) == "string" and text or "", base, first.partner_chara, first.system
end

--- (number) -> true once: notice `number` is handed to the menu that shows it and leaves the store.
function Gone.Take(number)
  number = tonumber(number) or 0
  local st = STORE:get()
  for i, n in ipairs(st.notices) do
    if n.number == number then
      table.remove(st.notices, i)
      local ok, why = STORE:put(st, nil, true)
      if not ok then warn(string.format("notice %d not cleared (%s)", number, tostring(why))) end
      return true
    end
  end
  return false
end

VRFW.on("save:before", function()
  local ok, why = pcall(Gone.Sweep)
  if not ok then warn("sweep failed: " .. tostring(why)) end
end)
