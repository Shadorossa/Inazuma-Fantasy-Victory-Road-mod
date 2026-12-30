-- The Draft's loadout: the kit the drafted team wears and its special tactics, drafted as extra picks after the players
-- (each from its own pack of candidates). The draft keeps them; the match gets them through the native tables of
-- Code/battle_bay_draft.toml (hook VictoryRoadDeluxe.BattleBayDraftLoadout writes them into the team the match builds).
local Shared = require "lib/battle_bay/draft/context"
local info = Shared.info
local warn = Shared.warn
local u32 = VRFW.ids.unsigned
local floor = math.floor

local L = {}

-- The native tables and the state key the hook reads (Code/battle_bay_draft.toml).
local KIT_TABLE = "VictoryRoadDeluxe.BattleBayDraftKit"          -- team -> uniform
local TACTIC_TABLE = "VictoryRoadDeluxe.BattleBayDraftTactics"   -- (team, tactic slot) -> special tactic id
local PARTY_KEY = "VictoryRoadDeluxe.battle_bay_draft.party"     -- the party block that holds the match's team setups
local PARTY_GLOBAL = "battle_bay_party"                          -- Features\battle_bay_active_team.toml
-- The tactic slots of a team in the match (the team setup's four tactic ids): every one is written, unpicked = empty.
local ENGINE_SLOTS = VRFW.fourth_tactic.ENGINE_SLOTS
-- The most kits one CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_KITS answer carries (the answers are capped).
local KIT_PAGE = 8

-- [config.draft.tactics]: how many tactics are drafted, how many each pack offers, whether only equippable ones.
local function tactic_config()
  local count = floor(tonumber(VRFW.config("draft.tactics.count", 3)) or 3)
  local offer = floor(tonumber(VRFW.config("draft.tactics.offer", Shared.CANDIDATES)) or Shared.CANDIDATES)
  if count < 0 or count > ENGINE_SLOTS then
    warn("[draft.tactics] count " .. count .. ": 0 to " .. ENGINE_SLOTS .. ", 3 used")
    count = 3
  end
  if offer < 1 or offer > Shared.CANDIDATES then
    warn("[draft.tactics] offer " .. offer .. ": 1 to " .. Shared.CANDIDATES .. ", " .. Shared.CANDIDATES .. " used")
    offer = Shared.CANDIDATES
  end
  return { count = count, offer = offer, equippable_only = VRFW.config("draft.tactics.equippable_only", true) ~= false }
end

local TACTICS = tactic_config()

-- How many tactics a draft takes now: [config.draft.tactics] count, without the fourth while no team can play it (its
-- option row is off).
local function tactic_count()
  return math.min(TACTICS.count, VRFW.fourth_tactic.slots())
end

-- The special tactics a pack can offer: { id, rarity } of every row of the game table skill/special_tactics with a name
-- (with equippable_only: only the ones an item/item_special_tactics row grants); the rarity is the best of those items.
local POOL = nil
local function tactic_pool()
  if POOL then
    return POOL
  end
  local rarity = {}
  for _, row in ipairs(VRFW.table.rows("item/item_special_tactics")) do
    local tactic = u32(row.linked or 0)
    if tactic ~= 0 then
      rarity[tactic] = math.max(rarity[tactic] or 0, tonumber(row.rarity) or 0)
    end
  end
  local list = {}
  for _, row in ipairs(VRFW.table.rows("skill/special_tactics")) do
    local id = u32(row.id or 0)
    if id ~= 0 and u32(row.name_text or 0) ~= 0 and (rarity[id] ~= nil or not TACTICS.equippable_only) then
      list[#list + 1] = { id = id, rarity = rarity[id] or 0 }
    end
  end
  POOL = list
  info(string.format("tactic pool: %d special tactics (%s)", #list, TACTICS.equippable_only and "equippable only" or "all"))
  return list
end

local function by_id()
  local out = {}
  for _, t in ipairs(tactic_pool()) do
    out[t.id] = t
  end
  return out
end

-- The tactics the draft already holds, as a set.
local function held(d)
  local out = {}
  for slot = 1, tactic_count() do
    if d.tactics[slot] then
      out[d.tactics[slot]] = true
    end
  end
  return out
end

function L.tactics_done(d)
  for slot = 1, tactic_count() do
    if not d.tactics[slot] then
      return false
    end
  end
  return true
end

-- The offer of tactic slot `slot` (1-based), kept until it is picked: { { id, rarity } }.
function L.tactic_candidates(d, slot)
  if slot < 1 or slot > tactic_count() or d.tactics[slot] then
    return {}
  end
  local of, taken = by_id(), held(d)
  local offer = {}
  for _, id in ipairs(d.tactic_offers[slot] or {}) do
    if of[id] and not taken[id] then
      offer[#offer + 1] = id
    end
  end
  if #offer < TACTICS.offer then
    local fresh, in_offer = {}, {}
    for _, id in ipairs(offer) do
      in_offer[id] = true
    end
    for _, t in ipairs(tactic_pool()) do
      if not taken[t.id] and not in_offer[t.id] then
        fresh[#fresh + 1] = t.id
      end
    end
    d.rng:shuffle(fresh)
    for i = 1, math.min(TACTICS.offer - #offer, #fresh) do
      offer[#offer + 1] = fresh[i]
    end
  end
  d.tactic_offers[slot] = offer
  local out = {}
  for i, id in ipairs(offer) do
    out[i] = of[id]
  end
  return out
end

-- Candidate `i` (0-based) of tactic slot `slot` (1-based) taken -> its id; nil, why.
function L.tactic_pick(d, slot, i)
  local offer = L.tactic_candidates(d, slot)
  local t = offer[i + 1]
  if not t then
    return nil, string.format("tactic slot %d: candidate %d of %d", slot, i, #offer)
  end
  d.tactics[slot] = t.id
  d.tactic_offers[slot] = nil
  return t.id
end

-- The loadout as a stored squad keeps it.
function L.doc(d)
  local tactics = {}
  for slot = 1, TACTICS.count do
    tactics[slot] = d.tactics and d.tactics[slot] or 0
  end
  return { kit = d.kit or 0, tactics = tactics }
end

-- The stored loadout back on draft `d` (an older squad has none: the team's own kit and tactics).
function L.from_doc(d, doc)
  if type(doc) ~= "table" then
    return d
  end
  local kit = u32(tonumber(doc.kit) or 0)
  d.kit = kit ~= 0 and kit or nil
  local known = by_id()
  for slot, id in ipairs(type(doc.tactics) == "table" and doc.tactics or {}) do
    id = u32(tonumber(id) or 0)
    if slot <= TACTICS.count and id ~= 0 and known[id] then
      d.tactics[slot] = id
    end
  end
  return d
end

-- The party block the match's team setups hang on, for the hook (it may move between game sessions).
local function publish_party()
  local party = VRFW.game.global(PARTY_GLOBAL)
  party = type(party) == "number" and party or 0
  pcall(VRFW.state.set, PARTY_KEY, party)
  return party ~= 0
end

-- The draft's kit and tactics into the native tables the match reads (no draft: the team's own again).
function L.publish(r)
  local team, d = r.pool.team, r.draft
  local kit = d and d.kit or nil
  local count, any = tactic_count(), false
  if d then
    for slot = 1, count do
      any = any or d.tactics[slot] ~= nil
    end
  end
  local ok = pcall(VRFW.native.table_set, KIT_TABLE, team, kit)
  for slot = 0, ENGINE_SLOTS - 1 do
    local id = any and (slot < count and d.tactics[slot + 1] or 0) or nil
    ok = pcall(VRFW.native.table_set, TACTIC_TABLE, { team, slot }, id) and ok
  end
  if not ok then
    warn("loadout: the native tables were not written: the match plays the team's own kit and tactics")
  elseif (kit or any) and not publish_party() then
    warn("loadout: no party block yet: written again before the match")
  end
  return ok
end

VRFW.on("match:start_request", function()
  local r = Shared.RT
  if r and r.draft and (r.draft.kit or next(r.draft.tactics) ~= nil) then
    publish_party()
  end
  return nil
end)

-- -> ok, kit uniform (0 = the team's own), tactic slots, the tactic of each slot (0 = none)
function VictoryRoadDeluxe.BattleBayDraftLoadout()
  local r = Shared.with()
  if not r then
    return false
  end
  local d = r.draft
  local count = tactic_count()
  local out = { true, d and d.kit or 0, count }
  for slot = 1, count do
    out[#out + 1] = d and d.tactics[slot] or 0
  end
  return table.unpack(out)
end

-- (start) -> ok, kits, (item, uniform) of up to KIT_PAGE kits from `start`: every kit item of the game (the screen keeps
-- the ones the player owns).
function VictoryRoadDeluxe.BattleBayDraftKits(start)
  start = math.max(0, Shared.int(start, 0))
  local ok, kits = pcall(VRFW.kits.items)
  if not ok then
    warn("kits: " .. tostring(kits))
    return false
  end
  local out = { true, #kits }
  for i = start + 1, math.min(#kits, start + KIT_PAGE) do
    out[#out + 1] = kits[i].item
    out[#out + 1] = kits[i].uniform
  end
  return table.unpack(out)
end

-- A draft the loadout may change: one being picked or complete.
local function open_draft()
  local r = Shared.with()
  if not r or not r.draft or not Shared.is_open(r) then
    return nil
  end
  return r
end

-- (uniform, 0 = the team's own) -> ok: the kit the drafted team wears
function VictoryRoadDeluxe.BattleBayDraftSetKit(uniform)
  local r = open_draft()
  if not r then
    return false
  end
  uniform = u32(tonumber(uniform) or 0)
  r.draft.kit = uniform ~= 0 and uniform or nil
  info("kit " .. (r.draft.kit and VRFW.ids.hex_text(uniform) or "of the team"))
  return L.publish(r)
end

-- (tactic slot, 0-based) -> ok, slot, n, (id, rarity) x n: the slot's offer (kept until picked); only once every
-- player is drafted
function VictoryRoadDeluxe.BattleBayDraftTacticCandidates(slot)
  slot = Shared.int(slot, -1)
  local r = open_draft()
  if not r or not Shared.done(r.draft) then
    return false
  end
  local list = L.tactic_candidates(r.draft, slot + 1)
  if #list == 0 then
    return false
  end
  local out = { true, slot, #list }
  for _, t in ipairs(list) do
    out[#out + 1] = t.id
    out[#out + 1] = t.rarity
  end
  return table.unpack(out)
end

-- (tactic slot, candidate) -> ok, tactic id, every tactic drafted
function VictoryRoadDeluxe.BattleBayDraftTacticPick(slot, i)
  slot, i = Shared.int(slot, -1), Shared.int(i, -1)
  local r = open_draft()
  if not r or not Shared.done(r.draft) then
    warn(string.format("tactic pick %d/%d refused: no complete draft", slot, i))
    return false
  end
  local id, why = L.tactic_pick(r.draft, slot + 1, i)
  if not id then
    warn(tostring(why))
    return false
  end
  info(string.format("tactic slot %d = %s", slot, VRFW.ids.hex_text(id)))
  L.publish(r)
  return true, id, L.tactics_done(r.draft)
end

Shared.loadout = L
return L
