-- The free match's class menu: a decided class card marks the match it starts (VRFW.free_match_rank.arm), so the free
-- match list records that match's rank when it opens again (docs/framework/free-match-tabs.md section 8, «Rank hexagons»).
-- Order 140: the graft vrfw_free_match (order 130) writes OnDecideFocus anew, so a wrap made before it never runs.
if VRFW.host ~= nil then
  local CARD = VRFW.ids.crc32("vsroute01_21_sub_list")   -- the class cards
  VRFW.host.wrap_once("OnDecideFocus", "VRFW.free_match_rank", function(decide, a1, a2, ...)
    local classes = VRFW.free_match_classes
    if a1 == CARD and type(a2) == "number" and type(classes) == "table" and type(classes.game) == "number" then
      VRFW.free_match_rank.arm(classes.game, classes.list(classes.game)[a2 + 1])   -- the card's class, in offered order
    end
    return decide(a1, a2, ...)
  end)
end
