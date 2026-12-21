-- vrfw: library = true
-- Partner locks: the partner's set a Mix slot pair (miximax, change mode) was made with stays in the player bank and
-- wears its system's badge; placing him from the bank into a team with that set is refused, with any other set of his
-- it is not (owner 2026-12-02). A pair belongs to a set on both sides, never to the player himself (owner 2026-12-15):
-- one player may be the partner of several bases at once, each time with another set, and the base's pair is the one
-- of the set that holds it. Systems: [VictoryRoadDeluxe.PartnerLock.<system>].
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
local Lock = {}
VictoryRoadDeluxe.PartnerLock = Lock

local Id = VRFW.ids
local u32, hex = Id.unsigned, Id.hex_text
local info = VRFW.logger("partner lock")

-- Team sets below this number are match teams; the player bank starts at this set.
local BANK_SET = 16
-- the second value the place check answers for a refused partner (any non-zero code refuses)
local PLACE_REFUSED = 77
local UNSET_LOCK_ORDER = 100

local function id_of(name) return Id.parse(name, { hash_names = true }) or 0 end

local function text_of(key)
  if type(key) ~= "string" or key == "" then return "" end
  local ok, s = pcall(VRFW.text, key)
  return ok and type(s) == "string" and s or ""
end

local function read_systems()
  local out = {}
  for system, s in pairs(VictoryRoadDeluxe.Pairing.Tables("PartnerLock")) do
    out[system] = {
      system = system, mod = s.from, off = s.off == true, order = tonumber(s.order) or UNSET_LOCK_ORDER,
      carrier = type(s.carrier) == "string" and s.carrier or nil,
      sprite = id_of(s.badge_sprite), text_key = s.badge_text and tostring(s.badge_text) or nil, text_id = id_of(s.badge_text),
      status = id_of(s.status_badge), status_team = id_of(s.status_badge_in_team), status_aura_type = s.status_aura_type and VRFW.aura_type(s.status_aura_type),
      per_set = s.pairs_per_set == true,
      notice = id_of(s.lock_notice),
      revoke = id_of(s.revoke), revoke_button = id_of(s.revoke_button), notice_panel = s.notice_pair_panel == true,
    }
  end
  return out
end

local SYSTEMS = nil
local function systems()
  if SYSTEMS then return SYSTEMS end
  SYSTEMS = VRFW.derived("partner_lock_systems", nil, read_systems)
  for system, e in pairs(SYSTEMS) do
    info(string.format("system %s (%s): %s, carrier %s, order %d", system, e.mod, e.off and "off" or "on", tostring(e.carrier), e.order))
  end
  return SYSTEMS
end

local function system_of(name)
  local s = systems()[name]
  if s then return s end
  s = { system = name, mod = "?", off = false, order = UNSET_LOCK_ORDER, sprite = 0, text_id = 0, status = 0, status_team = 0, notice = 0,
    revoke = 0, revoke_button = 0, notice_panel = false }
  SYSTEMS[name] = s
  info(string.format("system %s: pairs without a [VictoryRoadDeluxe.PartnerLock.%s] declaration: locked, no badge", name, name))
  return s
end

-- system -> { { partner, set, base, base_set }, ... }: the stored pairs of each system, set by its store (`set`: the
-- partner's set the pair locks, `base_set`: the base's set that holds it, build slots of their cards; 0 = his own card,
-- only for a system whose pairs name no set: the change mode)
local PAIRS = {}
-- system -> the pairs last handed over, as text (only a change is written to the log)
local SIGNATURES = {}
-- "card\31build text" -> the Mix move of that build (the codec read once per text); emptied at every load
local MIX_OF_TEXT = {}

-- The Mix move of build `set` of card `card`: the set he plays now is read off him (his Mix slot is that set's until the
-- screen that edits it writes it back), any other from the build text the team loadout keeps. nil when not readable.
local function set_mix(card, set, save_slot)
  local okw, worn = pcall(VRFW.call_export, "VRFW", "TeamLoadout.Wears", card)
  if okw and tonumber(worn) == set then
    return VictoryRoadDeluxe.SpiritSlots.MixGet(card, save_slot)
  end
  local ok, text = pcall(VRFW.call_export, "VRFW", "TeamLoadout.BuildGet", card, set)
  if not ok or type(text) ~= "string" then return nil end
  local key = tostring(card) .. "\31" .. text
  local mix = MIX_OF_TEXT[key]
  if mix == nil then
    local okm, m = pcall(VRFW.call_script, "VictoryRoadDeluxe.PlayerSets.Mix", text, card)
    mix = okm and u32(m) or 0
    MIX_OF_TEXT[key] = mix
  end
  return mix
end

--- True while the pair of base card `base` holds: the Mix slot of his set `base_set` (the set that holds the pair; nil
--- or 0 = what he wears now, for a system whose pairs name no set) holds the carrier of `system` in save slot
--- `save_slot` (the active one when nil). A system without a carrier always holds its pairs.
function Lock.Held(system, base, base_set, save_slot)
  local s = system_of(tostring(system or ""))
  if not s.carrier then return true end
  base, base_set = u32(base), math.max(0, math.floor(tonumber(base_set) or 0))
  local mix
  if base_set > 0 then
    mix = set_mix(base, base_set, save_slot)
  else
    mix = VictoryRoadDeluxe.SpiritSlots.MixGet(base, save_slot)
  end
  return mix ~= nil and mix ~= 0 and mix == id_of((s.carrier:gsub("{k}", "0")))
end

-- partner card -> { [set] = { base, base_set, s } } of every held pair (the lowest order wins when one set is in two
-- systems)
local function locked()
  local out = {}
  for name, rows in pairs(PAIRS) do
    local s = system_of(name)
    if not s.off then
      for _, r in ipairs(rows) do
        local sets = out[r.partner] or {}
        local cur = sets[r.set]
        if (not cur or s.order < cur.s.order or (s.order == cur.s.order and s.system < cur.s.system)) and Lock.Held(name, r.base, r.base_set) then
          sets[r.set] = { base = r.base, base_set = r.base_set, s = s }
          out[r.partner] = sets
        end
      end
    end
  end
  return out
end

--- The stored pairs of `system` ({ { partner, base, set, base_set }, ... }; `set` = the partner's set the pair was made
--- with and `base_set` the base's set that holds it, build slots of their cards, 0 or nil = his own card): the store of
--- each system calls it after every change.
function Lock.Set(system, list)
  system = tostring(system or "")
  if system == "" then return false end
  local rows, keys = {}, {}
  for _, p in ipairs(type(list) == "table" and list or {}) do
    local partner, base = u32(p.partner or p[1]), u32(p.base or p[2])
    local set = math.max(0, math.floor(tonumber(p.set or p[3]) or 0))
    local base_set = math.max(0, math.floor(tonumber(p.base_set or p[4]) or 0))
    if partner ~= 0 and partner ~= base then
      rows[#rows + 1] = { partner = partner, set = set, base = base, base_set = base_set }
      keys[#keys + 1] = string.format("%d:%d:%d:%d", partner, set, base, base_set)
    end
  end
  table.sort(keys)
  local signature = table.concat(keys, ",")
  -- the stores hand their pairs again at every load and match state: only a change is written to the log
  local same = SIGNATURES[system] == signature
  PAIRS[system], SIGNATURES[system] = rows, signature
  if not same then info(string.format("system %s: %d partner set(s) kept in the bank", system, #rows)) end
  return true
end

--- The base, system and base's set of the pair that locks set `set` of card `card` (a build slot of his card; 0 = his
--- own card, locked only by a system whose pairs name no set), or nil when that set is free.
function Lock.Of(card, set)
  local sets = locked()[u32(card)]
  local e = sets and sets[math.max(0, math.floor(tonumber(set) or 0))]
  if e then return e.base, e.s, e.base_set end
  return nil
end

--- (card, set) -> base (0 = free), the text id of its system's lock notice (the sentence a press on the locked set card
--- shows), the text id of the notice's second button that undoes the pair and the command that undoes it (base,
--- base set) -> ok (0, 0 = the system declares none: the notice has one button), true when the notice shows the pair
--- panel (both cards), and the base's set that holds the pair.
function Lock.Notice(card, set)
  local base, s, base_set = Lock.Of(card, set)
  if not base then return 0, 0, 0, 0, false, 0 end
  local revoke = (s.revoke ~= 0 and s.revoke_button ~= 0) and s.revoke or 0
  return base, s.notice, revoke ~= 0 and s.revoke_button or 0, revoke, s.notice_panel, base_set
end

--- () -> { { card, base, sprite, textId, text, set, base_set, status, status_team }, ... } of every locked partner set;
--- `set` is the partner's set the pair locks (a build slot of his card): the bank draws the lock plate and the system's
--- status badge (`status`, its in-team form `status_team`, 0 = none) on that set's card only.
function Lock.List()
  local out, texts = {}, {}
  for card, sets in pairs(locked()) do
    for set, e in pairs(sets) do
      local key = e.s.text_key or ""
      if texts[key] == nil then texts[key] = text_of(key) end
      out[#out + 1] = { card, e.base, e.s.sprite, e.s.text_id, texts[key], set, e.base_set,
        e.s.status, e.s.status_team }
    end
  end
  return out
end

--- (card[, move]) -> the status badge of the system move `move` belongs to and its in-team form (0, 0 = none): a set card
--- names the move on its own Mix slot. Without `move` the badge of the player's card (the move on his Mix slot now).
--- Never the one of a system whose pairs belong to sets (pairs_per_set: the miximax): a set is a miximax set only when
--- a pair locks it or it is a miximax build (SystemBadge), not for a miximax move on its Mix slot (owner 2026-12-20).
function Lock.MixBadge(card, move)
  if move == nil then move = VictoryRoadDeluxe.SpiritSlots.MixGet(u32(card)) end
  move = u32(move)
  if move == 0 then return 0, 0 end
  local ok, aura_type = pcall(VRFW.extra_slot.aura_type, move)
  if not ok or aura_type == nil then return 0, 0 end
  for _, s in pairs(systems()) do
    if not s.off and s.status_aura_type == aura_type then
      if s.per_set then return 0, 0 end
      return s.status, s.status_team
    end
  end
  return 0, 0
end

--- (system) -> the status badge of pairing system `system` ("miximax", "change": the kind of a miximax / change build)
--- and its in-team form (0, 0 = none or the system is off): the badge of a set that is such a build.
function Lock.SystemBadge(system)
  local s = systems()[tostring(system or "")]
  if not s or s.off then return 0, 0 end
  return s.status, s.status_team
end

-- The set the menus named for the next placement of `card` (the framework's VRFW.placing_set, which lives in its team
-- loadout script, reached through its export); 0 = none named, his own card.
local function placing_set(card)
  local ok, set = pcall(VRFW.call_export, "VRFW", "TeamLoadout.PlacingSet", u32(card))
  if not ok then
    info(string.format("place check %s: the set named for the placement is not readable (%s): his own card", hex(card), tostring(set)))
    return 0
  end
  return tonumber(set) or 0
end

-- the pair that refuses a move of `card` from the bank into team set `to_set`, or nil: only a placement with a locked
-- set (the set the bank names for it; none named = his own card)
local function refused(card, to_set, from_set)
  to_set, from_set = tonumber(to_set) or -1, tonumber(from_set) or -1
  if to_set < 0 or to_set >= BANK_SET or from_set < BANK_SET then return nil end
  local base, s = Lock.Of(card, placing_set(card))
  if not base then return nil end
  return base, s
end

--- The retail place check (hdl, toSet, pos, fromSet): a locked partner is refused.
function Lock.PlaceCheck(hdl, to_set, pos, from_set)
  local base, s = refused(hdl, to_set, from_set)
  if not base then return false end
  info(string.format("place check %s: bank -> team set %s REFUSED: %s partner of %s", hex(hdl), tostring(to_set), s.system, hex(base)))
  return true, false, PLACE_REFUSED
end

--- The retail move (toSet, pos, fromSet, hdl): a locked partner is not moved.
function Lock.MoveChara(to_set, pos, from_set, hdl)
  local base, s = refused(hdl, to_set, from_set)
  if not base then return false end
  info(string.format("place %s: bank -> team set %s REFUSED: %s partner of %s", hex(hdl), tostring(to_set), s.system, hex(base)))
  return true, false
end

-- the stores hand their pairs again at their next slot load; a reset that keeps the game (ev.game_kept = 1) has none
-- after it, and the same pairs come back with the game: they stay
VRFW.on("game:reset", function(ev)
  if ev ~= nil and ev.game_kept == 1 then return end
  PAIRS, SIGNATURES, SYSTEMS, MIX_OF_TEXT = {}, {}, nil, {}
end)

-- the build texts of another save are other texts
VRFW.on("save:slot_load", function()
  MIX_OF_TEXT = {}
end)
