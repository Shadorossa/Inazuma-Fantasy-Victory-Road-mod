-- Discord Rich Presence (docs/framework/discord-presence.md): the match HUD tells the presence the scoreboard's two team
-- names, the match phase, the clock's minute, the shoot-out goals and the two teams' levels when the game sets the
-- scoreboard up, writes a score, swaps the half icon or writes a new clock minute (the game's own calls; the goals and
-- the user's side are read by the framework from the match), and the online rival's name when the match is online.
-- CMND_VRFW_DISCORD_MATCH (own team, rival team, phase, minute, shoot-out goals for, against, level team 0, team 1).
do
  local MATCH = VRFW.commands.VRFW_DISCORD_MATCH
  local ONLINE_STATE = VRFW.commands.VRFW_NATIVE_ONLINE_STATE
  local TEAM_INFO = VRFW.commands.GET_SOCCER_TEAM_INFO
  local TEAM_INFO_LEVEL = 2
  -- the native online roles of a player in an online match (CMND_VRFW_NATIVE_ONLINE_STATE)
  local ONLINE_ROLES = { host = true, guest = true, observer = true }
  local SHOOTOUT_PHASE = 5
  local UNKNOWN = -1
  local FEED = "VRFW.rule_engine.shootout"
  local setup = SetupScoreBoard
  local set_score = SetScore
  local set_half = SwapLayerGamePhaseHalfIconTex
  local set_time = SetGameTime
  local team_name = GetTextTeamName

  if type(setup) == "function" and type(set_score) == "function" and type(set_half) == "function" and type(team_name) == "function" then
    local phase, minute, pk_for, pk_against = 0, UNKNOWN, UNKNOWN, UNKNOWN

    local function level(team)
      local ok, has, lv = pcall(funcLuaCommand, TEAM_INFO, TEAM_INFO_LEVEL, team)
      return (ok and has and tonumber(lv)) or UNKNOWN
    end

    local function report()
      VRFW.host.command(MATCH, team_name(true), team_name(false), phase, minute, pk_for, pk_against, level(0), level(1))
    end

    -- The online rival's name (the scoreboard's user name), or no online line offline.
    local function report_online()
      local ok, state = pcall(funcLuaCommand, ONLINE_STATE)
      if ok and ONLINE_ROLES[state] and type(GetTextUsername) == "function" then
        local named, rival = pcall(GetTextUsername, false)
        if named and rival ~= nil and rival ~= "" then
          VRFW.discord.status("online", "online", rival)
          return
        end
      end
      VRFW.discord.clear("online")
    end

    local function after(...)
      report()
      return ...
    end

    SetupScoreBoard = function(...)
      phase, minute, pk_for, pk_against = 0, UNKNOWN, UNKNOWN, UNKNOWN
      local r = table.pack(setup(...))
      report()
      report_online()
      return table.unpack(r, 1, r.n)
    end
    VRFW.host.record_wrapper(SetupScoreBoard, setup)

    SetScore = function(...)
      return after(set_score(...))
    end
    VRFW.host.record_wrapper(SetScore, set_score)

    SwapLayerGamePhaseHalfIconTex = function(now, ...)
      phase = tonumber(now) or 0
      return after(set_half(now, ...))
    end
    VRFW.host.record_wrapper(SwapLayerGamePhaseHalfIconTex, set_half)

    -- The game sends the clock to the scoreboard as it runs: only a new minute is reported.
    if type(set_time) == "function" then
      local function after_clock(m, ...)
        local now = tonumber(m)
        if now ~= nil and now ~= minute then
          minute = now
          report()
        end
        return ...
      end
      SetGameTime = function(m, ...)
        return after_clock(m, set_time(m, ...))
      end
      VRFW.host.record_wrapper(SetGameTime, set_time)
    end

    -- The shoot-out feed: (kicks, next, user goals, rival goals, ...); empty = no shoot-out.
    local function heard(kicks, next_kick, goals_for, goals_against)
      if goals_for == nil then
        pk_for, pk_against = UNKNOWN, UNKNOWN
        return
      end
      phase, pk_for, pk_against = SHOOTOUT_PHASE, tonumber(goals_for) or 0, tonumber(goals_against) or 0
      report()
    end

    -- Subscribes at the script's OnInit: the engine registers funcLuaCommand only after the menu chunk ran.
    VRFW.host.wrap_once("OnInit", "VRFW.discord_presence_shootout", function(game_init, ...)
      local r = table.pack(game_init(...))
      if not VRFW.menu_event.listen(FEED, "VRFW.discord_presence", heard) then
        VRFW.logger.new("VRFW discord_presence")("the shoot-out feed does not reach this menu: no shoot-out line on Discord")
      end
      return table.unpack(r, 1, r.n)
    end)
  else
    VRFW.logger.new("VRFW discord_presence")("the scoreboard functions are missing: no match line on Discord")
  end
end
