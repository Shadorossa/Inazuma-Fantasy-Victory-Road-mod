-- The open draft: one the player still makes, or made and has not played yet. Leaving the grid keeps it in the save slot
-- with the packs it already showed, and the grid finds it as it was; it ends when a run or a free match plays it, so no
-- pack is ever dealt twice. The seed of a draft left with no pick is kept too: its filters may change, its packs not.
local Shared = require "lib/battle_bay/draft/context"
local u32 = VRFW.ids.unsigned
local info = Shared.info
local warn = Shared.warn

-- { place, cards } of every offer in `offers`, the cards under `key`.
local function offers_doc(offers, key)
  local out = {}
  for place, ids in pairs(offers) do
    out[#out + 1] = { place = place, [key] = ids }
  end
  table.sort(out, function(a, b) return a.place < b.place end)
  return out
end

-- The ids of a stored list.
local function ids_of(list)
  local out = {}
  for _, id in ipairs(type(list) == "table" and list or {}) do
    out[#out + 1] = u32(id)
  end
  return out
end

-- The draft on the rows of session `r` as the save slot keeps it.
function Shared.open_doc(r)
  local d = r.draft
  local picks = {}
  for k = 1, d.n do
    if d.picks[k] then
      picks[#picks + 1] = { k, d.picks[k] }
    end
  end
  local shown = {}
  for id in pairs(d.shown) do
    shown[#shown + 1] = id
  end
  table.sort(shown)
  return { team = r.pool.team, words = d.words, filters = d.filters, picks = picks, shown = shown, offers = offers_doc(d.offers, "cards"),
    formation = d.formation, formations = d.fm_offer, random_moves = Shared.moves_doc(d.moves),
    loadout = Shared.loadout.doc(d), tactic_offers = offers_doc(d.tactic_offers, "tactics"),
    captain = d.captain }
end

-- The seed of the draft that waits in the save slot, nil when none does.
function Shared.open_words()
  local open = Shared.drafted().open
  return type(open) == "table" and type(open.words) == "table" and #open.words > 0 and open.words or nil
end

-- The draft stored in `open`, its unseen packs drawn from its seed and its number of picks.
local function draft_of(r, open)
  local words = {}
  for i, w in ipairs(open.words) do
    words[i] = w
  end
  words[#words + 1] = #open.picks
  local d = Shared.new_draft(VRFW.random(Shared.RANDOM_NAME, words), #r.pool.slots)
  d.words, d.filters = open.words, open.filters
  d.moves = Shared.moves_from_doc(open.random_moves)
  if type(open.formation) == "number" then
    local ok, why = Shared.draft_formation(d, r.pool, u32(open.formation))
    if not ok then
      warn("open draft: formation not readable (" .. tostring(why) .. "): the team's own")
    end
  end
  for _, id in ipairs(ids_of(open.shown)) do
    d.shown[id] = true
  end
  for _, p in ipairs(open.picks) do
    local id = u32(p[2])
    if r.pool.by[id] or r.src.params[id] then
      d.picks[p[1]] = id
      d.shown[id] = true
    else
      warn(string.format("open draft: place %d: card %s is not in the game any more: open again", p[1], VRFW.ids.hex_text(id)))
    end
  end
  for _, offer in ipairs(open.offers) do
    d.offers[offer.place] = ids_of(offer.cards)
    for _, id in ipairs(d.offers[offer.place]) do
      d.shown[id] = true
    end
  end
  d.captain = type(open.captain) == "number" and u32(open.captain) or nil
  d.fm_offer = open.formations and ids_of(open.formations) or nil
  Shared.loadout.from_doc(d, open.loadout)
  for _, offer in ipairs(open.tactic_offers) do
    d.tactic_offers[offer.place] = ids_of(offer.tactics)
  end
  return d
end

-- The draft that waits in the save slot back on the rows of session `r` (nothing when one is on them, or none waits).
function Shared.take_open(r)
  local open = Shared.drafted().open
  if Shared.is_open(r) or type(open) ~= "table" or type(open.picks) ~= "table" or #open.picks == 0
      or u32(open.team or 0) ~= r.pool.team then
    return
  end
  Shared.restore(r)
  Shared.open_pool(r)
  if open.filters then
    Shared.use_players(r, Shared.filtered_players(r.src, open.filters))
  end
  local ok, d = pcall(draft_of, r, open)
  if not ok then
    warn("open draft unreadable: " .. tostring(d))
    return
  end
  r.draft = d
  local n, why = Shared.apply(r, Shared.draft_roster(d, r.pool))
  if not n then
    warn("open draft not written on the rows: " .. tostring(why))
    Shared.restore(r)
    return
  end
  Shared.set_phase(r, Shared.done(d) and Shared.COMPLETE or Shared.PICKING)
  Shared.sync_leader("open draft")
  info(string.format("open draft back (%d/%d picks)", Shared.filled(d), d.n))
end
