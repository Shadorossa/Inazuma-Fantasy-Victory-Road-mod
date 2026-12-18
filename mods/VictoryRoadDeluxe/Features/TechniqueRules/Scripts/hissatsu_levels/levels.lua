-- The three ways a move gains grades, all into one store (owner 2026-11-16): a use in a match of the user's real team
-- (performed or won, by the move's family: [config.hissatsu_levels.count_on]), the raise item (+1; as many as the uses
-- still missing to the new grade's, owner 2026-12-13: the move ends with the grade and the uses playing would give it)
-- and the item of a grade that has another one (one: the last grade's, or the item its file names). Nothing else levels
-- a move. Each new grade reaches the saved list and the live match units.

local S = require("hissatsu_levels/settings")
local Grades = require("hissatsu_levels/grades")
local Store = require("hissatsu_levels/store")
local Records = require("hissatsu_levels/records")
local Recast = require("hissatsu_levels/recast")
local Rules = require("hissatsu_levels/rules")
local Banner = require("hissatsu_levels/banner")
local Families = require("hissatsu_levels/families")

local info = VRFW.logger("VictoryRoadDeluxe.hissatsu_levels")
local u32, hex = VRFW.ids.unsigned, VRFW.ids.hex_text

local M = {}

--- Answers of the level item command: the item applies, or why it does not.
M.ITEM = { ok = 0, no_item = 1, no_grade = 2, capped = 3, not_listed = 4, bad_args = -1 }

-- the user's side of an event actor, and the result word of a won duel (VRFW match events)
local USER_SIDE, WON = "user", "won"

--- Writes grade `g` of move `skill` into the saved list of `hdl` and of every live unit that plays him; answers a log note.
function M.apply(hdl, skill, g)
  local pick = function(cur) if cur ~= g then return g end return nil end
  local i, o, n = Records.write_saved_rank(hdl, skill, pick)
  local live = 0
  for _, u in ipairs(Records.units_of(hdl)) do
    if u.chara ~= hdl then Records.write_saved_rank(u.chara, skill, pick) end
    local slot = Records.unit_slot(u.unit, skill)
    if slot then
      local _, cur = Records.unit_move(u.unit, slot)
      if cur and cur ~= g then
        Records.write_unit_rank(u.unit, slot, g)
        Recast.apply(u.unit, slot, skill, Recast.chosen(hdl, skill))
      end
      live = live + 1
    end
  end
  return string.format("saved %s, live units %d", i and string.format("[%d] %d->%d", i, o, n) or "none", live)
end


-- one use of move `skill` by match player `hdl` counts for his saved player (the user's real team only)
local function count_use(hdl, skill)
  local st = Store.current()
  if not st or not Records.levelable(skill) then return end
  if Rules.no_rank_up() then return end
  local a = VRFW.players.of(hdl)
  if not a or a.team == nil or a.team ~= Records.user_team() then return end
  local unit = VRFW.players.unit_of(a.address) or 0
  local chara = Records.is_address(unit) and Records.unit_chara(unit) or 0
  local player = Records.saved_owner(chara)
  if not player then return end
  -- a move his miximax passes him counts for the partner, whose level it has
  local own = Records.level_owner(player, skill)
  local uses, old, g = Store.add_use(st, own, skill)
  -- the new grade reaches the saved lists and every live unit at once (what the grade gives counts from the next use)
  if g > old then
    local lent = ""
    if own ~= player and Records.is_address(unit) then
      local slot = Records.unit_slot(unit, skill)
      if slot and Records.write_unit_rank(unit, slot, g) then
        Recast.apply(unit, slot, skill, Recast.chosen(own, skill))
        lent = string.format(", lent to %s in slot %d", hex(player), slot)
      end
    end
    info(string.format("chara %s move %s: %d uses; GRADE UP +%d -> +%d: %s%s%s", hex(own), hex(skill), uses, old, g,
      M.apply(own, skill, g), lent, Banner.show(skill, g)))
  end
end

-- the event's player handle and move, nil when either is missing
local function use_of(ev)
  local actor = ev and ev.actor
  local hdl = actor and u32(tonumber(actor.handle) or 0) or 0
  local skill = u32(tonumber(ev and ev.skill) or 0)
  if hdl == 0 or skill == 0 or (actor.side ~= nil and actor.side ~= USER_SIDE) then return nil end
  return hdl, skill
end

--- `match:hissatsu_performed`: a move performed counts when its family counts on being performed.
function M.on_performed(ev)
  local hdl, skill = use_of(ev)
  if hdl and Families.counts_on(skill) == Families.PERFORMED then count_use(hdl, skill) end
end

--- `match:hissatsu_result`: a move that won its duel counts when its family counts only on a win.
function M.on_result(ev)
  if ev.arg ~= WON then return end
  local hdl, skill = use_of(ev)
  if hdl and Families.counts_on(skill) == Families.WON then count_use(hdl, skill) end
end

--- The levels of the moves of card `hdl` (or his saved owner) that gained any: { { move, grade, uses[, key][, power] } }
--- by move id (`key`: the move's key when a mod made it; `power`: the technique power chosen for a move at its last
--- grade, powers.lua), nil when none. Read only: a team file carries them as information.
function M.of_card(hdl)
  hdl = u32(tonumber(hdl) or 0)
  local st = Store.current()
  local own = hdl ~= 0 and st and Records.saved_owner(hdl)
  if not own then return nil end
  local out = {}
  for _, e in ipairs(Store.moves_of(st, own)) do
    if (e.grade > 0 or e.uses > 0) and Records.levelable(e.move) then
      local row = { move = e.move, grade = e.grade, uses = e.uses }
      local ok, origin = pcall(VRFW.ids.origin, "move", e.move)
      if ok and type(origin) == "table" and origin.origin ~= "game" and type(origin.key) == "string" then row.key = origin.key end
      if e.grade == S.rank_max then row.power = Store.power(st, own, e.move) end
      out[#out + 1] = row
    end
  end
  if #out == 0 then return nil end
  return out
end

--- The uses and grade of move `skill` of character `hdl` (or his saved owner; a move his miximax passes him: the
--- partner's) and the uses of the next grade.
function M.uses(hdl, skill)
  hdl, skill = u32(tonumber(hdl) or 0), u32(tonumber(skill) or 0)
  if hdl == 0 or skill == 0 then return M.ITEM.bad_args, M.ITEM.bad_args, 0 end
  local st = Store.current()
  if not st or not Records.levelable(skill) then return 0, 0, 0 end
  local own = Records.level_owner(Records.saved_owner(hdl), skill)
  if not own then return 0, 0, 0 end
  local uses, g = Store.get(st, own, skill)
  return uses, g, Grades.next_at(skill, g)
end

--- How many of its item grade `grade` costs move `move` with `uses` uses: the uses still missing to that grade of the
--- raise item ([config.hissatsu_levels] raise_item; owner 2026-12-13), at least one, and one of any other item. Without
--- `uses`, a move that reached the grade before by its uses (the level cells' number).
function M.item_cost(move, grade, uses)
  local need = Grades.at(move, grade).uses
  if need == nil or Grades.item_of(move, grade) ~= S.raise_item then return 1 end
  return math.max(1, need - (tonumber(uses) or Grades.uses_for(move, grade - 1)))
end

--- What takes move `move` from grade `old` with `uses` uses (nil: the uses of `old`) to the next one: the answer, the
--- new grade, the item and how many it takes (0, 0 when refused; the rule of every use).
function M.next_item(move, old, uses)
  local R = M.ITEM
  if old >= Grades.top(move) then return R.capped, old, 0, 0 end
  local item = Grades.item_of(move, old + 1)
  if item == 0 then return R.no_item, old, 0, 0 end
  return R.ok, old + 1, item, M.item_cost(move, old + 1, uses)
end

--- The next grade of move `skill` of saved player `hdl` by its item: the answer, the old and the new grade, the item,
--- how many that grade costs (0, 0 when refused) and the move's uses before; `apply` sets the grade and its uses, as
--- playing would (the caller takes the items from the bag). The level is the one playing raises (Records.level_owner):
--- a move his miximax lends him raises the partner's (owner 2026-12-13).
function M.use_item(hdl, skill, apply)
  hdl, skill = u32(tonumber(hdl) or 0), u32(tonumber(skill) or 0)
  local R = M.ITEM
  local st = Store.current()
  if not st or hdl == 0 or skill == 0 or not Records.is_saved(hdl) then return R.bad_args, 0, 0, 0, 0, 0 end
  if not Records.levelable(skill) then return R.no_grade, 0, 0, 0, 0, 0 end
  local own = Records.level_owner(hdl, skill)
  local where = Records.where(hdl, skill) or (own ~= hdl and "miximax partner" or nil)
  if not where then return R.not_listed, 0, 0, 0, 0, 0 end
  local uses, old = Store.get(st, own, skill)
  local answer, want, item, cost = M.next_item(skill, old, uses)
  if answer ~= R.ok or (apply ~= true and apply ~= 1) then return answer, old, want, item, cost, uses end
  Store.put(st, own, skill, math.max(uses, Grades.uses_for(skill, want)), want)
  st.earned = st.earned + 1
  info(string.format("level item %s x%d: chara %s move %s (from the %s) %d uses +%d -> +%d, %s", hex(item), cost, hex(own), hex(skill), where, uses, old, want, M.apply(own, skill, want)))
  return R.ok, old, want, item, cost, uses
end

return M
