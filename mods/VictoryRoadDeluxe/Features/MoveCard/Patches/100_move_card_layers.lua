-- The move card's page dots, family plates and page guide (Menus/move_card.toml) join the screen's layer group with the
-- default flags: the screen opens and closes them, and each instance is hidden at its setup until the card shows it
-- (the graft victoryroaddeluxe_move_card through VRFW.pager and its family plates). Opened by hand they were outside
-- the screen's close and could hold the closing screen in State 4 for ever (docs/framework/paint.md section 5).
VRFW.paint.hidden({"victoryroaddeluxe_move_card_dots", "victoryroaddeluxe_move_card_plate", "victoryroaddeluxe_move_card_ypage"})
-- They sit in group "common" (drawn over the screen), so a whole-menu hide leaves them drawn: this screen's overlays,
-- hidden with it by a screen-wide takeover (BasicQOL's technique preview).
VRFW.paint.overlay({"victoryroaddeluxe_move_card_dots", "victoryroaddeluxe_move_card_plate", "victoryroaddeluxe_move_card_ypage"})
