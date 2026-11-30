-- The special move level settings: [config.hissatsu_levels] of the mod, checked, and the game profile's grade limit.

local info, warn, err = VRFW.logger("VictoryRoadDeluxe.hissatsu_levels")

local SECTION = "hissatsu_levels."
local MS_PER_SECOND = 1000

-- one value of [config.hissatsu_levels], checked against the default and the range
local function setting(name, default, min, max)
  return VRFW.config(SECTION .. name, default, min, max)
end

-- the use thresholds, or nil and the reason they cannot be used
local function thresholds(rank_max)
  local list = setting("thresholds", {})
  if type(list) ~= "table" or #list == 0 or #list > rank_max - 1 then
    return nil, string.format("%d thresholds (need 1..%d)", type(list) == "table" and #list or 0, rank_max - 1)
  end
  local out = {}
  for i, v in ipairs(list) do
    local n = tonumber(v)
    if n == nil or n ~= math.floor(n) or n < 1 then return nil, string.format("threshold %d is not a whole number of 1 or more", i) end
    if i > 1 and n <= out[i - 1] then return nil, "the thresholds are not strictly increasing" end
    out[i] = n
  end
  return out
end

-- the count words of a family: performed or won
local COUNT_WORDS = { performed = true, won = true }

-- the families (name -> kind words) and when each counts (name -> word), or nil and the reason they cannot be used
local function families()
  local fam, on = setting("families", {}), setting("count_on", {})
  if type(fam) ~= "table" or type(on) ~= "table" then return nil, nil, "families / count_on are not tables" end
  local kinds, counts = {}, {}
  for name, list in pairs(fam) do
    if type(list) ~= "table" then return nil, nil, "family " .. tostring(name) .. " is not a list of move kinds" end
    if not COUNT_WORDS[on[name]] then return nil, nil, "family " .. tostring(name) .. " has no count_on word (performed / won)" end
    kinds[name], counts[name] = list, on[name]
  end
  for name in pairs(on) do
    if kinds[name] == nil then return nil, nil, "count_on names family " .. tostring(name) .. ", which has no kinds" end
  end
  return kinds, counts
end

-- an item key of the settings as its id, 0 when none is set
local function item_id(name)
  return VRFW.ids.parse(setting(name, ""), { hash_names = true }) or 0
end

-- every setting checked once; nil when the levels cannot run
local function load()
  local rank_max = VRFW.hissatsu_evolutions.rank_max()
  if not rank_max then
    err("the game profile has no last move grade (Skill.RankMax): special move levels off")
    return nil
  end
  local list, why = thresholds(rank_max)
  if not list then
    err("[config.hissatsu_levels] thresholds invalid (" .. why .. "): special move levels off")
    return nil
  end
  local kinds, counts, fwhy = families()
  if not kinds then
    err("[config.hissatsu_levels] " .. fwhy .. ": special move levels off")
    return nil
  end
  local s = {
    rank_max = rank_max,
    families = kinds,
    count_on = counts,
    thresholds = list,
    recast_per_grade = setting("recast_per_grade", 0.025, 0, 1),
    banner = setting("banner", true),
    banner_ms = setting("banner_seconds", 8, 1, 60) * MS_PER_SECOND,
    banner_queue = setting("banner_queue", 16, 1, 64),
    raise_item = item_id("raise_item"),
    last_grade_item = item_id("last_grade_item"),
    retired_raise_item = item_id("retired_raise_item"),
    grade_colors = setting("grade_colors", {}),
    match_gap_ms = setting("match_gap_seconds", 30, 1, 600) * MS_PER_SECOND,
    log_lines = setting("log_lines", 24, 0, 1000),
    learnable_table = setting("learnable_table", ""),
    learnable_columns = setting("learnable_columns", {}),
    skill_table = setting("skill_table", ""),
    skill_id_column = setting("skill_id_column", ""),
  }
  if type(s.grade_colors) ~= "table" then
    warn("[config.hissatsu_levels] grade_colors is not a list: no grade colours")
    s.grade_colors = {}
  end
  info(string.format("thresholds [%s], last grade +%d (last grade item only), recast +%.1f %% per grade, items: raise %s, last grade %s",
    table.concat(list, ", "), rank_max,
    s.recast_per_grade * 100, VRFW.ids.hex_text(s.raise_item), VRFW.ids.hex_text(s.last_grade_item)))
  return s
end

return load() or false
