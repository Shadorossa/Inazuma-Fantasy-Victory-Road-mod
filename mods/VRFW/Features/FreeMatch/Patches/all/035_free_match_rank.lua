-- lua_patch.scope: lazy
-- The best rank of each free-match opponent and class (docs/framework/free-match-tabs.md section 8, «Rank hexagons»): a
-- class whose free_match difficulty declares Ranked or ShowRank records the rank of each win, kept per slot in the save
-- service (save keys fm_rank.<game>.<class>), and a class with a RankBadge shows it in its hexagon set. With the rule
-- RankCascade a won rank also goes to the game's lower classes (section 8 «Cascade»).
if VRFW.free_match_rank == nil then
  local F = {
    CONTEXT = VRFW.match_difficulty.CONTEXT.free_match,
    CLEAR = VRFW.commands.GET_SOCCER_GAME_CLEAR_FLAG,   -- CMND_GET_SOCCER_GAME_CLEAR_FLAG (game, class) -> won
    PENDING = "fm_rank.pending",          -- the save key of the match the list started: fm_rank.<game>.<class>
    LAST_WON = "mr_last_won",             -- the last match result (Features/MatchResults/Scripts/match_score.lua): won, game and difficulty
    LAST_GAME = "mr_last_game",
    LAST_DIFFICULTY = "mr_last_difficulty",
  }
  --- Internal: Namespace: the ranks of the free-match wins.
  VRFW.free_match_rank = F

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.FreeMatchRank")
    logger(...)
  end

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

  --- Internal: Marks the match the free-match list starts against game `game` on class `d`, so the list records its rank
  --- when it opens again; a class without ranked wins clears the mark.
  function F.arm(game, d)
    local s = store()
    if type(game) ~= "number" or type(d) ~= "number" or VRFW.match_difficulty.rank_context(d, F.CONTEXT) == nil then
      s.delete(F.PENDING)
      return
    end
    s.set(F.PENDING, key(game, d))
  end

  --- Internal: Records the rank of the marked match when the last match result is its win and the rank beats the recorded
  --- one; the mark is cleared either way. Call: when the free-match list opens.
  function F.take()
    local s = store()
    local pending = s.get(F.PENDING, "")
    if type(pending) ~= "string" or pending == "" then
      return
    end
    s.delete(F.PENDING)
    local game, d = s.get(F.LAST_GAME, -1), s.get(F.LAST_DIFFICULTY, -1)
    if s.get(F.LAST_WON, false) ~= true or type(game) ~= "number" or type(d) ~= "number" or key(game, d) ~= pending then
      log("free match", pending, "not won (last result: game", tostring(game), "difficulty", tostring(d), ")")
      return
    end
    local ctx = VRFW.match_difficulty.rank_context(d, F.CONTEXT)
    if ctx == nil or VRFW.match_rank == nil then
      return
    end
    local id, old, scored, conceded = VRFW.match_rank.keep_last(pending, ctx)
    log("won free match", pending, "score", scored, conceded, "rank", tostring(id), "best before", tostring(old))
    if id ~= nil then
      F.cascade(game, d)
    end
  end

  --- Internal: With the free-match rule RankCascade, gives every lower class of game `game` (lower OrbRank, gated classes
  --- included) that records ranks at least the best rank kept on class `d`: the best rank its own context gives whose
  --- Order is not above it; a better rank a lower class keeps stays. Only the saved rank changes (no reward, no clear bit).
  --- Call: after class `d`'s rank is kept (F.take, the free-match list's OnInit: VRFW.free_match is loaded).
  function F.cascade(game, d)
    local fm = VRFW.free_match
    local rules = fm.rules()
    local best = VRFW.match_rank.kept(key(game, d))
    if rules == nil or not rules.cascade or best == nil then
      return
    end
    local order, top = VRFW.match_rank.order(best), fm.orb_rank(d)
    for _, c in ipairs(fm.won_classes(game) or {}) do
      local ctx = VRFW.match_difficulty.rank_context(c, F.CONTEXT)
      if c ~= d and ctx ~= nil and fm.orb_rank(c) < top then
        local give = VRFW.match_rank.for_order(order, ctx, "down")
        local before, written = VRFW.match_rank.keep(key(game, c), give)
        log("rank cascade", key(game, d), best, "to", key(game, c), tostring(give), "written", tostring(written), "kept before", tostring(before))
      end
    end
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
