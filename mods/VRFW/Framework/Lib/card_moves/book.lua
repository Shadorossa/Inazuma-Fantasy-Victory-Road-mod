--- Library: the per-slot book of the moves a mod keeps for the user's saved players: the six match moves, named extra rows and the learned moves, held in the game through VRFW.card_moves.

-- One book per save document of the calling mod (`slot<N>/<mod>/<name>`). Each player's entry is keyed by his handle and
-- belongs to the card he had when it was written: an entry whose card no longer matches is left out. The six match moves are
-- held by the card moves service (written into the game's list now and after every rebuild); the rows (an aura row, a mix
-- row …) and the learned moves live only in the book. Nothing is written while the active slot is slot 1 or the locked slot.

local M = {}

local J = VRFW.json
local u32 = VRFW.ids.unsigned

local FILE_VERSION = 1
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

local function read_entry(e)
  if type(e) ~= "table" then return nil end
  local rows = {}
  for name, move in pairs(type(e.rows) == "table" and e.rows or {}) do
    if type(name) == "string" then rows[name] = u32(move) end
  end
  return { card = u32(e.card), moves = six(e.moves), rows = rows, learned = learned_list(e.learned),
    version = math.max(math.floor(tonumber(e.version) or FIRST_ENTRY_VERSION), FIRST_ENTRY_VERSION),
    board = e.board ~= nil and u32(e.board) or nil, set = e.set ~= nil and learned_list(e.set) or nil }
end

-- An entry's JSON text, kept per player so writing the book never encodes the players nobody changed: a book of
-- thousands of players written from one handler call would use up the script's CPU budget.
local function entry_text(e)
  local version = e.version ~= FIRST_ENTRY_VERSION and e.version or nil
  return J.raw(J.encode({ card = e.card, moves = e.moves, rows = e.rows, learned = e.learned, version = version, board = e.board, set = e.set }))
end

-- The entry of key `key`: read from the document's decoded JSON the first time it is asked for, which leaves the
-- decoded JSON then (the document holds each entry once: until 2026-11-25 both stayed, about 3 MB more on a 3600-player
-- book, over the script's memory limit at the save). The write gives every entry without a text its text (Book:flush),
-- so it keeps every entry that was only read. Until 2026-11-24 the write kept only the entries changed since the load:
-- the load walk reads every saved player, so one change (a move set on the board, a new player started) wrote a book of
-- that one player and the next load started every other player again from his start moves (owner bug 2026-11-24: a
-- move set on the board was gone after a quit and a reload).
local function stored_entry(f, key)
  local e = f.players[key]
  if e ~= nil then return e end
  local decoded = f.decoded[key]
  if decoded == nil then return nil end
  e = read_entry(decoded)
  if e == nil then
    -- an unreadable entry is left out of the next write
    f.decoded[key], f.texts[key] = nil, nil
    return nil
  end
  f.players[key], f.decoded[key] = e, nil
  return e
end

-- Puts entry `e` (new or changed) under `key` and encodes its text now.
local function remember(f, key, e)
  f.players[key], f.decoded[key], f.texts[key] = e, nil, entry_text(e)
  if f.changed then f.changed(u32(tonumber(key, 16) or 0), e) end
end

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

--- VRFW.card_moves.book.open(name[, opts]): the book kept in the calling mod's save document `name`. opts.start(handle, card, level) answers the six moves of a saved player the book has no entry for and, optionally, the moves he has learned with them (nil = no entry yet); every saved player gets his entry once after a load. opts.version (default 1) is the version of the mod's entry rules and opts.upgrade(handle, card, level, entry) brings an entry written under an older version up to it once (it changes entry.moves and entry.learned in place and answers true when it changed them). opts.changed(handle, entry) runs after every entry the book stores (a start, an upgrade, a change, a walk's change) and opts.read() after every decode of the document from the slot (a load that takes the kept document back runs neither), so a mod can keep what it derives from the entries in step with them. opts.log names the book in the log.
function M.open(name, opts)
  opts = opts or {}
  local self = setmetatable({ name = name, start = opts.start, upgrade_rule = opts.upgrade, changed_rule = opts.changed,
    read_rule = opts.read,
    version = math.max(math.floor(tonumber(opts.version) or FIRST_ENTRY_VERSION), FIRST_ENTRY_VERSION), tag = opts.log or name,
    slot = nil, file = nil, print = nil, kept = nil, read_count = 0, pending = true, waiting = {}, menu_since_rebuild = true, load_walked = false, after_reset = false }, Book)
  self.info, self.warn = VRFW.logger(self.tag)
  local function loaded()
    -- A document with no change since it was read or written is what the slot holds: it is kept aside, and the next read
    -- of the slot takes it back when the slot's text is still that one (Book:document), instead of decoding thousands
    -- of entries again. A document with changes not saved is dropped: the load gives the slot's saved book back.
    -- With no document read since the last load (a return to the title, then the apply's rebuild) the kept one stays:
    -- until 2026-12-03 that second load dropped it and the rebuild decoded the whole book again (`skill_board.lua on
    -- chara:moves_rebuilt took 82.2 ms … (script memory 8569 -> 15420 KB …)`, issues.log 2026-12-03 13:46:34).
    if self.file then
      self.kept = nil
      if not self.dirty and self.print then
        self.kept = { file = self.file, slot = self.slot, size = self.print.size, crc = self.print.crc }
      end
    end
    self.slot, self.file, self.print, self.pending, self.pass, self.dirty, self.waiting = nil, nil, nil, true, nil, false, {}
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
      local before = self.file
      local f = self:document()
      if self.reused or (before ~= nil and f == before) then VRFW.card_moves.restore() end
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
    if self.pending and not self.after_reset then self:hold_next() end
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
    if self.dirty then self:flush() end
    return nil
  end)
  return self
end

-- the document of the active slot, read on first use and after a slot change
function Book:document()
  local slot = VRFW.save.doc.slot()
  if self.file and self.slot == slot then return self.file end
  local kept = self.kept
  -- a read of another slot (slot 1 at the title) leaves the kept document for its own slot's next read
  if kept and kept.slot == slot then self.kept = nil end
  -- the kept document is taken back when the slot's text has its fingerprint: the text itself is read only when it
  -- differs (until 2026-11-30 every take-back read the whole document into the script and hashed it there: part of
  -- `skill_board.lua on chara:moves_rebuilt took 40.1 ms`, loader.log 2026-11-30 00:57:22)
  if kept and kept.slot == slot then
    local now = VRFW.save.doc.print(self.name, slot)
    if now and now.size == kept.size and now.crc == kept.crc then
      self.slot, self.file, self.print, self.reused = slot, kept.file, now, true
      return kept.file
    end
  end
  local text, why = VRFW.save.doc.read_text(self.name, slot)
  self.read_count, self.reused = self.read_count + 1, false
  -- players: the entries read so far; decoded: the decoded JSON of the others; texts: each entry's JSON text
  local f = { version = FILE_VERSION, players = {}, decoded = {}, texts = {}, stamps = {}, changed = self.changed_rule }
  if why then
    self.warn(string.format("slot %d: %s unreadable (%s): the book starts empty", slot, self.name, tostring(why)))
  elseif text then
    local j, bad = J.decode(text)
    if type(j) ~= "table" then
      self.warn(string.format("slot %d: %s is not JSON (%s): the book starts empty", slot, self.name, tostring(bad)))
    else
      for key, e in pairs(type(j.players) == "table" and j.players or {}) do
        if type(key) == "string" and type(e) == "table" then f.decoded[key] = e end
      end
      for name, value in pairs(type(j.stamps) == "table" and j.stamps or {}) do
        if type(name) == "string" and type(value) == "string" then f.stamps[name] = value end
      end
      -- the fingerprint of the slot's text this document holds, until it is changed
      self.print = { size = #text, crc = VRFW.crc32(text) }
    end
  end
  self.slot, self.file = slot, f
  if self.read_rule then self.read_rule() end
  return f
end

-- marks the document changed: it is written with the game's save (save:before), never inside a menu or command handler,
-- where a book of thousands of players used up the script's CPU budget (2026-11-17); true, or false and the reason
function Book:save()
  if not writable_slot() then
    -- the document may differ from the slot's text now: it is never taken back at a load
    self.print = nil
    return false, "slot"
  end
  self:document()
  self.dirty = true
  return true
end

-- writes the changed document into the active slot; true, or false and the reason
function Book:flush()
  local slot = writable_slot()
  if not slot or not self.dirty then return false, "slot" end
  local f = self:document()
  for k, decoded in pairs(f.decoded) do
    if not f.texts[k] then f.texts[k] = J.raw(J.encode(decoded)) end
  end
  for k, e in pairs(f.players) do
    if not f.texts[k] then f.texts[k] = entry_text(e) end
  end
  local keys = {}
  for k in pairs(f.texts) do keys[#keys + 1] = k end
  table.sort(keys)
  local players = {}
  for _, k in ipairs(keys) do players[#players + 1] = { k, f.texts[k] } end
  local fields = { { "version", FILE_VERSION } }
  local names = {}
  for name in pairs(f.stamps) do names[#names + 1] = name end
  if #names > 0 then
    table.sort(names)
    local stamps = {}
    for _, name in ipairs(names) do stamps[#stamps + 1] = { name, f.stamps[name] } end
    fields[#fields + 1] = { "stamps", J.object(stamps) }
  end
  fields[#fields + 1] = { "players", J.object(players) }
  local text, why = J.encode_described(J.object(fields))
  if not text then return false, tostring(why) end
  local ok, where = VRFW.save.doc.write_text(self.name, text, slot)
  if not ok then
    self.warn(string.format("slot %d: %s not written (%s)", slot, self.name, tostring(where)))
    return false, "write"
  end
  self.dirty, self.print = false, { size = #text, crc = VRFW.crc32(text) }
  return true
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
  remember(book:document(), player_key(hdl), e)
  book:save()
  return changed
end

--- The stamp `name` of the active slot's document (a text the mod stored with Book:set_stamp), nil when it has none.
function Book:stamp(name)
  return self:document().stamps[name]
end

--- Stores text `value` as the stamp `name` of the active slot's document (what a mod derived from every entry, such as
--- the move set its entries were last cleaned under); a new value marks the document changed, written with the game's
--- next save. Answers true when the value is stored (false on a slot the book does not write).
function Book:set_stamp(name, value)
  if not writable_slot() then return false end
  local f = self:document()
  if f.stamps[name] == value then return true end
  f.stamps[name] = value
  return self:save()
end

--- True when `hdl` is the handle of one of the user's saved players (the players a book keeps entries for).
function Book:saved(hdl)
  return is_saved(u32(hdl))
end

--- The entry of saved player `hdl` ({ card, moves = {6}, rows = { name = move }, learned = { … }, version, board, set }), or nil; `board` and `set` are the mod's: the ability board and its moves the entry follows, for a player whose learn list is his board's (VRFW.learn.learnset_of). An entry written under an older entry version is upgraded first (opts.upgrade) and its moves held again.
function Book:entry(hdl)
  hdl = saved_handle(hdl)
  local e = stored_entry(self:document(), player_key(hdl))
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
  local f, out = self:document(), {}
  for i, handle in ipairs(handles) do
    local hdl = u32(handle)
    if not is_saved(hdl) then hdl = saved_handle(hdl) end
    local e = stored_entry(f, player_key(hdl))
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
-- (opts.start), else the moves he has now in the game; nil when opts.start gives him none yet. A book with a start rule
-- never reads the game's list: that list is his card's own, which the mod's rule replaces.
local function start_entry(book, hdl, card, level)
  local moves, learned
  if book.start then
    moves, learned = book.start(hdl, card, level)
    if moves == nil then return nil end
  else
    moves = VRFW.card_moves.list(hdl) or {}
  end
  return { card = card, moves = six(moves), rows = {}, learned = learned_list(learned), version = book.version }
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
  remember(self:document(), player_key(hdl), e)
  local saved, why = self:save()
  if not saved then return nil, why end
  return e
end

--- Sets the six match moves of `hdl` (a list, 0 = empty), adds the moves of `learned` (optional) to his learned moves, holds the six in the game and writes the book: true, or false and the reason (nothing changes when the moves cannot be held). During a match the entry is written at once and the six are held when the match ends.
function Book:set_moves(hdl, moves, learned)
  hdl = saved_handle(hdl)
  local e, why = self:ensure(hdl)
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
  remember(self:document(), player_key(hdl), e)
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
  remember(self:document(), player_key(hdl), e)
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
  remember(self:document(), player_key(hdl), e)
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
      remember(self:document(), player_key(hdl), e)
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
local function entry_to_hold(book, f, hdl, card, level)
  if not is_saved(hdl) then return nil end
  local key = player_key(hdl)
  local e = stored_entry(f, key)
  if card == nil or (e and e.card ~= card) then
    card, level = card_of(hdl)
  end
  if card == nil then return nil end
  local started = false
  if (not e or e.card ~= card) and book.start then
    local new = start_entry(book, hdl, card, level)
    if new then
      e, started = new, true
      remember(f, key, e)
    end
  end
  if not e or e.card ~= card then return nil end
  upgrade(book, hdl, e, level)
  return e, started
end

local function bring_in(book, f, hdl, card, level)
  local e, started = entry_to_hold(book, f, hdl, card, level)
  if not e then return nil end
  if not VRFW.card_moves.hold(hdl, e.moves) then return "refused" end
  return started and "started" or "held"
end

--- Holds the stored moves of saved player `hdl` now (his entry started first when he has none): true when they are held.
--- The same piece as the walk's, for one player whose list the game rebuilt before the walk reached him.
function Book:hold(hdl)
  if not writable_slot() then return false end
  local result = bring_in(self, self:document(), saved_handle(hdl), nil, nil)
  if result == "started" then self:save() end
  return result == "held" or result == "started"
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
  local f = self:document()
  local keys = {}
  for key in pairs(f.players) do keys[#keys + 1] = key end
  for key in pairs(f.decoded) do
    if f.players[key] == nil then keys[#keys + 1] = key end
  end
  local absent_only = opts ~= nil and opts.absent == true
  local changed = 0
  for _, key in ipairs(keys) do
    local hdl = u32(tonumber(key, 16) or 0)
    -- the entry's card without reading the entry: from the entry read already, else from its decoded JSON
    local known = f.players[key] or f.decoded[key]
    local skip = absent_only and known ~= nil and present[hdl] ~= nil and present[hdl] == u32(known.card)
    local e = not skip and stored_entry(f, key) or nil
    if e and hdl ~= 0 then
      local here = present[hdl] == e.card
      if visit(hdl, e, here) == true and writable then
        e.moves, e.learned = six(e.moves), learned_list(e.learned)
        remember(f, key, e)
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
function Book:hold_next(kept_share)
  if not writable_slot() then
    self.pending, self.pass = false, nil
    return 0
  end
  local walk = self.pass
  if walk == nil then
    local ok, columns = pcall(VRFW.character.saved_columns, { "handle", "param", "level" })
    if not ok or type(columns) ~= "table" then
      self.pending = false
      return 0
    end
    walk = { columns = columns, next = 1, started = 0, saved = 0, held = 0, failed = 0, began = VRFW.now_ms() }
    self.pass = walk
  end
  local columns = walk.columns
  -- a menu opened while the game is wiped walks nobody: a walk read on a wiped game (no saved player, the title before the
  -- save is applied) is read again at the next menu, any other goes on once the players are back
  if #columns.handle == 0 then
    self.pass = nil
    return 0
  end
  if walk.next <= #columns.handle and not card_of(u32(columns.handle[walk.next])) and game_wiped() then return 0 end
  local f = self:document()
  local kept = VRFW.budget_left() * (kept_share or BUDGET_KEPT_SHARE)
  local held, n, count = 0, walk.next, #columns.handle
  -- the players of this stretch are held in one call (until 2026-12-05 one VRFW.card_moves.hold call each: 3626 at the
  -- first load of a session, `skill_board.lua on chara:moves_rebuilt took 46.8 ms`, loader.log 02:58:28)
  local hdls, lists, started = {}, {}, {}
  -- One player at least is walked per call, so the walk always goes on.
  while n <= count and (n == walk.next or VRFW.budget_left() > kept) do
    local hdl = u32(columns.handle[n])
    if not VRFW.card_moves.is_held(hdl) then
      local e, new = entry_to_hold(self, f, hdl, u32(columns.param[n]), tonumber(columns.level[n]) or 0)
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
    self.info(string.format("slot %d: %d player(s) started, %d list(s) held, %d refused, in %d ms", self.slot or 0, walk.started,
      walk.held, walk.failed, math.floor(VRFW.now_ms() - walk.began)))
  end
  return held
end

--- Walks every saved player in one call at a load (`when` names it in the log), keeping only LOAD_BUDGET_KEPT_SHARE of the
--- call's budget: the walk's end line says how many players were started and in how many ms. A walk the budget cuts short
--- says so and goes on at the next menu opened. Answers how many are held.
function Book:hold_at_load(when)
  self.pending, self.pass = true, nil
  local held = self:hold_next(LOAD_BUDGET_KEPT_SHARE)
  local walk = self.pass
  if self.pending and walk ~= nil and walk.next > 1 then
    self.warn(string.format("%s: the CPU budget stopped the walk after %d of %d saved player(s) in %d ms: the rest at the next menu",
      when, walk.next - 1, #walk.columns.handle, math.floor(VRFW.now_ms() - walk.began)))
  end
  return held
end

--- Walks every saved player at once (Book:hold_next until the walk ends); answers how many are held.
function Book:hold_all()
  self.pending, self.pass = true, nil
  local held = 0
  while self.pending do held = held + self:hold_next() end
  return held
end

return M
