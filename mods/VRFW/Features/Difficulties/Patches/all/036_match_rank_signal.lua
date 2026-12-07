-- lua_patch.scope: lazy
-- The RANKED WIN signal (docs/framework/achievements.md §1, route-board.md section 3b): after the menu side ranks a won
-- match (the one rank rule, VRFW.match_rank), it tells the mod scripts which rank was won: the rank's Order in the rule
-- flag VRFW.match_rank.order, then the signal VRFW.match_rank (scripts: `script:signal:VRFW.match_rank`; the last
-- match result, lib/match/results, is still that match). Defines functions only: no engine call at load time.
if VRFW.match_rank_signal == nil then
  local M = {
    SIGNAL = VRFW.commands.VRFW_RULE_SIGNAL,      -- CMND_VRFW_RULE_SIGNAL (name): fires the scripts' signal handlers
    FLAG_SET = VRFW.commands.VRFW_RULE_FLAG_SET,  -- CMND_VRFW_RULE_FLAG_SET (key, value): a session number
    NAME = "VRFW.match_rank",
    FLAG = "VRFW.match_rank.order",
  }
  --- Internal: Namespace: the ranked win signal for the mod scripts.
  VRFW.match_rank_signal = M

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.MatchRankSignal")
    logger(...)
  end

  --- Internal: Announces the ranked win of rank Id `id` (nil = the win holds no rank: Order 0). Call: in a handler,
  --- right after the win is ranked.
  function M.send(id)
    local order = (id ~= nil and VRFW.match_rank ~= nil) and tonumber(VRFW.match_rank.order(id)) or 0
    local ok, err = VRFW.host.try_command(M.FLAG_SET, M.FLAG, order)
    if ok then
      ok, err = VRFW.host.try_command(M.SIGNAL, M.NAME)
    end
    log("ranked win", tostring(id), "order", order, ok and "signalled" or ("not signalled: " .. tostring(err)))
  end
end
