-- lua_patch.scope: lazy
-- The rank hexagons (docs/framework/match-difficulties.md, RankBadge): the sprite a difficulty's hexagon set shows for a
-- best rank, for a win with no rank recorded and for no win; the last two suffixes are VRFW [config.rank_badge].
if VRFW.rank_badge == nil then
  local B = {
    suffix = nil,
  }
  --- Advanced: Namespace: the sprite names of the rank hexagons.
  VRFW.rank_badge = B

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.RankBadge")
    logger(...)
  end

  -- The suffixes of the empty hexagon and of the hexagon with a tick, read once; nil when VRFW's config lacks one.
  local function suffixes()
    if B.suffix == nil then
      local none = VRFW.host.config_or_warn(VRFW.save.FRAMEWORK, "rank_badge.none", "string")
      local won = VRFW.host.config_or_warn(VRFW.save.FRAMEWORK, "rank_badge.won", "string")
      if none == nil or none == "" or won == nil or won == "" then
        log("[config.rank_badge] none / won missing: no rank hexagon is drawn")
        B.suffix = false
      else
        B.suffix = {none = none, won = won}
      end
    end
    return B.suffix or nil
  end

  --- Advanced: The sprite of hexagon set `prefix` for best rank Id `rank` (nil = none recorded): the rank's hexagon, else
  --- the hexagon with a tick when `won`, else the empty one; nil when the set or the suffixes are missing.
  function B.sprite(prefix, rank, won)
    local s = suffixes()
    if s == nil or type(prefix) ~= "string" or prefix == "" then
      return nil
    end
    if rank ~= nil then
      return prefix .. string.lower(rank)
    end
    return prefix .. (won and s.won or s.none)
  end
end
