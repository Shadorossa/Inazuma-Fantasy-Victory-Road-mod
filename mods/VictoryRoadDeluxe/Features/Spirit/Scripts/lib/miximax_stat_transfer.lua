-- The miximax stat transfer: the share of the partner's stats the fused base gains, by the partner's position, element
-- and gender ([VictoryRoadDeluxe.StatTransfer] of the `VictoryRoadDeluxe.Character.StatTransfer` declarations).
local M = {}

local STAT = { kick = 0, control = 1, technique = 2, pressure = 3, physical = 4, intelligence = 5, agility = 6, speed = 7, luck = 8 }
M.PE = 9
STAT.stamina = M.PE
M.STAT_COUNT = 9
M.LUCK = 8

local Id = VRFW.ids
local u32 = Id.unsigned

local MOD_ID = VRFW.mod
local STAT_TRANSFER_TYPE = "VictoryRoadDeluxe.Character.StatTransfer"
-- the training script's reader of a saved player's own stats, his equipment left out (Features/Training/Scripts/training.lua; another script VM, so it
-- is reached through VRFW.call_script)
local OWN_STATS = "VictoryRoadDeluxe.Training.OwnStats"
-- the text of one build of a card in the framework's team loadout store, and the training split the player sets' codec
-- reads from it (Features/PlayerSets/Scripts/player_sets.lua)
local BUILD_GET = "TeamLoadout.BuildGet"
local BUILD_TRAINING = "VictoryRoadDeluxe.PlayerSets.Training"
local SHARES = { "favoured", "ideal_favoured", "other", "ideal_other" }
local info, warn = VRFW.logger("miximax stat transfer")

local RULES = nil
local OWNED = nil
local NO_STATS_LOGGED = false

--- True unless another active mod gives the miximax stats itself (a `kind = "miximax"` transform with `stats.mode = "custom"`).
function M.Owned()
  if OWNED == nil then
    OWNED = true
    local ok, decl = pcall(VRFW.files.declarations, VictoryRoadDeluxe.SpiritSlots.TRANSFORM_TYPE)
    for _, f in ipairs(ok and type(decl) == "table" and decl or {}) do
      local d = type(f) == "table" and f.data or nil
      if tostring(f.mod or "") ~= MOD_ID and type(d) == "table" and type(d.add) == "table" then
        for _, t in ipairs(d.add) do
          if type(t) == "table" and t.kind == "miximax" and type(t.stats) == "table" and t.stats.mode == "custom" then
            OWNED = false
            info(string.format("%s gives the miximax stats (handler %s): this mod's rule is off",
              tostring(f.mod), tostring(t.stats.handler)))
          end
        end
      end
    end
  end
  return OWNED
end

--- The shares and the favoured lists; a share no declaration gives is 0 (logged once).
function M.Rules()
  if RULES then return RULES end
  local r = { by = {}, pe_resource = nil }
  local ok, decl = pcall(VRFW.files.declarations, STAT_TRANSFER_TYPE)
  for _, f in ipairs(ok and type(decl) == "table" and decl or {}) do
    local d = type(f) == "table" and f.data or nil
    local p = type(d) == "table" and type(d.VictoryRoadDeluxe) == "table" and d.VictoryRoadDeluxe.StatTransfer or nil
    if type(p) == "table" then
      for _, k in ipairs(SHARES) do
        if tonumber(p[k]) then r[k] = tonumber(p[k]) end
      end
      if type(p.stamina_resource) == "string" then r.pe_resource = p.stamina_resource ~= "" and p.stamina_resource or nil end
      for k, list in pairs(type(p.favoured_by) == "table" and p.favoured_by or {}) do
        local v = {}
        for _, n in ipairs(type(list) == "table" and list or {}) do
          if STAT[n] then v[#v + 1] = STAT[n] end
        end
        r.by[k] = v
      end
    end
  end
  for _, k in ipairs(SHARES) do
    if not r[k] then
      warn(string.format("no %s declaration gives `%s`: that share is 0", STAT_TRANSFER_TYPE, k))
      r[k] = 0
    end
  end
  RULES = r
  return r
end

function M.Favoured(position, element, gender)
  local r, favoured = M.Rules(), {}
  local function add(k)
    for _, i in ipairs(r.by[k] or {}) do favoured[i] = true end
  end
  add(({ [1] = "gk", [2] = "fw", [3] = "mf", [4] = "df" })[tonumber(position) or 0] or "")
  add(({ [1] = "wind", [2] = "forest", [3] = "fire", [4] = "mountain" })[tonumber(element) or 0] or "")
  add(({ [1] = "male", [2] = "female" })[tonumber(gender) or 0] or "")
  for _, i in ipairs(r.by.never or {}) do favoured[i] = nil end
  return favoured
end

-- The training split of build `set` of card `hdl` ("" = untrained), or nil and the reason. The empty build (a set made
-- with the bank's «+») is untrained: worn, it puts him on his card's defaults (card_builds B.vanilla). Until 2026-12-14
-- it read as no build: the pair panel of a new set showed no stats and the pair gave none (owner).
local function set_training(hdl, set)
  local okg, text = pcall(VRFW.call_export, "VRFW", BUILD_GET, hdl, set)
  if not okg then return nil, "team loadout store not reachable: " .. tostring(text) end
  if type(text) ~= "string" then return nil, string.format("partner set %d is not in the store", set) end
  if text == "" then return "" end
  local okt, split = pcall(VRFW.call_script, BUILD_TRAINING, text, hdl)
  if not okt or type(split) ~= "string" then return nil, string.format("partner set %d holds no build of his", set) end
  return split
end

--- The partner's 9 stats ({ [0] … [8] }) with the training of his set `set` the pair locks (0 = what he wears now: his own
--- card), read at every call so they follow his training; nil and the reason when the training script is missing or he
--- can not be read.
function M.PartnerStats(hdl, set)
  if hdl == 0 then return nil, "no partner handle" end
  set = math.max(0, math.floor(tonumber(set) or 0))
  local split = nil
  if set > 0 then
    local why
    split, why = set_training(hdl, set)
    if not split then return nil, why end
  end
  local ok, shown, why = pcall(VRFW.call_script, OWN_STATS, hdl, split)
  if not ok then
    if not NO_STATS_LOGGED then
      NO_STATS_LOGGED = true
      warn(string.format("%s is not reachable (%s): a miximax gives no stats", OWN_STATS, tostring(shown)))
    end
    return nil, "training script not reachable"
  end
  if type(shown) ~= "table" then return nil, "partner not readable: " .. tostring(why) end
  local out = {}
  for i = 0, M.STAT_COUNT - 1 do
    local v = tonumber(shown[i])
    if v == nil or v < 0 then return nil, string.format("partner stat %d is %s", i, tostring(shown[i])) end
    out[i] = v
  end
  return out
end

function M.Kind(record)
  if u32(record.overdrive) ~= 0 then return 2 end
  if record.f.best_match == true then return 1 end
  return 0
end

--- The favoured mask and the gains (index 1 = stat 0) of fusion record `record`; nil and the reason when the partner's
--- stats can not be read.
function M.Gains(record)
  local f, r = record.f, M.Rules()
  local ideal = M.Kind(record) ~= 0
  local favoured = M.Favoured(f.partner_position, f.partner_element, f.partner_gender)
  local favoured_share = ideal and r.ideal_favoured or r.favoured
  local other_share = ideal and r.ideal_other or r.other
  local stats, why = M.PartnerStats(u32(f.partner_hdl), f.partner_set)
  if not stats then return nil, why end
  local mask, gains = 0, {}
  for i = 0, M.STAT_COUNT - 1 do
    if favoured[i] then mask = bit32.bor(mask, bit32.lshift(1, i)) end
    gains[i + 1] = math.floor(math.max(stats[i] or 0, 0) * (favoured[i] and favoured_share or other_share))
  end
  return mask, gains
end

-- The full PE bar of card `card` held by saved player `hdl` at his level, as his plates show it (the card's bar when
-- he has no saved record); nil when the resource gives none.
local function pe_max(key, card, hdl)
  local okr, rec = pcall(VRFW.character.record, hdl)
  local level = okr and type(rec) == "table" and tonumber(rec.level) or nil
  local ok, pe = pcall(VRFW.resource.max, key, card, level)
  pe = ok and tonumber(pe) or nil
  return (pe and pe > 0) and pe or nil
end

--- The max PE the pair adds (the partner's bar at his level times his share) and whether PE is favoured; nil when none.
function M.PeGain(record)
  local r = M.Rules()
  if not r.pe_resource or type(VRFW.resource) ~= "table" or type(VRFW.resource.max) ~= "function" then return nil end
  local f = record.f
  local card = u32(f.partner_param)
  if card == 0 then return nil end
  local pe = pe_max(r.pe_resource, card, u32(f.partner_hdl))
  if not pe then return nil end
  local ideal = M.Kind(record) ~= 0
  local favoured = M.Favoured(f.partner_position, f.partner_element, f.partner_gender)[M.PE] == true
  local share = favoured and (ideal and r.ideal_favoured or r.favoured) or (ideal and r.ideal_other or r.other)
  return math.floor(pe * share), favoured
end

--- The base's own max PE at his level (his plates' bar), 0 when none.
function M.PeBase(record)
  local r = M.Rules()
  if not r.pe_resource or type(VRFW.resource) ~= "table" or type(VRFW.resource.max) ~= "function" then return 0 end
  local card = u32(record.f.base_param)
  if card == 0 then return 0 end
  local pe = pe_max(r.pe_resource, card, u32(record.f.base_hdl))
  return pe and math.floor(pe) or 0
end

-- The owner check and the shares come from the mods' files only: they are read while the script loads, never in a slot
-- load on the game thread, and kept while the game runs (the files do not change).
pcall(M.Owned)
pcall(M.Rules)

return M
