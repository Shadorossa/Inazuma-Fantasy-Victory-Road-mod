-- the saga weeks' start dates (Features/SagaWeeks/saga_weeks.toml) for the menus
-- The saga weeks' start dates (Features/SagaWeeks/saga_weeks.toml, type VictoryRoadDeluxe.SagaWeek) for the menus: CMND_VICTORYROADDELUXE_SAGA_WEEKS.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}

local info, warn = VRFW.logger("VictoryRoadDeluxe.SagaWeeks")

local TYPE = "VictoryRoadDeluxe.SagaWeek"
-- a start date is "MM-DD"
local START_PATTERN = "^(%d%d)%-(%d%d)$"

local WEEKS = nil

-- One declaration's week as { id, month, day }, or nil and why.
local function week_of(entry)
  if type(entry.id) ~= "string" or entry.id == "" then
    return nil, "no id"
  end
  local month, day = tostring(entry.start or ""):match(START_PATTERN)
  if month == nil then
    return nil, "start `" .. tostring(entry.start) .. "` is not MM-DD"
  end
  return { id = entry.id, month = tonumber(month), day = tonumber(day) }
end

local function weeks()
  if WEEKS ~= nil then
    return WEEKS
  end
  WEEKS = {}
  local files, notes = VRFW.declarations.tables(TYPE, "SagaWeek")
  for _, line in ipairs(notes) do warn(line) end
  for _, file in ipairs(files) do
    for _, entry in ipairs(file.value) do
      local week, why = week_of(entry)
      if week then
        WEEKS[#WEEKS + 1] = week
      else
        warn(string.format("mods/%s/%s: a saga week left out (%s)", tostring(file.mod), tostring(file.file), why))
      end
    end
  end
  info(string.format("saga weeks declared: %d", #WEEKS))
  return WEEKS
end

--- () -> { id, month, day, id, month, day, ... }: every declared saga week, in declaration order.
function VictoryRoadDeluxe.SagaWeeks()
  local out = {}
  for _, week in ipairs(weeks()) do
    out[#out + 1] = week.id
    out[#out + 1] = week.month
    out[#out + 1] = week.day
  end
  return out
end
