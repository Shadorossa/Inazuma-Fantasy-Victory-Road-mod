-- lua_patch.scope: used
if VRFW.match_rank == nil then
  local R = {
    OWNER = "VRFW",
    SAVE_GET = VRFW.commands.VRFW_SAVE_GET,
    SAVE_SET = VRFW.commands.VRFW_SAVE_SET,
    COUNT = VRFW.commands.VRFW_TEAM_MATCH_RANK_COUNT,           -- CMND_VRFW_TEAM_MATCH_RANK_COUNT
    GET = VRFW.commands.VRFW_TEAM_MATCH_RANK_GET,            -- CMND_VRFW_TEAM_MATCH_RANK_GET
    RANK_OF = VRFW.commands.VRFW_TEAM_MATCH_RANK_OF,         -- CMND_VRFW_TEAM_MATCH_RANK_OF (for, against, context, unranked)
    LEGACY = {[1] = "B", [2] = "A", [3] = "S"},
    CHAIN = "chain",              -- the rank context of a chain board's match tile
    ROUTE = "route",              -- the rank context of a Chronicle board row whose difficulty is Ranked
    list_cache = nil,
    by = nil,
  }
  --- Internal: Namespace: the match rank helpers of the menu VM.
  VRFW.match_rank = R

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.MatchRank")
    logger(...)
  end

  local function contexts_of(text)
    local set = {}
    for c in string.gmatch(type(text) == "string" and text or "", "[^,]+") do
      set[c] = true
    end
    return next(set) ~= nil and set or nil
  end

  --- Internal: The declared ranks, best first (read once per VM).
  function R.list()
    if R.list_cache ~= nil then
      return R.list_cache
    end
    R.list_cache, R.by = {}, {}
    local ok, n = VRFW.host.try_command(R.COUNT)
    n = ok and tonumber(n) or 0
    for i = 0, n - 1 do
      local okG, id, order, won, gf, mc, gd, badge, atlas, piece, text, contexts, option, at_least, multiplier = VRFW.host.try_command(R.GET, i)
      if okG and type(id) == "string" and id ~= "" then
        local r = {id = id, order = tonumber(order) or 0, won = won ~= 0, gf = tonumber(gf) or -1, mc = tonumber(mc) or -1,
                   gd = tonumber(gd) or -999, badge = badge or "", atlas = atlas or "", piece = piece or "", text = text or "",
                   contexts = contexts_of(contexts), option = option or "", at_least = tonumber(at_least) or 1,
                   multiplier = tonumber(multiplier) or 1}
        R.list_cache[#R.list_cache + 1] = r
        R.by[id] = r
      end
    end
    if #R.list_cache == 0 then
      log("no ranks declared (defaults\\match_rank.toml): wins are unranked")
    end
    return R.list_cache
  end

  --- Internal: Whether rank `r` is given in context `ctx` (a rank without Contexts: everywhere).
  function R.in_context(r, ctx)
    return r ~= nil and (r.contexts == nil or r.contexts[ctx] == true)
  end

  --- Internal: The declared ranks given in context `ctx`, best first.
  function R.list_in(ctx)
    local out = {}
    for _, r in ipairs(R.list()) do
      if R.in_context(r, ctx) then
        out[#out + 1] = r
      end
    end
    return out
  end

  --- Internal: The rank with Id `id`; nil when unknown.
  function R.by_id(id)
    R.list()
    return id ~= nil and R.by[id] or nil
  end

  --- Internal: The Order of a rank Id (0 = none / unknown).
  function R.order(id)
    local r = R.by_id(id)
    return r ~= nil and r.order or 0
  end

  --- Internal: The rank Id of an old numeric rank value; other values unchanged.
  function R.from_legacy(v)
    local n = tonumber(v)
    if n ~= nil then
      return R.LEGACY[n]
    end
    return v
  end

  --- Internal: The display label of a rank Id; "" for nil.
  function R.label(id)
    if id == nil then
      return ""
    end
    return string.match(id, "([^%.]+)$") or id
  end

  --- Internal: The rank Id for a match score (goals for, against) in context `ctx` (default chain), the lowest one of an
  --- `unranked` match; nil when no rank holds.
  --- The rule is the framework's one (CMND_VRFW_TEAM_MATCH_RANK_OF), the one the end-of-match drops test.
  function R.of(f, a, ctx, unranked)
    ctx = ctx or R.CHAIN
    f, a = tonumber(f) or -1, tonumber(a) or -1
    local list = R.list_in(ctx)
    if f < 0 or a < 0 then
      for i = #list, 1, -1 do
        local r = list[i]
        if r.gf < 0 and r.mc < 0 and r.gd <= -999 and r.option == "" then
          return r.id
        end
      end
      return list[#list] and list[#list].id or nil
    end
    local ok, id = VRFW.host.try_command(R.RANK_OF, f, a, ctx, unranked and 1 or 0)
    if ok and type(id) == "string" and id ~= "" then
      return id
    end
    return nil
  end

  --- Internal: The last match's rank Id in context `ctx` (default chain) and score (id, for, against).
  function R.last(ctx)
    local okF, f = VRFW.host.try_command(R.SAVE_GET, R.OWNER, "mr_last_for", -1)
    local okA, a = VRFW.host.try_command(R.SAVE_GET, R.OWNER, "mr_last_against", -1)
    f = okF and tonumber(f) or -1
    a = okA and tonumber(a) or -1
    local okU, unranked = VRFW.host.try_command(R.SAVE_GET, R.OWNER, "mr_last_unranked", 0)
    return R.of(f, a, ctx, okU and tonumber(unranked) == 1), f, a
  end

  --- Internal: The rank Id kept in the framework's save under `save_key`; nil = none recorded (or a rank no active mod
  --- declares any more).
  function R.kept(save_key)
    if type(save_key) ~= "string" then
      return nil
    end
    local ok, id = VRFW.host.try_command(R.SAVE_GET, R.OWNER, save_key, "")
    if not ok or type(id) ~= "string" or id == "" or R.by_id(id) == nil then
      return nil
    end
    return id
  end

  --- Internal: Keeps rank `id` under `save_key` when it beats the kept one (the one writer of a kept rank); answers the
  --- rank kept before it and whether `id` was written.
  function R.keep(save_key, id)
    local old = R.kept(save_key)
    if id ~= nil and type(save_key) == "string" and (old == nil or R.order(id) > R.order(old)) then
      VRFW.host.try_command(R.SAVE_SET, R.OWNER, save_key, id, 1)
      return old, true
    end
    return old, false
  end

  --- Internal: Keeps the last match's rank in context `ctx` under `save_key` when it beats the kept one; answers that
  --- rank Id (nil = no rank holds), the one kept before it and the score (for, against).
  function R.keep_last(save_key, ctx)
    local id, scored, conceded = R.last(ctx)
    local old = R.keep(save_key, id)
    return id, old, scored, conceded
  end

  --- Internal: The rank Id of context `ctx` (default chain) whose order matches the rounded average; nil when none does.
  --- `rounding` = "down" rounds the average down (the best rank only when every match has it), else to the nearest.
  function R.for_order(avg, ctx, rounding)
    avg = tonumber(avg) or 0
    local o = rounding == "down" and math.floor(avg + 1e-9) or math.floor(avg + 0.5)
    for _, r in ipairs(R.list_in(ctx or R.CHAIN)) do
      if r.order <= o then
        return r.id
      end
    end
    return nil
  end
end
