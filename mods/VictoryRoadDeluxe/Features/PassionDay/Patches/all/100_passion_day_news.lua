-- lua_patch.scope: every (registers watched flags at load)

-- Passion Day (the PassionDay folders (`<kind>/PassionDay/`)): its «Información» banner flag (Features/PassionDay/passion_day.toml) is kept on while today is the day [config.passion_day] schedules.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.passion_day_news == nil then
  local P = {
    CONFIG = "passion_day.",                          -- the [config.passion_day] keys: rule, seed
    FLAG = "VictoryRoadDeluxe.PassionDay",            -- the banner flag (Features/PassionDay/passion_day.toml)
  }

  local function config_value(key)
    return VRFW.host.config_or_warn("VictoryRoadDeluxe", P.CONFIG .. key)
  end

  -- { [banner flag] = today is the Passion Day }.
  local function banner_flags()
    local day = VRFW.daily.scheduled(config_value("rule"), config_value("seed"))
    return { [P.FLAG] = day ~= nil and day.today }
  end

  --- The Passion Day banner of this menu VM.
  VictoryRoadDeluxe.passion_day_news = { flags = banner_flags }
  VRFW.flag_watch.watch(banner_flags)
end
