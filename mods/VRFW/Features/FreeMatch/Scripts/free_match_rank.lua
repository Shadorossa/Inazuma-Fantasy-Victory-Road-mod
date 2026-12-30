-- vrfw: order = 295
-- The rank of a won free match, recorded when its result arrives (docs/framework/free-match-tabs.md section 8,
-- «Record»): the free-match list or class menu arms the match (VRFW.free_match_rank.arm: fm_rank.pending and its context
-- and cascade targets); the VRFW.match_result signal of that game and class ranks a win by the declared match ranks,
-- keeps the best rank under fm_rank.<game>.<class>, cascades it to the armed lower classes and clears the mark. A loss,
-- a draw or another match clears the mark and records nothing.

local info = VRFW.logger("VRFW.FreeMatchRank")

local PENDING = "fm_rank.pending"
local PENDING_CONTEXT = "fm_rank.pending_context"
local PENDING_CASCADE = "fm_rank.pending_cascade"

-- The save key of the best rank against free-match game `game` on class `d` (the menus' VRFW.free_match_rank key).
local function key(game, d)
  return "fm_rank." .. string.format("%.0f", VRFW.ids.unsigned(game)) .. "." .. string.format("%.0f", d)
end

-- The Order of a kept rank Id; nil when none is kept or no active mod declares it any more.
local function kept_order(save_key)
  local id = VRFW.save.get(save_key, "")
  if type(id) ~= "string" or id == "" then
    return nil
  end
  return VRFW.match_ranks.order(id)
end

-- Keeps rank `id` of Order `order` under `save_key` when it beats the kept rank; answers whether it was written.
local function keep(save_key, id, order)
  local before = kept_order(save_key)
  if id == nil or (before ~= nil and before >= order) then
    return false
  end
  VRFW.save.set(save_key, id)
  return true
end

-- Gives each armed lower class ("<save key>=<context>" items) the best rank of its context not above Order `order`;
-- adds each save key it writes to `written_keys`.
local function cascade(targets, order, written_keys)
  for item in string.gmatch(targets, "[^;]+") do
    local save_key, ctx = string.match(item, "^([^=]+)=(.*)$")
    if save_key ~= nil then
      local give = VRFW.match_ranks.at_most(order, ctx)
      local written = give ~= nil and keep(save_key, give, VRFW.match_ranks.order(give)) or false
      if written then written_keys[#written_keys + 1] = save_key end
      info("rank cascade to", save_key, tostring(give), "written", tostring(written))
    end
  end
end

VRFW.on("script:signal:VRFW.match_result", function()
  local pending = VRFW.save.get(PENDING, "")
  if type(pending) ~= "string" or pending == "" then
    return
  end
  local ctx = VRFW.save.get(PENDING_CONTEXT, "")
  local targets = VRFW.save.get(PENDING_CASCADE, "")
  VRFW.save.set(PENDING, nil)
  VRFW.save.set(PENDING_CONTEXT, nil)
  VRFW.save.set(PENDING_CASCADE, nil)
  -- only the keys this result writes go to the disk now; the slot's other values wait for the game save
  local written_keys = { PENDING, PENDING_CONTEXT, PENDING_CASCADE }
  local r = VRFW.match.results.last()
  if type(r) ~= "table" or type(r.game) ~= "number" or type(r.difficulty) ~= "number" or key(r.game, r.difficulty) ~= pending then
    info("free match", pending, "not this match: armed mark cleared")
    VRFW.save.commit(table.unpack(written_keys))
    return
  end
  if r.won ~= true or type(r.score_for) ~= "number" or type(r.score_against) ~= "number" then
    info("free match", pending, tostring(r.outcome), tostring(r.score_for), tostring(r.score_against), ": no rank")
    VRFW.save.commit(table.unpack(written_keys))
    return
  end
  local id, order = VRFW.match_ranks.of(true, r.score_for, r.score_against, type(ctx) == "string" and ctx or "",
    VRFW.match.unranked.on())
  local written = keep(pending, id, order)
  if written then written_keys[#written_keys + 1] = pending end
  info("won free match", pending, "score", tostring(r.score_for), tostring(r.score_against), "rank", tostring(id),
    "written", tostring(written))
  local best = kept_order(pending)
  if id ~= nil and best ~= nil and type(targets) == "string" and targets ~= "" then
    cascade(targets, best, written_keys)
  end
  VRFW.save.commit(table.unpack(written_keys))
end)
