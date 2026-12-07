
VictoryRoadDeluxe = VictoryRoadDeluxe or {}

local info, warn = VRFW.logger("VictoryRoadDeluxe.UniverseDays")

local TYPE = "VictoryRoadDeluxe.UniverseDay"
local SCHEMA_VERSION = 1

local GROUPS = nil

local function groups()
  if GROUPS ~= nil then
    return GROUPS
  end
  GROUPS = {}
  for _, file in ipairs(VRFW.files.declarations(TYPE)) do
    local data = type(file.data) == "table" and file.data or {}
    if data.type ~= TYPE or tonumber(data.schema) ~= SCHEMA_VERSION then
      warn(string.format("mods/%s/%s: type %s schema %s is not %s schema %d: file left out", tostring(file.mod), tostring(file.file), tostring(data.type), tostring(data.schema), TYPE, SCHEMA_VERSION))
    else
      local own = type(data.VictoryRoadDeluxe) == "table" and data.VictoryRoadDeluxe.UniverseDay or nil
      for _, group in ipairs(type(own) == "table" and own or {}) do
        if type(group.group) == "string" and type(group.flags) == "table" and #group.flags > 0 then
          local flags, order = {}, {}
          for i, name in ipairs(group.flags) do
            flags[i] = VRFW.crc32(name)
            order[i] = i
          end
          GROUPS[#GROUPS + 1] = { name = group.group, flags = flags, rule = { pool = order, salt = "VictoryRoadDeluxe.universe_day." .. group.group } }
        end
      end
    end
  end
  info(string.format("daily groups declared: %d", #GROUPS))
  return GROUPS
end

function VictoryRoadDeluxe.UniverseDay(day)
  local out = {}
  day = math.floor(tonumber(day) or 0)
  for _, group in ipairs(groups()) do
    -- the walk through the pool is fixed per pool size, so the generator is seeded with the pool size, not the day
    local on = VRFW.random(VRFW.daily.seed(group.rule, #group.rule.pool)):cycle(group.rule.pool, day)
    for i, flag in ipairs(group.flags) do
      out[#out + 1] = flag
      out[#out + 1] = i == on and 1 or 0
    end
  end
  return out
end
