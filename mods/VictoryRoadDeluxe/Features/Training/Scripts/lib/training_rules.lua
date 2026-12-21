--- Library: the training rules of the mod's [config.training] on VRFW's training piece (VRFW.training,
--- docs/framework/training.md): the Lua side of a player's training context (positions as codes, delta tables).

local Stats = VRFW.character.stats
local Training = VRFW.training
local POSITION_KEY = VRFW.rivals.POSITION_KEY

local M = {}

--- The stats a training changes, in engine order (speed is the game's retired stat: never trained).
M.COUNT = Training.COUNT
M.SPEED, M.LUCK = Stats.INDEX.speed, Stats.INDEX.luck
--- The stats the game stores trained points for (0 to luck - 1); luck's training lives in the mod's save file.
M.GAME_STATS = Stats.INDEX.luck

--- The training rules of the mod's options.toml [config.training], or nil and the reason the training stays off:
--- { rule, floor_percent, max_value, native = the VRFW.training rules }.
function M.read_config()
  local native, why = Training.rules(VRFW.config("training") or {})
  if not native then return nil, why end
  return { rule = native:rule(), floor_percent = native:floor_percent(), max_value = native:max_value(), native = native }
end

--- The free points (the Freedom) of card `card` at `level` whose untrained values there are `base` (VRFW.training rules:free_points).
function M.free_points(rules, card, level, base)
  return rules.native:free_points(level, base, Stats.card(card))
end

--- Reads the own stats of every card once (VRFW.character.stats keeps them between starts): call it at script load.
function M.warm()
  if Stats.ready() then Stats.cards() end
end

--- The untrained luck of card `card` at `level`: his own luck, else the average of his other values `base`.
function M.card_luck(card, level, base)
  return Stats.at(card, M.LUCK, level) or Stats.derived_luck(base) or 0
end

--- The native table the match stat formulas of Features/Training/Code/training.toml read the highest stat value from (key 1).
M.LIMITS_TABLE = "VictoryRoadDeluxe.TrainingLimits"

--- Writes the stat curve's highest value into the limits table: true when written.
function M.publish_highest()
  local curve = Stats.curve()
  if not curve then return false end
  return pcall(VRFW.native.table_set, M.LIMITS_TABLE, 1, curve.highest)
end

--- Whether `rules` has training pairs for position code `pos`.
function M.has_position(rules, pos)
  local key = POSITION_KEY[pos]
  return key ~= nil and rules.native:has_position(key)
end

--- The (at most two) partners of stat `i` in the pairs of context `c`.
function M.partners(c, i)
  local a, b = c.native:partners(i)
  return { a, b }
end

--- A training context of a player playing position code `pos`: the rule, the untrained base, the bonuses (never the
--- equipment's), the free points and each stat's lowest and highest delta (`lo`, `hi`). `equipment` (optional) = the
--- points the worn equipment adds to each shown stat: only shown (M.shown), never read by a rule (owner 2026-12-10).
function M.context(rules, pos, base, bonus, total, equipment)
  local native = rules.native:context(POSITION_KEY[pos] or "", base, bonus, total)
  return { rule = rules.rule, pos = pos, base = base, bonus = bonus, total = native:total(), lo = native:lowest(),
    hi = native:highest(), equipment = equipment or M.zeros(), native = native }
end

--- The position codes the config has pairs for, in code order (the positions the training can use).
function M.positions(rules)
  local out = {}
  for code, key in pairs(POSITION_KEY) do
    if rules.native:has_position(key) then out[#out + 1] = code end
  end
  table.sort(out)
  return out
end

--- Context `c` moved to the pairs of position code `pos`.
function M.at_position(c, rules, pos)
  c.native:at_position(rules.native, POSITION_KEY[pos] or "")
  c.pos = pos
  return c
end

--- A copy of a delta table.
function M.copy(d)
  local o = {}
  for i = 0, M.COUNT - 1 do o[i] = d[i] end
  return o
end

--- A delta table of zeros.
function M.zeros()
  local o = {}
  for i = 0, M.COUNT - 1 do o[i] = 0 end
  return o
end

--- Whether two delta tables are equal.
function M.equal(a, b)
  for i = 0, M.COUNT - 1 do
    if a[i] ~= b[i] then return false end
  end
  return true
end

--- The value the menus show for stat `i`: base, bonuses and delta.
function M.value(c, d, i) return c.base[i] + c.bonus[i] + d[i] end

--- The value the menus show for stat `i`: M.value and the worn equipment's points.
function M.shown(c, d, i) return M.value(c, d, i) + c.equipment[i] end

--- The points a delta table spends.
M.spent = Training.spent

--- The free points left after delta table `d`.
function M.available(c, d) return c.native:available(d) end

--- Moves the delta of stat `i` toward `target` (d changes): the delta reached and the stop word ("none" when it got there).
function M.set(c, d, i, target) return c.native:set(d, i, target) end

--- The lowest and highest delta `set` can reach for stat `i` from `d` (d unchanged).
function M.range(c, d, i) return c.native:range(d, i) end

--- The stable highest delta of stat `i` the menu shows (not only what is reachable from `d`).
function M.cap(c, d, i) return c.native:cap(d, i) end

--- Delta table `d` brought to the capacity context `c` gives now (VRFW.training context:fit): the fitted copy and
--- whether it differs from `d`.
function M.fit(c, d) return c.native:fit(d) end

-- the u32 range a sum of crc32 values wraps around
local U32_SPAN = 4294967296

--- The print of every rule a trained player's capacity comes from: the training rules of `rules` with the stat curve
--- (VRFW.training rules:print), the level cap and every card's own stats (freedom, growth, values). The same rules
--- give the same print at every start; it walks every card, so it is made once per change of the mods' files or
--- options (M.rules_print).
function M.capacity_print(rules)
  local head = rules.native:print() .. "|cap=" .. tostring(Stats.level_cap())
  local cards = 0
  local values = {}
  for id, p in pairs(Stats.cards()) do
    for i = 0, M.COUNT - 1 do values[i + 1] = tostring(p.values[i]) end
    local text = string.format("%s:%s:%s:%s", tostring(id), tostring(p.freedom), tostring(p.growth), table.concat(values, ","))
    cards = (cards + VRFW.crc32(text)) % U32_SPAN
  end
  return string.format("%08X%08X", VRFW.crc32(head), cards)
end

-- the name the print is kept under between starts (VRFW.derived: made again when a mod's files or options change)
local PRINT_NAME = "training_capacity_print"

--- The print of the capacity rules of `rules` in force (M.capacity_print), kept between starts; call it at script load
--- (the walk of every card fits the load's budget, not a handler's). Nil and the reason when it was not made.
function M.rules_print(rules)
  local ok, kept = pcall(VRFW.derived, PRINT_NAME, nil, function() return { print = M.capacity_print(rules) } end)
  if not ok or type(kept) ~= "table" or type(kept.print) ~= "string" then return nil, tostring(kept) end
  return kept.print
end

return M
