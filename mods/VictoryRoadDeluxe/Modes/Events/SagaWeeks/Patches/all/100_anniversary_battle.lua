-- lua_patch.scope: every (registers watched flags at load)

-- Anniversary battle (the SagaWeeks folders (`<kind>/SagaWeeks/`)): the free-match class «Batalla de aniversario» ([defaults.match_difficulty] "VictoryRoadDeluxe.Anniversary" in options.toml) opens on a tab while a saga week of that tab runs and the rival difficulty is «Destin Must Lose»; this keeps the tabs' gate flags (Framework/Flags/anniversary_battle.toml).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.anniversary_battle == nil then
  local A = {
    CONFIG = "anniversary_battle.",                       -- [config.anniversary_battle] keys: rival_difficulty, tabs.<week id>
    GATE = "VictoryRoadDeluxe.AnniversaryBattle.",        -- + tab key: a tab's gate flag (the class's Gate)
    RIVAL_DIFFICULTY = "VictoryRoadDeluxe.rival_difficulty",  -- the Legendary AI row «Difficulty» of options.toml
    CONFIG_GET = VRFW.commands.VRFW_CONFIG_GET,
    OPTION_GET = VRFW.commands.VRFW_OPTION_GET,
  }

  -- The values at `key` of [config.anniversary_battle] (an array answers each item).
  local function config_values(key)
    local values = { VRFW.host.command(A.CONFIG_GET, "VictoryRoadDeluxe", A.CONFIG .. key) }
    if values[1] == false then
      return {}
    end
    return values
  end

  -- True while the rival difficulty is the one the battle needs.
  local function difficulty_fits()
    local wanted = config_values("rival_difficulty")[1]
    return wanted ~= nil and tonumber((VRFW.host.command(A.OPTION_GET, A.RIVAL_DIFFICULTY))) == tonumber(wanted)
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

  --- The anniversary battle of this menu VM: flags() answers the gate flags of today.
  VictoryRoadDeluxe.anniversary_battle = { flags = gate_flags }
  VRFW.flag_watch.watch(gate_flags)
end
