-- vrfw: order = 660

local PassivesLib = VRFW.passives
local TeamGroups = VRFW.teams.groups
local Actors = VRFW.players

local info, warn = VRFW.logger("passives")

local Id = VRFW.ids
local u32 = Id.unsigned
-- the script's fixed values in one table (the chunk's main function keeps room under Lua's 200-local limit)
local K = {}
K.N_SLOTS = 5
-- how often the summed answers of passives that read a position (Zone / Near, a Present / Count / Absent with `metres`:
-- no event) are summed again (ms); the passives that change on events only keep their part (K.READ_AGAIN)
K.POSITION_EVERY_MS = 500

local DATA = PassivesLib.data()
-- the compare mode of the Rust passive engine (docs/internal/passive-engine.md): the switch debug.passive_engine_compare,
-- read once here; on, the engine reads the same data on a background thread now
K.COMPARE = VRFW.config("debug.passive_engine_compare", false) == true
if K.COMPARE then VRFW.passive_engine.prepare() end
-- the match equipment rules (rival players' equipment passives) built or read from the start cache here at load, not in
-- the first player list of a match (17 ms on the game thread at the kick-off)
if #DATA.worn > 0 then VRFW.match.equipment.prepare() end

local read = VRFW.memory.read

local SC = DATA.spirit
K.SPIRITS_ON = #DATA.spirits > 0 and type(SC.summon_skill) == "number" and type(SC.summon_state) == "number"
if #DATA.spirits > 0 and not K.SPIRITS_ON then warn("special_passive.toml [spirit] is incomplete: no spirit passive is carried") end
local GRANT_PREFIX = tostring(DATA.grant.flag_prefix or "")
-- the spirit pools ([[VRFW.PassivePool]], lib/passives): their resources and each one's cost flag
local POOL_RESOURCES, POOL_COST_FLAG = {}, {}
for _, pool in ipairs(DATA.pools) do
  POOL_RESOURCES[#POOL_RESOURCES + 1] = pool.resource
  POOL_COST_FLAG[pool.resource] = pool.cost_flag
end
K.SHOT_WINDOW_MS = (tonumber(DATA.keeper_duel.shot_window_s) or 8) * 1000
-- the last shoot move is kept (move_power) for the shot events and the place it was shot from (DATA.has_shot_place: a
-- live Rival with `area`; in a keeper battle the shooter stands where he shot from)
local NEED_LAST_SHOT = DATA.has_shot_place
-- the running summon of every player is read when a block needs it
local NEED_SUMMON = K.SPIRITS_ON or DATA.has_pool_cost
for _, p in pairs(DATA.passives) do
  for _, b in ipairs(p.effects) do
    if b.meta.apply == "pool" or b.meta.apply == "summon_time" then NEED_SUMMON = true end
  end
end

local function has(list, x)
  for _, y in ipairs(list or {}) do
    if y == x then return true end
  end
  return false
end

local BUF_VERSION, BUF_OUT

local function slots_off()
  local ok, v = pcall(VRFW.state.get, "VRFW.passive.slots_off")
  return ok and tonumber(v) == 1
end

-- the custom passive slot as its readers answer it (every subscriber's answer); 0 = none
K.SIGNATURE_ID_ONLY = { open = false }

-- [rarity version id] = the id of its passive_skill_rarity_table row (the rarity-0 passive a mod names), read once
-- (one main-chunk local: the chunk is at Lua's 200-local limit, so the cache lives in an upvalue of a do block)
local version_rows
do
local VERSION_ROW
function version_rows()
  if VERSION_ROW then return VERSION_ROW end
  VERSION_ROW = {}
  local ok, rows, why = pcall(VRFW.passive_config.sources.rarity_versions)
  if not ok or type(rows) ~= "table" then
    warn("passive rarity versions not readable (" .. tostring(ok and why or rows) .. "): carried_by names match only the version a player holds")
    return VERSION_ROW
  end
  for key, row in pairs(rows) do
    for i = 1, #row do
      if row[i] ~= 0 and VERSION_ROW[row[i]] == nil then VERSION_ROW[row[i]] = key end
    end
  end
  return VERSION_ROW
end
end

-- which copy of a character's passives Passive.TeamPassiveId reads in a match: a player's, or one of the staff's
K.PLAYER_COPY, K.STAFF_COPY = 1, 0

-- the passives character `chara` carries in copy `copy`: { [id] = the version he holds }, under the version's own id and
-- under its rarity row's id, so a carried_by / CarriesPassive name matches every rarity version of that passive;
-- `by_slot` (optional) gets [slot] = the version in that slot. The second answer lists what each of his slots holds:
-- { version, rarity row or nil }, one entry per open slot (the same passive in two slots is listed twice)
local function carried_of_chara(chara, copy, by_slot)
  if not chara or chara == 0 then return {}, {} end
  local ok_rec, rec = pcall(VRFW.character.record, chara)
  if not ok_rec or not rec then return {}, {} end
  if not BUF_VERSION then
    BUF_VERSION = VRFW.memory.buffer("own_passives_passive_version", 4)
    BUF_OUT = VRFW.memory.buffer("own_passives_passive_out", 8)
  end
  local rarity = rec.rarity or 0
  local out, slots = {}, {}
  for k = 0, (slots_off() and 0 or K.N_SLOTS) - 1 do
    local id, unlocked = PassivesLib.slot_passive(chara, k, copy)
    if unlocked and id ~= 0 then
      local v = id
      VRFW.memory.write("u32", BUF_VERSION, id)
      VRFW.memory.write("ptr", BUF_OUT, 0)
      if pcall(VRFW.call, "Passive.RarityVersion", BUF_OUT, BUF_VERSION, rarity) then
        local p = read("ptr", BUF_OUT) or 0
        if p >= 0x10000 then
          local x = read("u32", p) or 0
          if x ~= 0 then v = x end
        end
      end
      out[v] = v
      if by_slot then by_slot[k] = v end
      local row = version_rows()[v]
      if row then out[row] = v end
      slots[#slots + 1] = { v, row }
    end
  end
  local own = copy == K.PLAYER_COPY and PassivesLib.own_passive(chara, K.SIGNATURE_ID_ONLY) or 0
  if own ~= 0 then
    out[own] = own
    slots[#slots + 1] = { own }
  end
  return out, slots
end

local actor_chara = Actors.chara

-- an aura key as an id: a mod aura <mod>.<name> through the framework's names, else the key's crc32 (the game's ids)
local function aura_id(key)
  if type(key) == "string" and key:find(".", 1, true) then
    local ok, id = pcall(VRFW.technique, key)
    if ok and type(id) == "number" and id ~= 0 then return u32(id) end
  end
  return Id.parse(key, { hash_names = true })
end

local SPIRIT_BY_ID = nil   -- [aura id] = spirit entry
local AURA_SETS = {}

local function spirit_by_id()
  if SPIRIT_BY_ID then return SPIRIT_BY_ID end
  SPIRIT_BY_ID = {}
  for _, e in ipairs(DATA.spirits) do
    local keys = { e.aura }
    for _, k in ipairs(e.aliases) do keys[#keys + 1] = k end
    for _, k in ipairs(keys) do
      local id = aura_id(k)
      if id and id ~= 0 then SPIRIT_BY_ID[id] = e else warn(e.where .. ": no aura " .. tostring(k)) end
    end
  end
  return SPIRIT_BY_ID
end

-- the auras a SpiritsOut block names: its own list and the spirits with its tag
local function aura_set(b)
  local set = AURA_SETS[b.key]
  if set then return set end
  set = {}
  local keys = {}
  for _, k in ipairs(b.v.auras or {}) do keys[#keys + 1] = k end
  if b.v.tag ~= "" then
    local tagged = DATA.spirit_tags[b.v.tag:match("[^.]+$")]
    if tagged then
      for _, k in ipairs(tagged) do keys[#keys + 1] = k end
    else
      warn("block " .. b.key .. ": no spirit has the tag " .. tostring(b.v.tag))
    end
  end
  for _, k in ipairs(keys) do
    local id = aura_id(k)
    if id and id ~= 0 then set[id] = true end
  end
  AURA_SETS[b.key] = set
  return set
end

-- the actor's running summon (aura id), 0 = none
local function summon_of(actor)
  if (read("u8", actor + SC.summon_state) or 0) ~= SC.summon_active then return 0 end
  return read("u32", actor + SC.summon_skill) or 0
end

-- the actor's unit wears an armour (its aura bits)
local function armoured(actor)
  return bit32.band(Actors.aura_flags(actor) or 0, SC.armour_bits or 0) ~= 0
end

-- the pool resource of player h's running summon (a mod's per-aura resources), nil = it runs on its timer
local function pool_of(h)
  if not h.summon or h.summon == 0 then return nil end
  for _, res in ipairs(POOL_RESOURCES) do
    local ok, v = pcall(VRFW.resource.get, res, h.handle, h.summon)
    if ok and type(v) == "table" and type(v.max) == "number" and v.max > 0 then return res end
  end
  return nil
end

-- seconds added to player h's running summon timer (the engine's own time left and full time)
local function add_summon_time(h, seconds)
  if not seconds or seconds <= 0 or not h.actor or not h.summon or h.summon == 0 then return end
  if type(SC.summon_left) ~= "number" or type(SC.summon_full) ~= "number" then return end
  local left, full = read("f32", h.actor + SC.summon_left), read("f32", h.actor + SC.summon_full)
  if type(left) ~= "number" or type(full) ~= "number" then return end
  VRFW.memory.write("f32", h.actor + SC.summon_left, left + seconds)
  VRFW.memory.write("f32", h.actor + SC.summon_full, full + seconds)
  info(string.format("actor 0x%X: summon time +%.1f s", h.handle, seconds))
end

local function grant_flag(p, hdl) return PassivesLib.grant_flag(p.key, hdl, GRANT_PREFIX) end

local BY_CHARACTER, BY_CARD = nil, nil

local function worn_of(chara, given)
  local a, b, c, d
  if given then
    a, b, c, d = given[1], given[2], given[3], given[4]
  else
    if not chara or chara == 0 then return nil end
    local ok
    ok, a, b, c, d = pcall(VRFW.item.equipped, chara)
    if not ok or a == nil then return nil end
  end
  local slots = { a, b, c, d }
  local set = {}
  for _, it in ipairs(slots) do
    if it and it ~= 0 then set[u32(it)] = true end
  end
  -- the exclusive count of the worn sets: a piece counts for one set only (VRFW.item.resolve_sets)
  local okR, counts = pcall(VRFW.item.resolve_sets, a, b, c, d)
  return { set = set, slots = slots, counts = (okR and type(counts) == "table") and counts or nil }
end

local ITEM_IDS, SET_IDS, FAMILY_IDS = {}, {}, {}

-- a Wears block's items as ids (internal names and <mod>.<name> keys: crc32 of the text, the item ids' rule)
local function items_of(b)
  local ids = ITEM_IDS[b.key]
  if ids then return ids end
  ids = {}
  for _, k in ipairs(b.v.items or {}) do
    local id = Id.parse(k, { hash_names = true })
    if id and id ~= 0 then ids[id] = true end
  end
  ITEM_IDS[b.key] = ids
  return ids
end

-- an equipment set's members (the item type's VRFW.EquipmentSet), nil = unknown set
local function set_of(name)
  local s = SET_IDS[name]
  if s ~= nil then return s or nil end
  local ok, list = pcall(VRFW.item.set_members, name)
  if ok and type(list) == "table" then
    s = {}
    for _, id in ipairs(list) do s[u32(id)] = true end
  else
    warn("no equipment set " .. tostring(name) .. " (its passives never hold)")
    s = false
  end
  SET_IDS[name] = s
  return s or nil
end

-- a technique family's moves, nil = unknown family
local function family_of(name)
  local s = FAMILY_IDS[name]
  if s ~= nil then return s or nil end
  local ok, list = pcall(VRFW.technique_family, name)
  if ok and type(list) == "table" then
    s = {}
    for _, id in ipairs(list) do s[u32(id)] = true end
  else
    -- a family of an optional mod that is off: its passives simply never hold
    info("no technique family " .. tostring(name) .. " (its passives never hold)")
    s = false
  end
  FAMILY_IDS[name] = s
  return s or nil
end

local function wears_ok(v, h, b)
  if not h.worn then return false end
  local ids = items_of(b)
  for id in pairs(h.worn.set) do
    if ids[id] then return true end
  end
  return false
end

local function wears_set_ok(v, h)
  if not h.worn then return false end
  local members = set_of(v.set)
  if not members then return false end
  if h.worn.counts and type(v.set) == "string" and v.set:find(".", 1, true) then
    return (h.worn.counts[v.set] or 0) >= (v.pieces or 2)
  end
  local n = 0
  for _, it in ipairs(h.worn.slots) do
    if it and it ~= 0 and members[u32(it)] then n = n + 1 end
  end
  return n >= (v.pieces or 2)
end

-- the equipment conditions of a worn passive hold for this player (the other conditions are checked when it counts)
local function worn_holds(p, h)
  for _, b in ipairs(p.conditions) do
    if b.type == "Wears" and not wears_ok(b.v, h, b) then return false end
    if b.type == "WearsSet" and not wears_set_ok(b.v, h) then return false end
  end
  return true
end

local ANY_CARRIED = false
local CARRIABLE = {}
K.OF_STAFF = {}      -- the passives a coach or a manager carries for his players (`staff`), by key
for _, p in pairs(DATA.passives) do
  if p.staff then
    K.OF_STAFF[#K.OF_STAFF + 1] = p
  elseif #p.carried_by > 0 then
    ANY_CARRIED = true
    CARRIABLE[#CARRIABLE + 1] = p
  end
end

table.sort(K.OF_STAFF, function(a, b) return a.key < b.key end)

local PLAYERS, PLAYERS_AT, CARRIED = nil, -1e12, {}
local BY_HANDLE = {}          -- [handle] = his entry of PLAYERS
local DYNAMIC_STALE = false
local DYNAMIC_FORCE = false
local FRAME = 0
local DYNAMIC_FRAME = -1
local DYNAMIC = {}
local TICK_NOW = 0
local DYNAMIC_AT = -1e12
K.DYNAMIC_EVERY_MS = 100
local ANSWER_EPOCH = 0
local CHARA_STATIC = {}
local CARD_POSITION = {}      -- [card id] = the card's position number (game data)
K.NONE = {}               -- an empty set shared by readers that never write it
-- the state and helpers of the condition types that keep their own bookkeeping (one table: the chunk's local limit)
local CS = {
  grant_flags = {},   -- [handle] = the flag name of each grantable passive for that player
  positions = {},     -- [handle] = { frame, actor }: the actor read once per frame for Zone / Near / TargetZone
  axes = {},          -- [team] = { frame, mid, sign }: the team's axis along the pitch, read once per frame
  counts = {},             -- [owner, CS.owner_of][EventCount block key] = { n, half }
  limits = {},
  aura_every_ms = 50,      -- a unit's aura bits are read at most this often
  aura_bits = {},          -- [handle] = { at, bits }
  aura_mask = {},          -- [block key] = the bits of its kinds
  wheel = nil,             -- [element name] = the element name it beats
  half = { half = nil, length = 0 },   -- the running half's regular length (game seconds)
  clock_dynamic = {},
  clock_prev = nil,        -- the clock at the last tick
  trait_characters_of = {},   -- [trait key] = { [chara_base id] = true }
  entered = {},            -- [handle] = the half in which the player was first seen on the pitch with the clock running
  need_entered = false,    -- some passive asks an Entered condition (set at load)
  event_rivals = {},       -- [owner, CS.owner_of][passive key] = the rival handle of his last counted trigger (target event_rival)
}
local on_carried
local on_dropped     -- (player, passive): it ends
K.ANY_DYNAMIC = K.SPIRITS_ON or (GRANT_PREFIX ~= "" and #DATA.grantable > 0)

-- the character entries resolved into BY_CHARACTER / BY_CARD so far (the warm-up spreads them over frames)
CS.indexed = { next = 1, building = nil, by_card = nil, per_frame = 400 }

-- The slot load's warm-up (the character index, the archetype tag index) is a job of the frames after the load; a
-- reader of either runs the rest of it first.
-- (one table: the main chunk is at Lua's limit of 200 locals)
CS.warm_up = { JOB = "passives.slot_warm_up", inside = false, indexed = false, ended = false }   -- inside: the job's own code runs (never across its yields); indexed: both indexes are made

-- a reader's warm-up: the rest of the slot load's warm-up job runs now when its indexes are not made yet
function CS.warm_up.done()
  if not CS.warm_up.indexed and not CS.warm_up.inside and VRFW.job.running(CS.warm_up.JOB) then VRFW.job.finish(CS.warm_up.JOB) end
end

-- VRFW.job.step() for the warm-up job's code: the job is not on the stack while it waits for its next slice
function CS.warm_up.step()
  local was = CS.warm_up.inside
  CS.warm_up.inside = false
  VRFW.job.step()
  CS.warm_up.inside = was
end

-- the flag names of the grantable passives for player `hdl`, in DATA.grantable's order, made once per match
function CS.grant_flags_of(hdl)
  local names = CS.grant_flags[hdl]
  if names == nil then
    names = {}
    if GRANT_PREFIX ~= "" then
      for i, p in ipairs(DATA.grantable) do names[i] = grant_flag(p, hdl) end
    end
    CS.grant_flags[hdl] = names
  end
  return names
end

-- Resolves up to `budget` more character entries; the index is published once every entry is read.
function CS.index_characters_step(budget)
  if BY_CHARACTER then return true end
  if CS.indexed.building == nil then CS.indexed.building, CS.indexed.by_card = {}, {} end
  local list, last = DATA.characters, math.min(#DATA.characters, CS.indexed.next + budget - 1)
  for i = CS.indexed.next, last do
    local e = list[i]
    if e.card ~= "" then
      local c = Id.parse(e.card, { hash_names = true })
      if c and c ~= 0 then CS.indexed.by_card[c] = e.passives end
    else
      local base = PassivesLib.character_id(e.character)
      if base and base ~= 0 then CS.indexed.building[base] = e.passives else warn(e.where .. ": no character " .. tostring(e.character)) end
    end
  end
  CS.indexed.next = last + 1
  if CS.indexed.next <= #list then return false end
  BY_CHARACTER, BY_CARD = CS.indexed.building, CS.indexed.by_card
  CS.indexed.building, CS.indexed.by_card = nil, nil
  return true
end

local function index_characters()
  CS.warm_up.done()
  CS.index_characters_step(math.huge)
end

local function passive_level(chara)
  local ok, rec = pcall(VRFW.character.record, chara)
  local lv = (ok and rec and rec.level) or 1
  local out = 1
  for i, need in ipairs(DATA.levels) do
    if lv >= need then out = i end
  end
  return out, lv
end

-- in how many of the slots `slots` (carried_of_chara) passive `p` sits: each of them gives it
function CS.times_carried(p, slots)
  local times = 0
  for _, slot in ipairs(slots) do
    for _, id in ipairs(p.carried_by) do
      if id == slot[1] or id == slot[2] then
        times = times + 1
        break
      end
    end
  end
  return times
end

local function chara_static(chara)
  local s = CHARA_STATIC[chara]
  if s then return s end
  local lvl, player_lv = passive_level(chara)
  s = { level = lvl, player_level = player_lv, worn = #DATA.worn > 0 and worn_of(chara) or nil, times = {} }
  if ANY_CARRIED then
    local slots
    s.carried, slots = carried_of_chara(chara, K.PLAYER_COPY)
    for _, p in ipairs(CARRIABLE) do
      local times = CS.times_carried(p, slots)
      if times > 0 then s.times[p.key] = times end
    end
  end
  CHARA_STATIC[chara] = s
  return s
end

-- a card's position number (game data, kept per card)
local function card_position(card)
  local pos = CARD_POSITION[card]
  if pos == nil then
    local ci = card ~= 0 and VRFW.character.card(card) or nil
    pos = ci and ci.position or 0
    CARD_POSITION[card] = pos
  end
  return pos
end

local function compose(e)
  local list = {}
  for _, p in ipairs(e.base) do list[#list + 1] = p end
  local keys = {}
  for k in pairs(e.dynamic) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do list[#list + 1] = e.dynamic[k] end
  e.passives, e.having = list, {}
  local engine = {}
  for _, p in ipairs(list) do
    for _, b in ipairs(p.triggers) do
      if b.v.on == "half_start" or b.v.on == "interval" then
        engine[#engine + 1] = { p = p, b = b, key = p.key .. ":" .. tostring(b.v.arg) }
      end
    end
  end
  e.engine = engine
end

-- the passives of player `e` that are in `set` ([passive] = true; nil = none), in the order he carries them: worked out
-- once per set and list of his passives (compose starts it again)
function CS.carried_in(e, set)
  if set == nil then return K.NONE end
  local list = e.having[set]
  if list == nil then
    for _, p in ipairs(e.passives) do
      if set[p] then
        list = list or {}
        list[#list + 1] = p
      end
    end
    list = list or K.NONE
    e.having[set] = list
  end
  return list
end

local function read_dynamic(e)
  local summon, spirit = 0, 0
  if NEED_SUMMON then summon = summon_of(e.actor) end
  if K.SPIRITS_ON and summon ~= 0 then
    local sp = spirit_by_id()[summon]
    if sp and not armoured(e.actor) then spirit = summon end
  end
  local same = e.dynamic ~= nil and summon == e.summon and spirit == e.spirit
  e.summon, e.spirit = summon, spirit
  local lv = e.grant_lv
  if GRANT_PREFIX ~= "" then
    for i, name in ipairs(e.grant_flags) do
      local x = tonumber(VRFW.flag(name)) or 0
      if x ~= lv[i] then lv[i], same = x, false end
    end
  end
  if same then return false end
  local dyn, levels = {}, {}
  if spirit ~= 0 then
    for _, p in ipairs(spirit_by_id()[spirit].passives) do dyn[p.key] = p end
  end
  for i, p in ipairs(DATA.grantable) do
    local x = lv[i] or 0
    if x > 0 then
      dyn[p.key] = p
      levels[p.key] = math.floor(x)
    end
  end
  e.dynamic, e.levels = dyn, levels
  compose(e)
  return true
end

local function settle_dynamic(out)
  local seen = {}
  for _, e in ipairs(out) do
    seen[e.handle] = true
    local before = DYNAMIC[e.handle] or {}
    for k, p in pairs(e.dynamic) do
      if not before[k] then on_carried(e, p) end
    end
    for k, p in pairs(before) do
      if not e.dynamic[k] then on_dropped(e, p) end
    end
    DYNAMIC[e.handle] = e.dynamic
  end
  for hdl in pairs(DYNAMIC) do
    if not seen[hdl] then DYNAMIC[hdl] = nil end
  end
end

-- The bench ([[VRFW.BenchPassives]], docs/framework/passive-bench.md): a player of his team off the pitch carries only
-- his own passives ([[VRFW.Character]]) at the declared share; the staff and every other passive stay off the bench.
CS.bench = DATA.bench
CS.bench_share = 0   -- the share the bench carries in this match (0 = nothing), read at match:start
CS.pitch = {}        -- the players on the pitch of the last reading: the population that is counted, holds the ball, stands near

-- the share of the bench now: the declared share while its option row is on, else 0
function CS.bench_share_now()
  local bench = CS.bench
  if not bench then return 0 end
  if bench.option ~= "" then
    local v = VRFW.option(bench.option)
    if not (v == true or (tonumber(v) or 0) ~= 0) then return 0 end
  end
  return bench.share
end

-- the players (not the staff) of both teams in this match, by handle: the match AI's squads
function CS.squad_handles()
  local out = {}
  for team = 0, 1 do
    local ok, list = pcall(VRFW.ai.squad, team)
    if not ok then warn("the bench: no squad of team " .. team .. " (" .. tostring(list) .. "): its bench carries nothing") end
    for _, m in ipairs(ok and type(list) == "table" and list or K.NONE) do out[u32(m.handle)] = true end
  end
  return out
end

CS.pitch_test_said = false

-- where actor `hdl` plays: "pitch", "bench" (a squad player off the pitch while the bench carries a share), else nil
-- (the staff, or a bench that carries nothing in this match)
function CS.place_of(hdl, squad)
  local ok, on = pcall(VRFW.match.on_pitch, hdl)
  if ok and on == true then return "pitch" end
  if not ok or on == nil then
    if not CS.pitch_test_said then
      CS.pitch_test_said = true
      warn(string.format("the game's pitch test answered nothing for actor 0x%08X (%s): every actor counts as on the pitch",
        hdl, ok and "no actor or no Match.IsActorOnPitch" or tostring(on)))
    end
    return "pitch"
  end
  if CS.bench_share > 0 and squad[hdl] then return "bench" end
  return nil
end

-- The compare mode of the move to Rust (docs/internal/passive-engine.md, step 1): after each reading the Rust engine
-- reads its own player list and logs every difference from this one ("passive engine DIFF"). Each player's own
-- passives are his character entry's and the carried ones (n_own: the first of his base list; the worn ones follow).
function CS.compare_players(list)
  local rows = {}
  for i, e in ipairs(list) do
    local keys = {}
    for k = 1, e.n_own or 0 do keys[k] = e.base[k].key end
    rows[i] = { handle = e.handle, team = e.team, side = e.side, card = e.card, chara = e.chara, static_key = e.static_key,
      position = e.position, bench = e.bench, share = e.share, level = e.level, player_level = e.player_level, keys = keys }
  end
  local ok, err = pcall(VRFW.passive_engine.compare_players, rows)
  if not ok and not CS.compare_said then
    CS.compare_said = true
    warn("passive engine compare: " .. tostring(err))
  end
end

-- What both teams play with and their captains, from archetype.lua (a script has a space of its own, so it is asked):
-- read again after its signals of a pick or a rank, and with each player list.
CS.archetypes = nil
function CS.archetypes_now()
  if CS.archetypes == nil then
    local ok, sides = pcall(VRFW.call_script, "Archetype.sides")
    if not ok then warn("the archetypes of the teams were not read: " .. tostring(sides)) end
    CS.archetypes = ok and type(sides) == "table" and sides or {}
  end
  return CS.archetypes
end

-- what team `team` has of archetype `number`: { number, rank, gained, share, gives }, nil when it does not play with it
function CS.archetype_of(team, number)
  local side = CS.archetypes_now()[team + 1]
  for _, a in ipairs(side and side.list or K.NONE) do
    if a.number == number then return a end
  end
  return nil
end

-- what the coach and the managers of team `team` give its players: { once, each (passives), count = { [passive key] = in
-- how many of their slots it sits } }. Their slots are read once, with the match's first player list, and again only after
-- forget_characters; a team with no staff there yet is asked again with the next player list (forget_players).
CS.staff = {}
function CS.staff_of(team)
  local known = CS.staff[team]
  if known then return known end
  local out = { once = {}, each = {}, count = {} }
  CS.staff[team] = out
  if #K.OF_STAFF == 0 then return out end
  local ok, charas = pcall(VRFW.call_script, "Archetype.staff", team)
  if not ok then
    warn(string.format("the staff of team %d was not read: %s", team, tostring(charas)))
    charas = K.NONE
  end
  out.missing = #charas == 0
  for _, chara in ipairs(charas) do
    local _, slots = carried_of_chara(chara, K.STAFF_COPY)
    for _, p in ipairs(K.OF_STAFF) do
      local times = CS.times_carried(p, slots)
      if times > 0 then
        if not out.count[p.key] then
          local list = p.staff == "each" and out.each or out.once
          list[#list + 1] = p
        end
        out.count[p.key] = (out.count[p.key] or 0) + times
      end
    end
  end
  if #out.once + #out.each > 0 then
    info(string.format("team %d: its staff gives %d passive(s) to the team and %d to each player on the pitch", team, #out.once, #out.each))
  end
  return out
end

-- every player on the pitch and every carrying bench player: { handle, team, side, element (word), position (number),
-- card, chara, passives, bench, share }
local function players()
  if PLAYERS then
    -- (read at most once per frame and every DYNAMIC_EVERY_MS, unless an event that starts or ends them asked for it)
    if DYNAMIC_STALE and (DYNAMIC_FORCE or (DYNAMIC_FRAME ~= FRAME and TICK_NOW - DYNAMIC_AT >= K.DYNAMIC_EVERY_MS)) then
      DYNAMIC_STALE, DYNAMIC_FORCE, DYNAMIC_FRAME, DYNAMIC_AT = false, false, FRAME, TICK_NOW
      local any = false
      for _, e in ipairs(PLAYERS) do
        if not e.bench and read_dynamic(e) then any = true end
      end
      if any then
        ANSWER_EPOCH = ANSWER_EPOCH + 1
        settle_dynamic(PLAYERS)
      end
    end
    return PLAYERS
  end
  DYNAMIC_STALE, DYNAMIC_FORCE, DYNAMIC_FRAME, DYNAMIC_AT = false, false, FRAME, TICK_NOW
  ANSWER_EPOCH = ANSWER_EPOCH + 1
  BY_HANDLE = {}
  VRFW.time.mark_step("before the player list")
  -- a mode without player passives (VRFW.passive.all_off, a mod's [[VRFW.NoPassives]]): nobody carries a passive
  local okoff, off = pcall(VRFW.state.get, "VRFW.passive.all_off")
  if okoff and tonumber(off) == 1 then
    PLAYERS, CS.pitch, PLAYERS_AT = {}, {}, math.max(PLAYERS_AT, 0) + 1
    if K.COMPARE then CS.compare_players(PLAYERS) end
    return PLAYERS
  end
  if BY_CHARACTER == nil then
    index_characters()
    VRFW.time.mark_step("the character index")
  end
  local off_mode = slots_off()
  local out, pitch, benched = {}, {}, {}
  local team_held = {}
  local squad = CS.bench_share > 0 and CS.squad_handles() or K.NONE
  CARRIED = {}
  local actors = Actors.list()
  VRFW.time.mark_step("actor list")
  -- the match equipment a mod declares for the rival players of this match (lib\match_equipment.lua), per card
  local rival_worn = nil
  if #DATA.worn > 0 then
    local okM, t = pcall(function() return VRFW.match.equipment.running() end)
    rival_worn = okM and t or nil
  end
  -- the parts of the read summed over the actors (µs), named in the step: the slow line tells which part grew
  local clock = VRFW.clock_us
  local part_us = { actor = 0, static = 0, worn = 0, dynamic = 0 }
  if #actors > 0 then
    for _, entry in ipairs(actors) do
      local actor, hdl = entry.address, entry.handle
      local t_part = clock()
      local a = VRFW.actor(hdl)
      local place = a and a.team ~= nil and CS.place_of(hdl, squad) or nil
      if place then
        local bench = place == "bench"
        local card = a.card and u32(a.card) or 0
        local t_static = clock()
        part_us.actor = part_us.actor + (t_static - t_part)
        local static_key = actor_chara(actor)
        local st = chara_static(static_key)
        local base = {}
        -- in a signature-only mode the per-character passives are off: only what his slots carry counts
        if not off_mode then
          for _, p in ipairs(BY_CARD[card] or BY_CHARACTER[u32(a.chara or 0)] or K.NONE) do base[#base + 1] = p end
        end
        if ANY_CARRIED then
          CARRIED[hdl] = st.carried
        end
        if ANY_CARRIED and not bench then
          for _, p in ipairs(CARRIABLE) do
            if st.times[p.key] then base[#base + 1] = p end
          end
        end
        local grant_flags = bench and K.NONE or CS.grant_flags_of(hdl)
        local entry = { handle = hdl, team = a.team, side = a.side, element = a.element, position = card_position(card),
          card = card, chara = a.chara, static_key = static_key, base = base, carried = CARRIED[hdl] or K.NONE, times = st.times,
          level = st.level, player_level = st.player_level, levels = K.NONE, actor = actor, summon = 0, spirit = 0, dynamic = nil,
          grant_flags = grant_flags, grant_lv = {}, bench = bench, share = bench and CS.bench_share or 1, n_own = #base }
        local t_worn = clock()
        part_us.static = part_us.static + (t_worn - t_static)
        -- equipment passives: the user's own players, by what they wear; the other PC's player in a native online
        -- match, by what his PC sent (online.md §3.2); a rival player, by his match equipment
        if #DATA.worn > 0 and not bench then
          entry.worn = st.worn
          local sent = a.side == "rival" and VRFW.passive_config.online.worn(hdl)
          if sent then
            entry.worn = worn_of(nil, sent)
          elseif not entry.worn and a.side == "rival" and rival_worn and rival_worn[card] then
            entry.worn = worn_of(nil, rival_worn[card])
          end
          if entry.worn then
            for _, p in ipairs(DATA.worn) do
              if worn_holds(p, entry) then base[#base + 1] = p end
            end
          end
        end
        if not bench then
          local staff = CS.staff_of(a.team)
          entry.staff = staff.count
          for _, p in ipairs(staff.each) do base[#base + 1] = p end
          -- what the team has once, of its archetypes and its staff: its first player on the pitch holds it for it
          if not team_held[a.team] then
            team_held[a.team] = true
            for _, p in ipairs(DATA.of_archetype) do
              local has_it = CS.archetype_of(a.team, p.archetype)
              if has_it and has_it.gives then base[#base + 1] = p end
            end
            for _, p in ipairs(staff.once) do base[#base + 1] = p end
          end
        end
        local t_dynamic = clock()
        part_us.worn = part_us.worn + (t_dynamic - t_worn)
        if bench then
          -- (no spirit, no granted passive on the bench)
          entry.dynamic = {}
          compose(entry)
          benched[#benched + 1] = entry
        else
          read_dynamic(entry)
          pitch[#pitch + 1] = entry
          out[#out + 1] = entry
        end
        part_us.dynamic = part_us.dynamic + (clock() - t_dynamic)
        if BY_HANDLE[hdl] == nil then BY_HANDLE[hdl] = entry end
      end
    end
  end
  VRFW.time.mark_step(string.format("players read (%d actors: actor %.1f ms, statics %.1f ms, worn %d passive(s) %.1f ms, spirit / granted and compose %.1f ms)",
    #actors, part_us.actor / 1000, part_us.static / 1000, #DATA.worn, part_us.worn / 1000, part_us.dynamic / 1000))
  -- PLAYERS_AT numbers the readings: the trait answers, move slots and plates are kept per reading
  -- (the bench after the pitch: a unique_group's first carrier is one on the pitch when there is one)
  for _, e in ipairs(benched) do out[#out + 1] = e end
  PLAYERS, CS.pitch, PLAYERS_AT = out, pitch, math.max(PLAYERS_AT, 0) + 1
  settle_dynamic(out)
  VRFW.time.mark_step("dynamic passives settled")
  if K.COMPARE then
    CS.compare_players(out)
    CS.compare_conditions()
    VRFW.time.mark_step("player list and conditions compared (passive engine)")
  end
  return out
end

local function player(hdl)
  players()
  return BY_HANDLE[hdl]
end

-- the players on the pitch (the bench left out): the ones a count, a ball holder or a headcount reads
function CS.pitch_players()
  players()
  return CS.pitch
end

K.WARM_PER_FRAME = 2
local WARM = nil

-- one frame of the warm-up; true while it ran this frame
local function warm_step()
  if WARM == false then return false end
  CS.warm_up.done()
  -- (the character index first, a few hundred entries a frame from the first ticks on, so no answer resolves them all at once)
  if not CS.index_characters_step(CS.indexed.per_frame) then return true end
  if PLAYERS then
    WARM = false
    return false
  end
  if WARM == nil then
    local okoff, off = pcall(VRFW.state.get, "VRFW.passive.all_off")
    if okoff and tonumber(off) == 1 then
      WARM = false
      return false
    end
    local list = Actors.list()
    -- (no actors yet: nothing to read ahead)
    if #list == 0 then return false end
    CS.move_info(0)
    WARM = { list = list, next = 1 }
  end
  local done = 0
  while WARM.next <= #WARM.list and done < K.WARM_PER_FRAME do
    local entry = WARM.list[WARM.next]
    WARM.next = WARM.next + 1
    local a = VRFW.actor(entry.handle)
    if a and a.team ~= nil and CS.grant_flags[entry.handle] == nil then
      chara_static(actor_chara(entry.address))
      card_position(a.card and u32(a.card) or 0)
      CS.grant_flags_of(entry.handle)
      done = done + 1
    end
  end
  if WARM.next > #WARM.list then
    -- the actors that arrived while the first ones were read ahead: the list is read again until it stops growing
    local list = Actors.list()
    WARM = #list > #WARM.list and { list = list, next = 1 } or false
  end
  return true
end

local function warming() return WARM ~= nil and WARM ~= false and PLAYERS == nil end

local MOVE_IDS = {}

-- the moves a block names (Move, Trait `moves`) as ids
local function moves_of(b)
  local ids = MOVE_IDS[b.key]
  if ids then return ids end
  ids = {}
  for _, m in ipairs(b.v.moves) do
    ids[Id.technique(m, { hash_names = true }) or 0] = true
  end
  MOVE_IDS[b.key] = ids
  return ids
end

local CHARACTER_FACTS = {}
local TAGS_OF = nil          -- the tag index once built: TAG_LIST
local TAG_LIST = {}         -- [chara_base id] = his tag names in declared order (the first = his type)
local MOVES_OF = {}
local PLATES = nil
K.UNIT_MOVES = DATA.unit_moves

local function character_facts(base)
  local f = CHARACTER_FACTS[base]
  if f then return f end
  f = { teams = {} }
  local ok, c = pcall(VRFW.character.character, base)
  if ok and type(c) == "table" then
    f.gender, f.series, f.age_group = c.gender, c.series, c.age_group
    for _, t in pairs(type(c.teams) == "table" and c.teams or {}) do
      if type(t) == "number" and t ~= 0 then f.teams[u32(t)] = true end
    end
  end
  CHARACTER_FACTS[base] = f
  return f
end

local function tags_of(base)
  if TAGS_OF == nil then CS.warm_up.done() end
  if TAGS_OF == nil then
    -- (the data's own tag lists, no set per character: a character has one to three tags, a scan of them is as quick)
    for _, e in ipairs(DATA.character_tags) do
      local id = PassivesLib.character_id(e.character)
      if id and id ~= 0 then TAG_LIST[id] = e.tags end
    end
    TAGS_OF = TAG_LIST
  end
  return TAG_LIST[base] or K.NONE
end

-- The character index and the archetype tag index are the passives' data (the character entries, the game's ids), the
-- same in every match: a job builds them in the frames after the slot load, the load screen before any match, not in
-- the first match's first answer (174 ms of the 2026-11-24 log's first match:recast) nor in the load's own call. A
-- reader before it ends (a match first, a card list) runs its rest first. The tables of every match go the same way: the
-- games, the move kinds, the archetype numbers and the team pools of a same_team_group_as_holder block (until 2026-12-28
-- the first summed effects of the first match read them all in one frame, 95 ms).
VRFW.on("save:slot_load", function()
  if CS.warm_up.ended then return nil end
  VRFW.job.start(CS.warm_up.JOB, function()
    CS.warm_up.inside = true
    local ok, err = pcall(function()
      while not CS.index_characters_step(CS.indexed.per_frame) do CS.warm_up.step() end
      CS.warm_up.step()
      tags_of(0)
      CS.warm_up.indexed = true
      CS.warm_up.step()
      VRFW.table_files.prepare_games()
      CS.warm_up.step()
      CS.move_info(0)
      CS.warm_up.step()
      CS.archetype_number(0)
      TeamGroups.prepare_groups(CS.warm_up.step)
    end)
    CS.warm_up.inside = false
    if not ok then error(err, 0) end
    CS.warm_up.ended = true
  end)
  return nil
end)

-- the moves in the player's match move slots (kept with the player list)
local function moves_of_player(e)
  local m = MOVES_OF[e.handle]
  if m and m.at == PLAYERS_AT then return m.set end
  local set = {}
  local unit = Actors.unit_of(e.actor)
  if unit and type(K.UNIT_MOVES.first) == "number" then
    for k = 0, (K.UNIT_MOVES.count or 0) - 1 do
      local slot = unit + K.UNIT_MOVES.first + k * K.UNIT_MOVES.stride
      local kind = read("u8", slot + K.UNIT_MOVES.kind) or 0
      local id = read("u32", kind == 3 and (slot + K.UNIT_MOVES.id_kind3) or slot) or 0
      if id ~= 0 then set[u32(id)] = true end
    end
  end
  MOVES_OF[e.handle] = { at = PLAYERS_AT, set = set }
  return set
end

local function plates_of(e)
  if not PLATES or PLATES.at ~= PLAYERS_AT then
    local ok, map = pcall(VRFW.extra_slot.players)
    PLATES = { at = PLAYERS_AT, map = (ok and type(map) == "table") and map or {} }
  end
  local x = PLATES.map[e.handle]
  if type(x) ~= "table" then return false, false end
  local aura = x.own_skill or x.skill or 0
  local keshin = false
  if aura ~= 0 then
    local okT, kind = pcall(VRFW.extra_slot.aura_type, aura)
    keshin = okT and kind == 0
  end
  return keshin, (x.mix or 0) ~= 0
end

local SERIES_IDS = {}   -- [series name] = the index's series number (false = unknown)

local function series_id(name)
  local v = SERIES_IDS[name]
  if v == nil then
    local ok, n = pcall(VRFW.character.series_of, name)
    v = (ok and n) or false
    SERIES_IDS[name] = v
  end
  return v or nil
end

-- some name of list `a` is in list `b`
local function any_shared(a, b)
  for _, x in ipairs(a) do
    for _, y in ipairs(b) do
      if x == y then return true end
    end
  end
  return false
end

local function shares(a, b)
  for k in pairs(a) do
    if b[k] then return true end
  end
  return false
end

-- a Trait's `characters`, resolved once; with the any_version rule of the synergies, every version of them
function CS.trait_characters(t)
  local set = CS.trait_characters_of[t.key]
  if set then return set end
  local declared = {}
  for _, c in ipairs(t.v.characters or K.NONE) do
    local id = PassivesLib.character_id(c)
    if id and id ~= 0 then declared[u32(id)] = true else warn("block " .. t.key .. ": no character " .. tostring(c)) end
  end
  set = {}
  for _, b in ipairs(TeamGroups.with_versions(declared)) do set[u32(b)] = true end
  CS.trait_characters_of[t.key] = set
  return set
end

-- player `e` belongs to Trait block `t`; `h` = the carrier (the relative keys compare with him)
local function trait_ok_uncached(t, h, e)
  local v = t.v
  local base = u32(e.chara or 0)
  if v.characters and #v.characters > 0 and not CS.trait_characters(t)[base] then return false end
  if #v.tags > 0 and not any_shared(v.tags, tags_of(base)) then return false end
  if #v.elements > 0 and not has(v.elements, e.element) then return false end
  if #v.positions > 0 then
    local ok = false
    for _, w in ipairs(v.positions) do
      if DATA.positions[w] == e.position then ok = true end
    end
    if not ok then return false end
  end
  local facts = character_facts(base)
  if v.gender ~= "" and facts.gender ~= DATA.genders[v.gender] then return false end
  if v.adult ~= "" and has(DATA.age_groups.adult, facts.age_group) ~= (v.adult == "yes") then return false end
  if #v.series > 0 then
    local ok = false
    for _, name in ipairs(v.series) do
      if series_id(name) == facts.series then ok = true end
    end
    if not ok then return false end
  end
  if #v.team_groups > 0 then
    local ok = false
    for _, g in ipairs(v.team_groups) do
      if TeamGroups.members(g)[base] then ok = true end
    end
    if not ok then return false end
  end
  if #v.families > 0 or #v.moves > 0 then
    local carried = moves_of_player(e)
    local ok = false
    for _, name in ipairs(v.families) do
      local f = family_of(name)
      if f and shares(carried, f) then ok = true end
    end
    if not ok and #v.moves > 0 then ok = shares(carried, moves_of(t)) end
    if not ok then return false end
  end
  if v.captain then
    local side = CS.archetypes_now()[e.team + 1]
    if not side or side.captain == 0 or side.captain ~= e.static_key then return false end
  end
  if v.substitute and not CS.came_on[e.handle] then return false end
  if v.keshin or v.miximax then
    local keshin, miximax = plates_of(e)
    if (v.keshin and not keshin) or (v.miximax and not miximax) then return false end
  end
  if v.same_element_as_holder and e.element ~= h.element then return false end
  if v.same_saga_as_holder or v.same_team_as_holder or v.same_team_group_as_holder then
    local holder = character_facts(u32(h.chara or 0))
    if v.same_saga_as_holder and (holder.series == nil or holder.series ~= facts.series) then return false end
    local same_team = shares(holder.teams, facts.teams)
    if v.same_team_as_holder and not same_team then return false end
    if v.same_team_group_as_holder and not same_team and not shares(TeamGroups.groups_of(u32(h.chara or 0)), TeamGroups.groups_of(base)) then
      return false
    end
  end
  return true
end

local TRAIT_MEMO = {}

-- a Trait that asks what a player does now (his aura, his place, his stamina), not only who he is
function CS.asks_state(t)
  local v = t and t.v
  return v ~= nil and (#v.auras > 0 or #v.areas > 0 or v.tired or v.sprinting)
end

-- player `e` is now as Trait block `t` asks
function CS.state_ok(t, e)
  local v = t.v
  if #v.auras > 0 and bit32.band(CS.aura_of(e), CS.mask_of(t)) == 0 then return false end
  if v.tired and not VRFW.resource.state(K.STAMINA, e.handle, "tired") then return false end
  if v.sprinting and not VRFW.resource.dashing(e.handle) then return false end
  if #v.areas == 0 then return true end
  local a = CS.positioned_actor(e.handle)
  if not a or not a.x then return false end
  for _, area in ipairs(v.areas) do
    if CS.in_area(area, a, e.team) then return true end
  end
  return false
end

-- trait_ok_uncached, kept per (trait, carrier, player) as the reading it was worked out on: +PLAYERS_AT holds, -PLAYERS_AT does not
local function trait_ok(t, h, e)
  if not t then return false end
  local by_trait = TRAIT_MEMO[t.key]
  if by_trait == nil then
    by_trait = {}
    TRAIT_MEMO[t.key] = by_trait
  end
  local by_carrier = by_trait[h.handle]
  if by_carrier == nil then
    by_carrier = {}
    by_trait[h.handle] = by_carrier
  end
  local verdict = by_carrier[e.handle]
  if verdict ~= PLAYERS_AT and verdict ~= -PLAYERS_AT then
    verdict = trait_ok_uncached(t, h, e) and PLAYERS_AT or -PLAYERS_AT
    by_carrier[e.handle] = verdict
  end
  return verdict == PLAYERS_AT and (not CS.asks_state(t) or CS.state_ok(t, e))
end

-- player `e` is on `side` (team / opponents / any) seen from carrier `h`; with `others` the carrier himself is not
local function on_side(side, others, h, e)
  if others and e.handle == h.handle then return false end
  if side == "team" then return e.team == h.team end
  if side == "opponents" then return e.team ~= h.team end
  return true
end

-- a Count with `distinct` (a player fact: "element") counts each value of that fact once, a player without it not at
-- all; any other block counts the players. `seen` holds the values counted so far.
function CS.counts_player(b, e, seen)
  local fact = b.v.distinct
  if fact == nil or fact == "" then return true end
  local value = e[fact]
  if value == nil or seen[value] then return false end
  seen[value] = true
  return true
end

-- how many players of a Present / Count / Absent block's Trait are on the pitch, seen from carrier h; with `metres`,
-- only the ones standing within that distance of him
local function count_trait(b, h)
  local n, metres, seen = 0, tonumber(b.v.metres) or 0, {}
  for _, e in ipairs(CS.pitch_players()) do
    if on_side(b.v.side, b.v.others, h, e) and (metres <= 0 or CS.within(metres, h, e)) and trait_ok(b.trait, h, e)
      and CS.counts_player(b, e, seen) then
      n = n + 1
    end
  end
  return n
end

PassiveValue = PassiveValue or {}

do
  -- The block lists of a passive that PassiveValue.Declared copies.
  local DECLARED_LISTS = { "triggers", "conditions", "counts", "filters", "effects" }

  --- (keys) -> { [key] = { triggers, conditions, counts, filters, effects } }: each list holds the passive's blocks of that
  --- role as { type, v } (the block's entry type and its checked values), for every passive `key` (<mod>.<name>) of the list
  --- that is declared. This is an export of the framework mod ([exports] of mod.toml): a script of another mod that reads a
  --- few passives (an item card's chips) calls it with VRFW.call_export instead of building the whole passive data in its
  --- own VM, which is seconds of work and megabytes of tables that this script already holds.
  function PassiveValue.Declared(keys)
    local out = {}
    for _, key in ipairs(type(keys) == "table" and keys or {}) do
      local p = DATA.passives[key]
      if p and out[key] == nil then
        local copy = {}
        for _, list in ipairs(DECLARED_LISTS) do
          local blocks = {}
          for i, b in ipairs(p[list] or {}) do blocks[i] = { type = b.type, v = b.v } end
          copy[list] = blocks
        end
        out[key] = copy
      end
    end
    return out
  end
end

do
  local BY_GAME_PASSIVE = nil   -- [game passive id] = passive (its `game_passive`)

  local function passive_of_game_id(id)
    if BY_GAME_PASSIVE == nil then
      BY_GAME_PASSIVE = {}
      for _, p in pairs(DATA.passives) do
        local gid = p.game_passive and Id.parse(p.game_passive, { hash_names = true })
        if gid and gid ~= 0 then BY_GAME_PASSIVE[gid] = p end
      end
    end
    return BY_GAME_PASSIVE[id]
  end

  -- a character handle as the facts a trait reads (nil when its card is unknown)
  local function lineup_entry(hdl)
    local okr, r = pcall(VRFW.character.record, hdl)
    local card = (okr and type(r) == "table") and u32(r.param or 0) or 0
    if card == 0 then return nil end
    local okc, c = pcall(VRFW.card, card)
    if not okc or type(c) ~= "table" then return nil end
    return { handle = hdl, team = 0, card = card, chara = c.chara, element = c.element, position = card_position(card),
      level = passive_level(hdl) }
  end

  local function index_trait(t)
    local v = t and t.v
    return v ~= nil and #v.families == 0 and #v.moves == 0 and not v.keshin and not v.miximax and not CS.asks_state(t)
  end

  function PassiveValue.CmdCurrent(id, hdl, lineup)
    local p = passive_of_game_id(u32(id or 0))
    hdl = u32(hdl or 0)
    if not p or hdl == 0 or #p.triggers > 0 or #p.conditions > 0 or #p.counts == 0 or type(lineup) ~= "string" then
      return false, 0, "", 0, 0
    end
    local effect = nil
    for _, b in ipairs(p.effects) do
      if b.meta.amount_key and type(b.v[b.meta.amount_key]) == "number" then
        effect = b
        break
      end
    end
    if not effect then return false, 0, "", 0, 0 end
    for _, b in ipairs(p.counts) do
      -- a count of the players near him needs the match's positions: no menu value
      if b.type ~= "Count" or b.v.side ~= "team" or CS.counts_near(b) or not index_trait(b.trait) then
        return false, 0, "", 0, 0
      end
    end
    local h = lineup_entry(hdl)
    if not h then return false, 0, "", 0, 0 end
    local players = {}
    for word in lineup:gmatch("%d+") do
      local e = lineup_entry(u32(tonumber(word)))
      if e then players[#players + 1] = e end
    end
    if #players == 0 then return false, 0, "", 0, 0 end
    local n, max = 1, 1
    for _, b in ipairs(p.counts) do
      local c, seen = 0, {}
      for _, e in ipairs(players) do
        if on_side(b.v.side, b.v.others, h, e) and trait_ok_uncached(b.trait, h, e) and CS.counts_player(b, e, seen) then
          c = c + 1
        end
      end
      n, max = n * math.min(c, b.v.max), max * b.v.max
    end
    local unit = (effect.meta.amount_key == "percent" or effect.v.mode == "percent") and "percent" or "flat"
    -- the effect's amount at his passive level (as the match sums it), × the count
    local v, per = effect.v[effect.meta.amount_key], effect.v.value_by_level
    if type(per) == "table" and #per > 0 then v = per[math.min(math.max(h.level or 1, 1), #per)] or v end
    if p.game_value then v = v * CS.game_factor(p, h) end
    return true, v * n, unit, n, max
  end

  -- a text key of a levels passive's block: "<mod>.<key>" as written, or the block's own mod before a bare key; "" = none
  local function block_text(b, key)
    if type(key) ~= "string" or key == "" then return "" end
    return key:find(".", 1, true) and key or (b.mod .. "." .. key)
  end

  -- CMND_VRFW_PASSIVE_LEVELS(game passive id, charaHdl) -> false for a passive that is no levels passive (its Stack's
  -- kind = "levels" with a max); else true, its top level, his level now (his live level on the pitch while a match runs,
  -- else the start level), the icon "<mod>.<name>" of its bars ("" = none), its effect text key ("" = none; {value} = the
  -- amount), true when the amount is a percent, then the first effect's amount at each level 1..top, then the count of
  -- ways up and per way up its text key and its step, then the count of ways down and per way down its text key and the
  -- level it drops to (only the ways with a text key).
  function PassiveValue.CmdLevels(id, hdl)
    local p = passive_of_game_id(u32(id or 0))
    local st = p and p.stack and p.stack.v
    if not st or st.kind ~= "levels" or st.max <= 0 then return false end
    local h = lineup_entry(u32(hdl or 0))
    local effect = nil
    for _, b in ipairs(p.effects) do
      if b.meta.amount_key and type(b.v[b.meta.amount_key]) == "number" then
        effect = b
        break
      end
    end
    local per_level, percent = 0, false
    if effect then
      local v, per = effect.v[effect.meta.amount_key], effect.v.value_by_level
      if type(per) == "table" and #per > 0 then v = per[math.min(math.max(h and h.level or 1, 1), #per)] or v end
      if p.game_value and h then v = v * CS.game_factor(p, h) end
      per_level, percent = v, effect.meta.amount_key == "percent" or effect.v.mode == "percent"
    end
    local level = (h and CS.live_level(h.card, p)) or st.start
    local icon = ""
    for _, b in ipairs(p.triggers) do
      if icon == "" and b.v.icon ~= "" then icon = b.v.icon end
    end
    local out = { true, st.max, math.min(level, st.max), icon, block_text(p.stack, st.effect_text), percent }
    for k = 1, st.max do out[#out + 1] = per_level * k end
    local ups, downs = {}, {}
    for _, b in ipairs(p.triggers) do
      if b.v.label ~= "" then ups[#ups + 1] = b end
    end
    for _, b in ipairs(p.resets) do
      if b.v.label ~= "" then downs[#downs + 1] = b end
    end
    out[#out + 1] = #ups
    for _, b in ipairs(ups) do
      out[#out + 1], out[#out + 2] = block_text(b, b.v.label), b.v.step
    end
    out[#out + 1] = #downs
    for _, b in ipairs(downs) do
      out[#out + 1], out[#out + 2] = block_text(b, b.v.label), b.v.to
    end
    return table.unpack(out)
  end

  -- CMND_VRFW_CHARACTER_TAGS(charaHdl) -> count, then per archetype tag with a word or an icon, in declared order (the
  -- first = the player's type): its text key ("<mod>.<key>", "" = none; CMND_VRFW_TEXT_GET reads it) and its icon sprite
  -- name ("" = none); 0 = none
  -- [chara_base id] = the packed answer of CMND_VRFW_CHARACTER_TAGS (declared data: built once per character)
  local TAG_ANSWERS = {}

  local function tag_answer(base)
    local out = TAG_ANSWERS[base]
    if out then return out end
    tags_of(base)
    out = {}
    for _, name in ipairs(TAG_LIST[base] or {}) do
      local t = DATA.tags[name]
      if t and (t.text ~= "" or (t.icon or "") ~= "") then
        out[#out + 1] = t.text == "" and "" or t.text:find(".", 1, true) and t.text or (t.mod .. "." .. t.text)
        out[#out + 1] = t.icon or ""
      end
    end
    TAG_ANSWERS[base] = out
    return out
  end

  -- the character (base id) of status handle `hdl` (his card's), 0 when unknown; only what the tags need (no level, no
  -- position: every card of the team list asks)
  local function base_of_status(hdl)
    local okr, r = pcall(VRFW.character.record, hdl)
    local card = (okr and type(r) == "table") and u32(r.param or 0) or 0
    if card == 0 then return 0 end
    local okc, c = pcall(VRFW.card, card)
    return (okc and type(c) == "table") and u32(c.chara or 0) or 0
  end

  function PassiveValue.CmdCharacterTags(hdl)
    local base = base_of_status(u32(hdl or 0))
    if base == 0 then return 0 end
    local out = tag_answer(base)
    return math.floor(#out / 2), table.unpack(out)
  end

  -- The icon "<mod>.<name>" a passive's windows draw: its element's ([[VRFW.ElementIcon]]) when one is declared, else
  -- its own ("" = the game's buff icon of its effect).
  local function icon_of(p)
    return (p.element and DATA.element_icons[p.element]) or p.icon or ""
  end

  -- The amount of a passive's first effect with an amount at passive level `level`, and true when it is a percent;
  -- nil when no effect of it has an amount.
  local function effect_amount(p, level)
    for _, b in ipairs(p.effects) do
      local key = b.meta.amount_key
      if key and type(b.v[key]) == "number" then
        local v, per = b.v[key], b.v.value_by_level
        if type(per) == "table" and #per > 0 then v = per[math.min(math.max(level, 1), #per)] or v end
        return v, key == "percent" or b.v.mode == "percent"
      end
    end
    return nil, false
  end

  -- The live level of a `kind = "levels"` passive for his card (0 = no levels passive, or no match runs).
  local function live_levels(p, card)
    local st = p and p.stack and p.stack.v
    if not st or st.kind ~= "levels" then return 0 end
    return CS.live_level(card or 0, p) or st.start
  end

  -- What a match HUD tile shows of a passive at passive level `level` for match entry `h` (nil = none): its amount as
  -- the match sums it (the first effect's amount at that level, × the game row's value for a game_value passive, × his
  -- live level for a levels passive), and true when that amount is a percent. A game passive no mod declares an amount
  -- for (`p` nil, or a passive without effects) shows its passive_skill_config value in the unit of passive_block.toml
  -- [hud_values] game_passive_unit.
  local function hud_amount(p, game_id, level, h)
    local v, percent = nil, false
    if p then v, percent = effect_amount(p, level) end
    if v == nil then
      if not game_id then return 0, false end
      if CS.game_values == nil then CS.load_game_values() end
      return CS.game_values[game_id] or 0, DATA.hud_values.game_passive_unit == "percent"
    end
    if p.game_value then v = v * CS.game_factor(p, h) end
    local lv = live_levels(p, h and h.card)
    if lv > 0 then v = v * lv end
    return v, percent
  end

  -- CMND_VRFW_PASSIVE_GRANTED(actor handle) -> count, then eight values per passive another script grants him right
  -- now (grant = true, in declared order): its key "<mod>.<name>", its icon "<mod>.<name>" ("" = none), its level, the
  -- whole seconds it has left (0 = no timer: it lasts until its granter clears it), its first effect's amount at that
  -- level, true when that amount is a percent, the grant's own HUD icon (the CRC-32 of a team buff icon sprite its
  -- granter wrote in VRFW.passives.grant_icon_flag; 0 = none: the HUD draws the passive's icon) and the passive's
  -- declared `hud_plate` ("" = the HUD's granted plate).
  function PassiveValue.CmdGranted(hdl)
    hdl = u32(hdl or 0)
    if hdl == 0 or GRANT_PREFIX == "" then return 0 end
    local out, n = {}, 0
    for _, p in ipairs(DATA.grantable) do
      local level = tonumber(VRFW.flag(grant_flag(p, hdl))) or 0
      if level > 0 then
        local seconds = tonumber(VRFW.flag(PassivesLib.grant_seconds_flag(p.key, hdl, GRANT_PREFIX))) or 0
        local sprite = tonumber(VRFW.flag(PassivesLib.grant_icon_flag(p.key, hdl, GRANT_PREFIX))) or 0
        local amount, percent = hud_amount(p, nil, level, player(hdl))
        n = n + 1
        local at = #out
        out[at + 1], out[at + 2], out[at + 3] = p.key, icon_of(p), level
        out[at + 4], out[at + 5], out[at + 6], out[at + 7] = seconds, amount, percent, sprite
        out[at + 8] = p.hud_plate or ""
      end
    end
    return n, table.unpack(out)
  end

  -- CMND_VRFW_PLAYER_PASSIVES(actor handle) -> count, then four values per unlocked passive slot of his card in slot
  -- order, his own (custom slot) passive last: its game passive id, its live level when it is a `kind = "levels"`
  -- passive (0 = it has no level of its own: his passive level only sets its amount), its amount as the match sums it
  -- at his passive level and true when that amount is a percent; 0 when he is unknown.
  -- the bits (1 << slot) of the passive slots of staff member `chara` whose passive gives his players a `staff` passive
  local function staff_slot_bits(chara)
    if #K.OF_STAFF == 0 then return 0 end
    local by_slot = {}
    local carried = carried_of_chara(chara, K.STAFF_COPY, by_slot)
    local gives = {}
    for _, p in ipairs(K.OF_STAFF) do
      for _, id in ipairs(p.carried_by) do
        if carried[id] then gives[carried[id]] = true end
      end
    end
    local bits = 0
    for k = 0, K.N_SLOTS - 1 do
      if by_slot[k] and gives[by_slot[k]] then bits = bits + 2 ^ k end
    end
    return math.floor(bits)
  end

  -- CMND_VRFW_TEAM_BONUS_MEMBERS(team set) -> three values per member of the set's playing team in the order of their
  -- places: his handle, his place (0 a starter, 1 the bench, 2 the staff) and for the staff the bits (1 << slot) of the
  -- passive slots whose passive gives the players something (a `staff` passive it carries; 0 for the players); nothing
  -- when unreadable.
  -- «Pasivas de jugador» (BasicQOL) shows from it only what counts in a match.
  function PassiveValue.CmdTeamBonusMembers(set)
    local party = VRFW.squads.party()
    local squad = party ~= nil and type(set) == "number" and VRFW.squads.squad(set, party) or nil
    if squad == nil then return end
    local T = VRFW.teams.config
    local out = {}
    -- (his place byte says where he plays, 0-10 starters, 11-15 the bench, 16-19 the staff; his record's index does not:
    -- the game keeps the records in any order)
    local members = {}
    for _, m in ipairs(VRFW.squads.members(squad, 0)) do
      if m.position ~= nil and m.position <= T.COACH_SLOT then members[#members + 1] = m end
    end
    table.sort(members, function(a, b) return a.position < b.position end)
    for _, m in ipairs(members) do
      local place = T.is_staff(m.position) and 2 or (m.position < T.STARTER_COUNT and 0 or 1)
      local at = #out
      out[at + 1], out[at + 2] = m.handle, place
      out[at + 3] = place == 2 and staff_slot_bits(m.handle) or 0
    end
    return table.unpack(out)
  end

  function PassiveValue.CmdPlayerPassives(hdl)
    local e = player(u32(hdl or 0))
    local chara = e and actor_chara(e.actor) or 0
    if not chara or chara == 0 then return 0 end
    local ids = {}
    for k = 0, (slots_off() and 0 or K.N_SLOTS) - 1 do
      local id, unlocked = PassivesLib.slot_passive(chara, k, K.PLAYER_COPY)
      if unlocked and id ~= 0 then ids[#ids + 1] = id end
    end
    local own = PassivesLib.own_passive(chara, K.SIGNATURE_ID_ONLY)
    if own ~= 0 then ids[#ids + 1] = own end
    local out = {}
    for _, id in ipairs(ids) do
      local p = passive_of_game_id(id)
      local amount, percent = hud_amount(p, id, e.level or 1, e)
      local at = #out
      out[at + 1], out[at + 2], out[at + 3], out[at + 4] = id, live_levels(p, e.card), amount, percent
    end
    return #ids, table.unpack(out)
  end

  local PASSIVE_MOVE_KIND = "passive"   -- the [move_kinds] word of the skill table's passive category
  local HUD_ICONS = nil                 -- [skill category] = the match HUD sprite its [[VRFW.Menu.SkillTab]] names

  -- The hud_icon of every declared skill tab, by category (a later mod's tab wins), read once.
  local function hud_icons()
    if HUD_ICONS then return HUD_ICONS end
    HUD_ICONS = {}
    for _, t in ipairs(VRFW.declarations.entries("VRFW.Menu.SkillTab")) do
      local r = t.record
      if type(r.category) == "number" and type(r.hud_icon) == "string" and r.hud_icon ~= "" then
        HUD_ICONS[r.category] = r.hud_icon
      end
    end
    return HUD_ICONS
  end

  -- The move files' `hud_icon` keys, read through a pick of the two key paths (the files' other keys stay out).
  local MOVE_TYPE, MOVE_ICON_PATHS = "VRFW.Hissatsu", { "add.id", "add.hud_icon" }
  local MOVE_ICONS = nil   -- [move id] = the team buff icon sprite its own [[add]] names

  -- The `hud_icon` of every new move that writes one, by move id (a later mod's declaration wins), read once.
  local function move_icons()
    if MOVE_ICONS then return MOVE_ICONS end
    MOVE_ICONS = {}
    local ok, files = pcall(VRFW.files.declarations, MOVE_TYPE, MOVE_ICON_PATHS)
    if not ok then
      warn("move hud icons not read (" .. tostring(files) .. "): the passive moves show their category's icon")
      return MOVE_ICONS
    end
    for _, f in ipairs(files) do
      local list = type(f.data) == "table" and f.data.add or nil
      for _, d in ipairs(type(list) == "table" and list or {}) do
        if type(d.id) == "string" and type(d.hud_icon) == "string" and d.hud_icon ~= "" then
          local id = Id.technique(tostring(f.mod) .. "." .. d.id)
          if id then
            MOVE_ICONS[u32(id)] = d.hud_icon
          else
            warn(string.format("mods/%s/%s: move %s: hud_icon of an unknown move: left out", tostring(f.mod), tostring(f.file), d.id))
          end
        end
      end
    end
    return MOVE_ICONS
  end

  -- CMND_VRFW_PASSIVE_MOVES(actor handle) -> count, then three values per move of the passive category in his match
  -- move slots: its skill id, its own match HUD icon (`hud_icon` of its [[add]]: a sprite of the team buff icon atlas,
  -- "" = none) and the match HUD sprite of its category's skill tab (`hud_icon`: a sprite of icon_common, "" = none).
  function PassiveValue.CmdPassiveMoves(hdl)
    local e = player(u32(hdl or 0))
    if not e then return 0 end
    local skills = {}
    for skill in pairs(moves_of_player(e)) do skills[#skills + 1] = skill end
    table.sort(skills)
    local out, n = {}, 0
    for _, skill in ipairs(skills) do
      for _, kind in ipairs(VRFW.move_kinds.of(skill)) do
        if kind == PASSIVE_MOVE_KIND then
          local m = CS.move_info(skill)   -- defined further down; read when the command runs
          n = n + 1
          out[3 * n - 2], out[3 * n - 1], out[3 * n] = skill, move_icons()[u32(skill)] or "",
            (m and hud_icons()[m.category]) or ""
          break
        end
      end
    end
    return n, table.unpack(out)
  end

  -- CMND_VRFW_PASSIVE_ICON(game passive id) -> the icon "<mod>.<name>" its passive windows draw ("" = the game's buff
  -- icon of its effect): the icon of the passive's element ([[VRFW.ElementIcon]]) when one is declared, else its own.
  function PassiveValue.CmdIcon(id)
    local p = passive_of_game_id(u32(id or 0))
    if not p then return "" end
    return icon_of(p)
  end

  -- The match HUD side of a passive: "player" when every effect of it reaches only its carrier, "team" when one reaches
  -- more players, nil when an effect names no side (passive_block.toml [scopes]; docs/internal/types/passive.md).
  local SIDE_PLAYER, SIDE_TEAM = "player", "team"
  local Side = { game = {}, icons = nil, defs = nil }   -- game: [game passive id] = side or false; icons: [buff icon] = side

  -- the side of several sides (false = unknown): nil when one is unknown or there is none, "team" when one is the team's
  local function side_join(sides)
    if #sides == 0 then return nil end
    local out = SIDE_PLAYER
    for _, s in ipairs(sides) do
      if not s then return nil end
      if s == SIDE_TEAM then out = SIDE_TEAM end
    end
    return out
  end

  -- a word table of passive_block.toml [scopes] (`targets`, `game_targets`)
  local function side_words(name)
    return (DATA.scopes or {})[name] or {}
  end

  -- the targets and buff icons of the game's effect definitions, read once
  local function side_definitions()
    if Side.defs == nil then
      local ok, defs = pcall(VRFW.passive_config.sources.definition_targets)
      if not ok then warn("passive sides: " .. tostring(defs)) end
      Side.defs = ok and defs or {}
    end
    return Side.defs
  end

  -- the side of one game effect definition, from its TARGET_DATA codes
  local function definition_side(def)
    local d = side_definitions()[def]
    local sides = {}
    for _, code in ipairs(d and d.targets or {}) do
      sides[#sides + 1] = side_words("game_targets")[tostring(code)] or false
    end
    return side_join(sides)
  end

  -- the side of a game passive's own effect definitions
  local function game_definitions_side(id)
    local ok, by_id = pcall(VRFW.passive_config.sources.definitions_by_passive)
    local sides = {}
    for _, def in ipairs(ok and by_id[id] or {}) do sides[#sides + 1] = definition_side(def) or false end
    return side_join(sides)
  end

  -- the side of a declared passive: a block without `target` names its own `scope`, any other effect its `target` word
  local function declared_side(p)
    if p.staff then return SIDE_TEAM end
    local words = side_words("targets")
    local sides = {}
    for _, b in ipairs(p.effects) do
      sides[#sides + 1] = b.meta.scope or words[b.v.target or "self"] or false
    end
    return side_join(sides)
  end

  -- the side of a game passive: its declaration's when a mod declares it, else its game definitions'
  local function game_passive_side(id)
    local known = Side.game[id]
    if known ~= nil then return known or nil end
    local p = passive_of_game_id(id)
    local s = p and declared_side(p) or game_definitions_side(id)
    Side.game[id] = s or false
    return s
  end

  -- CMND_VRFW_PASSIVE_SCOPE(passive) -> its match HUD side, "player" or "team" ("" = its data names none): a game passive
  -- id, or the key "<mod>.<name>" of a declared passive (the keys CMND_VRFW_PASSIVE_GRANTED answers).
  function PassiveValue.CmdScope(passive)
    if type(passive) == "string" then
      local p = DATA.passives[passive]
      return p and declared_side(p) or ""
    end
    return game_passive_side(u32(passive or 0)) or ""
  end

  -- CMND_VRFW_PASSIVE_CLOCK() -> the time now (ms) on the clock the menu feed VRFW.passive_stacks counts in
  function PassiveValue.CmdClock()
    return VRFW.now_ms()
  end

  -- CMND_VRFW_BUFF_ICON_SCOPE(buff icon type) -> the side of the game's buff row tile of that icon (one tile sums every
  -- definition that names the icon): "player" or "team" when all of them name that side, "mixed" when they name both,
  -- "" when none names the icon or one names no side.
  function PassiveValue.CmdBuffIconScope(icon)
    if Side.icons == nil then
      local found = {}
      for def, d in pairs(side_definitions()) do
        local s = definition_side(def) or false
        for _, i in ipairs(d.icons) do
          local f = found[i] or {}
          found[i] = f
          f[s] = true
        end
      end
      Side.icons = {}
      for i, f in pairs(found) do
        Side.icons[i] = f[false] and "" or (f[SIDE_PLAYER] and f[SIDE_TEAM]) and "mixed" or f[SIDE_TEAM] and SIDE_TEAM or SIDE_PLAYER
      end
    end
    return Side.icons[tonumber(icon) or -1] or ""
  end

  -- The series the player traits of a game passive name (its Count and condition blocks): the series names they list
  -- and whether one asks for the carrier's own series (same_saga_as_holder). Nil when they name none.
  local SERIES_TRAITS = {}   -- [game passive id] = { names = {...}, own = bool } or false

  local function series_traits(id)
    local known = SERIES_TRAITS[id]
    if known ~= nil then return known or nil end
    local p = passive_of_game_id(id)
    local found = { names = {}, own = false }
    for _, list in ipairs(p and { p.counts, p.conditions } or {}) do
      for _, b in ipairs(list) do
        local t = b.trait and b.trait.v
        if t then
          for _, name in ipairs(t.series or {}) do found.names[#found.names + 1] = name end
          if t.same_saga_as_holder then found.own = true end
        end
      end
    end
    local named = #found.names > 0 or found.own
    SERIES_TRAITS[id] = named and found or false
    return named and found or nil
  end

  -- The source series of the character a status handle stands for (nil when unknown).
  local function carrier_series(hdl)
    local h = lineup_entry(hdl)
    local okc, c = pcall(VRFW.character.character, h and h.chara or 0)
    return (okc and type(c) == "table" and type(c.series) == "number") and c.series or nil
  end

  -- CMND_VRFW_PASSIVE_SERIES(game passive id, charaHdl) -> the series number the passive's player traits name, the
  -- carrier's own one for a same_saga_as_holder trait; 0 when they name none or more than one.
  function PassiveValue.CmdSeries(id, hdl)
    local traits = series_traits(u32(id or 0))
    if not traits then return 0 end
    local found = nil
    for _, name in ipairs(traits.names) do
      local ok, n = pcall(VRFW.character.series_of, name)
      if not ok or type(n) ~= "number" or (found ~= nil and found ~= n) then return 0 end
      found = n
    end
    if traits.own then
      local n = carrier_series(u32(hdl or 0))
      if n == nil or (found ~= nil and found ~= n) then return 0 end
      found = n
    end
    return found or 0
  end

  pcall(passive_of_game_id, 0)
  pcall(tags_of, 0)
  -- every pool a block of any list names (until 2026-11-29 only the counts' pools: 12 more were evaluated in a match
  -- frame, the `team_groups: pool ...` lines of the first match:tension_pay, lasting effects 18.3 ms)
  for _, p in pairs(DATA.passives) do
    for _, list in ipairs({ p.triggers, p.conditions, p.counts, p.filters, p.effects }) do
      for _, b in ipairs(list or {}) do
        local v = b.trait and b.trait.v
        for _, g in ipairs(v and v.team_groups or {}) do pcall(TeamGroups.members, g) end
      end
    end
  end
end

-- the last restart's kicker and kind (set_piece) until another player has the ball (possession): SetPiece blocks
local SET_PIECE = nil
local NEED_SET_PIECE = false
for _, b in pairs(DATA.blocks) do
  if b.type == "SetPiece" then NEED_SET_PIECE = true end
end

local BALL = { at = -1e12, handle = 0 }
K.BALL_EVERY_MS = 100
K.PIECE_END_MS = 500   -- a set piece still counts for an event this long after another player got the ball

local function ball_owner()
  local now = VRFW.now_ms()
  if now - BALL.at < K.BALL_EVERY_MS then return BALL.handle end
  BALL.at = now
  local ok, hdl = pcall(VRFW.ai.ball)
  BALL.handle = (ok and type(hdl) == "number") and u32(hdl) or 0
  return BALL.handle
end

-- The clock the seconds of a passive count on (a Stack's duration_s, a Limit's cooldown_s): milliseconds of play since
-- `match:start`. It stands while the match does (pause, cut-in, set piece, goal scene, half-time): CS.play_tick.
CS.play_ms = 0

local STACKS = {}   -- [owner, CS.owner_of][passive key] = { n, at, half, ends } (`ends`: when each stack of its own time ends, the first one first)
local DIRTY = true
local NEXT_EXPIRY = math.huge

local function current_half(ev)
  local m = (ev and ev.match) or VRFW.match() or {}
  return m.half
end

-- whose spirits a SpiritsOut block counts, seen from carrier h
K.COUNT_WHO = {
  teammates = function(h, e) return e.team == h.team and e.handle ~= h.handle end,
  team = function(h, e) return e.team == h.team end,
  opponents = function(h, e) return e.team ~= h.team end,
}

-- the family / partner count of a SpiritsOut block for carrier h: the players with one of its spirits out
local function spirits_out(h, b)
  local set, who = aura_set(b), K.COUNT_WHO[b.v.who] or K.COUNT_WHO.teammates
  local n = 0
  for _, e in ipairs(PLAYERS or {}) do
    if e.spirit ~= 0 and set[e.spirit] and who(h, e) then n = n + 1 end
  end
  return math.min(n, b.v.max or n)
end

-- the stacks a passive starts with, at kick-off and whenever he starts carrying it: its Stack's `start` (a levels
-- passive's start level), else 0
local function start_stacks(p)
  return p.stack and p.stack.v.start or 0
end

-- the stacks `s`, each of its own time, without the ones that ended by `now`
function CS.drop_ended(s, now)
  while s.ends[1] and s.ends[1] <= now do table.remove(s.ends, 1) end
  if #s.ends < s.n then s.n, DIRTY = #s.ends, true end
end

-- Whose what passive `p` of carrier `h` remembers is (stacks, seconds, limits, event counts): the carrier's, or the
-- team's when its first player on the pitch holds it for the team, so it stays when another player takes that place.
function CS.owner_of(h, p)
  return (p.staff == "team" or p.archetype) and "team " .. tostring(h.team) or h.handle
end

-- the memory `by_owner` of the owner of carrier `h`'s passive `p`, made when it has none
function CS.memory_of(by_owner, h, p)
  local of = CS.owner_of(h, p)
  local mine = by_owner[of]
  if mine == nil then
    mine = {}
    by_owner[of] = mine
  end
  return mine
end

-- what the memory `by_owner` holds under `key` for carrier `h`'s passive `p` (nil = nothing)
function CS.remembered(by_owner, h, p, key)
  local mine = by_owner[CS.owner_of(h, p)]
  return mine and mine[key]
end

-- the stacks of the passive for carrier `h` (always 1 without a trigger), 0 = off; ended stacks go back to the start
local function stacks(h, p, ev)
  if #p.triggers == 0 then return 1 end
  local s = CS.remembered(STACKS, h, p, p.key)
  if not s then return start_stacks(p) end
  if s.n <= 0 then return 0 end
  local st = p.stack and p.stack.v
  local base = start_stacks(p)
  if s.ends then
    CS.drop_ended(s, CS.play_ms)
  elseif s.n ~= base and st and st.duration_s > 0 and CS.play_ms - s.at >= st.duration_s * 1000 then
    s.n, DIRTY = base, true
    return base
  end
  if s.n ~= base and st and st.per_half and s.half ~= nil and current_half(ev) ~= s.half then
    s.n, DIRTY, s.ends = base, true, s.ends and {}
    return base
  end
  return s.n
end

-- the passive's strength for carrier `h`: its stacks × its counts, 0 = off
local function level(h, p, ev)
  local n = stacks(h, p, ev)
  for _, b in ipairs(p.counts) do
    if n <= 0 then break end
    if b.type == "Count" then
      n = n * math.min(count_trait(b, h), b.v.max)
    elseif b.type == "ResourceSteps" then
      n = n * CS.resource_steps(b, h)
    elseif b.type == "ArchetypeRanks" then
      local number = CS.archetype_number(b.v.archetype)
      local has_it = number and CS.archetype_of(h.team, number)
      n = n * (has_it and has_it.gained or 0)
    elseif b.type == "MatchSteps" then
      n = n * CS.match_steps(b, h, ev)
    else
      n = n * spirits_out(h, b)
    end
  end
  return n
end

-- a team's Bond Power gauge in % of the full one; nil = unreadable
function CS.bond_percent(team)
  if type(team) ~= "number" then return nil end
  local cur, max = VRFW.match.bond(team)
  if type(cur) ~= "number" or (tonumber(max) or 0) <= 0 then return nil end
  return cur * 100 / max
end

-- what the keeper of team `team` has now, in %: his gauge (`energy`) or his `barrier` (nil = no barrier in this match)
function CS.keeper_percent(team, of)
  local energy, barrier = VRFW.match.keeper(team)
  if of == "barrier" then return barrier end
  return energy
end

-- how much the keeper of carrier `h`'s team, or of the other, has lost of it
function CS.keeper_lost(h, other, of)
  local has = CS.keeper_percent(other and 1 - h.team or h.team, of)
  return has and 100 - has or 0
end

-- what a MatchSteps block counts, for carrier `h`: one function per word of its `of`
K.MATCH_NUMBERS = {
  minutes = function(_, m) return type(m.clock) == "number" and m.clock / 60 or 0 end,
  goals_behind = function(_, _, mine, theirs) return theirs - mine end,
  goals_ahead = function(_, _, mine, theirs) return mine - theirs end,
  goals_scored = function(_, _, mine) return mine end,
  goals_conceded = function(_, _, _, theirs) return theirs end,
  tension = function(h)
    local cur, max = CS.tension_of(h.team)
    return cur and max > 0 and cur * 100 / max or 0
  end,
  bond = function(h) return CS.bond_percent(h.team) or 0 end,
  barrier_lost = function(h) return CS.keeper_lost(h, false, "barrier") end,
  rival_barrier_lost = function(h) return CS.keeper_lost(h, true, "barrier") end,
  keeper_energy_lost = function(h) return CS.keeper_lost(h, false, "energy") end,
  rival_keeper_energy_lost = function(h) return CS.keeper_lost(h, true, "energy") end,
}
function CS.match_steps(b, h, ev)
  local m = (ev and ev.match) or VRFW.match() or K.NO_EVENT
  local s = type(m.score) == "table" and m.score or K.NONE
  if type(h.team) ~= "number" then return 0 end
  local number = K.MATCH_NUMBERS[b.v.of](h, m, tonumber(s[h.team + 1]) or 0, tonumber(s[2 - h.team]) or 0)
  return math.max(0, math.min(math.floor(number / b.v.every + 1e-6), b.v.max))
end

-- what `work(h)` gives for player `h`, worked out once per frame
function CS.once_a_frame(kept, h, work)
  local c = kept[h.handle]
  if c == nil then
    c = { frame = -1 }
    kept[h.handle] = c
  end
  if c.frame ~= FRAME or not CS.frames_counted then c.frame, c.value = FRAME, work(h) end
  return c.value
end

-- the player on the pitch of carrier `h`'s team (himself too with `self`) or of the other with the lowest `score(e)`
function CS.best_of(h, same_team, self, score)
  local best, least = nil, math.huge
  for _, e in ipairs(CS.pitch_players()) do
    if (e.team == h.team) == same_team and (self or e.handle ~= h.handle) then
      local n = score(e)
      if n and n < least then best, least = e.handle, n end
    end
  end
  return best
end

-- the nearest player to carrier `h`, of his team or of the other; nil on the bench or when no place is readable
function CS.nearest(h, same_team)
  local a = not h.bench and CS.positioned_actor(h.handle)
  if not a or not a.x then return nil end
  return CS.best_of(h, same_team, false, function(e)
    local o = CS.positioned_actor(e.handle)
    return o and o.x and (a.x - o.x) ^ 2 + (a.z - o.z) ^ 2
  end)
end

-- the actor of a position condition (Zone / Near), read once per frame: each read is a new table
function CS.positioned_actor(hdl)
  if not CS.frames_counted then return VRFW.actor(hdl) end
  local kept = CS.positions[hdl]
  if kept == nil then
    kept = { frame = -1 }
    CS.positions[hdl] = kept
  end
  if kept.frame ~= FRAME then kept.frame, kept.actor = FRAME, VRFW.actor(hdl) end
  return kept.actor
end

-- player `e` stands within `metres` of carrier `h` (the carrier himself always does; an unread position never does)
function CS.within(metres, h, e)
  if h.bench then return false end
  if e.handle == h.handle then return true end
  local a, b = CS.positioned_actor(h.handle), CS.positioned_actor(e.handle)
  if not a or not b or not a.x or not b.x then return false end
  return (a.x - b.x) ^ 2 + (a.z - b.z) ^ 2 <= metres * metres
end

-- a Present / Count / Absent block that counts only the players near the carrier (`metres`): it reads positions
function CS.counts_near(b)
  return (b.type == "Present" or b.type == "Count" or b.type == "Absent") and (tonumber(b.v.metres) or 0) > 0
end

-- a team's axis along the pitch, read once per frame: the halfway z and +1 / -1 toward the goal it attacks (the game's ends)
function CS.team_axis(team)
  local kept = CS.axes[team]
  if kept == nil then
    kept = { frame = -1 }
    CS.axes[team] = kept
  end
  if kept.frame ~= FRAME or not CS.frames_counted then
    local _, own = VRFW.ai.own_goal(team)
    local _, other = VRFW.ai.own_goal(1 - team)
    kept.frame, kept.mid, kept.sign = FRAME, nil, nil
    if type(own) == "number" and type(other) == "number" and other ~= own then
      kept.mid, kept.sign = (own + other) / 2, other > own and 1 or -1
    end
  end
  return kept.mid, kept.sign
end

-- The game's pitch boxes of the running match, read once per frame (Zone / TargetZone `area`).
function CS.pitch_field()
  local kept = CS.pitch
  if kept == nil then
    kept = { frame = -1 }
    CS.pitch = kept
  end
  if kept.frame ~= FRAME or not CS.frames_counted then kept.frame, kept.field = FRAME, VRFW.match.pitch.field() end
  return kept.field
end

-- `area` of a Zone / TargetZone block and `areas` of a Trait: the game's box (penalty box or goal area) at his team's own end
-- or the end it attacks; without a `kind`, that half of the pitch.
CS.ZONE_AREAS = {
  own_half = { toward = -1 }, enemy_half = { toward = 1 },
  own_penalty_box = { kind = "penalty_box", toward = -1 }, own_goal_area = { kind = "goal_area", toward = -1 },
  enemy_penalty_box = { kind = "penalty_box", toward = 1 }, enemy_goal_area = { kind = "goal_area", toward = 1 },
}

-- an actor of `team` stands in the box `area` names (false while the pitch or his team's direction is unknown)
function CS.in_area(area, a, team)
  local rule = CS.ZONE_AREAS[area]
  local mid, sign = CS.team_axis(team)
  if rule == nil or sign == nil then return false end
  if rule.kind == nil then return (a.z - mid) * sign * rule.toward >= 0 end
  local field = CS.pitch_field()
  return VRFW.match.pitch.inside(VRFW.match.pitch.box(field, sign * rule.toward, rule.kind), a.x, a.z)
end

-- an actor of `team` stands in a Zone / TargetZone area; frame team: z from the halfway line toward the goal his team attacks
function CS.in_zone(v, a, team)
  if not a or not a.x then return false end
  if v.area ~= nil and v.area ~= "" and not CS.in_area(v.area, a, team) then return false end
  local z = a.z
  if v.frame == "team" then
    local mid, sign = CS.team_axis(team)
    if mid == nil then return false end
    z = (a.z - mid) * sign
  end
  if #v.x == 2 and (a.x < math.min(v.x[1], v.x[2]) or a.x > math.max(v.x[1], v.x[2])) then return false end
  if #v.z == 2 and (z < math.min(v.z[1], v.z[2]) or z > math.max(v.z[1], v.z[2])) then return false end
  return true
end

-- a passive's conditions with the parts of its AnyOf / NoneOf blocks (kept on the passive)
function CS.all_conditions(p)
  local all = p.all_conditions
  if all == nil then
    all = PassivesLib.conditions_of(p)
    -- (kept for every passive at load: no new list when it holds nothing or just the passive's own conditions)
    local same = #all == #p.conditions
    for i = 1, same and #all or 0 do
      if all[i] ~= p.conditions[i] then same = false end
    end
    if same then all = p.conditions end
    p.all_conditions = all
  end
  return all
end

-- a counted trigger of a passive with a Limit block: its time and counts
function CS.note_limit(h, p, ev)
  if p.has_limit == nil then
    p.has_limit = false
    for _, b in ipairs(CS.all_conditions(p)) do
      if b.type == "Limit" then p.has_limit = true end
    end
  end
  if not p.has_limit then return end
  local mine = CS.memory_of(CS.limits, h, p)
  local half = current_half(ev)
  local l = mine[p.key]
  if l == nil then
    l = { at = 0, n = 0, half = half, n_half = 0 }
    mine[p.key] = l
  end
  if l.half ~= half then l.half, l.n_half = half, 0 end
  l.at, l.n, l.n_half = CS.play_ms, l.n + 1, l.n_half + 1
end

-- A levels passive (its Stack's kind = "levels") went from level `from` to `to` on carrier `h`: the signal
-- "<CS.LEVEL_SIGNAL>:<from>:<to>:<passive key>" with his handle tells the other scripts (a mod's HUD pops it).
CS.LEVEL_SIGNAL = "VRFW.passive_level"
function CS.level_changed(h, p, from, to)
  if from == to or not (p.stack and p.stack.v.kind == "levels") then return end
  local ok, why = pcall(VRFW.signal, string.format("%s:%d:%d:%s", CS.LEVEL_SIGNAL, from, to, p.key), h.handle)
  if not ok then warn(p.key .. ": the level signal failed: " .. tostring(why)) end
end

-- trigger `b` of the passive fired for carrier `h`: its step of stacks, within the Stack's max (no trigger block: one)
local function gain(h, p, ev, b)
  CS.note_limit(h, p, ev)
  local mine = CS.memory_of(STACKS, h, p)
  local from = stacks(h, p, ev)
  local s = mine[p.key] or { n = from }
  local max = p.stack and p.stack.v.max or 1
  local step = b and b.v.step or 1
  if max == 0 then
    s.n = s.n + step
  elseif s.n < max then
    s.n = math.min(max, s.n + step)
  end
  s.at, s.half = CS.play_ms, current_half(ev)
  local st = p.stack and p.stack.v
  if st and st.own_time and st.duration_s > 0 then
    s.ends = s.ends or {}
    for _ = 1, step do s.ends[#s.ends + 1] = s.at + st.duration_s * 1000 end
    while #s.ends > s.n do table.remove(s.ends, 1) end
  end
  mine[p.key] = s
  CS.note_event_rival(h, p, ev)
  DIRTY = true
  if st and st.duration_s > 0 then NEXT_EXPIRY = math.min(NEXT_EXPIRY, s.at + st.duration_s * 1000) end
  CS.level_changed(h, p, from, s.n)
end

-- reset `b` of the passive fired for carrier `h`: his stacks drop to its `to` (never up)
local function reset(h, p, b)
  local to = b and b.v.to or 0
  local from = stacks(h, p, nil)
  if from <= to then return end
  local mine = CS.memory_of(STACKS, h, p)
  local s = mine[p.key]
  if s == nil then
    s = { n = from, at = CS.play_ms }
    mine[p.key] = s
    -- (stacks under the start go back to it when their time ends)
    local lasts = p.stack and p.stack.v.duration_s or 0
    if to > 0 and lasts > 0 then NEXT_EXPIRY = math.min(NEXT_EXPIRY, s.at + lasts * 1000) end
  end
  s.n, DIRTY = to, true
  while s.ends and #s.ends > to do table.remove(s.ends, 1) end
  CS.level_changed(h, p, from, to)
end

-- The live level of passive `p` on the player on the pitch whose card is `card` (the user's side first), while a match
-- runs and the passive list is read; nil otherwise (the caller shows the start level).
function CS.live_level(card, p)
  if PLAYERS == nil or card == 0 or not VRFW.in_match() then return nil end
  local found = nil
  for _, e in ipairs(PLAYERS) do
    if e.card == card and (found == nil or e.side == "user") then found = e end
  end
  return found and stacks(found, p, nil) or nil
end

-- event player `who` (an actor table or nil) seen from carrier `h`
K.BY = {
  -- (a carrier on the bench makes no event of his own)
  self = function(h, who) return not h.bench and who ~= nil and u32(who.handle) == h.handle end,
  teammate = function(h, who) return who ~= nil and who.team == h.team and u32(who.handle) ~= h.handle end,
  team = function(h, who) return who ~= nil and who.team == h.team end,
  opponent = function(h, who) return who ~= nil and who.team ~= nil and who.team ~= h.team end,
  anyone = function() return true end,
}

-- player `t` is a target of effect values `v` of carrier `h`
K.TARGET = {
  self = function(h, t) return t.handle == h.handle end,
  teammates = function(h, t) return t.team == h.team and t.handle ~= h.handle end,
  team = function(h, t) return t.team == h.team end,
  opponents = function(h, t) return t.team ~= h.team end,
  all = function() return true end,
  -- the rival of the carrier's last counted trigger of this passive (the receiver of his pass on match:kizuna_gain)
  event_rival = function(h, t, p)
    return p ~= nil and CS.remembered(CS.event_rivals, h, p, p.key) == t.handle
  end,
  nearest = function(h, t)
    return t.team == h.team and CS.once_a_frame(CS.near_mate, h, function() return CS.nearest(h, true) end) == t.handle
  end,
  nearest_opponent = function(h, t)
    return t.team ~= h.team and CS.once_a_frame(CS.near_rival, h, function() return CS.nearest(h, false) end) == t.handle
  end,
  -- the last player whose pass reached the carrier (CS.note_passer)
  passer = function(h, t) return t.team == h.team and CS.passers[h.handle] == t.handle end,
  same_position = function(h, t) return t.team == h.team and t.position == h.position end,
  highest_level = function(h, t)
    return t.team == h.team and CS.once_a_frame(CS.top_level, h, function()
      return CS.best_of(h, true, true, function(e) return -(e.player_level or 1) end)
    end) == t.handle
  end,
  lowest_level = function(h, t)
    return t.team == h.team and CS.once_a_frame(CS.low_level, h, function()
      return CS.best_of(h, true, true, function(e) return e.player_level or 1 end)
    end) == t.handle
  end,
}
-- the targets that follow where the players stand
K.MOVING_TARGETS = { nearest = true, nearest_opponent = true }
CS.near_mate, CS.near_rival, CS.top_level, CS.low_level, CS.passers, CS.shields = {}, {}, {}, {}, {}, {}

-- the last player whose pass reached each one (match:kizuna_gain: the passer, the receiver)
function CS.note_passer(ev)
  local to, from = ev.rival and ev.rival.handle, ev.actor and ev.actor.handle
  if not to or not from or CS.passers[u32(to)] == u32(from) then return end
  CS.passers[u32(to)], DIRTY, ANSWER_EPOCH = u32(from), true, ANSWER_EPOCH + 1
end

-- remembers the rival of event `ev` as the event_rival target of carrier `h`'s passive `p` (an event without one keeps none)
function CS.note_event_rival(h, p, ev)
  local r = ev and ev.rival
  local kept, now = CS.memory_of(CS.event_rivals, h, p), (r ~= nil and r.handle) and u32(r.handle) or nil
  if kept[p.key] ~= now then kept[p.key], DIRTY = now, true end
end

-- the target filters of a passive (Near, TargetZone): one function per type
K.FILTERS = {
  Near = function(v, h, t) return CS.within(v.metres, h, t) end,
  TargetZone = function(v, _, t) return CS.in_zone(v, CS.positioned_actor(t.handle), t.team) end,
}

local function is_target(h, v, t, p, b, when_held)
  -- a player on the bench is the target of his own passives only
  if t.bench and t.handle ~= h.handle then return false end
  -- an effect's own `when` conditions (read for its carrier, at the moment, not for the target; `when_held`: the caller did)
  if b and b.when and not when_held and not CS.when_ok(b, h, p) then return false end
  local f = K.TARGET[v.target or "self"]
  if not f or not f(h, t, p) then return false end
  if DATA.has_shield and t.team ~= h.team and CS.shielded(t) then return false end
  -- a team-only event player (a team's gain no player earned): only the side words hold
  if t.handle == 0 then
    return not (b and b.trait ~= nil) and #(p and p.filters or {}) == 0 and #(v.positions or {}) == 0 and #(v.elements or {}) == 0
  end
  if b and b.trait ~= nil and not trait_ok(b.trait, h, t) then return false end
  for _, b in ipairs(p and p.filters or {}) do
    local g = K.FILTERS[b.type]
    if g and not g(b.v, h, t) then return false end
  end
  if v.positions and #v.positions > 0 then
    local ok = false
    for _, w in ipairs(v.positions) do
      if DATA.positions[w] == t.position then ok = true end
    end
    if not ok then return false end
  end
  if v.elements and #v.elements > 0 and not has(v.elements, t.element) then return false end
  -- an effect with `area` reaches a target inside that pitch box (with `area_outside`, outside it)
  if v.area ~= nil and v.area ~= "" then
    local a = CS.positioned_actor(t.handle)
    local inside = a ~= nil and a.x ~= nil and CS.in_area(v.area, a, t.team)
    if inside == (v.area_outside == true) then return false end
  end
  return true
end

local MOVES = nil   -- [skill id] = { category, flags }

-- the skill table's rows with only the columns move_info keeps, and each column's position (the whole rows are megabytes of Lua tables)
function CS.move_rows()
  return VRFW.move_kinds.rows({ "skill_id", "category", "skill_effect_bit_flag", "partner_type", "foul_rate" })
end

local function move_info(skill)
  if MOVES == nil then
    MOVES = {}
    local ok, rows, column = pcall(CS.move_rows)
    if not ok then
      warn("skill/skill not readable: " .. tostring(rows) .. ": no move condition matches")
      rows = {}
    end
    for _, r in ipairs(rows) do
      local id = r[column.skill_id or 0]
      if id then
        MOVES[u32(id)] = { category = r[column.category or 0] or 0, flags = u32(r[column.skill_effect_bit_flag or 0] or 0),
          performers = math.max(1, tonumber(r[column.partner_type or 0]) or 1), foul = (tonumber(r[column.foul_rate or 0]) or 0) > 0 }
      end
    end
  end
  return MOVES[u32(skill)]
end
CS.move_info = move_info

-- the move `skill` is one of the kinds (empty = any)
local function move_kind_ok(kinds, skill)
  if not kinds or #kinds == 0 then return true end
  local m = skill and move_info(skill)
  if not m then return false end
  for _, k in ipairs(kinds) do
    local d = DATA.move_kinds[k]
    if d and d.category == m.category and (not d.flag or bit32.band(m.flags, d.flag) ~= 0) then return true end
  end
  return false
end

-- one gameplay roll of passive `p` of carrier `h`: true `percent` % of the time. Each passive of each player has its own
-- stream, so in an online match a roll only one PC makes never shifts the others'
local function roll(percent, h, p)
  if percent >= 100 then return true end
  return VRFW.random.below(100, string.format("passive.%s.%08X", tostring(p and p.key), h.handle)) < percent
end

local function score_state(h, ev)
  local m = (ev and ev.match) or VRFW.match() or {}
  local s = m.score
  if type(s) ~= "table" or type(h.team) ~= "number" then return nil end
  local mine, theirs = s[h.team + 1], s[2 - h.team]
  if type(mine) ~= "number" or type(theirs) ~= "number" then return nil end
  if mine > theirs then return "leading" elseif mine < theirs then return "trailing" end
  return "level"
end

-- one function per condition type: (block values, carrier, event, block, counting) -> holds.
local function fraction(t)
  if type(t) == "number" then return (t >= 0 and t <= 1) and t or nil end
  if type(t) ~= "string" or t == "" then return nil end
  local a, b = string.match(t, "^%s*([%d%.]+)%s*/%s*([%d%.]+)%s*$")
  local v
  if a ~= nil then
    a, b = tonumber(a), tonumber(b)
    if a == nil or b == nil or b == 0 then return nil end
    v = a / b
  else
    v = tonumber(t)
  end
  if v == nil or v < 0 or v > 1 then return nil end
  return v
end

-- a team's tension gauge (VRFW.match.tension: the HUD's points): cur, max; nil = unreadable
function CS.tension_of(team)
  if type(team) ~= "number" or type(VRFW.match.tension) ~= "function" then return nil end
  local ok, cur, max = pcall(VRFW.match.tension, team)
  if not ok or type(cur) ~= "number" then return nil end
  return cur, tonumber(max) or 0
end

-- a player's unit aura bits ([aura_bits]), read at most once per CS.aura_every_ms
function CS.aura_of(e)
  local now = VRFW.now_ms()
  local c = CS.aura_bits[e.handle]
  if c and now - c.at < CS.aura_every_ms then return c.bits end
  local bits = Actors.aura_flags(e.actor) or 0
  if c then c.at, c.bits = now, bits else CS.aura_bits[e.handle] = { at = now, bits = bits } end
  return bits
end

-- the aura bits a block asks (`kinds`; `auras` of a Trait)
function CS.mask_of(b)
  local m = CS.aura_mask[b.key]
  if m then return m end
  m = 0
  for _, k in ipairs(b.v.auras or b.v.kinds) do m = bit32.bor(m, tonumber(DATA.aura_bits[k]) or 0) end
  CS.aura_mask[b.key] = m
  return m
end

CS.aura_who = {
  self = function(h, e) return e.handle == h.handle end,
  teammates = function(h, e) return e.team == h.team and e.handle ~= h.handle end,
  team = function(h, e) return e.team == h.team end,
  opponents = function(h, e) return e.team ~= h.team end,
  anyone = function() return true end,
}

-- the element wheel ([matchup] wheel: the rule catalog's element records): [element name] = the element name it beats
-- the type of the file the wheel names and the v1 header of its element rows
K.WHEEL_TYPE, K.WHEEL_RECORD = "VRFW.Rule.Catalog", "element"

function CS.wheel_of()
  if CS.wheel then return CS.wheel end
  local w = {}
  CS.wheel = w
  local path = VRFW.declarations.beside(DATA.matchup_file, DATA.matchup.wheel)
  local ok, t = pcall(VRFW.files.toml_cached, path or "")
  local rows = ok and VRFW.declarations.type_records(K.WHEEL_TYPE, t, K.WHEEL_RECORD) or nil
  if not rows then
    warn("[matchup] wheel: no element records in " .. tostring(path) .. " (Rival matchup never holds)")
    return w
  end
  local by_id = {}
  for _, r in ipairs(rows) do by_id[r.id] = r.name end
  for _, r in ipairs(rows) do
    if r.beats and by_id[r.beats] then w[r.name] = by_id[r.beats] end
  end
  return w
end

function CS.event_count(h, p, b, ev)
  local c = CS.remembered(CS.counts, h, p, b.key)
  if not c then return 0 end
  if b.v.per_half and c.half ~= current_half(ev) then return 0 end
  return c.n
end

-- the regular length (game seconds) of the running half, read once per half (Clock last_minutes / added_time)
function CS.half_length(half)
  local hl = CS.half
  if hl.half == half and hl.length > 0 then return hl.length end
  local ok, p = pcall(VRFW.match.period)
  local len = ok and type(p) == "table" and tonumber(p.length) or 0
  hl.half, hl.length = half, len
  return len
end

-- ResourceSteps: the steps of the carrier's value of a match resource (a team gauge: his team's), up to `max`
function CS.resource_steps(b, h)
  local ok, r = pcall(VRFW.resource.get, b.v.resource, h.handle)
  if not ok or type(r) ~= "table" or type(r.cur) ~= "number" then return 0 end
  return math.min(math.floor(r.cur / b.v.every), b.v.max)
end

-- the number of an archetype: the game's by itself, a declared one's (<mod>.<name>) in its declaration, false = none
CS.archetype_numbers = nil
function CS.archetype_number(key)
  if CS.archetype_numbers == nil then
    CS.archetype_numbers = {}
    local ok, files = pcall(VRFW.files.declarations, "VRFW.Character.Archetype")
    for _, f in ipairs(ok and type(files) == "table" and files or {}) do
      for _, a in ipairs(type(f.data) == "table" and type(f.data.add) == "table" and f.data.add or {}) do
        if type(a.id) == "string" and tonumber(a.number) then CS.archetype_numbers[tostring(f.mod) .. "." .. a.id] = tonumber(a.number) end
      end
    end
  end
  local n = tonumber(key) or CS.archetype_numbers[key]
  if n == nil then
    warn("Archetype: no declared archetype " .. tostring(key) .. " (the block never holds)")
    CS.archetype_numbers[key] = false
  end
  return n or false
end

-- Archetype: the archetype of the carrier's team (or the other) is `archetype`, at a rank within min..max when they say one
function CS.archetype_ok(v, h)
  if type(h.team) ~= "number" then return false end
  local want = CS.archetype_number(v.archetype)
  if not want then return false end
  local has_it = CS.archetype_of(v.side == "opponents" and 1 - h.team or h.team, want)
  return has_it ~= nil and has_it.rank >= v.min and (v.max == 0 or has_it.rank <= v.max)
end

-- the goal a team defends, its middle: x, z (nil = unreadable)
CS.goals = {}
function CS.goal_of(team)
  local kept = CS.goals[team]
  if kept == nil then
    kept = { frame = -1 }
    CS.goals[team] = kept
  end
  if kept.frame ~= FRAME or not CS.frames_counted then
    kept.frame = FRAME
    kept.x, kept.z = VRFW.ai.own_goal(team)
  end
  return kept.x, kept.z
end

-- who took the set piece `sp`, seen from carrier `h`
K.TAKER = {
  self = function(h, sp) return sp.handle == h.handle end,
  team = function(h, sp) return sp.team == h.team end,
  opponents = function(h, sp) return sp.team ~= nil and sp.team ~= h.team end,
}

-- what player `hdl` has of the stamina resource, in points (nil = no gauge)
function CS.stamina_of(hdl)
  local ok, r = pcall(VRFW.resource.get, K.STAMINA, hdl)
  return ok and type(r) == "table" and tonumber(r.cur) or nil
end

-- the shot of event `ev` and the one its chain goes on from; nil when it goes on with none. The chain already holds a shot
-- that was launched; the event of a shot being made says itself whether it is chained (`ev.chained`).
function CS.chained_shot(ev)
  if ev.chained == false then return nil end
  local links = VRFW.match.shot_chain()
  local last = links[1]
  if last == nil then return nil end
  if ev.chained == nil then
    if not last.chained or links[2] == nil then return nil end
    return last, links[2]
  end
  local who = ev.actor
  if not who then return nil end
  local own = { team = who.team, element = ev.move_element }
  if u32(last.handle) ~= u32(who.handle) or u32(last.skill) ~= u32(ev.skill or 0) then return own, last end
  if links[2] == nil then return nil end
  own.element = own.element or last.element
  return own, links[2]
end

-- the team a block's `side` names, seen from carrier `h` (nil = he has none)
function CS.side_team(v, h)
  if type(h.team) ~= "number" then return nil end
  return v.side == "opponents" and 1 - h.team or h.team
end

local CONDITIONS = {
  Chain = function(v, _, ev)
    local shot, before = CS.chained_shot(ev)
    if shot == nil then return false end
    if v.after ~= "" and (shot.team == before.team) ~= (v.after == "own") then return false end
    if #v.elements > 0 and not has(v.elements, before.element) then return false end
    return not v.same_element or (shot.element ~= nil and shot.element == before.element)
  end,
  KeeperLevel = function(v, h)
    local team = CS.side_team(v, h)
    local percent = team and CS.keeper_percent(team, v.of)
    return percent ~= nil and percent >= v.from_percent and percent <= v.to_percent
  end,
  WallUp = function(v, h)
    local team = CS.side_team(v, h)
    return team ~= nil and VRFW.match.walls(team) >= v.from
  end,
  BallKept = function(v, h)
    local team = CS.side_team(v, h)
    return team ~= nil and VRFW.match.kept_ball() == team
  end,
  Pressing = function(v, h)
    local team = CS.side_team(v, h)
    if team == nil then return false end
    local pressers = VRFW.ai.pressers(team)
    if not v.himself then return #pressers > 0 end
    for _, hdl in ipairs(pressers) do
      if u32(hdl) == h.handle then return true end
    end
    return false
  end,
  Granted = function(v, h)
    for _, p in ipairs(h.passives) do
      if p.key == v.passive then return true end
    end
    return false
  end,
  MoveGrade = function(v, h, ev)
    if ev.skill == nil then return true end
    local grade = VRFW.match.move_grade(h.handle, ev.skill)
    return grade ~= nil and grade >= v.from and grade <= v.to
  end,
  BondLevel = function(v, h)
    local team = CS.side_team(v, h)
    local percent = team and CS.bond_percent(team)
    return percent ~= nil and percent >= v.from_percent and percent <= v.to_percent
  end,
  Formation = function(v, h)
    if type(h.team) ~= "number" then return false end
    local now = VRFW.ai.formation(v.side == "opponents" and 1 - h.team or h.team)
    return now ~= nil and u32(now) == Id.parse(v.formation, { hash_names = true })
  end,
  RivalState = function(v, h, ev, b)
    local r = CS.event_rival(ev)
    local e = r and player(r.handle)
    if not e then return false end
    local theirs, mine = e.player_level or 1, h.player_level or 1
    if (v.level == "higher" and theirs <= mine) or (v.level == "lower" and theirs >= mine) then return false end
    if v.stamina ~= "" then
      local his, own = CS.stamina_of(r.handle), CS.stamina_of(h.handle)
      if not his or not own or his == own or (his > own) ~= (v.stamina == "higher") then return false end
    end
    return #v.kinds == 0 or bit32.band(CS.aura_of(e), CS.mask_of(b)) ~= 0
  end,
  GoalDistance = function(v, h)
    if type(h.team) ~= "number" then return false end
    local a = CS.positioned_actor(h.handle)
    local x, z = CS.goal_of(v.goal == "own" and h.team or 1 - h.team)
    if not a or not a.x or type(x) ~= "number" then return false end
    local metres = math.sqrt((a.x - x) ^ 2 + (a.z - z) ^ 2)
    return metres >= v.from and (v.to == 0 or metres <= v.to)
  end,
  Archetype = function(v, h) return CS.archetype_ok(v, h) end,
  MoveElement = function(v, h, ev)
    if ev.move_element == nil then return true end
    if v.same_as_carrier and ev.move_element ~= h.element then return false end
    return #v.elements == 0 or has(v.elements, ev.move_element)
  end,
  Move = function(_, _, ev, b) return ev.skill == nil or moves_of(b)[u32(ev.skill)] == true end,
  MoveFamily = function(v, _, ev)
    if ev.skill == nil then return true end
    for _, name in ipairs(v.families) do
      local f = family_of(name)
      if f and f[u32(ev.skill)] then return true end
    end
    return false
  end,
  Wears = function(v, h, _, b) return wears_ok(v, h, b) end,
  WearsSet = function(v, h) return wears_set_ok(v, h) end,
  MoveKind = function(v, _, ev) return ev.skill == nil or move_kind_ok(v.kinds, ev.skill) end,
  Outcome = function(v, _, ev)
    if ev.arg == nil or ev.arg == "" then return false end
    return has(DATA.outcomes[v.result], ev.arg)
  end,
  Critical = function(v, _, ev)
    if v.who == "rival" then return ev.rival ~= nil and ev.rival.critical == true end
    return ev.critical == true
  end,
  CarrierElement = function(v, h) return has(v.elements, h.element) end,
  Present = function(v, h, _, b) return count_trait(b, h) >= v.min end,
  Absent = function(_, h, _, b) return count_trait(b, h) == 0 end,
  SetPiece = function(v, h, _, _, counting)
    local sp = SET_PIECE
    -- (the save of a set piece: the keeper may already have the ball)
    if sp == nil and counting and CS.ended_piece and VRFW.now_ms() - CS.ended_piece.ended < K.PIECE_END_MS then sp = CS.ended_piece end
    return sp ~= nil and K.TAKER[v.taker](h, sp) and has(v.kinds, sp.kind)
  end,
  Holder = function(v, h, _, b)
    local owner = ball_owner()
    if owner == 0 then return false end
    for _, e in ipairs(CS.pitch_players()) do
      if e.handle == owner then return on_side(v.side, v.others, h, e) and trait_ok(b.trait, h, e) end
    end
    return false
  end,
  By = function(_, h, ev, b)
    local who = ev.actor
    if not who then return false end
    local e = player(u32(who.handle))
    return e ~= nil and trait_ok(b.trait, h, e)
  end,
  CarriesPassive = function(v, h)
    for _, k in ipairs(v.passives) do
      if h.carried[Id.parse(k, { hash_names = true }) or 0] then return true end
    end
    return false
  end,
  Side = function(v, h) return h.side == v.side end,
  -- a team momentum's phase flag <momentum>.<user|rival>.phase (VRFW.Match.TeamMomentum), for the carrier's side or the other
  MomentumPhase = function(v, h)
    local side = h.side
    if v.side == "opponents" then side = side == "user" and "rival" or "user" end
    local ok, r = pcall(VRFW.flag, v.momentum .. "." .. tostring(side) .. ".phase")
    return ok and r ~= nil and r ~= 0
  end,
  HasBall = function(v, h)
    local a = VRFW.actor(h.handle)
    return (a ~= nil and a.has_ball == true) == (v.holds ~= false)
  end,
  -- the player of the event: where it says he stood (a pass: at its kick)
  Zone = function(v, h, ev)
    local a = ev and ev.actor
    if not (a and a.x and u32(a.handle) == u32(h.handle)) then a = CS.positioned_actor(h.handle) end
    return CS.in_zone(v, a, h.team)
  end,
  Score = function(v, h, ev) return has(v.states, score_state(h, ev)) end,
  Half = function(v, _, ev) return has(v.halves, current_half(ev)) end,
  Entered = function(v, h)
    local half = CS.entered[h.handle]
    return half ~= nil and has(v.halves, half)
  end,
  Clock = function(v, _, ev)
    local m = (ev and ev.match) or VRFW.match() or {}
    local c = m.clock
    if type(c) ~= "number" then return false end
    local from, to = fraction(v.half_fraction_from), fraction(v.half_fraction_to)
    if from ~= nil or to ~= nil then
      -- relative to the half's real length (the match period service: its regular length in the clock's seconds)
      local ok, p = pcall(VRFW.match.period)
      local len = ok and type(p) == "table" and tonumber(p.length) or 0
      if len <= 0 then return false end
      local part = c / len
      from, to = from or 0, to or 1
      return part >= from and (to >= 1 or part < to)
    end
    if (v.last_minutes or 0) > 0 or v.added_time then
      local len = CS.half_length(m.half)
      if len <= 0 then return false end
      if v.added_time and c < len then return false end
      if (v.last_minutes or 0) > 0 and c < len - v.last_minutes * 60 then return false end
    end
    return c >= v.from_minute * 60 and (v.until_minute == 0 or c < v.until_minute * 60)
  end,
  Chance = function(v, h, _, _, counting, p)
    if not counting then return true end
    return roll(v.percent, h, p)
  end,
  Carrier = function(_, h, _, b) return trait_ok(b.trait, h, h) end,
  PlayerLevel = function(v, h)
    local lv = h.player_level or 1
    return lv >= v.from and lv <= v.to
  end,
  AuraActive = function(v, h, _, b)
    local mask = CS.mask_of(b)
    if mask == 0 then return false end
    if v.who == "self" then return bit32.band(CS.aura_of(h), mask) ~= 0 end
    local who, n = CS.aura_who[v.who] or CS.aura_who.anyone, 0
    for _, e in ipairs(CS.pitch_players()) do
      if who(h, e) and bit32.band(CS.aura_of(e), mask) ~= 0 then
        n = n + 1
        if n >= v.min then return true end
      end
    end
    return false
  end,
  Resource = function(v, h)
    local ok, r = pcall(VRFW.resource.get, v.resource, h.handle)
    if not ok or type(r) ~= "table" or type(r.cur) ~= "number" or (tonumber(r.max) or 0) <= 0 then return false end
    local pct = r.cur * 100 / r.max
    return pct >= v.from_percent and pct <= v.to_percent
  end,
  TensionLevel = function(v, h)
    if type(h.team) ~= "number" then return false end
    local mine = v.side == "opponents" and 1 - h.team or h.team
    local cur, max = CS.tension_of(mine)
    if cur == nil then return false end
    if cur < v.from or (v.to > 0 and cur > v.to) then return false end
    local pct = max > 0 and cur * 100 / max or 0
    if pct < v.from_percent or pct > v.to_percent then return false end
    if v.full and (max <= 0 or cur < max - 0.001) then return false end
    if v.versus ~= "" then
      local other = CS.tension_of(1 - mine)
      if other == nil then return false end
      local state = (cur > other + 0.001 and "ahead") or (cur < other - 0.001 and "behind") or "level"
      if state ~= v.versus then return false end
    end
    return true
  end,
  ScoreMargin = function(v, h, ev)
    local m = (ev and ev.match) or VRFW.match() or {}
    local s = m.score
    if type(s) ~= "table" or type(h.team) ~= "number" then return false end
    local mine, theirs = s[h.team + 1], s[2 - h.team]
    if type(mine) ~= "number" or type(theirs) ~= "number" then return false end
    local d, t = mine - theirs, mine + theirs
    return d >= v.margin_from and d <= v.margin_to and mine >= v.scored_from and mine <= v.scored_to
      and theirs >= v.conceded_from and theirs <= v.conceded_to and t >= v.total_from and t <= v.total_to
  end,
  Headcount = function(v, h)
    local mine, theirs = 0, 0
    for _, e in ipairs(CS.pitch_players()) do
      if e.team == h.team then mine = mine + 1 else theirs = theirs + 1 end
    end
    local n = v.side == "opponents" and theirs or mine
    if n < v.from or n > v.to then return false end
    if v.versus == "fewer" then return mine < theirs end
    if v.versus == "same" then return mine == theirs end
    if v.versus == "more" then return mine > theirs end
    return true
  end,
  Mode = function(v)
    if #v.modes > 0 then
      local any = false
      for _, k in ipairs(v.modes) do
        local ok, r = pcall(VRFW.mode_is, k)
        if ok and r == true then
          any = true
          break
        end
      end
      if not any then return false end
    end
    if #v.tags > 0 then
      for _, t in ipairs(v.tags) do
        local ok, r = pcall(VRFW.match.has_tag, t)
        if ok and r == true then return true end
      end
      return false
    end
    return true
  end,
  Flag = function(v)
    for _, k in ipairs(v.set) do
      local ok, r = pcall(VRFW.flag, k)
      if not ok or not r or r == 0 then return false end
    end
    for _, k in ipairs(v.not_set) do
      local ok, r = pcall(VRFW.flag, k)
      if ok and r and r ~= 0 then return false end
    end
    return true
  end,
  MoveTraits = function(v, _, ev)
    if ev.skill == nil then return true end
    local m = move_info(ev.skill)
    if not m then return false end
    if m.performers < v.performers_from or m.performers > v.performers_to then return false end
    if v.foul == "yes" then return m.foul end
    if v.foul == "no" then return not m.foul end
    return true
  end,
  MoveTension = function(v, _, ev)
    if ev.skill == nil then return true end
    local cost = VRFW.move_kinds.tension_cost(ev.skill)
    return cost ~= nil and cost >= v.from and cost <= v.to
  end,
  Rival = function(v, h, ev, b, counting)
    if v.area ~= nil and v.area ~= "" then
      -- the opponent stands in a box of the pitch, seen from the carrier's team (own_ = the end it defends)
      local r = CS.event_rival(ev)
      if r == nil then return false end
      local a = r.x and r or VRFW.actor(r.handle)
      if not a or not a.x or not CS.in_area(v.area, a, h.team) then return false end
    end
    local r = ev.rival
    if r == nil or not r.handle then return not counting or (v.area ~= nil and v.area ~= "") end
    if b.trait then
      local e = player(u32(r.handle))
      if not e or not trait_ok(b.trait, h, e) then return false end
    end
    local special = r.skill ~= nil and r.skill ~= 0
    if v.chained ~= "" and (r.chained == true) ~= (v.chained == "yes") then return false end
    if (v.special == "yes" and not special) or (v.special == "no" and special) then return false end
    if #v.kinds > 0 and not (special and move_kind_ok(v.kinds, r.skill)) then return false end
    if v.matchup ~= "" then
      local a = VRFW.actor(u32(r.handle))
      -- the side that meets him is the event's player: the carrier only when the event names nobody
      local who = ev.actor and player(u32(ev.actor.handle)) or h
      local theirs, mine = a and a.element, ev.move_element or who.element
      if not theirs or not mine then return false end
      if v.matchup == "same" then return mine == theirs end
      local w = CS.wheel_of()
      if v.matchup == "advantage" then return w[mine] == theirs end
      return w[theirs] == mine
    end
    return true
  end,
  EventCount = function(v, h, ev, b, _, p)
    local n = CS.event_count(h, p, b, ev)
    return n >= v.from and (v.to == 0 or n <= v.to) and n % v.every == 0
  end,
  Limit = function(v, h, ev, _, counting, p)
    if not counting or not p then return true end
    local l = CS.remembered(CS.limits, h, p, p.key)
    if not l then return true end
    if v.cooldown_s > 0 and CS.play_ms - l.at < v.cooldown_s * 1000 then return false end
    if v.per_match > 0 and l.n >= v.per_match then return false end
    if v.per_half > 0 and l.half == current_half(ev) and l.n_half >= v.per_half then return false end
    return true
  end,
  AnyOf = function(_, h, ev, b, counting, p)
    for _, c in ipairs(b.parts or K.NONE) do
      if CS.cond_ok(c, h, ev, counting, p) then return true end
    end
    return false
  end,
  NoneOf = function(_, h, ev, b, counting, p)
    for _, c in ipairs(b.parts or K.NONE) do
      if CS.cond_ok(c, h, ev, counting, p) then return false end
    end
    return true
  end,
}

local function about_event(b) return b.meta.needs == "move" or b.meta.needs == "event" or b.type == "Outcome" end

K.NO_EVENT = {}   -- the event of a moment without one (read only)

-- the conditions about the carrier's own place on the pitch: never true on the bench
CS.bench_false = { Zone = true, GoalDistance = true, HasBall = true, Near = true, Entered = true }

-- one condition block holds for carrier h of passive p (an event condition of a triggered passive: only when counting;
-- one about the technique of the effect, `of_effect`: only when the effect applies)
function CS.cond_ok(b, h, ev, counting, p)
  if h.bench and CS.bench_false[b.type] then return false end
  if #p.triggers > 0 and about_event(b) and (counting == true) == (b.v.of_effect == true) then return true end
  -- a use of no technique (a normal shot, a dash) is of no technique the block asks for
  if counting and b.meta.needs == "move" and ev and ev.skill == nil then return false end
  local f = CONDITIONS[b.type]
  if not f then
    warn("block " .. b.key .. ": no rule for condition type " .. tostring(b.type))
    return false
  end
  return f(b.v, h, ev or K.NO_EVENT, b, counting, p) == true
end

local function holds(p, h, ev, counting)
  for _, b in ipairs(p.conditions) do
    if not CS.cond_ok(b, h, ev, counting, p) then return false end
  end
  return true
end

-- block e's own `when` conditions hold for carrier h of passive p (a block without them: always); an effect's are read
-- at the moment it applies, a trigger's only when it fires (`counting`)
function CS.when_ok(e, h, p, ev, counting)
  for _, c in ipairs(e.when or K.NONE) do
    if not CS.cond_ok(c, h, ev, counting == true, p) then return false end
  end
  return true
end

-- a passive of player `t` keeps the other team's passives off him (Shield), worked out once per frame
function CS.shielded(t)
  return CS.once_a_frame(CS.shields, t, function()
    for _, h in ipairs(players()) do
      if h.team == t.team then
        for _, p in ipairs(CS.carried_in(h, K.WITH_EFFECT.shield)) do
          for _, e in ipairs(p.effects) do
            if e.meta.apply == "shield" and level(h, p, nil) > 0 and holds(p, h, nil, false) and is_target(h, e.v, t, p, e) then return true end
          end
        end
      end
    end
    return false
  end)
end

-- The compare mode of step 2a of the move to Rust (docs/internal/passive-engine.md): the condition types the Rust
-- engine works out, their verdicts handed to it with each player reading and at most every COMPARE_CONDITIONS_MS
-- during the answers (the clock, the score and the ball move between readings); it logs each difference.
K.RUST_CONDITIONS = { Side = true, PlayerLevel = true, CarrierElement = true, CarriesPassive = true, MomentumPhase = true,
  Flag = true, Mode = true, Build = true, HasBall = true, Score = true, Half = true, Clock = true, ScoreMargin = true,
  Headcount = true, Resource = true, TensionLevel = true, Carrier = true, Present = true, Absent = true, Holder = true,
  AnyOf = true, NoneOf = true, Wears = true, WearsSet = true, Zone = true, AuraActive = true }
K.COMPARE_CONDITIONS_MS = 3000
K.COMPARE_CONDITIONS_MAX = 2000
CS.conditions_compared_at = -1e12
function CS.compare_conditions()
  if not PLAYERS or #PLAYERS == 0 then return end
  CS.conditions_compared_at = VRFW.now_ms()
  local rows = {}
  local function add(e, p, b)
    if #rows >= K.COMPARE_CONDITIONS_MAX or not K.RUST_CONDITIONS[b.type] then return end
    local f = CONDITIONS[b.type]
    local holds = not (e.bench and CS.bench_false[b.type]) and f(b.v, e, K.NO_EVENT, b, false, p) == true
    rows[#rows + 1] = { handle = e.handle, passive = p.key, block = b.key, holds = holds }
  end
  for _, e in ipairs(PLAYERS) do
    for _, p in ipairs(e.passives or K.NONE) do
      for _, b in ipairs(p.conditions) do add(e, p, b) end
      for _, list in ipairs({ p.effects, p.triggers }) do
        for _, x in ipairs(list or K.NONE) do
          for _, c in ipairs(x.when or K.NONE) do add(e, p, c) end
        end
      end
    end
  end
  CS.compare_counters()
  if #rows == 0 then return end
  local ok, err = pcall(VRFW.passive_engine.compare_conditions, rows)
  if not ok and not CS.compare_conditions_said then
    CS.compare_conditions_said = true
    warn("passive engine condition compare: " .. tostring(err))
  end
end

-- The compare mode of step 2b: the conditions about the event the Rust engine works out,
-- their verdicts for event `ev` handed to it with the event's facts, at most every COMPARE_CONDITIONS_MS per event key.
K.RUST_EVENT_CONDITIONS = { MoveElement = true, Outcome = true, Critical = true, Move = true, MoveFamily = true,
  MoveKind = true, MoveTraits = true, MoveTension = true, By = true, Rival = true }
CS.events_compared_at = {}
function CS.compare_event(key, ev)
  CS.events_compared_at[key] = VRFW.now_ms()
  if not PLAYERS or #PLAYERS == 0 then return end
  local rows = {}
  local function add(e, p, b)
    if #rows >= K.COMPARE_CONDITIONS_MAX or not K.RUST_EVENT_CONDITIONS[b.type] then return end
    local holds = CONDITIONS[b.type](b.v, e, ev, b, false, p) == true
    rows[#rows + 1] = { handle = e.handle, passive = p.key, block = b.key, holds = holds }
  end
  for _, e in ipairs(PLAYERS) do
    for _, p in ipairs(e.passives or K.NONE) do
      for _, b in ipairs(p.conditions) do add(e, p, b) end
      for _, list in ipairs({ p.effects, p.triggers }) do
        for _, x in ipairs(list or K.NONE) do
          for _, c in ipairs(x.when or K.NONE) do add(e, p, c) end
        end
      end
    end
  end
  if #rows == 0 then return end
  local ok, err = pcall(VRFW.passive_engine.compare_event, CS.event_facts(key, ev), rows)
  if not ok and not CS.compare_event_said then
    CS.compare_event_said = true
    warn("passive engine event condition compare: " .. tostring(err))
  end
end

-- the facts of event `ev` (key `key`) the Rust engine reads
function CS.event_facts(key, ev)
  local who, r = ev.actor, ev.rival
  return { trigger = key, skill = ev.skill and u32(ev.skill), arg = type(ev.arg) == "string" and ev.arg or nil,
    move_element = type(ev.move_element) == "string" and ev.move_element or nil, critical = ev.critical == true,
    actor = who and u32(who.handle or 0) or nil, actor_team = who and who.team or nil,
    actor_x = who and who.x or nil, actor_z = who and who.z or nil,
    rival = r and { handle = r.handle and u32(r.handle) or nil, skill = r.skill and u32(r.skill) or nil, critical = r.critical == true } or nil }
end

-- one Rust engine call of the counters' compare mode (step 2b), its failure warned once
function CS.rust_counters(name, ...)
  local ok, err = pcall(VRFW.passive_engine[name], ...)
  if not ok and not CS.rust_counters_said then
    CS.rust_counters_said = true
    warn("passive engine counters (" .. name .. "): " .. tostring(err))
  end
end

-- the Lua engine's counters of every player's passives with triggers or event counts, for the Rust engine to compare
function CS.compare_counters()
  local rows = {}
  for _, e in ipairs(PLAYERS or K.NONE) do
    for _, p in ipairs(e.passives or K.NONE) do
      local counts = {}
      for _, b in ipairs(CS.all_conditions(p)) do
        if b.type == "EventCount" then counts[#counts + 1] = { block = b.key, n = CS.event_count(e, p, b) } end
      end
      if #p.triggers > 0 or #counts > 0 then
        local l = CS.remembered(CS.limits, e, p, p.key)
        rows[#rows + 1] = { handle = e.handle, passive = p.key, stacks = stacks(e, p, nil), counts = counts,
          limit = l and l.n or nil, limit_half = l and (l.half == current_half(nil) and l.n_half or 0) or nil }
      end
    end
  end
  if #rows > 0 then CS.rust_counters("compare_counters", rows) end
end

-- how much of its amounts passive `p` gives from carrier `h`: a carrier on the bench his share of it, exact; a passive of a
-- team's archetype the share of that archetype; one in several passive slots, his or the staff's, once per slot (once in
-- all when it does not add up, and for a rule of the match, which counts once per passive)
function CS.share_of(h, p, b)
  local share = h.share or 1
  local has_it = p.archetype and CS.archetype_of(h.team, p.archetype)
  if has_it then share = share * (has_it.share or 1) end
  local times = p.staff and h.staff or h.times
  if times and not p.unique_group and b.meta.apply ~= "team_rule" then share = share * (times[p.key] or 1) end
  return share
end

local function amount(b, n, h, p)
  local per = b.v.value_by_level
  local v = b.v[b.meta.amount_key] or 0
  if type(per) == "table" and #per > 0 then
    local lv = (h and p and h.levels and h.levels[p.key]) or (h and h.level) or 1
    v = per[math.min(math.max(lv, 1), #per)] or v
  end
  if p and p.game_value then v = v * CS.game_factor(p, h) end
  return v * n * (h and p and CS.share_of(h, p, b) or 1)
end

-- game_value passives: the value of the game passive that carries the passive for player `h` (the first of its
-- carried_by he carries: the version of his rarity), else of its first carried_by passive; 0 when the table is unreadable
function CS.load_game_values()
  local ok, values = pcall(VRFW.passive_config.sources.values)
  if not ok then warn("game_value passives: passive_skill_config not readable (" .. tostring(values) .. "): they do nothing") end
  CS.game_values = ok and values or {}
end
function CS.game_factor(p, h)
  if CS.game_values == nil then CS.load_game_values() end
  local carried = h and h.carried
  if carried then
    for _, id in ipairs(p.carried_by) do
      if carried[id] then return CS.game_values[carried[id]] or 0 end
    end
  end
  return CS.game_values[p.carried_by[1]] or 0
end
-- (read once here, not at the first answer of a match)
if DATA.has_game_value then CS.load_game_values() end

local function tension_team(b, h)
  local team = b.v.team
  if team == "carrier" or team == "carrier_opponent" then
    if h.side ~= "user" and h.side ~= "rival" then return nil end
    team = team == "carrier" and h.side or (h.side == "user" and "rival" or "user")
  end
  return team
end

K.AT_ONCE = {
  tension = function(_, b, h, _, p)
    local team = tension_team(b, h)
    if team then VRFW.add_tension(amount(b, 1, h, p), team) end
  end,
  tension_max = function(_, b, h, _, p)
    local team = tension_team(b, h)
    if team then VRFW.add_tension_max(b.v.units * CS.share_of(h, p, b), team, b.v.ceiling) end
  end,
  -- a percent of the starting maximum: each carrier's share adds (team cap = start x (1 + sum)), never compounds
  tension_max_percent = function(_, b, h, _, p)
    local team = tension_team(b, h)
    if team then VRFW.add_tension_max_percent(amount(b, 1, h, p), team, b.v.ceiling) end
  end,
  -- a percent of the full Bond Power gauge, to the carrier's team or the other
  bond_gain = function(_, b, h, _, p)
    if type(h.team) ~= "number" then return end
    local team = b.v.team == "carrier_opponent" and 1 - h.team or h.team
    local _, max = VRFW.match.bond(team)
    if type(max) ~= "number" then return end
    local ok, why = VRFW.match.add_bond(team, max * amount(b, 1, h, p) / 100)
    if not ok then warn("add_bond: " .. tostring(why)) end
    DIRTY, ANSWER_EPOCH = true, ANSWER_EPOCH + 1
  end,
  -- a percent of the gauge or the barrier of the keeper of the carrier's team or of the other
  keeper_gauge = function(_, b, h, _, p)
    if type(h.team) ~= "number" then return end
    local ok, why = VRFW.match.add_keeper(b.v.team == "carrier_opponent" and 1 - h.team or h.team, b.v.of, amount(b, 1, h, p))
    if not ok then info(string.format("%s: the %s of the keeper stays: %s", p.key, b.v.of, tostring(why))) end
    DIRTY, ANSWER_EPOCH = true, ANSWER_EPOCH + 1
  end,
  -- the other team loses it, and the carrier's gets what it had to lose
  tension_steal = function(_, b, h, _, p)
    if (h.side ~= "user" and h.side ~= "rival") or type(h.team) ~= "number" then return end
    local units = math.min(amount(b, 1, h, p), CS.tension_of(1 - h.team) or 0)
    if units <= 0 then return end
    VRFW.add_tension(-units, h.side == "user" and "rival" or "user")
    VRFW.add_tension(units, h.side)
  end,
  restore = function(_, b, h, _, p)
    for _, t in ipairs(players()) do
      if is_target(h, b.v, t, p, b) then
        local ok, r = pcall(VRFW.resource.get, b.v.resource, t.handle)
        if ok and type(r) == "table" and (tonumber(r.max) or 0) > 0 then
          pcall(VRFW.resource.add, b.v.resource, t.handle, r.max * amount(b, 1, h, p) / 100)
        end
      end
    end
  end,
  -- the passives of the target that add up go back to where they start
  remove_boosts = function(_, b, h, _, p)
    for _, t in ipairs(players()) do
      if is_target(h, b.v, t, p, b) then
        for _, own in ipairs(t.passives) do
          if CS.remembered(STACKS, t, own, own.key) then
            on_dropped(t, own)
            ANSWER_EPOCH = ANSWER_EPOCH + 1
          end
        end
      end
    end
  end,
  -- the charge of the archetype the passive is of (archetype.lua)
  charge = function(_, b, h, _, p)
    if not p.archetype then return end
    local ok, why = pcall(VRFW.call_script, "Archetype.charge", h.team, p.archetype, b.v.units, p.key)
    if not ok then warn(string.format("%s: the charge of archetype %d was not changed: %s", p.key, p.archetype, tostring(why))) end
  end,
  refuse = function(out, b, h, who) if who and u32(who.handle) == h.handle then out[b.meta.answer] = true end end,
  pool = function(_, b, h, _, p)
    local res = pool_of(h)
    if res then
      pcall(VRFW.resource.add, res, h.handle, amount(b, 1, h, p), false, h.summon)
    else
      add_summon_time(h, b.v.no_pool_seconds * CS.share_of(h, p, b))
    end
  end,
  summon_time = function(_, b, h, _, p)
    if not pool_of(h) then add_summon_time(h, b.v.seconds * CS.share_of(h, p, b)) end
  end,
  -- a share of the tension the event's player paid for the event's move (CS.note_tension_paid): each passive once per
  -- payment, all of them never more than what he paid
  tension_refund = function(_, b, h, who, p, ev)
    local hdl = who and u32(who.handle)
    local paid = hdl and CS.tension_paid[hdl]
    if not paid or not ev or ev.skill == nil then return end
    local move, cost = VRFW.tension_paid(hdl)
    if move ~= u32(ev.skill) then return end
    if paid.by[p.key] then return end
    paid.by[p.key] = true
    local team = tension_team(b, h)
    local units = math.min(cost * amount(b, 1, h, p) / 100, cost - paid.given)
    if team and units > 0 then
      paid.given = paid.given + units
      VRFW.add_tension(units, team)
      info(string.format("actor 0x%X: %s gives back %.1f of the %d tension paid for 0x%08X", hdl, p.key, units, cost, move))
    end
  end,
}

-- what the TensionRefund blocks gave back of each player's last payment (match:tension_pay:skill), and which passives
CS.tension_paid = {}
function CS.note_tension_paid(ev)
  if ev.arg ~= "skill" or not ev.actor or ev.skill == nil then return end
  CS.tension_paid[u32(ev.actor.handle)] = { given = 0, by = {} }
end

local LAST_SHOT = nil

-- the last shoot move, written into one table
function CS.note_last_shot(handle, team, skill)
  local s = LAST_SHOT
  if s == nil then
    s = {}
    LAST_SHOT = s
  end
  s.handle, s.team, s.at, s.skill = handle, team, VRFW.now_ms(), skill
  if DATA.has_shot_place then
    local a = VRFW.actor(handle)
    s.x, s.z = a and a.x, a and a.z
  end
end

-- the event's rival, { handle, x, z } (x / z nil = read his place now): in a keeper battle the shooter, at the place he
-- shot from when his last shoot move is recent; nil = none
function CS.event_rival(ev)
  if ev.rival == nil or not ev.rival.handle then return nil end
  local r, s = { handle = u32(ev.rival.handle) }, LAST_SHOT
  if ev.trigger == "match:keeper_duel" and s and s.handle == r.handle and VRFW.now_ms() - s.at <= K.SHOT_WINDOW_MS then
    r.x, r.z = s.x, s.z
  end
  return r
end

-- a percent of a capped passive: kept aside (out.capped[answer]) and summed within its caps by `settle_caps`
local function add_capped(out, answer_key, percent, p)
  out.capped = out.capped or {}
  local list = out.capped[answer_key] or {}
  list[#list + 1] = { percent = percent, caps = p.caps }
  out.capped[answer_key] = list
end

function CS.cap_below(a, b) return a.max < b.max end

-- True when the special tactic `id` (the tactic_recharge move) is one of the block's `tactics` (wht##### keys: crc32)
function CS.tactic_ok(b, id)
  if id == nil then return false end
  local set = CS.tactic_sets[b.key]
  if set == nil then
    set = {}
    for _, k in ipairs(b.v.tactics) do
      local t = Id.parse(k, { hash_names = true })
      if t and t ~= 0 then set[u32(t)] = true end
    end
    CS.tactic_sets[b.key] = set
  end
  return set[u32(id)] == true
end
CS.tactic_sets = {}

-- a passive of a unique_group: true for the first carrier of each team whose passive of that group answers (`seen`
-- holds the group and team pairs of one answer or one summed pass); a passive without a group: always true
function CS.group_first(seen, p, h)
  local g = p.unique_group
  if g == nil then return true end
  local k = g .. "#" .. tostring(h.team)
  if seen[k] then return false end
  seen[k] = true
  return true
end

-- True when the duel word `duel` (the gain's focus duel, ev.duel) is one of `words`; a play without words takes any.
local function play_duel_ok(words, duel)
  if words == nil then return true end
  for _, w in ipairs(words) do
    if w == duel then return true end
  end
  return false
end

-- True when the gain kind `arg` (the tension_gain argument) is a kind of one of the plays ([tension_plays]) and its
-- focus duel `duel` one of that play's duel kinds ([tension_play_duels]; a play not listed there: any).
function CS.play_ok(plays, arg, duel)
  for _, play in ipairs(plays) do
    for _, kind in ipairs(DATA.tension_plays[play] or {}) do
      if tostring(kind) == tostring(arg) and play_duel_ok(DATA.tension_play_duels[play], duel) then return true end
    end
  end
  return false
end

local function capped_sum(list)
  local caps, seen = {}, {}
  for _, it in ipairs(list) do
    for _, c in ipairs(it.caps) do
      if not seen[c] then
        seen[c] = true
        caps[#caps + 1] = c
      end
    end
  end
  table.sort(caps, CS.cap_below)
  for _, c in ipairs(caps) do
    local sum = 0
    for _, it in ipairs(list) do
      if has(it.caps, c) then sum = sum + it.percent end
    end
    if math.abs(sum) > c.max and sum ~= 0 then
      local f = c.max / math.abs(sum)
      for _, it in ipairs(list) do
        if has(it.caps, c) then it.percent = it.percent * f end
      end
    end
  end
  local total = 0
  for _, it in ipairs(list) do total = total + it.percent end
  return total
end

-- the capped percents of an answer, multiplied into it
local function settle_caps(out)
  if not out.capped then return end
  for answer_key, list in pairs(out.capped) do
    out[answer_key] = (out[answer_key] or 1) * math.max(0, 1 + capped_sum(list) / 100)
  end
  out.capped = nil
end

-- a percent of the answer `answer_key`: kept for the caps of a capped passive, else multiplied into it
local function add_percent(out, answer_key, percent, p)
  if #p.caps > 0 then
    add_capped(out, answer_key, percent, p)
  else
    out[answer_key] = (out[answer_key] or 1) * math.max(0, 1 + percent / 100)
  end
end

-- KeeperDamage: the trigger whose actor each side is, and the answers of what it takes from
K.DAMAGE_TRIGGER = { taken = "match:keeper_duel", dealt = "match:keeper_shot" }
K.DAMAGE_ANSWERS = { energy = { "energy_damage_mult" }, barrier = { "barrier_damage_mult" },
  both = { "energy_damage_mult", "barrier_damage_mult" } }

-- lasting, answered on a hook for its user `t`: one function per kind
K.LASTING = {
  power = function(out, b, lvl, t, ev, h, p)
    if not is_target(h, b.v, t, p, b) or not move_kind_ok(b.v.kinds, ev.skill) then return end
    if b.v.mode == "flat" then
      out.power_add = (out.power_add or 0) + math.floor(amount(b, lvl, h, p) + 0.5)
    else
      add_percent(out, "power_mult", amount(b, lvl, h, p), p)
    end
  end,
  rate = function(out, b, lvl, t, ev, h, p)
    if not is_target(h, b.v, t, p, b) then return end
    if b.v.kinds and #b.v.kinds > 0 and not move_kind_ok(b.v.kinds, ev.skill) then return end
    if b.v.plays and #b.v.plays > 0 and not CS.play_ok(b.v.plays, ev.arg, ev.duel) then return end
    if b.v.sides and #b.v.sides > 0 and not has(b.v.sides, ev.arg) then return end
    if b.v.duels and #b.v.duels > 0 and not play_duel_ok(b.v.duels, ev.duel) then return end
    if b.v.tactics and #b.v.tactics > 0 and not CS.tactic_ok(b, ev.skill) then return end
    add_percent(out, b.meta.answer, amount(b, lvl, h, p), p)
  end,
  -- points added to a chance the framework sums (crit_chance on crit_check): the target's moves of the block's kinds
  chance_add = function(out, b, lvl, t, ev, h, p)
    if not is_target(h, b.v, t, p, b) or not move_kind_ok(b.v.kinds, ev.skill) then return end
    out[b.meta.answer] = (out[b.meta.answer] or 0) + amount(b, lvl, h, p)
  end,
  -- points added to a sum the framework applies (kizuna_add on kizuna_gain): the target's own event
  add = function(out, b, lvl, t, _, h, p)
    if not is_target(h, b.v, t, p, b) then return end
    out[b.meta.answer] = (out[b.meta.answer] or 0) + amount(b, lvl, h, p)
  end,
  -- the keeper battle's shot: t = the keeper, the event's rival = the shooter
  keeper = function(out, b, lvl, t, ev, h, p)
    local r = CS.event_rival(ev)
    local shooter = r and player(r.handle)
    if b.v.side == "keeper" then
      if not is_target(h, b.v, t, p, b) then return end
      if b.shooter_trait ~= nil and (not shooter or not trait_ok(b.shooter_trait, h, shooter)) then return end
    elseif not shooter or not is_target(h, b.v, shooter, p, b) then
      return
    end
    if not roll(b.v.chance or 100, h, p) then return end
    out.power_mult = (out.power_mult or 1) * math.max(0, 1 + amount(b, lvl, h, p) / 100)
  end,
  -- what a shot takes from a keeper: t = the keeper (side taken) or the shooter (side dealt)
  keeper_damage = function(out, b, lvl, t, ev, h, p)
    if ev.trigger ~= K.DAMAGE_TRIGGER[b.v.side] or not is_target(h, b.v, t, p, b) then return end
    for _, answer_key in ipairs(K.DAMAGE_ANSWERS[b.v.of]) do add_percent(out, answer_key, amount(b, lvl, h, p), p) end
  end,
  -- pool costs go through the cost flag (pool_flags_tick); a spirit without a pool pays its own move with tension: its
  -- cost here, never another move's
  pool_cost = function(out, b, lvl, t, ev, h, p)
    if not is_target(h, b.v, t, p, b) or pool_of(t) then return end
    if not (VRFW.auras.load() and VRFW.auras.is_spirit_move(u32(ev.skill or 0), true)) then return end
    out.cost_mult = (out.cost_mult or 1) * math.max(0, 1 + amount(b, lvl, h, p) / 100)
  end,
}

-- the triggers an effect's lasting part is answered on, as a set (kept per effect block)
local HOOK_SETS = {}
local function hook_set(e)
  local set = HOOK_SETS[e]
  if set == nil then
    set = {}
    for x in tostring(e.meta.hooks or ""):gmatch("[%w_:]+") do set[x] = true end
    HOOK_SETS[e] = set
  end
  return set
end

local KEY_INFO = {}
local function key_info(key)
  local k = KEY_INFO[key]
  if k == nil then
    -- base: the event key without its argument (`match:goal:user` -> `match:goal`; an engine event: its word)
    local base = PassivesLib.ENGINE_EVENTS[key:match("^[^:]+")] and key:match("^[^:]+") or key:match("^[^:]+:[^:]+") or key
    k = { base = base, set_piece = base == "match:set_piece", possession = base == "match:possession",
      shot = base:match("^match:shot_") ~= nil }
    KEY_INFO[key] = k
  end
  return k
end

K.SHOOT_KIND = { "shoot" }
K.STAMINA = "VRFW.stamina"   -- the match resource of the players' stamina

K.CACHED_KEYS = { ["match:move_speed"] = true, ["match:catch_check"] = true, ["match:move_power"] = "frame" }
-- the answers kept for one frame only when they are a price quote: the game checks a refused move's price many times a frame
K.CACHED_QUOTES = { ["match:tension_pay"] = "frame" }
K.VOLATILE_MS = 100
K.VOLATILE_TYPES = { Zone = true, Near = true, TargetZone = true, HasBall = true, Holder = true, Clock = true, SetPiece = true,
  Score = true, Half = true, ScoreMargin = true, TensionLevel = true, AuraActive = true, Resource = true, Flag = true, Critical = true,
  MomentumPhase = true, Archetype = true, ArchetypeRanks = true, ResourceSteps = true, MatchSteps = true, BondLevel = true,
  Formation = true, GoalDistance = true, KeeperLevel = true, WallUp = true, BallKept = true, Pressing = true, Chain = true }
-- the states no event tells in full: the summed effects that ask them are read again with the positions
K.QUIET_TYPES = { BondLevel = true, Formation = true, GoalDistance = true, KeeperLevel = true, WallUp = true, BallKept = true,
  Pressing = true }
K.QUIET_NUMBERS = { bond = true, barrier_lost = true, rival_barrier_lost = true, keeper_energy_lost = true,
  rival_keeper_energy_lost = true }
local ANSWER_CACHE = {}
local PASSIVE_VOLATILE = {}
local ANSWER_READ_VOLATILE = false   -- the answer being worked out read a volatile passive

-- what passive `p` gives may change with no event that says so: a place, a gauge, the clock (worked out once per
-- passive)
CS.moves_alone = {}   -- [passive] = true / false
function CS.changes_alone(p)
  local v = CS.moves_alone[p]
  if v == nil then
    v = false
    for _, b in ipairs(CS.all_conditions(p)) do
      if K.VOLATILE_TYPES[b.type] or CS.counts_near(b) or CS.asks_state(b.trait) then v = true end
    end
    for _, b in ipairs(p.counts) do
      if CS.counts_near(b) or K.VOLATILE_TYPES[b.type] or CS.asks_state(b.trait) then v = true end
    end
    for _, b in ipairs(p.filters) do
      if K.VOLATILE_TYPES[b.type] or CS.asks_state(b.trait) then v = true end
    end
    for _, e in ipairs(p.effects) do
      if CS.asks_state(e.trait) or K.MOVING_TARGETS[e.v.target] or (e.v.area ~= nil and e.v.area ~= "") then v = true end
    end
    CS.moves_alone[p] = v
  end
  return v
end

local function passive_volatile(p)
  local v = PASSIVE_VOLATILE[p]
  if v == nil then
    v = CS.changes_alone(p)
    -- (the duel's rival and the move's grade: nothing in a summed effect, but in the answer to an event)
    for _, b in ipairs(CS.all_conditions(p)) do
      if b.type == "RivalState" or b.type == "MoveGrade" then v = true end
    end
    for _, e in ipairs(p.effects) do
      -- (a shield may hold or not at any moment: whoever another player's passive reaches is read again)
      if DATA.has_shield and (e.v.target or "self") ~= "self" then v = true end
    end
    PASSIVE_VOLATILE[p] = v
  end
  return v
end

-- The passives whose summed effects are read again with the positions: those that change alone, those of a unique_group
-- with one of them, and those that reach other players while a Shield changes alone. The others change on events only.
K.READ_AGAIN = {}   -- [passive] = true
;(function()
  local groups, shield = {}, false
  for _, p in pairs(DATA.passives) do
    if CS.changes_alone(p) then
      K.READ_AGAIN[p] = true
      if p.unique_group then groups[p.unique_group] = true end
      for _, e in ipairs(p.effects) do
        if e.meta.apply == "shield" then shield = true end
      end
    end
  end
  local function reaches_others(p)
    for _, e in ipairs(p.effects) do
      if (e.v.target or "self") ~= "self" then return true end
    end
    return false
  end
  if shield then
    for _, p in pairs(DATA.passives) do
      if reaches_others(p) then
        K.READ_AGAIN[p] = true
        if p.unique_group then groups[p.unique_group] = true end
      end
    end
  end
  for _, p in pairs(DATA.passives) do
    if groups[p.unique_group or false] then K.READ_AGAIN[p] = true end
  end
end)()

-- the EventCount blocks that count or break on event `key` (its player `who`), for every carrier of their passives
-- (passives share a block of the same content: a carrier of two of them counts once)
function CS.count_event(key, who, ev, set)
  local half, changed_any = current_half(ev), false
  for _, h in ipairs(players()) do
    local seen = nil   -- [memory] = the blocks counted in it (two passives of one owner may share a block)
    for _, p in ipairs(CS.carried_in(h, set)) do
      -- an event that starts the seconds of an interval again
      for _, b in ipairs(p.triggers) do
        if b.v.without_on == key and (K.BY[b.v.without_by] or K.BY.self)(h, who)
          and move_kind_ok(b.v.without_kinds, ev.skill)
          and (b.v.without_tension_from == 0 or (ev.skill and VRFW.move_kinds.tension_cost(ev.skill) or 0) >= b.v.without_tension_from) then
          CS.memory_of(CS.interval_time, h, p)[p.key .. ":" .. tostring(b.v.arg)] = -CS.interval_pending   -- (the clock still to be counted was before it)
        end
      end
      for _, b in ipairs(CS.all_conditions(p)) do
        local mine = b.type == "EventCount" and CS.memory_of(CS.counts, h, p) or nil
        if mine and not (seen and seen[mine] and seen[mine][b]) then
          seen = seen or {}
          seen[mine] = seen[mine] or {}
          seen[mine][b] = true
          local v = b.v
          if b.count_key == nil then
            b.count_key = v.arg ~= "" and (v.on .. ":" .. v.arg) or v.on
            b.break_key = v.breaks_on ~= "" and (v.breaks_arg ~= "" and (v.breaks_on .. ":" .. v.breaks_arg) or v.breaks_on) or false
          end
          local c = mine[b.key]
          if c == nil then
            c = { n = 0, half = half }
            mine[b.key] = c
          end
          if v.per_half and c.half ~= half then c.n, c.half = 0, half end
          if b.count_key == key and (K.BY[v.by] or K.BY.self)(h, who) then
            c.n, changed_any = c.n + 1, true
          end
          if b.break_key == key and c.n ~= 0 and (K.BY[v.breaks_by] or K.BY.self)(h, who) then
            c.n, changed_any = 0, true
          end
        end
      end
    end
  end
  if changed_any then DIRTY, ANSWER_EPOCH = true, ANSWER_EPOCH + 1 end
end

local function answer(key, ev)
  local out, any = CS.spare_answer or {}, false
  CS.spare_answer = nil
  if K.COMPARE and VRFW.now_ms() - CS.conditions_compared_at >= K.COMPARE_CONDITIONS_MS then CS.compare_conditions() end
  local who = ev.actor
  local ki = key_info(key)
  -- a goal is its team's: an own goal (its player is of the other team) or one with no player is made by nobody
  if ki.base == "match:goal" and type(ev.team) == "number" and (who == nil or who.team ~= ev.team) then
    who = { handle = 0, team = ev.team }
    ev = setmetatable({ actor = who }, { __index = ev })
  end
  if key == "match:move_power" and NEED_LAST_SHOT and who and ev.skill and move_kind_ok(K.SHOOT_KIND, ev.skill) then
    CS.note_last_shot(u32(who.handle), who.team, u32(ev.skill))
  end
  -- the play of a set piece: its kicker until another player has the ball
  if NEED_SET_PIECE then
    if ki.set_piece and who then
      SET_PIECE, ANSWER_EPOCH = { handle = u32(who.handle), team = who.team, kind = ev.arg }, ANSWER_EPOCH + 1
      CS.ended_piece = nil
    elseif ki.possession and SET_PIECE and (not who or u32(who.handle) ~= SET_PIECE.handle) then
      SET_PIECE.ended = VRFW.now_ms()
      CS.ended_piece, SET_PIECE, ANSWER_EPOCH = SET_PIECE, nil, ANSWER_EPOCH + 1
    end
  end
  if K.ANY_DYNAMIC then DYNAMIC_STALE = true end
  -- the shot events carry no player: the shooter of the last shoot move, when recent
  if who == nil and (ev.trigger == "match:shot_start" or ev.trigger == "match:shot_end" or ki.shot) and LAST_SHOT
    and VRFW.now_ms() - LAST_SHOT.at <= K.SHOT_WINDOW_MS then
    who = { handle = LAST_SHOT.handle, team = LAST_SHOT.team }
    ev.actor = who
    -- its move: the move conditions (MoveKind chain_shoot…) read the shot's move
    if ev.skill == nil and LAST_SHOT.skill ~= 0 then ev.skill = LAST_SHOT.skill end
  end
  if K.COMPARE and not CS.quoting and VRFW.now_ms() - (CS.events_compared_at[key] or -1e12) >= K.COMPARE_CONDITIONS_MS then CS.compare_event(key, ev) end
  if CS.stepping then VRFW.time.mark_step("event bookkeeping") end
  -- a price quote (ev.quote, docs/framework/move-price.md) answers the same lasting effects and counts, gains or resets nothing
  local counted = not CS.quoting and DATA.counted_set[key] or nil
  if counted then CS.count_event(key, who, ev, counted) end
  local list = not CS.quoting and DATA.listen_set[key] or nil
  -- the triggers fired, for the Rust engine's counters (compare mode)
  local fired = K.COMPARE and (list or counted) and {} or nil
  -- the resets with after_effects: applied once the lasting effects of this event are answered
  local late
  if list then
    local once = {}
    for _, h in ipairs(players()) do
      for _, p in ipairs(CS.carried_in(h, list)) do
        for _, b in ipairs(p.resets) do
          local f = K.BY[b.v.by]
          if PassivesLib.event_key(b) == key and f and f(h, who) and move_kind_ok(b.v.kinds, ev.skill) then
            if b.v.after_effects then
              late = late or {}
              late[#late + 1] = { h = h, p = p, b = b }
            else
              reset(h, p, b)
            end
          end
        end
        for _, b in ipairs(p.triggers) do
          local f = K.BY[b.v.by]
          if PassivesLib.event_key(b) == key and f and f(h, who) and holds(p, h, ev, true) and CS.when_ok(b, h, p, ev, true) and CS.group_first(once, p, h) then
            gain(h, p, ev, b)
            if fired then fired[#fired + 1] = { handle = h.handle, passive = p.key, trigger = b.key } end
            for _, e in ipairs(p.effects) do
              local g = K.AT_ONCE[e.meta.apply]
              if g and CS.when_ok(e, h, p, ev) then
                g(out, e, h, who, p, ev)
                any = true
              end
            end
          end
        end
      end
    end
  end
  if fired then CS.rust_counters("event", CS.event_facts(key, ev), fired) end
  if CS.stepping then VRFW.time.mark_step("counts and listeners") end
  -- the lasting effects answered on this trigger, for its player
  local hook = DATA.hooks_set[ki.base]
  local t = who and player(u32(who.handle))
  -- an event of a team without a player (a team-wide tension gain): its side only
  if not t and who and u32(who.handle) == 0 and type(who.team) == "number" then t = { handle = 0, team = who.team } end
  if hook and t then
    local once = {}
    for _, h in ipairs(players()) do
      for _, p in ipairs(CS.carried_in(h, hook)) do
        if passive_volatile(p) then ANSWER_READ_VOLATILE = true end
        local lvl = level(h, p, ev)
        if lvl > 0 and holds(p, h, ev, false) and CS.group_first(once, p, h) then
          for _, e in ipairs(p.effects) do
            local g = K.LASTING[e.meta.apply]
            if g and hook_set(e)[ki.base] then
              g(out, e, lvl, t, ev, h, p)
              any = true
            end
          end
        end
      end
    end
  end
  if CS.stepping then VRFW.time.mark_step("lasting effects") end
  for _, r in ipairs(late or K.NONE) do reset(r.h, r.p, r.b) end
  settle_caps(out)
  -- a cheaper move can be used as soon as the tension covers the price left (the game's check asks for its full price)
  if out.cost_mult and out.cost_mult < 1 then out.cost_check = true end
  if not any or next(out) == nil then
    -- (nothing was written: the next answer fills this table)
    CS.spare_answer = out
    return nil
  end
  return out
end

local function cached_answer(key, ev)
  if key == "match:move_speed" and warming() then return nil end
  local who = ev.actor
  local hdl = who and who.handle and u32(who.handle) or 0
  -- (while an input changed this frame, DIRTY, the answers are worked out afresh until the tick numbers the change)
  if hdl == 0 or PLAYERS == nil or DIRTY then return answer(key, ev) end
  -- (answer()'s own bookkeeping of a shoot move runs on a kept answer too)
  if key == "match:move_power" and NEED_LAST_SHOT and ev.skill and move_kind_ok(K.SHOOT_KIND, ev.skill) then
    CS.note_last_shot(hdl, who.team, u32(ev.skill))
  end
  -- (a kept answer leaves the spirit / granted passives alone: they are read again on their own events, a grant's
  -- signal, a cut-in's end, a resource change, an aura, and when an answer is worked out afresh; a per-frame trigger
  -- such as move_speed marking them stale read every player's summon and grant flags 10 times a second)
  local by_player = ANSWER_CACHE[key]
  if by_player == nil then
    by_player = {}
    ANSWER_CACHE[key] = by_player
  end
  local by_move = by_player[hdl]
  if by_move == nil then
    by_move = {}
    by_player[hdl] = by_move
  end
  local move = ev.skill and u32(ev.skill) or 0
  local m = ev.match
  local half = m and m.half
  local rival = ev.rival or K.NO_EVENT
  local c = by_move[move]
  local frame_only = (K.CACHED_KEYS[key] or K.CACHED_QUOTES[key]) == "frame"
  if c and c.epoch == ANSWER_EPOCH and c.players_at == PLAYERS_AT and c.half == half and c.arg == ev.arg
    and c.element == ev.move_element and c.chained == ev.chained
    and c.rival == rival.handle and c.rival_move == rival.skill and c.rival_chained == rival.chained
    and (not c.volatile or (frame_only and c.frame == FRAME) or (not frame_only and TICK_NOW - c.at < K.VOLATILE_MS)) then
    return c.out or nil
  end
  ANSWER_READ_VOLATILE = false
  local out = answer(key, ev)
  if c == nil then
    c = {}
    by_move[move] = c
  end
  c.epoch, c.players_at, c.half, c.arg, c.at = ANSWER_EPOCH, PLAYERS_AT, half, ev.arg, TICK_NOW
  c.element, c.chained, c.frame = ev.move_element, ev.chained, FRAME
  c.rival, c.rival_move, c.rival_chained = rival.handle, rival.skill, rival.chained
  c.volatile, c.out = ANSWER_READ_VOLATILE, out or false
  return out
end

local function fire_engine_event(h, p, on, arg)
  local ev = { match = VRFW.match(), actor = { handle = h.handle, team = h.team } }
  local fired = K.COMPARE and {} or nil
  for _, b in ipairs(p.triggers) do
    if b.v.on == on and (arg == nil or b.v.arg == arg) and holds(p, h, ev, true) and CS.when_ok(b, h, p, ev, true) then
      gain(h, p, ev, b)
      if fired then fired[#fired + 1] = b.key end
      for _, e in ipairs(p.effects) do
        local g = K.AT_ONCE[e.meta.apply]
        if g and CS.when_ok(e, h, p, ev) then pcall(g, {}, e, h, ev.actor, p, ev) end
      end
    end
  end
  if fired then CS.rust_counters("engine_event", h.handle, p.key, on, arg, fired) end
  DIRTY = true
end

-- a spirit / granted passive starts: its `carried` triggers count
on_carried = function(h, p) fire_engine_event(h, p, "carried") end

local HALF_SEEN = nil
local CLOCK_SEEN = nil      -- the clock at the last tick
CS.interval_time = {}
CS.interval_pending = 0     -- the seconds of clock the intervals have not counted yet
CS.interval_at = -1e12      -- when they counted last (TICK_NOW)
K.CLOCK_STEP_MAX = 5
K.INTERVAL_EVERY_MS = 100   -- how often the intervals count the clock

-- the half each player on the pitch is first seen in while the clock runs (condition Entered): starters in half 1, a
-- substitute in the half whose clock runs when he is on (a half-time change: the next half)
function CS.note_entered(half)
  CS.entered_at = PLAYERS_AT
  local changed = false
  for _, e in ipairs(CS.pitch_players()) do
    if CS.entered[e.handle] == nil then
      CS.entered[e.handle] = half
      changed = true
    end
  end
  if changed then DIRTY, ANSWER_EPOCH = true, ANSWER_EPOCH + 1 end
end

-- the seconds of interval trigger `b` run now: while the conditions of passive `p` and the trigger's own hold for `h`
-- («every 25 s while ahead» counts the seconds ahead)
function CS.interval_runs(h, p, b, ev)
  return holds(p, h, ev, false) and CS.when_ok(b, h, p, ev, false)
end

-- the engine events of the tick: `half_start` once the clock of a new half runs, `interval:<s>` every <s> s of clock its
-- conditions hold (read every INTERVAL_EVERY_MS with the clock that passed since; the rest of a step is kept)
local function engine_events_tick(m)
  local clock, half = m.clock, m.half
  if type(clock) ~= "number" or half == nil then return end
  local step = (CLOCK_SEEN and clock > CLOCK_SEEN and clock - CLOCK_SEEN <= K.CLOCK_STEP_MAX) and (clock - CLOCK_SEEN) or 0
  local new_half = HALF_SEEN ~= half and CLOCK_SEEN ~= nil and clock > CLOCK_SEEN
  CLOCK_SEEN = clock
  if new_half then
    HALF_SEEN = half
    PLAYERS = nil   -- a new half: the lineup is read again
  end
  local runs = new_half or step > 0
  if not runs and CS.interval_pending <= 0 then return end
  local all = players()
  if runs and CS.need_entered and CS.entered_at ~= PLAYERS_AT then CS.note_entered(half) end
  CS.interval_pending = CS.interval_pending + step
  -- (a clock that stops is counted at once: an interval that ended does not wait for the restart)
  if runs and not new_half and TICK_NOW - CS.interval_at < K.INTERVAL_EVERY_MS then return end
  -- (zeroed before the events fire: an interval one of them starts again owes nothing)
  local passed = CS.interval_pending
  CS.interval_pending, CS.interval_at = 0, TICK_NOW
  for _, h in ipairs(all) do
    local ev = nil
    for _, it in ipairs(h.engine) do
      local p, b = it.p, it.b
      if h.bench and (b.v.by or "self") == "self" then
        -- (a carrier on the bench: his own engine events never fire)
      elseif new_half and b.v.on == "half_start" then
        fire_engine_event(h, p, "half_start")
      elseif passed > 0 and b.v.on == "interval" then
        local every = tonumber(b.v.arg) or 0
        if every > 0 then
          ev = ev or { match = m, actor = { handle = h.handle, team = h.team } }
          local times = CS.memory_of(CS.interval_time, h, p)
          local acc = times[it.key] or 0
          if CS.interval_runs(h, p, b, ev) then
            acc = acc + passed
            while acc >= every do
              acc = acc - every
              fire_engine_event(h, p, "interval", b.v.arg)
            end
          end
          times[it.key] = math.max(acc, 0)
        end
      end
    end
  end
end

CS.came_on = {}     -- [handle] = true: the players who came on in this match
CS.coming_on = {}   -- the handles of those whose event `substitution` is not told yet

-- the event `substitution` (its player = the one who came on), for those the lineup now has on the pitch
function CS.substitutions_tick(m)
  if #CS.coming_on == 0 then return end
  local all, waiting = players(), {}
  for _, hdl in ipairs(CS.coming_on) do
    local who = nil
    for _, e in ipairs(all) do
      if e.handle == hdl and not e.bench then who = e end
    end
    if who then
      info(string.format("team %d: player 0x%08X comes on", who.team, hdl))
      answer("substitution", { match = m, trigger = "substitution", actor = { handle = hdl, team = who.team } })
      DIRTY = true
    else
      waiting[#waiting + 1] = hdl
    end
  end
  CS.coming_on = waiting
end

-- it ends: its stacks go
on_dropped = function(h, p)
  CS.memory_of(STACKS, h, p)[p.key] = nil
  if K.COMPARE then CS.rust_counters("dropped", h.handle, p.key) end
  DIRTY = true
end

-- one summed pass: add(target, effect, amount, passive) for every effect of `apply` that holds and each player of `all` it
-- reaches, in the order of the carriers, their passives and the effects. A pass for the positions alone
-- (CS.only_positions) works out the passives of K.READ_AGAIN and adds what the others gave in the last whole pass, while
-- ANSWER_EPOCH says nothing else changed
CS.only_positions = false
CS.kept_effects = {}   -- [apply] = { epoch, [place of the carried passive in the pass] = { target, effect, amount, ... } }
function CS.each_effect(m, apply, all, add)
  local ev, once = { match = m }, {}
  local kept = CS.kept_effects[apply]
  local again = CS.only_positions and kept ~= nil and kept.epoch == ANSWER_EPOCH
  if not again then
    kept = { epoch = ANSWER_EPOCH }
    CS.kept_effects[apply] = kept
  end
  local place = 0
  local function work_out(h, p, keep)
    local lvl = level(h, p, ev)
    if lvl <= 0 or not holds(p, h, ev, false) or not CS.group_first(once, p, h) then return end
    local given = keep and {} or nil
    for _, e in ipairs(p.effects) do
      if e.meta.apply == apply and CS.when_ok(e, h, p) then
        local by = amount(e, lvl, h, p)
        for _, t in ipairs(all) do
          if is_target(h, e.v, t, p, e, true) then
            add(t, e, by, p)
            if given then
              local n = #given
              given[n + 1], given[n + 2], given[n + 3] = t, e, by
            end
          end
        end
      end
    end
    if given then kept[place] = given end
  end
  for _, h in ipairs(all) do
    for _, p in ipairs(CS.carried_in(h, K.WITH_EFFECT[apply])) do
      place = place + 1
      local on_events = not K.READ_AGAIN[p]
      if again and on_events then
        local given = kept[place] or K.NONE
        for i = 1, #given, 3 do add(given[i], given[i + 1], given[i + 2], p) end
      else
        work_out(h, p, on_events)
      end
    end
  end
end

-- the stat parameters: per player and stat, the sum over every passive's Stat effects; written when it changes
local APPLIED = {}   -- [handle][stat] = "add|pct"
local function stats_tick(m)
  local want = {}   -- [handle][stat] = { add, pct }
  local all = players()
  CS.each_effect(m, "stat", all, function(t, e, by, p)
    want[t.handle] = want[t.handle] or {}
    for _, s in ipairs(e.v.stats) do
      local w = want[t.handle][s] or { add = 0, pct = 0 }
      if e.v.mode ~= "percent" then
        w.add = w.add + by
      elseif #p.caps > 0 then
        w.capped = w.capped or {}
        w.capped[#w.capped + 1] = { percent = by, caps = p.caps }
      else
        w.pct = w.pct + by
      end
      want[t.handle][s] = w
    end
  end)
  -- The writes, grouped: one set_stat per stat and value (and one restore per stat) with every player it is for.
  local writes, order = {}, {}
  local function write_for(key, args, handle)
    local w = writes[key]
    if w == nil then
      w = args
      w.handles = {}
      writes[key] = w
      order[#order + 1] = key
    end
    w.handles[#w.handles + 1] = handle
  end
  for _, t in ipairs(all) do
    local before = APPLIED[t.handle] or K.NONE
    local now_t = {}
    for s, w in pairs(want[t.handle] or K.NONE) do
      if w.capped then w.pct = w.pct + capped_sum(w.capped) end
      local sig = string.format("%g|%g", w.add, w.pct)
      now_t[s] = sig
      if before[s] ~= sig then write_for(s .. "|" .. sig, { stat = s, add = w.add, mult = 1 + w.pct / 100 }, t.handle) end
    end
    for s in pairs(before) do
      if not now_t[s] then write_for(s .. "|restore", { stat = s, restore = true }, t.handle) end
    end
    APPLIED[t.handle] = now_t
  end
  for _, key in ipairs(order) do
    local w = writes[key]
    local ok, why = pcall(VRFW.set_stat, w)
    if not ok and not w.restore then warn("set_stat " .. w.stat .. ": " .. tostring(why)) end
  end
end

-- the pool costs: per player, the product of the PoolCost effects on him, as the percent of every pool's cost flag. A
-- player with no spirit out has it too: the resource's mod reads it when the spirit comes out
local POOL_FLAGS = {}   -- [handle] = the percent written
local COST_FLAGS = {}   -- [flag prefix] = true
for _, flag in pairs(POOL_COST_FLAG) do COST_FLAGS[flag] = true end
local function write_pool_flag(hdl, pct)
  for flag in pairs(COST_FLAGS) do
    local name = string.format("%s.%d", flag, hdl)
    if pct then pcall(VRFW.set_flag, name, pct) else pcall(VRFW.clear_flag, name) end
  end
  POOL_FLAGS[hdl] = pct
end
local function pool_flags_tick(m)
  if next(COST_FLAGS) == nil then return end
  local want = {}
  CS.each_effect(m, "pool_cost", players(), function(t, _, by)
    want[t.handle] = (want[t.handle] or 1) * math.max(0, 1 + by / 100)
  end)
  for hdl, m in pairs(want) do
    local pct = math.max(1, math.floor(100 * m + 0.5))
    if POOL_FLAGS[hdl] ~= pct then write_pool_flag(hdl, pct) end
  end
  for hdl in pairs(POOL_FLAGS) do
    if not want[hdl] then write_pool_flag(hdl, nil) end
  end
end

-- the summed resource multipliers: per effect apply, [resource][handle] = the multiplier written (false = to write again)
function CS.no_resource_written() return { stamina_recovery = {}, resource_spend = {}, resource_max = {} } end
CS.resource_written = CS.no_resource_written()

-- per resource and target player, the product of the holding effects of `apply` on him (x the stacks): [resource][handle]
function CS.effect_products(m, apply)
  local want = {}
  CS.each_effect(m, apply, players(), function(t, e, by)
    local resource = e.v.resource or ""
    local of = want[resource] or {}
    want[resource] = of
    of[t.handle] = (of[t.handle] or 1) * math.max(0, 1 + by / 100)
  end)
  return want
end

-- writes the products of `apply` through write(resource, handle, mult) (true = taken) once per value; a player no longer
-- wanted gets 1 back; a value not taken (no such player yet, no such resource) is asked again on the next change
function CS.write_products(m, apply, write)
  local want, written = CS.effect_products(m, apply), CS.resource_written[apply]
  for resource, by in pairs(want) do
    local had = written[resource] or {}
    written[resource] = had
    for hdl, mult in pairs(by) do
      if type(had[hdl]) ~= "number" or math.abs(had[hdl] - mult) > 1e-6 then
        had[hdl] = write(resource, hdl, mult) and mult or nil
      end
    end
  end
  for resource, had in pairs(written) do
    local by = want[resource] or {}
    for hdl in pairs(had) do
      if not by[hdl] then
        write(resource, hdl, 1)
        had[hdl] = nil
      end
    end
  end
end

-- the retail effects (GameEffect blocks): per target, effect hash and block, the summed percent; the built-in sink
-- game_effect holds them as this script's whole set (sent when it changes and every [game_effect] resend_ms, because
-- the sink drops every set at a match's start and end)
CS.game_effect_sent = { sig = nil, at = 0, entries = nil }
CS.game_effect_resend_ms = tonumber(DATA.game_effect.resend_ms) or 1000
function CS.game_effects_send(entries, now)
  local ok, why = pcall(VRFW.game_effect, { entries = entries })
  if not ok and not CS.game_effect_warned then
    CS.game_effect_warned = true
    warn("game_effect: " .. tostring(why))
  end
  CS.game_effect_sent.entries, CS.game_effect_sent.at = entries, now
end
function CS.game_effects_tick(m, now)
  local want, keys = {}, {}
  CS.each_effect(m, "game_effect", players(), function(t, e, by, p)
    if not e.game_effect then return end
    for _, fx in ipairs(e.game_effect.effects) do
      local key = string.format("%d|%d|%s", t.handle, fx, tostring(e.game_effect.team))
      local w = want[key]
      if w == nil then
        w = { handle = t.handle, effect = fx, team = e.game_effect.team, percent = 0 }
        want[key], keys[#keys + 1] = w, key
      end
      if #p.caps > 0 then
        w.capped = w.capped or {}
        w.capped[#w.capped + 1] = { percent = by, caps = p.caps }
      else
        w.percent = w.percent + by
      end
    end
  end)
  table.sort(keys)
  local entries, sig = {}, {}
  for _, key in ipairs(keys) do
    local w = want[key]
    if w.capped then w.percent = w.percent + capped_sum(w.capped) end
    if w.percent ~= 0 then
      entries[#entries + 1] = { handle = w.handle, effect = w.effect, team = w.team, percent = w.percent }
      sig[#sig + 1] = string.format("%s=%g", key, w.percent)
    end
  end
  local s = table.concat(sig, ";")
  if s ~= CS.game_effect_sent.sig then
    CS.game_effect_sent.sig = s
    CS.game_effects_send(entries, now)
  end
end
-- the last set again once resend_ms passed (a set the sink dropped at a match's start comes back)
function CS.game_effects_resend(now)
  local sent = CS.game_effect_sent
  if sent.entries ~= nil and #sent.entries > 0 and now - sent.at >= CS.game_effect_resend_ms then CS.game_effects_send(sent.entries, now) end
end

-- a new player list: every written multiplier is written again (a new match gives the framework's resources new values)
function CS.rewrite_resources()
  for _, written in pairs(CS.resource_written) do
    for _, had in pairs(written) do
      for hdl in pairs(had) do had[hdl] = false end
    end
  end
end

-- the source of the passive engine's multipliers on `resource` (one per resource name: a key and its alias multiply)
function CS.resource_source(resource) return "passives." .. resource end

-- StaminaRecovery: the recovery of every pe_provider resource (key "")
local function stamina_tick(m)
  CS.write_products(m, "stamina_recovery", function(_, hdl, mult)
    local okc, done = pcall(VRFW.resource.set_gain_mult, "", hdl, "passives", mult)
    return okc and done == true
  end)
end

-- ResourceSpend: the resource's drain and its one-off spends (a negative add, a pe_sacrifice payment)
function CS.resource_spend_tick(m)
  CS.write_products(m, "resource_spend", function(resource, hdl, mult)
    local source = CS.resource_source(resource)
    local okd, drain = pcall(VRFW.resource.set_mult, resource, hdl, source, mult)
    local oks, spend = pcall(VRFW.resource.set_spend_mult, resource, hdl, source, mult)
    return okd and drain == true and oks and spend == true
  end)
end

-- ResourceMax: the resource's full bar (a per-aura resource: every pool of the target)
function CS.resource_max_tick(m)
  CS.write_products(m, "resource_max", function(resource, hdl, mult)
    local okc, done = pcall(VRFW.resource.set_max_mult, resource, hdl, CS.resource_source(resource), mult)
    return okc and done == true
  end)
end

-- PlayerFlag: per flag and target, the sum of the holding blocks (× the stacks, within the passives' caps), written as the
-- rule flag <flag>.<handle> when it changes; a flag no longer wanted is cleared
CS.player_flags = {}   -- [flag.handle] = the value written
function CS.player_flags_tick(m)
  local want = {}
  CS.each_effect(m, "player_flag", players(), function(t, e, by, p)
    local k = string.format("%s.%d", e.v.flag, t.handle)
    local w = want[k] or { sum = 0 }
    if #p.caps > 0 then
      w.capped = w.capped or {}
      w.capped[#w.capped + 1] = { percent = by, caps = p.caps }
    else
      w.sum = w.sum + by
    end
    want[k] = w
  end)
  for k, w in pairs(want) do
    local v = math.floor(w.sum + (w.capped and capped_sum(w.capped) or 0) + 0.5)
    if CS.player_flags[k] ~= v then
      if v ~= 0 then pcall(VRFW.set_flag, k, v) else pcall(VRFW.clear_flag, k) end
      CS.player_flags[k] = v
    end
  end
  for k in pairs(CS.player_flags) do
    if not want[k] then
      pcall(VRFW.clear_flag, k)
      CS.player_flags[k] = nil
    end
  end
end

-- TeamRule: per rule of the match and team, the sum of the holding blocks (x the stacks), held while it holds. The same
-- passive on several players of a team counts once, as its strongest: a wall stands one more shot, not one per carrier.
CS.team_rules = {}   -- [rule|team] = { rule, team, value } held
function CS.hold_team_rule(rule, team, value)
  local ok, done, why = pcall(VRFW.match.team_rule, rule, team, value)
  if not ok or not done then warn(string.format("team rule %s of team %d not held (%s)", rule, team, tostring(ok and why or done))) end
  if value ~= 0 then info(string.format("team %d: %s %+g", team, rule, value)) end
end
function CS.team_rules_tick(m)
  local ev, once, want = { match = m }, {}, {}
  for _, h in ipairs(players()) do
    for _, p in ipairs(CS.carried_in(h, K.WITH_EFFECT.team_rule)) do
      local lvl = type(h.team) == "number" and level(h, p, ev) or 0
      if lvl > 0 then
        local ok = nil
        for _, e in ipairs(p.effects) do
          if e.meta.apply == "team_rule" then
            if ok == nil then ok = holds(p, h, ev, false) and CS.group_first(once, p, h) end
            if ok then
              local team = e.v.team == "carrier_opponent" and 1 - h.team or h.team
              local k = e.v.rule .. "|" .. team
              local w = want[k] or { rule = e.v.rule, team = team, value = 0, by = {} }
              local of = p.key .. "|" .. e.key
              local before, now = w.by[of] or 0, amount(e, lvl, h, p)
              if math.abs(now) > math.abs(before) then w.value, w.by[of] = w.value + now - before, now end
              want[k] = w
            end
          end
        end
      end
    end
  end
  for k, w in pairs(want) do
    local held = CS.team_rules[k]
    if not held or held.value ~= w.value then CS.hold_team_rule(w.rule, w.team, w.value) end
  end
  for k, held in pairs(CS.team_rules) do
    if not want[k] then CS.hold_team_rule(held.rule, held.team, 0) end
  end
  CS.team_rules = want
end

-- AuraDuelDamage: per target, the product of the holding blocks' taken and given multipliers (VRFW.duel.aura_damage_mult)
CS.duel_damage = {}   -- [handle] = "taken|given" written
function CS.duel_damage_tick(m)
  local want = {}
  CS.each_effect(m, "aura_duel_damage", players(), function(t, e, by)
    local w = want[t.handle] or { taken = 1, given = 1 }
    w[e.v.side] = w[e.v.side] * math.max(0, 1 + by / 100)
    want[t.handle] = w
  end)
  for hdl, w in pairs(want) do
    local sig = string.format("%g|%g", w.taken, w.given)
    if CS.duel_damage[hdl] ~= sig then
      local ok, done = pcall(VRFW.duel.aura_damage_mult, hdl, "passives", w.taken, w.given)
      CS.duel_damage[hdl] = (ok and done) and sig or nil
    end
  end
  for hdl in pairs(CS.duel_damage) do
    if not want[hdl] then
      pcall(VRFW.duel.aura_damage_mult, hdl, "passives", 1, 1)
      CS.duel_damage[hdl] = nil
    end
  end
end

-- a new match: the flags and multipliers this script wrote go back to none
function CS.forget_written()
  for k in pairs(CS.player_flags) do pcall(VRFW.clear_flag, k) end
  for hdl in pairs(CS.duel_damage) do pcall(VRFW.duel.aura_damage_mult, hdl, "passives", 1, 1) end
  for _, held in pairs(CS.team_rules) do CS.hold_team_rule(held.rule, held.team, 0) end
  CS.player_flags, CS.duel_damage, CS.tension_paid, CS.team_rules = {}, {}, {}, {}
end

-- the drop shares this script holds (MatchDropBoost blocks): [passive:block@handle] = { item, handle, source, add }
CS.drop_shares = {}
-- each user player whose MatchDropRate passive holds adds his share to the item's rows of this match (VRFW.match.drop_boost)
function CS.drop_boost_tick(m)
  local ev, want, once = { match = m }, {}, {}
  for _, h in ipairs(players()) do
    if h.side == "user" then
      for _, p in ipairs(CS.carried_in(h, K.WITH_EFFECT.drop_boost)) do
        local lvl = level(h, p, ev)
        if lvl > 0 then
          for _, e in ipairs(p.effects) do
            if e.meta.apply == "drop_boost" and holds(p, h, ev, false) and CS.group_first(once, p, h) then
              local source = p.key .. ":" .. e.key
              want[source .. "@" .. h.handle] = { item = e.v.item, handle = h.handle, source = source, add = math.max(0, amount(e, lvl, h, p) / 100) }
            end
          end
        end
      end
    end
  end
  for k, s in pairs(CS.drop_shares) do
    if not want[k] then want[k] = { item = s.item, handle = s.handle, source = s.source, add = 0 } end
  end
  for k, s in pairs(want) do
    local held = CS.drop_shares[k]
    if not held or held.add ~= s.add then
      local ok, changed, why = pcall(VRFW.match.drop_boost, s.item, s.handle, s.source, s.add)
      if not ok or changed == nil then
        warn(string.format("drop boost %s of 0x%08X not held (%s)", s.source, s.handle, tostring(ok and why or changed)))
      end
      CS.drop_shares[k] = s.add > 0 and s or nil
    end
  end
end

-- the ball walls this script holds on (BallWalls blocks: on while any carried passive with one holds)
local WALLS_SENT = false
local function ball_walls_tick(m)
  local ev, want = { match = m }, false
  for _, h in ipairs(players()) do
    for _, p in ipairs(CS.carried_in(h, K.WITH_EFFECT.ball_walls)) do
      if want then break end
      if level(h, p, ev) > 0 then
        for _, e in ipairs(p.effects) do
          if e.meta.apply == "ball_walls" and holds(p, h, ev, false) then
            want = true
            break
          end
        end
      end
    end
  end
  if want ~= WALLS_SENT then
    VRFW.ball_walls({ on = want })
    WALLS_SENT = want
  end
end

-- [effect kind] = { [passive] = true }: the passives with an effect of it (a GameEffect only with its game effects)
K.WITH_EFFECT = {}
for _, p in pairs(DATA.passives) do
  for _, e in ipairs(p.effects) do
    local apply = e.meta.apply
    if apply and (apply ~= "game_effect" or e.game_effect) then
      K.WITH_EFFECT[apply] = K.WITH_EFFECT[apply] or {}
      K.WITH_EFFECT[apply][p] = true
    end
  end
end

local keys = {}
for k in pairs(DATA.listen) do keys[k] = true end
for k in pairs(DATA.hooks) do keys[k] = true end
for k in pairs(DATA.counted) do keys[k] = true end
-- the engine's own events (no game trigger): the refresh answers `carried`, the tick `half_start`,
-- `interval:<s>` and `substitution`
for _, p in pairs(DATA.passives) do
  for _, b in ipairs(CS.all_conditions(p)) do
    if b.type == "Entered" then CS.need_entered = true end
    if b.type == "Limit" and b.v.cooldown_s > 0 then K.HAS_COOLDOWN = true end
  end
end
K.ENGINE_TICK = DATA.engine_events.half_start or DATA.engine_events.interval or CS.need_entered
for k in pairs(keys) do
  if k == "substitution" then CS.tells_substitution = true end
  if PassivesLib.ENGINE_EVENTS[k:match("^[^:]+")] then keys[k] = nil end
end
-- The shot events have no player of their own: the last shoot move's shooter stands in.
for k in pairs(keys) do
  if k:match("^match:shot_") then NEED_LAST_SHOT = true end
end
if NEED_LAST_SHOT then keys["match:move_power"] = true end
if NEED_SET_PIECE then keys["match:set_piece"], keys["match:possession"] = true, true end

-- what makes the player list (or its spirit / granted passives) be read again: [refresh] of passive_block.toml
local LIVE_STATES = {}
for _, st in ipairs(DATA.refresh.live_states or {}) do LIVE_STATES[st] = true end
K.AURA_COMMAND = tonumber(DATA.refresh.aura_command)
local STATE_SEEN = nil
local function forget_players()
  PLAYERS, CS.archetypes, DIRTY = nil, nil, true
  for team, staff in pairs(CS.staff) do
    if staff.missing then CS.staff[team] = nil end
  end
  CS.rewrite_resources()
  -- (and the retail effects: the sink may have dropped the set at the match's start)
  CS.game_effect_sent.sig = nil
end
-- a form change or a refresh signal: the characters' records, slots and equipment are read again as well
local function forget_characters()
  CHARA_STATIC, CS.staff = {}, {}
  forget_players()
end
-- a form change of one player: only his character's record, slots and equipment are read again (the character he had
-- in the last reading and the one his actor names now); the other players' are kept. A player of no reading (none yet,
-- or not in it) leaves no key to drop: every character is read again.
function CS.forget_form(ev)
  local who = ev and ev.actor
  local e = who and who.handle and BY_HANDLE[u32(who.handle)]
  if not (e and e.actor) then return forget_characters() end
  if e.static_key then CHARA_STATIC[e.static_key] = nil end
  CHARA_STATIC[actor_chara(e.actor)] = nil
  forget_players()
end
-- a player comes on (the game's call says him: its second argument points at his handle): he is a substitute until the
-- match ends, and the event `substitution` is told once the lineup read has him on the pitch (CS.substitutions_tick)
function CS.note_substitution(ev)
  local at = ev.args and ev.args[2]
  local hdl = at and VRFW.memory.is_pointer(at) and u32(read("u32", at) or 0) or 0
  if hdl ~= 0 then
    CS.came_on[hdl] = true
    if CS.tells_substitution then CS.coming_on[#CS.coming_on + 1] = hdl end
  end
  forget_players()
end
local function forget_dynamic(now)
  if not K.ANY_DYNAMIC then return end
  DYNAMIC_STALE, DYNAMIC_FORCE, DIRTY = true, true, true
  if now == true then players() end
end
K.INVALIDATE = {
  -- a state change out of live play: a restart, a half, a substitution may have changed the lineup
  ["match:state_enter"] = function(ev)
    local st, before = tonumber(ev.arg), STATE_SEEN
    STATE_SEEN = st
    if not (before and st and LIVE_STATES[before] and LIVE_STATES[st]) then forget_players() end
  end,
  -- a substitution: who is on the pitch and who on the bench changed
  ["match:substitution:post"] = CS.note_substitution,
  ["match:transform"] = CS.forget_form,
  ["script:signal:VRFW.passives.refresh"] = forget_characters,
  -- a granter changed a grant (VRFW.passives.grant): the granted passives are read again now
  ["script:signal:" .. PassivesLib.GRANTED_SIGNAL] = function() forget_dynamic(true) end,
  ["script:signal:VRFW.off_pitch.layout_done"] = forget_characters,
  -- a team plays with other archetypes: their passives come and go
  ["script:signal:VRFW.archetype.pick"] = forget_players,
  ["script:signal:VRFW.archetype.rank"] = function() CS.archetypes, DIRTY = nil, true end,
  ["match:cutin_end"] = function() forget_dynamic(true) end,
  ["match:resource"] = function() forget_dynamic(true) end,
}
if K.AURA_COMMAND then
  K.INVALIDATE["match:event_build"] = function(ev) if tonumber(ev.arg) == K.AURA_COMMAND then forget_dynamic() end end
end
-- TensionRefund: the tension each player pays for a move
if DATA.has_tension_refund then K.INVALIDATE["match:tension_pay"] = CS.note_tension_paid end
for _, b in pairs(DATA.blocks) do
  if b.v.target == "passer" then K.INVALIDATE["match:kizuna_gain"] = CS.note_passer end
end

-- the inputs of the summed effects (Stat, PoolCost, StaminaRecovery, ResourceSpend, ResourceMax, BallWalls, GameEffect,
-- MatchDropRate): one event each, no timer
K.SUMMED = { stat = true, pool_cost = true, stamina_recovery = true, resource_spend = true, resource_max = true, ball_walls = true,
  game_effect = true, drop_boost = true, player_flag = true, aura_duel_damage = true, team_rule = true, shield = true }
local POSITIONAL = false
local CLOCK_MARKS = {}
local function mark_of_fraction(t)
  local f = fraction(t)
  if f == nil or f <= 0 or f >= 1 then return nil end
  if type(t) == "string" and t:find("/", 1, true) then return (t:gsub("%s", "")) end
  return string.format("%d/1000", math.floor(f * 1000 + 0.5))
end
local function changed() DIRTY = true end
CS.summed_keys = {}
function CS.also_changed(key) CS.summed_keys[key] = true end
function CS.tension_changes()
  CS.also_changed("match:tension_gain")
  CS.also_changed("match:tension_pay")
end
-- an aura starts or ends: a summon command, a cut-in's end, a form change, a knockdown, a restart (list read)
function CS.aura_changes()
  CS.also_changed("match:cutin_end")
  CS.also_changed("match:transform")
  CS.also_changed("match:knockdown")
  CS.also_changed("match:resource")
  if K.AURA_COMMAND then CS.also_changed("aura_command") end
end
K.LONGEST_HALF_S = 3600   -- no half of the match clock is longer: a minute after it needs no mark
-- (a function: the scan's loop variables stay out of the chunk's 200 locals)
;(function()
-- what tells a change of the state a block's Trait asks: an aura and the stamina have events, a place and a sprint are read
-- again with the positions
local function state_changes(blocks)
  for _, b in ipairs(blocks) do
    if CS.asks_state(b.trait) then
      local v = b.trait.v
      if #v.auras > 0 then CS.aura_changes() end
      if v.tired then CS.also_changed("match:resource") end
      if #v.areas > 0 or v.sprinting then POSITIONAL = true end
    end
  end
end
for _, p in pairs(DATA.passives) do
  local summed = false
  for _, e in ipairs(p.effects) do
    if K.SUMMED[e.meta.apply] then summed = true end
  end
  if summed then
    state_changes(CS.all_conditions(p))
    state_changes(p.counts)
    state_changes(p.filters)
    state_changes(p.effects)
    for _, b in ipairs(CS.all_conditions(p)) do
      if b.type == "Score" or b.type == "ScoreMargin" then
        CS.also_changed("match:goal")
      elseif b.type == "TensionLevel" then
        CS.tension_changes()
      elseif b.type == "AuraActive" then
        CS.aura_changes()
      elseif b.type == "Resource" then
        CS.also_changed("match:resource")
      elseif K.QUIET_TYPES[b.type] then
        POSITIONAL = true
        if b.type == "KeeperLevel" then CS.also_changed("match:keeper_barrier") end
      elseif b.type == "Flag" then
        -- (team_orders.lua signals each change of the orders' flags)
        CS.also_changed("script:signal:VRFW.team_orders.changed")
      elseif b.type == "Archetype" then
        -- (archetype.lua signals each rank and pick change)
        CS.also_changed("script:signal:VRFW.archetype.rank")
      elseif b.type == "HasBall" or b.type == "Holder" or b.type == "SetPiece" then
        K.INVALIDATE["match:possession"] = function()
          BALL.at, DIRTY = -1e12, true
        end
      elseif b.type == "Zone" or b.type == "Near" or CS.counts_near(b) then
        POSITIONAL = true
      elseif b.type == "Clock" then
        for _, m in ipairs({ mark_of_fraction(b.v.half_fraction_from), mark_of_fraction(b.v.half_fraction_to) }) do
          CLOCK_MARKS[m] = true
        end
        for _, minute in ipairs({ tonumber(b.v.from_minute) or 0, tonumber(b.v.until_minute) or 0 }) do
          if minute > 0 then CLOCK_MARKS[tostring(math.floor(minute * 60 + 0.5))] = true end
        end
        if (tonumber(b.v.last_minutes) or 0) > 0 then CS.clock_dynamic[b.v.last_minutes * 60] = true end
        if b.v.added_time then CS.clock_dynamic[0] = true end
      end
    end
    for _, b in ipairs(p.filters) do
      if b.type == "Near" or b.type == "TargetZone" then POSITIONAL = true end
    end
    for _, b in ipairs(p.counts) do
      if b.type == "ArchetypeRanks" then CS.also_changed("script:signal:VRFW.archetype.rank") end
      -- (a ResourceSteps count follows its gauge: read again with the positions)
      if CS.counts_near(b) or b.type == "ResourceSteps" then POSITIONAL = true end
      if b.type == "MatchSteps" then
        if b.v.of == "minutes" then
          for i = 1, b.v.max do
            local second = math.floor(i * b.v.every * 60 + 0.5)
            if second <= K.LONGEST_HALF_S then CLOCK_MARKS[tostring(second)] = true end
          end
        elseif b.v.of == "tension" then
          CS.tension_changes()
        elseif K.QUIET_NUMBERS[b.v.of] then
          POSITIONAL = true
        else
          CS.also_changed("match:goal")
        end
      end
    end
    for _, e in ipairs(p.effects) do
      if (e.v.area ~= nil and e.v.area ~= "") or K.MOVING_TARGETS[e.v.target] then POSITIONAL = true end
    end
  end
end
end)()
for key in pairs(CS.summed_keys) do
  local before = K.INVALIDATE[key == "aura_command" and "match:event_build" or key]
  if key == "aura_command" then
    K.INVALIDATE["match:event_build"] = function(ev)
      if before then before(ev) end
      if tonumber(ev.arg) == K.AURA_COMMAND then DIRTY = true end
    end
  elseif before == nil then
    K.INVALIDATE[key] = changed
  else
    K.INVALIDATE[key] = function(ev)
      before(ev)
      DIRTY = true
    end
  end
end
for m in pairs(CLOCK_MARKS) do K.INVALIDATE["match:clock:" .. m] = changed end

local POSITION_AT = -1e12
CS.any_clock_dynamic = next(CS.clock_dynamic) ~= nil
function CS.clock_tick(m)
  local c = m.clock
  if type(c) ~= "number" then return end
  local prev = CS.clock_prev
  CS.clock_prev = c
  if prev == nil or c <= prev then return end
  local len = CS.half_length(m.half)
  if len <= 0 then return end
  for before_end in pairs(CS.clock_dynamic) do
    local at = len - before_end
    if prev < at and c >= at then DIRTY = true end
  end
end

-- The stacked effects of the match for the menus: the menu feed K.GAINS_FEED (docs/framework/menu-event.md «Menu feeds»),
-- published when a summed effect may have changed and sent by the loader only when a number did. K.GAIN_FIELDS numbers per
-- effect a player of the user's team gained in the match (a passive with a Stack above the stacks it starts with), or
-- that a rival gained against that team: its game passive id (0 = none), the handle of the one player it reaches (0 = the
-- team), its stacks, the most it takes (0 = no limit), its amount now, 1 when that is a percent, 1 when it is a rival's,
-- when its next stack ends (VRFW.now_ms, 0 = never; while the match stands still: minus the ms left) and how long a
-- stack lasts (ms).
K.GAINS_FEED = "VRFW.passive_stacks"
K.GAIN_FIELDS = 9
K.GAINS_MAX = math.floor(256 / K.GAIN_FIELDS)   -- (a feed holds 256 numbers)
-- the targets of the other team alone
K.AGAINST = { opponents = true, nearest_opponent = true, event_rival = true }

-- the game passive that carries `p` for player `h`: its own, else the one of its carried_by he has, else the first
function CS.game_passive_of(p, h)
  local own = p.game_passive and Id.parse(p.game_passive, { hash_names = true }) or 0
  if own ~= 0 then return own end
  local list = p.carried_by or K.NONE
  for _, id in ipairs(list) do
    if h.carried[id] then return h.carried[id] end
  end
  return list[1] or 0
end

-- the amount now of the first effect of `p` with one (of those against the other team when `against`) and whether it is
-- a percent; nil when no effect of it is meant
function CS.gain_amount(h, p, against)
  local found = false
  for _, b in ipairs(p.effects) do
    if not against or K.AGAINST[b.v.target or "self"] then
      found = true
      local key = b.meta.amount_key
      if key and type(b.v[key]) == "number" then
        return amount(b, level(h, p, nil), h, p), key == "percent" or b.v.mode == "percent"
      end
    end
  end
  if found then return 0, false end
  return nil, false
end

-- the feed's numbers now; one passive several players gained for the team is one effect with the sum of their amounts
function CS.gains()
  local rows, of_team, once = {}, {}, {}
  for _, h in ipairs(players()) do
    for _, p in ipairs(h.passives) do
      local s = CS.remembered(STACKS, h, p, p.key)
      local n = s and p.stack and stacks(h, p, nil) or 0
      if n > start_stacks(p) then
        local rival = h.side ~= "user"
        local value, percent = CS.gain_amount(h, p, rival)
        if value ~= nil and CS.group_first(once, p, h) then
          local v = p.stack.v
          local lasts = (v.duration_s or 0) * 1000
          local ends = s.ends and s.ends[1] or lasts > 0 and s.at + lasts or 0
          local alone = not rival and PassiveValue.CmdScope(p.key) == "player"
          local same = p.key .. (rival and "#rival" or "")
          local row = not alone and of_team[same] or nil
          if row then
            row.n, row.value, row.ends = math.max(row.n, n), row.value + value, math.max(row.ends, ends)
          else
            row = { id = CS.game_passive_of(p, h), to = alone and h.handle or 0, n = n, max = v.max or 1, value = value,
              percent = percent, rival = rival, ends = ends, lasts = lasts }
            rows[#rows + 1] = row
            if not alone then of_team[same] = row end
          end
        end
      end
    end
  end
  local out = {}
  for i = 1, math.min(#rows, K.GAINS_MAX) do
    local r = rows[i]
    local ends = r.ends
    if ends > 0 then
      ends = CS.play_from and math.floor(ends + CS.play_from + 0.5) or -math.max(1, math.floor(ends - CS.play_ms + 0.5))
    end
    for _, x in ipairs({ r.id, r.to, r.n, r.max, math.floor(r.value * 10 + 0.5) / 10, r.percent and 1 or 0, r.rival and 1 or 0, ends, r.lasts }) do
      out[#out + 1] = x
    end
  end
  return out
end

function CS.gains_tick()
  if next(STACKS) == nil then return end
  local ok, why = pcall(VRFW.menu_feed.set, K.GAINS_FEED, CS.gains())
  if not ok and not CS.gains_warned then
    CS.gains_warned = true
    warn("the stacked effects do not reach the menus: " .. tostring(why))
  end
end

CS.play_from = nil    -- VRFW.now_ms - CS.play_ms since the match last went on; nil while it stands still
CS.play_clock = nil   -- the match clock at the last tick
CS.clockless = nil    -- whether the match has no clock to run (a ruleset's `endless`: a period of 0 s); nil = not read yet

-- the match goes on this frame: its clock moved; without a clock to run, the ball is in play
function CS.is_playing(m)
  if CS.clockless == nil then
    local period = VRFW.match.period()
    if period then CS.clockless = period.length == 0 end
  end
  if CS.clockless then return LIVE_STATES[m.soccer_state] == true end
  local seen = CS.play_clock
  CS.play_clock = m.clock
  return seen ~= nil and m.clock ~= nil and m.clock ~= seen
end

-- counts the frame's time on CS.play_ms while the match goes on; the menus are told when it stops and goes on
function CS.play_tick(m, now)
  local on = CS.is_playing(m)
  if on then
    CS.play_ms = CS.play_ms + (m.dt or 0) * 1000
    if K.COMPARE then CS.rust_counters("play_clock", CS.play_ms) end
  end
  if on ~= (CS.play_from ~= nil) then
    CS.play_from = on and now - CS.play_ms or nil
    if K.HAS_STACKS then CS.gains_tick() end
  end
end

local function summed_tick(m, now)
  local played = CS.play_ms
  if played >= NEXT_EXPIRY then
    DIRTY, NEXT_EXPIRY = true, math.huge
    -- the next end of the stacks still running
    for _, by in pairs(STACKS) do
      for key, st in pairs(by) do
        local pp = DATA.passives[key]
        local d = pp and pp.stack and pp.stack.v.duration_s or 0
        if st.ends then CS.drop_ended(st, played) end
        local ends = st.ends and (st.ends[1] or math.huge) or st.n > 0 and d > 0 and st.at + d * 1000 or math.huge
        if ends > played then NEXT_EXPIRY = math.min(NEXT_EXPIRY, ends) end
      end
    end
  end
  if CS.any_clock_dynamic then CS.clock_tick(m) end
  local beat = now - POSITION_AT >= K.POSITION_EVERY_MS
  if beat then
    POSITION_AT = now
    -- (a spirit whose time ends and a grant written with no signal have no event: they are read again with the beat)
    if K.ANY_DYNAMIC then DYNAMIC_STALE = true end
  end
  local positions_due = beat and POSITIONAL
  if DATA.has_game_effect then CS.game_effects_resend(now) end
  if not DIRTY and not positions_due then return end
  -- (the positions alone number no change: the kept answers that depend on them run out by themselves, K.VOLATILE_MS)
  CS.only_positions = not DIRTY
  if DIRTY then DIRTY, ANSWER_EPOCH = false, ANSWER_EPOCH + 1 end
  if DATA.has_stat then stats_tick(m) end
  if DATA.has_pool_cost then pool_flags_tick(m) end
  if DATA.has_stamina then stamina_tick(m) end
  if DATA.has_resource_spend then CS.resource_spend_tick(m) end
  if DATA.has_resource_max then CS.resource_max_tick(m) end
  if DATA.has_ball_walls then ball_walls_tick(m) end
  if DATA.has_game_effect then CS.game_effects_tick(m, now) end
  if DATA.has_drop_boost then CS.drop_boost_tick(m) end
  if DATA.has_player_flag then CS.player_flags_tick(m) end
  if DATA.has_aura_duel_damage then CS.duel_damage_tick(m) end
  if DATA.has_team_rule then CS.team_rules_tick(m) end
  if K.HAS_STACKS then CS.gains_tick() end
end

-- diagnosis (install 707: the first move_power took 18.6 ms; install 721: 71.7 ms with the warm-up done): the first call of
-- each trigger notes the warm-up state; its time comes from the step clock (a slow handler line names the steps: the
-- player list and the parts of the answer, marked only during this first call)
CS.timed = {}
function CS.first_call(k, handle, ev)
  CS.timed[k] = true
  VRFW.time.mark_step("first " .. k .. " call start")
  CS.stepping = true
  local ok, out = pcall(handle, ev)
  CS.stepping = false
  if not ok then error(out, 0) end
  VRFW.time.mark_step("caps and the kept answer")
  info(string.format("first %s answer: warm-up %s; answer epoch %d", k, WARM == false and "done" or "running", ANSWER_EPOCH))
  return out
end

local n = 0
K.ANY_PASSIVE = next(DATA.passives) ~= nil
for _, p in pairs(DATA.passives) do
  if p.stack and #p.triggers > 0 then K.HAS_STACKS = true end
end
-- the tick runs the engine events and the summed effects (it also counts the frames and numbers the answers' inputs)
K.TICK_ON = DATA.has_stat or keys["frame:tick"] or K.ENGINE_TICK or DATA.has_pool_cost or DATA.has_stamina or DATA.has_resource_spend
  or DATA.has_resource_max or DATA.has_ball_walls or DATA.has_game_effect or DATA.has_drop_boost or K.ANY_DYNAMIC
  or DATA.has_player_flag or DATA.has_aura_duel_damage or DATA.has_team_rule or CS.tells_substitution or K.HAS_STACKS
  or K.HAS_COOLDOWN
CS.frames_counted = K.TICK_ON
for key in pairs(keys) do
  local k = key
  if k == "frame:tick" then
    -- (stats share the tick handler below)
  else
    local inv = K.ANY_PASSIVE and K.INVALIDATE[k] or nil
    local cached = K.TICK_ON and K.CACHED_KEYS[k] and not DATA.listen_set[k] and not DATA.counted_set[k]
    local function handle(ev)
      if ev.quote == 1 then
        if cached then return cached_answer(k, ev) end
        CS.quoting = true
        local ok, out = pcall(K.TICK_ON and K.CACHED_QUOTES[k] and cached_answer or answer, k, ev)
        CS.quoting = false
        if not ok then error(out, 0) end
        return out
      end
      if inv then inv(ev) end
      if cached then return cached_answer(k, ev) end
      return answer(k, ev)
    end
    VRFW.on(k, function(ev)
      if CS.timed[k] then return handle(ev) end
      return CS.first_call(k, handle, ev)
    end)
    n = n + 1
  end
end
if K.ANY_PASSIVE then
  for k, inv in pairs(K.INVALIDATE) do
    if not keys[k] then VRFW.on(k, function(ev) if ev.quote ~= 1 then inv(ev) end end) end
  end
end
VRFW.on("match:start", function()
  CS.bench_share = CS.bench_share_now()
  if CS.bench then info(string.format("the bench carries %s of the own passives in this match (%s)", CS.bench_share, CS.bench.where)) end
  for hdl in pairs(POOL_FLAGS) do write_pool_flag(hdl, nil) end
  STACKS, APPLIED, CARRIED, PLAYERS, DIRTY, DYNAMIC, POOL_FLAGS, LAST_SHOT = {}, {}, {}, nil, true, {}, {}, nil
  MOVES_OF, PLATES, HALF_SEEN, CLOCK_SEEN, CS.interval_time, CS.interval_pending = {}, nil, nil, nil, {}, 0
  SET_PIECE, STATE_SEEN, DYNAMIC_STALE, NEXT_EXPIRY = nil, nil, false, math.huge
  CS.resource_written = CS.no_resource_written()
  CHARA_STATIC, BY_HANDLE, DYNAMIC_FORCE, WALLS_SENT = {}, {}, false, false
  CS.archetypes, CS.staff, CS.tension_paid = nil, {}, {}
  ANSWER_CACHE, ANSWER_EPOCH, DYNAMIC_AT = {}, ANSWER_EPOCH + 1, -1e12
  WARM, CS.first_list_read = nil, false
  CS.counts, CS.limits, CS.aura_bits, CS.clock_prev, CS.half.half = {}, {}, {}, nil, nil
  TRAIT_MEMO, CS.grant_flags, CS.positions, CS.drop_shares = {}, {}, {}, {}
  CS.entered, CS.event_rivals, CS.came_on, CS.coming_on = {}, {}, {}, {}
  CS.near_mate, CS.near_rival, CS.top_level, CS.low_level, CS.passers, CS.shields = {}, {}, {}, {}, {}, {}
  CS.ended_piece, CS.goals = nil, {}
  CS.play_ms, CS.play_from, CS.play_clock, CS.clockless = 0, nil, nil, nil
  CS.forget_written()
  if K.COMPARE then CS.rust_counters("clear_counters") end
  if K.HAS_STACKS then pcall(VRFW.menu_feed.set, K.GAINS_FEED, nil) end
end)
-- (the tick also counts the frames: the spirit / granted passives are read at most once per frame)
if K.TICK_ON then
  VRFW.on("frame:tick", function(ev)
    FRAME = FRAME + 1
    TICK_NOW = VRFW.now_ms()
    -- (the steps name where a slow tick went: the slow line lists them, nothing else reads them)
    local out = keys["frame:tick"] and answer("frame:tick", ev) or nil
    VRFW.time.mark_step("frame:tick answer")
    local m = ev.match or VRFW.match() or K.NO_EVENT
    CS.play_tick(m, TICK_NOW)
    if K.ENGINE_TICK then engine_events_tick(m) end
    CS.substitutions_tick(m)
    VRFW.time.mark_step("engine events")
    -- the spirit / granted passives an answered event marked stale (kept answers do not read the list)
    if DYNAMIC_STALE and PLAYERS and TICK_NOW - DYNAMIC_AT >= K.DYNAMIC_EVERY_MS then players() end
    VRFW.time.mark_step("dynamic re-read")
    if warm_step() then
      VRFW.time.mark_step("warm-up")
      return out
    end
    -- the match's first player list has a frame of its own, before the first summed effects read it
    if WARM == false and not CS.first_list_read then
      CS.first_list_read = true
      players()
      VRFW.time.mark_step("player list")
      return out
    end
    summed_tick(m, TICK_NOW)
    VRFW.time.mark_step("summed effects")
    return out
  end)
  n = n + 1
end
local n_passives = 0
for _ in pairs(DATA.passives) do n_passives = n_passives + 1 end
local n_again = 0
for _ in pairs(K.READ_AGAIN) do n_again = n_again + 1 end
info(string.format("%d passive(s) (%d summed again with the positions), %d character entr(ies), %d spirit(s), %d grantable, %d trigger(s) answered",
  n_passives, n_again, #DATA.characters, #DATA.spirits, #DATA.grantable, n))
