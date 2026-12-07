-- item_level_use (VRFW base feature): the amount window of a level-use item shows the level reached (docs/framework/item-level-use.md).
if VRFW.item_level_use ~= nil then
  VRFW.item_level_use.attach_amount_window()
end
