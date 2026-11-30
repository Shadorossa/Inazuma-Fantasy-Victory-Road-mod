-- Advanced: The saved progress of the chain boards (docs/framework/chain-board.md §2) read in a script VM: the best rank
-- of each match tile of a declared `[[VRFW.Chain]]`, straight from the save slot, as the menu side's VRFW.chain reads it.

local M = {}

-- The libraries this one reads, required at first use (a library only defines while it loads).
local function team_ids()
  return require "lib/teams/ids"
end

local function match_rank()
  return require "lib/match/rank"
end

local _, warn = VRFW.logger("VRFW.chain_progress")

-- The keys of the team files a board needs: the chain's name and its tiles in declaration order (the saved progress
-- has one character per tile in that order).
local BOARD_KEYS = { "VRFW.Chain.Name", "VRFW.Chain.Tile.Id", "VRFW.Chain.Tile.Kind", "VRFW.Chain.Tile.Links" }
-- The save keys of a chain (owner VRFW): `chain.<key>` the marks, `chain.<key>.ranks` the Ids of the `r` marks.
local SAVE_PREFIX, RANKS_SUFFIX = "chain.", ".ranks"
-- The marks of the saved progress: not done, and a win kept as a declared rank Id in the ranks key.
local MARK_NOT_DONE, MARK_DECLARED_RANK = "0", "r"
local KIND_START, KIND_MATCH = "start", "match"

local boards = nil -- chain key -> { start = tile index, links = { [tile] = { tile, … } }, matches = { tile index, … } }

-- One board from a declared chain: its tiles' links both ways (by tile index), its start and its match tiles.
local function board_of(chain)
  local index, links, matches, start = {}, {}, {}, nil
  for t, tile in ipairs(chain.Tile) do
    if type(tile) == "table" and type(tile.Id) == "string" then index[tile.Id] = t end
    links[t] = {}
  end
  for t, tile in ipairs(chain.Tile) do
    if type(tile) == "table" then
      if tile.Kind == KIND_START then start = start or t end
      if tile.Kind == KIND_MATCH then matches[#matches + 1] = t end
      for _, id in ipairs(type(tile.Links) == "table" and tile.Links or {}) do
        local j = index[id]
        if j ~= nil then
          table.insert(links[t], j)
          table.insert(links[j], t)
        end
      end
    end
  end
  if start == nil then return nil end
  return { start = start, links = links, matches = matches }
end

-- Every board chain of the active mods by key `<mod>.<Name>`, read once (the first declaration of a key kept).
local function load()
  boards = {}
  local ok, files = pcall(VRFW.files.declarations, team_ids().TEAM_TYPE, BOARD_KEYS)
  if not ok then
    warn("chain boards not read: " .. tostring(files))
    return
  end
  for _, file in ipairs(files) do
    local data = type(file.data) == "table" and file.data or {}
    local chains = type(data.VRFW) == "table" and data.VRFW.Chain or nil
    for _, chain in ipairs(type(chains) == "table" and chains or {}) do
      if type(chain) == "table" and type(chain.Name) == "string" and type(chain.Tile) == "table" then
        local key = tostring(file.mod) .. "." .. chain.Name
        if boards[key] == nil then boards[key] = board_of(chain) end
      end
    end
  end
end

-- The tiles whose saved mark joins the start through marked tiles (a mark cut off from the start reads as not done).
local function live_marks(board, marks)
  local live, todo = { [board.start] = true }, { board.start }
  while #todo > 0 do
    local t = table.remove(todo)
    for _, j in ipairs(board.links[t]) do
      local mark = marks:sub(j, j)
      if not live[j] and mark ~= MARK_NOT_DONE and mark ~= "" then
        live[j] = true
        todo[#todo + 1] = j
      end
    end
  end
  return live
end

-- tile index -> the declared rank Id kept for its `r` mark.
local function declared_ranks(key)
  local ranks, saved = {}, VRFW.save.get(SAVE_PREFIX .. key .. RANKS_SUFFIX, "")
  for t, id in tostring(saved or ""):gmatch("(%d+)=([^;]+)") do ranks[tonumber(t)] = id end
  return ranks
end

--- Advanced: The best rank Id of each match tile of chain `key` (`<mod>.<Name>`) in the active save slot, in tile order
--- (nil = not won), and the number of match tiles; nil and why when no active mod declares that board chain.
--- Call: in a handler (not while the script loads).
function M.match_ranks(key)
  if boards == nil then load() end
  local board = boards[key]
  if board == nil then return nil, "no active mod declares the chain board " .. tostring(key) end
  local marks = VRFW.save.get(SAVE_PREFIX .. key, "")
  marks = type(marks) == "string" and marks or ""
  local live, ranks, declared = live_marks(board, marks), {}, nil
  for i, t in ipairs(board.matches) do
    local mark = marks:sub(t, t)
    if live[t] and mark == MARK_DECLARED_RANK then
      declared = declared or declared_ranks(key)
      ranks[i] = declared[t]
    elseif live[t] then
      ranks[i] = match_rank().LEGACY[tonumber(mark) or 0]
    end
  end
  return ranks, #board.matches
end

--- Advanced: Whether match tile `tile` (1-based, declaration order) of chain `key` (`<mod>.<Name>`) is won in the active
--- save slot (a win mark joined to the start); false when no active mod declares that board chain.
--- Call: in a handler (not while the script loads).
function M.tile_won(key, tile)
  if boards == nil then load() end
  local board = boards[key]
  if board == nil then return false end
  local marks = VRFW.save.get(SAVE_PREFIX .. key, "")
  marks = type(marks) == "string" and marks or ""
  local mark = marks:sub(tile, tile)
  return mark ~= "" and mark ~= MARK_NOT_DONE and live_marks(board, marks)[tile] == true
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
  if boards == nil then load() end
  local picked, keys, unmatched = {}, {}, {}
  for _, selector in ipairs(selectors) do
    local prefix, found = selector_prefix(selector), false
    for key in pairs(boards) do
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
