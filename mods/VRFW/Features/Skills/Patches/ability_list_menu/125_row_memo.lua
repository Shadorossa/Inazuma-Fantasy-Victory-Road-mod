-- The «Habilidades» list's rows are drawn when what they show can have changed, not every frame (VRFW.row_memo): the
-- retail row body plus the skill board picker's row dress and shade were about 30,000 commands a minute (owner log
-- loader_r6.log, 2026-12-06). A row is drawn again when its arguments change (scroll, new item) or after a tab or
-- focus change, a layer set-up or open, a function key, a decide, a sort, a filter, Back or a new opening.
if VRFW.host ~= nil and VRFW.host.HALT ~= nil then
  VRFW.row_memo.install("ability_list_menu", "VRFW.ability_list_rows.memo", "UpdateListItem", {"OnInit", "OnSetupLayer",
    "OnOpenLayer", "OnChangeFocus", "OnFunction", "OnEnter", "OnDecideFocus", "CallBackSort",
    "OnAfterReceiveFilterParam", "OnBack"})
end
