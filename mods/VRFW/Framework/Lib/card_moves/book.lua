--- Library: the per-slot book of the moves a mod keeps for the user's saved players: the six match moves, named extra rows and the learned moves, held in the game through VRFW.card_moves.

-- One book per save document of the calling mod (`slot<N>/<mod>/<name>`). Each player's entry is keyed by his handle and
-- belongs to the card he had when it was written: an entry whose card no longer matches is left out. The six match moves are
-- held by the card moves service (written into the game's list now and after every rebuild); the rows (an aura row, a mix
-- row …) and the learned moves live only in the book. Nothing is written while the active slot is slot 1 or the locked slot.

local M = {}

local u32 = VRFW.ids.unsigned

-- The entry version of an entry written without one: the version every book starts its entries at.
local FIRST_ENTRY_VERSION = 1
local POSITIONS = 6
local SAVED_KINDS = { [0] = true, [7] = true }
-- The reason VRFW.card_moves.hold gives while a match holds the player's list.
local IN_MATCH = "in_match"

local Book = {}
Book.__index = Book

local function is_saved(hdl)
  return hdl ~= 0 and SAVED_KINDS[math.floor(hdl / 4096) % 16] == true
end

--- VRFW.card_moves.book.saved_handle(handle): the saved player a handle stands for, the saved owner of a match copy and
--- otherwise the handle itself. Every read and write of a saved player's build goes through it, so an edit made on a
--- match copy (a screen opened from the pause or the half-time) lands on the player's own entry.
function M.saved_handle(hdl)
  hdl = u32(hdl)
  if hdl == 0 then return 0 end
  local ok, owner = pcall(VRFW.character.copy_owner, hdl)
  if ok and type(owner) == "number" and owner ~= 0 then return u32(owner) end
  return hdl
end
local saved_handle = M.saved_handle

-- the key of a player: his handle as eight hex digits
local function player_key(hdl)
  local v = u32(hdl)
  return string.format("%04X%04X", math.floor(v / 65536), v % 65536)
end

-- the ids of list `v` (at most `cap`), each as unsigned
local function id_list(v, cap)
  local out = {}
  for i, x in ipairs(type(v) == "table" and v or {}) do
    if cap and i > cap then break end
    out[#out + 1] = u32(x)
  end
  return out
end

-- the learned moves of list `v`: a 0 (a removed move a migration emptied) is no move and is left out
local function learned_list(v)
  local out = {}
  for _, m in ipairs(id_list(v)) do
    if m ~= 0 then out[#out + 1] = m end
  end
  return out
end

-- six positions, 0 for an empty one
local function six(v)
  local out = id_list(v, POSITIONS)
  for i = #out + 1, POSITIONS do out[i] = 0 end
  return out
end

-- The document of each book is held by the framework (VRFW.card_moves.store): read, kept aside across a load, written with
-- the game's save and walked at a load outside the script, which holds no decoded entry of its own (until 2026-12-11 the
-- whole book lived in the script: 41-148 ms single calls after a load and 5-10 MB of script memory on a save of
-- thousands of players).
local Store = VRFW.card_moves.store

-- The stored entry of saved player `hdl`, a new table each read (a change is stored with remember), or nil.
local function stored_entry(book, hdl)
  return Store.get(book.name, hdl)
end

-- Stores entry `e` (new or changed) of saved player `hdl`; the mod's changed rule follows it.
local function remember(book, hdl, e)
  Store.put(book.name, hdl, e)
  if book.changed_rule then book.changed_rule(hdl, e) end
end

-- The job that walks on over the saved players after a load the budget cut short (Book:walk_on), one per book.
local WALK_JOB = "card_moves.walk."

-- the slot the book may write to, or nil (slot 1 and the locked slot are never written)
local function writable_slot()
  local slot = VRFW.save.doc.slot()
  local ok, locked = pcall(VRFW.slots.locked)
  if slot == 1 or (ok and locked == slot) then return nil end
  return slot
end

-- the player's current card, or nil when the handle answers no saved record
local function card_of(hdl)
  local ok, r = pcall(VRFW.character.record, hdl)
  if ok and type(r) == "table" then return u32(r.param), tonumber(r.level) or 0 end
  return nil
end

--- VRFW.card_moves.book.open(name[, opts]): the book kept in the calling mod's save document `name`. opts.start(handle, card, level) answers the six moves of a saved player the book has no entry for and, optionally, the moves he has learned with them and the entry's rows ({ [name] = number }) (nil = no entry yet); every saved player gets his entry once after a load. opts.version (default 1) is the version of the mod's entry rules and opts.upgrade(handle, card, level, entry) brings an entry written under an older version up to it once (it changes entry.moves and entry.learned in place and answers true when it changed them). opts.changed(handle, entry) runs after every entry the book stores (a start, an upgrade, a change, a walk's change) and opts.read() after every decode of the document from the slot (a load that takes the kept document back runs neither), so a mod can keep what it derives from the entries in step with them. opts.log names the book in the log.
function M.open(name, opts)
  opts = opts or {}
  local self = setmetatable({ name = name, start = opts.start, upgrade_rule = opts.upgrade, changed_rule = opts.changed,
    read_rule = opts.read,
    version = math.max(math.floor(tonumber(opts.version) or FIRST_ENTRY_VERSION), FIRST_ENTRY_VERSION), tag = opts.log or name,
    read_count = 0, pending = true, waiting = {}, joined = {}, menu_since_rebuild = true, load_walked = false, after_reset = false,
    walk_job = WALK_JOB .. name }, Book)
  self.info, self.warn = VRFW.logger(self.tag)
  local function loaded()
    -- a walk of the slot read before belongs to it: the new slot's walk starts at its own load
    VRFW.job.cancel(self.walk_job)
    -- A document with no change since it was read or written is what the slot holds: it is kept aside, and the next read
    -- of the slot takes it back when the slot's text is still that one (Book:document), instead of decoding thousands
    -- of entries again. A document with changes not saved is dropped: the load gives the slot's saved book back.
    -- With no document read since the last load (a return to the title, then the apply's rebuild) the kept one stays:
    -- until 2026-12-03 that second load dropped it and the rebuild decoded the whole book again (`skill_board.lua on
    -- chara:moves_rebuilt took 82.2 ms … (script memory 8569 -> 15420 KB …)`, issues.log 2026-12-03 13:46:34).
    Store.forget(self.name)
    self.pending, self.pass, self.waiting, self.joined = true, nil, {}, {}
    VRFW.card_moves.release_all()
    return nil
  end
  -- A slot load whose save the game already holds (the boot's load) walks every saved player at once, unless the
  -- rebuild of that same load already walked them over the fresh book.
  VRFW.on("save:slot_load", function(ev)
    local after_load = ev ~= nil and ev.after_load == true
    -- the game holds the slot's players again once it applied the save
    if after_load then self.after_reset = false end
    if after_load and self.load_walked then
      self.load_walked = false
      return nil
    end
    self.load_walked = false
    loaded()
    if after_load then self:hold_at_load("slot load") end
    return nil
  end)
  -- The game rebuilt every saved player's list while it applied a save, which dropped every held list: every saved
  -- player gets his stored moves again in the same call, before any menu shows him. The first rebuild after a menu is a
  -- save's load: the book is read again for it, and the slot_load that follows keeps that walk instead of repeating it;
  -- a later rebuild before any menu (the game's post-load fix-ups) only holds the players not held yet.
  -- When the slot's book is the document kept from before the apply (the same slot loaded again, nothing changed since
  -- it was read or written), the game's service gives back in one call the lists it put aside at the apply, to each
  -- player who still has the card; the walk then only starts and holds the players left (a new player). Until 2026-11-25
  -- the walk held every saved player again from Lua at every apply (3608 players: 53 to 183 ms a load). The same holds
  -- when the book never dropped its document (a straight reset keeps the game and the book): the lists put aside at the
  -- apply came from that very document. Until 2026-12-03 only a document taken back from the kept one restored, so the
  -- straight reset walked all 3626 players from Lua (`skill board: slot 2: 0 player(s) started, 3626 list(s) held, 0
  -- refused, in 49 ms`, loader.log 2026-12-03 13:47:56).
  VRFW.on("chara:moves_rebuilt", function()
    self.after_reset = false
    if self.menu_since_rebuild then
      self.menu_since_rebuild = false
      loaded()
      self.load_walked = true
    end
    if writable_slot() then
      if self:document() ~= "read" then VRFW.card_moves.restore() end
    end
    self:hold_at_load("save apply")
    return nil
  end)
  -- The entries written during a match are held in the game once the match gives the players' lists back.
  VRFW.on("match:end", function()
    self:hold_waiting()
    return nil
  end)
  -- A reset that keeps the game loads the same players back: the held lists stay, and the rebuild of that load writes them again.
  -- Any other reset leaves the old save's records without their character objects until the next save is applied:
  -- every hold is refused then, so the menus before that apply (the title) walk nobody, and the apply's
  -- rebuild walks every player (until 2026-11-30 the title's menu walked all 3625 refused players, 29-47 ms:
  -- `skill_board.lua hook:menu:open:post took 46.8 ms`, loader.log 2026-11-30 00:57:21).
  VRFW.on("game:reset", function(ev)
    if ev.game_kept == 1 then
      -- the rebuild of the kept game keeps the book in memory as before
      self.menu_since_rebuild = false
      return nil
    end
    self.after_reset = true
    return loaded()
  end)
  VRFW.on("menu:open:post", function()
    self.menu_since_rebuild = true
    if next(self.waiting) ~= nil then self:hold_waiting() end
    self:hold_joined()
    if self.pending and not self.after_reset and not VRFW.job.running(self.walk_job) then self:hold_next() end
    return nil
  end)
  -- A player who joins during the session gets his entry at the next menu or save, not at the next load: a load that
  -- starts him changes his record, and a straight reset then refuses the game it kept and applies the save again.
  VRFW.on("chara:joined:post", function(ev)
    local hdl = VRFW.memory.read("u32", ev.args[1])   -- the call's out argument: the new handle, 0 when nobody joined
    if hdl ~= nil and is_saved(hdl) then self.joined[hdl] = true end
    return nil
  end)
  -- A match is requested before the walk after a load ended: every player of the party's squads (the match's own team
  -- set and the user's other squads it may play against) gets his stored moves at once, before the match reads them.
  VRFW.on("match:start_request", function()
    if not self.pending then return nil end
    local held, refused = self:hold_players(VRFW.squads.every_member())
    if #refused > 0 then
      local list = {}
      for _, hdl in ipairs(refused) do list[#list + 1] = player_key(hdl) end
      self.warn(string.format("match requested: %d squad player(s) held, %d refused (%s)", held, #refused, table.concat(list, ", ")))
    elseif held > 0 then
      self.info(string.format("match requested: %d squad player(s) held before the walk reached them", held))
    end
    return nil
  end)
  -- the changes since the last save go into the slot with the game's own save
  VRFW.on("save:before", function()
    self:hold_joined()
    if Store.dirty(self.name) then self:flush() end
    return nil
  end)
  return self
end

-- Opens the document of the active slot (read on first use and after a slot change; a document kept aside at the last
-- load is taken back while the slot's text is the same, without decoding it again): answers how it was found ("kept",
-- "reused" or "read"). A fresh decode runs opts.read.
function Book:document()
  local how, reads, problem = Store.document(self.name)
  -- a problem is said once: the book is asked for every player, a repeat would be a line per player per frame
  if problem and problem ~= self.said then self.warn(problem) end
  self.said = problem
  if reads ~= self.read_count then
    self.read_count = reads
    if self.read_rule then self.read_rule() end
  end
  return how
end

-- marks the document changed: it is written with the game's save (save:before), never inside a menu or command handler,
-- where a book of thousands of players used up the script's CPU budget (2026-11-17); true, or false and the reason
function Book:save()
  if not writable_slot() then
    -- the document may differ from the slot's text now: it is never taken back at a load
    Store.mark(self.name)
    return false, "slot"
  end
  self:document()
  return Store.mark(self.name)
end

--- Writes the changed document into the active slot: true, or false and the reason. The book runs it at the game's save;
--- a mod whose own `save:before` handler changes entries calls it after them, as the book's handler ran first.
function Book:flush()
  local ok, why, where = Store.flush(self.name)
  if ok then return true end
  if why == "write" then
    self.warn(string.format("slot %d: %s not written (%s)", VRFW.save.doc.slot(), self.name, tostring(where)))
  end
  return false, why
end

-- The upgrade of opts.upgrade, run once on entry `e` (player `hdl` of level `level`) written under an older entry
-- version: the entry takes the book's version and goes into the slot with the game's next save. Answers true when the
-- upgrade changed its moves. An upgrade that fails leaves the entry at its version, to be tried again at its next read.
local function upgrade(book, hdl, e, level)
  if e.version >= book.version or not writable_slot() then return false end
  local changed = false
  if book.upgrade_rule then
    local ok, result = pcall(book.upgrade_rule, hdl, e.card, level, e)
    if not ok then
      book.warn(string.format("player %s: entry upgrade to version %d failed (%s)", player_key(hdl), book.version, tostring(result)))
      return false
    end
    changed = result == true
  end
  e.moves, e.learned, e.version = six(e.moves), learned_list(e.learned), book.version
  book:document()
  remember(book, hdl, e)
  book:save()
  return changed
end

--- The stamp `name` of the active slot's document (a text the mod stored with Book:set_stamp), nil when it has none.
function Book:stamp(name)
  self:document()
  return Store.stamp(self.name, name)
end

--- Stores text `value` as the stamp `name` of the active slot's document (what a mod derived from every entry, such as
--- the move set its entries were last cleaned under); a new value marks the document changed, written with the game's
--- next save. Answers true when the value is stored (false on a slot the book does not write).
function Book:set_stamp(name, value)
  if not writable_slot() then return false end
  self:document()
  if not Store.set_stamp(self.name, name, value) then return true end
  return self:save()
end

-- The moves saved player `hdl` has now in the game: the book's one read of the game's list (rule card_list_reads).
local function game_list(hdl)
  return VRFW.card_moves.list(hdl) or {}
end

--- The six moves the game itself gives saved player `hdl` (0 = empty), for the start of a player the book never held: a
--- save made without the mod keeps there the moves the player placed. nil once the book holds an entry of his, also one of
--- the card he had before: the game's list is then the one the book wrote.
function Book:game_moves(hdl)
  hdl = saved_handle(hdl)
  self:document()
  if stored_entry(self, hdl) ~= nil then return nil end
  return game_list(hdl)
end

--- True when `hdl` is the handle of one of the user's saved players (the players a book keeps entries for).
function Book:saved(hdl)
  return is_saved(u32(hdl))
end

--- The entry of saved player `hdl` ({ card, moves = {6}, rows = { name = move }, learned = { … }, version, board, set }), or nil; `board` and `set` are the mod's: the ability board and its moves the entry follows, for a player whose learn list is his board's (VRFW.learn.learnset_of). An entry written under an older entry version is upgraded first (opts.upgrade) and its moves held again.
function Book:entry(hdl)
  hdl = saved_handle(hdl)
  self:document()
  local e = stored_entry(self, hdl)
  if not e then return nil end
  local card, level = card_of(hdl)
  if card ~= nil and card ~= e.card then return nil end
  if card ~= nil and upgrade(self, hdl, e, level) then VRFW.card_moves.hold(hdl, e.moves) end
  return e
end

--- The entries of the players `handles` (a list), in the same order, each as Book:entry gives it, and the saved players'
--- { [handle] = { card, level } } read for it: one read of the saved players for the whole list, never a record read
--- per player (a bank of thousands asked at once: the miximax partner list). A handle that is not a saved player's (a
--- match copy) stands for its saved owner, as in Book:entry. out[i] is false for a player without an entry.
function Book:entries_of(handles)
  local ok, columns = pcall(VRFW.character.saved_columns, { "handle", "param", "level" })
  local present = {}
  if ok and type(columns) == "table" and type(columns.handle) == "table" then
    for i, h in ipairs(columns.handle) do
      present[u32(h)] = { u32(columns.param[i]), tonumber(columns.level[i]) or 0 }
    end
  end
  self:document()
  local hdls = {}
  for i, handle in ipairs(handles) do
    local hdl = u32(handle)
    hdls[i] = is_saved(hdl) and hdl or saved_handle(hdl)
  end
  local entries, out = Store.get_many(self.name, hdls), {}
  for i, hdl in ipairs(hdls) do
    local e = entries[i] or nil
    local p = present[hdl]
    if e and p and p[1] ~= e.card then e = nil end
    if e and p and upgrade(self, hdl, e, p[2]) then VRFW.card_moves.hold(hdl, e.moves) end
    out[i] = e or false
  end
  return out, present
end

-- true while the game holds no saved player (its data is wiped between a reset and the load that follows)
local function game_wiped()
  local ok, columns = pcall(VRFW.character.saved_columns, { "handle" })
  return not ok or type(columns) ~= "table" or #columns.handle == 0
end

-- A new entry of card `card` for saved player `hdl` of level `level`: his start moves and the moves learned with them
-- (opts.start), else the moves he has now in the game; nil when opts.start gives him none yet. A start rule takes
-- the moves of the game's list, if it wants them, from Book:game_moves.
local function start_entry(book, hdl, card, level)
  local moves, learned, rows
  if book.start then
    moves, learned, rows = book.start(hdl, card, level)
    if moves == nil then return nil end
  else
    moves = game_list(hdl)
  end
  return { card = card, moves = six(moves), rows = rows or {}, learned = learned_list(learned), version = book.version }
end

-- Holds `moves` for saved player `hdl` now; while a match holds his list (the hold is refused with IN_MATCH) the
-- entry is still written and the player waits for the match end, when Book:hold_waiting holds his entry: true, or false
-- and the reason.
local function hold_or_wait(book, hdl, moves)
  local ok, reason = VRFW.card_moves.hold(hdl, moves)
  if ok then
    book.waiting[hdl] = nil
    return true
  end
  if reason ~= IN_MATCH then return false, reason end
  book.waiting[hdl] = true
  return true
end

--- Holds the entries written while a match held the players' lists (Book:set_moves during a match): run at the match end
--- and at the next menu opened; a player whose list a match still holds keeps waiting. Answers how many are held.
function Book:hold_waiting()
  local held = 0
  for hdl in pairs(self.waiting) do
    local e = self:entry(hdl)
    if e == nil then
      self.waiting[hdl] = nil
    else
      local ok, reason = VRFW.card_moves.hold(hdl, e.moves)
      if ok then
        self.waiting[hdl], held = nil, held + 1
      elseif reason ~= IN_MATCH then
        self.waiting[hdl] = nil
        self.warn(string.format("player %s: moves chosen in the match not held (%s)", player_key(hdl), tostring(reason)))
      end
    end
  end
  if held > 0 then self.info(string.format("%d player(s) given the moves chosen in the match", held)) end
  return held
end

--- The entry of saved player `hdl`; when the book has none, it is made for his current card from his start moves (opts.start, else the moves he has now in the game), held and written. Answers the entry, or nil and the reason ("no_start" while opts.start gives him none yet).
function Book:ensure(hdl)
  hdl = saved_handle(hdl)
  local e = self:entry(hdl)
  if e then return e end
  if not writable_slot() then return nil, "slot" end
  local card, level = card_of(hdl)
  if not card then return nil, "no_record" end
  e = start_entry(self, hdl, card, level)
  if not e then return nil, "no_start" end
  local ok, reason = hold_or_wait(self, hdl, e.moves)
  if not ok then return nil, reason end
  self:document()
  remember(self, hdl, e)
  local saved, why = self:save()
  if not saved then return nil, why end
  return e
end

--- Sets the six match moves of `hdl` (a list, 0 = empty), adds the moves of `learned` (optional) to his learned moves, holds the six in the game and writes the book: true, or false and the reason (nothing changes when the moves cannot be held). During a match the entry is written at once and the six are held when the match ends. `entry` (optional) is his entry as Book:entry gave it with other fields changed in place (board, set): they are stored with the moves (each read is a new table).
function Book:set_moves(hdl, moves, learned, entry)
  hdl = saved_handle(hdl)
  local e, why = entry, nil
  if e == nil then e, why = self:ensure(hdl) end
  if not e then return false, why end
  local wanted = six(moves)
  local ok, reason = hold_or_wait(self, hdl, wanted)
  if not ok then return false, reason end
  e.moves = wanted
  for _, move in ipairs(id_list(learned)) do
    local known = false
    for _, m in ipairs(e.learned) do
      if m == move then known = true end
    end
    if move ~= 0 and not known then e.learned[#e.learned + 1] = move end
  end
  self:document()
  remember(self, hdl, e)
  return self:save()
end

--- Stores entry `e` of `hdl` as Book:entry gave it, changed in place (each read is a new table, so a change is kept only once stored), and writes the book: true, or false and the reason.
function Book:put(hdl, e)
  hdl = saved_handle(hdl)
  if not writable_slot() then return false, "slot" end
  self:document()
  e.moves, e.learned = six(e.moves), learned_list(e.learned)
  remember(self, hdl, e)
  return self:save()
end

--- Sets row `row` (a name: "aura", "mix" …) of `hdl` to `move` (0 = empty) and writes the book: true, or false and the reason.
function Book:set_row(hdl, row, move)
  hdl = saved_handle(hdl)
  if type(row) ~= "string" or row == "" then return false, "bad_row" end
  local e, why = self:ensure(hdl)
  if not e then return false, why end
  move = u32(move)
  e.rows[row] = move ~= 0 and move or nil
  self:document()
  remember(self, hdl, e)
  return self:save()
end

--- Adds `move` to the learned moves of `hdl` and writes the book: true (also when he knew it), or false and the reason.
function Book:learn(hdl, move)
  hdl, move = saved_handle(hdl), u32(move)
  if move == 0 then return false, "bad_move" end
  local e, why = self:ensure(hdl)
  if not e then return false, why end
  for _, m in ipairs(e.learned) do
    if m == move then return true end
  end
  e.learned[#e.learned + 1] = move
  self:document()
  remember(self, hdl, e)
  return self:save()
end

--- Takes `move` out of the learned moves of `hdl` and writes the book: true when he knew it, or false and the reason.
function Book:forget(hdl, move)
  hdl, move = saved_handle(hdl), u32(move)
  if not writable_slot() then return false, "slot" end
  local e = self:entry(hdl)
  if not e then return false, "unknown" end
  for i, m in ipairs(e.learned) do
    if m == move then
      table.remove(e.learned, i)
      self:document()
  remember(self, hdl, e)
      return self:save()
    end
  end
  return false, "unknown"
end

-- A menu-open call of the book walks saved players while more than this share of the call's CPU budget (scripts.toml
-- `budget`, VRFW.budget_left) is left; the rest is kept for the write that ends the walk and the script's other work. A
-- fixed count per call used the budget up on the owner's save (2026-11-17): a player's cost depends on his learn list
-- and on what holding his moves runs.
local BUDGET_KEPT_SHARE = 0.5
--- The share of a call's CPU budget a walk over the saved players keeps for the rest of the call (other walks of saved players use it too).
M.BUDGET_KEPT_SHARE = BUDGET_KEPT_SHARE
-- The walk at a load (Book:hold_at_load) keeps only this share of its call's budget, for its log line and the save mark.
local LOAD_BUDGET_KEPT_SHARE = 0.05

-- The one piece that puts a saved player's stored moves on him: his entry (started from opts.start when he has none or
-- it is another card's) is upgraded and held. `card` and `level` are a reading of his record; a card that differs from
-- the entry's is read again from the live record, so an entry is never replaced from an old reading. Answers "held",
-- "started" (a new entry, held), "refused" (the hold was refused), or nil (no saved player, no record or no entry).
-- The entry of saved player `hdl` ready to be held (started first when he has none) and whether it was started; nil
-- when he has none to hold. Book:hold_next holds a whole stretch of them in one VRFW.card_moves.hold_many call.
local function entry_to_hold(book, hdl, card, level)
  if not is_saved(hdl) then return nil end
  local e = stored_entry(book, hdl)
  if card == nil or (e and e.card ~= card) then
    card, level = card_of(hdl)
  end
  if card == nil then return nil end
  local started = false
  if (not e or e.card ~= card) and book.start then
    local new = start_entry(book, hdl, card, level)
    if new then
      e, started = new, true
      remember(book, hdl, e)
    end
  end
  if not e or e.card ~= card then return nil end
  upgrade(book, hdl, e, level)
  return e, started
end

local function bring_in(book, hdl, card, level)
  local e, started = entry_to_hold(book, hdl, card, level)
  if not e then return nil end
  if not VRFW.card_moves.hold(hdl, e.moves) then return "refused" end
  return started and "started" or "held"
end

--- Holds the stored moves of saved player `hdl` now (his entry started first when he has none): true when they are held.
--- The same piece as the walk's, for one player whose list the game rebuilt before the walk reached him.
function Book:hold(hdl)
  if not writable_slot() then return false end
  self:document()
  local result = bring_in(self, saved_handle(hdl), nil, nil)
  if result == "started" then self:save() end
  return result == "held" or result == "started"
end

--- Holds the stored moves of the players who joined since the last call, their entries started first (Book:hold); one
--- whose list a match holds waits for the next call.
function Book:hold_joined()
  if next(self.joined) == nil or not writable_slot() then return end
  self:document()
  local changed = false
  for hdl in pairs(self.joined) do
    local result = bring_in(self, hdl, nil, nil)
    if result ~= "refused" then self.joined[hdl] = nil end
    -- a refused hold may have started the entry
    changed = changed or result == "started" or result == "refused"
  end
  if changed then self:save() end
end

--- Holds the stored moves of every player of `handles` that is not held yet (Book:hold): held, refused (handles).
function Book:hold_players(handles)
  local held, refused = 0, {}
  for _, h in ipairs(type(handles) == "table" and handles or {}) do
    local hdl = u32(h)
    if is_saved(hdl) and not VRFW.card_moves.is_held(hdl) then
      if self:hold(hdl) then held = held + 1 elseif card_of(hdl) ~= nil then refused[#refused + 1] = hdl end
    end
  end
  return held, refused
end

--- How many times the book decoded its document from the slot since it was opened (a load that takes back the document it kept does not count): a reader that derives work from the stored entries (a sweep) repeats it only when this changes.
function Book:reads()
  return self.read_count
end

--- True when the active slot is one the book writes (never slot 1 or the locked slot).
function Book:writable()
  return writable_slot() ~= nil
end

--- VRFW.card_moves.book.present(): { [handle] = card } of every saved player now (one read), nil while the game holds
--- none (a wiped game).
local function present_cards()
  local ok, columns = pcall(VRFW.character.saved_columns, { "handle", "param" })
  if not ok or type(columns) ~= "table" or type(columns.handle) ~= "table" or #columns.handle == 0 then return nil end
  local out = {}
  for i, h in ipairs(columns.handle) do out[u32(h)] = u32(columns.param[i]) end
  return out
end

M.present = present_cards

--- Calls visit(handle, entry, here) once for every stored entry of the active slot, `here` true when a saved player with that handle has the entry's card now (one read of the saved players per walk, never one per entry). With opts.absent only the entries whose player is not here are visited, and the others are not even read from the document. visit may change entry.moves and entry.learned in place and answer true (only on a writable slot, Book:writable): the entry is then written with the game's next save and held again when its player is here. Answers how many entries changed, or nil while the game holds no saved player (nothing is visited).
function Book:walk(visit, opts)
  local present = present_cards()
  if not present then return nil end
  local writable = writable_slot() ~= nil
  self:document()
  -- every stored entry's handle and card, so an entry of a player who is here is not even read with opts.absent
  local hdls, cards = Store.handles(self.name)
  local absent_only = opts ~= nil and opts.absent == true
  local changed = 0
  for i, hdl in ipairs(hdls) do
    local skip = absent_only and present[hdl] ~= nil and present[hdl] == cards[i]
    local e = not skip and stored_entry(self, hdl) or nil
    if e then
      local here = present[hdl] == e.card
      if visit(hdl, e, here) == true and writable then
        e.moves, e.learned = six(e.moves), learned_list(e.learned)
        remember(self, hdl, e)
        changed = changed + 1
        if here then hold_or_wait(self, hdl, e.moves) end
      end
    end
  end
  if changed > 0 then self:save() end
  return changed
end

--- Gives the next saved players without an entry (as many as the call's CPU budget allows, keeping `kept_share` of it, default
--- BUDGET_KEPT_SHARE) their start moves (opts.start) and holds their entries' moves in the game; a player whose list is held
--- already is passed over. The walk over the saved players started after a load goes on at the next menu opened. Answers
--- how many are held.
function Book:hold_next(kept_share, spent)
  if not writable_slot() then
    self.pending, self.pass = false, nil
    return 0
  end
  local walk = self.pass
  if walk == nil then
    -- every saved player whose entry is ready (his card, the book's entry version) is held at once by the framework
    -- (VRFW.card_moves.store.hold_ready); the walk below gives the book's rules only the players left (no entry,
    -- another card, an older entry version): until 2026-12-11 the script walked and held every saved player itself
    local began = VRFW.now_ms()
    local saved, held, refused, left = Store.hold_ready(self.name, self.version)
    -- a menu opened while the game is wiped walks nobody: a walk read on a wiped game (no saved player, the title before
    -- the save is applied) is read again at the next menu
    if saved == 0 then return 0 end
    walk = { columns = left, total = saved, next = 1, started = 0, saved = 0, held = held, failed = refused, began = began }
    self.pass = walk
  end
  local columns = walk.columns
  -- any other walk goes on once the players are back
  if walk.next <= #columns.handle and not card_of(u32(columns.handle[walk.next])) and game_wiped() then return 0 end
  self:document()
  local kept = VRFW.budget_left() * (kept_share or BUDGET_KEPT_SHARE)
  local held, n, count = 0, walk.next, #columns.handle
  -- the players of this stretch are held in one call (until 2026-12-05 one VRFW.card_moves.hold call each: 3626 at the
  -- first load of a session, `skill_board.lua on chara:moves_rebuilt took 46.8 ms`, loader.log 02:58:28)
  local hdls, lists, started = {}, {}, {}
  -- One player at least is walked per call, so the walk always goes on; a job's walk ends its stretch when `spent` says so.
  while n <= count and (n == walk.next or (spent ~= nil and not spent()) or (spent == nil and VRFW.budget_left() > kept)) do
    local hdl = u32(columns.handle[n])
    if not VRFW.card_moves.is_held(hdl) then
      local e, new = entry_to_hold(self, hdl, u32(columns.param[n]), tonumber(columns.level[n]) or 0)
      if e then
        hdls[#hdls + 1], lists[#lists + 1], started[#hdls + 1] = hdl, e.moves, new
      end
    end
    n = n + 1
  end
  if #hdls > 0 then
    local ok, count_held, refused = pcall(VRFW.card_moves.hold_many, hdls, lists)
    if not ok or type(refused) ~= "table" then
      self.warn("the walk's players not held (" .. tostring(count_held) .. ")")
      refused = {}
      for i = 1, #hdls do refused[i] = "error" end
    end
    for i = 1, #hdls do
      if refused[i] then
        walk.failed = walk.failed + 1
      else
        held = held + 1
        if started[i] then walk.started = walk.started + 1 end
      end
    end
  end
  -- the players started so far go into the slot with the game's next save, even when the walk ends later
  if walk.started > walk.saved then
    self:save()
    walk.saved = walk.started
  end
  walk.held, walk.next = walk.held + held, n
  if walk.next > #columns.handle then
    self.pending, self.pass = false, nil
    -- a walk that found every list held already (the second call of a load) has nothing to say
    if walk.held + walk.failed == 0 then return held end
    self.info(string.format("slot %d: %d player(s) started, %d list(s) held, %d refused, in %d ms", VRFW.save.doc.slot(), walk.started,
      walk.held, walk.failed, math.floor(VRFW.now_ms() - walk.began)))
  end
  return held
end

--- Walks every saved player in one call at a load (`when` names it in the log), keeping only LOAD_BUDGET_KEPT_SHARE of the
--- call's budget: the walk's end line says how many players were started and in how many ms. A walk the budget cuts short
--- goes on as a job, a stretch per game frame (Book:walk_on). Answers how many are held.
function Book:hold_at_load(when)
  self.pending, self.pass = true, nil
  local held = self:hold_next(LOAD_BUDGET_KEPT_SHARE)
  local walk = self.pass
  if self.pending and walk ~= nil and walk.next > 1 then
    self.info(string.format("%s: %d of %d saved player(s) walked in %d ms; the rest walk on over the next frames",
      when, walk.total - #walk.columns.handle + walk.next - 1, walk.total, math.floor(VRFW.now_ms() - walk.began)))
    self:walk_on()
  end
  return held
end

--- Goes on with the walk over the saved players as a job: each game frame holds a stretch of them until the job's slice
--- is spent, so a save of thousands of players is never cut to wait for the next menus (until 2026-12-10 the rest waited
--- for menus to open: `the CPU budget stopped the walk after 1028 of 4121 saved player(s) in 632 ms`, owner log). A
--- stretch that walks nobody (the game wiped by a return to the title) ends the job; the next menu goes on from there.
function Book:walk_on()
  if not self.pending or VRFW.job.running(self.walk_job) then return end
  VRFW.job.start(self.walk_job, function()
    while self.pending and not self.after_reset do
      local walk = self.pass
      local from = walk and walk.next
      self:hold_next(nil, VRFW.job.spent)
      if self.pending and (self.pass == nil or self.pass ~= walk or self.pass.next == from) then return end
      VRFW.job.step()
    end
  end)
end

--- Walks every saved player at once (Book:hold_next until the walk ends); answers how many are held.
function Book:hold_all()
  self.pending, self.pass = true, nil
  local held = 0
  while self.pending do held = held + self:hold_next() end
  return held
end

return M
