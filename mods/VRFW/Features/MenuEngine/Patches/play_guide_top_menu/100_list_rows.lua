-- Row ids = the retail row kinds of play_guide_top_menu (the chunk's list local t; VRFW.list_rows.PLAY_GUIDE_ROW).
if VRFW.list_rows ~= nil and VRFW.list_rows_engine ~= nil then
  VRFW.list_rows_engine.declare_local_list(VRFW.list_rows.PLAY_GUIDE, {
    stem = "play_guide_top_menu",
    list = "t",
    -- The rules are applied when the list is set up (mainmenu90_12_list_item_small, instance 0).
    setup = {point = "OnSetupLayer", layer = 530619243 --[[mainmenu90_12_list_item_small]], instance = 0},
    -- Retail OnInit marks a locked row by its retail position, so the list is back in the retail order before it.
    reset = "OnInit",
    -- The retail per-row tables, read by row kind + 1: label (SetupListItemText), help line (OnSetupLayer) and the
    -- {on, off} icon pair (SetupTextureListItem). An Add rule gives text, help and icon.
    columns = {text = "t3", help = "t4", icon = "t5"},
    -- A row is picked here (layer, row index).
    decide = "OnDecideFocus",
  })
end
