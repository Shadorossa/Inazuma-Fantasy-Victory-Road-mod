-- VS screen of a Chronicle or Taisen Route match: in a Chronicle battle the game draws the player's own team by param id
-- (SetFormation on vsroute02_05_my_formation_base); the rival is on vs_route_town_vs_enemy_formation_menu, its own VM.
-- Those card layers are the player's own side: each card takes the skin and board role of his saved player of that
-- character (VRFW.card_style, docs/framework/card-skins.md «Drawing»).
--- Advanced: Layer hash -> true: the cards this menu VM draws by param id on that layer are the player's own side.
VRFW.own_side_card_layers = VRFW.own_side_card_layers or {}
VRFW.own_side_card_layers[VRFW.crc32("team00_01_chara_card_for_soccer")] = true
VRFW.own_side_card_layers[VRFW.crc32("team00_01_chara_card_for_leader")] = true
