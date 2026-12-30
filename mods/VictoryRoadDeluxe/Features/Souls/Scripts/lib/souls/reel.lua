-- The totem reel: the totem's own move draws one of its 6 slots (his own gameplay stream) at the move's command, and
-- the result lands later. The user's rolls are shown by the carousel screen (Menus/soul_reel): it opens when the first
-- cut-in after the command starts, or over play when the move resolves without one; the result lands when the carousel
-- reports its stop, at the latest when that cut-in ends. The rival team's rolls show on it too, marked with the rival
-- label ([config.totem_reel] show_rival), and land the same way.

local M = {}

local State = require "lib/souls/state"
local Effects = require "lib/souls/effects"

local info, warn = VRFW.logger("totems")
local hex = VRFW.ids.hex_text
local Auras = VRFW.auras

-- The rule flags a passive sets per player (State.reel_flag): miss_pct = the % the fail slots' weight changes (-100 =
-- never a fail), double_pct = the % chance that the landed slot pays twice.
local flag = State.reel_flag

-- The carousel screen (Menus/soul_reel/menu.toml).
M.SCREEN = "victoryroaddeluxe_totem_reel_menu"

local C, data, options = nil, nil, nil
local pending = {}   -- rolls waiting to land
local carousel = { seq = 0, current = nil, busy_until = 0, armed = nil }

-- Binds the tunables, the totem data and the rows read at kick-off.
function M.setup(config, totem_data, rows)
  C, data, options = config.reel, totem_data, rows
  M.land_s = C.open_s + C.spin_s + C.settle_s
end

-- Updates the rows read at kick-off.
function M.set_options(rows)
  options = rows
end

-- Forgets every roll and closes the carousel (a new match, or none).
function M.reset()
  if carousel.current then pcall(VRFW.ui.close_menu, M.SCREEN, false) end
  pending = {}
  carousel.current, carousel.armed, carousel.busy_until = nil, nil, 0
end

-- The gameplay stream of player `p`'s draws for `what`: one per player, so both PCs of an online match draw the same.
local function stream(what, p) return string.format("reel.%s.%08X", what, p.hdl) end

-- A roll of player `p`'s totem `aura`: its slot is drawn now and lands later.
function M.roll(p, aura, T, why)
  p.rolls = p.rolls + 1
  local slot = M.draw(p, T)
  local now = State.now()
  local rival = State.is_rival(p)
  local double = flag("double_pct", p.hdl)
  local item = { hdl = p.hdl, aura = aura, slot = slot, at = now + M.land_s, rival = rival,
    double = double > 0 and VRFW.random.below(100, stream("double", p)) < double,
    shown = options.reel and (State.is_user(p) or (rival and C.show_rival)), state = "armed", armed_at = now, taken = false }
  pending[#pending + 1] = item
  info(string.format("actor %s T%d: totem %s rolls slot %d/%d (%s) at the %s", hex(p.hdl), p.team, Auras.key(aura), slot,
    #T.slots, T.slots[slot].text, why))
  return item
end

-- The slot of a roll of player `p`'s totem `T` (his own gameplay stream): every slot weighs 1, a fail slot
-- 1 + his miss_pct flag / 100 (at least 0); a reel whose every slot weighs 0 draws them evenly.
function M.draw(p, T)
  local miss = math.max(0, 1 + flag("miss_pct", p.hdl) / 100)
  if miss == 1 then return VRFW.random.below(#T.slots, stream("slot", p)) + 1 end
  local w = {}
  for i, s in ipairs(T.slots) do w[i] = s.skill.effect == "none" and miss or 1 end
  return VRFW.random.weighted(w, stream("slot", p)) or (VRFW.random.below(#T.slots, stream("slot", p)) + 1)
end

-- Arms roll `item` for the next cut-in.
function M.arm(item)
  carousel.armed = item
end

-- True while roll `item` was armed within the cut-in window.
function M.fresh(item)
  return item ~= nil and not item.taken and State.now() - item.armed_at <= C.cutin_window_s
end

-- True while roll `item` may still be taken by its move's use.
function M.not_stale(item)
  return item ~= nil and not item.taken and State.now() - item.armed_at <= C.stale_s
end

local function land(item, why)
  if item.landed then return end
  item.landed = true
  local p = State.players[item.hdl]
  local T = data.totems[item.aura]
  if p and T and p.active and p.active.aura == item.aura then
    local s = T.slots[item.slot]
    info(string.format("actor %s T%d: reel %s: slot %d %s (%s) -> %s", hex(p.hdl), p.team, Auras.key(item.aura), item.slot,
      s.text, why, Effects.apply(p, s.skill, s.level)))
    if item.double and s.skill.effect ~= "none" then
      info(string.format("actor %s T%d: reel %s: double prize -> %s", hex(p.hdl), p.team, Auras.key(item.aura),
        Effects.apply(p, s.skill, s.level)))
    end
  elseif p then
    info(string.format("actor %s: reel %s landed after the totem ended: no effect", hex(item.hdl), Auras.key(item.aura)))
  end
  if carousel.current == item then
    carousel.current = nil
    carousel.busy_until = State.now() + C.hold_s + C.close_s
  end
end

-- Lands every roll whose time came.
function M.land_due()
  if #pending == 0 then return end
  local now = State.now()
  local keep = {}
  for _, item in ipairs(pending) do
    if not item.landed and now >= item.at then land(item, item.state == "open" and "the carousel did not report its stop" or "time") end
    if not item.landed then keep[#keep + 1] = item end
  end
  pending = keep
end

-- The carousel shows roll `item` (the user's or the rival's): its screen opens; it lands when the screen reports the stop.
function M.show(item, where)
  item.state = "shown_at_" .. where
  if not item.shown then return false end
  if carousel.current or State.now() < carousel.busy_until then
    info(string.format("actor %s: reel %s lands without the carousel (another one is showing)", hex(item.hdl), Auras.key(item.aura)))
    return false
  end
  carousel.seq = carousel.seq + 1
  item.seq = carousel.seq
  carousel.current = item
  local ok, opened, why = pcall(VRFW.ui.open_menu, M.SCREEN)
  if not ok or not opened then
    warn(string.format("the carousel screen %s did not open (%s): the roll lands without it", M.SCREEN, tostring(ok and why or opened)))
    carousel.current = nil
    return false
  end
  item.state = "open"
  item.at = State.now() + M.land_s + C.late_s
  info(string.format("actor %s: reel %s #%d on the carousel (%s)", hex(item.hdl), Auras.key(item.aura), item.seq, where))
  return true
end

-- A cut-in starts: the first one after the totem move's command is that move's, and the carousel opens over it.
function M.cutin_started()
  local item = carousel.armed
  carousel.armed = nil
  if item and item.state == "armed" and M.fresh(item) then item.cutin = M.show(item, "cut-in") end
end

-- A cut-in ends: the move's roll lands now if the carousel has not stopped yet, and the carousel closes.
function M.cutin_ended()
  local item = carousel.current
  if item and item.cutin then
    land(item, "cut-in ended")
    carousel.busy_until = 0
    pcall(VRFW.ui.close_menu, M.SCREEN, true)
  end
end

-- The move resolved: its armed roll is taken (shown over play when no cut-in showed it), or a roll is drawn now.
function M.move_used(p, aura, T)
  local item = p.last_roll
  if M.not_stale(item) then
    item.taken = true
    if item.state == "armed" then
      if carousel.armed == item then carousel.armed = nil end
      M.show(item, "move (no cut-in)")
    end
  else
    item = M.roll(p, aura, T, "move's use")
    item.taken = true
    p.last_roll = item
    M.show(item, "move (no command seen)")
  end
end

-- The short name of a slot's label: the label without its level part (the text key totem_level, «Nv.2»).
local function short_name(label, level_text)
  if level_text ~= "" and #label > #level_text and label:sub(-#level_text) == level_text then
    return (label:sub(1, -#level_text - 1):gsub("%s+$", ""))
  end
  return label
end

--- The reel slots of totem `aura`, slot 1 first: { label = the reel's full label («Tiro + Nv.2», «¡Fallo!»), name = the
--- label without its level part («Tiro +»), level = that part («Nv.2», the text key totem_level; "" for a miss), miss,
--- terms = Effects.terms (the passive's percent from `passive_percent(key, level)` for a passive family) }; nil when
--- `aura` is no declared totem. `text` gives a text key's text with {1} filled.
function M.slots(aura, text, passive_percent)
  local T = data and data.totems[aura]
  if not T then return nil end
  local out = {}
  for i, x in ipairs(T.slots) do
    local terms = Effects.terms(x.skill, x.level)
    if x.skill.effect == "passive" then terms.percent = passive_percent(x.skill.passive, x.level) end
    local miss = x.skill.effect == "none"
    local label = text(x.skill.text, x.level)
    local level_text = miss and "" or text("VictoryRoadDeluxe.totem_level", x.level)
    local name = short_name(label, level_text)
    out[i] = { label = label, name = name, level = name ~= label and level_text or "", miss = miss, terms = terms }
  end
  return out
end

-- The carousel's roll: seq, slot, look ("key=value;..." with the plate colours and rival = 1 for the rival team's roll),
-- cards (one line per slot "icon<TAB>level<TAB>miss<TAB>name<TAB>level text"), the rival label ("" for the user's roll);
-- 0 when the carousel shows no roll. `text` gives a text key's text.
function M.current(text)
  local item = carousel.current
  if not item or item.landed then return 0 end
  local T = data.totems[item.aura]
  if not T then return 0 end
  local plate = C.element_rgb[Auras.element(item.aura)] or C.neutral_rgb
  local cards = {}
  for i, x in ipairs(T.slots) do
    local miss = x.skill.effect == "none"
    local level_text = miss and "" or text("VictoryRoadDeluxe.totem_level", x.level)
    cards[i] = table.concat({ x.skill.icon, miss and 0 or x.level, miss and 1 or 0,
      short_name(text(x.skill.text, x.level), level_text), level_text }, "\t")
  end
  local miss = C.miss_rgb
  local look = string.format("%s;r=%.4f;g=%.4f;b=%.4f;mr=%.4f;mg=%.4f;mb=%.4f;rival=%d", C.layout, plate[1], plate[2],
    plate[3], miss[1], miss[2], miss[3], item.rival and 1 or 0)
  local label = item.rival and text("VictoryRoadDeluxe.totem_reel_rival") or ""
  return item.seq, item.slot, look, table.concat(cards, "\n"), label
end

-- The carousel stopped on the result of roll `seq`.
function M.landed(seq)
  local item = carousel.current
  if item and item.seq == tonumber(seq) then land(item, "carousel stopped") end
end

return M
