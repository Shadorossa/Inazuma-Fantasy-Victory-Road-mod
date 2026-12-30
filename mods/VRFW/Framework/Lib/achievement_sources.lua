-- Library: the achievement progress a save slot already proves (docs/framework/achievements.md §1b): pure counting over
-- the readers the caller gives, so an achievement added after the player's wins still sees them.

local M = {}

--- Internal: the flag block (`Game.RootFlags`) holds one Chronicle clear status byte per board piece save slot
--- (`statusFlagIndex`) from this offset; bit 1 + the difficulty's place in CHRONICLE_DIFFICULTIES is its clear.
M.CHRONICLE_STATUS_OFFSET = 0x15948
--- Internal: the number of retail clear status bytes (slots 0..299).
M.CHRONICLE_STATUS_SIZE = 300
--- Internal: the board difficulties, in the order of their clear bits.
M.CHRONICLE_DIFFICULTIES = { 1, 2, 3, 4, 10, 11 }

-- The start and the count of a slice field ({ start, count }), nil when it is none.
local function slice(v)
  if type(v) ~= "table" then return nil end
  local start, count = tonumber(v.start or v[1]), tonumber(v.count or v[2])
  if start == nil or count == nil then return nil end
  return start, count
end

--- Internal: The board pieces with a save slot, from the rows of vsroute/vs_route_piece and vs_route_piece_event:
--- { { slot = statusFlagIndex, games = { game id (unsigned) … } } … }, one entry per slot (pieces sharing a slot merge
--- their games).
function M.board_pieces(pieces, events)
  local out, by_slot = {}, {}
  for _, p in ipairs(type(pieces) == "table" and pieces or {}) do
    local slot = type(p) == "table" and math.floor(tonumber(p.statusFlagIndex or p[4]) or 0) or 0
    if slot > 0 then
      local piece = by_slot[slot]
      if piece == nil then
        piece = { slot = slot, games = {}, seen = {} }
        by_slot[slot] = piece
        out[#out + 1] = piece
      end
      local start, count = slice(p.eventInfoRef or p[24])
      for k = start or 0, start and start + count - 1 or -1 do
        local ev = type(events) == "table" and events[k + 1] or nil
        local game = type(ev) == "table" and tonumber(ev.paramCrc1 or ev[1]) or nil
        if game ~= nil and game ~= 0 then
          game = VRFW.ids.unsigned(game)
          if not piece.seen[game] then
            piece.seen[game] = true
            piece.games[#piece.games + 1] = game
          end
        end
      end
    end
  end
  for _, piece in ipairs(out) do piece.seen = nil end
  return out
end

--- Internal: The tab of every match the free match lists (free-match-tabs.md §3): { [game id (unsigned)] = tab }, from the
--- rows of soccer/soccer_opponent_info, vsroute/vs_route, vs_route_piece and vs_route_piece_event. A row whose category
--- has a tab in `fixed` ({ [category] = tab }) goes there; any other to the `routeType` of the first board piece that
--- holds its match. A piece of `board_type` (it names no tab) counts under the lowest tab its route's pieces name.
function M.free_match_tabs(opponents, routes, pieces, events, fixed, board_type)
  local route_tab, tab_of = {}, {}
  for _, route in ipairs(routes) do
    local start, count = slice(route.pieceInfo)
    local tab = nil
    for k = 1, count or 0 do
      local kind = tonumber(pieces[start + k] and pieces[start + k].routeType)
      if kind ~= nil and kind ~= board_type and (tab == nil or kind < tab) then tab = kind end
    end
    for k = 1, count or 0 do route_tab[start + k] = tab end
  end
  for index, piece in ipairs(pieces) do
    local tab = tonumber(piece.routeType)
    if tab == board_type then tab = route_tab[index] end
    local start, count = slice(piece.eventInfoRef)
    for k = 1, tab ~= nil and count or 0 do
      local game = events[start + k] and tonumber(events[start + k].paramCrc1) or 0
      if game ~= 0 then
        game = VRFW.ids.unsigned(game)
        if tab_of[game] == nil then tab_of[game] = tab end
      end
    end
  end
  local listed = {}
  for _, row in ipairs(opponents) do
    local game = VRFW.ids.unsigned(tonumber(row.battleId) or 0)
    local tab = fixed[tonumber(row.category) or 0] or tab_of[game]
    if game ~= 0 and listed[game] == nil then listed[game] = tab end
  end
  return listed
end

--- Internal: True when the save shows board piece save slot `slot` won. `read`: { status(slot) -> the retail clear
--- status byte or nil, own_mask(slot) -> the clear mask of the own-clear difficulties (route_clear.<slot>) or 0,
--- rank_order(slot, difficulty) -> the Order of the best rank saved for that row or nil }. `filter.rank_need` (an
--- Order): won with at least that rank on one of `filter.difficulties` (default every board difficulty); without it,
--- won at any difficulty.
function M.piece_won(slot, read, filter)
  if filter ~= nil and filter.rank_need ~= nil then
    for _, d in ipairs(filter.difficulties or M.CHRONICLE_DIFFICULTIES) do
      local order = read.rank_order(slot, d)
      if order ~= nil and order >= filter.rank_need then return true end
    end
    return false
  end
  return (tonumber(read.status(slot)) or 0) ~= 0 or (tonumber(read.own_mask(slot)) or 0) ~= 0
end

--- Internal: The keys the save proves won over the board `pieces` (M.board_pieces): with `picked` (game id -> key, an
--- achievement's `games`), the key of every picked game on a won piece; without, one key per won piece
--- ("piece.<slot>"). Answers the key set and its size.
function M.chronicle_keys(pieces, picked, read, filter)
  local keys, total = {}, 0
  local function add(key)
    if not keys[key] then
      keys[key] = true
      total = total + 1
    end
  end
  for _, piece in ipairs(pieces) do
    if picked ~= nil then
      local mine = {}
      for _, game in ipairs(piece.games) do
        if picked[game] ~= nil then mine[#mine + 1] = picked[game] end
      end
      if #mine > 0 and M.piece_won(piece.slot, read, filter) then
        for _, key in ipairs(mine) do add(key) end
      end
    elseif M.piece_won(piece.slot, read, filter) then
      add("piece." .. piece.slot)
    end
  end
  return keys, total
end

--- Internal: The picked keys (game id -> key) that no board piece holds: no board square plays their matches.
function M.keys_off_board(pieces, picked)
  local on_board, off = {}, {}
  for _, piece in ipairs(pieces) do
    for _, game in ipairs(piece.games) do
      if picked[game] ~= nil then on_board[picked[game]] = true end
    end
  end
  for _, key in pairs(picked) do
    if not on_board[key] then off[key] = true end
  end
  local list = {}
  for key in pairs(off) do list[#list + 1] = key end
  table.sort(list)
  return list
end

--- Internal: Takes the games whose key is one of `keys` out of `picked` (game id -> key) and gives back how many keys
--- went.
function M.drop_keys(picked, keys)
  local drop, gone = {}, 0
  for _, key in ipairs(keys) do drop[key] = true end
  for game, key in pairs(picked) do
    if drop[key] then picked[game] = nil end
  end
  for _ in pairs(drop) do gone = gone + 1 end
  return gone
end

--- Internal: Adds the keys of `from` to the set `into`; answers the size of `into` and whether it grew.
function M.merge(into, from)
  local grew, total = false, 0
  for key in pairs(from) do
    if not into[key] then
      into[key] = true
      grew = true
    end
  end
  for _ in pairs(into) do total = total + 1 end
  return total, grew
end

--- Internal: The progress to keep from what a source proves now (`n`) and the saved progress: a measured count
--- (`measured`: a collection, a shared state) is kept as it is now, a save count never drops below the saved one;
--- both stop at `goal`. Answers the progress and whether it reaches the goal.
function M.settle(measured, saved, n, goal)
  local progress = measured and n or math.max(tonumber(saved) or 0, n)
  progress = math.min(progress, goal)
  return progress, progress >= goal
end

return M
