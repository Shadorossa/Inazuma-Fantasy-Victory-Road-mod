-- vrfw: library = true
-- Awakenings that need an ideal miximax (`VictoryRoadDeluxe.Awakening.IdealMiximax` declarations, owner 2026-12-03,
-- widened 2026-12-28 to «anyone with a miximax of his own»): only a player with a miximax of his own (a pair of the
-- framework's miximax pool with a model made for the two: the game's and every mod's, op `ideals`, read once) or a card
-- with a saved ideal fusion (`best_match`, or an overdrive) may hold one in its Spirit or Mix slot; when the awakening
-- starts in a match, one of them is picked at random and published as the look hook below, and the player wears its look
-- (the framework's miximax `dress`) until the awakening ends. The awakening's own effects are the game's rows, unchanged.
-- The «Habilidades» screen lists the same players (Ideal.People, through aura_users.lua): one source for both.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
local Ideal = {}
VictoryRoadDeluxe.IdealMiximax = Ideal

local Id = VRFW.ids
local u32, hex = Id.unsigned, Id.hex_text
local info, warn = VRFW.logger("ideal miximax")

local DECL_TYPE = "VictoryRoadDeluxe.Awakening.IdealMiximax"
local ENTRY = "IdealMiximax"
-- the match resource whose forms the awakenings are (the Furor rework: every awakening is a Furor form)
local RESOURCE = "VictoryRoadDeluxe.furor_gauge"
--- The signal fired when such an awakening starts or ends in a match: the hook the look change plugs into. It carries
--- (actor handle, aura id); `VictoryRoadDeluxe.IdealMiximax.Running(actor)` answers the fusion picked for that actor.
Ideal.SIGNAL = "VictoryRoadDeluxe.ideal_miximax_awakening"

-- the aura keys of every declaration's `auras` (read while the script loads)
local function read_keys()
  local out = {}
  local ok, files = pcall(VRFW.files.declarations, DECL_TYPE)
  for _, f in ipairs(ok and type(files) == "table" and files or {}) do
    local d = type(f.data) == "table" and type(f.data.VictoryRoadDeluxe) == "table" and f.data.VictoryRoadDeluxe[ENTRY] or nil
    for _, key in ipairs(type(d) == "table" and type(d.auras) == "table" and d.auras or {}) do out[#out + 1] = tostring(key) end
  end
  return out
end
local KEYS = read_keys()
-- aura id -> true, resolved from KEYS through the aura table on first use
local AURAS = nil

local function auras()
  if AURAS then return AURAS end
  if not VRFW.auras.load() then return {} end
  AURAS = {}
  for _, key in ipairs(KEYS) do
    local id = VRFW.auras.id(key)
    if id then AURAS[u32(id)] = true else warn(string.format("%s: aura %s is not in the aura table", DECL_TYPE, key)) end
  end
  return AURAS
end

--- (aura id) -> true when that awakening needs an ideal miximax.
function Ideal.Needs(id) return auras()[u32(id or 0)] == true end

-- the fusion store's fusions of the active save slot
local function fusions()
  local ok, s = pcall(VRFW.miximax.call, { op = "store" })
  local st = ok and type(s) == "table" and type(s[2]) == "table" and s[2] or nil
  return st and type(st.fusions) == "table" and st.fusions or {}
end

-- the saved card a card handle stands for (a match copy -> its saved owner)
local function saved(card)
  card = u32(card or 0)
  local ok, owner = pcall(VRFW.character.copy_owner, card)
  return ok and owner and u32(owner) ~= 0 and u32(owner) or card
end

--- (card) -> the card's saved ideal fusions (fusion records of the framework store, `best_match` or an overdrive).
function Ideal.Fusions(card)
  local base, out = saved(card), {}
  for _, f in ipairs(fusions()) do
    if u32(f.base_hdl) == base and (f.best_match == true or u32(f.overdrive or 0) ~= 0) then out[#out + 1] = f end
  end
  return out
end

-- true when a pair the game has made fits every version of its characters (the miximax pair rules, read once)
local ANY_VERSION = nil
local function any_version()
  if ANY_VERSION == nil then
    local Pairing = VictoryRoadDeluxe.Pairing
    local system = Pairing.SystemOfAuraType(VRFW.aura_type("miximax"))
    ANY_VERSION = system ~= nil and Pairing.Rules(system).premade_any_version == true
  end
  return ANY_VERSION
end

-- the key two versions of one player share
local function person_of(chara) return any_version() and VRFW.persons.of_character(chara) or chara end

local function add(map, key, row)
  map[key] = map[key] or {}
  table.insert(map[key], row)
end

-- the pool's ideal miximaxes, read once it answers: rows { base, person, partner, look, command } in its order, by base
-- character and by person
local POOL = nil
local function pool()
  if POOL then return POOL end
  local ok, rows = pcall(VRFW.miximax.call, { op = "ideals" })
  if not ok or type(rows) ~= "table" or #rows == 0 then return { rows = {}, by_base = {}, by_person = {} } end
  local p = { rows = rows, by_base = {}, by_person = {} }
  for _, r in ipairs(rows) do
    add(p.by_base, u32(r.base), r)
    add(p.by_person, person_of(u32(r.person)), r)
  end
  POOL = p
  return p
end

--- (character) -> his own miximaxes (rows of the pool): the ones of this very version of him, else (when a made pair fits
--- every version) the ones of his other versions.
function Ideal.Own(chara)
  local p = pool()
  chara = u32(chara or 0)
  return p.by_base[chara] or p.by_person[person_of(chara)] or {}
end

--- (character, character) -> true when a miximax made for one fits the other: the same player, any version of him.
function Ideal.SamePerson(a, b) return person_of(u32(a)) == person_of(u32(b)) end

--- Every player with a miximax of his own, one entry each in the pool's order: { chara = his character, looks = his rows }.
function Ideal.People()
  local p, out, done = pool(), {}, {}
  for _, r in ipairs(p.rows) do
    local chara = u32(r.person)
    local person = person_of(chara)
    if not done[person] then
      done[person] = true
      local looks, seen = {}, {}
      for _, row in ipairs(p.by_person[person]) do
        if not seen[u32(row.look)] then
          seen[u32(row.look)] = true
          looks[#looks + 1] = row
        end
      end
      out[#out + 1] = { chara = chara, looks = looks }
    end
  end
  return out
end

-- what card `card` can turn into, as { base_chara, partner_chara } each: his own miximaxes, then his saved ideal fusions
-- with another partner
local function choices(card)
  local out, partners = {}, {}
  local record = VictoryRoadDeluxe.Pairing.AnyCard(saved(card))
  for _, r in ipairs(record and Ideal.Own(record.chara) or {}) do
    out[#out + 1] = { base_chara = u32(r.base), partner_chara = u32(r.partner) }
    partners[u32(r.partner)] = true
  end
  for _, f in ipairs(Ideal.Fusions(card)) do
    if not partners[u32(f.partner_chara or 0)] then out[#out + 1] = f end
  end
  return out
end

--- (card) -> true when card `card` has a miximax of his own or a saved ideal fusion.
function Ideal.Fits(card) return #choices(card) > 0 end

-- actor handle -> { aura, fusion } while such an awakening runs
local RUNNING = {}

-- dress match player `hdl` in miximax `f`'s look, or (f nil) back in his own look
local function dress(hdl, f)
  local ok, done = pcall(VRFW.miximax.call, { op = "dress", hdl = hdl, on = f ~= nil,
    base_chara = f and u32(f.base_chara or 0) or 0, partner_chara = f and u32(f.partner_chara or 0) or 0 })
  if not (ok and done) then warn(string.format("match: actor %s: look change %s refused", hex(hdl), f and "to the miximax" or "back")) end
end

--- (actor handle) -> the miximax picked for that actor's running awakening ({ base_chara, partner_chara }), and the
--- awakening's aura id; nil when none.
function Ideal.Running(actor)
  local r = RUNNING[u32(actor or 0)]
  if not r then return nil end
  return r.fusion, r.aura
end

local function on_start(ev)
  local a, aura = ev and ev.actor, u32(ev and ev.skill or 0)
  if not (a and a.handle and Ideal.Needs(aura)) then return end
  local list = choices(VRFW.players.card_of(a.handle))
  if #list == 0 then
    warn(string.format("match: actor %s: awakening %s started without an ideal miximax (no look picked)", hex(a.handle), hex(aura)))
    return
  end
  local f = list[VRFW.random.below(#list, string.format("ideal_miximax.%08X", u32(a.handle))) + 1]
  RUNNING[u32(a.handle)] = { aura = aura, fusion = f }
  info(string.format("match: actor %s: awakening %s takes the miximax of partner %s (%d ideal)", hex(a.handle), hex(aura),
    hex(f.partner_chara), #list))
  dress(a.handle, f)
  pcall(VRFW.signal, Ideal.SIGNAL, a.handle, aura)
end

local function on_end(ev)
  local a = ev and ev.actor
  local r = a and a.handle and RUNNING[u32(a.handle)]
  if not r then return end
  RUNNING[u32(a.handle)] = nil
  dress(a.handle, nil)
  pcall(VRFW.signal, Ideal.SIGNAL, a.handle, r.aura)
end

local prefix = "match:resource:" .. RESOURCE .. ":"
VRFW.on(prefix .. "match_start", function() RUNNING = {} return nil end)
VRFW.on(prefix .. "form_start", function(ev) on_start(ev) return nil end)
for _, name in ipairs({ "form_end", "form_empty", "form_cancel" }) do
  VRFW.on(prefix .. name, function(ev) on_end(ev) return nil end)
end

return Ideal
