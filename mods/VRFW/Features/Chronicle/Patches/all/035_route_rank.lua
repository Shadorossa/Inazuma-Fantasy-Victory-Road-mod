-- lua_patch.scope: lazy
-- The best rank of each ranked Chronicle board row (docs/framework/route-board.md section 3b): a won board row whose
-- difficulty declares Ranked = true (defaults\match_difficulty.toml) is ranked in the context `route`
-- (VRFW.match_rank), one that declares ShowRank = true with the ranks that have no Contexts, and the best rank of each
-- piece and difficulty is kept in the save service.
if VRFW.route_rank == nil then
  local RR = {
    GATE_EVENT = 5, -- the eventType of a gate piece: its rows are ranked in the gate difficulty context
  }
  --- Internal: Namespace: the ranks of the ranked board rows (save keys route_rank.<slot>.<difficulty>).
  VRFW.route_rank = RR

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.RouteRank")
    logger(...)
  end

  --- Internal: The save key of the best rank of board piece save slot `slot` on difficulty `d` (read it with
  --- VRFW.match_rank.kept); nil unless both are numbers.
  function RR.key(slot, d)
    if type(slot) ~= "number" or type(d) ~= "number" then
      return nil
    end
    return "route_rank." .. tostring(slot) .. "." .. tostring(d)
  end

  --- Internal: Records the rank of the board row just won (slot, difficulty d of difficulty context `piece_ctx`, default
  --- "route"; "gate" on a gate piece) when it beats the recorded one; answers the match's rank Id (nil = no rank holds).
  function RR.record(slot, d, piece_ctx)
    local ctx = VRFW.match_difficulty ~= nil and VRFW.match_difficulty.rank_context(d, piece_ctx) or nil
    if ctx == nil or VRFW.match_rank == nil then
      return nil
    end
    local id, old, scored, conceded = VRFW.match_rank.keep_last(RR.key(slot, d), ctx)
    log("won ranked row: slot", slot, "difficulty", d, "score", scored, conceded, "rank", tostring(id), "best before", tostring(old))
    VRFW.match_rank_signal.send(id)   -- after the rank is kept: the scripts that read the board see it
    return id
  end
end
