-- The technique level items used from the skill board (Features/SkillBoard/Menus/level_item_action.toml): the row action of a move
-- row uses the raise item, or the last grade item when the move is one grade below the last. The question is the VRFW
-- level picker: it offers every grade the bag pays for (L1 / R1) and the chosen grades are raised one at a time, each
-- taking as many items as the runtime says (owner 2026-12-13: the uses the move still misses for that grade).
-- The items, the grades and the refusals are the level runtime's (Features/TechniqueRules/Scripts/hissatsu_levels.lua); the texts are
-- Features/SkillBoard/Texts/hissatsu_levels.toml.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

local COMMAND = {
  ITEMS = VRFW.commands.VICTORYROADDELUXE_HISSATSU_LEVEL_ITEMS,   -- () -> raise item, last grade item, last grade by use, last grade
  USE = VRFW.commands.VICTORYROADDELUXE_HISSATSU_LEVEL_ITEM,      -- (chara, move, item, apply) -> answer, old, new grade, items, uses
  ITEM_AT = VRFW.commands.VICTORYROADDELUXE_HISSATSU_LEVEL_ITEM_AT, -- (item, grade[, uses]) -> answer, new grade, items it takes
  STOCK = VRFW.commands.GET_ITEM_NUM,                             -- (item, false) -> how many the bag holds
  TAKE = VRFW.commands.DELETE_ITEM,                               -- (item, count)
  ITEM_PARAM = VRFW.commands.GET_ITEM_PARAM,                      -- (item, field)
  MOVE_INFO = VRFW.commands.GET_SOCCER_SKILL_INFO,                -- (move, field) -> known, value
  MOVE_NAME = VRFW.commands.SKILL_NAME,                           -- (name text id) -> the move's name
}
local ITEM_PARAM_NAME = 0
local MOVE_INFO_NAME, MOVE_INFO_GROWTH = 4, 16
local MOVE_INFO_POWER = 6    -- SKILL_INFO field: the power at (chara, grade)
local TEXT = {
  LEVEL = "VictoryRoadDeluxe.HissatsuLevelItemLevel",
  CONFIRM = "VictoryRoadDeluxe.HissatsuLevelItemConfirm",
  CONFIRM_FIRST = "VictoryRoadDeluxe.HissatsuLevelItemConfirmFirst",
  DONE = "VictoryRoadDeluxe.HissatsuLevelItemDone",
  SHORT = "VictoryRoadDeluxe.HissatsuLevelItemShort",
  NEEDS_LAST = "VictoryRoadDeluxe.HissatsuLevelItemNeedsLast",
  MAX = "VictoryRoadDeluxe.HissatsuLevelItemMax",
  NO_GRADE = "VictoryRoadDeluxe.HissatsuLevelItemNoGrade",
  FAILED = "VictoryRoadDeluxe.HissatsuLevelItemFailed",
}
-- The answers of the level item command (Features/TechniqueRules/Scripts/hissatsu_levels/levels.lua, M.ITEM) and the text of each refusal.
local ANSWER_OK, ANSWER_CAPPED = 0, 3
local REFUSAL_TEXT = {[1] = "FAILED", [2] = "NO_GRADE", [3] = "MAX", [4] = "FAILED", [5] = "NO_GRADE"}


local log = VRFW.logger.new("skill board level items")

-- The words a sentence of the level items may name, in the order of their {1}, {2}... in the texts.
local WORDS = {"move", "item", "old", "new", "before", "after", "cost", "card", "count"}

-- The text row `name` with {1}, {2}... filled from the arguments: screen.text fills them itself, in one pass (a second
-- fill of its answer would find every placeholder already blanked).
local function sentence(screen, name, ...)
  return screen.text(VRFW.crc32(TEXT[name] or TEXT.FAILED), ...)
end

-- The values of `values` in the order of WORDS.
local function words_of(values)
  local out = {}
  for i, word in ipairs(WORDS) do out[i] = values[word] end
  return table.unpack(out, 1, #WORDS)
end

-- The raise item and the last grade item (0, 0 while the level runtime does not answer).
local function level_items()
  local raise, last = VRFW.host.command(COMMAND.ITEMS)
  if type(raise) ~= "number" or type(last) ~= "number" then
    return 0, 0
  end
  return VRFW.ids.unsigned(raise), VRFW.ids.unsigned(last)
end

local function stock(item)
  local count = item ~= 0 and VRFW.host.command(COMMAND.STOCK, item, false) or 0
  return tonumber(count) or 0
end

local function item_name(item)
  local name = VRFW.host.command(COMMAND.ITEM_PARAM, item, ITEM_PARAM_NAME)
  return type(name) == "string" and name or ""
end

local function move_name(move)
  local known, name_id = VRFW.host.command(COMMAND.MOVE_INFO, move, MOVE_INFO_NAME)
  local name = known and name_id and VRFW.host.command(COMMAND.MOVE_NAME, name_id) or nil
  return type(name) == "string" and name or ""
end

-- The label of grade `grade` of move `move`: the game's own evolution mark, or «Lv. N» for a move with none.
local function grade_label(screen, move, grade)
  if grade > 0 and type(AppendEvoCodeToSkillName) == "function" then
    local known, growth = VRFW.host.command(COMMAND.MOVE_INFO, move, MOVE_INFO_GROWTH)
    if known and type(growth) == "number" then
      local ok, mark = pcall(AppendEvoCodeToSkillName, "", grade, growth)
      if ok and type(mark) == "string" and mark ~= "" then
        return mark
      end
    end
  end
  return sentence(screen, "LEVEL", grade + 1)
end

-- What `item` would do to the move: the answer, the old and the new grade, how many items it takes and the move's
-- uses; `apply` sets the grade.
local function ask_runtime(chara, move, item, apply)
  if item == 0 then
    return nil
  end
  local answer, old, new, cost, uses = VRFW.host.command(COMMAND.USE, chara, move, item, apply == true)
  if type(answer) ~= "number" then
    return nil
  end
  return answer, tonumber(old) or 0, tonumber(new) or 0, tonumber(cost) or 0, tonumber(uses) or 0
end

-- The item that fits the move's grade and what it does, with the refusal text name when it cannot be used.
local function plan_for(ctx)
  local raise, last = level_items()
  local item = raise
  local answer, old, new, cost, uses = ask_runtime(ctx.chara, ctx.move, raise, false)
  if answer == ANSWER_CAPPED then
    local last_answer, last_old, last_new, last_cost, last_uses = ask_runtime(ctx.chara, ctx.move, last, false)
    if last_answer ~= nil then
      answer, old, new, cost, uses, item = last_answer, last_old, last_new, last_cost, last_uses, last
    end
  end
  local plan = {chara = ctx.chara, move = ctx.move, item = item, answer = answer, old = old or 0, new = new or 0,
    uses = uses or 0}
  plan.values = {move = move_name(ctx.move), item = item_name(item), count = stock(item), cost = cost or 0,
    old = grade_label(ctx.screen, ctx.move, plan.old), new = grade_label(ctx.screen, ctx.move, plan.new)}
  if answer ~= ANSWER_OK then
    plan.refusal = REFUSAL_TEXT[answer or 0] or "FAILED"
  elseif plan.values.cost < 1 then
    plan.refusal = "FAILED"
  elseif plan.values.count < plan.values.cost then
    plan.refusal = item == last and "NEEDS_LAST" or "SHORT"
  end
  return plan
end

-- Each next grade the level items can give the move from the planned grade on: {item, count, label, grade} in order;
-- each grade takes `count` of the raise item, or of the last grade item where the raise item stops (the runtime's cost:
-- the first from the move's own uses, each later one from the threshold the step before reaches).
local function next_steps(ctx, plan)
  local raise, last = level_items()
  local steps, grade, uses = {}, plan.old, plan.uses
  while true do
    local item, new, count = nil, nil, nil
    for _, candidate in ipairs({raise, last}) do
      local answer, want, cost
      if uses ~= nil then
        answer, want, cost = VRFW.host.command(COMMAND.ITEM_AT, candidate, grade, uses)
      else
        answer, want, cost = VRFW.host.command(COMMAND.ITEM_AT, candidate, grade)
      end
      cost = tonumber(cost) or 0
      if candidate ~= 0 and answer == ANSWER_OK and type(want) == "number" and want > grade and cost >= 1 then
        item, new, count = candidate, want, cost
        break
      end
    end
    if item == nil then
      return steps
    end
    steps[#steps + 1] = {item = item, count = count, grade = new, label = grade_label(ctx.screen, ctx.move, new)}
    grade, uses = new, nil
  end
end

local function refuse(ctx, plan)
  log("refused", plan.refusal, "chara", plan.chara, "move", VRFW.ids.hex_text(plan.move), "item", VRFW.ids.hex_text(plan.item),
    "answer", tostring(plan.answer))
  ctx.screen.sound("REFUSED")
  VRFW.question.notice(sentence(ctx.screen, plan.refusal, words_of(plan.values)))
end

-- Uses the items of one step (the picker offers only the steps the bag pays for): the grade first, then the step's
-- items leave the bag.
local function use(plan, step)
  local answer, old, new = ask_runtime(plan.chara, plan.move, step.item, true)
  if answer ~= ANSWER_OK then
    plan.answer, plan.refusal = answer, "FAILED"
    return false
  end
  VRFW.host.command(COMMAND.TAKE, step.item, step.count)
  log("used", step.count, "x", VRFW.ids.hex_text(step.item), "on", VRFW.ids.hex_text(plan.move), "chara", plan.chara, "grade", old,
    "->", new)
  plan.reached = new
  return true
end

-- The move's power at grade `grade` for the chara (the card's number); "" when it cannot be read.
local function power_at(plan, grade)
  local plate = VRFW.ui_plates ~= nil and VRFW.ui_plates.move_plate or nil
  local power = plate ~= nil and plate.details(plan.move, MOVE_INFO_POWER, plan.chara, grade) or nil
  return type(power) == "number" and tostring(math.floor(power)) or ""
end

-- The technique card of the pick window's overlay: the move and the chara, drawn at the grade each step reaches.
local function card_overlay(plan, steps)
  local grades = {}
  for index, step in ipairs(steps) do
    grades[index] = step.grade
  end
  return {move = plan.move, chara = plan.chara, grades = grades}
end

-- The question of reaching the picker's target: the items, the move's card line (its name and its power at the target,
-- drawn on the technique card by the pick overlay), the grades and the cost row.
local function question(ctx, plan, values, steps)
  local power = power_at(plan, steps[values.levels].grade)
  local words = {item = values.items, move = plan.values.move, old = plan.values.old, new = values.target,
    before = values.before, after = values.after, cost = values.cost, power = power,
    card = VRFW.level_picker.card_line(plan.values.move, power)}
  return sentence(ctx.screen, plan.old == 0 and "CONFIRM_FIRST" or "CONFIRM", words_of(words))
end

--- The row action's function: available on a move row that can gain grades (not a move whose technique look keeps it
--- at +0, VRFW.technique_looks) while the level runtime answers; "press" asks and uses the item.
function VictoryRoadDeluxe.skill_board_level_item(phase, ctx)
  if type(ctx) ~= "table" then
    return nil
  end
  if phase == "available" then
    local raise, last = level_items()
    return type(ctx.row) == "number" and ctx.row >= 1 and (ctx.move or 0) ~= 0 and (raise ~= 0 or last ~= 0)
      and VRFW.technique_looks.levelable(ctx.move)
  elseif phase == "guide" then
    return false      -- the key and its mark are drawn beside the focused row (parts/key_hints.lua), not in the guide line
  elseif phase ~= "press" then
    return nil
  end
  local plan = plan_for(ctx)
  if plan.refusal ~= nil then
    refuse(ctx, plan)
    return nil
  end
  local steps = next_steps(ctx, plan)
  ctx.screen.sound("DECIDE")
  local levels = VRFW.level_picker.ask({steps = steps, item_name = item_name, level_keys = "shoulder", cost_form = "icons",
    overlay = card_overlay(plan, steps), message = function(values)
      return question(ctx, plan, values, steps)
    end})
  if levels == nil then
    plan.refusal = "FAILED"
    refuse(ctx, plan)
    return nil
  end
  if levels < 1 then
    return nil
  end
  local raised = VRFW.level_picker.raise(levels, function(index)
    return use(plan, steps[index])
  end)
  if raised < 1 then
    refuse(ctx, plan)
    return nil
  end
  ctx.screen.refresh()
  ctx.screen.sound("DECIDE")
  plan.values.new = grade_label(ctx.screen, plan.move, plan.reached)
  VRFW.question.notice(sentence(ctx.screen, "DONE", words_of(plan.values)))
  return nil
end
