--- Library: the set moves that gave way to another one in a card's learn list (VictoryRoadDeluxe.ChangedSetMove), for what a save keeps by move: the board, the move levels and the team builds. Nothing is read or written here.

local M = {}

local _, warn = VRFW.logger("changed set moves")
local u32 = VRFW.ids.unsigned
local D = VRFW.declarations

local PAIRS = nil   -- [move before] = the move now
local OF_CARD = {}  -- [card] = { [move before] = move now }, false when nothing of it changed

local function pairs_of_mods()
  if PAIRS then return PAIRS end
  PAIRS = {}
  local schema, why = D.schema("VictoryRoadDeluxe.ChangedSetMove")
  if not schema then
    warn(why .. ": no set move changes")
    return PAIRS
  end
  for _, d in ipairs(D.load(schema, warn)) do
    local before, now = u32(VRFW.ids.technique(d.v.before)), u32(VRFW.ids.technique(d.v.now))
    if before ~= 0 and now ~= 0 then
      PAIRS[before] = now
    else
      warn(string.format("%s: %s or %s is no technique: left out", d.where, tostring(d.v.before), tostring(d.v.now)))
    end
  end
  return PAIRS
end

--- Whether move `move` gave way to another one for some card.
function M.is_before(move) return pairs_of_mods()[u32(move)] ~= nil end

--- What changed for card `card`: { [move before] = move now }, false when nothing did, nil while its learn list cannot be read.
function M.of(card)
  card = u32(card)
  if OF_CARD[card] ~= nil then return OF_CARD[card] end
  local ok, list = pcall(VRFW.learn.learnset, card)
  if not ok or list == nil then return nil end
  local learns, out = {}, {}
  -- false: a card without a learn list of its own
  for _, e in ipairs(list or {}) do learns[u32(e.move)] = true end
  for before, now in pairs(pairs_of_mods()) do
    if learns[now] and not learns[before] then out[before] = now end
  end
  OF_CARD[card] = next(out) ~= nil and out or false
  return OF_CARD[card]
end

--- Changes the list of moves `moves` in place by `changed` (M.of); a move whose new one is in the list already stays. Answers whether any changed.
function M.in_list(changed, moves)
  local held, any = {}, false
  for _, m in pairs(moves) do held[u32(m)] = true end
  for i, m in pairs(moves) do
    local now = changed[u32(m)]
    if now ~= nil and not held[now] then moves[i], held[now], any = now, true, true end
  end
  return any
end

return M
