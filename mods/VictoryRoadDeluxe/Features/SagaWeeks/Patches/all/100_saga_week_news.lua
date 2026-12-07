-- lua_patch.scope: every (registers watched flags at load)

-- Saga weeks (the SagaWeeks folders (`<kind>/SagaWeeks/`)): VictoryRoadDeluxe.saga_weeks.active() answers the saga weeks of a UTC day, and each active week's «Información» banner flag (Menus/NewsEntries/saga_weeks.toml) is kept on while the week runs.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.saga_weeks == nil then
  local S = {
    DAYS = "saga_weeks.days",                         -- [config.saga_weeks] days: the length of a week
    FLAG = "VictoryRoadDeluxe.SagaWeek.",             -- + id: the week's banner flag (Framework/Flags/saga_weeks.toml)
    WEEKS = VRFW.commands.VICTORYROADDELUXE_SAGA_WEEKS,
    CONFIG_GET = VRFW.commands.VRFW_CONFIG_GET,
  }

  -- The declared weeks { id, month, day }, read once per VM.
  local declared
  local function weeks()
    if declared == nil then
      declared = {}
      local flat = VRFW.host.command(S.WEEKS)
      for i = 1, type(flat) == "table" and #flat - 2 or 0, 3 do
        declared[#declared + 1] = { id = flat[i], month = flat[i + 1], day = flat[i + 2] }
      end
    end
    return declared
  end

  -- The anniversary window of `week` on UTC day `day` (nil = today).
  local function window_of(week, days, day)
    return VRFW.daily.anniversary(week.month, week.day, days, day)
  end

  -- Today's weeks, kept for the UTC day they were read on (VRFW.daily.current, told by the daily feed): every menu
  -- opening asked each week's window again, 11 commands per call and several calls per opening (owner log
  -- 2026-12-06: 44-88 CMND_VRFW_DAILY_ANNIVERSARY per team dock, formation or plate opening).
  local today = { day = nil, weeks = nil }

  -- The weeks on UTC day `day` (nil = today), read from the game.
  local function read_all(day)
    local out, days = {}, VRFW.host.command(S.CONFIG_GET, "VictoryRoadDeluxe", S.DAYS)
    for _, week in ipairs(weeks()) do
      local window = window_of(week, days, day)
      local active = window ~= nil and window.active == true
      out[#out + 1] = { id = week.id, active = active, start = active and window.start or nil, start_label = active and window.start_label or nil }
    end
    return out
  end

  --- Every declared saga week on UTC day `day` (nil = today), in declaration order: { { id, active, start, start_label }, ... }.
  function S.all(day)
    if day ~= nil then
      return read_all(day)
    end
    local now = VRFW.daily.current("day")
    if now == nil then
      return read_all(nil)
    end
    if today.day ~= now then
      today.day, today.weeks = now, read_all(nil)
    end
    return today.weeks
  end

  --- The saga weeks active on UTC day `day` (nil = today), in declaration order: { { id, active, start, start_label }, ... }.
  function S.active(day)
    local out = {}
    for _, week in ipairs(S.all(day)) do
      if week.active then
        out[#out + 1] = week
      end
    end
    return out
  end

  -- { [banner flag] = on } of every declared week today.
  local function banner_flags()
    local flags = {}
    for _, week in ipairs(S.all()) do
      flags[S.FLAG .. week.id] = week.active
    end
    return flags
  end

  --- Saga weeks of this menu VM: active(day).
  VictoryRoadDeluxe.saga_weeks = S
  VRFW.flag_watch.watch(banner_flags)
end
