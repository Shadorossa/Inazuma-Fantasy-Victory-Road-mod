-- vrfw: library = true
-- Awakenings that need an ideal miximax (`VictoryRoadDeluxe.Awakening.IdealMiximax` declarations, owner 2026-12-03):
-- only a card with at least one saved ideal fusion (the framework's `best_match`, or an overdrive) may hold one in its
-- Spirit or Mix slot; when the awakening starts in a match, one of the card's ideal fusions is picked at random and
-- published as the look hook below, and the player wears that fusion's look (the framework's miximax `dress`) until the
-- awakening ends. The awakening's own effects are the game's rows, unchanged.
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

--- (card) -> true when saved card `card` has at least one ideal fusion.
function Ideal.Fits(card) return #Ideal.Fusions(card) > 0 end

-- actor handle -> { aura, fusion } while such an awakening runs
local RUNNING = {}

-- dress match player `hdl` in fusion `f`'s look, or (f nil) back in his own look
local function dress(hdl, f)
  local ok, done = pcall(VRFW.miximax.call, { op = "dress", hdl = hdl, on = f ~= nil,
    base_chara = f and u32(f.base_chara or 0) or 0, partner_chara = f and u32(f.partner_chara or 0) or 0 })
  if not (ok and done) then warn(string.format("match: actor %s: look change %s refused", hex(hdl), f and "to the miximax" or "back")) end
end

--- (actor handle) -> the fusion picked for that actor's running awakening, and the awakening's aura id; nil when none.
function Ideal.Running(actor)
  local r = RUNNING[u32(actor or 0)]
  if not r then return nil end
  return r.fusion, r.aura
end

local function on_start(ev)
  local a, aura = ev and ev.actor, u32(ev and ev.skill or 0)
  if not (a and a.handle and Ideal.Needs(aura)) then return end
  local list = Ideal.Fusions(a.chara)
  if #list == 0 then
    warn(string.format("match: actor %s: awakening %s started without an ideal miximax (no look picked)", hex(a.handle), hex(aura)))
    return
  end
  local f = list[VRFW.random.below(#list) + 1]
  RUNNING[u32(a.handle)] = { aura = aura, fusion = f }
  info(string.format("match: actor %s: awakening %s takes the miximax of partner %s (%d ideal)", hex(a.handle), hex(aura),
    hex(f.partner_hdl), #list))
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
