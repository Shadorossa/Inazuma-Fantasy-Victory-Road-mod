-- vrfw: library = true
-- Partner locks: the partner's set a Mix slot pair (miximax, change mode) was made with stays in the player bank and
-- wears its system's badge; placing him from the bank into a team with that set is refused, with any other set of his
-- it is not (owner 2026-12-02). Systems: [VictoryRoadDeluxe.PartnerLock.<system>].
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

-- system -> { [partner] = base }, set by each system's store
local PAIRS = {}
-- system -> { [partner] = the partner's set the pair locks (a build slot of his card; 0 = his own card) }
local PAIR_SETS = {}

--- True while base card `base`'s Mix slot holds the carrier of `system` in save slot `save_slot` (the active one when
--- nil; a system without a carrier always holds its pairs).
function Lock.Held(system, base, save_slot)
  local s = system_of(tostring(system or ""))
  if not s.carrier then return true end
  local mix = VictoryRoadDeluxe.SpiritSlots.MixGet(u32(base), save_slot)
  return mix ~= 0 and mix == id_of((s.carrier:gsub("{k}", "0")))
end

-- partner -> { base, system, set } of every held pair (the lowest order wins when a card is in two systems)
local function locked()
  local out = {}
  for name, map in pairs(PAIRS) do
    local s = system_of(name)
    if not s.off then
      for partner, base in pairs(map) do
        local cur = out[partner]
        if Lock.Held(name, base) and (not cur or s.order < cur.s.order or (s.order == cur.s.order and s.system < cur.s.system)) then
          out[partner] = { base = base, s = s, set = PAIR_SETS[name][partner] or 0 }
        end
      end
    end
  end
  return out
end

--- The stored pairs of `system` ({ { partner, base, set }, ... }; `set` = the partner's set the pair was made with, a
--- build slot of his card, 0 or nil = his own card): the store of each system calls it after every change.
function Lock.Set(system, list)
  system = tostring(system or "")
  if system == "" then return false end
  local map, sets, n = {}, {}, 0
  for _, p in ipairs(type(list) == "table" and list or {}) do
    local partner, base = u32(p.partner or p[1]), u32(p.base or p[2])
    if partner ~= 0 and partner ~= base then
      if not map[partner] then n = n + 1 end
      map[partner] = base
      sets[partner] = math.max(0, math.floor(tonumber(p.set or p[3]) or 0))
    end
  end
  -- the stores hand their pairs again at every load and match state: only a change is written to the log
  local before, before_sets, same = PAIRS[system], PAIR_SETS[system], true
  if before == nil then
    same = false
  else
    for partner, base in pairs(map) do
      if before[partner] ~= base or before_sets[partner] ~= sets[partner] then same = false break end
    end
    for partner in pairs(before) do
      if map[partner] == nil then same = false break end
    end
  end
  PAIRS[system], PAIR_SETS[system] = map, sets
  if not same then info(string.format("system %s: %d partner(s) kept in the bank", system, n)) end
  return true
end

--- The base, system and locked set (a build slot of his card, 0 = his own card) of the pair that locks card `card`, or
--- nil when it is free.
function Lock.Of(card)
  local e = locked()[u32(card)]
  if e then return e.base, e.s, e.set end
  return nil
end

--- (card) -> base (0 = free), badge sprite, badge text id, badge text.
function Lock.Get(card)
  local base, s = Lock.Of(card)
  if not base then return 0, 0, 0, "" end
  return base, s.sprite, s.text_id, text_of(s.text_key)
end

--- (card) -> base (0 = free), the text id of its system's lock notice (the sentence a press on the locked card shows),
--- the text id of the notice's second button that undoes the pair and the command that undoes it (base) -> ok (0, 0 =
--- the system declares none: the notice has one button), and true when the notice shows the pair panel (both cards).
function Lock.Notice(card)
  local base, s = Lock.Of(card)
  if not base then return 0, 0, 0, 0, false end
  local revoke = (s.revoke ~= 0 and s.revoke_button ~= 0) and s.revoke or 0
  return base, s.notice, revoke ~= 0 and s.revoke_button or 0, revoke, s.notice_panel
end

--- () -> { { card, base, sprite, textId, text, set }, ... } of every locked partner; `set` is the partner's set the pair
--- locks (a build slot of his card, 0 = his own card): the bank draws the lock plate on that set's card only.
function Lock.List()
  local out, texts = {}, {}
  for card, e in pairs(locked()) do
    local key = e.s.text_key or ""
    if texts[key] == nil then texts[key] = text_of(key) end
    out[#out + 1] = { card, e.base, e.s.sprite, e.s.text_id, texts[key], e.set }
  end
  return out
end

-- card -> { s, partner, base_card, partner_card }: both cards of every held pair
local function pair_uses()
  local best = {}
  local function put(card, s, partner, base_card, partner_card)
    local cur = best[card]
    if card ~= 0 and (not cur or s.order < cur.s.order or (s.order == cur.s.order and partner and not cur.partner)) then
      best[card] = { s = s, partner = partner, base_card = base_card, partner_card = partner_card }
    end
  end
  for name, map in pairs(PAIRS) do
    local s = system_of(name)
    if not s.off then
      for partner, base in pairs(map) do
        if Lock.Held(name, base) then
          put(partner, s, true, base, partner)
          put(base, s, false, base, partner)
        end
      end
    end
  end
  return best
end

--- () -> { { card, statusSprite, order, isPartner, system, statusSpriteInTeam }, ... } of every paired card.
function Lock.Uses()
  local out = {}
  for card, e in pairs(pair_uses()) do
    out[#out + 1] = { card, e.s.status, e.s.order, e.partner, e.s.system, e.s.status_team }
  end
  return out
end

--- (card) -> the status badge of the system its Mix slot move belongs to, and its in-team form (0, 0 = none).
function Lock.MixBadge(card)
  local move = VictoryRoadDeluxe.SpiritSlots.MixGet(u32(card))
  if move == 0 then return 0, 0 end
  local ok, aura_type = pcall(VRFW.extra_slot.aura_type, move)
  if not ok or aura_type == nil then return 0, 0 end
  for _, s in pairs(systems()) do
    if not s.off and s.status_aura_type == aura_type then return s.status, s.status_team end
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

-- the pair that refuses a move of `card` from the bank into team set `to_set`, or nil: only a placement with the
-- locked set (the set the bank names for it; none named = his own card)
local function refused(card, to_set, from_set)
  to_set, from_set = tonumber(to_set) or -1, tonumber(from_set) or -1
  if to_set < 0 or to_set >= BANK_SET or from_set < BANK_SET then return nil end
  local base, s, set = Lock.Of(card)
  if not base or placing_set(card) ~= set then return nil end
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
  PAIRS, PAIR_SETS, SYSTEMS = {}, {}, nil
end)
