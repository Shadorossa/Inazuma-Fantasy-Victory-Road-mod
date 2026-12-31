-- The chosen technique power (owner 2026-12-14): a move at its last grade (the one only the last grade item gives) may
-- take one of [config.hissatsu_levels] power_choices on the skill board (L2). The number is the move's tension cost and
-- its technique power at level 1, which grows with the player's level and the last grade as the game's own (M.grown): the
-- match's `power_base` / `cost_base` effects (docs/framework/rules.md), so the stats and every other rule still apply
-- after. The choice belongs to the player and the move (store.lua), travels with his card
-- builds (PlayerSets, the build's `powers`) and in team files (levels.lua of_card; a rival made from one plays it,
-- sync.lua rival_power), and is ignored, never dropped, while the move is below the last grade.
-- In a match of the game's own online each PC sends the powers its players chose and the other PC plays them with those
-- (docs/framework/online.md §3.5); the recast stays the owner's PC's, the one that decides when the move is used.
-- Its recast is the one of the moves with that tension cost (recast.lua, owner 2026-12-17).
-- Without a choice the move keeps the game's power, cost and recast.
-- The power window shows under each choice the game's tension squares it costs: one per tenth of the team's tension bar
-- (the game's own command plate rule, retail soccer_command_action_menu: cost / gauge maximum x 100, one per 10 %, owner
-- 2026-12-14 without the plate's cap of 5). The bar is the game's CSoccerGlobalParam.maxTensionPower (a mod's
-- VRFW.Params edit included), the one every team starts a match with.

local S = require("hissatsu_levels/settings")
local Store = require("hissatsu_levels/store")
local Records = require("hissatsu_levels/records")
local Recast = require("hissatsu_levels/recast")
local Sync = require("hissatsu_levels/sync")

local info = VRFW.logger("VictoryRoadDeluxe.hissatsu_levels")
local u32, hex = VRFW.ids.unsigned, VRFW.ids.hex_text

local M = {}

--- Answers of the power commands.
M.ANSWER = { ok = 0, not_last_grade = 1, not_a_choice = 2, bad_args = -1, off = -2 }

-- whether `n` is one of the choices
local function is_choice(n)
  for _, c in ipairs(S.power_choices) do
    if c == n then return true end
  end
  return false
end

-- the player whose level and choice move `skill` of `hdl` (a saved player or a match copy) follows, nil when none
local function owner(hdl, skill)
  return Records.level_owner(Records.saved_owner(hdl), skill)
end

-- Player `own` takes power `n` (nil = none) for move `skill`, his live match units its recast; whether it changed.
local function store_choice(st, own, skill, n)
  if not Store.set_power(st, own, skill, n) then return false end
  for _, u in ipairs(Records.units_of(own)) do
    local slot = Records.unit_slot(u.unit, skill)
    if slot then Recast.apply(u.unit, slot, skill, Recast.chosen(own, skill)) end
  end
  return true
end

--- The power chosen for move `skill` of `hdl` (0 = none) and whether the move is at its last grade now.
function M.chosen(hdl, skill)
  hdl, skill = u32(tonumber(hdl) or 0), u32(tonumber(skill) or 0)
  local st = Store.current()
  local own = st and hdl ~= 0 and skill ~= 0 and Records.levelable(skill) and owner(hdl, skill)
  if not own then return 0, false end
  local _, grade = Store.get(st, own, skill)
  return Store.power(st, own, skill) or 0, grade == S.rank_max
end

--- Power `n` as it plays for character `hdl` (a saved player or a match copy) at the last grade, grown as the game grows
--- a move's table power (the function the game's `Technique.Power` asks, v7.3.1 0xE4C080): a straight line by his level
--- from `n` at level 1, then the grade's share, and the fraction dropped.
function M.grown(hdl, n)
  local record = Records.record(u32(tonumber(hdl) or 0))
  local level = math.max(1, record ~= nil and tonumber(record.level) or 1)
  local by_level = 1 + (S.power_growth - 1) * (level - 1) / (S.power_full_level - 1)
  return math.floor(n * by_level * (1 + S.power_per_grade * S.rank_max) + 0.0005)
end

--- Every choice as it plays for `hdl` at the last grade, in choice order: "360;450;…".
function M.grown_text(hdl)
  local out = {}
  for i, n in ipairs(S.power_choices) do out[i] = string.format("%d", M.grown(hdl, n)) end
  return table.concat(out, ";")
end

--- Chooses power `n` (0 = none: the game's power and cost) for move `skill` of saved player `hdl`: an ANSWER. Only a
--- move at its last grade takes a choice.
function M.choose(hdl, skill, n)
  hdl, skill, n = u32(tonumber(hdl) or 0), u32(tonumber(skill) or 0), math.floor(tonumber(n) or -1)
  local st = Store.current()
  if not st then return M.ANSWER.off end
  if hdl == 0 or skill == 0 or not Records.is_saved(hdl) or not Records.levelable(skill) then return M.ANSWER.bad_args end
  if n ~= 0 and not is_choice(n) then return M.ANSWER.not_a_choice end
  local own = owner(hdl, skill)
  local _, grade = Store.get(st, own, skill)
  if grade ~= S.rank_max then return M.ANSWER.not_last_grade end
  if store_choice(st, own, skill, n ~= 0 and n or nil) then
    info(string.format("chara %s move %s: technique power %s", hex(own), hex(skill), n ~= 0 and tostring(n) or "the game's"))
  end
  return M.ANSWER.ok
end

--- The powers player `hdl` chose, as a card build keeps them: "MOVE=N;MOVE=N" (hex moves, by move id), "" when none.
function M.of_card(hdl)
  hdl = u32(tonumber(hdl) or 0)
  local st = Store.current()
  if not st or not Records.is_saved(hdl) then return nil end
  local all, moves = Store.powers_of(st, hdl), {}
  for s in pairs(all) do moves[#moves + 1] = s end
  table.sort(moves)
  local out = {}
  for _, s in ipairs(moves) do out[#out + 1] = string.format("%08X=%d", s, all[s]) end
  return table.concat(out, ";")
end

--- Player `hdl`'s chosen powers become those of build text `text` ("MOVE=N;…"): a move the text leaves out has none.
--- Answers how many changed, or nil and why.
function M.set_card(hdl, text)
  hdl = u32(tonumber(hdl) or 0)
  local st = Store.current()
  if not st then return nil, "off" end
  if not Records.is_saved(hdl) then return nil, "no_record" end
  if type(text) ~= "string" or not text:match("^[%x=;%d]*$") then return nil, "bad_powers" end
  local want = {}
  for m, n in text:gmatch("(%x+)=(%d+)") do
    local s, v = u32(tonumber(m, 16)), tonumber(n)
    if s ~= 0 and is_choice(v) then want[s] = v end
  end
  local changed = 0
  for s in pairs(Store.powers_of(st, hdl)) do
    if want[s] == nil and store_choice(st, hdl, s, nil) then changed = changed + 1 end
  end
  for s, v in pairs(want) do
    if store_choice(st, hdl, s, v) then changed = changed + 1 end
  end
  return changed
end

-- the manifest value of a player: "MOVE=N;MOVE=N" (hex moves), "" when he chose none
local ONLINE_POWERS = "VictoryRoadDeluxe.technique_powers"
-- the chosen powers of this PC's players' moves seen in their match slots: [character handle] = { [move] = power }. A move
-- a miximax passed him stays after the form ends: he may form again.
local seen = {}

-- notes the power that plays for move `skill` of character `chara`; whether it was not known yet
local function note_seen(chara, skill)
  local n, last = M.chosen(chara, skill)
  if n == 0 or not last then return false end
  local mine = seen[chara] or {}
  seen[chara] = mine
  local new = mine[skill] ~= n
  mine[skill] = n
  return new
end

local share_again = VRFW.online_players.share(ONLINE_POWERS, function(actor)
  local unit = VRFW.players.unit_of(actor.address) or 0
  local slot = 0
  local skill = Records.is_address(unit) and Records.unit_move(unit, slot)
  while skill do
    if skill ~= 0 then note_seen(actor.chara, skill) end
    slot = slot + 1
    skill = Records.unit_move(unit, slot)
  end
  local out = {}
  for move, n in pairs(seen[actor.chara] or {}) do out[#out + 1] = string.format("%08X=%d", move, n) end
  table.sort(out)
  return table.concat(out, ";")
end)

--- A match installs a move in a unit: one with a chosen power the other PC does not know yet (a miximax passed it) is sent.
function M.on_install(ev)
  if not VRFW.online_players.side() then return end
  local unit = ev.args[1] or 0
  if not Records.is_address(unit) then return end
  local skill = Records.unit_move(unit, bit32.band(ev.args[2] or 0, 0xFF))
  if skill and skill ~= 0 and note_seen(Records.unit_chara(unit), skill) then share_again() end
end

--- A match starts or ends: no player's powers are known.
function M.forget_match() seen = {} end

-- the choice that plays for the event's actor and move and the character he plays, nil when none (no choice, or the move
-- below its last grade)
local function playing(ev)
  local handle = ev and ev.actor and ev.actor.handle
  if not handle then return nil end
  local skill, chara = u32(tonumber(ev.skill) or 0), VRFW.players.card_of(handle)
  if chara == 0 then return nil end
  local n
  local sent = VRFW.native_online.value(ONLINE_POWERS, handle)
  if sent then
    n = tonumber(sent:match(string.format("%08X=(%%d+)", skill)))
  elseif Records.saved_owner(chara) then
    local chosen, last = M.chosen(chara, skill)
    n = last and chosen or nil
  else
    n = Sync.rival_power(chara, skill)
  end
  if not n or not is_choice(n) then return nil end
  return n, chara
end

--- The tension squares of each choice, in choice order: "1;1;2;…", "" when the game's tension bar cannot be read.
function M.squares_text()
  local bar, why = VRFW.game_param("CSoccerGlobalParam", "maxTensionPower")
  bar = tonumber(bar)
  if bar == nil or bar <= 0 then
    info("no tension squares for the power choices: the tension bar maxTensionPower reads " .. tostring(why or bar))
    return ""
  end
  local out = {}
  for i, n in ipairs(S.power_choices) do out[i] = tostring(math.floor(n * 10 / bar)) end
  return table.concat(out, ";")
end

--- `match:move_power`: the chosen power, grown, is the move's technique power (the stats and the other rules come after).
function M.on_power(ev)
  local n, chara = playing(ev)
  if not n then return nil end
  return { power_base = M.grown(chara, n) }
end

--- `match:tension_pay:skill`: the chosen power is the tension the move costs (a price quote answers the same).
function M.on_pay(ev)
  local n = playing(ev)
  if not n then return nil end
  return { cost_base = n }
end

return M
