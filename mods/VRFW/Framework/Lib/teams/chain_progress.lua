-- Advanced: The saved progress of the chain boards (docs/framework/chain-board.md §2) read in a script VM: the best rank
-- of each match tile of a built `VRFW.Chain` board (its tile ids from VRFW.chains), straight from the save slot, as the
-- menu side's VRFW.chain reads it.

local M = {}

-- The save keys of a chain (owner VRFW): `chain.<key>` the marks, `chain.<key>.ranks` the Ids of the `r` marks, each
-- a map `<tile id>=<value>;…` (docs/framework/chain-board.md §2).
local SAVE_PREFIX, RANKS_SUFFIX = "chain.", ".ranks"
-- The marks of the saved progress: not done, and a win kept as a declared rank Id in the ranks key.
local MARK_NOT_DONE, MARK_DECLARED_RANK = "0", "r"
local KIND_MATCH = "match"

local function match_rank()
  return require "lib/match/rank"
end

local boards = {} -- chain key -> { start, ids = { [tile] = id }, index = { [id] = tile }, links, matches } or false

-- The built board of chain `key` (VRFW.chains, the team build's tile ids), read once; nil when no chain has it.
local function board_of(key)
  if boards[key] == nil then
    local built = VRFW.chains.board(key)
    if built == nil then
      boards[key] = false
    else
      local b = { start = built.start, ids = {}, index = {}, links = {}, matches = {} }
      for t, tile in ipairs(built.tiles) do
        b.ids[t], b.index[tile.id], b.links[t] = tile.id, t, tile.links
        if tile.kind == KIND_MATCH then b.matches[#b.matches + 1] = t end
      end
      boards[key] = b
    end
  end
  return boards[key] or nil
end

-- A saved map `<tile id>=<value>;…` of board `board` as tile index -> value (a saved id the board lacks is skipped).
local function saved_by_tile(board, text)
  local by_id, out = {}, {}
  for id, value in tostring(text or ""):gmatch("([^;=]+)=([^;]*)") do by_id[id] = value end
  for t, id in pairs(board.ids) do out[t] = by_id[id] end
  return out
end

-- The saved marks of chain `key` on `board`: tile index -> mark (a tile not done has none).
local function saved_marks(board, key)
  return saved_by_tile(board, VRFW.save.get(SAVE_PREFIX .. key, ""))
end

-- The tiles whose saved mark joins the start through marked tiles (a mark cut off from the start reads as not done).
local function live_marks(board, marks)
  local live, todo = { [board.start] = true }, { board.start }
  while #todo > 0 do
    local t = table.remove(todo)
    for _, j in ipairs(board.links[t]) do
      local mark = marks[j]
      if not live[j] and mark ~= nil and mark ~= MARK_NOT_DONE and mark ~= "" then
        live[j] = true
        todo[#todo + 1] = j
      end
    end
  end
  return live
end

-- tile index -> the declared rank Id kept for its `r` mark.
local function declared_ranks(board, key)
  return saved_by_tile(board, VRFW.save.get(SAVE_PREFIX .. key .. RANKS_SUFFIX, ""))
end

--- Advanced: The best rank Id of each match tile of chain `key` (`<mod>.<Name>`) in the active save slot, in tile order
--- (nil = not won), and the number of match tiles; nil and why when no active mod declares that board chain.
--- Call: in a handler (not while the script loads).
function M.match_ranks(key)
  local board = board_of(key)
  if board == nil then return nil, "no active mod declares the chain board " .. tostring(key) end
  local marks = saved_marks(board, key)
  local live, ranks, declared = live_marks(board, marks), {}, nil
  for i, t in ipairs(board.matches) do
    local mark = marks[t]
    if live[t] and mark == MARK_DECLARED_RANK then
      declared = declared or declared_ranks(board, key)
      ranks[i] = declared[t]
    elseif live[t] then
      ranks[i] = match_rank().LEGACY[tonumber(mark or "") or 0]
    end
  end
  return ranks, #board.matches
end

--- Advanced: Whether the match tile with id `id` of chain `key` (`<mod>.<Name>`) is won in the active save slot (a win
--- mark joined to the start); false when no active mod declares that board chain or tile.
--- Call: in a handler (not while the script loads).
function M.tile_won(key, id)
  local board = board_of(key)
  local tile = board ~= nil and board.index[id] or nil
  if tile == nil then return false end
  local marks = saved_marks(board, key)
  local mark = marks[tile]
  return mark ~= nil and mark ~= "" and mark ~= MARK_NOT_DONE and live_marks(board, marks)[tile] == true
end

-- The text before a selector's trailing wildcard (nil for a selector without one).
local SELECTOR_WILDCARD = "*"
local function selector_prefix(selector)
  if selector:sub(-#SELECTOR_WILDCARD) ~= SELECTOR_WILDCARD then return nil end
  return selector:sub(1, -#SELECTOR_WILDCARD - 1)
end

--- Advanced: The board chain keys of the active mods that `selectors` pick, sorted: a selector is a key `<mod>.<Name>`
--- or a key prefix ending in `*` (`<mod>.go_*`: every board chain whose readable name starts with `go_`);
--- also the selectors that pick no declared board (empty when every selector picks one).
--- Call: in a handler (not while the script loads).
function M.select_keys(selectors)
  local declared = VRFW.chains.keys()
  local picked, keys, unmatched = {}, {}, {}
  for _, selector in ipairs(selectors) do
    local prefix, found = selector_prefix(selector), false
    for _, key in ipairs(declared) do
      if (prefix ~= nil and key:sub(1, #prefix) == prefix) or key == selector then
        found = true
        if not picked[key] then
          picked[key] = true
          keys[#keys + 1] = key
        end
      end
    end
    if not found then unmatched[#unmatched + 1] = selector end
  end
  table.sort(keys)
  return keys, unmatched
end

return M
