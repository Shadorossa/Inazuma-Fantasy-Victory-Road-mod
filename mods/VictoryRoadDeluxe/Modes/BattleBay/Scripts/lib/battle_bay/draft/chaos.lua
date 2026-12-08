-- The Draft's «Chaos mode» beyond the moves ([config.draft.chaos], owner 2026-12-08: «caos total»): each drafted player
-- plays the matches of his draft with an element and a spirit drawn from the draft's seed (the same draw after a
-- reload). Applied per match only, through VRFW.match.member and the plates slot's set_move: no card, save or other
-- team changes.
local Shared = require "lib/battle_bay/draft/context"
local u32, hex = VRFW.ids.unsigned, VRFW.ids.hex_text
local floor = math.floor
local info = Shared.info
local warn = Shared.warn

-- The per-match state key that names the side whose team the match built from the Draft tile's team (Match.BuildTeam).
local SIDE_KEY = "VictoryRoadDeluxe.battle_bay_draft.chaos_side"

-- The texts of list `list` (a config array), in its order.
local function texts(list)
  local out = {}
  for _, v in ipairs(type(list) == "table" and list or {}) do
    out[#out + 1] = tostring(v)
  end
  return out
end

local function read_rule()
  local types = {}
  for _, t in ipairs(VRFW.config("draft.chaos.spirit_types", {})) do
    if tonumber(t) then types[floor(tonumber(t))] = true end
  end
  return {
    random_name = VRFW.config("draft.chaos.random_name", ""),
    elements = texts(VRFW.config("draft.chaos.elements", {})),
    spirit_types = types,
    spirit_slot = VRFW.config("draft.chaos.spirit_slot", ""),
  }
end

local RULE = read_rule()

local SPIRITS = nil   -- the aura command ids a player may get, table order

-- The aura commands of the types `spirit_types` whose skill row is not locked, read once.
local function spirits()
  if SPIRITS then
    return SPIRITS
  end
  SPIRITS = {}
  if not VRFW.auras.load() then
    warn("chaos: no aura table: no spirit is drawn")
    return SPIRITS
  end
  local rows, at = VRFW.move_kinds.rows({ "skill_id", "is_disable_playable_until_next_patch" })
  local open = {}
  for _, r in ipairs(rows or {}) do
    if (tonumber(r[at.is_disable_playable_until_next_patch]) or 0) == 0 then
      open[u32(r[at.skill_id] or 0)] = true
    end
  end
  for _, id in ipairs(VRFW.auras.ids()) do
    local row = VRFW.auras.row(id)
    if row and RULE.spirit_types[row.type] and open[id] then
      SPIRITS[#SPIRITS + 1] = id
    end
  end
  info(string.format("chaos: %d spirits to draw", #SPIRITS))
  return SPIRITS
end

-- One entry of `list` drawn by `rng`; nil when the list is empty.
local function one_of(rng, list)
  if #list == 0 then
    return nil
  end
  return list[floor(rng:below(#list)) + 1]
end

-- The traits of drafted card `card` in draft moves `m`: { element, spirit }, drawn once from the draft's seed and kept.
local function traits_of(m, card)
  m.traits = m.traits or {}
  local t = m.traits[card]
  if t then
    return t
  end
  local rng = VRFW.random(RULE.random_name, { m.seed, card })
  t = {
    element = one_of(rng, RULE.elements),
    spirit = one_of(rng, spirits()),
  }
  m.traits[card] = t
  return t
end

-- The draft moves of the running chaos draft and the card of actor `actor` (a match event's actor table); nil when the
-- actor is no player of the Draft team in a chaos draft's match.
local function chaos_player(actor)
  if type(actor) ~= "table" or VRFW.online_play() then
    return nil
  end
  local side = VRFW.match.state(SIDE_KEY)
  if side == nil or actor.team ~= side then
    return nil
  end
  local r = Shared.RT
  local m = r and r.draft and r.draft.moves
  local card = u32(actor.card or 0)
  if not (m and m.chaos and card ~= 0 and r.pool.by[card]) then
    return nil
  end
  return m, card
end

-- Player `actor` plays this match with his drawn element (again after a transformation: the new form's unit gets it).
local function apply_element(actor, t)
  local ok, why = VRFW.match.member.set(actor.handle, { element = t.element })
  if not ok then
    warn(string.format("chaos: player %s keeps his own element: %s", hex(u32(actor.handle)), tostring(why)))
  end
end

-- The match built a side's team: the Draft tile's team in a chaos draft marks its side for the handlers below.
VRFW.on("hook:VictoryRoadDeluxe.BattleBayDraftLoadout", function(ev)
  local side, request = ev.args and ev.args[1], ev.args and ev.args[2]
  if type(side) ~= "number" or type(request) ~= "number" or not VRFW.memory.is_pointer(request) then
    return nil
  end
  side = floor(side) % 256
  local team = u32(VRFW.memory.read("u32", request) or 0)
  local r = Shared.RT
  local chaos = r and r.draft and r.draft.moves and r.draft.moves.chaos
  if team == Shared.TEAM and team ~= 0 and chaos then
    VRFW.match.set_state(SIDE_KEY, side)
    spirits()
    info("chaos: the Draft team plays on side " .. side)
  elseif VRFW.match.state(SIDE_KEY) == side then
    VRFW.match.set_state(SIDE_KEY, nil)
  end
  return nil
end)

-- Once per player at the match load: his drawn element and spirit.
if RULE.spirit_slot ~= "" then
  VRFW.on("match:extra_slot:" .. RULE.spirit_slot .. ":player", function(ev)
    local m, card = chaos_player(ev and ev.actor)
    if not m then
      return nil
    end
    local t = traits_of(m, card)
    apply_element(ev.actor, t)
    if t.spirit then
      local ok, why = pcall(VRFW.extra_slot.set_move, RULE.spirit_slot, u32(ev.actor.handle), t.spirit, "aura")
      if not ok or why == false then
        warn(string.format("chaos: player %s keeps his own spirit: %s", hex(card), tostring(why)))
      end
    end
    info(string.format("chaos: %s plays %s, spirit %s", hex(card), tostring(t.element),
      t.spirit and hex(t.spirit) or "his own"))
    return nil
  end)
else
  warn("chaos: [config.draft.chaos] spirit_slot is empty: no chaos traits in the matches")
end

-- A transformation built a new unit for the form: it gets the drawn element too.
VRFW.on("match:transform", function(ev)
  local m, card = chaos_player(ev and ev.actor)
  if m then
    apply_element(ev.actor, traits_of(m, card))
  end
  return nil
end)
