-- vrfw: budget = 5000000
-- The special move levels: uses, the level items and the grades the match plays (the files of hissatsu_levels\ are its libraries).
-- one chara:moves_written call queues every list the book's walk after a load wrote (thousands of players): the widest budget
-- Special move levels, always on: moves gain grades only by uses (performed or won, by family) and by the level items (never by
-- board copies, retail levels ignored), never on the vanilla slot, and the grades reach the saved lists and the match (docs/plans/mods/victoryroaddeluxe-hissatsu-port.md).

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.HissatsuLevels = VictoryRoadDeluxe.HissatsuLevels or {}

local info, _, err = VRFW.logger("VictoryRoadDeluxe.hissatsu_levels")
local u32 = VRFW.ids.unsigned

local S = require("hissatsu_levels/settings")
local Records = S and require("hissatsu_levels/records")

-- the first answer of a command while the levels are off
local NOT_READY = -2
-- the names of what a level gives, and the amount of the evolution's
local GIVEN = "VictoryRoadDeluxe.hissatsu_level_effect_"
-- between two conditions of the passives of one move
local CONDITIONS_JOIN = " / "

-- the working pieces, nil while the levels are off
local Grades, Levels, Banner, Sync, Powers, Recast = nil, nil, nil, nil, nil, nil

-- the text of key `key` ("" when it has none)
local function text_of(key)
  local ok, s = pcall(VRFW.text, key)
  return ok and type(s) == "string" and s or ""
end

-- One thing a level gives: `amount` (a number or its text) of what text `what` names.
local function given(what, amount)
  return { amount = type(amount) == "number" and string.format("%g", amount) or amount, name = text_of(GIVEN .. what) }
end

-- CMND_VICTORYROADDELUXE_HISSATSU_USES(chara, move) -> uses, grade, uses of the next grade
function VictoryRoadDeluxe.HissatsuLevels.Uses(hdl, skill)
  if not Levels then return NOT_READY, NOT_READY, 0 end
  return Levels.uses(hdl, skill)
end

--- [[VRFW.Share.MemberInfo]] provider (exported, Features/TechniqueRules/share_member_info.toml): the levels of card `hdl`'s
--- moves for a team file, { { move, grade, uses[, key][, power] } }; nil when none or while the levels are off. Never
--- written back.
function VictoryRoadDeluxe.MoveLevels(hdl)
  if not Levels then return nil end
  return Levels.of_card(hdl)
end

-- CMND_VICTORYROADDELUXE_HISSATSU_BANNER(move) -> pending, grade: the level-up banner of a move, taken once
function VictoryRoadDeluxe.HissatsuLevels.Banner(skill)
  local g = Banner and Banner.take(u32(tonumber(skill) or 0))
  if not g then return false, 0 end
  return true, g
end

-- CMND_VICTORYROADDELUXE_HISSATSU_LAST_GRADE(move) -> the last grade of the move, 0 = it has none
function VictoryRoadDeluxe.HissatsuLevels.LastGrade(move)
  move = u32(tonumber(move) or 0)
  return Grades and Records.levelable(move) and Grades.top(move) or 0
end

-- CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_ITEM(chara, move, apply) -> answer, old grade, new grade, the item, how many it
-- takes, the move's uses before
function VictoryRoadDeluxe.HissatsuLevels.UseItem(hdl, skill, apply)
  if not Levels then return NOT_READY, 0, 0, 0, 0, 0 end
  return Levels.use_item(hdl, skill, apply)
end

-- CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_ITEM_AT(move, grade[, uses]) -> answer, new grade, the item, how many it takes:
-- what takes the move from that grade with that many uses (none: the uses of the grade) to the next one
function VictoryRoadDeluxe.HissatsuLevels.ItemAt(move, grade, uses)
  if not Levels then return NOT_READY, 0, 0, 0 end
  return Levels.next_item(u32(tonumber(move) or 0), tonumber(grade) or 0, tonumber(uses))
end

-- CMND_VICTORYROADDELUXE_HISSATSU_GRADE_COLOR(grade) -> r, g, b 0..255, nil when none is declared
function VictoryRoadDeluxe.HissatsuLevels.GradeColor(grade)
  if not S then return nil end
  local c = S.grade_colors[(tonumber(grade) or -1) + 1]
  if type(c) ~= "string" then return nil end
  local r, g, b = c:match("^#(%x%x)(%x%x)(%x%x)$")
  if r == nil then return nil end
  return tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
end

-- The passives of a move up to its last grade `top` (VRFW.rule_parts), told apart: `lines` = the sentences of those it has the
-- same at every level, `conditions` = when the others act, each once, and [grade] = what those give there
-- ({ amount, name } each). A rule written without parts gives its sentence.
local function passives_of(move, top)
  local rules, held = {}, {}
  for grade = 0, top do
    rules[grade] = VRFW.rule_parts(move, grade)
    for _, rule in ipairs(grade > 0 and rules[grade] or {}) do held[rule.text] = (held[rule.text] or 0) + 1 end
  end
  local out, known = { lines = {}, conditions = {} }, {}
  local function once(list, text)
    if text ~= "" and not known[text] then
      known[text] = true
      list[#list + 1] = text
    end
  end
  for grade = 0, top do
    local values = {}
    for _, rule in ipairs(rules[grade]) do
      if held[rule.text] == top and top > 1 then
        once(out.lines, text_of(rule.text))
      elseif rule.parts == nil then
        values[#values + 1] = { amount = "", name = text_of(rule.text) }
      else
        for _, part in ipairs(rule.parts) do
          once(out.conditions, part.condition ~= "" and part.condition or text_of(GIVEN .. "always"))
          for _, effect in ipairs(part.effects) do values[#values + 1] = effect end
        end
      end
    end
    out[grade] = values
  end
  return out
end

-- CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_EFFECTS(move) -> { count, title, lines, [i] = { level, item, cost, values } }, lowest
-- level first (level = grade, 1 to the move's last one): the item that gives the grade (0 = only uses do) and how many of
-- it the level-up takes from the uses of the grade before (levels.lua item_cost; the skill board spends only the uses a
-- move still misses); values = what the level gives, { amount, name } each (either may be ""): what its passive gives at
-- that grade, the power where the file of the move names it (the others grow as the game does it), the tension cost and
-- the barrier damage where they change, and the cut-in of an evolution. `title` = when the passive acts (nil without
-- one), `lines` = the sentences of what the move does the same at every level.
function VictoryRoadDeluxe.HissatsuLevels.LevelEffects(move)
  move = u32(tonumber(move) or 0)
  local out = { count = 0, lines = {} }
  local states = Grades and Records.levelable(move) and VRFW.technique_grades.of(move) or nil
  if not states then return out end
  local evolutions = {}
  for _, e in ipairs(VRFW.hissatsu_evolutions.of(move)) do evolutions[e.rank] = true end
  local passives = passives_of(move, Grades.top(move))
  out.lines = passives.lines
  out.title = #passives.conditions > 0 and table.concat(passives.conditions, CONDITIONS_JOIN) or nil
  local had = #passives[0] > 0
  for grade = 1, Grades.top(move) do
    local values, now, before = passives[grade], states[grade], states[grade - 1]
    local has = #values > 0
    if had and not has then values[1] = given("no_passive", "") end
    had = has
    if now.writes.power then values[#values + 1] = given("power", now.power) end
    if now.tp ~= before.tp then values[#values + 1] = given("tp", now.tp) end
    if now.barrier_damage ~= before.barrier_damage then values[#values + 1] = given("barrier", now.barrier_damage) end
    if evolutions[grade] then values[#values + 1] = given("evolution", text_of(GIVEN .. "evolution_new")) end
    out.count = grade
    out[grade] = { level = grade, item = Grades.item_of(move, grade), cost = Levels.item_cost(move, grade), values = values }
  end
  return out
end

-- CMND_VICTORYROADDELUXE_MOVE_VALUES(move[, chara]) -> the move's recast in seconds (0 = none) and its TP cost (nil =
-- unknown): at its first grade, or with `chara` at the grade he has it and with the technique power he chose
function VictoryRoadDeluxe.HissatsuLevels.MoveValues(move, chara)
  if not Levels then return 0, nil end
  move = u32(tonumber(move) or 0)
  local grade = 0
  if chara ~= nil and chara ~= 0 then grade = select(2, Levels.uses(chara, move)) end
  local state = Grades.at(move, math.max(0, grade))
  local chosen, last = 0, false
  if chara ~= nil and chara ~= 0 then chosen, last = Powers.chosen(chara, move) end
  if chosen == 0 or not last then return state.recast or 0, state.tp end
  return Recast.of(move, chosen) or state.recast or 0, chosen
end

-- CMND_VICTORYROADDELUXE_HISSATSU_POWER(chara, move[, power]) -> answer, chosen power (0 = none), at the last grade,
-- the choices "40;50;…", each choice's tension squares "1;1;…" ("" when the tension bar is unknown): with `power`
-- (0 = none) chooses it first; answer 0 = ok (Powers.ANSWER). Then the chosen power as it plays for him at the last grade
-- (0 = none) and each choice's, "360;450;…"
function VictoryRoadDeluxe.HissatsuLevels.Power(hdl, skill, power)
  if not Powers then return NOT_READY, 0, false, "", "", 0, "" end
  local answer = 0
  if power ~= nil then answer = Powers.choose(hdl, skill, power) end
  local n, last = Powers.chosen(hdl, skill)
  return answer, n, last, table.concat(S.power_choices, ";"), Powers.squares_text(), n > 0 and Powers.grown(hdl, n) or 0,
    Powers.grown_text(hdl)
end

-- CMND_VICTORYROADDELUXE_HISSATSU_POWERS(chara[, powers "MOVE=N;…"]) -> true, the chosen powers "MOVE=N;…" | false,
-- reason: a card build reads and writes them (with `powers`, they become those first)
function VictoryRoadDeluxe.HissatsuLevels.Powers(hdl, text)
  if not Powers then return false, "off" end
  if text ~= nil then
    local changed, why = Powers.set_card(hdl, text)
    if not changed then return false, why end
  end
  local now = Powers.of_card(hdl)
  if now == nil then return false, "no_record" end
  return true, now
end

-- CMND_SET_SKILL (after): the player's saved list takes the stored grades
function VictoryRoadDeluxe.HissatsuLevels.AfterSetSkill(args)
  if not Sync then return nil end
  return Sync.after_set_skill(args)
end

-- loads the working pieces and listens to the game
local function start()
  VRFW.technique_grades.set_general(S.general)
  local Store = require("hissatsu_levels/store")
  local Rules = require("hissatsu_levels/rules")
  Grades = require("hissatsu_levels/grades")
  Banner = require("hissatsu_levels/banner")
  Sync = require("hissatsu_levels/sync")
  Levels = require("hissatsu_levels/levels")
  local TopMoves = require("hissatsu_levels/top_moves")
  Powers = require("hissatsu_levels/powers")
  Recast = require("hissatsu_levels/recast")

  VRFW.on("match:hissatsu_performed", Levels.on_performed)
  VRFW.on("match:move_power", Powers.on_power)
  VRFW.on("match:tension_pay:skill", Powers.on_pay)
  VRFW.on("match:hissatsu_result", Levels.on_result)
  VRFW.on("hook:VictoryRoadDeluxe.BuildSkillList:post", Sync.on_build)
  VRFW.on("hook:VictoryRoadDeluxe.MatchSkillInstall:post", Sync.on_install)
  VRFW.on("hook:VictoryRoadDeluxe.MatchSkillInstall:post", Powers.on_install)
  VRFW.on("chara:moves:post", Sync.on_moves)
  VRFW.on("chara:moves_rebuilt", Sync.on_moves_rebuilt)
  VRFW.on("chara:moves_written", Sync.on_moves_written)
  VRFW.on("match:start_request", Sync.on_start_request)
  VRFW.on("match:end", Sync.on_match_end)
  VRFW.on("match:start_request", Powers.forget_match)
  VRFW.on("match:end", Powers.forget_match)
  -- the learnable moves at the last grade, published after a match and on every menu (where the level items are used)
  local function publish_top_moves()
    TopMoves.publish()
    return nil
  end
  VRFW.on("menu:open:post", publish_top_moves)
  VRFW.on("match:end", publish_top_moves)
  VRFW.on("game:reset", function()
    Sync.forget_pending()
    return nil
  end)
  VRFW.on("save:slot_load", function(ev)
    Store.on_slot_load(ev and tonumber(ev.slot) or 0)
    TopMoves.publish()
    return nil
  end)
  -- the save stages only the store's own changes (a dirty flag): the saved move lists' ranks are never read back, since
  -- every load rebuilds them from the board and the sync jobs give them the stored grades again
  VRFW.on("save:before", function()
    Store.on_save()
    return nil
  end)
  info(string.format("on: levels by use (performed or won, by family) and by item up to +%d; uses count nothing in [%s] and while [%s]; last grade in a match while [%s]",
    S.rank_max, Rules.describe("no_rank_up_modes"), Rules.describe("no_rank_up_states"), Rules.describe("max_grade_states")))
end

if not S then
  err("special move levels off: the settings cannot be used")
elseif Records.missing then
  err("special move levels off: the game profile has no " .. tostring(Records.missing))
else
  -- the levels keep every grade, the cards' starting grades too (store.lua take_starting): the framework raises none
  VRFW.move_grades.take_over()
  VRFW.auras.load()
  start()
end
