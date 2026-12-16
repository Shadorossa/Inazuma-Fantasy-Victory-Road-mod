-- The technique level items used from the skill board (Features/SkillBoard/Menus/level_item_action.toml): the row action of a move
-- row uses the item of the move's next grade (the raise item, the last grade item, or the one its file names). The question is the VRFW
-- level picker: it offers every grade the bag pays for (L1 / R1) and the chosen grades are raised one at a time, each
-- taking as many items as the runtime says (owner 2026-12-13: the uses the move still misses for that grade).
-- The items, the grades and the refusals are the level runtime's (Features/TechniqueRules/Scripts/hissatsu_levels.lua); the texts are
-- Features/SkillBoard/Texts/hissatsu_levels.toml.
-- The L2 action of a move row at its last grade (Features/SkillBoard/Menus/technique_power_action.toml, owner 2026-12-14)
-- chooses the move's technique power, which is also its tension cost, from [config.hissatsu_levels] power_choices: a pick
-- window of tiles (VRFW.question.tiles_line), one per choice with the tension squares it costs under it, L1 / R1 to
-- step (their glyphs beside the row), under the move's technique card with the power of the shown choice, and no
-- yes / no buttons (its key line names Accept and Back); the runtime keeps it
-- with the player and his build.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

local COMMAND = {
  LAST = VRFW.commands.VICTORYROADDELUXE_HISSATSU_LAST_GRADE,     -- (move) -> its last grade, 0 = none
  USE = VRFW.commands.VICTORYROADDELUXE_HISSATSU_LEVEL_ITEM,      -- (chara, move, apply) -> answer, old, new grade, item, how many, uses
  ITEM_AT = VRFW.commands.VICTORYROADDELUXE_HISSATSU_LEVEL_ITEM_AT, -- (move, grade[, uses]) -> answer, new grade, item, how many
  STOCK = VRFW.commands.GET_ITEM_NUM,                             -- (item, false) -> how many the bag holds
  TAKE = VRFW.commands.DELETE_ITEM,                               -- (item, count)
  ITEM_PARAM = VRFW.commands.GET_ITEM_PARAM,                      -- (item, field)
  MOVE_INFO = VRFW.commands.GET_SOCCER_SKILL_INFO,                -- (move, field) -> known, value
  MOVE_NAME = VRFW.commands.SKILL_NAME,                           -- (name text id) -> the move's name
  POWER = VRFW.commands.VICTORYROADDELUXE_HISSATSU_POWER,         -- (chara, move[, power]) -> answer, chosen, at last grade, choices, squares, grown, grown choices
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
  POWER_TITLE = "VictoryRoadDeluxe.TechniquePowerTitle",
  POWER_KEYS = "VictoryRoadDeluxe.TechniquePowerKeys",
  POWER_DONE = "VictoryRoadDeluxe.TechniquePowerDone",
}
-- The answers of the level item command (Features/TechniqueRules/Scripts/hissatsu_levels/levels.lua, M.ITEM) and the text of each refusal.
local ANSWER_OK = 0
local REFUSAL_TEXT = {[1] = "NO_GRADE", [2] = "NO_GRADE", [3] = "MAX", [4] = "NO_GRADE"}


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

-- The last grade of `move` (0: it has none, or the level runtime does not answer).
local function last_grade(move)
  return tonumber((VRFW.host.command(COMMAND.LAST, move))) or 0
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

-- What takes the move to its next grade: the answer, the old and the new grade, the item, how many it takes and the
-- move's uses; `apply` sets the grade.
local function ask_runtime(chara, move, apply)
  local answer, old, new, item, cost, uses = VRFW.host.command(COMMAND.USE, chara, move, apply == true)
  return tonumber(answer), tonumber(old) or 0, tonumber(new) or 0, VRFW.ids.unsigned(tonumber(item) or 0),
    tonumber(cost) or 0, tonumber(uses) or 0
end

-- The item of the move's next grade and what it does, with the refusal text name when it cannot be used.
local function plan_for(ctx)
  local answer, old, new, item, cost, uses = ask_runtime(ctx.chara, ctx.move, false)
  local plan = {chara = ctx.chara, move = ctx.move, item = item, answer = answer, old = old, new = new, uses = uses}
  plan.values = {move = move_name(ctx.move), item = item ~= 0 and item_name(item) or "", count = stock(item), cost = cost,
    old = grade_label(ctx.screen, ctx.move, plan.old), new = grade_label(ctx.screen, ctx.move, plan.new)}
  if answer ~= ANSWER_OK then
    plan.refusal = REFUSAL_TEXT[answer or 0] or "FAILED"
  elseif plan.values.count < cost then
    plan.refusal = cost == 1 and new == last_grade(ctx.move) and "NEEDS_LAST" or "SHORT"
  end
  return plan
end

-- Each next grade the level items can give the move from the planned grade on: {item, count, label, grade} in order
-- (the runtime's item and cost: the first from the move's own uses, each later one from the uses of the grade before).
local function next_steps(ctx, plan)
  local steps, grade, uses = {}, plan.old, plan.uses
  while true do
    local answer, new, item, count
    if uses ~= nil then
      answer, new, item, count = VRFW.host.command(COMMAND.ITEM_AT, ctx.move, grade, uses)
    else
      answer, new, item, count = VRFW.host.command(COMMAND.ITEM_AT, ctx.move, grade)
    end
    if answer ~= ANSWER_OK or type(new) ~= "number" or new <= grade then
      return steps
    end
    steps[#steps + 1] = {item = VRFW.ids.unsigned(item), count = count, grade = new, label = grade_label(ctx.screen, ctx.move, new)}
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
  local answer, old, new = ask_runtime(plan.chara, plan.move, true)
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

--- The row action's function: available on a move row that can gain grades while the level runtime answers; "press" asks
--- and uses the item.
function VictoryRoadDeluxe.skill_board_level_item(phase, ctx)
  if type(ctx) ~= "table" then
    return nil
  end
  if phase == "available" then
    return type(ctx.row) == "number" and ctx.row >= 1 and (ctx.move or 0) ~= 0 and last_grade(ctx.move) > 0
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

-- The whole numbers of a "40;50;…" answer, in order.
local function numbers(text)
  local list = {}
  for word in (type(text) == "string" and text or ""):gmatch("%d+") do list[#list + 1] = tonumber(word) end
  return list
end

-- The technique power of the move on the board's row: the choice made (0 = none), whether the move is at its last grade,
-- the choices offered, each one's tension squares (empty when unknown) and its power at his level and grade; nil while the level runtime does not answer.
local function power_state(chara, move)
  local answer, chosen, last, choices, squares, _, grown = VRFW.host.command(COMMAND.POWER, chara, move)
  if answer ~= ANSWER_OK or type(choices) ~= "string" then
    return nil
  end
  return tonumber(chosen) or 0, last == true, numbers(choices), numbers(squares), numbers(grown)
end

-- The tile the window starts on: the choice made, else the choice whose power (`grown`) is nearest the move's own at the
-- last grade.
local function start_tile(list, grown, chosen, plan, grade)
  local own = tonumber(power_at(plan, grade)) or 0
  local best = 1
  for index, value in ipairs(list) do
    if value == chosen then return index end
    if chosen == 0 and math.abs((grown[index] or value) - own) < math.abs((grown[best] or list[best]) - own) then best = index end
  end
  return best
end

--- The L2 action's function: available on a move row whose move is at its last grade while the choices exist; "press"
--- asks the power in the tile window and keeps the one chosen.
function VictoryRoadDeluxe.skill_board_technique_power(phase, ctx)
  if type(ctx) ~= "table" or type(ctx.row) ~= "number" or ctx.row < 1 or (ctx.move or 0) == 0 then
    return nil
  end
  local chosen, last, list, squares, grown = power_state(ctx.chara, ctx.move)
  if phase == "guide" then
    -- the action is usable on the focused row: the new-player guide explains it (Features/SkillBoard/Guide)
    VRFW.guide.moment("VictoryRoadDeluxe.skill_board.last_grade")
    return false   -- the row shows it on its left, where the next grade's mark stood (parts/key_hints.lua)
  elseif phase == "available" then
    return last == true and #list > 0
  elseif phase ~= "press" or not last or #list == 0 then
    return nil
  end
  local grade = last_grade(ctx.move)
  local plan = {move = ctx.move, chara = ctx.chara}
  local name, below = move_name(ctx.move), table.concat({sentence(ctx.screen, "POWER_TITLE"), " ", " ",
    sentence(ctx.screen, "POWER_KEYS")}, "\n")
  local texts = {}
  for index = 1, #list do
    -- the technique card shows the power the move has for this player with the choice
    local power = grown[index] or list[index]
    local card = {move = ctx.move, chara = ctx.chara, grade = grade, power = power}
    texts[index] = table.concat({VRFW.question.tiles_line(list, index, 3, 2, {cubes = squares, shoulder = true, card = card}),
      VRFW.level_picker.card_line(name, power), below}, "\n")
  end
  ctx.screen.sound("DECIDE")
  local pick = VRFW.question.pick(texts, start_tile(list, grown, chosen, plan, grade), {keys = "shoulder", plain = true})
  if pick == nil then
    return nil
  end
  local answer = VRFW.host.command(COMMAND.POWER, ctx.chara, ctx.move, list[pick])
  if answer ~= ANSWER_OK then
    log("technique power refused", tostring(answer), "chara", ctx.chara, "move", VRFW.ids.hex_text(ctx.move))
    refuse(ctx, {refusal = "FAILED", values = {}, chara = ctx.chara, move = ctx.move, item = 0, answer = answer})
    return nil
  end
  log("technique power", list[pick], "chara", ctx.chara, "move", VRFW.ids.hex_text(ctx.move))
  ctx.screen.refresh()
  ctx.screen.sound("DECIDE")
  VRFW.question.notice(sentence(ctx.screen, "POWER_DONE", move_name(ctx.move), list[pick]))
  return nil
end
