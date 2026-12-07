-- The synergy list's rows are drawn when what they show can have changed, not every frame (VRFW.row_memo): the
-- retail row body and the category rule's plate and note after it were about 250 commands a frame (owner census
-- 2026-11-30). A row is drawn again after a press, a function key, a focus or tab change, a layer set-up or open, a
-- layer group change, a sort or a new player.
if VRFW.host.stem() ~= nil and VRFW.host.HALT ~= nil then
  VRFW.row_memo.install(VRFW.host.stem(), "VRFW.synergy_rows.memo", "UpdateItemEquipLine", {"OnEnter", "OnFunction",
    "OnChangeFocus", "OnOpenLayer", "OnSetupLayer", "OnChangeLayerGroup", "CallBackSort", "SetStartMenu"})
end
