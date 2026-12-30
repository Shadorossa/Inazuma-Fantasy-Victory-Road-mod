-- Row ids = the retail row kinds of information_top_menu (the chunk's list local t; VRFW.list_rows.INFORMATION_ROW).
if VRFW.list_rows ~= nil and VRFW.list_rows_engine ~= nil then
  VRFW.list_rows_engine.declare_local_list(VRFW.list_rows.INFORMATION, {
    stem = "information_top_menu",
    list = "t",
    -- The rules are applied when the list is set up (mainmenu90_11_list_item_middle, instance 0).
    setup = {point = "OnSetupLayer", layer = 716364754 --[[mainmenu90_11_list_item_middle]], instance = 0},
    -- The retail per-row tables, read by row kind + 1: label, help line (OnChangeFocus) and the {on, off} icon pair of
    -- the atlas mainmenu90_11. An Add rule gives text, help and icon.
    columns = {text = "t2", help = "t3", icon = "t4"},
    -- A row is picked here (layer, row index); the chunk focuses the kept instance when it comes back.
    decide = "OnDecideFocus",
    decided = "n3",
    labels = {931545948 --[[_text_list01_on]], 3705682548 --[[_text_list01_off]]},
  })
end
