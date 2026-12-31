-- vrfw: budget = 5000000, memory_kb = 32768
-- The skill board's runtime (Features/SkillBoard/Features_skill_board.toml): each player's six match moves, kept in the slot's
-- skill_board.json through the framework's card moves book, and his Spirit and Mix rows, kept by the Spirit part's slot
-- store (Features/Spirit/Scripts/spirit_slots.lua). The retail board is never written; the moves placed on it are taken
-- once, when a player the book never held is started (a save made without the mod).

local Rules = require "lib/board_rules"
local Uses = require "lib/club_uses"
local Learnable = require "lib/miximax_learnable"
local ChangedMoves = require "lib/changed_set_moves"

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.SkillBoard = VictoryRoadDeluxe.SkillBoard or {}
local Board = VictoryRoadDeluxe.SkillBoard

local info, warn = VRFW.logger("skill board")
local u32, hex = VRFW.ids.unsigned, VRFW.ids.hex_text

--- The save document of the board inside the slot's VictoryRoadDeluxe folder.
local DOCUMENT = "skill_board.json"
--- The version of the board's entry rules: version 2 keeps every set move a player has learned in his entry (his slots and learned moves); version 1 entries had the set moves of open empty slots derived at run time. Version 3 entries hold the moves their card learns in place of the ones that gave way (VictoryRoadDeluxe.ChangedSetMove).
local ENTRY_VERSION = 3
local SET_MOVES_IN_ENTRY = 2

-- The learn list entries a Spirit / Mix row's default comes from (his Hyper entry is usually 9, sometimes 7 or 8).
local ROW_DEFAULT_ENTRIES = 9
local OTHER_ROW = { spirit = "mix", mix = "spirit" }

-- The default move of row `row` ("spirit" or "mix") of player `hdl` (card `card`): the first move of his learn list's
-- entries 1-9 the row accepts for him that his other row does not hold (`other`, as that row stores it; default: what
-- it holds now); 0 when none. The one rule of a recruit's seed (seed_rows), a row's reset (Board.Reset) and the rows a
-- player not in the club shows (Board.RowDefaults), so all give the same move.
local function row_default(row, hdl, card, other)
  local Slots = Rules.slots()
  local list = Rules.learn_list(card, hdl)
  if not Slots or type(list) ~= "table" then return 0 end
  other = u32(other or Slots.Get(OTHER_ROW[row], hdl) or 0)
  for i = 1, math.min(ROW_DEFAULT_ENTRIES, #list) do
    local move = u32(list[i].move or 0)
    local stored = move ~= 0 and Slots.AcceptsFor(row, hdl, move) or nil
    if stored and u32(stored) ~= other then return move end
  end
  return 0
end

-- The Spirit and Mix rows a recruit starts with: each empty row takes its default (row_default), so the board's rows
-- show it from the start; the extra slot rule's learn lock still keeps both rows closed until his level reaches it
-- (owner 2026-12-06). A row he already holds a move on is left alone.
local function seed_rows(hdl, card)
  local Slots = Rules.slots()
  if not Slots then return end
  for _, row in ipairs({ "spirit", "mix" }) do
    if (Slots.Get(row, hdl) or 0) == 0 then
      local move = row_default(row, hdl, card)
      if move ~= 0 and Slots.Put(row, hdl, move) then
        info(string.format("player %s: %s row starts with %s", hex(hdl), row, hex(move)))
      end
    end
  end
end

local BOOK  -- the board's book of moves, opened below

-- The six slots saved player `hdl`, who has no entry, starts with, the moves he has learned by his level and, when the
-- player gave him moves in the game before the book held any of his (a save made without the mod), the auras among them
-- (nil when he was given none): his recruit moves (`recruit`, `learned` when the caller has them), with the chosen moves
-- in place (Rules.chosen_moves). nil while his learn list cannot be read. Nothing is written.
local function start_of(hdl, card, level, recruit, learned)
  if recruit == nil then recruit, learned = Rules.recruit_moves(card, level, hdl) end
  local list = recruit ~= nil and BOOK:game_moves(hdl) or nil
  if list == nil then return recruit, learned end
  local moves, auras = Rules.chosen_moves(card, hdl, recruit, list)
  if moves == nil then return recruit, learned end
  return moves, learned, auras
end

-- The entry row of a player who started with moves the player had given him in the game (start): the first team slot
-- without a set he enters keeps them as his set (Board.TakeChosen).
local CHOSEN_ROW = "chosen_in_game"

-- a player's start state (his recruit): every set move of his learn list's slots 1-6 on its own slot, those his level
-- has reached as learned, the moves he was given in the game (start_of), and his Spirit and Mix rows: the auras he was
-- given there on the row that takes them, then seed_rows; nil while his learn list cannot be read, so a later read
-- starts him
local function start(hdl, card, level)
  local moves, learned, auras = start_of(hdl, card, level)
  if moves == nil then return nil end
  local Slots = Rules.slots()
  for _, move in ipairs(Slots and auras or {}) do
    for _, row in ipairs({ "spirit", "mix" }) do
      if (Slots.Get(row, hdl) or 0) == 0 and Slots.AcceptsFor(row, hdl, move) and Slots.Put(row, hdl, move) then break end
    end
  end
  seed_rows(hdl, card)
  return moves, learned, auras and { [CHOSEN_ROW] = 1 } or nil
end
-- the game's own learn lists serve the walk of a load alone
VRFW.on("menu:open:post", Rules.forget_game_lists)

-- The set moves of entry `e` that gave way to others in the learn list of card `card`: the new ones take their slots and
-- are learned in their place. Answers whether his slots changed. The learn list is read only for an entry that holds one.
local function take_changed_moves(card, e)
  local holds = false
  for _, list in ipairs({ e.moves, e.learned }) do
    for _, move in pairs(list) do holds = holds or ChangedMoves.is_before(move) end
  end
  if not holds then return false end
  local changed = ChangedMoves.of(card)
  if changed == nil then error("the learn list cannot be read") end
  if not changed then return false end
  ChangedMoves.in_list(changed, e.learned)
  return ChangedMoves.in_list(changed, e.moves)
end

-- The one-time upgrade of an older entry. All: the set moves that gave way to others (take_changed_moves). Version 1: each
-- set move his level has reached goes on its slot when empty (the move version 1 played there) and is learned, so his
-- entry holds what he played.
local function upgrade(hdl, card, level, e)
  local took = take_changed_moves(card, e)
  if e.version >= SET_MOVES_IN_ENTRY then return took end
  local moves, learned = Rules.learn_set_moves(card, level, e.moves, e.learned, hdl)
  if not moves then error("the learn list cannot be read") end
  local changed = took
  for slot = 1, Rules.MOVE_SLOTS do
    if moves[slot] ~= u32(e.moves[slot] or 0) then changed = true end
  end
  e.moves = moves
  for _, move in ipairs(learned) do e.learned[#e.learned + 1] = move end
  return changed
end

-- The club's uses of each move by the board entries (lib/club_uses.lua): built from the whole book over the frames
-- after each slot load (a job, BOOK_USES_JOB), or at the first count when that job has not ended yet, then kept in step
-- with every entry the book stores (the book's changed rule); nil until then. Until 2026-11-24 the whole book was walked
-- again at every menu opened and after every placement (49 ms on a 3600-player save at each picker opening); until
-- 2026-12-11 the first picker opening of a session walked it (CanPlace 62 ms, owner log 21:41:57).
local BOOK_USES = nil
-- the uses the job is building now (kept in step with stored entries too), nil when no job builds
local BUILDING_USES = nil
-- the job that builds BOOK_USES after a slot load
local BOOK_USES_JOB = "skill board club uses"

-- the book's changed rule: entry `e` of saved player `hdl` was stored
local function entry_stored(hdl, e)
  for _, t in ipairs({ BOOK_USES or false, BUILDING_USES or false }) do
    if t then Uses.set(t, hdl, e.card, Rules.club_moves(e.moves, e.learned)) end
  end
end

BOOK = VRFW.card_moves.book.open(DOCUMENT, { start = start, upgrade = upgrade, version = ENTRY_VERSION, log = "skill board",
  changed = entry_stored, read = function() BOOK_USES, BUILDING_USES = nil, nil end })

local function handle_arg(v) return u32(VRFW.value.number(v, 0)) end

local function integer_arg(v) return VRFW.value.integer(v, 0) end

-- the player's card and level, or nil when the handle answers no saved record
local function player(hdl)
  local ok, r = pcall(VRFW.character.record, hdl)
  if not ok or type(r) ~= "table" then return nil end
  return u32(r.param), tonumber(r.level) or 0
end

-- the moves the player has learned: his known base moves, the moves the book says he learned, then the moves he has on it
local function known(hdl, card, level)
  local list = {}
  local function add(m)
    if m ~= 0 and not Rules.knows(list, m) then list[#list + 1] = m end
  end
  for _, m in ipairs(Rules.base_moves(card, level, hdl) or {}) do add(m) end
  local e = BOOK:entry(hdl)
  for _, m in ipairs(e and e.learned or {}) do add(m) end
  for _, m in ipairs(e and e.moves or {}) do add(m) end
  return list
end

-- The six moves of player `hdl` (card `card`, level `level`) on his board: a saved player's entry, else the start his
-- entry will get (start_of); any other character the set moves his level has reached (Rules.start_moves).
-- The one source of a player's six moves, read without writing anything.
local function current_moves(hdl, card, level)
  local e = BOOK:entry(hdl)
  if e then return e.moves end
  if BOOK:saved(hdl) then return start_of(hdl, card, level) or {} end
  return Rules.start_moves(card, level, hdl) or {}
end

-- the player's board entry; the first read of a player without one starts him
local function entry(hdl)
  local e, why = BOOK:ensure(hdl)
  if not e then warn(string.format("player %s not started (%s)", hex(hdl), tostring(why))) end
  return e, why
end

-- the move row `row` ("spirit" or "mix") of saved player `hdl` holds (0 = empty)
local function row_move(row, hdl)
  return Rules.slots().Get(row, hdl) or 0
end

-- The eight board slots of saved player `hdl`: his six moves (current_moves), then his Spirit and Mix rows.
local function board_state(hdl, card, level)
  local board = {}
  local moves = current_moves(hdl, card, level)
  for slot = 1, Rules.MOVE_SLOTS do board[slot] = u32(moves[slot] or 0) end
  board[Rules.SPIRIT_SLOT], board[Rules.MIX_SLOT] = row_move("spirit", hdl), row_move("mix", hdl)
  return board
end

--- CMND_VICTORYROADDELUXE_BOARD_READ(handle) -> true, open slots, move 1..MOVE_SLOTS, Spirit, Mix | false, reason
function Board.Read(handle)
  local hdl = handle_arg(handle)
  local card, level = player(hdl)
  if not card then return false, "no_record" end
  if not Rules.rules() then return false, "off" end
  local e, why = entry(hdl)
  if not e then return false, why end
  local n = Rules.MOVE_SLOTS
  local answer = { true, Rules.open_slots(card, level, hdl) }
  for slot = 1, n do answer[2 + slot] = e.moves[slot] end
  answer[n + 3], answer[n + 4] = row_move("spirit", hdl), row_move("mix", hdl)
  return table.unpack(answer, 1, n + 4)
end

--- CMND_VICTORYROADDELUXE_BOARD_SLOT_LEVEL(handle, slot 1..6) -> the player level the slot opens at (0 = no such slot)
function Board.SlotLevel(handle, slot)
  local hdl = handle_arg(handle)
  local card = player(hdl)
  if not card then return 0 end
  return Rules.slot_level(card, integer_arg(slot), hdl) or 0
end

--- CMND_VICTORYROADDELUXE_BOARD_ROWS(handle) -> true, then for each move slot 1..6 its move, its set move and the level it opens at | false, reason. A saved player's moves are his board's; any other character (album, scout, staff, a rival) shows the start moves of his card at his level. Nothing is written.
function Board.Rows(handle)
  local hdl = handle_arg(handle)
  local card, level = player(hdl)
  if not card then return false, "no_record" end
  if not Rules.rules() then return false, "off" end
  local moves = current_moves(hdl, card, level)
  local set = Rules.set_moves(card, hdl) or {}
  local out = { true }
  for slot = 1, Rules.MOVE_SLOTS do
    out[#out + 1] = u32(moves[slot] or 0)
    out[#out + 1] = set[slot] or 0
    out[#out + 1] = Rules.slot_level(card, slot, hdl) or 0
  end
  return table.unpack(out)
end

--- CMND_VICTORYROADDELUXE_BOARD_FULL_SET(card, owner handle | 0) -> true, then for each move slot 1..6 the set move of card `card` (0 = none), the level he learns it at and whether the owner has learned it | false, reason. The owner is the user's saved copy of the card a view screen shows (0 = none: every set move is not learned). Read-only: no player is started and nothing is written.
function Board.FullSet(card, owner)
  card = handle_arg(card)
  if card == 0 then return false, "no_card" end
  if not Rules.rules() then return false, "off" end
  local learned = {}
  local hdl = handle_arg(owner)
  local owner_card, owner_level = nil, 0
  if hdl ~= 0 and BOOK:saved(hdl) then owner_card, owner_level = player(hdl) end
  local set = Rules.full_set(card, owner_card == card and hdl or nil)
  if not set then return false, "no_learn_list" end
  if owner_card then learned = known(hdl, owner_card, owner_level) end
  local out = { true }
  for slot = 1, Rules.MOVE_SLOTS do
    local e = set[slot]
    out[#out + 1] = e and e.move or 0
    out[#out + 1] = e and e.level or 0
    out[#out + 1] = e ~= nil and Rules.knows(learned, e.move)
  end
  return table.unpack(out)
end


-- The moves of the learn list of saved player `hdl` of card `card` (every level, Rules.learn_list): they are learned in every card build.
local function intrinsic(card, hdl)
  local out = {}
  for _, move in ipairs(Rules.list_moves(Rules.learn_list(card, hdl))) do out[move] = true end
  return out
end

-- The learned moves of the player's entry that his card's own list does not give (a move learned by a book).
local function extra_learned(hdl, card)
  local own, out = intrinsic(card, hdl), {}
  local e = BOOK:entry(hdl)
  for _, m in ipairs(e and e.learned or {}) do
    if not own[u32(m)] then out[#out + 1] = u32(m) end
  end
  return out
end

--- CMND_VICTORYROADDELUXE_BOARD_LEARNED(handle) -> true, the learned moves his card's own list does not give "MOVE;MOVE"
--- in hex | false, reason (a card build keeps them: they belong to the build that learned them)
function Board.Learned(handle)
  local hdl = handle_arg(handle)
  local card = player(hdl)
  if not card then return false, "no_record" end
  local out = {}
  for _, m in ipairs(extra_learned(hdl, card)) do out[#out + 1] = string.format("%08X", m) end
  return true, table.concat(out, ";")
end

--- CMND_VICTORYROADDELUXE_BOARD_LEARNED_SET(handle, moves "MOVE;MOVE" in hex) -> true, learned, forgotten | false, reason:
--- the player's extra learned moves become those of a card build; the moves of his card's own list are never touched
function Board.LearnedSet(handle, text)
  local hdl = handle_arg(handle)
  local card = player(hdl)
  if not card then return false, "no_record" end
  if type(text) ~= "string" or not text:match("^[%x;]*$") then return false, "bad_moves" end
  local own, want = intrinsic(card, hdl), {}
  for word in text:gmatch("%x+") do
    local m = u32(tonumber(word, 16))
    if m ~= 0 and not own[m] then want[m] = true end
  end
  local learned, forgotten = 0, 0
  for _, m in ipairs(extra_learned(hdl, card)) do
    if want[m] then want[m] = nil elseif BOOK:forget(hdl, m) then forgotten = forgotten + 1 end
  end
  for m in pairs(want) do
    if BOOK:learn(hdl, m) then learned = learned + 1 end
  end
  return true, learned, forgotten
end


-- The club's copies of each move ({ [move] = copies, below 0 = not limited }) and the unlimited item sub-categories
-- ({ [sub-category] = true / false }): read once per menu opened and after each placement, never once per picker row.
-- Who carries each move is BOOK_USES (the board entries) and ROW_USES (the Spirit and Mix rows).
local COPIES, UNLIMITED = {}, {}
-- The framework's exported rule check: whether items of an item sub-category have unlimited copies in this save.
local FRAMEWORK, KIND_HOLDS = "VRFW", "UnlimitedCopies.KindHolds"

-- True when items of sub-category `kind` are unlimited now (the framework's unlimited-copies rules); an error while the
-- save is not loaded, when the board is not usable either.
local function unlimited_kind(kind)
  local unlimited = UNLIMITED[kind]
  if unlimited == nil then
    unlimited = VRFW.call_export(FRAMEWORK, KIND_HOLDS, kind) == true
    UNLIMITED[kind] = unlimited
  end
  return unlimited
end

-- The club's copies of move `move`: the copies of its item the save holds (VRFW.item.held); below 0 when not limited
-- (a move with no item row, an unlimited item the club owns). An error while the inventory cannot be read.
local function club_copies(move)
  local copies = COPIES[move]
  if copies ~= nil then return copies end
  copies = -1
  local item, kind = Rules.item_of(move)
  if item then
    local held = VRFW.item.held(item)
    if held == nil then error(string.format("the held copies of item %s are not readable", hex(item))) end
    if not (held > 0 and unlimited_kind(kind)) then copies = held end
  end
  COPIES[move] = copies
  return copies
end

-- The board entries' uses of the whole book set in `t`, nil while the game holds no saved player; `step` runs after
-- each entry (the job's VRFW.job.step).
local function build_uses(t, step)
  local walked = BOOK:walk(function(hdl, e)
    Uses.set(t, hdl, e.card, Rules.club_moves(e.moves, e.learned))
    if step then step() end
    return false
  end)
  return walked ~= nil and t or nil
end

-- The board entries' uses (BOOK_USES), built from the whole book when there are none; nil while the game holds no saved player.
local function book_uses()
  -- the job's walk ends now when it has not yet (BOOK_USES_JOB)
  if not BOOK_USES and VRFW.job.running(BOOK_USES_JOB) then VRFW.job.finish(BOOK_USES_JOB) end
  if not BOOK_USES then
    BOOK_USES, BUILDING_USES = build_uses(Uses.new(), nil), nil
  end
  return BOOK_USES
end

-- After a slot load the uses are built a stretch per frame, so the first picker opening finds them ready; a read of
-- the document meanwhile (BUILDING_USES dropped) ends the job without a result.
VRFW.on("save:slot_load", function()
  if BOOK_USES or VRFW.job.running(BOOK_USES_JOB) then return nil end
  VRFW.job.start(BOOK_USES_JOB, function()
    -- an entry stored while the walk runs is set in the same table (entry_stored), before or after the walk reads it
    local building = Uses.new()
    BUILDING_USES = building
    local t = build_uses(building, VRFW.job.step)
    if BUILDING_USES == building then
      if not BOOK_USES and t then BOOK_USES = t end
      BUILDING_USES = nil
    end
  end)
  return nil
end)
VRFW.on("game:reset", function()
  VRFW.job.cancel(BOOK_USES_JOB)
  BUILDING_USES = nil
  return nil
end)

-- { [handle] = card } of the saved players, read once per menu opened; the Spirit part's rows' uses (ROW_USES): a
-- stored Spirit or Mix row that is not the player's own move, read once per menu opened and after each placement
-- (the rows are a few dozen; other scripts write them too).
local PRESENT, ROW_USES = nil, nil
local function present_now()
  PRESENT = PRESENT or VRFW.card_moves.book.present() or {}
  return PRESENT
end

local function row_uses()
  if ROW_USES then return ROW_USES end
  local present, per_holder = present_now(), {}
  local ok, rows = pcall(Rules.slots().Rows)
  for _, map in pairs(ok and type(rows) == "table" and rows or {}) do
    for key, move in pairs(type(map) == "table" and map or {}) do
      local hdl = u32(tonumber(key, 16) or 0)
      local card = present[hdl]
      if card and not Rules.own_move(card, move, hdl) then
        per_holder[hdl] = per_holder[hdl] or { card = card, moves = {} }
        table.insert(per_holder[hdl].moves, u32(move))
      end
    end
  end
  local t = Uses.new()
  for hdl, h in pairs(per_holder) do Uses.set(t, hdl, h.card, h.moves) end
  ROW_USES = t
  return t
end

-- The other saved players (not `me`) that carry move `move` now, on their board or in a Spirit or Mix row.
local function other_holders(move, me)
  local present, holders = present_now(), {}
  for _, t in ipairs({ book_uses() or Uses.new(), row_uses() }) do
    for hdl in pairs(Uses.holders(t, move, present)) do
      if hdl ~= me then holders[hdl] = true end
    end
  end
  local n = 0
  for _ in pairs(holders) do n = n + 1 end
  return n
end

-- The copy count of move `move` on board slot `slot` for saved player `hdl` of card `card` and level `level`
-- (Rules.free_copy), nil when nothing is counted: his own move (the whole club would be read for nothing, 40 ms at each
-- team dock opened, owner log 2026-12-22) or one whose copies are not limited.
local function copy_of(hdl, card, level, slot, move)
  if move == 0 then return nil end
  local own
  if Rules.ROW_OF_SLOT[slot] then own = Rules.own_move(card, move, hdl) else own = Rules.knows(known(hdl, card, level), move) end
  if own then return nil end
  local copies = club_copies(move)
  if copies < 0 then return nil end
  return { copies = copies, others = other_holders(move, VRFW.card_moves.book.saved_handle(hdl)) }
end

-- the limit a refusal names (the Talent limit, the club's copies of the move), 0 for every other reason
local function limit_of(reason, move)
  if reason == Rules.PASSIVE_LIMIT_REASON then return Rules.passive_limit() end
  if reason == Rules.NO_FREE_COPY_REASON then return math.max(COPIES[move] or 0, 0) end
  return 0
end

--- CMND_VICTORYROADDELUXE_BOARD_SLOT_TABS(slot 1..8) -> the skill tab group the slot's picker shows ("" = every tab)
function Board.SlotTabs(slot)
  return Rules.slot_tabs(integer_arg(slot))
end

--- CMND_VICTORYROADDELUXE_BOARD_CAN_PLACE(handle, slot 1..8, move) -> ok, reason, the limit the reason names (0 = none), whether the board explains the reason with a sentence
function Board.CanPlace(handle, slot, move)
  local hdl = handle_arg(handle)
  move = u32(move)
  local card, level = player(hdl)
  if not card then return false, "no_record", 0, false end
  slot = integer_arg(slot)
  local ok, why = Rules.can_place(card, level, slot, move, board_state(hdl, card, level), hdl,
    copy_of(hdl, card, level, slot, move))
  -- a create entry may be picked: the screen then makes the pair (PLACE answers its reason)
  if why == Rules.CREATE_REASON then return true, why, 0, false end
  return ok, why or "", limit_of(why, move), Rules.EXPLAINED_REASONS[why] == true
end

-- the six moves with `move` on slot `slot` (Rules.can_place has refused a move another slot holds)
local function placed(moves, slot, move)
  local out = {}
  for i = 1, Rules.MOVE_SLOTS do out[i] = moves[i] or 0 end
  out[slot] = move
  return out
end

--- CMND_VICTORYROADDELUXE_BOARD_PLACE(handle, slot 1..8, move | 0) -> ok, reason, the limit the reason names (0 = none)
-- Its steps are named on the call's step clock (VRFW.time.mark_step): a slow call's line splits its time (owner log
-- 2026-12-06 17:09:48, one Place of a team switch's build write took 44 ms with no step to name).
function Board.Place(handle, slot, move)
  local hdl = handle_arg(handle)
  slot, move = integer_arg(slot), u32(move)
  local card, level = player(hdl)
  VRFW.time.mark_step("place: player record")
  if not card then return false, "no_record" end
  local board = board_state(hdl, card, level)
  VRFW.time.mark_step("place: board state")
  local copy = copy_of(hdl, card, level, slot, move)
  VRFW.time.mark_step("place: club copies")
  local allowed, why = Rules.can_place(card, level, slot, move, board, hdl, copy)
  VRFW.time.mark_step("place: rule")
  if not allowed then return false, why, limit_of(why, move) end
  local ok, reason
  if Rules.ROW_OF_SLOT[slot] then
    ok, reason = Rules.slots().Put(Rules.ROW_OF_SLOT[slot], hdl, move)
  else
    local e, missing = entry(hdl)
    if not e then return false, missing end
    ok, reason = BOOK:set_moves(hdl, placed(e.moves, slot, move))
  end
  if not ok then
    warn(string.format("player %s: slot %d <- %s refused (%s)", hex(hdl), slot, hex(move), tostring(reason)))
    return false, reason
  end
  COPIES, ROW_USES = {}, nil
  return true, ""
end

-- whether `a` and `b` hold the same six moves (empty slots included), in any order
local function same_moves(a, b)
  local count = {}
  for slot = 1, Rules.MOVE_SLOTS do
    local m = u32(a[slot] or 0)
    count[m] = (count[m] or 0) + 1
  end
  for slot = 1, Rules.MOVE_SLOTS do
    local m = u32(b[slot] or 0)
    if (count[m] or 0) == 0 then return false end
    count[m] = count[m] - 1
  end
  return true
end

--- CMND_SET_SKILL (after; [[VRFW.CommandFilter]] of Features_skill_board.toml): the game's reorder of a saved player's
--- moves (the plate's move screen swaps two positions of his match list) is written into his board entry. The command
--- writes only the game's list, while the board owns his six slots: the plate draws its rows from his entry and every
--- rebuild of the list holds the entry back, so until 2026-12-01 a reorder never showed and was undone (owner bug). Only
--- a reorder is taken: the list holds the entry's six moves, each move on a slot open at his level (the placement rule's
--- "locked"); any other write (a move the board did not place, or a match's own list) changes nothing here, and the
--- next rebuild gives his board's moves back.
function Board.AfterSetSkill(args)
  local hdl = VRFW.card_moves.book.saved_handle(handle_arg(type(args) == "table" and args[1] or 0))
  if hdl == 0 or not VRFW.card_moves.is_held(hdl) then return nil end
  local card, level = player(hdl)
  local e = card and BOOK:entry(hdl)
  local list = e and VRFW.card_moves.list(hdl)
  if not list then return nil end
  local reordered = false
  for slot = 1, Rules.MOVE_SLOTS do
    if u32(list[slot] or 0) ~= u32(e.moves[slot] or 0) then reordered = true end
  end
  if not reordered or not same_moves(list, e.moves) then return nil end
  for slot = 1, Rules.MOVE_SLOTS do
    if u32(list[slot] or 0) ~= 0 and not Rules.slot_open(card, slot, level, hdl) then
      warn(string.format("player %s: reorder %s not kept (slot %d is locked)", hex(hdl), table.concat(list, " "), slot))
      return nil
    end
  end
  local ok, why = BOOK:set_moves(hdl, list)
  if not ok then
    warn(string.format("player %s: reorder %s not kept (%s)", hex(hdl), table.concat(list, " "), tostring(why)))
    return nil
  end
  info(string.format("player %s: moves reordered %s -> %s", hex(hdl), table.concat(e.moves, " "), table.concat(list, " ")))
  return nil
end

--- CMND_VICTORYROADDELUXE_BOARD_RESET(handle, slot 1..8) -> ok, reason (a move slot takes its start move back, the Spirit and Mix rows their default, the one a recruit starts with (row_default); empty when there is none or another slot of his holds it)
function Board.Reset(handle, slot)
  local hdl = handle_arg(handle)
  slot = integer_arg(slot)
  local card, level = player(hdl)
  if not card then return false, "no_record" end
  local move = 0
  if slot >= 1 and slot <= Rules.MOVE_SLOTS then
    move = (Rules.start_moves(card, level, hdl) or {})[slot] or 0
  elseif Rules.ROW_OF_SLOT[slot] then
    move = row_default(Rules.ROW_OF_SLOT[slot], hdl, card)
  end
  if Rules.on_other_slot(board_state(hdl, card, level), slot, move) then move = 0 end
  return Board.Place(hdl, slot, move)
end

--- CMND_VICTORYROADDELUXE_BOARD_TAKE_CHOSEN(handle) -> true once for a player who started with moves he was given in the
--- game before the mod (start), false from then on and for any other: the sets ask it when he enters a team slot that
--- plays no set (Features/PlayerSets).
function Board.TakeChosen(handle)
  local hdl = handle_arg(handle)
  local e = BOOK:saved(hdl) and BOOK:entry(hdl) or nil
  if not e or e.rows[CHOSEN_ROW] == nil then return false end
  e.rows[CHOSEN_ROW] = nil
  return (BOOK:put(hdl, e)) == true
end

--- CMND_VICTORYROADDELUXE_BOARD_ROW_DEFAULTS(handle) -> true, Spirit, Mix | false, reason: the Spirit and Mix rows any
--- character with a record starts with, as the rows store them (a recruit's seed: row_default, the Mix row past the
--- Spirit one), for the screens that show a player the user does not own (album, scout, rivals). Nothing is written.
function Board.RowDefaults(handle)
  local hdl = handle_arg(handle)
  local card = player(hdl)
  if not card then return false, "no_record" end
  if not Rules.rules() then return false, "off" end
  local Slots = Rules.slots()
  if not Slots then return false, "no_slots" end
  local spirit = row_default("spirit", hdl, card, 0)
  spirit = spirit ~= 0 and u32(Slots.AcceptsFor("spirit", hdl, spirit) or 0) or 0
  local mix = row_default("mix", hdl, card, spirit)
  mix = mix ~= 0 and u32(Slots.AcceptsFor("mix", hdl, mix) or 0) or 0
  return true, spirit, mix
end

--- The skill set provider of the framework (VRFW.skill_set.provide): the saved player's Spirit and Mix rows and his six
--- board moves, nil for any other character. The Spirit and Mix rows live in the Spirit part's store, so they are
--- answered whether or not the book holds an entry of his current card; without one, his six moves are the start his
--- entry will get. A move on a slot not open at his level is no match move yet. A match copy answers its saved owner's
--- (the player page of the match's formation screen). Nothing is written.
function Board.SkillSet(handle)
  local hdl = VRFW.card_moves.book.saved_handle(handle_arg(handle))
  local card, level = player(hdl)
  if not BOOK:saved(hdl) or not card then return nil end
  local held = current_moves(hdl, card, level)
  local moves, rows = {}, {}
  for i = 1, Rules.MOVE_SLOTS do
    -- a move on a slot his level has not opened yet (a recruit's set move) waits there: no match move until it opens
    local move = u32(held[i] or 0)
    moves[i] = (move ~= 0 and Rules.slot_open(card, i, level, hdl)) and move or 0
    rows[i] = moves[i] ~= 0 and i - 1 or -1
  end
  return { aura = row_move("spirit", hdl), mix = row_move("mix", hdl), aura_from = Rules.SKILL_SET_SOURCE,
    mix_from = Rules.SKILL_SET_SOURCE, techniques = moves, rows = rows }
end

VRFW.skill_set.provide("VictoryRoadDeluxe.SkillBoard.SkillSet")

--- The six board moves of saved player `handle` for the mod's other scripts (VRFW.call_script, as the Spirit part's
--- miximax reads them): his entry's, else the start his entry will get; an empty list for any other character.
function Board.Moves(handle)
  local hdl = handle_arg(handle)
  local card, level = player(hdl)
  if not BOOK:saved(hdl) or not card then return {} end
  return current_moves(hdl, card, level)
end

--- The six set moves of card `card` (a chara_param id), for a player who is not in the club; 0 = an empty slot.
function Board.CardMoves(card)
  return Rules.recruit_moves(u32(card or 0), 0) or {}
end

--- Board.Moves of saved player `handle` with the slots his level has opened: { moves = {6}, open = { [slot] = bool } }
--- (both empty for any other character): the Spirit part's miximax partner teaches only a move on an open slot.
function Board.MovesAndOpen(handle)
  local hdl = handle_arg(handle)
  local card, level = player(hdl)
  local moves, open = Board.Moves(hdl), {}
  for slot = 1, #moves do open[slot] = Rules.slot_open(card, slot, level, hdl) end
  return { moves = moves, open = open }
end

--- Board.Moves of every saved player of `handles`, in the same order, in one call (Board.Teachers reads a whole bank at
--- once): the cards, levels and entries come from one read of the saved players (Book:entries_of), never a
--- record read per player, and the recruit moves of players without an entry are worked out once per card, level and
--- board (they depend on nothing else; the moves a player was given in the game are his own, start_of), so a bank of thousands costs about one learn list read per player without one. Answers the lists, the u32 handles
--- and the saved players by handle ({ card, level }).
function Board.MovesOf(handles)
  local list = {}
  for i, handle in ipairs(type(handles) == "table" and handles or {}) do list[i] = handle_arg(handle) end
  local entries, present = BOOK:entries_of(list)
  local starts, out = {}, {}
  for i, hdl in ipairs(list) do
    local p = present[hdl]
    local e = entries[i]
    if not BOOK:saved(hdl) or not p then
      out[i] = {}
    elseif e then
      out[i] = e.moves
    else
      local _, _, board = Rules.learn_list(p[1], hdl)
      local key = string.format("%08X:%d:%08X", p[1], p[2], u32(board or 0))
      local moves = starts[key]
      if moves == nil then
        moves = Rules.recruit_moves(p[1], p[2], hdl) or false
        starts[key] = moves
      end
      out[i] = moves and start_of(hdl, p[1], p[2], moves) or {}
    end
  end
  return out, list, present
end

--- The cards of `handles` whose board moves (Board.MovesOf) hold one saved card `base` may learn by a miximax
--- (lib/miximax_learnable: not on his board, not a real skill, on a slot the partner's level has opened), in the order
--- given: the Spirit part's miximax partner
--- list asks it for a whole bank at once (VRFW.call_script), so the answer is the short list of ids, worked out here
--- where the moves are, each distinct move tested once.
function Board.Teachers(base, handles)
  local who = Learnable.learner(Board.Moves(base))
  local given = type(handles) == "table" and handles or {}
  local lists, players, present = Board.MovesOf(given)
  local can, out = {}, {}
  for i, h in ipairs(given) do
    -- the slot levels of this player: one learn list read, only once a move of his may be taught (a bank of thousands
    -- read it per slot before: owner log 2026-12-18, 140-200 ms per partner list)
    local levels = nil
    for slot, m in ipairs(lists[i]) do
      local ok = can[m]
      if ok == nil then
        local move = u32(m)
        ok = move ~= 0 and Learnable.refusal(who, move) == Learnable.ALLOWED
        can[m] = ok
      end
      local p = ok and present[players[i]] or nil
      if p then
        levels = levels or Rules.slot_levels(p[1], players[i]) or {}
        local need = levels[slot]
        if need ~= nil and p[2] >= need then
          out[#out + 1] = h
          break
        end
      end
    end
  end
  return out
end

-- The fields of the game profile that lead from a character object to its record and handle, read at the first rebuild.
local fields = nil
local function record_fields()
  if fields == nil then
    fields = VRFW.game.fields({ object_record = "CharaObject.Record", handle = "CharaData.Handle" }) or false
  end
  return fields or nil
end

-- Learns the set moves saved player `hdl` has reached and puts each one on its slot when it is empty (Rules.learn_set_moves),
-- written into his entry and held at once: true when something was learned, false when nothing was new, nil and the
-- reason when the moves cannot be held now (the next rebuild tries again).
-- A player whose learn list is the ability board the game gave him (the avatar: the game gives him the board of his
-- position) follows a change of that board: the moves of his old board leave his entry (Rules.follow_set), the moves of
-- the new one are learned by his level after it (Rules.learn_set_moves). The entry keeps the board and its moves it
-- follows; an entry without them (made before) takes the current board as it is. True when his moves changed.
local function follow_board(hdl, card, e)
  local list, _, board = Rules.learn_list(card, hdl)
  if list == nil or board == 0 or e.board == board then return false end
  local set, changed = Rules.list_moves(list), false
  if e.board ~= nil and e.set ~= nil then
    local moves, learned = Rules.follow_set(e.set, set, e.moves, e.learned)
    for slot = 1, Rules.MOVE_SLOTS do
      if moves[slot] ~= u32(e.moves[slot] or 0) then changed = true end
    end
    info(string.format("player %s: board %s -> %s, moves %s -> %s", hex(hdl), hex(e.board), hex(board),
      table.concat(e.moves, " "), table.concat(moves, " ")))
    e.moves, e.learned = moves, learned
  end
  e.board, e.set = board, set
  return changed
end

local function learn_reached_set_moves(hdl)
  local card, level = player(hdl)
  local e = card and BOOK:entry(hdl)
  if not e then return false end
  local board = e.board
  local followed = follow_board(hdl, card, e)
  local moves, learned = Rules.learn_set_moves(card, level, e.moves, e.learned, hdl)
  if not moves or (#learned == 0 and not followed) then
    -- the board the entry follows now is stored even when no move changed (each entry read is a new table)
    if e.board ~= board then BOOK:put(hdl, e) end
    return false
  end
  local ok, why = BOOK:set_moves(hdl, moves, learned, e)
  if not ok then return nil, why end
  return true
end

-- The game rebuilds a player's list when he levels up: each set move his new level reaches is learned and put on its
-- slot in his entry then (the save's real data), as the game opens a set piece of its board. Only a player the board
-- holds now is followed, and only between a slot load and the next reset: a save apply rebuilds every saved player's
-- list in one frame (3732 on the owner's save) and nothing is written then. Every rebuild after a level up catches up,
-- because a set move is learned once and the learned moves of the entry say which ones are.
local level_ups_followed = false
-- A list the game rebuilds after it applied a save, before the book's walk held its player again, gets his stored moves
-- back at that rebuild (the Plantilla, a level up, a team change): only after the save is applied, never in its own
-- rebuild of every saved player.
local stored_moves_followed = false
VRFW.on("save:slot_load", function(ev)
  level_ups_followed = true
  stored_moves_followed = ev ~= nil and ev.after_load == true
  return nil
end)
-- a reset that keeps the game (ev.game_kept = 1: the same players come back, no slot load follows) keeps following
VRFW.on("game:reset", function(ev)
  if ev ~= nil and ev.game_kept == 1 then return nil end
  level_ups_followed, stored_moves_followed = false, false
  return nil
end)

-- the saved player whose list character object `object` is, 0 when it has none
local function object_handle(object, f)
  if not VRFW.memory.is_pointer(object) then return 0 end
  local record = VRFW.memory.read("ptr", object + f.object_record)
  if not VRFW.memory.is_pointer(record) then return 0 end
  return u32(VRFW.memory.read("u32", record + f.handle) or 0)
end

-- the rebuilt or written list of saved player `hdl`: a held player learns the set moves his level reaches
-- The card and level of each player whose last followed rebuild learned nothing new: his next rebuilds at the same card
-- and level are not walked again (the game rebuilds the same lists many times a second in some menus). Forgotten at
-- every menu opening (a board change of the avatar comes from a menu), slot load and reset.
local settled = {}
local function forget_settled()
  settled = {}
  return nil
end
VRFW.on("menu:open:post", forget_settled)
VRFW.on("save:slot_load", forget_settled)
VRFW.on("game:reset", forget_settled)

local function follow_player(hdl)
  if hdl == 0 then return end
  if not VRFW.card_moves.is_held(hdl) and not (stored_moves_followed and BOOK:saved(hdl) and BOOK:hold(hdl)) then return end
  local card, level = player(hdl)
  local stamp = card and (card .. ":" .. level) or nil
  if stamp ~= nil and settled[hdl] == stamp then return end
  local learned, why = learn_reached_set_moves(hdl)
  settled[hdl] = learned == false and stamp or nil
  -- a match holds its own lists: the set move is learned at the next rebuild after it
  if learned == nil and why ~= "in_match" then warn(string.format("player %s: set move not learned (%s)", hex(hdl), tostring(why))) end
end

VRFW.on("chara:moves:post", function(ev)
  if not level_ups_followed then return nil end
  local f = record_fields()
  if f then follow_player(object_handle(ev.args and ev.args[1] or 0, f)) end
  return nil
end)

-- The players whose lists a hold wrote, followed over the next frames (VRFW.job): the book's walk after a load writes
-- thousands in one chara:moves_written call, and following them all inside it used up the call's budget (owner log
-- 2026-12-05 09:34:18, 197-332 ms). Handles, not objects, wait in the queue: a handle stays valid between frames.
local WRITTEN_JOB = "skill board written lists"
local written_queue, written_queued = {}, {}

local function follow_written()
  local index = 1
  while index <= #written_queue do
    local hdl = written_queue[index]
    written_queued[hdl] = nil
    follow_player(hdl)
    index = index + 1
    VRFW.job.step()
  end
  written_queue = {}
end

VRFW.on("chara:moves_written", function(ev)
  if not level_ups_followed then return nil end
  local f = record_fields()
  if not f then return nil end
  for _, object in ipairs(ev.objects or {}) do
    local hdl = object_handle(object, f)
    if hdl ~= 0 and not written_queued[hdl] then
      written_queued[hdl] = true
      written_queue[#written_queue + 1] = hdl
    end
  end
  if #written_queue > 0 and not VRFW.job.running(WRITTEN_JOB) then VRFW.job.start(WRITTEN_JOB, follow_written) end
  return nil
end)
VRFW.on("game:reset", function()
  VRFW.job.cancel(WRITTEN_JOB)
  written_queue, written_queued = {}, {}
  return nil
end)

-- Cleans the stored entries (`when` names the moment in the log, Rules.clean_slots): a move whose mod is gone leaves every
-- slot and learned list and waits in the entry until the mod is back, and with `leavers` a player who left the club gives his
-- club moves back (his own moves stay in his entry). With `absent_only` only the players who left are walked, and the
-- entries of the players here are not even read: the slot load's walk took the missing moves off every entry already
-- (until 2026-11-25 the save's walk read and cleaned all 3608 again: 61 ms and 1.3 MB over the script's memory limit).
-- One notice when a missing move was taken off a player who is here, once per move (PartnerGone.QueueMovesRemoved). Answers true when the entries were walked (false on a slot the book
-- does not write or while the game holds no saved player).
local function sweep(when, leavers, absent_only)
  if not BOOK:writable() then return false end
  local missing, returned, left, new = 0, 0, 0, {}
  local changed = BOOK:walk(function(_, e, here)
    local gone, back, any, untold = Rules.clean_slots(e, leavers and not here, Rules.exists)
    if not any then return false end
    missing, returned = missing + gone, returned + back
    if here then
      for _, m in ipairs(untold) do new[#new + 1] = string.format("%08X", m) end
    end
    if leavers and not here then left = left + 1 end
    return true
  end, { absent = absent_only })
  COPIES, ROW_USES = {}, nil
  if not changed then return false end
  if changed == 0 then return true end
  info(string.format("%s: %d entr(ies) cleaned: %d missing move(s) put away, %d back, %d player(s) who left gave their club moves back",
    when, changed, missing, returned, left))
  if #new > 0 then
    local ok, why = pcall(VRFW.call_script, "VictoryRoadDeluxe.PartnerGone.QueueMovesRemoved", table.concat(new, ";"))
    if not ok then warn("missing moves notice not queued (" .. tostring(why) .. ")") end
  end
  return true
end

VRFW.on("menu:open:post", function()
  COPIES, UNLIMITED, ROW_USES, PRESENT = {}, {}, nil, nil
  return nil
end)
-- A slot load may come before the game reads the slot's players (a slot switch), so it takes off only missing moves;
-- the leavers are found at the save, when the game's club is the slot's own. A player leaves the club only through
-- the retail release commands (the club bank's single release to Spirit, its release of the selected players, and the
-- discard of the scout / data file lists: chara_bank_menu, prog_common, datafile_menu_category_chara_list), so the save
-- looks for leavers only after a slot load or one of them, not at every save (79 ms a save in the 2026-11-24 log).
local leavers_due = true
-- The commands are the names VRFW's built-in catalog game_names publishes ([commands]).
local RELEASES = { "lua:VRFW.club_release_one", "lua:VRFW.club_release_selected", "lua:VRFW.club_discard" }
for _, key in ipairs(RELEASES) do
  VRFW.on(key, function()
    leavers_due = true
    return nil
  end)
end
-- The book read the slot's document this many times when the slot load sweep last walked it: a load that takes back
-- the document the book kept (nothing changed since it was swept, saved or read) is not swept again.
local swept_reads = nil
-- The document's stamp of the move set its entries were last cleaned under (VRFW.move_kinds.set_key): a move leaves the
-- skill table only when the installed mods change, and every entry written since that sweep holds moves of the same set,
-- so a document stamped with this start's set holds no missing move and is not walked (until 2026-11-29 every load
-- decoded and walked all 3600 entries: 18-59 ms of the slot load on the game thread).
local MOVES_STAMP = "moves"
VRFW.on("save:slot_load", function()
  leavers_due = true
  if not BOOK:writable() then return nil end
  BOOK:document()
  if BOOK:reads() == swept_reads then return nil end
  local moves = VRFW.move_kinds.set_key()
  if moves ~= nil and BOOK:stamp(MOVES_STAMP) == moves then
    swept_reads = BOOK:reads()
    return nil
  end
  local ok, walked = pcall(sweep, "slot load", false)
  if not ok then
    warn("sweep failed: " .. tostring(walked))
  elseif walked then
    swept_reads = BOOK:reads()
    if moves ~= nil then BOOK:set_stamp(MOVES_STAMP, moves) end
  end
  return nil
end)
-- The first load of a slot without an earned record (VRFW.earned.seeding, docs/framework/earned-items.md): every move a
-- stored player learned or holds counts as earned, so its shop row is not locked (Content/Items/Shops/Locks/earned_rows.toml).
-- A walk that finds no saved player yet is tried again at the next slot load of the window.
VRFW.on("save:slot_load", function(ev)
  if not VRFW.earned.seeding(ev and tonumber(ev.slot) or nil) then return nil end
  local owned = {}
  local walked = BOOK:walk(function(_, e)
    for _, m in ipairs(e.learned or {}) do owned[#owned + 1] = u32(m) end
    for _, m in ipairs(e.moves or {}) do owned[#owned + 1] = u32(m) end
    return false
  end)
  if walked then info(string.format("earned record seed: %d stored move(s), %d new", #owned, VRFW.earned.seed(owned))) end
  return nil
end)
-- The save walks only the leavers when the slot load's walk cleaned this document; else (that walk found no saved
-- player) it cleans every entry.
VRFW.on("save:before", function()
  if not leavers_due then return nil end
  local cleaned = swept_reads == BOOK:reads()
  local ok, walked = pcall(sweep, "save", true, cleaned)
  if ok then
    leavers_due = false
    if walked and not cleaned then swept_reads = BOOK:reads() end
    -- the book's own save handler ran before this one: what the sweep changed goes into this save too
    if walked then BOOK:flush() end
  else
    warn("sweep failed: " .. tostring(walked))
  end
  return nil
end)

-- The board's rules are the active mods' data, read once at load: a menu hook then never reads the declarations.
Rules.rules()

--- The [exports] function SkillBoard.Share(handle) ([[VRFW.Share.MemberInfo]] of Features/SkillBoard/share_member_info.toml):
--- the board of owned card `handle`, { moves = { his six match moves, 0 = empty }, learned = { every move he has learned } }
--- (VRFW.share.id_ref); nil when he has no board entry.
function Board.Share(handle)
  local e = BOOK:entry(handle_arg(handle))
  if not e then return nil end
  local moves, learned = {}, {}
  for slot = 1, Rules.MOVE_SLOTS do moves[slot] = VRFW.share.id_ref("move", e.moves[slot] or 0) end
  for i, m in ipairs(e.learned or {}) do learned[i] = VRFW.share.id_ref("move", m) end
  return { moves = moves, learned = #learned > 0 and learned or nil }
end
