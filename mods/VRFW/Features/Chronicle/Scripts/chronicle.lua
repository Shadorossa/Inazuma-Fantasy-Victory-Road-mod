-- vrfw: order = 120
-- The Chronicle board's progress, script side (docs/framework/route-board.md §4, chronicle-complete.md): the board's
-- pieces, the clear and lock bits of every board piece save slot wherever they live, the extended slots of the route
-- nodes and the Chronicle's completion. The menus ask the commands below (lua\_all\036_route_slots.lua,
-- 037_chronicle.lua) and the scripts call these functions, so both read one implementation (lib/route_progress.lua).
-- | Command | Args | Returns |
-- |---|---|---|
-- | CMND_VRFW_CHRONICLE_PIECES | | { { pieceId, statusFlagIndex, eventType }, … } |
-- | CMND_VRFW_CHRONICLE_STATUS | kind ("clear" / "lock"), slot, difficulty | the bit |
-- | CMND_VRFW_CHRONICLE_SET_STATUS | kind, slot, on, difficulty | true when kept in the save service; false = the game's flag block keeps it |
-- | CMND_VRFW_CHRONICLE_ROUTING | | first extended slot, own-clear difficulties ("1,2") |
-- | CMND_VRFW_CHRONICLE_EXTENDED_SLOTS | | { piece index, slot, … } of the route nodes' extended slots; nil while the board is not loaded |
-- | CMND_VRFW_CHRONICLE_BOARD | | { slot, eventType, … } of every loaded piece in piece index order; nil while the board is not loaded |
-- | CMND_VRFW_CHRONICLE_COMPLETE | difficulty | done, have, total, first missing |
-- | CMND_VRFW_CHRONICLE_PIECE_CLEARED | piece, difficulty | the piece's clear (false when the board does not list it) |

Chronicle = Chronicle or {}

local Id = VRFW.ids
local u32 = Id.unsigned
local Progress = VRFW.route_progress
local ChainProgress = require "lib/teams/chain_progress"
local MatchDifficulty = require "lib/match/difficulty"

local info, warn = VRFW.logger("chronicle")

-- The save service keys (owner VRFW) of the own-clear masks and of the extended slots' masks.
local OWN_CLEAR_KEY, SLOT_KEY = "route_clear.", "route_slot."
-- The best rank Id of a ranked row: RANK_KEY .. slot .. "." .. difficulty (the menus write it: 035_route_rank.lua).
local RANK_KEY = "route_rank."
local KIND_CLEAR, KIND_LOCK = "clear", "lock"
-- Every board chain key (a selector that picks every declared board chain).
local EVERY_CHAIN = { "*" }

local PIECES = nil
local OWN_CLEAR = nil    -- set of the own-clear route difficulties (static per start)
local COMPLETE = {}      -- difficulty -> { done, have, total, missing } until the next menu or slot load
local BOARD = nil        -- the pieces a completed Chronicle needs (Progress.board_pieces) until the next slot load
local SLOT_OF = nil      -- piece id -> its save slot, from BOARD
local GAME_PIECES = nil  -- game id -> { { id = piece id, context = its match difficulty context }, … } of the board's match pieces (static per start)
local NODES = nil        -- the route nodes by piece and by the chain they open (static per start, route_nodes)
local LOGGED = {}        -- "kind:slot:difficulty" -> the last logged bit (all session: a reload of the same save says nothing)

local function slice(v)
  if type(v) ~= "table" then return nil end
  local s, n = tonumber(v.start or v[1]), tonumber(v.count or v[2])
  if s == nil or n == nil then return nil end
  return s, n
end

local function load(quiet)
  if PIECES ~= nil then return PIECES end
  local okR, routes = pcall(VRFW.table.rows, "vsroute/vs_route")
  local okP, pieces = pcall(VRFW.table.rows, "vsroute/vs_route_piece")
  if not okR or not okP or type(routes) ~= "table" or type(pieces) ~= "table" then
    if quiet then return nil end
    warn("the board's tables are not readable (" .. tostring(okR and pieces or routes) .. "): no piece listed")
    return nil
  end
  local out, seen, nroute = {}, {}, 0
  for _, r in ipairs(routes) do
    local s, n = slice(r.pieceInfo or r[3])
    if s ~= nil then
      nroute = nroute + 1
      for i = s, s + n - 1 do
        local p = pieces[i + 1]
        if type(p) == "table" then
          local ev = tonumber(p.eventType or p[3]) or -1
          local sfi = tonumber(p.statusFlagIndex or p[4]) or 0
          local id = u32(p.pieceId or p[2])
          if (ev == 0 or ev == 5) and sfi > 0 and id ~= 0 and not seen[id] then
            seen[id] = true
            out[#out + 1] = { id, sfi, ev }
          end
        end
      end
    end
  end
  PIECES = out
  info(string.format("%d board piece(s) (match / gate) in %d route(s)", #out, nroute))
  return PIECES
end

function Chronicle.Pieces()
  return load() or {}
end

-- The own-clear route difficulties as a set, read once.
local function own_clear()
  if OWN_CLEAR ~= nil then return OWN_CLEAR end
  OWN_CLEAR = {}
  local list = VRFW.chronicle_board.own_clear_difficulties()
  for _, d in ipairs(list) do OWN_CLEAR[d] = true end
  info("own-clear route difficulties: " .. (#list > 0 and table.concat(list, ",") or "none"))
  return OWN_CLEAR
end

-- The reads of the bits (Progress.status): the save service's masks and the game's flag block.
local READ = {
  own_mask = function(slot) return tonumber(VRFW.save.get(OWN_CLEAR_KEY .. slot, 0)) or 0 end,
  slot_text = function(slot) return VRFW.save.get(SLOT_KEY .. slot, "") end,
  retail = function(kind, slot, d)
    local read = kind == KIND_CLEAR and VRFW.chronicle_board.clear_status or VRFW.chronicle_board.lock_status
    local bit = read(slot, d)
    if bit == nil then
      error(string.format("the game's %s bit of slot %d difficulty %d is not readable", kind, slot, d))
    end
    return bit
  end,
}

-- The reads of one (kind, save slot) that differ from the last logged read, said as one line: a menu asks every
-- difficulty of a slot in a row. { kind, slot, reads = { "difficulty: bit (read from source)", ... }, seen = { [d] = true } }
local SAYING = nil

local function say_reads()
  if SAYING == nil then return end
  if #SAYING.reads > 0 then
    info(string.format("%s of slot %d: %s", SAYING.kind, SAYING.slot, table.concat(SAYING.reads, ", ")))
  end
  SAYING = nil
end

-- True when every difficulty that has a bit was read in the line being made.
local function every_difficulty_read()
  for d in pairs(Progress.DIFFICULTY_BITS) do
    if not SAYING.seen[d] then return false end
  end
  return true
end

-- The bit of `kind` of save slot `slot` at difficulty `d`, logged when it differs from the last logged read (one line
-- per slot: said when another slot is read or every difficulty of this one was).
local function status(kind, slot, d)
  READ.own_clear = own_clear()
  local bit, source = Progress.status(kind, slot, d, READ)
  if SAYING ~= nil and (SAYING.kind ~= kind or SAYING.slot ~= slot or SAYING.seen[d]) then say_reads() end
  SAYING = SAYING or { kind = kind, slot = slot, reads = {}, seen = {} }
  SAYING.seen[d] = true
  local key = kind .. ":" .. slot .. ":" .. d
  if LOGGED[key] ~= bit then
    LOGGED[key] = bit
    SAYING.reads[#SAYING.reads + 1] = string.format("difficulty %d %s (read from %s)", d, tostring(bit), source)
  end
  if every_difficulty_read() then say_reads() end
  return bit
end

--- CMND_VRFW_CHRONICLE_STATUS(kind, slot, difficulty): the clear ("clear") or lock ("lock") bit of board piece save
--- slot `slot` at difficulty `difficulty`, wherever it lives (an own-clear record, an extended slot or the game's flag
--- block). An error when the game's bit cannot be read.
function Chronicle.Status(kind, slot, d)
  slot, d = math.floor(tonumber(slot) or -1), math.floor(tonumber(d) or -1)
  if (kind ~= KIND_CLEAR and kind ~= KIND_LOCK) or slot < 0 or d < 0 then return false end
  return status(kind, slot, d)
end

--- The clear of board piece save slot `slot` at difficulty `d` (Chronicle.Status "clear").
function Chronicle.Cleared(slot, d)
  return Chronicle.Status(KIND_CLEAR, slot, d)
end

--- CMND_VRFW_CHRONICLE_SET_STATUS(kind, slot, on, difficulty): writes the bit when the save service keeps it (an
--- own-clear difficulty's clear, an extended slot) and answers true; false when the game's flag block keeps it (the
--- caller lets the game write it).
function Chronicle.SetStatus(kind, slot, on, d)
  slot, d = math.floor(tonumber(slot) or -1), math.floor(tonumber(d) or -1)
  if (kind ~= KIND_CLEAR and kind ~= KIND_LOCK) or slot < 0 or Progress.DIFFICULTY_BITS[d] == nil then return false end
  on = on == true or on == 1
  local source = Progress.source(kind, slot, d, own_clear())
  if source == "retail" then return false end
  local key
  if source == "own" then
    key = OWN_CLEAR_KEY .. slot
    VRFW.save.set(key, tostring(Progress.with(READ.own_mask(slot), d, on)))
  else
    key = SLOT_KEY .. slot
    local c, l = Progress.split(READ.slot_text(slot))
    if kind == KIND_CLEAR then c = Progress.with(c, d, on) else l = Progress.with(l, d, on) end
    VRFW.save.set(key, Progress.join(c, l))
  end
  VRFW.save.commit(key)
  COMPLETE = {}
  info(string.format("%s of slot %d difficulty %d set to %s (kept in %s)", kind, slot, d, tostring(on), source))
  return true
end

--- CMND_VRFW_CHRONICLE_ROUTING(): the first extended save slot and the own-clear difficulties ("1,2"): the calls the
--- menus hand to CMND_VRFW_CHRONICLE_STATUS / _SET_STATUS instead of the game.
function Chronicle.Routing()
  local list = {}
  for d in pairs(own_clear()) do list[#list + 1] = d end
  table.sort(list)
  return Progress.SLOT_BASE, table.concat(list, ",")
end

--- CMND_VRFW_CHRONICLE_EXTENDED_SLOTS(): { piece index, slot, … } of every loaded piece a route node with an extended
--- slot takes; nil while the game has not loaded the board's pieces.
function Chronicle.ExtendedSlots()
  local loaded = VRFW.chronicle_board.pieces()
  if loaded == nil then return nil end
  local by_index, flat = Progress.extended_slots(loaded, VRFW.chronicle_board.route_nodes()), {}
  for idx, slot in pairs(by_index) do
    flat[#flat + 1] = idx
    flat[#flat + 1] = slot
  end
  info(string.format("extended slots: %d of %d loaded piece(s)", #flat / 2, #loaded))
  return flat
end

-- piece id -> eventType of every piece of the board's piece table (static per start: the served tables do not change).
local EVENT_OF = nil

local function events_of()
  if EVENT_OF ~= nil then return EVENT_OF end
  local ok, pieces = pcall(VRFW.table.rows, "vsroute/vs_route_piece")
  if not ok or type(pieces) ~= "table" then
    error("the board's piece table is not readable (" .. tostring(pieces) .. ")")
  end
  EVENT_OF = {}
  for _, p in ipairs(pieces) do
    local id = u32(p.pieceId or p[2])
    if id ~= 0 and EVENT_OF[id] == nil then EVENT_OF[id] = tonumber(p.eventType or p[3]) or -1 end
  end
  return EVENT_OF
end

--- CMND_VRFW_CHRONICLE_BOARD(): { slot, eventType, slot, eventType, … } of every board piece the game loaded, in piece
--- index order (piece index i at positions 2i+1, 2i+2): its save slot as the board's piece info answers it (an extended
--- node's own slot, else the game's statusFlagIndex) and its eventType (-1 for a piece the piece table does not list);
--- nil while the game has not loaded the board's pieces. One call instead of a piece info call per piece and field.
function Chronicle.Board()
  local loaded = VRFW.chronicle_board.pieces()
  if loaded == nil then return nil end
  local extended, events, flat = Progress.extended_slots(loaded, VRFW.chronicle_board.route_nodes()), events_of(), {}
  for i, p in ipairs(loaded) do
    flat[2 * i - 1] = extended[i - 1] or p[2]
    flat[2 * i] = events[u32(p[1])] or -1
  end
  return flat
end

-- The pieces a completed Chronicle needs, read once per slot load; an error while the board's tables cannot be read.
local function board()
  if BOARD ~= nil then return BOARD end
  local listed = load()
  if listed == nil then error("the board's pieces are not readable") end
  BOARD = Progress.board_pieces(listed, VRFW.chronicle_board.route_nodes())
  SLOT_OF = {}
  for _, p in ipairs(BOARD) do SLOT_OF[p[1]] = p[2] end
  return BOARD
end

-- Every match tile of board chain `key` won.
local function chain_complete(key)
  local ranks, count = ChainProgress.match_ranks(key)
  if ranks == nil or (count or 0) == 0 then return false end
  for i = 1, count do
    if ranks[i] == nil then return false end
  end
  return true
end

--- CMND_VRFW_CHRONICLE_COMPLETE(difficulty): the Chronicle's completion at difficulty `difficulty` (default 2): every
--- board piece cleared (a route node's own slot and difficulty) and every board chain complete. Answers done, have,
--- total and the first missing piece or chain. An error when an input cannot be read.
function Chronicle.Complete(d)
  d = math.floor(tonumber(d) or 2)
  local c = COMPLETE[d]
  if c ~= nil then return c[1], c[2], c[3], c[4] end
  local chains = ChainProgress.select_keys(EVERY_CHAIN)
  local done, have, total, missing = Progress.completion(board(), chains, d, Chronicle.Cleared, chain_complete)
  COMPLETE[d] = { done, have, total, missing }
  info(string.format("complete at difficulty %d: %s, %d / %d (%d piece(s), %d chain board(s)), first missing %s", d,
    tostring(done), have, total, #BOARD, #chains, missing or "-"))
  return done, have, total, missing
end

--- CMND_VRFW_CHRONICLE_PIECE_CLEARED(piece, difficulty): whether board piece `piece` (a board piece or a route node)
--- was cleared at difficulty `difficulty` (default 2); false when the board does not list it.
function Chronicle.PieceCleared(piece, d)
  board()
  local slot = SLOT_OF[u32(piece)]
  return slot ~= nil and Chronicle.Cleared(slot, math.floor(tonumber(d) or 2))
end

-- The eventType of a board piece that holds a match, and the match difficulty context of its battles.
local PIECE_CONTEXT = { [0] = "route", [5] = "gate" }

-- game id -> { { id, context }, … } of the board's match pieces that play it, read once from the board's tables.
local function game_pieces()
  if GAME_PIECES ~= nil then return GAME_PIECES end
  local okP, pieces = pcall(VRFW.table.rows, "vsroute/vs_route_piece")
  local okE, events = pcall(VRFW.table.rows, "vsroute/vs_route_piece_event")
  if not okP or not okE or type(pieces) ~= "table" or type(events) ~= "table" then
    error("the board's piece events are not readable (" .. tostring(okP and events or pieces) .. ")")
  end
  GAME_PIECES = {}
  for _, p in ipairs(pieces) do
    local ev, id = tonumber(p.eventType or p[3]) or -1, u32(p.pieceId or p[2])
    local s, n = slice(p.eventInfoRef or p[24])
    if PIECE_CONTEXT[ev] ~= nil and id ~= 0 and s ~= nil then
      for k = s, s + n - 1 do
        local e = events[k + 1]
        local game = type(e) == "table" and u32(e.paramCrc1 or e[1]) or 0
        if game ~= 0 then
          local list = GAME_PIECES[game] or {}
          list[#list + 1] = { id = id, context = PIECE_CONTEXT[ev] }
          GAME_PIECES[game] = list
        end
      end
    end
  end
  return GAME_PIECES
end

--- Whether a board match piece (a board piece or a route node) that plays game `game` was cleared at difficulty `d`
--- (default 2); false when no board piece plays it. An error while the board's tables cannot be read.
function Chronicle.GameCleared(game, d)
  d = math.floor(tonumber(d) or 2)
  if Progress.DIFFICULTY_BITS[d] == nil then return false end
  for _, piece in ipairs(game_pieces()[u32(game)] or {}) do
    if Chronicle.PieceCleared(piece.id, d) then return true end
  end
  return false
end

--- Whether the save holds rank `rank` (an Id) or a better one in a battle of the board match pieces that play game
--- `game`, at any difficulty. An error while the board's tables cannot be read or no active mod declares the rank.
function Chronicle.GameRanked(game, rank)
  local need = VRFW.match_ranks.order(rank)
  if need == nil then error("no active mod declares the rank " .. tostring(rank)) end
  board()
  for _, piece in ipairs(game_pieces()[u32(game)] or {}) do
    local slot = SLOT_OF[piece.id]
    for d in pairs(slot ~= nil and Progress.DIFFICULTY_BITS or {}) do
      local id = VRFW.save.get(string.format("%s%.0f.%.0f", RANK_KEY, slot, d), "")
      local order = type(id) == "string" and id ~= "" and VRFW.match_ranks.order(id) or nil
      if order ~= nil and order >= need then return true end
    end
  end
  return false
end

--- The difficulties of game `game`'s board battles that keep a rank: { { difficulty, open }, … } by difficulty, open =
--- whether the board lets the player play it now; then the match difficulty context of its piece.
function Chronicle.RankedBattles(game)
  local ranks, out, context = {}, {}, nil
  for _, row in pairs(MatchDifficulty.rows()) do
    local d = tonumber(row.Difficulty)
    if d ~= nil and row.Enabled ~= false and (row.Ranked == true or row.ShowRank == true) then ranks[math.floor(d)] = true end
  end
  for d in pairs(Progress.DIFFICULTY_BITS) do
    if ranks[d] then
      local open, of = Chronicle.GameOpen(game, d)
      if open ~= nil then
        out[#out + 1] = { difficulty = d, open = open }
        context = context or of
      end
    end
  end
  table.sort(out, function(a, b) return a.difficulty < b.difficulty end)
  return out, context
end

local function set_of(list)
  local out = {}
  for _, v in ipairs(list) do out[v] = true end
  return out
end

-- The route nodes (VRFW.chronicle_board.route_nodes), read once: { by_piece = { [piece] = node }, opens = { [chain key] =
-- { node, … } }, replaced = { [piece] = true } }.
local function route_nodes()
  if NODES ~= nil then return NODES end
  NODES = { by_piece = {}, opens = {}, replaced = {} }
  for _, n in ipairs(VRFW.chronicle_board.route_nodes()) do
    local node = { piece = u32(n[1]), slot = n[2], first = n[3], chain = n[4], parents = n[6], closed = set_of(n[7]),
      difficulties = set_of(n[9]) }
    NODES.by_piece[node.piece] = node
    for _, key in ipairs(n[5]) do
      NODES.opens[key] = NODES.opens[key] or {}
      table.insert(NODES.opens[key], node)
    end
    if n[8] ~= 0 then NODES.replaced[u32(n[8])] = true end
  end
  return NODES
end

-- Whether every prerequisite of a route node is won: one of the difficulties each names is cleared. The board opens the
-- node then, whatever its lock bits still say (graft route_nodes, VRFW.route_nodes.sync).
local function node_ready(node)
  for _, parent in ipairs(node.parents) do
    local won = false
    for _, d in ipairs(parent[2]) do
      if Chronicle.Cleared(parent[1], d) then won = true break end
    end
    if not won then return false end
  end
  return true
end

-- The route nodes a board group hides now (scripts/board_group.lua), as a set of pieces.
local function hidden_nodes()
  local ok, list = pcall(VRFW.call_script, "BoardGroup.Hidden")
  if not ok or type(list) ~= "table" then return {} end
  local out = {}
  for _, piece in ipairs(list) do out[u32(piece)] = true end
  return out
end

-- Whether difficulty `d` of board piece `p` can be played now; nil when the board does not offer it (a piece a node
-- replaced or a group hides, a chain's node, a difficulty no mod declares for its battles).
local function piece_open(p, d, nodes, hidden)
  local node = nodes.by_piece[p.id]
  local slot = node ~= nil and node.slot or SLOT_OF[p.id]
  if slot == nil or nodes.replaced[p.id] or not MatchDifficulty.exists(p.context, d) then return nil end
  if node == nil then return not Chronicle.Status(KIND_LOCK, slot, d) end
  if node.chain or hidden[p.id] or not node.difficulties[d] or node.closed[d] then return nil end
  return node_ready(node) and (d == node.first or not Chronicle.Status(KIND_LOCK, slot, d))
end

--- Whether the Chronicle board lets the player play game `game` at difficulty `d` now: true or false, then the match
--- difficulty context of the piece that answers (`route` or `gate`); nil when no board piece offers that battle. An
--- error while the board's tables cannot be read.
function Chronicle.GameOpen(game, d)
  d = math.floor(tonumber(d) or -1)
  if Progress.DIFFICULTY_BITS[d] == nil then return nil end
  board()
  local nodes, hidden, open, context = route_nodes(), hidden_nodes(), nil, nil
  for _, p in ipairs(game_pieces()[u32(game)] or {}) do
    local now = piece_open(p, d, nodes, hidden)
    if now ~= nil and not open then open, context = now, p.context end
  end
  return open, context
end

--- Whether the player can enter board chain `key` from the Chronicle board now: some route node that opens it has its
--- prerequisites won; nil when no node of the board opens it.
function Chronicle.ChainOpen(key)
  local hidden, open = hidden_nodes(), nil
  for _, node in ipairs(route_nodes().opens[key] or {}) do
    open = open or (not hidden[node.piece] and node_ready(node))
  end
  return open
end

--- The route node of the Chronicle board that opens board chain `key` (its piece id); nil when none does.
function Chronicle.ChainPiece(key)
  local node = (route_nodes().opens[key] or {})[1]
  return node ~= nil and node.piece or nil
end

--- What the save says of board match piece `piece` (its `event`: 0 a match, 5 a gate): "won" at some difficulty, "open"
--- (some difficulty can be played now) or "closed".
function Chronicle.PieceState(piece, event)
  board()
  local slot = SLOT_OF[piece]
  for d in pairs(slot ~= nil and Progress.DIFFICULTY_BITS or {}) do
    if Chronicle.Cleared(slot, d) then return "won" end
  end
  local nodes, hidden, p = route_nodes(), hidden_nodes(), { id = piece, context = PIECE_CONTEXT[event] }
  for d in pairs(Progress.DIFFICULTY_BITS) do
    if piece_open(p, d, nodes, hidden) then return "open" end
  end
  return "closed"
end

pcall(load, true)
VRFW.on("save:slot_load", function()
  say_reads()
  -- LOGGED stays: every return to the title reloads the slot, and saying again every bit that did not change was
  -- ~650 lines per session (owner log 2026-12-11); a bit another save holds differently is still said
  COMPLETE, BOARD, SLOT_OF = {}, nil, nil
  pcall(load, true)
end)
-- A menu that opens may follow a match won: the completion is read again.
VRFW.on("menu:open:post", function()
  COMPLETE = {}
end)
