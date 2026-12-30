-- vrfw: order = 11
-- Daily boards: the declared VRFW.DailyBoard missions and shop of each day, kept per save slot (docs/framework/daily-board.md).

--- Internal: The daily boards of the script VM and their saved days, answered by CMND_VRFW_DAILY_BOARD_*.
VRFW.daily_boards = VRFW.daily_boards or {}

local M = VRFW.daily_boards
local D = VRFW.declarations
local EventFilter = require "lib/match/event_filter"
local EventPlayer = require "lib/match/event_player"
local ItemText = require "lib/item_text"

local info, warn = VRFW.logger("daily_board")

local TYPE = "VRFW.DailyBoard"
-- The save document of the days (one per save slot) and its format version.
local DOCUMENT, DOCUMENT_VERSION = "daily_board.json", 1
-- The days a board remembers: a day the PC's clock goes back to keeps what was done in it.
local KEPT_DAYS = 62

local BOARDS = {}      -- key -> { key, title, goal, prize, tiers, currency, offers, rule, missions = { id -> mission }, pools = { tier -> { mission } }, slots }
local BY_TRIGGER = {}  -- trigger -> { mission, … }

local store = VRFW.save.doc.new(DOCUMENT, {
  version = DOCUMENT_VERSION,
  stage = true,
  log = "daily_board",
  default = function() return { version = DOCUMENT_VERSION, boards = {} } end,
})

-- ---- the declarations ----

-- The board `name` of a record of mod `mod` names: its own board's id, or a whole key; nil and a warning for none.
local function board_of(d)
  local board = BOARDS[d.v.board] or BOARDS[tostring(d.mod) .. "." .. tostring(d.v.board)]
  if board == nil then warn(string.format("%s: board %s is not declared: left out", d.key, tostring(d.v.board))) end
  return board
end

-- The item id of `name`; nil and a warning when it is no item of the game or of an active mod.
local function item_of(key, name)
  local item = VRFW.ids.item(name)
  if item == nil then warn(string.format("%s: item %s is not an item of the game or of an active mod: not used", key, tostring(name))) end
  return item
end

local function read_board(d)
  local v = d.v
  local prize, currency = item_of(d.key, v.prize), item_of(d.key, v.currency)
  if prize == nil or currency == nil then return end
  BOARDS[d.key] = {
    key = d.key, title = v.title, goal = v.goal, prize = { item = prize, name = v.prize, count = v.prize_count }, tiers = v.tiers,
    currency = currency, offers = v.offers, discount = v.discount, salt = v.salt, version = v.draw_version,
    owned_players = v.owned_players, missions = {}, pools = {}, slots = {},
  }
end

local function read_mission(d)
  local board = board_of(d)
  if board == nil then return end
  local mission, why = EventFilter.parse(d.key, d.v)
  if mission == nil then
    warn(string.format("%s: %s: left out", d.key, why))
    return
  end
  local players, wrong = EventPlayer.parse(d.v)
  if wrong ~= nil then
    warn(string.format("%s: %s: left out", d.key, wrong))
    return
  end
  mission.players = players
  mission.board, mission.group, mission.points, mission.text = board, d.v.group or d.key, d.v.points, d.v.text
  board.missions[d.key] = mission
  board.pools[d.v.tier] = board.pools[d.v.tier] or {}
  table.insert(board.pools[d.v.tier], mission)
  BY_TRIGGER[mission.on] = BY_TRIGGER[mission.on] or {}
  table.insert(BY_TRIGGER[mission.on], mission)
end

local function read_slot(d)
  local board = board_of(d)
  if board == nil then return end
  local slot = { key = d.key, order = d.v.order, name = d.v.name, text = d.v.text, stock = {} }
  for _, line in ipairs(d.v.stock) do
    for _, name in ipairs(line.items) do
      slot.stock[#slot.stock + 1] = { name = name, price = line.price }
    end
  end
  table.insert(board.slots, slot)
end

-- Same draws on every PC: the pools in the order of their ids, whatever order the files were read in.
local function sort_board(board)
  for _, tier in ipairs(board.tiers) do
    local pool = board.pools[tier.tier] or {}
    board.pools[tier.tier] = pool
    if #pool < tier.count then
      warn(string.format("%s: tier %s has %d missions, a day needs %d", board.key, tier.tier, #pool, tier.count))
    end
    table.sort(pool, function(a, b) return a.key < b.key end)
  end
  table.sort(board.slots, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.key < b.key
  end)
end

-- ---- the days ----

-- A copy of `pool` in the order `part` of `board` draws it for day `day`.
local function drawn(board, part, day, pool)
  local out = {}
  for i, entry in ipairs(pool) do out[i] = entry end
  VRFW.random(VRFW.daily.seed({ salt = board.salt .. "." .. part, version = board.version }, day)):shuffle(out)
  return out
end

-- The keys of the missions of day `day`: the first ones drawn of each tier, never two of one group.
local function draw_missions(board, day)
  local keys, groups = {}, {}
  for _, tier in ipairs(board.tiers) do
    local left = tier.count
    for _, mission in ipairs(drawn(board, tier.tier, day, board.pools[tier.tier])) do
      if left > 0 and not groups[mission.group] then
        groups[mission.group], left = true, left - 1
        keys[#keys + 1] = mission.key
      end
    end
  end
  return keys
end

-- The cards of the club's players, as a list; nil while the save cannot be read.
local function club_cards()
  local known, ready = pcall(VRFW.character.card_ids_ready)
  if not known or not ready then return nil end
  local ok, columns = pcall(VRFW.character.saved_columns, { "param" }, { listed = 1 })
  return ok and type(columns) == "table" and columns.param or nil
end

-- True when at least `wanted` different cards of the club's `club` are in the set `cards`.
local function has_players(club, cards, wanted)
  local count, counted = 0, {}
  for _, card in ipairs(club) do
    card = VRFW.ids.unsigned(card)
    if cards[card] and not counted[card] then
      count, counted[card] = count + 1, true
      if count >= wanted then return true end
    end
  end
  return false
end

-- The players mission `mission` asks for on day `day`, as written in its `among`: the first drawn the club has enough
-- players of; the first drawn when there is none, or while the club cannot be read.
local function draw_players(board, mission, day)
  local choices, club = drawn(board, mission.key, day, mission.players.choices), club_cards()
  for _, choice in ipairs(club and choices or {}) do
    if has_players(club, EventPlayer.cards(mission.players, choice), board.owned_players) then return choice.word end
  end
  return choices[1].word
end

-- The saved document and the part of it of `board`: { days = { [day] = record }, owed = { { item = <name>, count } } }.
local function saved_board(board)
  local doc = store:get()
  doc.boards = type(doc.boards) == "table" and doc.boards or {}
  local saved = doc.boards[board.key]
  if type(saved) ~= "table" then
    saved = { days = {}, owed = {} }
    doc.boards[board.key] = saved
  end
  return doc, saved
end

local function put(doc, what)
  local ok, why = store:put(doc)
  if not ok then warn(string.format("%s not saved: %s", what, tostring(why))) end
end

-- Forgets the oldest days past KEPT_DAYS.
local function drop_old_days(days)
  local ids = {}
  for id in pairs(days) do ids[#ids + 1] = tonumber(id) end
  table.sort(ids)
  for i = 1, #ids - KEPT_DAYS do days[tostring(ids[i])] = nil end
end

local function missions_declared(board, record)
  for _, key in ipairs(record.missions) do
    if board.missions[key] == nil then return false end
  end
  return true
end

-- The record of day `day`: { missions = keys, players = { [key] = who counts, a word of `among` }, progress = { [key] = n },
-- offers = { { slot, item, price } } | nil, bought = { [slot] = true }, earned }. A day is drawn once and kept; one that names a mission no mod declares any
-- more is drawn again.
local function day_record(board, saved, day)
  local record = saved.days[tostring(day)]
  if record == nil then
    record = { progress = {}, bought = {} }
    saved.days[tostring(day)] = record
    drop_old_days(saved.days)
  end
  if record.missions == nil or not missions_declared(board, record) then record.missions = draw_missions(board, day) end
  record.players = record.players or {}
  for _, key in ipairs(record.missions) do
    local mission = board.missions[key]
    if mission.players ~= nil and EventPlayer.choice(mission.players, record.players[key]) == nil then
      record.players[key] = draw_players(board, mission, day)
    end
  end
  return record
end

-- The players that count for `mission` on the day of `record`; nil when everyone does.
local function players_of(record, mission)
  return mission.players and EventPlayer.choice(mission.players, record.players[mission.key])
end

local function progress_of(record, mission)
  return math.min(math.floor(tonumber(record.progress[mission.key]) or 0), mission.count)
end

local function points_of(board, record)
  local points = 0
  for _, key in ipairs(record.missions) do
    local mission = board.missions[key]
    if progress_of(record, mission) >= mission.count then points = points + mission.points end
  end
  return points
end

-- ---- counting ----

-- Adds `amount` to `mission` of today's record; the points that reach the goal owe the prize, once a day.
local function advance(board, saved, record, mission, amount)
  record.progress[mission.key] = progress_of(record, mission) + amount
  if progress_of(record, mission) < mission.count then return end
  local points = points_of(board, record)
  info(string.format("%s: done, %d of %d points", mission.key, points, board.goal))
  if points >= board.goal and not record.earned then
    record.earned = true
    saved.owed[#saved.owed + 1] = { item = board.prize.name, count = board.prize.count }
  end
end

local function count_event(trigger, ev)
  local day = VRFW.time.period("day")
  for _, mission in ipairs(BY_TRIGGER[trigger]) do
    local board = mission.board
    local doc, saved = saved_board(board)
    local record = day_record(board, saved, day)
    if VRFW.lists.index_of(record.missions, mission.key) and progress_of(record, mission) < mission.count then
      local amount, players = EventFilter.amount(mission, ev), players_of(record, mission)
      if amount > 0 and (players == nil or EventPlayer.holds(mission.players, players, ev)) then
        advance(board, saved, record, mission, amount)
        put(doc, "progress")
      end
    end
  end
end

-- ---- the shop ----

-- The item id of stock entry `entry` when the player can buy it now, else nil: not taken out of the game, and with room
-- in the bag.
local function buyable(slot, entry, hidden)
  local item = item_of(slot.key, entry.name)
  if item == nil or hidden[item] or VRFW.shop.room(item) == 0 then return nil end
  return item
end

-- The offers of day `day`: one item of each of the first slots that have one to sell.
local function draw_offers(board, day)
  VRFW.shop.forget_rooms()
  local hidden, offers = VRFW.item.hidden_set(), {}
  for _, slot in ipairs(board.slots) do
    if #offers == board.offers then break end
    for _, entry in ipairs(drawn(board, slot.key, day, slot.stock)) do
      if buyable(slot, entry, hidden) ~= nil then
        offers[#offers + 1] = { slot = slot.key, item = entry.name, price = entry.price }
        break
      end
    end
  end
  if #offers < board.offers then warn(string.format("%s: %d items to sell today, %d wanted", board.key, #offers, board.offers)) end
  return offers
end

local function slot_of(board, key)
  for _, slot in ipairs(board.slots) do
    if slot.key == key then return slot end
  end
  return nil
end

-- True when every offer kept for the day is still of a declared slot and a known item.
local function offers_declared(board, offers)
  for _, offer in ipairs(offers) do
    if slot_of(board, offer.slot) == nil or VRFW.ids.item(offer.item) == nil then return false end
  end
  return true
end

-- The offers of today's record, drawn when the shop is first seen that day (what the bag has room for decides then); none
-- while the inventory cannot be read.
local function offers_of(board, record, day)
  if record.offers ~= nil and offers_declared(board, record.offers) then return record.offers end
  if VRFW.item.held(board.currency) == nil then
    warn(board.key .. ": the bag is not readable: no shop now")
    return {}
  end
  record.offers = draw_offers(board, day)
  return record.offers
end

-- ---- the commands (`board` = a board's key, or the crc32 of it) ----

-- The board `ref` names: its key, or the crc32 of it (what a menu parameter carries).
local function board_named(ref)
  if BOARDS[ref] ~= nil then return BOARDS[ref] end
  for key, board in pairs(BOARDS) do
    if type(ref) == "number" and VRFW.ids.unsigned(VRFW.crc32(key)) == VRFW.ids.unsigned(ref) then return board end
  end
  warn(string.format("board %s is not declared", tostring(ref)))
  return nil
end

local function mission_rows(board, record)
  local rows = {}
  for i, key in ipairs(record.missions) do
    local mission = board.missions[key]
    local players = players_of(record, mission)
    rows[i] = { text = mission.text, players = players and players.name, progress = progress_of(record, mission),
      count = mission.count, points = mission.points }
  end
  return rows
end

-- What shop price `price` costs on `board`: its discount taken off, rounded, never under 1.
local function lowered(board, price)
  return math.max(1, math.floor(price * (100 - board.discount) / 100 + 0.5))
end

local function offer_rows(board, record, day)
  local rows, items = {}, {}
  for i, offer in ipairs(offers_of(board, record, day)) do
    local slot = slot_of(board, offer.slot)
    items[i] = VRFW.ids.item(offer.item)
    rows[i] = { slot = offer.slot, item = items[i], price = lowered(board, offer.price), full = offer.price, name = slot.name, text = slot.text,
      bought = record.bought[offer.slot] == true }
  end
  local language = VRFW.files.game_language()
  local titles, descriptions = ItemText.names(items, language), ItemText.descriptions(items, language)
  for _, row in ipairs(rows) do
    local item = VRFW.ids.unsigned(row.item)
    row.title, row.description = titles[item], descriptions[item]
  end
  return rows
end

--- Internal: CMND_VRFW_DAILY_BOARD_TODAY(board) -> the day as the screen shows it: { title, day, points, goal,
--- prize = { item, name, count }, earned, currency, missions = { { text, players, progress, count, points } },
--- offers = { { slot, item, price, full, name, text, title, description, bought } } } (`price` with the board's discount, `full` without it; `text`,
--- `players` and `name` texts, `title` and `description` the item's own words in the game's language); 0 for no such board.
function M.today(key)
  local board = board_named(key)
  if board == nil then return 0 end
  local day = VRFW.time.period("day")
  local doc, saved = saved_board(board)
  local record = day_record(board, saved, day)
  local offers = offer_rows(board, record, day)
  put(doc, "the day")
  return { title = board.title, day = day, points = points_of(board, record), goal = board.goal, prize = board.prize,
    earned = record.earned == true, currency = board.currency, missions = mission_rows(board, record), offers = offers }
end

--- Internal: CMND_VRFW_DAILY_BOARD_DONE(board) -> how many of the day's missions are done; 0 for no such board. Draws no offers.
function M.done(key)
  local board = board_named(key)
  if board == nil then return 0 end
  local _, saved = saved_board(board)
  local record, done = day_record(board, saved, VRFW.time.period("day")), 0
  for _, name in ipairs(record.missions) do
    local mission = board.missions[name]
    if progress_of(record, mission) >= mission.count then done = done + 1 end
  end
  return done
end

--- Internal: CMND_VRFW_DAILY_BOARD_BOUGHT(board, day, slot) -> true: the offer of `slot` was paid and given on day `day`.
function M.bought(key, day, slot)
  local board = board_named(key)
  if board == nil then return false end
  local doc, saved = saved_board(board)
  day_record(board, saved, math.floor(day)).bought[slot] = true
  put(doc, "a purchase")
  return true
end

--- Internal: CMND_VRFW_DAILY_BOARD_OWED() -> the prizes earned and not given yet: { { board, name, item, count } }.
function M.owed()
  local out = {}
  for key, board in pairs(BOARDS) do
    local _, saved = saved_board(board)
    for _, prize in ipairs(saved.owed) do
      local item = item_of(key, prize.item)
      if item ~= nil then out[#out + 1] = { board = key, name = prize.item, item = item, count = prize.count } end
    end
  end
  return out
end

--- Internal: CMND_VRFW_DAILY_BOARD_PAID(board, name) -> true: one owed prize of the item `name` was given.
function M.paid(key, name)
  local board = board_named(key)
  if board == nil then return false end
  local doc, saved = saved_board(board)
  for i, prize in ipairs(saved.owed) do
    if prize.item == name then
      table.remove(saved.owed, i)
      put(doc, "a prize")
      return true
    end
  end
  return false
end

-- ---- start ----

local function start()
  local schema, why = D.schema(TYPE)
  if not schema then
    warn(why .. ": no daily board")
    return
  end
  local decls = D.load(schema, warn)
  local read = { DailyBoard = read_board, DailyMission = read_mission, DailySlot = read_slot }
  for _, entry in ipairs({ "DailyBoard", "DailyMission", "DailySlot" }) do
    for _, d in ipairs(decls) do
      if d.entry == entry then read[entry](d) end
    end
  end
  for _, board in pairs(BOARDS) do sort_board(board) end
  for trigger in pairs(BY_TRIGGER) do
    local ok, err = pcall(VRFW.on, trigger, function(ev) count_event(trigger, ev) end)
    if not ok then warn(string.format("%s: %s: its missions do not count", trigger, tostring(err))) end
  end
end

start()
