--- Advanced: Library: the game's own achievements (`trophy_config`) as an achievement of a mod shows them: the tiers of one
--- or several of them joined into levels, where the save being played stands (docs/framework/achievements.md §1c), and which of
--- them give an item (docs/framework/how-to-get.md).
local M = {}

local TABLE_STEM = "data/common/gamedata/trophy/trophy_config"
local TEXT_TABLE = "trophy_text"
-- How many levels an achievement shows: a longer list of tiers is shared out among them.
local LEVELS = 3
-- The columns read of each list. An achievement's tiers, and a tier's rewards, are the rows its `(offset, count)` row says.
local INFO = { family = 1, id = 3, name = 5, condition = 13, shown = 17, count_type = 18 }
local TIER = { goal = 3 }
local SPAN = { first = 1, count = 2 }
local REWARD = { item = 1, count = 2 }
local FAMILY_ENUM = "trophy_category"
-- The condition of an achievement that waits for a flag of the story: it has no number to reach.
local FLAG_CONDITION = 1
-- The count type of an achievement that measures a time: its goals are seconds.
local TIME_COUNT = 1

-- The game's achievements by id, { id, family, name, flag, time, shown, condition, tiers = { { goal, rewards = { { id, count } } } } }, and
-- the same ones in the game's order: read once.
local BY_ID, IN_ORDER = nil, {}

-- The items `rows` of the rewards list from place `first` on (0 = the first row) give.
local function rewards_of(rows, span)
  local out = {}
  for i = span[SPAN.first] + 1, span[SPAN.first] + span[SPAN.count] do
    local row = rows[i]
    if row ~= nil and row[REWARD.count] > 0 then
      out[#out + 1] = { id = VRFW.ids.unsigned(row[REWARD.item]), count = row[REWARD.count] }
    end
  end
  return out
end

-- Whether `rewards` hold item `item`.
local function gives(rewards, item)
  for _, reward in ipairs(rewards) do
    if VRFW.ids.unsigned(reward.id) == item then return true end
  end
  return false
end

-- Every achievement of the game, as the loaded table has it now (its rewards already changed by the mods).
local function all()
  if BY_ID ~= nil then return BY_ID end
  local key = VRFW.table_files.file_name(TABLE_STEM)
  local function list(name) return VRFW.table.raw(key, name) end
  local infos, tier_spans, tiers = list("TROPHY_INFO"), list("TROPHY_INFO_REF_TIER"), list("TROPHY_TIER")
  local reward_spans, rewards = list("TROPHY_TIER_REF_REWARD"), list("TROPHY_REWARD")
  BY_ID, IN_ORDER = {}, {}
  for i, info in ipairs(infos) do
    local span, own = tier_spans[i], {}
    for t = span[SPAN.first] + 1, span[SPAN.first] + span[SPAN.count] do
      own[#own + 1] = { goal = tiers[t][TIER.goal], rewards = rewards_of(rewards, reward_spans[t]) }
    end
    local id = VRFW.ids.unsigned(info[INFO.id])
    BY_ID[id] = {
      id = id, family = VRFW.enum_key(FAMILY_ENUM, info[INFO.family]), name = VRFW.ids.unsigned(info[INFO.name]),
      flag = info[INFO.condition] == FLAG_CONDITION, time = info[INFO.count_type] == TIME_COUNT, shown = info[INFO.shown] ~= 0,
      condition = info[INFO.condition], tiers = own,
    }
    IN_ORDER[#IN_ORDER + 1] = BY_ID[id]
  end
  return BY_ID
end

-- Adds the rewards `more` to `list`, an item given twice as one entry.
local function add_rewards(list, more)
  for _, reward in ipairs(more) do
    local held = nil
    for _, r in ipairs(list) do
      if r.id == reward.id then held = r end
    end
    if held then
      held.count = held.count + reward.count
    else
      list[#list + 1] = { id = reward.id, count = reward.count }
    end
  end
end

--- Advanced: The achievements `names` (`VR.Achievement.<Name>`, one or several that count the same) as one: { family, name =
--- the text id of its name, trophies = ids, levels = { { goal, rewards = { { id, count } }, tiers = { { trophy, tier } } } } };
--- nil and the reason when one cannot be shown so.
function M.joined(names)
  local out = { trophies = {}, levels = {} }
  local tiers = {}
  for _, name in ipairs(names) do
    local id = VRFW.ids.parse(name, { hash_names = true })   -- a mod file is read with its names resolved: the game's key
    local trophy = id and all()[id]
    if trophy == nil then return nil, tostring(name) .. " is not an achievement of the game" end
    if trophy.flag or #trophy.tiers == 0 then return nil, tostring(name) .. " has no number to reach" end
    out.family, out.name = out.family or trophy.family, out.name or trophy.name
    out.trophies[#out.trophies + 1] = id
    for i, tier in ipairs(trophy.tiers) do
      tiers[#tiers + 1] = { trophy = id, tier = i, goal = tier.goal, rewards = tier.rewards }
    end
  end
  if #tiers == 0 then return nil, "game names no achievement" end
  local levels = math.min(#tiers, LEVELS)
  local first = 1
  for i = 1, levels do
    local level = { rewards = {}, tiers = {} }
    for t = first, math.ceil(#tiers * i / levels) do
      local tier = tiers[t]
      level.goal = tier.goal
      level.tiers[#level.tiers + 1] = { trophy = tier.trophy, tier = tier.tier }
      add_rewards(level.rewards, tier.rewards)
      first = t + 1
    end
    out.levels[i] = level
  end
  return out
end

-- True when bit `tier` (1 = the first tier) of `mask` is on.
local function has_tier(mask, tier)
  return bit32.btest(mask, bit32.lshift(1, tier - 1))
end

--- Advanced: Where the save being played stands with `game` (M.joined): its number, how many levels it reached, and for
--- each level whether rewards of it wait for a claim.
function M.standing(game)
  local states, value = {}, 0
  for _, id in ipairs(game.trophies) do
    states[id] = VRFW.game_trophies.state(id)
    value = math.max(value, states[id] and states[id].value or 0)
  end
  local held, waits = 0, {}
  for i, level in ipairs(game.levels) do
    local reached, waiting = true, false
    for _, t in ipairs(level.tiers) do
      local state = states[t.trophy]
      local here = state ~= nil and has_tier(state.reached, t.tier)
      reached = reached and here
      waiting = waiting or here and not has_tier(state.claimed, t.tier)
    end
    if reached then held = i end
    waits[i] = reached and waiting
  end
  return value, held, waits
end

local SEASON_PRIZES = nil   -- item -> the achievement whose place in an online season gives it: read once

-- The prizes of the online seasons: each is for what one achievement counts.
local function season_prizes()
  if SEASON_PRIZES ~= nil then return SEASON_PRIZES end
  local key = VRFW.table_files.file_name(TABLE_STEM)
  local function list(name) return VRFW.table.raw(key, name) end
  local places, spans = list("SEASON_REWARD_SETTING_DATA"), list("SEASON_REWARD_SETTING_DATA_REF_SEASON_REWARD")
  local rewards, by_condition = list("SEASON_REWARD_SETTING_SEASON_REWARD"), {}
  for _, trophy in ipairs(IN_ORDER) do
    by_condition[trophy.condition] = by_condition[trophy.condition] or trophy
  end
  SEASON_PRIZES = {}
  for i, place in ipairs(places) do
    for _, reward in ipairs(rewards_of(rewards, spans[i])) do
      SEASON_PRIZES[reward.id] = SEASON_PRIZES[reward.id] or by_condition[place[1]]
    end
  end
  return SEASON_PRIZES
end

--- Advanced: The game's achievements on its own screen that give item `item` and still can, without those of `except` (id ->
--- true), in the game's order: { { title = its name, progress, goal, claim = its reward waits, flag = it has no number,
--- time = its goal is seconds } }.
function M.giving(item, except)
  local out, listed = {}, {}
  all()
  local function add(trophy, tier, state)
    listed[trophy.id] = true
    local goal = trophy.tiers[tier] and trophy.tiers[tier].goal or 0
    out[#out + 1] = { title = M.name(trophy), progress = math.min(state and state.value or 0, goal), goal = goal,
      claim = state ~= nil and has_tier(state.reached, tier), flag = trophy.flag, time = trophy.time }
  end
  for _, trophy in ipairs(IN_ORDER) do
    if trophy.shown and not except[trophy.id] then
      for tier, own in ipairs(trophy.tiers) do
        if gives(own.rewards, item) then
          local state = VRFW.game_trophies.state(trophy.id)
          if state == nil or not has_tier(state.claimed, tier) then
            add(trophy, tier, state)
            break
          end
        end
      end
    end
  end
  local season = season_prizes()[item]
  if season ~= nil and season.shown and not listed[season.id] then
    add(season, 1, VRFW.game_trophies.state(season.id))
    out[#out].claim = false       -- the season's result gives it, not the achievement's claim
  end
  return out
end

--- Advanced: Gives the rewards of `game` (M.joined) that wait for a claim; answers how many tiers were claimed.
function M.claim(game)
  local claimed = 0
  for _, id in ipairs(game.trophies) do claimed = claimed + VRFW.game_trophies.claim(id) end
  return claimed
end

local names, names_language = {}, nil   -- text id -> name, in the language they were read in

--- Advanced: The name of `game` (M.joined) in the game's language, in one line, with no tag of the game's texts (`<…>`) and no colon at its end.
function M.name(game)
  local language = VRFW.files.game_language() or "en"
  if names_language ~= language then names, names_language = {}, language end
  if names[game.name] == nil then
    local rows, why = VRFW.files.text_rows(VRFW.names.text_key(language, TEXT_TABLE), { game.name })
    local _, text = next(rows and rows[game.name] or {})
    if text == nil then
      VRFW.logger.new("game_achievements")("no name in", language, "for text", VRFW.ids.hex_text(game.name), tostring(why))
    end
    text = tostring(text or ""):gsub("\\n", " "):gsub("<[^<>]*>", ""):gsub("%s+", " "):gsub(" %)", ")")
    names[game.name] = (text:gsub("%s*:%s*$", ""):gsub("：$", ""))
  end
  return names[game.name]
end

return M
