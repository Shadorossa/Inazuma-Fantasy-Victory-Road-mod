-- lua_patch.scope: lazy
-- The best rank of each free-match opponent and class (docs/framework/free-match-tabs.md section 8, «Rank hexagons»): a
-- class whose free_match difficulty declares Ranked or ShowRank records the rank of each win, kept per slot in the save
-- service (save keys fm_rank.<game>.<class>) at the match result, and a class with a RankBadge shows it in its hexagon
-- set. With the rule RankCascade a won rank also goes to the game's lower classes (section 8 «Cascade»).
if VRFW.free_match_rank == nil then
  local F = {
    CONTEXT = VRFW.match_difficulty.CONTEXT.free_match,
    CLEAR = VRFW.commands.GET_SOCCER_GAME_CLEAR_FLAG,   -- CMND_GET_SOCCER_GAME_CLEAR_FLAG (game, class) -> won
    RULES = VRFW.commands.VRFW_FM_RULES,                -- CMND_VRFW_FM_RULES: r[8] = RankCascade
    DIFFS = VRFW.commands.VRFW_FM_DIFFICULTIES,         -- CMND_VRFW_FM_DIFFICULTIES (game, all) -> ok, n, classes...
    CLASS = VRFW.commands.VRFW_FM_CLASS,                -- CMND_VRFW_FM_CLASS (class): r[8] = OrbRank
    -- The armed match, read by Features/FreeMatch/Scripts/free_match_rank.lua at the match result: its save key
    -- fm_rank.<game>.<class>, its rank context and the lower classes the rank cascades to.
    PENDING = "fm_rank.pending",
    PENDING_CONTEXT = "fm_rank.pending_context",
    PENDING_CASCADE = "fm_rank.pending_cascade",
  }
  --- Internal: Namespace: the ranks of the free-match wins.
  VRFW.free_match_rank = F

  local function store()
    return VRFW.save.open(VRFW.save.FRAMEWORK)
  end

  -- The save key of the best rank against free-match game `game` on class `d`; nil unless both are numbers.
  local function key(game, d)
    if type(game) ~= "number" or type(d) ~= "number" then
      return nil
    end
    return "fm_rank." .. string.format("%.0f", VRFW.ids.unsigned(game)) .. "." .. string.format("%.0f", d)
  end

  -- The orb rank of class `d` (its OrbRank, default the class number).
  local function orb_rank(d)
    local r = {funcLuaCommand(F.CLASS, d)}
    return r[1] == true and type(r[8]) == "number" and r[8] or d
  end

  -- With the free-match rule RankCascade, the lower classes of `game` below class `d` (lower OrbRank, gated classes
  -- included) that record ranks, as "<save key>=<rank context>" items joined by ";"; "" when none or the rule is off.
  local function cascade_targets(game, d)
    local rules = {funcLuaCommand(F.RULES)}
    if rules[1] ~= true or rules[8] ~= true then
      return ""
    end
    local r = {funcLuaCommand(F.DIFFS, game, 1)}
    if r[1] ~= true or type(r[2]) ~= "number" then
      return ""
    end
    local top, out = orb_rank(d), {}
    for i = 1, r[2] do
      local c = r[2 + i]
      local ctx = type(c) == "number" and c ~= d and VRFW.match_difficulty.rank_context(c, F.CONTEXT) or nil
      if ctx ~= nil and orb_rank(c) < top then
        out[#out + 1] = key(game, c) .. "=" .. ctx
      end
    end
    return table.concat(out, ";")
  end

  --- Internal: Arms the match the free-match list or class menu starts against game `game` on class `d`: its save key,
  --- its rank context and its cascade targets, so the match result records its rank (section 8 «Record»); a class
  --- without ranked wins clears the mark.
  function F.arm(game, d)
    local s = store()
    local ctx = type(game) == "number" and type(d) == "number" and VRFW.match_difficulty.rank_context(d, F.CONTEXT) or nil
    if ctx == nil then
      s.delete(F.PENDING)
      s.delete(F.PENDING_CONTEXT)
      s.delete(F.PENDING_CASCADE)
      return
    end
    s.set(F.PENDING, key(game, d))
    s.set(F.PENDING_CONTEXT, ctx)
    s.set(F.PENDING_CASCADE, cascade_targets(game, d))
  end

  --- Internal: The crc32 of the rank hexagon free-match game `game` shows on class `d` (its RankBadge set): the best
  --- rank's, the hexagon with a tick for a win with no rank recorded, else the empty one. With `cleared` (game, d) -> won
  --- given, the wins it answers show the hexagon with a tick and no rank. nil when the class declares no RankBadge.
  function F.badge(game, d, cleared)
    local prefix = VRFW.match_difficulty.rank_badge(F.CONTEXT, d)
    if prefix == nil or VRFW.rank_badge == nil then
      return nil
    end
    local best, won = nil, false
    if cleared ~= nil then
      won = cleared(game, d) == true
    else
      best = VRFW.match_rank.kept(key(game, d))
      won = best ~= nil or funcLuaCommand(F.CLEAR, game, d) == true
    end
    local sprite = VRFW.rank_badge.sprite(prefix, best, won)
    return sprite ~= nil and VRFW.ids.crc32(sprite) or nil
  end
end
