-- lua_patch.scope: lazy
-- The rank hexagons (docs/framework/match-difficulties.md, RankBadge): the sprite a difficulty's hexagon set shows for a
-- best rank, for a win with no rank recorded and for no win; the last two suffixes are VRFW [config.rank_badge].
if VRFW.rank_badge == nil then
  local B = {
    CONFIG_GET = VRFW.commands.VRFW_CONFIG_GET,   -- CMND_VRFW_CONFIG_GET (mod, path) -> a value of the mod's [config]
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
      local none = VRFW.host.command(B.CONFIG_GET, VRFW.save.FRAMEWORK, "rank_badge.none")
      local won = VRFW.host.command(B.CONFIG_GET, VRFW.save.FRAMEWORK, "rank_badge.won")
      if type(none) ~= "string" or none == "" or type(won) ~= "string" or won == "" then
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
