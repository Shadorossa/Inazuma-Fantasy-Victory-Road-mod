-- The free match's class menu: one log line per opening saying whether the anniversary battle (the SagaWeeks folders
-- (`<kind>/SagaWeeks/`), class Id "VictoryRoadDeluxe.Anniversary" of options.toml) is offered on this match, and why
-- not: the match has no row of that class, no saga week of its tab runs today, the rival difficulty is not the one the
-- battle needs, or no tab that lists the match has its gate open. Written when the class cards open: the offered
-- classes are read there (VRFW.free_match_classes.list), after OnInit.
if VRFW.host ~= nil then
  local ID = "VictoryRoadDeluxe.Anniversary"                     -- the class's MatchDifficulty Id (options.toml)
  local DIFFS = VRFW.commands.VRFW_FM_DIFFICULTIES               -- CMND_VRFW_FM_DIFFICULTIES (game, all) -> ok, n, classes...
  local logger

  -- The classes of `game` (`all` = 1: the gated ones whose gate is closed too) as a set and a text.
  local function classes(game, all)
    local r, set = { VRFW.host.command(DIFFS, game, all) }, {}
    local n = r[1] == true and tonumber(r[2]) or 0
    for i = 1, n do
      set[r[2 + i]] = true
    end
    return set, "[" .. table.concat(r, ", ", 3, 2 + n) .. "]"
  end

  local function why(game)
    local class = VRFW.match_difficulty.by_id(ID, "free_match")
    if class == nil then
      return "the class " .. ID .. " does not exist (free_match)"
    end
    local d = class.difficulty
    local offered, offered_text = classes(game, 0)
    local all, all_text = classes(game, 1)
    local head = string.format("match %s, class %d, offered %s, with closed gates %s: ", VRFW.ids.hex_text(game), d, offered_text, all_text)
    if offered[d] then
      return head .. "offered"
    end
    if not all[d] then
      return head .. "not offered: this match has no row of the class"
    end
    local s = VictoryRoadDeluxe.anniversary_battle.state()
    local weeks = #s.weeks > 0 and table.concat(s.weeks, ", ") or "none"
    if #s.weeks == 0 then
      return head .. "not offered: no saga week runs today"
    end
    if s.wanted == nil or s.set ~= s.wanted then
      return head .. string.format("not offered: rival difficulty %s, the battle needs %s (weeks running: %s)", tostring(s.set), tostring(s.wanted), weeks)
    end
    return head .. string.format("not offered: no tab that lists this match has its gate open; open tab gates: %s (weeks running: %s)",
      #s.open > 0 and table.concat(s.open, ", ") or "none", weeks)
  end

  local CARDS = VRFW.ids.crc32("vsroute01_21_sub_list")          -- the class cards' layer
  local written = false                                           -- one line per opening (one VM per opening)

  VRFW.host.wrap_once("OnOpenLayer", "VictoryRoadDeluxe.anniversary_battle_log", function(open, a1, ...)
    local r = table.pack(open(a1, ...))
    if a1 == CARDS and not written then
      written = true
      logger = logger or VRFW.logger.new("VictoryRoadDeluxe anniversary_battle")
      local game = VRFW.free_match_classes and VRFW.free_match_classes.game
      if type(game) ~= "number" then
        logger("no match read: VRFW.free_match_classes.game = " .. tostring(game))
      elseif VictoryRoadDeluxe == nil or VictoryRoadDeluxe.anniversary_battle == nil then
        logger("match " .. VRFW.ids.hex_text(game) .. ": VictoryRoadDeluxe.anniversary_battle is not loaded in this menu")
      else
        local ok, line = pcall(why, game)
        logger(ok and line or ("error: " .. tostring(line)))
      end
    end
    return table.unpack(r, 1, r.n)
  end)
end
