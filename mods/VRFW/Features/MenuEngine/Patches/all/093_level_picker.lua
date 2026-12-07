-- lua_patch.scope: lazy
-- VRFW.level_picker: the question of every level-up that spends items. The source lists the cost of each next level;
-- the picker offers the levels the bag pays for in a VRFW.question.pick window (left / right, or L1 / R1), with the total cost and
-- what stays, and the source then raises one level at a time (docs/framework/level-picker.md); confirm asks a single
-- yes / no that spends items in the same window (the card look unlock). Defines functions only:
-- no engine call at load time.
if VRFW.level_picker == nil then
  local TEXT = {
    TARGET = "VRFW.Text.LevelPickerTarget",       -- {1} = the level reached, between the picker arrows
    COST = "VRFW.Text.LevelPickerCost",           -- {1} = the cost, {2} = what is left: one item spent
    COST_ITEM = "VRFW.Text.LevelPickerCostItem",  -- {1} = the item, {2} = the cost, {3} = what is left: one line per item when several are spent
    COST_COMPACT = "VRFW.Text.LevelPickerCostCompact",          -- {1} = the cost, {2} = what is left: the compact form of COST
    COST_ITEM_COMPACT = "VRFW.Text.LevelPickerCostItemCompact", -- {1} = the item, {2} = the cost, {3} = what is left: the compact form of COST_ITEM
    KEYS_BEFORE = "VRFW.Text.LevelPickerKeysBefore",            -- the L1 glyph and the lower arrow, left of the levels (shoulder keys)
    KEYS_AFTER = "VRFW.Text.LevelPickerKeysAfter",              -- the upper arrow and the R1 glyph, right of the levels (shoulder keys)
    COST_JOIN = "VRFW.Text.LevelPickerCostJoin",                -- what stands between two items' costs on the icons row
  }

  local M = {}
  --- Level-ups that spend items: how many levels the bag pays for, the question with a picker, and the raises one by one.
  VRFW.level_picker = M

  local log = nil
  local function info(...)
    log = log or VRFW.logger.new("VRFW level picker")
    log(...)
  end

  local function bag_stock(item)
    return tonumber((VRFW.host.command(VRFW.commands.GET_ITEM_NUM, item, false))) or 0
  end

  --- VRFW.level_picker.fill(id, ...): text row `id` with {1}, {2}... filled from the arguments.
  function M.fill(id, ...)
    local text = VRFW.host.command(VRFW.commands.TEXT_GET, VRFW.crc32(id))
    if type(text) ~= "string" then
      return ""
    end
    return VRFW.text_fold.fill_template(text, ...)
  end

  --- VRFW.level_picker.affordable(steps[, stock]): how many of `steps` ({item, count}) in a row the items owned pay for, the items those levels spend in order of first use, and what is owned of each.
  function M.affordable(steps, stock)
    stock = stock or bag_stock
    local owned, spent, items, reach = {}, {}, {}, 0
    for index, step in ipairs(steps) do
      local item, count = step.item, step.count or 1
      if owned[item] == nil then
        owned[item], spent[item] = stock(item), 0
      end
      if spent[item] + count > owned[item] then
        break
      end
      if spent[item] == 0 then
        items[#items + 1] = item
      end
      spent[item], reach = spent[item] + count, index
    end
    return reach, items, owned
  end

  --- VRFW.level_picker.cost_by_item(steps, levels): how many of each item the first `levels` steps spend, as {[item] = count}.
  function M.cost_by_item(steps, levels)
    local cost = {}
    for index = 1, levels do
      local step = steps[index]
      cost[step.item] = (cost[step.item] or 0) + (step.count or 1)
    end
    return cost
  end

  -- The icons cost row: «<VRFW_ICONn> ×cost (shown)» per item (n its place in `items`) joined by the COST_JOIN text;
  -- `cost` = what cost_by_item answers, shown(item, cost) = the number in brackets.
  local function icons_row(items, cost, shown)
    local parts = {}
    for index, item in ipairs(items) do
      parts[index] = M.fill(TEXT.COST_ITEM_COMPACT, VRFW.question.icon_mark(index), cost[item] or 0,
        shown(item, cost[item] or 0))
    end
    return table.concat(parts, M.fill(TEXT.COST_JOIN))
  end

  --- VRFW.level_picker.cost_text(steps, levels, items, owned, item_name[, form]): the cost lines of the first `levels` steps: one line for one item, one line per item named by item_name(item) for several. `form` "compact": «×cost (left)» lines, a line that spends nothing greyed out; "icons": every item on one row, «<VRFW_ICONn> ×cost (left)» each (n the item's place) joined by the COST_JOIN text, which the pick window's overlay draws as each item's icon with its cost beside it (or writes with the item's name when it cannot draw).
  function M.cost_text(steps, levels, items, owned, item_name, form)
    local cost = M.cost_by_item(steps, levels)
    if form == "icons" then
      return icons_row(items, cost, function(item, spent) return owned[item] - spent end)
    end
    if #items == 1 then
      local item = items[1]
      local id = form == "compact" and TEXT.COST_COMPACT or TEXT.COST
      return M.fill(id, cost[item] or 0, owned[item] - (cost[item] or 0))
    end
    local lines = {}
    for _, item in ipairs(items) do
      local line = M.fill(form and TEXT.COST_ITEM_COMPACT or TEXT.COST_ITEM, item_name(item), cost[item] or 0,
        owned[item] - (cost[item] or 0))
      if form == "compact" and (cost[item] or 0) == 0 then
        line = "[CGRAYOUT]" .. line .. "[C]"
      end
      lines[#lines + 1] = line
    end
    return table.concat(lines, "\n")
  end

  --- VRFW.level_picker.card_line(name, power): the card line of a pick message, «<VRFW_CARD>name<VRFW_POWER>power»: the pick window's overlay writes the name and the power on the technique card's plate, else the window writes them as the text VRFW.Text.LevelPickerCard.
  function M.card_line(name, power)
    return VRFW.question.CARD_MARK .. tostring(name or "") .. VRFW.question.POWER_MARK .. tostring(power or "")
  end

  --- VRFW.level_picker.overlay_line(overlay, items[, cost, levels]): the first line of a message that tells the pick window's overlay what to draw: the technique card (the move, the chara and the grade `overlay.grades[levels]` it is drawn at), the ids of the items spent and which of them cost nothing (`cost` = what cost_by_item answers).
  function M.overlay_line(overlay, items, cost, levels)
    local grade = type(overlay.grades) == "table" and overlay.grades[levels or 1] or 0
    local text = VRFW.ids.decimal_text
    local fields = {"move=" .. text(overlay.move), "chara=" .. text(overlay.chara), "grade=" .. text(grade)}
    for index, item in ipairs(items) do
      fields[#fields + 1] = "item" .. index .. "=" .. text(item)
      if cost ~= nil and (cost[item] or 0) == 0 then
        fields[#fields + 1] = "zero" .. index .. "=1"
      end
    end
    return VRFW.question.OVERLAY_MARK .. table.concat(fields, ";")
  end

  -- Whether the picker starts on the highest level paid for (VRFW's options.toml [config.level_picker]).
  local function starts_on_highest()
    local value = VRFW.host.command(VRFW.commands.VRFW_CONFIG_GET, "VRFW", "level_picker.start_on_highest")
    if type(value) ~= "boolean" then
      info("options.toml [config.level_picker] has no start_on_highest: starting on the highest level")
      return true
    end
    return value
  end

  --- VRFW.level_picker.ask(spec): asks how many levels to raise. spec.steps = {item, count, label} for each next level in order (label = the level it reaches); spec.item_name(item) -> name; spec.message(values) -> the question, values = {target, before, after, cost, items, levels}; spec.stock(item) (default the bag); spec.level_keys = "shoulder" steps the level with L1 / R1 (default "arrows": left / right) and then `target` is the bare level label, `before` / `after` the key glyphs and arrows to print around the levels (empty strings for the arrows keys, or when one level is offered); spec.cost_form = "compact" writes the cost lines as «×cost (left)», "icons" the same with the item's icon in front (see cost_text); spec.overlay = {move, chara, grades} (grades[levels] = the grade the card shows for that many levels) puts the overlay line on every message (general_window/140_pick_overlay.lua draws the technique card with the retail move plate and the item icons from it). Returns the levels chosen (0 for no), or nil when not even one is paid for. Call only from OnInit, Step or another callback.
  function M.ask(spec)
    local reach, items, owned = M.affordable(spec.steps, spec.stock)
    if reach < 1 then
      return nil
    end
    local names = {}
    for index, item in ipairs(items) do
      names[index] = spec.item_name(item)
    end
    local item_names = VRFW.question.list(names)
    local shoulder = spec.level_keys == "shoulder"
    local form = spec.cost_form
    local before = shoulder and reach > 1 and M.fill(TEXT.KEYS_BEFORE) or ""
    local after = shoulder and reach > 1 and M.fill(TEXT.KEYS_AFTER) or ""
    local texts = {}
    for levels = 1, reach do
      local label = spec.steps[levels].label
      local message = spec.message({
        target = (reach > 1 and not shoulder) and M.fill(TEXT.TARGET, label) or label,
        before = before,
        after = after,
        cost = M.cost_text(spec.steps, levels, items, owned, spec.item_name, form),
        items = item_names,
        levels = levels,
      })
      texts[levels] = spec.overlay ~= nil and (M.overlay_line(spec.overlay, items, M.cost_by_item(spec.steps, levels), levels) .. "\n" .. message) or message
    end
    local opts = spec.opts
    if shoulder then
      opts = {}
      for key, value in pairs(spec.opts or {}) do
        opts[key] = value
      end
      opts.keys = "shoulder"
    end
    local chosen = VRFW.question.pick(texts, starts_on_highest() and reach or 1, opts)
    info("asked", reach, "levels paid for, chose", chosen or 0)
    return chosen or 0
  end

  -- The one message of a window about `costs` ({item, count} in order): the overlay line naming their items, `text`,
  -- and under it the icons cost row; shown(owned, spent) = the number in brackets of an item. Answers it and the items.
  local function costs_message(text, costs, stock, shown)
    stock = stock or bag_stock
    local owned, items = {}, {}
    for _, cost in ipairs(costs) do
      if owned[cost.item] == nil then
        owned[cost.item] = stock(cost.item)
        items[#items + 1] = cost.item
      end
    end
    local cost = M.cost_by_item(costs, #costs)
    local row = icons_row(items, cost, function(item, spent) return shown(owned[item], spent) end)
    return M.overlay_line({move = 0, chara = 0}, items, cost) .. "\n" .. tostring(text) .. "\n" .. row, items
  end

  --- VRFW.level_picker.confirm(question, costs[, stock]): a yes / no question that spends items, in the window of a level-up (the pick window, one message): `question` on its first line and under it the cost row, each item of `costs` ({item, count} in order) as its icon then «×count (left)», drawn by the pick overlay. `stock(item)` = what is owned (default the bag). Answers true only for yes. The caller checks first that the items are owned. Call only from OnInit, Step or another callback.
  function M.confirm(question, costs, stock)
    local message, items = costs_message(question, costs, stock, function(owned, spent) return owned - spent end)
    local chosen = VRFW.question.pick({message}, 1)
    info("confirm", #items, "items:", chosen ~= nil and "yes" or "no")
    return chosen ~= nil
  end

  --- VRFW.level_picker.shortfall(message, costs[, stock]): the OK window of a spend the items owned do not pay for, in the same window as confirm: `message` on its first line and under it each item of `costs` ({item, count} in order) as its icon then «×count (owned)». `stock(item)` = what is owned (default the bag). Answers true when the window came up. Call only from OnInit, Step or another callback.
  function M.shortfall(message, costs, stock)
    local text, items = costs_message(message, costs, stock, function(owned) return owned end)
    local shown = VRFW.question.pick_notice(text)
    info("shortfall", #items, "items:", shown and "shown" or "never came up")
    return shown
  end

  --- VRFW.level_picker.raise(levels, raise_one): calls raise_one(index) for each level in order and stops at the first that answers false; answers how many levels were raised.
  function M.raise(levels, raise_one)
    for index = 1, levels do
      if not raise_one(index) then
        info("level", index, "of", levels, "was refused")
        return index - 1
      end
    end
    return levels
  end
end
