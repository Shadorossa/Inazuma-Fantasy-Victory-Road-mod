-- The equipment picker's rows are drawn when what they show can have changed, not every frame (VRFW.row_memo): the
-- retail row body and the disabled rows' shade after it were about 276 commands a frame (owner census 2026-12-03).
-- A row is drawn again after a press, a function key, a focus or tab change, a layer set-up or open, a layer group
-- change, a sort, a filter, an item equipped, a new player or the list's return.
if VRFW.host ~= nil and VRFW.host.HALT ~= nil then
  VRFW.row_memo.install("equip_menu_list", "VRFW.equip_list_rows.memo", "UpdateItemEquipLine", {"OnDecideFocus",
    "OnFunction", "OnChangeFocus", "OnOpenLayer", "OnSetupLayer", "OnChangeLayerGroup", "CallBackSort",
    "OnAfterReceiveFilterParam", "EquipItem", "SetStartMenu", "OnBack"})
end
