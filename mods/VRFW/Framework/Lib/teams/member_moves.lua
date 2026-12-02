--- Advanced: Library: the special moves a team member plays, read from and written to his team_config loadout row in
--- memory (docs/framework/team-lineup.md, «Member moves»). In memory only, never saved.

local M = {}

local Id = VRFW.ids
local u32, hex = Id.unsigned, Id.hex_text
local rd, wr = VRFW.memory.read, VRFW.memory.write
local _, _, _, debug = VRFW.logger("VRFW.teams.member_moves")

local MEMBER_CARD = 0x20         -- member row: its chara_param (u32)
local MEMBER_LOADOUT = 0x28      -- member row: its loadout id (u32, 0 = the card's own learn list)
local MEMBER_SLOT = 0x47         -- member row: its roster slot (u8)
--- Internal: the member row's chara_param offset (u32), for the other team readers.
M.MEMBER_CARD = MEMBER_CARD
--- Internal: the member row's roster slot offset (u8), for the other team readers.
M.MEMBER_SLOT = MEMBER_SLOT
local MEMBER_RANKS = 0x4B        -- member row: the 6 move grades (i8, -1 = none)
local LOADOUT_ROWS = 0xA8        -- container: the loadout rows (ptr)
local LOADOUT_COUNT = 0xB0       -- container: their count (i32)
local LOADOUT_STRIDE = 0x34      -- one loadout row: id, 6 moves, 6 learn levels
local LOADOUT_WORDS = 13
local ARRAY_MAX = 4096           -- VRFW.memory.read_array's largest read
local EMPTY_MOVE = 0xFB997A80    -- the move of an unused loadout slot
local NO_GRADE = 0xFF

--- Advanced: The move slots of one loadout row (each slot has a move and its learn level).
M.SLOTS = 6

local INDEX = { base = nil, count = nil, rows = nil }   -- loadout id -> row index of the container's table
local OWN = {}       -- member row address -> { card, loadout, ranks, given, given_at } as first written over
local DATA = {}      -- loadout id -> its row's words (after the id) as first written over

-- the loadout row `id` of container `cont`: its 13 words and its address; nil, why
local function loadout_row(cont, id)
  local base, count = rd("ptr", cont + LOADOUT_ROWS), rd("i32", cont + LOADOUT_COUNT)
  if not VRFW.memory.is_pointer(base) or not count or count <= 0 then return nil, "loadout table unreadable" end
  if INDEX.base ~= base or INDEX.count ~= count then
    local rows = {}
    for start = 0, count - 1, ARRAY_MAX do
      local n = math.min(ARRAY_MAX, count - start)
      local ids = VRFW.memory.read_array("u32", base + start * LOADOUT_STRIDE, n, LOADOUT_STRIDE)
      if type(ids) ~= "table" then return nil, "loadout ids unreadable" end
      for k = 1, n do rows[ids[k]] = start + k - 1 end
    end
    INDEX.base, INDEX.count, INDEX.rows = base, count, rows
  end
  local i = INDEX.rows[id]
  if not i then return nil, string.format("loadout %s not in the team table", hex(id)) end
  local v = VRFW.memory.read_array("u32", base + i * LOADOUT_STRIDE, LOADOUT_WORDS)
  if type(v) ~= "table" or v[1] ~= id then return nil, "loadout row unreadable" end
  return v, base + i * LOADOUT_STRIDE
end

-- the member row in roster slot `slot` of the slice; nil when the team has none
local function member_at_slot(slice, slot)
  for _, a in ipairs(slice.rows) do
    if rd("u8", a + MEMBER_SLOT) == slot then return a end
  end
  return nil
end

-- the loadout row the member was given takes its data back
local function loadout_back(own)
  if own.given and DATA[own.given] then
    VRFW.memory.write_array("u32", own.given_at, DATA[own.given])
    DATA[own.given] = nil
  end
  own.given, own.given_at = nil, nil
end

--- Advanced: The set the member in roster slot `slot` of team `team` plays: { moves = 6 ids (0 = empty), levels = 6 }
--- read from his loadout row; nil, why (a row that plays its card's own learn list, or no row in that slot).
function M.read(team, slot)
  local slice, why = VRFW.catalogue.member_rows(u32(team))
  if not slice then return nil, why end
  local a = member_at_slot(slice, slot)
  if not a then return nil, "no member in slot " .. tostring(slot) end
  local lid = rd("u32", a + MEMBER_LOADOUT) or 0
  if lid == 0 then return nil, "the card's own learn list" end
  local v, rerr = loadout_row(slice.container, lid)
  if not v then return nil, rerr end
  local out = { moves = {}, levels = {} }
  for i = 1, M.SLOTS do
    out.moves[i] = v[i + 1] == EMPTY_MOVE and 0 or v[i + 1]
    out.levels[i] = v[M.SLOTS + i + 1]
  end
  return out
end

--- Advanced: The member in roster slot `slot` of team `team` plays `moves` (up to 6 ids, 0 = empty) at learn levels
--- `levels` from loadout row `loadout`, one the mod declared for him ([[VRFW.TeamLoadout]]); his move grades become
--- none. Answers true, or false, why (a loadout another member of the team uses is refused).
function M.set(team, slot, loadout, moves, levels)
  local id = u32(loadout)
  local slice, why = VRFW.catalogue.member_rows(u32(team))
  if not slice then return false, why end
  local a = member_at_slot(slice, slot)
  if not a then return false, "no member in slot " .. tostring(slot) end
  for _, b in ipairs(slice.rows) do
    if b ~= a and rd("u32", b + MEMBER_LOADOUT) == id then
      return false, string.format("loadout %s is the set of slot %d too", hex(id), rd("u8", b + MEMBER_SLOT))
    end
  end
  local row, at = loadout_row(slice.container, id)
  if not row then return false, at end
  local card = rd("u32", a + MEMBER_CARD)
  local own = OWN[a]
  if own and own.card ~= card then own = nil end
  if not own then
    local ranks = VRFW.memory.read_array("u8", a + MEMBER_RANKS, M.SLOTS)
    if type(ranks) ~= "table" then return false, "member grades unreadable" end
    own = { card = card, loadout = rd("u32", a + MEMBER_LOADOUT) or 0, ranks = ranks }
    OWN[a] = own
  end
  local words, none = {}, {}
  for i = 1, M.SLOTS do
    local move = u32(moves[i] or 0)
    words[i] = move == 0 and EMPTY_MOVE or move
    words[M.SLOTS + i] = math.floor(tonumber(levels[i]) or 0)
    none[i] = NO_GRADE
  end
  if not DATA[id] then
    local data = {}
    for i = 2, #row do data[#data + 1] = row[i] end
    DATA[id] = data
  end
  if own.given ~= id then loadout_back(own) end
  own.given, own.given_at = id, at + 4
  if not VRFW.memory.write_array("u32", at + 4, words) then return false, "loadout row not written" end
  if not VRFW.memory.write_array("u8", a + MEMBER_RANKS, none) then return false, "member grades not written" end
  if not wr("u32", a + MEMBER_LOADOUT, id) then return false, "member row not written" end
  debug(string.format("team %s slot %d: moves from loadout %s", hex(u32(team)), slot, hex(id)))
  return true
end

--- Advanced: The member in roster slot `slot` of team `team` gets his own loadout and grades back (unless another card
--- was written over his row since) and the loadout row he was given its data; answers true (also when he was given
--- nothing), or false, why.
function M.release(team, slot)
  local slice, why = VRFW.catalogue.member_rows(u32(team))
  if not slice then return false, why end
  local a = member_at_slot(slice, slot)
  if not a then return false, "no member in slot " .. tostring(slot) end
  local own = OWN[a]
  if own then
    if own.card == rd("u32", a + MEMBER_CARD) then
      wr("u32", a + MEMBER_LOADOUT, own.loadout)
      VRFW.memory.write_array("u8", a + MEMBER_RANKS, own.ranks)
    end
    loadout_back(own)
    OWN[a] = nil
  end
  return true
end

--- Internal: Member row `address` was written back whole: the loadout row it was given takes its data back.
function M.forget_row(address)
  if OWN[address] then
    loadout_back(OWN[address])
    OWN[address] = nil
  end
end

return M
