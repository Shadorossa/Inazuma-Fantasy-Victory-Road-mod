-- The move panel's «Familia» cards (graft victoryroaddeluxe_keshin_skill_model, family_box.lua; Keshin/Menus/
-- family_box.toml): their layer opens and closes with the screen, each instance hidden until the graft shows it. The
-- retail fill they use (personal_plate_inc) is the screen's own include.
VRFW.paint.hidden({ "victoryroaddeluxe_skill_family_card" })
-- The cards sit in group "common" (drawn over the screen), so a whole-menu hide leaves them drawn: they are this
-- screen's overlays, hidden with it by a screen-wide takeover (BasicQOL's technique preview; owner 2026-12-08).
VRFW.paint.overlay({ "victoryroaddeluxe_skill_family_card" })
