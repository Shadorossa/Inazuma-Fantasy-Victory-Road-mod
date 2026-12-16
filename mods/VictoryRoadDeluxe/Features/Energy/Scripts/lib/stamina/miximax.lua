-- The miximax on PE: its time follows his PE share while it runs, and it ends when his PE is drained.
-- Under an armour each part runs on its own counter (owner 2026-11-30): the armour holds the metamorphosis machine on
-- its PEG (Scripts/spirit_pools.lua) and the miximax under it has no clock of its own (the plates keep its time aside and
-- start it again when the armour ends, docs/framework/transform-layers.md §1.1), so `hold` acts on the miximax alone and
-- `finish` ends only the fusion: PE at 0 ends the miximax and the armour stays; PEG at 0 ends the armour and the
-- miximax goes on, held again here.
local M = {}

-- The least time a held miximax keeps, in seconds, so the engine never ends it between two steps.
local LEAST_HELD_SECONDS = 0.5
-- The aura type of a miximax in the aura table.
local MIXIMAX_TYPE = 2

-- True while the match's script needs the miximax it started on him: his drained PE does not end it.
function M.script_needs(hdl)
  local aura = VRFW.match.kept_aura(hdl)
  if aura == nil then return false end
  VRFW.auras.load()
  return VRFW.auras.type(aura) == MIXIMAX_TYPE
end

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
