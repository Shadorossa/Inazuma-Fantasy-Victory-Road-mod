--- Library: the skill board's rules: its data (SkillBoard/*.toml), the levels a player's move slots open at, the moves he knows and what each slot takes.

local D = VRFW.declarations
local u32 = VRFW.ids.unsigned

local M = {}

--- The move slots, then the Spirit row and the Mix row (slot numbers of the board's commands): the card loadout
--- VictoryRoadDeluxe declares (Features/PlayerSets/card_loadout.toml, VRFW.CardLoadout).
local LOADOUT = VRFW.card_loadout.required("VictoryRoadDeluxe skill board")
M.MOVE_SLOTS, M.SPIRIT_SLOT, M.MIX_SLOT = LOADOUT.moves, LOADOUT.spirit_slot, LOADOUT.mix_slot
--- The Spirit part's slot names of the Spirit and Mix rows (Features/Spirit/Scripts/spirit_slots.lua keeps both rows).
M.ROW_OF_SLOT = { [M.SPIRIT_SLOT] = "spirit", [M.MIX_SLOT] = "mix" }
--- The source code the board answers in the skill set provider's aura_from and mix_from (the board's own rows).
M.SKILL_SET_SOURCE = 1
--- The reason a picker create entry is refused with: the board screen makes the pair instead (the Spirit part's create flows).
M.CREATE_REASON = "create"

--- The move kind word (VRFW.move_kinds) of a Talent: a move that is carried and never used in a match.
M.PASSIVE_KIND = "passive"
--- The reason a placement beyond the Talent limit is refused with.
M.PASSIVE_LIMIT_REASON = "passive_limit"
-- The tunable of the Talent limit and its range (a player has six move slots).
local PASSIVE_LIMIT_CONFIG, PASSIVE_LIMIT_DEFAULT = "talents.max_equipped", 2
--- The reason a Talent is refused with while the option row it needs is off.
M.OPTION_OFF_REASON = "talent_option_off"
--- The reason a move another slot of the same player holds is refused with (a player never carries one move twice).
M.IN_OTHER_SLOT_REASON = "in_other_slot"
--- The reason a club move is refused with while every copy the club owns is on other players (owner 2026-11-24).
M.NO_FREE_COPY_REASON = "no_free_copy"
--- The reason a move is refused with when the skill table has no such move (its mod is no longer installed).
M.MISSING_REASON = "missing"
--- The reasons the board explains to the player with a sentence (the picker sends such a move back to the board).
M.EXPLAINED_REASONS = { [M.PASSIVE_LIMIT_REASON] = true, [M.OPTION_OFF_REASON] = true, [M.IN_OTHER_SLOT_REASON] = true,
  [M.NO_FREE_COPY_REASON] = true }
-- The Talents that work only while an option row of the mod is on: { ["<mod>.<talent>"] = "<row>" }.
local NEEDS_OPTION_CONFIG = "talents.needs_option"

local _, warn = VRFW.logger("skill board")

-- The technique manuals: one item row per move, aura and Talent (item_config ITEM_SPECIAL_SKILL_INFO, mods' rows included).
local MANUAL_TABLE, MANUAL_COLUMNS = "item/item_special_skill", { "id", "linked", "skill_kind" }

local RULES = nil  -- { slot_levels, learn_list_levels, free_slots = { [slot] = true }, moves_refuse_auras, passive_moves, talent_options, card_levels = { [card] = levels }, learn_levels = { [card] = { [slot] = level } } }

-- The Spirit part's slot store (VictoryRoadDeluxe.SpiritSlots) lives in the Spirit part's script VM, never in this one:
-- its functions are called through VRFW.call_script.
local SPIRIT_SLOTS_PATH = "VictoryRoadDeluxe.SpiritSlots."
local function spirit_slots_function(name)
  local path = SPIRIT_SLOTS_PATH .. name
  return function(...) return VRFW.call_script(path, ...) end
end
local SPIRIT_SLOTS = {
  Get = spirit_slots_function("Get"),
  Put = spirit_slots_function("Put"),
  Accepts = spirit_slots_function("Accepts"),
  AcceptsFor = spirit_slots_function("AcceptsFor"),
  FirstAccepted = spirit_slots_function("FirstAccepted"),
}

--- The Spirit part's slot store of the Spirit and Mix rows: Get(row, card), Put(row, card, move), Accepts(row, move),
--- AcceptsFor(row, card, move) (Accepts with the card's own rules: premade owners, create entries),
--- FirstAccepted(row, moves) (Features/Spirit/Scripts/spirit_slots.lua; the part is always read with its mod).
function M.slots()
  return SPIRIT_SLOTS
end

-- { [move] = { item, kind } } of the technique manuals (kind: the item sub-category), read once with the rules
local function move_items()
  local out = {}
  local ok, rows = pcall(VRFW.table.rows, MANUAL_TABLE, MANUAL_COLUMNS)
  if not ok or type(rows) ~= "table" then
    warn(MANUAL_TABLE .. " not readable (" .. tostring(rows) .. "): no move has a counted copy")
    return out
  end
  for _, row in ipairs(rows) do
    local item, move = u32(row.id or 0), u32(row.linked or 0)
    if item ~= 0 and move ~= 0 and out[move] == nil then out[move] = { item = item, kind = tonumber(row.skill_kind) or 0 } end
  end
  return out
end

-- six levels, or nil with the reason
local function six_levels(list, where)
  if #list ~= M.MOVE_SLOTS then
    warn(string.format("%s: %d slot levels, six needed: left out", where, #list))
    return nil
  end
  return list
end

-- { [move id] = option row } of [config.talents.needs_option]; a Talent that does not resolve is left out with a warning
local function talent_options()
  local out = {}
  for ref, row in pairs(VRFW.config(NEEDS_OPTION_CONFIG, {})) do
    local id = u32(VRFW.ids.technique(ref))
    if id ~= 0 and type(row) == "string" then
      out[id] = row
    else
      warn(NEEDS_OPTION_CONFIG .. ": " .. tostring(ref) .. " is not a move with an option row: left out")
    end
  end
  return out
end

--- The board's rules from the active mods' data (read once; nil when no mod declares the board).
function M.rules()
  if RULES then return RULES end
  local schema, why = D.schema("VictoryRoadDeluxe.SkillBoard")
  if not schema then
    warn(why .. ": the skill board is off")
    return nil
  end
  local board = nil
  for _, d in ipairs(D.load(schema, warn)) do
    if six_levels(d.v.slot_levels, d.where) then board = d end
  end
  if not board then
    warn("no VictoryRoadDeluxe.SkillBoard declaration with six slot levels: the skill board is off")
    return nil
  end
  local v = board.v
  local free_slots = {}
  for _, slot in ipairs(v.free_slots or {}) do free_slots[slot] = true end
  local r = { slot_levels = v.slot_levels, learn_list_levels = v.learn_list_levels ~= false,
    free_slots = free_slots, moves_refuse_auras = v.moves_refuse_auras ~= false, card_levels = {}, learn_levels = {},
    -- the Talents, found once here: a menu hook walks hundreds of players and looks each move up
    passive_moves = VRFW.move_kinds.moves_of_kind(M.PASSIVE_KIND), talent_options = talent_options(),
    -- the item of each move, found once here: the club's copies of a move are the copies of its item
    move_items = move_items(), own_moves = {},
    -- the skill tab group each slot's picker shows (nil: every tab)
    slot_tabs = { [M.SPIRIT_SLOT] = v.spirit_tabs, [M.MIX_SLOT] = v.mix_tabs } }
  for slot = 1, M.MOVE_SLOTS do r.slot_tabs[slot] = v.move_tabs end
  local levels_schema = D.schema("VictoryRoadDeluxe.MoveSlotLevels")
  if levels_schema then
    for _, d in ipairs(D.load(levels_schema, warn)) do
      local levels = six_levels(d.v.levels, d.where)
      if levels then
        for _, card in ipairs(d.v.cards) do r.card_levels[u32(card)] = levels end
      end
    end
  end
  RULES = r
  return r
end

--- The VRFW.Menu.SkillTab group the picker of board slot `slot` (1..8) shows, or "" for every tab.
function M.slot_tabs(slot)
  local r = M.rules()
  return r and r.slot_tabs[slot] or ""
end

--- The learn list of a player of card `card` (of saved player `hdl` when given, as the game gives it: his card's list,
--- else the ability board the game gave him, which follows his position, as the avatar's), its cache key (the card, or
--- the board) and the board (0 = his card's list); nil while the learn list cannot be read. Every rule below that reads
--- a learn list takes that saved player as its last argument (optional: without it, the card's own list).
function M.learn_list(card, hdl)
  if hdl ~= nil and hdl ~= 0 then
    local ok, list, board = pcall(VRFW.learn.learnset_of, hdl)
    if ok and list ~= nil then
      board = u32(board or 0)
      return list, board ~= 0 and board or u32(card), board
    end
  end
  local ok, list = pcall(VRFW.learn.learnset, card)
  if not ok or list == nil then return nil end
  return list, u32(card), 0
end

--- The moves of a learn list (M.learn_list) in slot order, each once.
function M.list_moves(list)
  local out = {}
  for _, e in ipairs(type(list) == "table" and list or {}) do
    local move = u32(e.move)
    if move ~= 0 and not M.knows(out, move) then out[#out + 1] = move end
  end
  return out
end

--- A player's six slots `moves` and learned moves `learned` once his learn set changes from the moves `old` to the moves
--- `new` (his board followed his position): a move of the old set the new one does not hold leaves both (it came with
--- his old position); every other move stays (one he bought, learned from an item, or that both sets give). Answers the
--- new six slots and learned moves.
function M.follow_set(old, new, moves, learned)
  local function gone(m) return M.knows(old, m) and not M.knows(new, m) end
  local slots, kept = {}, {}
  for slot = 1, M.MOVE_SLOTS do
    local m = u32(moves[slot] or 0)
    slots[slot] = gone(m) and 0 or m
  end
  for _, m in ipairs(learned) do
    if not gone(u32(m)) then kept[#kept + 1] = u32(m) end
  end
  return slots, kept
end

-- The learn levels of the six move slots of a learn list ({ [slot] = level }, a slot without a move left out), read once
-- per card or board (M.learn_list); nil while the learn list cannot be read. A card with a list of its own gives every
-- player of it that list, so only the first one is read: the game is asked for a player's list again only when his card
-- has none (his board's then).
local function learn_list_levels(r, card, hdl)
  local own = r.learn_levels[card]
  if own ~= nil and next(own) ~= nil then return own end
  local list, key = M.learn_list(card, hdl)
  if list == nil then return nil end
  local known = r.learn_levels[key]
  if known then return known end
  local levels = {}
  for slot = 1, M.MOVE_SLOTS do
    local e = type(list) == "table" and list[slot] or nil
    local level = e and u32(e.move) ~= 0 and tonumber(e.level) or 0
    if level > 0 then levels[slot] = level end
  end
  r.learn_levels[key] = levels
  return levels
end

--- The level each move slot (1..6) of card `card` opens at ({ [slot] = level }, a slot that never opens left out), from
--- one read of his learn list: a free slot opens at level 1, a card of a VictoryRoadDeluxe.MoveSlotLevels declaration
--- at its levels, else at the learn level of the same slot of his learn list, else at the board's slot level. nil
--- without the rules. A caller that tests several slots of one player reads this once.
function M.slot_levels(card, hdl)
  local r = M.rules()
  if not r then return nil end
  local declared = r.card_levels[u32(card)]
  local learned = not declared and r.learn_list_levels and learn_list_levels(r, u32(card), hdl) or nil
  local out = {}
  for slot = 1, M.MOVE_SLOTS do
    if r.free_slots[slot] then
      out[slot] = 1
    elseif declared then
      out[slot] = declared[slot]
    else
      out[slot] = learned and learned[slot] or r.slot_levels[slot]
    end
  end
  return out
end

--- The level move slot `slot` (1..6) of card `card` opens at, or nil (M.slot_levels).
function M.slot_level(card, slot, hdl)
  if slot < 1 or slot > M.MOVE_SLOTS then return nil end
  local levels = M.slot_levels(card, hdl)
  return levels and levels[slot]
end

--- True when move slot `slot` (1..6) of card `card` is open at player level `level`: a move on a slot not open yet waits
--- there and is no move of his until it opens.
function M.slot_open(card, slot, level, hdl)
  local need = M.slot_level(card, slot, hdl)
  return need ~= nil and level >= need
end

--- How many of the six move slots of card `card` are open at player level `level`.
function M.open_slots(card, level, hdl)
  local levels, n = M.slot_levels(card, hdl) or {}, 0
  for slot = 1, M.MOVE_SLOTS do
    if levels[slot] ~= nil and level >= levels[slot] then n = n + 1 end
  end
  return n
end

--- The base moves of card `card` a player of level `level` knows (his learn list's slots 1-6 he has reached the learn level of), in learn list order; nil while the learn list cannot be read.
function M.base_moves(card, level, hdl)
  local r = M.rules()
  if not r then return nil end
  local list = M.learn_list(card, hdl)
  if list == nil then return nil end
  local out = {}
  if type(list) ~= "table" then return out end
  for i = 1, math.min(M.MOVE_SLOTS, #list) do
    local e = list[i]
    local move = u32(e.move)
    if move ~= 0 and level >= (tonumber(e.level) or 0) then out[#out + 1] = move end
  end
  return out
end

--- The whole set of card `card` as the board defines it: for each of his learn list's slots 1-6 its move and the player level he learns it at, the later of the move's learn level and the slot's opening level ({ [slot] = { move = id, level = n } }, an empty or aura slot left out); nil while the learn list cannot be read. Nothing is started or written.
function M.full_set(card, hdl)
  local r = M.rules()
  if not r then return nil end
  local list = M.learn_list(card, hdl)
  if list == nil then return nil end
  local out = {}
  if type(list) ~= "table" then return out end
  for slot = 1, M.MOVE_SLOTS do
    local e = list[slot]
    local move = e and u32(e.move) or 0
    if move ~= 0 and VRFW.auras.type(move) == nil then
      out[slot] = { move = move, level = math.max(1, tonumber(e.level) or 0, M.slot_level(card, slot, hdl) or 0) }
    end
  end
  return out
end

--- The set moves of card `card` by slot ({ [slot] = move }, from M.full_set); nil while the learn list cannot be read.
function M.set_moves(card, hdl)
  local set = M.full_set(card, hdl)
  if not set then return nil end
  local out = {}
  for slot, e in pairs(set) do out[slot] = e.move end
  return out
end

--- The set moves card `card` has learned by player level `level` that `learned` does not hold yet, and the six slots `moves` with each of them put on its own slot, as the game puts a set move on its board piece when the piece opens: a set move goes on its slot when the slot is open at `level`, empty, the move is on no other slot and it is allowed there (the Talent limit, its option row); a set move that cannot be placed is learned all the same, and a slot the player emptied after its move was learned stays empty; a set move the skill table lacks (its mod is not installed) is not learned. Answers the six slots and the newly learned set moves (an aura is never a set move); nil while the learn list cannot be read.
function M.learn_set_moves(card, level, moves, learned, hdl)
  local r = M.rules()
  if not r then return nil end
  local list = M.learn_list(card, hdl)
  if type(list) ~= "table" then return nil end
  local out, new = {}, {}
  for slot = 1, M.MOVE_SLOTS do out[slot] = u32(moves[slot] or 0) end
  local limit = M.passive_limit()
  for slot = 1, M.MOVE_SLOTS do
    local e = list[slot]
    local move = e and u32(e.move) or 0
    local need = M.slot_level(card, slot, hdl)
    if move ~= 0 and M.exists(move) and VRFW.auras.type(move) == nil and need and level >= need and level >= (tonumber(e.level) or 0)
        and not M.knows(learned, move) and not M.knows(new, move) then
      new[#new + 1] = move
      if out[slot] == 0 and not M.knows(out, move) and not M.over_passive_limit(out, slot, move, limit)
          and not M.option_off_for(move) then
        out[slot] = move
      end
    end
  end
  return out, new
end

--- The start moves of a player of card `card` and level `level` the book has no entry for: his six slots with every set move he has learned by his level on its own slot, and those learned set moves (six empty slots when he has learned none, never his card's own list); nil only while the learn list cannot be read.
function M.start_moves(card, level, hdl)
  return M.learn_set_moves(card, level, {}, {}, hdl)
end

--- The start moves of a saved player of card `card` and level `level` the book has no entry for (his recruit): his start
--- moves (M.start_moves, the ones he has learned), then every other set move of his learn list's slots 1-6 on its own
--- slot, locked there until the slot opens and not learned until his level reaches it (M.learn_set_moves learns it then).
--- A learn list declares up to six set moves, so a recruit is never held to four (owner 2026-12-06). A set move that
--- cannot be placed (on another slot, the Talent limit, its option row off) is left out. Answers the six slots and the
--- learned moves; nil while the learn list cannot be read.
function M.recruit_moves(card, level, hdl)
  local out, learned = M.start_moves(card, level, hdl)
  if not out then return nil end
  local list = M.learn_list(card, hdl)
  local limit = M.passive_limit()
  for slot = 1, M.MOVE_SLOTS do
    local e = list[slot]
    local move = e and u32(e.move) or 0
    if move ~= 0 and out[slot] == 0 and M.exists(move) and VRFW.auras.type(move) == nil and not M.knows(out, move)
        and not M.over_passive_limit(out, slot, move, limit) and not M.option_off_for(move) then
      out[slot] = move
    end
  end
  return out, learned
end

-- The game's own learn list of every card (no mod's change), its six move slots: read at the first player whose list in
-- the game holds a move VRD's learn list does not give him, dropped again by M.forget_game_lists.
local GAME_CARDS, GAME_CARD_COLUMNS = "character/chara_param", { "id" }
for slot = 1, M.MOVE_SLOTS do GAME_CARD_COLUMNS[#GAME_CARD_COLUMNS + 1] = "skill_" .. slot end
local GAME_LISTS = nil

-- True when the game itself gives card `card` move `move` on one of its six move slots.
local function game_gives(card, move)
  if GAME_LISTS == nil then
    GAME_LISTS = {}
    local ok, rows = pcall(VRFW.table.game_rows, GAME_CARDS, GAME_CARD_COLUMNS)
    if not ok or type(rows) ~= "table" then
      warn(GAME_CARDS .. " not readable (" .. tostring(rows) .. "): a move the game gave a card counts as chosen")
      rows = {}
    end
    for _, row in ipairs(rows) do GAME_LISTS[u32(row.id or 0)] = row end
  end
  local row = GAME_LISTS[u32(card)]
  if row == nil then return false end
  for slot = 1, M.MOVE_SLOTS do
    if u32(row["skill_" .. slot] or 0) == move then return true end
  end
  return false
end

--- Drops the game's own learn lists (game_gives): they are needed only while the players of a save made without the mod
--- are started.
function M.forget_game_lists()
  GAME_LISTS = nil
end

--- The start of a player of card `card` whose moves the game kept until now (a save made without the mod): `moves`, his
--- recruit's six slots (M.recruit_moves), with the moves he was given in the game. `list` is the game's list of his six
--- moves; one that is neither a set move of his nor a move the game gives his card was chosen by the player. With at
--- least one, his list goes into the slots in its order (a move the game gave his card and VRD does not is left out,
--- and one the board's rules refuse), and his recruit moves complete the free slots, each on its own when it is free.
--- Answers the six slots and the chosen auras (for the Spirit and Mix rows), or nil when he chose none.
function M.chosen_moves(card, hdl, moves, list)
  local other = false
  for i = 1, M.MOVE_SLOTS do
    local move = u32(list[i] or 0)
    other = other or (move ~= 0 and not M.knows(moves, move))
  end
  local set, own = other and M.set_moves(card, hdl) or nil, {}
  if set == nil then return nil end
  for _, move in pairs(set) do own[move] = true end
  local wanted, auras, any = {}, {}, false
  for i = 1, M.MOVE_SLOTS do
    local move = u32(list[i] or 0)
    if move ~= 0 and not own[move] and M.exists(move) and not game_gives(card, move) then
      any = true
      if VRFW.auras.type(move) ~= nil then auras[#auras + 1] = move else wanted[#wanted + 1] = move end
    elseif own[move] and M.knows(moves, move) then
      wanted[#wanted + 1] = move
    end
  end
  if not any then return nil end
  local out, limit = {}, M.passive_limit()
  for slot = 1, M.MOVE_SLOTS do out[slot] = 0 end
  local function put(move, slot)
    if move == 0 or M.knows(out, move) then return end
    if slot == nil or out[slot] ~= 0 then
      slot = nil
      for i = M.MOVE_SLOTS, 1, -1 do
        if out[i] == 0 then slot = i end
      end
    end
    if slot ~= nil and not M.over_passive_limit(out, slot, move, limit) and not M.option_off_for(move) then
      out[slot] = move
    end
  end
  for _, move in ipairs(wanted) do put(move) end
  for slot = 1, M.MOVE_SLOTS do put(u32(moves[slot] or 0), slot) end
  return out, auras
end

--- True when `move` is one of `known` (a list).
function M.knows(known, move)
  for _, m in ipairs(known) do
    if m == move then return true end
  end
  return false
end

--- True when `move` is a Talent (a move of the passive kind).
function M.is_passive(move)
  local r = M.rules()
  return r ~= nil and r.passive_moves[move] == true
end

--- The option row `move` needs that is off now (a Talent of [config.talents.needs_option]), nil when it needs none or it is on.
function M.option_off_for(move)
  local r = M.rules()
  local row = r and r.talent_options[u32(move)]
  if row == nil then return nil end
  local v = VRFW.option(row)
  if v == true or (tonumber(v) or 0) ~= 0 then return nil end
  return row
end

--- The most Talents a player may carry in his move slots (the mod's tunable).
function M.passive_limit()
  return VRFW.config(PASSIVE_LIMIT_CONFIG, PASSIVE_LIMIT_DEFAULT, 0, M.MOVE_SLOTS)
end

--- How many Talents `moves` (six slots) carry outside slot `slot`.
function M.other_passives(moves, slot)
  local n = 0
  for i = 1, M.MOVE_SLOTS do
    if i ~= slot and M.is_passive(u32(moves[i] or 0)) then n = n + 1 end
  end
  return n
end

--- True when placing `move` on slot `slot` would carry more Talents than the limit (`limit`: the Talent limit already read, else read now).
function M.over_passive_limit(moves, slot, move, limit)
  return M.is_passive(move) and M.other_passives(moves, slot) >= (limit or M.passive_limit())
end

--- True when the skill table has move `move` (a move of a mod that is no longer installed has no row).
function M.exists(move)
  return VRFW.move_kinds.exists(move)
end

--- The item whose copies the club owns for move `move` (its technique manual) and its sub-category, nil for a move with
--- no item row (a Mix carrier, a picker create entry): such a move is never counted.
function M.item_of(move)
  local r = M.rules()
  local e = r and r.move_items[u32(move)] or nil
  if not e then return nil end
  return e.item, e.kind
end

--- True when `move` is in the learn list of card `card` (his own move: it never uses a club copy), read once per card.
function M.own_move(card, move, hdl)
  local r = M.rules()
  if not r then return false end
  local list, key = M.learn_list(u32(card), hdl)
  local own = key and r.own_moves[key]
  if own == nil then
    own = {}
    for _, m in ipairs(M.list_moves(list)) do own[m] = true end
    if key then r.own_moves[key] = own end
  end
  return own[u32(move)] == true
end

--- The club moves of six slots `moves`: the moves that are not his own (`learned`, his learned list), each once.
function M.club_moves(moves, learned)
  local out = {}
  for i = 1, M.MOVE_SLOTS do
    local m = u32(moves[i] or 0)
    if m ~= 0 and not M.knows(learned, m) and not M.knows(out, m) then out[#out + 1] = m end
  end
  return out
end

--- True when a player may take a copy of a club move: `copy` = { copies = the club's copies (nil or below 0: not
--- counted, an unlimited move), others = the other players carrying it }; nil = not counted (his own move too).
function M.free_copy(copy)
  if copy == nil then return true end
  local copies = tonumber(copy.copies)
  if copies == nil or copies < 0 then return true end
  return (tonumber(copy.others) or 0) < copies
end

--- What the rows of a book entry that keep the moves of a mod that is not installed are named: `away_<slot>` (the move
--- of his slot) and `away_<eight hex digits>` (a learned move).
local AWAY = "away_"

--- Cleans a player's entry: a move `exists` refuses (its mod is not installed) leaves his slots and his learned moves and
--- waits in the entry's rows (AWAY); one that waits and exists again goes back to the learned moves, and to its slot while
--- that slot is empty. When `club_back` is true (a player who left the club) every club move leaves his slots too. Answers
--- how many moves were put away, how many came back, whether anything changed and the list of the moves that did not wait
--- in the entry before (the ones the user has not been told of).
function M.clean_slots(entry, club_back, exists)
  entry.rows = entry.rows or {}
  local rows, learned, moves, away, back, changed = entry.rows, {}, {}, 0, 0, false
  local new = {}
  local function put_away(name, m)
    if rows[name] ~= m then new[#new + 1] = m end
    rows[name], away, changed = m, away + 1, true
  end
  for _, m in ipairs(entry.learned) do
    if exists(m) then
      learned[#learned + 1] = m
    else
      put_away(string.format("%s%08X", AWAY, m), m)
    end
  end
  local slots = {}
  for name, m in pairs(rows) do
    local place = name:match("^" .. AWAY .. "(%x+)$")
    if place and exists(m) then
      rows[name], back, changed = nil, back + 1, true
      if #place == 1 then
        slots[tonumber(place)] = m
      elseif not M.knows(learned, m) then
        learned[#learned + 1] = m
      end
    end
  end
  for i = 1, M.MOVE_SLOTS do
    local m = u32(entry.moves[i] or 0)
    if m ~= 0 and not exists(m) then
      put_away(AWAY .. i, m)
      m = 0
    elseif m == 0 and slots[i] and not M.knows(entry.moves, slots[i]) then
      m = slots[i]
    end
    if m ~= 0 and club_back and not M.knows(learned, m) then m, changed = 0, true end
    moves[i] = m
  end
  entry.moves, entry.learned = moves, learned
  return away, back, changed, new
end

--- True when a board slot of `board` (1..6 moves, 7 Spirit row, 8 Mix row; 0 or nil = empty) other than `slot` holds `move` (0 never counts).
function M.on_other_slot(board, slot, move)
  move = u32(move or 0)
  if move == 0 then return false end
  for i = 1, M.MIX_SLOT do
    if i ~= slot and u32(board[i] or 0) == move then return true end
  end
  return false
end

--- Can `move` go on board slot `slot` (1..6 moves, 7 Spirit row, 8 Mix row) of saved player `hdl` of card `card` and level `level`, whose board `board` holds the eight slots and `copy` counts the club's copies of the move (M.free_copy; nil = not counted)? The one placement rule of the board (owner 2026-11-24): any move goes on any open move slot and any move of a row's kind on that row, never twice on one player. Answers ok, and the reason when not: "bad_slot", "locked" (the move slot is not open at his level), "type" (an aura on a move slot), "missing" (no such move: its mod is gone), "in_other_slot" (another slot of his holds it), "no_free_copy" (every copy of the club move is on other players), "create" (a picker create entry), "not_owner" (a premade miximax or mode change of another character), "off", "passive_limit", "talent_option_off". Nothing here walks other players: every reader answers from this player's own board.
function M.can_place(card, level, slot, move, board, hdl, copy)
  local r = M.rules()
  if not r then return false, "off" end
  move, board = u32(move), board or {}
  if slot >= 1 and slot <= M.MOVE_SLOTS then
    if not M.slot_open(card, slot, level, hdl) then return false, "locked" end
    if move == 0 then return true end
    if r.moves_refuse_auras and VRFW.auras.type(move) ~= nil then return false, "type" end
    if not M.exists(move) then return false, M.MISSING_REASON end
    if M.on_other_slot(board, slot, move) then return false, M.IN_OTHER_SLOT_REASON end
    if not M.free_copy(copy) then return false, M.NO_FREE_COPY_REASON end
    if M.option_off_for(move) then return false, M.OPTION_OFF_REASON end
    if M.over_passive_limit(board, slot, move) then return false, M.PASSIVE_LIMIT_REASON end
    return true
  elseif M.ROW_OF_SLOT[slot] then
    if move == 0 then return true end
    local stored, why = M.slots().AcceptsFor(M.ROW_OF_SLOT[slot], hdl, move)
    if not stored then return false, why end
    if M.on_other_slot(board, slot, stored) then return false, M.IN_OTHER_SLOT_REASON end
    if not M.free_copy(copy) then return false, M.NO_FREE_COPY_REASON end
    return true
  end
  return false, "bad_slot"
end

return M
