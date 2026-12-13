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
local EVOLUTION_TEXT = "VictoryRoadDeluxe.hissatsu_level_effect_evolution"
local RECAST_TEXT = "VictoryRoadDeluxe.hissatsu_level_effect_recast"

-- the working pieces, nil while the levels are off
local Grades, Levels, Banner, Sync = nil, nil, nil, nil

-- the sentence of text key `key` with {1} = v ("" when the key has no text)
local function level_text(key, v)
  local ok, s = pcall(VRFW.text, key)
  if not ok or type(s) ~= "string" then return "" end
  local shown = type(v) == "number" and string.format("%g", v) or tostring(v)
  return VRFW.text_fold.fill_template(s, shown)
end

-- CMND_VICTORYROADDELUXE_HISSATSU_USES(chara, move) -> uses, grade, uses of the next grade
function VictoryRoadDeluxe.HissatsuLevels.Uses(hdl, skill)
  if not Levels then return NOT_READY, NOT_READY, 0 end
  return Levels.uses(hdl, skill)
end

--- [[VRFW.Share.MemberInfo]] provider (exported, Features/TechniqueRules/share_member_info.toml): the levels of card `hdl`'s
--- moves for a team file, { { move, grade, uses[, key] } }; nil when none or while the levels are off. Never written back.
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

-- CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_ITEMS() -> raise item, last grade item, last grade by use, last grade
function VictoryRoadDeluxe.HissatsuLevels.Items()
  if not Grades then return 0, 0, 0, 0 end
  return S.raise_item, S.last_grade_item, Grades.use_cap(), S.rank_max
end

-- CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_ITEM(chara, move, item, apply) -> answer, old grade, new grade, items it takes,
-- the move's uses before
function VictoryRoadDeluxe.HissatsuLevels.UseItem(hdl, skill, item, apply)
  if not Levels then return NOT_READY, 0, 0, 0, 0 end
  return Levels.use_item(hdl, skill, item, apply)
end

-- CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_ITEM_AT(item, grade[, uses]) -> answer, new grade, items it takes: what the item
-- does to a move at that grade with that many uses (none: the grade's threshold)
function VictoryRoadDeluxe.HissatsuLevels.ItemAt(item, grade, uses)
  if not Levels then return NOT_READY, 0, 0 end
  return Levels.item_target(u32(tonumber(item) or 0), tonumber(grade) or 0, tonumber(uses))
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

-- CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_EFFECTS(move) -> { count, [i] = { level, kind, value, text, shown, item, cost } },
-- lowest level first (level = grade, 0..5); kind "recast" (the recast growth in percent) or "cutin" (from that grade on
-- the move plays move `value`'s cut-in); on the recast row, item = the level item that gives that grade and cost = how
-- many of it the level-up takes from the grade before's threshold (levels.lua item_of / item_cost; the skill board
-- spends only the uses a move still misses)
function VictoryRoadDeluxe.HissatsuLevels.LevelEffects(move)
  move = u32(tonumber(move) or 0)
  local out = { count = 0 }
  if not Grades or not Records.levelable(move) then return out end
  local evolutions = {}
  for _, e in ipairs(VRFW.hissatsu_evolutions.of(move)) do evolutions[e.rank] = e.plays end
  for grade = 1, Grades.top() do
    local level = grade
    local pct = Grades.recast_percent(grade)
    out.count = out.count + 1
    out[out.count] = { level = level, kind = "recast", value = pct, text = level_text(RECAST_TEXT, pct),
      shown = string.format("+%g %%", pct), item = Levels.item_of(grade), cost = Levels.item_cost(grade) }
    if evolutions[grade] then
      out.count = out.count + 1
      out[out.count] = { level = level, kind = "cutin", value = evolutions[grade], text = level_text(EVOLUTION_TEXT, "") }
    end
  end
  return out
end

-- CMND_VICTORYROADDELUXE_MOVE_RECAST(move[, chara]) -> the move's recast in seconds, 0 when it has none: without `chara`
-- the base recast (skill_config recastTime); with it, the recast at that player's stored grade (the base plus the
-- grades' recast growth, Grades.recast, what a match gives him), the base while the levels are off
function VictoryRoadDeluxe.HissatsuLevels.MoveRecast(move, chara)
  if not Records then return 0 end
  local base = Records.base_recast(move) or 0
  if base <= 0 or chara == nil or chara == 0 or not Levels then return base end
  local _, grade = Levels.uses(chara, move)
  grade = tonumber(grade) or 0
  if grade <= 0 then return base end
  return Grades.recast(base, grade)
end

-- CMND_SET_SKILL (after): the player's saved list takes the stored grades
function VictoryRoadDeluxe.HissatsuLevels.AfterSetSkill(args)
  if not Sync then return nil end
  return Sync.after_set_skill(args)
end

-- loads the working pieces and listens to the game
local function start()
  local Store = require("hissatsu_levels/store")
  local Rules = require("hissatsu_levels/rules")
  Grades = require("hissatsu_levels/grades")
  Banner = require("hissatsu_levels/banner")
  Sync = require("hissatsu_levels/sync")
  Levels = require("hissatsu_levels/levels")
  local TopMoves = require("hissatsu_levels/top_moves")

  VRFW.on("match:hissatsu_performed", Levels.on_performed)
  VRFW.on("match:hissatsu_result", Levels.on_result)
  VRFW.on("hook:VictoryRoadDeluxe.BuildSkillList:post", Sync.on_build)
  VRFW.on("hook:VictoryRoadDeluxe.MatchSkillInstall:post", Sync.on_install)
  VRFW.on("chara:moves:post", Sync.on_moves)
  VRFW.on("chara:moves_rebuilt", Sync.on_moves_rebuilt)
  VRFW.on("chara:moves_written", Sync.on_moves_written)
  VRFW.on("match:start_request", Sync.on_start_request)
  VRFW.on("match:end", Sync.on_match_end)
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
  info(string.format("on: levels by use (performed or won, by family) up to +%d, last grade +%d by item; uses count nothing in [%s] and while [%s]; last grade in a match while [%s]",
    Grades.use_cap(), S.rank_max, Rules.describe("no_rank_up_modes"), Rules.describe("no_rank_up_states"), Rules.describe("max_grade_states")))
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
