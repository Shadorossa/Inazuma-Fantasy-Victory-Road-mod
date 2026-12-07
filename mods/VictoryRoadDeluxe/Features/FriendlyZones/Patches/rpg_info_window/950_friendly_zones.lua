-- The talk to a pachanga NPC in the South Cirrus school (Modes/SouthCirrus) ([[VRFW.Menu.ScenePeopleSource]] talk of
-- Modes/SouthCirrus/Menus/school_pachangas.toml), run by the field HUD in a coroutine: each NPC is the leader of one
-- scout pachanga; the question «play a pachanga against <leader> (Lv. N)?», then the pachanga's match: its five at its
-- level, its zone's stadium and music, the user's pachanga team (chosen in «Team Roster»). The match returns to the
-- title, which walks back into the school where the walker stood (no in-memory return yet); No and the walker walks on.
-- The pachangas are Scripts/friendly_zones.lua's; the won mark is kept there when the match is judged.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VRFW.host ~= nil and VictoryRoadDeluxe.FriendlySchool == nil then
  local S = {
    OF = VRFW.commands.VICTORYROADDELUXE_FRIENDLY_OF,              -- (key) -> team, level, stadium, music, leader name, won
    ARM = VRFW.commands.VICTORYROADDELUXE_FRIENDLY_ARM,            -- (key) -> true
    BASE = VRFW.commands.VICTORYROADDELUXE_FRIENDLY_BASE,          -- (team level) -> true
    TEAM_LEVEL = VRFW.commands.VRFW_TEAM_LEVEL,                    -- (team, game, difficulty, level) -> ok, why
    FRIENDLY = "friendly_zone_match",                              -- Features/Friendlies/friendly_zone_match.toml
    FRIENDLY_TEAM = "friendly_zone_match_active_team",             -- the same with the active match team
    GAME = VRFW.crc32("sbtl_rojiura_01"),                          -- the street-match game whose rival level is set
    DIFFICULTY = 1,                                                -- the difficulty of that game for the rival
    START_NO_TEAM = 4,                                             -- the match start's refusal «no complete five»
    NO_STADIUM = 0,
    NO_MUSIC = 0,
    NO_TEAM_TEXT = VRFW.crc32("friendly_zone_list_no_team"),       -- menu_text: the «no 5v5 team» notice
    ASK_TEXT = VRFW.crc32("friendly_npc_ask"),                     -- menu_text: «Pachanga against {1} (Lv. {2})?»
  }
  --- Namespace: the pachanga NPCs of the school hub (the FriendlyZones folders (`<kind>/FriendlyZones/`)).
  VictoryRoadDeluxe.FriendlySchool = S

  function S.log(...)
    VRFW.host.command(VRFW.commands.VRFW_LOG, "VictoryRoadDeluxe school pachangas", ...)
  end

  function S.explain(why)
    if tonumber(why) ~= S.START_NO_TEAM then return end
    local t = VRFW.host.text(S.NO_TEAM_TEXT)
    if t ~= "" and VRFW.question.notice ~= nil and VRFW.host.in_coroutine() then
      pcall(VRFW.question.notice, t)
    end
  end

  function S.team_set()
    return VRFW.match_start.pachanga_team(S.FRIENDLY_TEAM)
  end

  --- Starts pachanga `key`: its five at the pachanga's level, the zone's stadium and music (as on the Chronicle board).
  function S.play(key)
    if VRFW.match_start == nil or VRFW.match_start.start == nil then return false, "no match start service" end
    local team, level, stadium, music = VRFW.host.command(S.OF, key)
    if team == nil then return false, "unknown friendly" end
    if type(level) == "number" then
      local ok_level, why_level = VRFW.host.command(S.TEAM_LEVEL, team, S.GAME, S.DIFFICULTY, level)
      S.log("level", key, level, tostring(ok_level), tostring(why_level))
    end
    if VRFW.host.command(S.ARM, key) ~= true then return false, "unknown friendly" end
    S.log("play", key, "team", team, "stadium", stadium, "music", music)
    local overrides = {{"teams.rival.team", team}}
    if music ~= S.NO_MUSIC then overrides[#overrides + 1] = {"music.set", music} end
    return VRFW.match_start.start{
      friendly = S.FRIENDLY, game = S.GAME, difficulty = S.DIFFICULTY, set = S.team_set,
      stadium = (stadium ~= S.NO_STADIUM) and stadium or nil, rival = team, overrides = overrides, black = false,
      on_failed = function(why)
        S.log("start failed", key, tostring(why))
        S.explain(why)
      end,
    }
  end

  --- The talk to a pachanga NPC (the people source's talk, with his pachanga's key): the question, then its match.
  --- Call: in a coroutine of the field HUD's frames.
  function S.talk(key)
    key = tostring(key)
    -- the levels scale with the user's active team (FriendlyLevel scale "team")
    if VRFW.recruit ~= nil and VRFW.recruit.team_level ~= nil then
      VRFW.host.command(S.BASE, VRFW.recruit.team_level())
    end
    local team, level, _, _, name = VRFW.host.command(S.OF, key)
    if team == nil then
      S.log("talk", key, "is no friendly")
      return
    end
    local ask = VRFW.text_fold.fill_template(VRFW.host.text(S.ASK_TEXT), tostring(name or ""), math.floor(tonumber(level) or 0))
    if VRFW.question == nil or VRFW.question.ask == nil or not VRFW.question.ask(ask) then
      S.log("talk", key, "not played")
      return
    end
    local ok, why = S.play(key)
    if ok ~= true then
      S.log("play", key, "refused", tostring(why))
      S.explain(why)
    end
  end
end
