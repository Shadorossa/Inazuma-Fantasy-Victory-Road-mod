-- The Draft screen's commands: the filters, begin, places, candidates, picks, formations and abandon.
local Shared = require "lib/battle_bay/draft/context"
local POS_GK = Shared.POS_GK
local STARTERS = Shared.STARTERS
local PICKING = Shared.PICKING
local COMPLETE = Shared.COMPLETE
local PHASE_NAME = Shared.PHASE_NAME
local FILTER_ROWS = Shared.FILTER_ROWS
local FILTERS = Shared.FILTERS
local info = Shared.info
local warn = Shared.warn
local err = Shared.err
local CFG = Shared.CFG
local position_class = Shared.position_class
local formation_lists = Shared.formation_lists
local formation_places = Shared.formation_places
local use_players = Shared.use_players
local new_draft = Shared.new_draft
local draft_slots = Shared.draft_slots
local draft_formation = Shared.draft_formation
local filled = Shared.filled
local done = Shared.done
local candidates = Shared.candidates
local draft_pick = Shared.draft_pick
local captain_candidates = Shared.captain_candidates
local captain_pick = Shared.captain_pick
local draft_roster = Shared.draft_roster
local set_phase = Shared.set_phase
local with = Shared.with
local apply = Shared.apply
local restore = Shared.restore
local session_slots = Shared.session_slots
local sync_leader = Shared.sync_leader
local open_pool = Shared.open_pool
local filters_load = Shared.filters_load
local filters_save = Shared.filters_save
local filter_step = Shared.filter_step
local filtered_players = Shared.filtered_players
local slots_feasible = Shared.slots_feasible
local formation_slots = Shared.formation_slots
local pool_formations = Shared.pool_formations
local pool_fillable = Shared.pool_fillable
local new_moves = Shared.new_moves

-- The random moves row as the panel shows it: on while «Chaos mode» is on (which holds it), else its own value.
local function random_moves_shown()
  return FILTERS.chaos == 1 and 1 or FILTERS.random_moves
end

-- row (-1 = read), dir -> ok, the row values, the filtered pool fills a draft, its size. While «Chaos mode» is on the
-- random moves row shows on and does not change; its own value comes back when chaos goes off.
function VictoryRoadDeluxe.BattleBayDraftFilters(row, dir)
  local r = with()
  if not r then
    return false
  end
  filters_load()
  open_pool(r)
  row, dir = Shared.int(row, -1), Shared.int(dir, 0)
  for i, key in ipairs(FILTER_ROWS) do
    local held = key == "random_moves" and FILTERS.chaos == 1
    filter_step(key, (i - 1 == row and not held) and dir or 0)
  end
  local players = filtered_players(r.src, FILTERS)
  local fine = pool_fillable(r, players)
  return true, FILTERS.scouts, FILTERS.gender, random_moves_shown(), FILTERS.chaos, fine, #players
end

function VictoryRoadDeluxe.BattleBayDraftBegin(filtered)
  local r = with()
  local total = nil
  if r then
    open_pool(r)
    local start_formation, filters = nil, nil
    local players = r.pool.players
    local random_moves, chaos = false, false
    if Shared.int(filtered, 0) == 1 then
      filters_load()
      players = filtered_players(r.src, FILTERS)
      local fine, alt = pool_fillable(r, players)
      if not fine then
        warn(string.format("the filters leave %d players: not enough for a draft", #players))
        return false, 0
      end
      start_formation = alt
      filters = { scouts = FILTERS.scouts, gender = FILTERS.gender }
      filters_save()
      random_moves = random_moves_shown() == 1
      chaos = FILTERS.chaos == 1
    end
    -- a draft left before it was played gives its seed to the next one: leaving deals no new packs
    local words = Shared.open_words()
    if not words then
      local n = Shared.BEGUN
      Shared.BEGUN = Shared.BEGUN + 1
      -- a menu draw, not match play: without a [config.campaign] seed the clock makes each draft differ
      words = CFG.seed ~= 0 and { CFG.seed, n } or { n, VRFW.now_ms() }
    end
    local ok, why = restore(r)
    if ok then
      use_players(r, players)
      r.draft = new_draft(VRFW.random(Shared.RANDOM_NAME, words), #r.pool.slots)
      r.draft.words, r.draft.filters = words, filters
      r.draft.moves = random_moves and new_moves(words, chaos) or nil
      if start_formation then
        draft_formation(r.draft, r.pool, start_formation)
      end
      set_phase(r, PICKING)
      total = #r.pool.slots
      info(string.format("begin (seed %s, %d picks, %d players, random moves %s%s)", table.concat(words, ":"), total,
        #r.pool.players, r.draft.moves and VRFW.ids.hex_text(r.draft.moves.seed) or "off",
        r.draft.moves and r.draft.moves.chaos and ", chaos" or ""))
    else
      err("cannot begin, roster rows of " .. VRFW.ids.hex_text(r.pool.team) .. ": " .. tostring(why))
    end
  end
  if total then
    sync_leader("begin")
  end
  return total ~= nil, total or 0
end

function VictoryRoadDeluxe.BattleBayDraftSlots()
  local r = with()
  if not r then
    return false
  end
  return true, #r.pool.slots
end

-- [config.draft.roles]: { [positionId] = { left text id, right text id } } (one text for both sides unless the entry
-- names a left and a right one), read once.
local ROLE_TEXTS = nil
local function role_texts(role)
  if ROLE_TEXTS == nil then
    ROLE_TEXTS = {}
    for _, e in ipairs(VRFW.config("draft.roles.role", {})) do
      local id = type(e) == "table" and tonumber(e.position_id) or nil
      local left = type(e) == "table" and (e.text or e.left) or nil
      local right = type(e) == "table" and (e.text or e.right) or nil
      if id and type(left) == "string" and type(right) == "string" then
        ROLE_TEXTS[math.floor(id)] = { VRFW.crc32(left), VRFW.crc32(right) }
      else
        warn("[draft.roles] entry " .. tostring(id) .. ": needs position_id and text (or left and right): left out")
      end
    end
  end
  local t = role ~= nil and ROLE_TEXTS[role] or nil
  if t then
    return t[1], t[2]
  end
  return 0, 0
end

-- (place) -> ok, slot, position class, x, y, pick, placeholder, the place's role label text ids (left side, right side;
-- 0 = none: the bench, the staff, a role [config.draft.roles] does not name), whether the captain is on it
function VictoryRoadDeluxe.BattleBayDraftSlot(k)
  k = Shared.int(k, -1)
  local r = with()
  local e = r and k >= 0 and session_slots(r)[k + 1]
  if not e then
    return false
  end
  local s = e.spec
  local left, right = role_texts(s.role)
  return true, s.slot, s.pos, s.x, s.y, e.pick or 0, s.placeholder, left, right,
    e.pick ~= nil and e.pick == r.draft.captain
end

local PLACES = {}

function VictoryRoadDeluxe.BattleBayDraftFormationPlace(formation, slot)
  local id = VRFW.ids.unsigned(formation)
  slot = Shared.int(slot, -1)
  if id == 0 or slot < 0 then
    return false
  end
  local places = PLACES[id]
  if places == nil then
    local ok, got = pcall(formation_places, id)
    places = ok and got or false
    PLACES[id] = places
    if not ok then
      warn("formation place: " .. tostring(got))
    end
  end
  local p = places and places[slot]
  if not p then
    return false
  end
  return true, p.pos, p.x, p.y
end

function VictoryRoadDeluxe.BattleBayDraftCandidates(k)
  k = Shared.int(k, -1)
  local r = with()
  if not r or r.phase ~= PICKING or k < 0 or not r.draft then
    return false
  end
  local spec = draft_slots(r.draft, r.pool)[k + 1]
  if not spec then
    return false
  end
  local list = candidates(r.draft, r.pool, k + 1)
  if #list == 0 then
    return false
  end
  local out = { true, k, spec.slot, spec.pos, #list }
  for _, p in ipairs(list) do
    out[#out + 1] = p.param
    out[#out + 1] = p.pos
    out[#out + 1] = p.team or 0   -- staff cards come from no squad: 0, no crest
  end
  return table.unpack(out)
end

-- A write of new picks failed: the picks of `taken` (place -> the pack it was taken from) go back to their packs, the
-- draft stays open with the others.
local function undo_picks(r, taken)
  for k, ids in pairs(taken) do
    r.draft.picks[k] = nil
    r.draft.offers[k] = ids
  end
  local ok, why = apply(r, draft_roster(r.draft, r.pool))
  if not ok then
    warn("the earlier picks were not written again: " .. tostring(why))
  end
end

function VictoryRoadDeluxe.BattleBayDraftPick(k, i)
  k, i = Shared.int(k, -1), Shared.int(i, -1)
  local r = with()
  local got
  if r then
    local why
    if r.phase ~= PICKING or k < 0 or i < 0 or not r.draft then
      why = string.format("pick %d/%d refused (phase %s)", k, i, PHASE_NAME[r.phase] or tostring(r.phase))
    else
      local spec, id, pack = draft_pick(r.draft, r.pool, k + 1, i)
      if not spec then
        why = id
      else
        local want = draft_roster(r.draft, r.pool)
        local fin, n = done(r.draft), filled(r.draft)
        local ok, aerr = apply(r, want)
        if not ok then
          undo_picks(r, { [k + 1] = pack })
          why = aerr
        else
          if fin then
            set_phase(r, COMPLETE)
          end
          got = { done = fin, slot = spec.slot, id = id, filled = n }
        end
      end
    end
    if got then
      info(string.format("pick %d/%d: slot %d = %s", got.filled, #r.pool.slots, got.slot, VRFW.ids.hex_text(got.id)))
      if got.done then
        info(string.format("complete (%d players on the rows of %s)", #r.pool.slots, VRFW.ids.hex_text(r.pool.team)))
      end
    else
      warn(tostring(why))
    end
  end
  if got then
    sync_leader("pick")
    return true, got.done, got.slot, got.id, got.filled
  end
  return false
end

-- -> ok, candidates, then card, position class, team per candidate: the captain's pack, while the draft waits for one
function VictoryRoadDeluxe.BattleBayDraftCaptains()
  local r = with()
  if not r or r.phase ~= PICKING or not r.draft then
    return false
  end
  local list = captain_candidates(r.draft, r.pool)
  if #list == 0 then
    return false
  end
  local out = { true, #list }
  for _, p in ipairs(list) do
    out[#out + 1] = p.param
    out[#out + 1] = p.pos
    out[#out + 1] = p.team or 0
  end
  return table.unpack(out)
end

-- (candidate) -> ok, place, card: the captain takes a starter place of his position
function VictoryRoadDeluxe.BattleBayDraftCaptainPick(i)
  i = Shared.int(i, -1)
  local r = with()
  if not r or r.phase ~= PICKING or not r.draft or i < 0 then
    warn("captain pick refused (no draft being picked)")
    return false
  end
  local d = r.draft
  local k, spec, id = captain_pick(d, r.pool, i)
  if not k then
    warn("captain pick refused: " .. tostring(spec))
    return false
  end
  local offer = d.offers[k]
  d.offers[k] = nil
  local ok, why = apply(r, draft_roster(d, r.pool))
  if not ok then
    d.captain = nil
    undo_picks(r, { [k] = offer or {} })
    warn("captain pick not written: " .. tostring(why))
    return false
  end
  info(string.format("captain: slot %d = %s", spec.slot, VRFW.ids.hex_text(id)))
  sync_leader("captain")
  return true, k - 1, id
end

local FORMATION_LIST = nil
local SPOT_PRECISION = 100
-- the offer's candidate (0-based) the automatic pick takes, by [config.draft] auto_pick
local AUTO_PICK = {
  random = function(d, offer)
    return d.rng:int(0, #offer - 1)
  end,
}

-- -> ok, done, places filled: every open place, in place order, takes one of the candidates its normal offer shows
function VictoryRoadDeluxe.BattleBayDraftAuto()
  local r = with()
  if not r or r.phase ~= PICKING or not r.draft then
    warn("automatic picks refused (no draft being picked)")
    return false
  end
  local choose = AUTO_PICK[CFG.auto_pick]
  if not choose then
    warn("automatic picks: [config.draft] auto_pick = " .. tostring(CFG.auto_pick) .. " is not a known policy")
    return false
  end
  local d, taken, count = r.draft, {}, 0
  local captains = captain_candidates(d, r.pool)
  local with_captain = #captains > 0
  if with_captain then
    local k = captain_pick(d, r.pool, choose(d, captains))
    taken[k] = {}
    count = 1
  end
  for k = 1, d.n do
    if not d.picks[k] then
      local offer = candidates(d, r.pool, k)
      if #offer == 0 then
        warn("automatic picks: place " .. (k - 1) .. " has no candidate")
        break
      end
      local spec, id, pack = draft_pick(d, r.pool, k, choose(d, offer))
      if not spec then
        warn("automatic picks: " .. tostring(id))
        break
      end
      taken[k] = pack
      count = count + 1
    end
  end
  local fin, total = done(d), filled(d)
  local ok, aerr = apply(r, draft_roster(d, r.pool))
  if not ok then
    if with_captain then
      d.captain = nil
    end
    undo_picks(r, taken)
    warn("automatic picks not written: " .. tostring(aerr))
    return false
  end
  if fin then
    set_phase(r, COMPLETE)
  end
  info(string.format("automatic picks (%s): %d place(s), %d/%d filled", CFG.auto_pick, count, total, d.n))
  sync_leader("auto")
  return true, fin, total
end

local function two_on_one_spot(places, s)
  local seen = {}
  for k = s.start + 1, s.start + s.count do
    local at = places[k] and places[k].offensePos
    if type(at) == "table" and type(at[1]) == "number" and type(at[2]) == "number" then
      local spot = VRFW.value.round(at[1] * SPOT_PRECISION) .. ":" .. VRFW.value.round(at[2] * SPOT_PRECISION)
      if seen[spot] then
        return true
      end
      seen[spot] = true
    end
  end
  return false
end

Shared.formation_list = function()
  if FORMATION_LIST then
    return FORMATION_LIST
  end
  -- The list is kept between starts, so a warm start never reads the formation tables for it.
  FORMATION_LIST = VRFW.derived("draft_formation_list_1", nil, function()
    local forms, places = formation_lists()
    local out, names = {}, {}
    for _, row in ipairs(forms) do
      local s = row.placementInfo
      local id = type(row.formId) == "number" and VRFW.ids.unsigned(row.formId) or 0
      local noun = type(row.nounId) == "number" and VRFW.ids.unsigned(row.nounId) or 0
      if id ~= 0 and type(s) == "table" and s.count == STARTERS and type(s.start) == "number"
          and (noun == 0 or not names[noun]) then
        local keepers, ok = 0, true
        for k = s.start + 1, s.start + s.count do
          local p = places[k]
          if not p or type(p.positionId) ~= "number" then
            ok = false
            break
          end
          if position_class(p.positionId) == POS_GK then
            keepers = keepers + 1
          end
        end
        if ok and keepers == 1 and not two_on_one_spot(places, s) then
          if noun ~= 0 then
            names[noun] = true
          end
          out[#out + 1] = id
        end
      end
    end
    return out
  end)
  info(string.format("%d formations to choose from", #FORMATION_LIST))
  return FORMATION_LIST
end

local FORMATION_OFFER = 5
local function formation_offer(d, list)
  if not d then
    return list
  end
  if not d.fm_offer then
    local pool = {}
    for i, id in ipairs(list) do
      pool[i] = id
    end
    d.rng:shuffle(pool)
    d.fm_offer = {}
    for i = 1, math.min(FORMATION_OFFER, #pool) do
      d.fm_offer[i] = pool[i]
    end
  end
  return d.fm_offer
end

function VictoryRoadDeluxe.BattleBayDraftFormations(start)
  start = math.max(0, Shared.int(start, 0))
  local r = with()
  local ok, list = pcall(Shared.formation_list)
  if not r or not ok then
    if not ok then
      warn("formation list: " .. tostring(list))
    end
    return false
  end
  local current = (r.draft and r.draft.formation) or r.pool.formation
  if not (r.draft and r.draft.fm_offer) and r.pool.players ~= (r.src.base or r.src.all) then
    -- a filtered pool offers the formations it can fill (once: the draft keeps its offer)
    list = pool_formations(list, r.pool.players)
  end
  list = formation_offer(r.draft, list)
  local out = { true, #list, current }
  for i = start + 1, math.min(#list, start + 12) do
    out[#out + 1] = list[i]
  end
  return table.unpack(out)
end

function VictoryRoadDeluxe.BattleBayDraftSetFormation(formation)
  local id = VRFW.ids.unsigned(formation)
  local r = with()
  if not r or (r.phase ~= PICKING and r.phase ~= COMPLETE) or not r.draft or id == 0 then
    return false
  end
  if r.pool.players ~= (r.src.base or r.src.all) then
    -- a filtered pool must still fill the open places in the new formation
    local slots = (id == r.pool.formation) and r.pool.slots or formation_slots(id)
    if not slots or not slots_feasible(slots, r.pool.players, r.draft.picks) then
      info("formation " .. VRFW.ids.hex_text(id) .. " not set: the filtered pool cannot fill it")
      return false
    end
  end
  local d = r.draft
  local formation, slots, offers = d.formation, d.slots, {}
  for k, offer in pairs(d.offers) do
    offers[k] = offer
  end
  local ok, why = draft_formation(d, r.pool, id)
  if ok then
    ok, why = apply(r, draft_roster(d, r.pool))
  end
  if not ok then
    d.formation, d.slots, d.offers = formation, slots, offers
    warn("formation " .. VRFW.ids.hex_text(id) .. " not set: " .. tostring(why))
    return false
  end
  info("formation " .. VRFW.ids.hex_text(id))
  return true
end

-- The player leaves the Draft or its grid: the open draft waits in the save slot, the placeholders go back.
function VictoryRoadDeluxe.BattleBayDraftLeave()
  local r = Shared.RT
  if r and Shared.is_open(r) then
    local ok, why = Shared.park(r)
    if not ok then
      err("left, placeholders NOT written back (" .. tostring(why) .. ")")
    end
  end
  sync_leader("leave")
  return true
end
