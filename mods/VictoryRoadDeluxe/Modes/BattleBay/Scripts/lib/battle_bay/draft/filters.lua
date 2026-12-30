-- The Draft's filter panel: the open pool, the stored filters, the scouts and whether the filtered pool fills a draft.
local Shared = require "lib/battle_bay/draft/context"
local Grid = require "lib/battle_bay/grid"
local POS_GK = Shared.POS_GK
local POS_DF = Shared.POS_DF
local FILTER_BLOB = Shared.FILTER_BLOB
local FILTER_ROWS = Shared.FILTER_ROWS
local GENDER_ALL = Shared.GENDER_ALL
local GENDER_MALE = Shared.GENDER_MALE
local GENDER_FEMALE = Shared.GENDER_FEMALE
local FILTER_CHOICES = Shared.FILTER_CHOICES
local FILTERS = Shared.FILTERS
local info = Shared.info
local warn = Shared.warn
local fail = Shared.fail
local DECL = Shared.DECL
local formation_places = Shared.formation_places
local slot_specs = Shared.slot_specs
local pool_from = Shared.pool_from
local use_players = Shared.use_players
local person_of = Shared.person_of
local persons_by_pos = Shared.persons_by_pos
local validate = Shared.validate

local function locked_of(src, pending)
  if not VRFW.is_on("BattleBay.EvalCondition") then
    return nil
  end
  local out = {}
  for _, t in ipairs(pending) do
    for _, c in ipairs(src.conds and src.conds[t] or {}) do
      if c ~= 0 and Grid.condition_holds(c) ~= true then
        out[t] = true
        break
      end
    end
  end
  return out
end

-- The cards of `players` play the loadout they have in the whole pool: a card of several squads keeps its moves whichever
-- squads are open, so a squad restored later plays the same ones.
local function whole_pool_loadouts(players, all)
  local loadouts = {}
  for _, p in ipairs(all) do
    loadouts[p.param] = p.loadout
  end
  for _, p in ipairs(players) do
    p.loadout = loadouts[p.param]
  end
end

-- The pool of the teams unlocked now on session `r`; what it holds is logged when the locked teams change.
local function open_pool(r)
  local src = r.src
  if not src then
    return
  end
  local pending = {}
  for _, sq in ipairs(src.squads) do
    if (Grid.unlock_rule(sq.team) or -1) == 0 then
      pending[#pending + 1] = sq.team
    end
  end
  local players = src.all
  if #pending > 0 then
    local locked = locked_of(src, pending)
    if locked then
      local shut, nshut, sig = {}, 0, {}
      for _, t in ipairs(pending) do
        if locked[t] then
          shut[t] = true
          nshut = nshut + 1
          sig[#sig + 1] = t
        end
      end
      local key = table.concat(sig, ",")
      local o = src.open
      if not o or o.key ~= key then
        -- the pool of these squads (none left out = the derived pool), kept until the locked set changes
        local lists = {}
        for _, sq in ipairs(src.squads) do
          if not shut[sq.team] then
            lists[#lists + 1] = sq.elig
          end
        end
        lists[#lists + 1] = src.free
        local pl = src.all
        if nshut > 0 then
          pl = pool_from(lists, src.params, src.keys)
          whole_pool_loadouts(pl, src.all)
        end
        o = { key = key, players = pl, squads = #lists, shut = nshut,
          bad = validate({ team = r.pool.team, slots = r.pool.slots, players = pl, staff = r.pool.staff }) }
        src.open = o
        if o.bad then
          warn(string.format("without the %d locked squad(s) the pool cannot fill the draft (%s): every squad is used",
            o.shut, o.bad))
        else
          info(string.format("open pool: %d players from %d squads and the persons in no squad (%d squad(s) of teams "
            .. "still locked left out)", #o.players, o.squads - 1, o.shut))
        end
      end
      if not o.bad then
        players = o.players
      end
    elseif not src.unevaluated then
      src.unevaluated = true
      warn("the unlock conditions cannot be evaluated: every squad is used")
    end
  end
  src.base = players
  use_players(r, players)
end

local function filters_load()
  local n = VRFW.save.doc.slot()
  if Shared.FILTER_SLOT == n then
    return
  end
  Shared.FILTER_SLOT = n
  for _, k in ipairs(FILTER_ROWS) do
    FILTERS[k] = FILTER_CHOICES[k][1]
  end
  local doc = Shared.FILTER_STORE:get(n)
  for _, k in ipairs(FILTER_ROWS) do
    if type(doc[k]) == "number" then
      FILTERS[k] = doc[k]
    end
  end
end

-- The store keeps the document it is given: a copy, so a slot change that resets FILTERS does not empty it.
local function filters_save()
  local doc = {}
  for _, k in ipairs(FILTER_ROWS) do
    doc[k] = FILTERS[k]
  end
  local ok, why = Shared.FILTER_STORE:put(doc)
  if not ok then
    warn(FILTER_BLOB .. " not written: " .. tostring(why))
  end
end

-- the characters (chara_base ids) that speak with a generic scout voice: the scouts
local SCOUT_BASES = nil
local function scout_bases()
  if SCOUT_BASES then
    return SCOUT_BASES
  end
  local voices, v = VRFW.table_files.read("character/general_battle_voice", "m_generalBattleVoice", { "voice_id" })
  local bases, b = VRFW.table_files.read("character/chara_base", "CHARA_BASE_INFO", { "id", "voice_bank" })
  if not (voices and bases) then
    fail("scout voices unreadable: " .. tostring(v or b))
  end
  local generic = {}
  for _, r in ipairs(voices) do
    generic[VRFW.ids.unsigned(r[v.voice_id])] = true
  end
  SCOUT_BASES = {}
  for _, r in ipairs(bases) do
    if generic[VRFW.ids.unsigned(r[b.voice_bank])] then
      SCOUT_BASES[VRFW.ids.unsigned(r[b.id])] = true
    end
  end
  return SCOUT_BASES
end

-- one row's next value (dir 1 / -1), wrapping; a stored value the row no longer offers shows as its first
local function filter_step(key, dir)
  local list, at = FILTER_CHOICES[key], 0
  for i, v in ipairs(list) do
    if v == FILTERS[key] then
      at = i
    end
  end
  if at == 0 then
    FILTERS[key], at = list[1], 1
  end
  if dir ~= 0 then
    FILTERS[key] = list[(at - 1 + (dir > 0 and 1 or -1)) % #list + 1]
  end
end

-- the players of the open pool that the rows of `filters` (scouts, gender) let in
local function filtered_players(src, filters)
  local scouts = filters.scouts ~= 0 and {} or scout_bases()
  local out = {}
  for _, p in ipairs(src.base or src.all) do
    local inf = src.params[p.param]
    local person = inf and (inf.gender == GENDER_MALE or inf.gender == GENDER_FEMALE)
    if person and (filters.gender == GENDER_ALL or inf.gender == filters.gender) and not scouts[inf.base] then
      out[#out + 1] = p
    end
  end
  return out
end

-- can a pool of `have` persons per position (`free` persons in all) fill the places of `slots` still open (`picks` by
-- place index)? Reads only the counts: a check of many formations counts the pool once (pool_formations).
local function counts_fill(slots, have, free, picks)
  local need = {}
  local open = 0
  for k, s in ipairs(slots) do
    if not picks[k] and s.pos <= POS_DF then
      open = open + 1
      if s.pos >= POS_GK then
        need[s.pos] = (need[s.pos] or 0) + 1
      end
    end
  end
  for pos, n in pairs(need) do
    if (have[pos] or 0) < n then
      return false
    end
  end
  return free >= open
end

-- can `players` fill the places of `slots` still open (`picks` by place index)?
local function slots_feasible(slots, players, picks)
  local picked = {}
  for k, id in pairs(picks) do
    if slots[k] and slots[k].pos <= POS_DF then
      picked[person_of(id)] = true
    end
  end
  local have, free = persons_by_pos(players, picked)
  return counts_fill(slots, have, free, picks)
end

Shared.formation_list = nil -- defined with the formation offer, below

local FORMATION_SLOTS = {}
local function formation_slots(id)
  if FORMATION_SLOTS[id] == nil then
    local ok, places = pcall(formation_places, id)
    local ok2, slots = false, nil
    if ok then
      ok2, slots = pcall(slot_specs, DECL, places)
    end
    FORMATION_SLOTS[id] = ok2 and slots or false
  end
  return FORMATION_SLOTS[id] or nil
end

-- the formations of `list` that `players` can fill with no pick yet, in list order (`first` = stop at the first). The
-- pool is counted once for the whole list: a count per formation walked every player (~5,000) per formation and used
-- up the call's budget (owner log 2026-12-09 00:56:33, CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_FORMATIONS).
local function pool_formations(list, players, first)
  local have, free = persons_by_pos(players)
  local out = {}
  for _, id in ipairs(list) do
    local slots = formation_slots(id)
    if slots and counts_fill(slots, have, free, {}) then
      out[#out + 1] = id
      if first then
        break
      end
    end
  end
  return out
end

-- the pool the player's filters leave fills a draft: true (and the formation to start in, when the team's own cannot be filled)
local function pool_fillable(r, players)
  if slots_feasible(r.pool.slots, players, {}) then
    return true
  end
  local ok, list = pcall(Shared.formation_list)
  if ok then
    local id = pool_formations(list, players, true)[1]
    if id then
      return true, id
    end
  end
  return false
end

-- The names the later parts of the Draft read.
Shared.open_pool = open_pool
Shared.filters_load = filters_load
Shared.filters_save = filters_save
Shared.filter_step = filter_step
Shared.filtered_players = filtered_players
Shared.slots_feasible = slots_feasible
Shared.formation_slots = formation_slots
Shared.pool_formations = pool_formations
Shared.pool_fillable = pool_fillable
