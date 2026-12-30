-- The special move level store of the loaded save slot: uses, grade and chosen power per (player, move), kept in
-- skill_uses.json.

local S = require("hissatsu_levels/settings")
local Grades = require("hissatsu_levels/grades")
local GradeTable = require("hissatsu_levels/grade_table")
local ChangedMoves = require("lib/changed_set_moves")

local info, _, err = VRFW.logger("VictoryRoadDeluxe.hissatsu_levels")
local u32 = VRFW.ids.unsigned

local M = {}

local FILE = "skill_uses.json"
-- version 3 keys the players by card id (docs/framework/card-id.md); in version 4 the entries of a set move that gave way
-- to another one (VictoryRoadDeluxe.ChangedSetMove) are the new move's
local FILE_VERSION = 4
local CARDS_VERSION = 3
local ROWS_VERSION = 1
local HANDLES_VERSION = 2
local USES_MAX = 4294967295
local Keys = VRFW.save.card_keys

-- { slot, map = { [card id] = { [move key] = { uses, grade[, power] } } }, orphans, n, dirty, earned, ids }; move keys are
-- 8-digit hex texts; power: the technique power chosen for the last grade (skill board L2, powers.lua), absent when none.
-- orphans: the version 2 players whose handle named no card at the migration (kept as read).
-- dirty: the store differs from its slot's file; earned: player changes since that write; ids: handle -> card id read
-- this load (a card keeps its handle until the next load; a joining card may take a freed one: ids are read again then).
-- grades: card id -> { [move] = grade }, the stored grades of a player by move id, made on first read and dropped when
-- one of his moves is written.
local function new_store(slot)
  return { slot = slot, map = {}, orphans = {}, n = 0, dirty = false, earned = 0, ids = {}, grades = {} }
end

-- a move id as the file's 8-digit key
local function key(x) return string.format("%08X", x) end

-- The store key of saved player `c` (a handle): his card id; nil for a card without one.
local function player(st, c)
  local id = st.ids[c]
  if id == nil then
    id = Keys.of(c) or false
    st.ids[c] = id
  end
  return id or nil
end

-- Version 1 kept one { player handle, move, uses, grade } row per entry; version 2 was the keyed map by player handle;
-- version 3 keys the players by card id. Aura moves have no grade; a player whose handle the slot no longer knows is
-- kept in `orphans`, never dropped.
local function keyed_by_card(j, slot)
  local from = tonumber(j.version)
  if from == CARDS_VERSION then return j end
  if from ~= ROWS_VERSION and from ~= HANDLES_VERSION then return nil, "version " .. tostring(j.version) .. " is unknown" end
  local club, why = Keys.club()
  if not club then
    info(string.format("slot %s: %s version %d waits for the slot's cards (%s)", tostring(slot), FILE, from, tostring(why)))
    return nil, "waiting"
  end
  local by_handle, auras = type(j.players) == "table" and j.players or {}, 0
  if from == ROWS_VERSION then
    by_handle = {}
    for _, e in ipairs(type(j.entries) == "table" and j.entries or {}) do
      local c, s = u32(e[1]), u32(e[2])
      if c ~= 0 and s ~= 0 then
        if VRFW.auras.type(s) ~= nil then
          auras = auras + 1
        else
          local m = by_handle[key(c)] or {}
          by_handle[key(c)] = m
          m[key(s)] = { u32(e[3]), Grades.clamp(tonumber(e[4]) or 0) }
        end
      end
    end
  end
  local orphans = {}
  local players, moved, lost = Keys.rekey(by_handle, club, orphans)
  local n = 0
  for _, m in pairs(players) do
    for _ in pairs(m) do n = n + 1 end
  end
  info(string.format("slot %s: %s version %d -> %d: %d player(s) keyed by card id (%d entries), %d kept as orphans, %d aura move entries dropped",
    tostring(slot), FILE, from, FILE_VERSION, moved, n, lost, auras))
  return { version = FILE_VERSION, count = n, players = players, orphans = orphans }
end

-- Gives the entries of the set moves that gave way to others to the new moves, uses, grade and chosen power together: of the
-- two entries the one with the higher grade, then more uses. nil while a card's learn list cannot be read.
local function take_changed_moves(players)
  local moved = 0
  for id, entries in pairs(players) do
    local held = {}
    for move in pairs(type(entries) == "table" and entries or {}) do
      if ChangedMoves.is_before(tonumber(move, 16) or 0) then held[#held + 1] = move end
    end
    if #held > 0 then
      local card = tonumber(tostring(id):match("^(%x+):") or "", 16)
      local changed = card and ChangedMoves.of(card)
      if card and changed == nil then return nil end
      for _, move in ipairs(changed and held or {}) do
        local now = changed[tonumber(move, 16)]
        if now then
          local old, new = entries[move], entries[key(now)]
          local function uses(e) return tonumber(e[1]) or 0 end
          local function grade(e) return tonumber(e[2]) or 0 end
          if type(new) ~= "table" or grade(old) > grade(new) or grade(old) == grade(new) and uses(old) > uses(new) then
            entries[key(now)] = old
          end
          entries[move] = nil
          moved = moved + 1
        end
      end
    end
  end
  return moved
end

local function upgrade(j, slot)
  local doc, why = keyed_by_card(j, slot)
  if not doc then return nil, why end
  local players = type(doc.players) == "table" and doc.players or {}
  local moved = take_changed_moves(players)
  if not moved then
    info(string.format("slot %s: %s waits for the learn lists", tostring(slot), FILE))
    return nil, "waiting"
  end
  info(string.format("slot %s: %s: %d entr(y/ies) of a set move that changed go to the new one", tostring(slot), FILE, moved))
  return { version = FILE_VERSION, count = doc.count, players = players, orphans = doc.orphans }
end

local DOC = VRFW.save.doc.new(FILE, { version = FILE_VERSION, stage = true, card_keys = true, log = "special move levels",
  orphans = function(d) return { { d.players, d.orphans } } end,
  migrate = upgrade, default = function() return { version = FILE_VERSION, count = 0, players = {}, orphans = {} } end })

--- The uses and grade of move `s` of player `c` (0, 0 when none).
function M.get(st, c, s)
  local p = player(st, c)
  local m = p and st.map[p]
  local e = m and m[key(s)]
  if e then return e[1], e[2] end
  return 0, 0
end

--- Every move entry of player `c`: { { move, uses, grade } } by move id, empty when he has none.
function M.moves_of(st, c)
  local out = {}
  local p = player(st, c)
  for sk, e in pairs(p and st.map[p] or {}) do
    local s = tonumber(sk, 16)
    if s and type(e) == "table" then out[#out + 1] = { move = s, uses = tonumber(e[1]) or 0, grade = tonumber(e[2]) or 0 } end
  end
  table.sort(out, function(a, b) return a.move < b.move end)
  return out
end

--- The stored grades of player `c` by move id ({ [move] = grade }, empty when he has none), read once per change of
--- his moves: a move missing from it is at +0.
function M.grades_of(st, c)
  local ck = player(st, c)
  if not ck then return {} end
  local g = st.grades[ck]
  if g == nil then
    g = {}
    for sk, e in pairs(st.map[ck] or {}) do
      local s = tonumber(sk, 16)
      if s and type(e) == "table" then g[s] = tonumber(e[2]) or 0 end
    end
    st.grades[ck] = g
  end
  return g
end

--- Whether the store has a move of player `c` (a handle); nil for a character without a card id.
function M.holds(st, c)
  local p = player(st, c)
  if not p then return nil end
  return st.map[p] ~= nil and next(st.map[p]) ~= nil
end

--- Sets the uses and grade of move `s` of player `c` (nothing for a card without a card id).
function M.put(st, c, s, uses, grade)
  local ck, sk = player(st, c), key(s)
  if not ck then return end
  st.grades[ck] = nil
  local m = st.map[ck]
  if not m then m = {}; st.map[ck] = m end
  local old = m[sk]
  if not old then st.n = st.n + 1 end
  -- the chosen power stays with the move whatever its grade (ignored below the last grade, kept for when it is back)
  m[sk] = { uses, grade, type(old) == "table" and old[3] or nil }
  st.dirty = true
  GradeTable.set(st, c, s, grade)
end

--- The technique power chosen for move `s` of player `c` (nil when none).
function M.power(st, c, s)
  local p = player(st, c)
  local e = p and st.map[p] and st.map[p][key(s)]
  local n = type(e) == "table" and tonumber(e[3]) or nil
  return n
end

--- Every power chosen by player `c`: { [move] = power } (empty when none).
function M.powers_of(st, c)
  local out, p = {}, player(st, c)
  for sk, e in pairs(p and st.map[p] or {}) do
    local s, n = tonumber(sk, 16), type(e) == "table" and tonumber(e[3]) or nil
    if s and n then out[s] = n end
  end
  return out
end

--- Sets the technique power chosen for move `s` of player `c` (nil = none, the game's own power and cost): true when
--- it changed, false for a card without a card id.
function M.set_power(st, c, s, n)
  local ck, sk = player(st, c), key(s)
  if not ck then return false end
  local m = st.map[ck]
  if not m then m = {}; st.map[ck] = m end
  local e = m[sk]
  if type(e) ~= "table" then
    if n == nil then return false end
    e = { 0, 0 }
    m[sk] = e
    st.n = st.n + 1
  end
  if e[3] == n then return false end
  e[3] = n
  st.dirty = true
  st.earned = st.earned + 1
  return true
end

--- The moves `entries` ({ { skill } }) of player `c`, whose card is `card`, are never below the grade the card starts them
--- at (VRFW.move_grades.starting): a lower one takes it and the uses that reach it, so his uses count on from there.
function M.take_starting(st, c, card, entries)
  local starting = VRFW.move_grades.starting(card)
  if next(starting) == nil or not player(st, c) then return end
  for _, e in ipairs(entries) do
    local start = Grades.clamp(starting[e.skill] or 0)
    local uses, grade = M.get(st, c, e.skill)
    if start > grade then M.put(st, c, e.skill, math.max(uses, Grades.uses_for(e.skill, start)), start) end
  end
end

--- Counts one use: answers the uses, the old grade and the new grade.
function M.add_use(st, c, s)
  local uses, old = M.get(st, c, s)
  uses = math.min(uses + 1, USES_MAX)
  local g = Grades.clamp(math.max(old, Grades.of_uses(s, uses)))
  M.put(st, c, s, uses, g)
  st.earned = st.earned + 1
  return uses, old, g
end

-- the store as the file document
local function to_doc(st)
  return { version = FILE_VERSION, slot = st.slot, count = st.n, players = st.map, orphans = st.orphans }
end

--- The store of `slot` as its file holds it.
function M.load(slot)
  local st = new_store(slot)
  local j, state = DOC:load(slot)
  if state == "bad" then return st end
  -- the file waits for the slot's cards (its migration reads them): nothing is counted nor written meanwhile
  if state == "waiting" then
    st.waiting = true
    return st
  end
  if type(j.players) == "table" then st.map = j.players end
  if type(j.orphans) == "table" then st.orphans = j.orphans end
  -- counted from the players, since a read may give orphans back to their card
  st.n = 0
  for _, m in pairs(st.map) do
    for _ in pairs(type(m) == "table" and m or {}) do st.n = st.n + 1 end
  end
  st.dirty = state == "migrated"
  -- a migrated file is written at once, so its handle keys are read against this load's cards only
  if state == "migrated" then
    local ok, where = DOC:write(to_doc(st), slot, true)
    if ok then st.dirty = false else err(string.format("slot %d: migrated file not written (%s)", slot, tostring(where))) end
  end
  info(string.format("slot %d: %d (player, move) entries loaded%s", slot, st.n, st.dirty and " (upgraded, written at the next game save)" or ""))
  return st
end

local store = new_store(0)
local parked = nil

-- whether the game's save slots are ready
local function slots_ready()
  local ok, ready = pcall(VRFW.slots.ready)
  return ok and ready == true
end

-- A store left without a game save is discarded, as the game discards its own unsaved progress.
local function drop_unsaved(st, to)
  if st.earned > 0 and st.slot ~= 0 then
    info(string.format("slot %d -> %d: %d move use(s) / grade change(s) since slot %d's last game save are discarded, as the game discards its own unsaved progress",
      st.slot, to, st.earned, st.slot))
  end
end

--- Writes the store of its slot: staged for the game's save, or written at once outside a save.
function M.commit(st, why)
  if not st.dirty or st.slot == 0 or st.waiting then return end
  local ok, where = DOC:write(to_doc(st), st.slot)
  if ok then
    st.dirty = false
    st.earned = 0
  else
    err(string.format("cannot write slot %d (%s): %s", st.slot, why, tostring(where)))
  end
end

-- whether `slot` is outside the levels: no slot loaded, or the locked vanilla slot (VRD never touches it)
local function untouched(slot)
  if type(slot) ~= "number" or slot < 1 then return true end
  local ok, locked = pcall(VRFW.slots.locked)
  return ok and locked == slot
end

--- The store of the active slot, nil on the vanilla slot (retail behaviour stays); an overlay session over a slot parks
--- that slot's store until the slot is back.
function M.current()
  local slot = VRFW.slots.active()
  if untouched(slot) then return nil end
  -- a store whose file waited for the slot's cards is read again once they are in memory
  if store.slot == slot and not (store.waiting and Keys.ready()) then return store end
  local from = store.slot
  local ok, sink = pcall(VRFW.session.sink)
  if from ~= 0 and ok and sink == from then
    info(string.format("overlay session over slot %d: its store is parked (%d entries), slot %d's store is loaded", from, store.n, slot))
    parked = store
    store = M.load(slot)
  elseif parked and parked.slot == slot then
    drop_unsaved(store, slot)
    store = parked
    parked = nil
    info(string.format("slot %d is back after the overlay session: its parked store is used again (%d entries)", slot, store.n))
    if store.dirty and slots_ready() then M.commit(store, "back from the overlay session") end
  else
    drop_unsaved(store, slot)
    parked = nil
    store = M.load(slot)
  end
  GradeTable.fill(store)
  return store
end

--- The game loaded slot `slot`: its store is read now, so no game hook pays for a load.
function M.on_slot_load(slot)
  if not untouched(slot) and not (parked and parked.slot == slot) then
    drop_unsaved(store, slot)
    store = M.load(slot)
    GradeTable.fill(store)
  end
end

--- The game writes its save: every change waiting in memory is staged with it.
function M.on_save()
  M.commit(store, "game save")
end

-- a joining card may take the handle a released card held: what is kept by that handle is the released card's
VRFW.on("chara:joined:post", function(ev)
  local hdl = VRFW.memory.read("u32", ev.args[1])   -- the call's out argument: the new handle, 0 when the game added nobody
  if hdl == nil or hdl == 0 then return nil end
  store.ids[hdl] = nil
  if parked then parked.ids[hdl] = nil end
  GradeTable.joined(hdl)
  return nil
end)

return M
