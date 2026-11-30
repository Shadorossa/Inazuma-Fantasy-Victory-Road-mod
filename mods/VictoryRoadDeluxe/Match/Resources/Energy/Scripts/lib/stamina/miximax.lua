-- The miximax on PE: its time follows his PE share while it runs, and it ends when his PE is drained.
local M = {}

-- The least time a held miximax keeps, in seconds, so the engine never ends it between two steps.
local LEAST_HELD_SECONDS = 0.5

-- Holds the time of the miximax that the metamorphosis machine runs at its full time x his PE share.
function M.hold(actor, ratio)
  local full = actor.MetaFull
  if type(full) ~= "number" or full ~= full or full <= 0 then return end
  local share = math.min(math.max(ratio, 0), 1)
  actor.MetaLeft = math.max(full * share, LEAST_HELD_SECONDS)
end

-- Ends his miximax: the metamorphosis time goes to 0, or the fusion ends alone (under an armour); the Mix plate is spent.
function M.finish(hdl, actor, forms, slot)
  if forms.meta_miximax then
    actor.MetaLeft = 0
  elseif slot.fusion ~= 0 then
    VRFW.extra_slot.fusion_end(hdl)
  end
  if slot.mix ~= 0 then VRFW.extra_slot.spent(hdl, slot.mix, true) end
  VRFW.aura_end.report(hdl, "gauge_empty")
end

return M
