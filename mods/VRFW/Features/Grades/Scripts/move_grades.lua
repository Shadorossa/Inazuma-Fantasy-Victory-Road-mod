-- Starting move grades: a saved player's move is never below the grade his card declares (`VRFW.MoveGrades`, docs/internal/types/character.md).

local Memory = VRFW.memory
local u32, hex = VRFW.ids.unsigned, VRFW.ids.hex_text

local info = VRFW.logger("move_grades")

-- the saved record: handle, card, then 6 list entries of 8 bytes at +0x50 (move id, then the rank byte)
local REC_LIST, LIST_ENTRY, LIST_SLOTS, ENTRY_RANK = 0x50, 8, 6, 4
local REC_WORDS = math.floor((REC_LIST + LIST_SLOTS * LIST_ENTRY) / 4)
local SAVED_KINDS = { [0] = true, [7] = true }
local LOG_MAX = 24

local grades_by_card = {}
local sweep_pending = false
-- the sweep over the saved players under way: { columns, next, players, moves }
local sweep_walk = nil
-- A call of the sweep walks saved players while more than the card moves book's share of its CPU budget is left
-- (VRFW.budget_left): one call over every saved player used up the budget of a menu-open handler.
local BUDGET_KEPT_SHARE = VRFW.card_moves.book.BUDGET_KEPT_SHARE
local logged = 0

-- move id -> the card's declared grade (the framework's answer, cached per card until the mods' data changes)
local function grades_of(card)
  local c = grades_by_card[card]
  if c then return c end
  c = {}
  local ok, list = pcall(VRFW.traits.move_grades, card)
  if ok and type(list) == "table" then
    for _, e in ipairs(list) do
      local m, g = u32(e[1]), tonumber(e[2]) or 0
      if m ~= 0 and g > 0 and c[m] == nil then c[m] = g end
    end
  end
  grades_by_card[card] = c
  return c
end

local function is_saved(hdl)
  return hdl ~= 0 and SAVED_KINDS[math.floor(hdl / 4096) % 16] == true
end

-- Raises every list move of the saved record at `rec` to its declared grade; returns the (move, old, new) texts.
local function raise_record(rec)
  local w = rec and Memory.is_pointer(rec) and Memory.read_array("u32", rec, REC_WORDS)
  if type(w) ~= "table" or not is_saved(u32(w[1])) then return nil end
  local declared = grades_of(u32(w[2]))
  if next(declared) == nil then return nil end
  local changes = {}
  for i = 0, LIST_SLOTS - 1 do
    local k = math.floor(REC_LIST / 4) + i * 2 + 1
    local id, rank = u32(w[k]), (w[k + 1] or 0) % 256
    local g = declared[id]
    -- aura and spirit moves have no grade
    if g and g > rank and VRFW.auras.type(id) == nil and not VRFW.auras.is_spirit_move(id)
        and Memory.write("u8", rec + REC_LIST + i * LIST_ENTRY + ENTRY_RANK, g) then
      changes[#changes + 1] = string.format("(%s, %d, %d)", hex(id), rank, g)
    end
  end
  if #changes > 0 and logged < LOG_MAX then
    logged = logged + 1
    info(string.format("chara %s (card %s): moves at their starting grades [%s]", hex(u32(w[1])), hex(u32(w[2])), table.concat(changes, ", ")))
  end
  return #changes
end

-- Every saved player of the loaded slot, once per load: the ones whose list the game does not rebuild. A call walks as
-- many as its CPU budget allows (one at least); the sweep ends when every player is walked.
local function sweep()
  if sweep_walk == nil then
    local ok, columns = pcall(VRFW.character.saved_columns, { "handle", "param" })
    if not ok or type(columns) ~= "table" then
      sweep_pending = false
      return
    end
    sweep_walk = { columns = columns, next = 1, players = 0, moves = 0 }
  end
  local walk, kept = sweep_walk, VRFW.budget_left() * BUDGET_KEPT_SHARE
  local columns, n, count = walk.columns, walk.next, #walk.columns.handle
  while n <= count and (n == walk.next or VRFW.budget_left() > kept) do
    local h = u32(columns.handle[n])
    if is_saved(h) and next(grades_of(u32(columns.param[n]))) ~= nil then
      local okR, r = pcall(VRFW.character.record, h)
      local raised = okR and type(r) == "table" and raise_record(r.addr) or 0
      if raised > 0 then walk.players, walk.moves = walk.players + 1, walk.moves + raised end
    end
    n = n + 1
  end
  walk.next = n
  if n > count then
    sweep_pending, sweep_walk = false, nil
    info(string.format("slot sweep: %d move(s) raised to their starting grade on %d saved player(s) (%d scanned)", walk.moves, walk.players, count))
  end
end

-- the mod whose VRFW.Hissatsu.StartingGrades declaration turns the starting grades off, nil when none does
local function switched_off_by()
  local schema = VRFW.declarations.schema("VRFW.Hissatsu.StartingGrades")
  if not schema then return nil end
  for _, d in ipairs(VRFW.declarations.load(schema, info)) do
    if d.v.apply == false then return tostring(d.key) end
  end
  return nil
end

local off_by = switched_off_by()

-- The game rebuilds every saved player's move list at a slot load (VRFW hands those to chara:moves_rebuilt in one call): the handlers
-- exist only when some card declares move grades (nil = the character build is not handed over yet: keep them).
if off_by then
  info("starting move grades off (VRFW.Hissatsu.StartingGrades of " .. off_by .. "): no move list handler")
elseif VRFW.traits.declares_move_grades() ~= false then
  VRFW.on("chara:moves:post", function(ev)
    local obj = ev.args and ev.args[1] or 0
    if Memory.is_pointer(obj) then raise_record(Memory.read("ptr", obj + 8)) end
    if sweep_pending then sweep() end
  end)
  -- the lists a save apply rebuilt (the title's load, the carry), in one call: as many as the CPU budget allows, the
  -- sweep takes the rest
  local function raise_objects(ev, what)
    local objects = ev.objects or {}
    local kept = VRFW.budget_left() * BUDGET_KEPT_SHARE
    for i, obj in ipairs(objects) do
      if VRFW.budget_left() <= kept then
        sweep_pending, sweep_walk = true, nil
        info(string.format("%s: %d of %d list(s) raised in one call; the sweep takes the rest", what, i - 1, #objects))
        return
      end
      if Memory.is_pointer(obj) then raise_record(Memory.read("ptr", obj + 8)) end
    end
    return true
  end
  VRFW.on("chara:moves_rebuilt", function(ev) raise_objects(ev, "save apply") end)
  -- the lists a framework hold wrote (the card moves), in one call; a pending sweep goes on as after a list's rebuild
  VRFW.on("chara:moves_written", function(ev)
    if raise_objects(ev, "lists held") and sweep_pending then sweep() end
  end)
  VRFW.on("menu:open:post", function()
    if sweep_pending then sweep() end
  end)
  VRFW.on("save:slot_load", function() sweep_pending, sweep_walk = true, nil end)
  VRFW.on("game:reset", function()
    grades_by_card = {}
    sweep_pending, sweep_walk = false, nil
  end)
else
  info("no card declares move grades: no move list handler")
end
