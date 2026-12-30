-- The Draft's picks: the formation, the candidates of a place, a pick, and the stored roster of a running draft.
local Shared = require "lib/battle_bay/draft/context"
local CANDIDATES = Shared.CANDIDATES
local POS_ANY = Shared.POS_ANY
local POS_GK = Shared.POS_GK
local POS_DF = Shared.POS_DF
local STAFF = Shared.STAFF
local BLOB = Shared.BLOB
local info = Shared.info
local warn = Shared.warn
local DECL = Shared.DECL
local formation_places = Shared.formation_places
local slot_specs = Shared.slot_specs
local new_draft = Shared.new_draft
local draft_slots = Shared.draft_slots
local moves_doc = Shared.moves_doc
local moves_from_doc = Shared.moves_from_doc
local person_of = Shared.person_of
local persons_by_pos = Shared.persons_by_pos

-- staff kinds take their candidates from the staff list, every other place from the players
local function is_staff_kind(pos)
  return pos == STAFF.coach or pos == STAFF.manager
end

-- Draft `d` plays formation `id` (0 = the team's own); the offer of a place whose position changes goes.
local function draft_formation(d, pool, id)
  local own = id == 0 or id == pool.formation
  local slots = pool.slots
  if not own then
    local ok, places = pcall(formation_places, id)
    if not ok then
      return nil, tostring(places)
    end
    ok, slots = pcall(slot_specs, DECL, places)
    if not ok then
      return nil, tostring(slots)
    end
  end
  local old = draft_slots(d, pool)
  for k, s in ipairs(slots) do
    if old[k] and old[k].pos ~= s.pos then
      d.offers[k] = nil
    end
  end
  d.formation, d.slots = not own and id or nil, not own and slots or nil
  return true
end

-- a draft of stored picks (its formation and its random moves, `moves` as the roster document keeps them, when given)
local function draft_from_picks(picks, pool, formation, moves)
  local d = new_draft(VRFW.random(Shared.RANDOM_NAME, { 0 }), #picks)
  d.moves = moves_from_doc(moves)
  for k, id in ipairs(picks) do
    d.picks[k] = id
  end
  if pool and formation and formation ~= 0 and not draft_formation(d, pool, formation) then
    warn("stored formation " .. VRFW.ids.hex_text(formation) .. " not readable: the team's own formation")
  end
  return d
end

local function filled(d)
  local n = 0
  for k = 1, d.n do
    if d.picks[k] then
      n = n + 1
    end
  end
  return n
end

local function done(d)
  return filled(d) == d.n
end

-- the persons picked for the places of `slots` that take from the same list as a place of kind `pos` (players or staff)
local function picked_persons(d, slots, pos)
  local out = {}
  for kk = 1, d.n do
    local id = d.picks[kk]
    if id and slots[kk] and is_staff_kind(slots[kk].pos) == is_staff_kind(pos) then
      out[person_of(id)] = true
    end
  end
  return out
end

-- per position: the persons still free minus the open places of that position
local function spare_players(d, pool)
  local slots = draft_slots(d, pool)
  local left = persons_by_pos(pool.players, picked_persons(d, slots, POS_ANY))
  for kk, s in ipairs(slots) do
    if not d.picks[kk] and s.pos >= POS_GK and s.pos <= POS_DF then
      left[s.pos] = (left[s.pos] or 0) - 1
    end
  end
  return left
end

-- up to `n` cards of the entries `cards` for which `take(p)` holds, one per person: every person as likely, whatever
-- number of versions he has, then one of his versions at random
local function draw_persons(rng, cards, take, n)
  local by, persons = {}, {}
  for _, p in ipairs(cards) do
    if take(p) then
      local l = by[p.chara]
      if not l then
        l = {}
        by[p.chara] = l
        persons[#persons + 1] = p.chara
      end
      l[#l + 1] = p.param
    end
  end
  rng:shuffle(persons)
  local out = {}
  for i = 1, math.min(n, #persons) do
    local l = by[persons[i]]
    out[i] = l[rng:int(1, #l)]
  end
  return out
end

-- the open starter places of `slots` by position: { [position] = the first one's index }
local function open_starters(d, slots)
  local out = {}
  for k, s in ipairs(slots) do
    if s.slot >= 0 and s.slot < Shared.STARTERS and not d.picks[k] and out[s.pos] == nil then
      out[s.pos] = k
    end
  end
  return out
end

-- The captain's pack of draft `d`: cards of any position, one per person, dealt once. Empty when the draft has a pick
-- already or starts without a captain ([config.draft] captain_first).
local function captain_candidates(d, pool)
  if not Shared.CFG.captain_first or d.captain or next(d.picks) ~= nil then
    return {}
  end
  local places = open_starters(d, draft_slots(d, pool))
  if not d.captain_offer then
    d.captain_offer = draw_persons(d.rng, pool.players, function(p)
      return places[p.pos] ~= nil
    end, CANDIDATES)
    for _, id in ipairs(d.captain_offer) do
      d.shown[id] = true
    end
  end
  local of = {}
  for _, p in ipairs(pool.players) do
    of[p.param] = p
  end
  local out = {}
  for _, id in ipairs(d.captain_offer) do
    if of[id] and places[of[id].pos] then
      out[#out + 1] = of[id]
    end
  end
  return out
end

-- Candidate `i` (0-based) of the captain's pack taken: he plays on the first open starter place of his position -> the
-- place's index, the place, the card; nil, why.
local function captain_pick(d, pool, i)
  local offer = captain_candidates(d, pool)
  local p = offer[i + 1]
  if not p then
    return nil, "captain " .. i .. " of " .. #offer
  end
  local slots = draft_slots(d, pool)
  local k = open_starters(d, slots)[p.pos]
  d.picks[k], d.captain = p.param, p.param
  return k, slots[k], p.param
end

local function candidates(d, pool, k)
  local slots = draft_slots(d, pool)
  local spec = slots[k]
  if not spec or d.picks[k] then
    return {}
  end
  local picked = {}
  for kk = 1, d.n do
    if d.picks[kk] then
      picked[d.picks[kk]] = true
    end
  end
  -- one person per team: a person picked for a place of the same list offers none of his versions
  local persons = picked_persons(d, slots, spec.pos)
  local source = is_staff_kind(spec.pos) and (pool.staff or {}) or pool.players
  local of = {}
  for _, p in ipairs(source) do
    of[p.param] = p
  end
  -- a bench place cannot take the last player of a position that still has open places
  local spare = spec.pos == POS_ANY and spare_players(d, pool) or nil
  local function fits(p)
    return (spec.pos == POS_ANY or p.pos == spec.pos) and not picked[p.param] and not persons[p.chara]
      and (spare == nil or (spare[p.pos] or 0) > 0)
  end
  local offer, offered = {}, {}
  for _, id in ipairs(d.offers[k] or {}) do
    -- a stored card the pool no longer has leaves its place in the pack to a new one
    local p = of[id]
    if p and fits(p) and not offered[p.chara] then
      offer[#offer + 1] = id
      offered[p.chara] = true
    end
  end
  if #offer < CANDIDATES then
    local need = CANDIDATES - #offer
    local fresh = draw_persons(d.rng, source, function(p)
      return fits(p) and not d.shown[p.param] and not offered[p.chara]
    end, need)
    if #fresh < need then
      local got = {}
      for _, id in ipairs(fresh) do
        got[of[id].chara] = true
      end
      local seen = draw_persons(d.rng, source, function(p)
        return fits(p) and d.shown[p.param] and not offered[p.chara] and not got[p.chara]
      end, need - #fresh)
      for _, id in ipairs(seen) do
        fresh[#fresh + 1] = id
      end
    end
    for _, id in ipairs(fresh) do
      d.shown[id] = true
      offer[#offer + 1] = id
    end
  end
  d.offers[k] = offer
  local out = {}
  for i, id in ipairs(offer) do
    out[i] = of[id]
  end
  return out
end

-- Candidate `i` (0-based) of place `k` taken -> the place, the card, the ids its pack offered; nil, why.
local function draft_pick(d, pool, k, i)
  local spec = draft_slots(d, pool)[k]
  if not spec then
    return nil, "no slot " .. (k - 1)
  end
  if d.picks[k] then
    return nil, "slot " .. spec.slot .. " is already picked"
  end
  local offer = candidates(d, pool, k)
  local p = offer[i + 1]
  if not p then
    return nil, "candidate " .. i .. " of " .. #offer
  end
  d.picks[k] = p.param
  d.offers[k] = nil
  local ids = {}
  for n, card in ipairs(offer) do
    ids[n] = card.param
  end
  return spec, p.param, ids
end

-- slot -> id of every place picked
local function draft_roster(d, pool)
  local out = {}
  for k, s in ipairs(pool.slots) do
    if d.picks[k] then
      out[s.slot] = d.picks[k]
    end
  end
  return out
end

-- the squad of a complete draft as the document keeps it for a run
local function squad_doc(pool, d)
  local roster = {}
  for k, s in ipairs(pool.slots) do
    if d.picks[k] then
      roster[#roster + 1] = { s.slot, d.picks[k] }
    end
  end
  return { team = pool.team, roster = roster, formation = d.formation, random_moves = moves_doc(d.moves),
    loadout = Shared.loadout.doc(d), team_name = d.team_name, captain = d.captain }
end

-- the picks of a stored squad in pool order (same team, every place once). Any card of the game counts, whatever the
-- pool offers now (a filter, a locked team); a card the game no longer has gives its place to the tile's own member.
local function squad_picks(squad, r)
  local pool = r.pool
  if VRFW.ids.unsigned(squad.team) ~= pool.team then
    return nil, string.format("team %s (pool team %s)", VRFW.ids.hex_text(squad.team or 0), VRFW.ids.hex_text(pool.team))
  end
  local by, n, entries = {}, 0, 0
  for _, e in ipairs(type(squad.roster) == "table" and squad.roster or {}) do
    entries = entries + 1
    if type(e) == "table" and type(e[1]) == "number" and type(e[2]) == "number" then
      if by[e[1]] == nil then
        n = n + 1
      end
      by[e[1]] = VRFW.ids.unsigned(e[2])
    end
  end
  local staff = 0
  for _, s in ipairs(pool.slots) do
    if is_staff_kind(s.pos) and by[s.slot] == nil then
      by[s.slot] = s.placeholder
      staff = staff + 1
    end
  end
  if n ~= entries or n + staff ~= #pool.slots then
    return nil, entries .. " roster entries for " .. #pool.slots .. " slots"
  end
  local picks = {}
  for _, s in ipairs(pool.slots) do
    local id = by[s.slot]
    if id == nil then
      return nil, "slot " .. s.slot .. " missing"
    end
    if id ~= s.placeholder and not pool.by[id] and not r.src.params[id] then
      warn(string.format("stored squad: slot %d: card %s is not in the game any more: the tile's own member plays", s.slot,
        VRFW.ids.hex_text(id)))
      id = s.placeholder
    end
    picks[#picks + 1] = id
  end
  return picks
end

-- The drafted document of save slot `slot` (the active one when nil), read once.
local function drafted(slot)
  return (Shared.ROSTER_STORE:get(slot or VRFW.slots.active()))
end

-- Stages the drafted document of the active slot after a change; `what` words the change in the log.
local function keep_drafted(doc, what)
  local n = VRFW.slots.active()
  local kept, why = Shared.ROSTER_STORE:put(doc, n)
  if kept then
    info(what .. " (" .. BLOB .. ", slot " .. n .. ")")
  else
    warn(what .. ": " .. BLOB .. " (slot " .. n .. ") not written: " .. tostring(why))
  end
end

-- The drafted squad the run of `mode` plays, nil when none is stored.
local function squad_of(mode, slot)
  local squad = drafted(slot).squads[mode]
  return type(squad) == "table" and squad or nil
end

-- Keeps the draft of session `r` as the squad of the run of `mode`.
local function save_squad(r, mode)
  local doc = drafted()
  doc.squads[mode] = squad_doc(r.pool, r.draft)
  keep_drafted(doc, "drafted squad kept for the " .. mode)
end

-- Forgets the squad of `mode` (`why`: its run is over).
local function drop_squad(mode, why)
  local doc = drafted()
  if doc.squads[mode] ~= nil then
    doc.squads[mode] = nil
    keep_drafted(doc, "drafted squad of the " .. mode .. " dropped (" .. why .. ")")
  end
end

-- The names the later parts of the Draft read.
Shared.draft_formation = draft_formation
Shared.draft_from_picks = draft_from_picks
Shared.filled = filled
Shared.done = done
Shared.candidates = candidates
Shared.draft_pick = draft_pick
Shared.captain_candidates = captain_candidates
Shared.captain_pick = captain_pick
Shared.draft_roster = draft_roster
Shared.squad_picks = squad_picks
Shared.drafted = drafted
Shared.keep_drafted = keep_drafted
Shared.squad_of = squad_of
Shared.save_squad = save_squad
Shared.drop_squad = drop_squad
