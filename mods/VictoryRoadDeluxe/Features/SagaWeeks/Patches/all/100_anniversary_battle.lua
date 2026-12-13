-- lua_patch.scope: every (registers watched flags at load)

-- Anniversary battle (the SagaWeeks folders (`<kind>/SagaWeeks/`)): the free-match class «Batalla de aniversario» ([defaults.match_difficulty] "VictoryRoadDeluxe.Anniversary" in options.toml) opens on a tab while a saga week of that tab runs and the rival difficulty is «Destin Must Lose»; this keeps the tabs' gate flags (Features/SagaWeeks/anniversary_battle.toml).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.anniversary_battle == nil then
  local A = {
    CONFIG = "anniversary_battle.",                       -- [config.anniversary_battle] keys: rival_difficulty, tabs.<week id>
    GATE = "VictoryRoadDeluxe.AnniversaryBattle.",        -- + tab key: a tab's gate flag (the class's Gate)
    RIVAL_DIFFICULTY = "VictoryRoadDeluxe.rival_difficulty",  -- the row «Rival difficulty» of options.toml
    OPTION_GET = VRFW.commands.VRFW_OPTION_GET,
  }

  -- The values at `key` of [config.anniversary_battle] (an array answers each item); none for a week without tabs.
  local function config_values(key)
    return { VRFW.host.config_optional("VictoryRoadDeluxe", A.CONFIG .. key) }
  end

  -- The rival difficulty the battle needs and the one set now.
  local function difficulty()
    return VRFW.host.config_or_warn("VictoryRoadDeluxe", A.CONFIG .. "rival_difficulty", "number"), tonumber((VRFW.host.command(A.OPTION_GET, A.RIVAL_DIFFICULTY)))
  end

  -- True while the rival difficulty is the one the battle needs.
  local function difficulty_fits()
    local wanted, set = difficulty()
    return wanted ~= nil and set == wanted
  end

  --- { [gate flag] = open } of every tab a saga week names: open while one of its weeks runs today and the difficulty fits.
  local function gate_flags()
    local flags, fits = {}, difficulty_fits()
    for _, week in ipairs(VictoryRoadDeluxe.saga_weeks.all()) do
      for _, tab in ipairs(config_values("tabs." .. week.id)) do
        local flag = A.GATE .. tostring(tab)
        flags[flag] = flags[flag] == true or (fits and week.active)
      end
    end
    return flags
  end

  --- { wanted, set, weeks = { running week ids }, open = { tab keys whose gate is open } }: why the gates are what they
  --- are today (the class menu's log line).
  local function state()
    local wanted, set = difficulty()
    local out = { wanted = wanted, set = set, weeks = {}, open = {} }
    for _, week in ipairs(VictoryRoadDeluxe.saga_weeks.all()) do
      if week.active then
        out.weeks[#out.weeks + 1] = week.id
      end
    end
    for flag, on in pairs(gate_flags()) do
      if on then
        out.open[#out.open + 1] = flag:sub(#A.GATE + 1)
      end
    end
    table.sort(out.open)
    return out
  end

  --- The anniversary battle of this menu VM: flags() answers the gate flags of today, state() why.
  VictoryRoadDeluxe.anniversary_battle = { flags = gate_flags, state = state }
  VRFW.flag_watch.watch(gate_flags)
end
