-- lua_patch.scope: lazy
if VRFW.match_difficulty == nil then
  local D = {
    COUNT = VRFW.commands.VRFW_TEAM_DIFFICULTY_COUNT,          -- CMND_VRFW_TEAM_DIFFICULTY_COUNT
    GET = VRFW.commands.VRFW_TEAM_DIFFICULTY_GET,            -- CMND_VRFW_TEAM_DIFFICULTY_GET
    CLASS = VRFW.commands.VRFW_FM_CLASS,                     -- CMND_VRFW_FM_CLASS
    CONTEXTS = {"route", "gate", "chain", "free_match"},     -- the contexts that have difficulties
    sets = {},
    lists = {},
    orbs = {},
  }
  --- Advanced: State of the match difficulty extension.
  VRFW.match_difficulty = D
  --- Internal: The difficulty contexts by name (`CONTEXT.free_match` = "free_match"), one per entry of CONTEXTS.
  D.CONTEXT = {}
  for _, context in ipairs(D.CONTEXTS) do
    D.CONTEXT[context] = context
  end

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.MatchDifficulty")
    logger(...)
  end

  local function load(ctx)
    if D.sets[ctx] ~= nil then
      return
    end
    local ok, n = pcall(funcLuaCommand, D.COUNT, ctx)
    n = ok and tonumber(n) or -1
    if n < 0 then
      D.sets[ctx], D.lists[ctx] = false, {}
      return
    end
    local set, list = {}, {}
    for i = 0, n - 1 do
      local okG, d, id, level, atlas, sprite, ranked, no_challenges, own_clear, show_rank, rank_badge = pcall(funcLuaCommand, D.GET, ctx, i)
      d = okG and tonumber(d) or nil
      if d ~= nil then
        set[d] = true
        list[#list + 1] = {difficulty = d, id = id or "", level = tonumber(level) or -1, atlas = atlas or "", sprite = sprite or "",
                           ranked = ranked == true, no_challenges = no_challenges == true,
                           own_clear = own_clear == true, show_rank = show_rank == true,
                           rank_badge = type(rank_badge) == "string" and rank_badge ~= "" and rank_badge or nil}
      end
    end
    D.sets[ctx], D.lists[ctx] = set, list
    log(ctx, n)
  end

  --- Advanced: The difficulty set of context ctx; nil when none is declared.
  function D.set(ctx)
    load(ctx)
    return D.sets[ctx] or nil
  end

  --- Advanced: Does difficulty d exist in context ctx (true when nothing is declared).
  function D.exists(ctx, d)
    local s = D.set(ctx)
    return s == nil or s[d] == true
  end

  --- Internal: The declared difficulties of context ctx, in order.
  function D.list(ctx)
    load(ctx)
    return D.lists[ctx]
  end

  --- Internal: Difficulty d as context ctx declares it (its Id, level, badge, flags); nil when it does not exist there.
  function D.of(ctx, d)
    for _, m in ipairs(D.list(ctx)) do
      if m.difficulty == d then
        return m
      end
    end
    return nil
  end

  --- Advanced: Are the board rows of difficulty d ranked (Ranked = true, route context)?
  function D.ranked(d)
    local m = D.of("route", d)
    return m ~= nil and m.ranked
  end

  --- Advanced: Do the board rows of difficulty d record and show their best rank (Ranked or ShowRank) in context ctx (default "route"; "gate" for a gate piece's rows)?
  function D.show_rank(d, ctx)
    local m = D.of(ctx or "route", d)
    return m ~= nil and (m.ranked or m.show_rank)
  end

  --- Advanced: The rank context of a won row of difficulty d in context ctx (default "route"): ctx for a Ranked one, "" for a ShowRank one (only the ranks without Contexts), nil when its rows are not ranked.
  function D.rank_context(d, ctx)
    ctx = ctx or "route"
    local m = D.of(ctx, d)
    if m == nil then
      return nil
    end
    if m.ranked then
      return ctx
    end
    return m.show_rank and "" or nil
  end

  --- Advanced: The rank hexagon sprite prefix of difficulty d in context ctx (its RankBadge); nil when it declares none.
  function D.rank_badge(ctx, d)
    local m = D.of(ctx, d)
    return m ~= nil and m.rank_badge or nil
  end

  --- Advanced: The difficulty with Id `id` (its MatchDifficulty table key) in context ctx (default "route"); nil when it does not exist there.
  function D.by_id(id, ctx)
    for _, m in ipairs(D.list(ctx or "route")) do
      if m.id == id then
        return m
      end
    end
    return nil
  end

  --- Advanced: Do the board rows of difficulty d keep clear records of their own (OwnClearBit = true, route context)?
  function D.own_clear(d)
    local m = D.of("route", d)
    return m ~= nil and m.own_clear
  end

  --- Advanced: Does no match challenge apply on difficulty d's rows (NoChallenges = true, in any context)?
  function D.no_challenges(d)
    for _, ctx in ipairs(D.CONTEXTS) do
      local m = D.of(ctx, d)
      if m ~= nil and m.no_challenges then
        return true
      end
    end
    return false
  end

  --- Advanced: The clear orb sprite crc32 of free-match class d on game `game` (its own Orb, else the class's), nil = none declared; read once.
  function D.class_orb(game, d)
    if type(game) ~= "number" or type(d) ~= "number" then
      return nil
    end
    local per_game = D.orbs[game]
    if per_game == nil then
      per_game = {}
      D.orbs[game] = per_game
    end
    local orb = per_game[d]
    if orb == nil then
      local r = {VRFW.host.command(D.CLASS, d, game)}
      orb = r[1] == true and type(r[7]) == "number" and r[7] ~= 0 and r[7] or false
      per_game[d] = orb
    end
    return orb or nil
  end
end
