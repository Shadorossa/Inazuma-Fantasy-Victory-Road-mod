-- BasicQOL dock panel layout: node places of the «Plantilla de equipo» left panel and header bar (layout units, Y up).
-- Built once from the retail layouts and frozen here; {node, x, y[, scale x, scale y]} per row.
BasicQOL = BasicQOL or {}
BasicQOL.dock_panel = BasicQOL.dock_panel or {}
local layout = {}
BasicQOL.dock_panel.layout = layout

-- The pitch frames' locators of the left panel: formation box, team settings, kit.
layout.FRAME = {
  [@crc:soccer11_02_formation_frame@] = {
    {@crc:_atc_formation01@, -426.13, -253.0},
    {@crc:_atc_build01@, -318.13, -220.0},
    {@crc:_atc_uniform01@, -35.4, 460.0},
  },
  [@crc:mainmenu04_10_formation_base@] = {
    {@crc:_atc_formation01@, -426.13, -233.0},
    {@crc:_atc_build01@, -318.13, -200.0},
    {@crc:_atc_uniform01@, -35.4, 480.0},
  },
}
layout.FORMATION_BOX = {
  {@crc:_base_formation01@, -342.87, -24.0, 289.75, 76.0},
  {@crc:_focus_formation01@, -342.87, -24.0, 289.75, 76.0},
  {@crc:_base_formation_blank_stop01@, -340.75, -28.0, 285.51, 68.0},
  {@crc:_touch_formation01@, -338.63, -30.0, 281.27, 64.0},
  {@crc:_gtxt_formation01@, -318.0, 7.0},
  {@crc:_pos_atc_cur01@, -333.69, -60.0},
  {@crc:_pos_atc_free01@, -162.67, -74.0},
}
layout.TEAM_SETTINGS = {
  {@crc:_base_build01@, -151.13, -57.0, 110.25, 76.0},
  {@crc:_focus_build01@, -151.13, -57.0, 110.25, 76.0},
  {@crc:_touch_build01@, -193.0, -30.0, 194.0, 130.0},
  {@crc:_gtxt_teambuild01@, -142.03, -40.41, 92.06, 19.27},
  {@crc:_icon_build_dmy01@, -121.15, -69.85, 50.31, 50.31},
  {@crc:_pos_atc_cur01@, -134.0, -93.93},
  {@crc:_pos_atc_free01@, -53.18, -93.93},
  {@crc:_pos_atc_flavor01@, -53.18, -50.04},
}
-- The kit in the header bar, and the nodes of its retail box that the header hides.
layout.KIT_ICON = {
  {@crc:_icon_uniform_dmy01@, -106.0, -53.0, 84.0, 84.0},
  {@crc:_icon_uniform_dmy02@, -106.0, -53.0, 0.0, 0.0},
  {@crc:_focus_uniform01@, -114.0, -45.0, 100.0, 100.0},
  {@crc:_touch_uniform01@, -114.0, -45.0, 100.0, 100.0},
  {@crc:_pos_atc_cur01@, -114.0, -95.0},
  {@crc:_pos_atc_free01@, -14.0, -145.0},
}
layout.KIT_HIDDEN_NODES = {@crc:_base_uniform01@, @crc:_gtxt_uniform01@, @crc:_icon_uniform_dmy02@}
layout.KIT_RETAIL = {
  {@crc:_icon_uniform_dmy01@, -111.0, -48.0, 94.0, 94.0},
  {@crc:_icon_uniform_dmy02@, -103.0, -56.0, 94.0, 94.0},
  {@crc:_focus_uniform01@, -135.0, -24.0, 142.0, 142.0},
  {@crc:_touch_uniform01@, -129.0, -30.0, 130.0, 130.0},
  {@crc:_pos_atc_cur01@, -103.0, -93.0},
  {@crc:_pos_atc_free01@, -16.0, -93.0},
}
-- Panel mode: the kit's frame locator, centred under the panel; moved aside when the team icons replace the list.
layout.KIT_UNDER_PANEL = {
  [@crc:soccer11_02_formation_frame@] = {-507.0, -92.0},
  [@crc:mainmenu04_10_formation_base@] = {-507.0, -72.0},
}
layout.KIT_ASIDE_DX = -445.0
-- The header bar: crest | team name | kit | player plate | team level.
layout.HEADER_BAR = {
  {@crc:_icon_emblem_dmy01@, -535.0, 50.0},
  {@crc:_focus_emblem01@, -540.0, 50.0},
  {@crc:_touch_emblem01@, -534.0, 44.0},
  {@crc:_pos_atc_cur01@, -520.0, 0.0},
  {@crc:_pos_atc_free01@, -484.0, 0.0},
  {@crc:_gtxt_team_lv01@, 532.6, 8.8, 48.0, 30.0},
  {@crc:num_team_lv01@, 584.6, 21.2, 0.8, 0.8},
  {@crc:_atc_deck01@, 280.6, 0.0},
  {@crc:_atc_lock01@, 280.6, 0.0},
  {@crc:_atc_name01@, -155.0, 0.0},
}
layout.HEADER_BAR_RETAIL = {
  {@crc:_icon_emblem_dmy01@, -651.0, 50.0},
  {@crc:_focus_emblem01@, -656.0, 50.0},
  {@crc:_touch_emblem01@, -650.0, 44.0},
  {@crc:_pos_atc_cur01@, -636.0, 0.0},
  {@crc:_pos_atc_free01@, -600.0, 0.0},
  {@crc:_gtxt_team_lv01@, -75.0, 30.0, 140.0, 60.0},
  {@crc:num_team_lv01@, 64.0, 25.0, 1.0, 1.0},
  {@crc:_atc_deck01@, 418.0, 0.0},
  {@crc:_atc_lock01@, 418.0, 0.0},
  {@crc:_atc_name01@, -308.0, 0.0},
}
-- team01_04_p1_team_name_frame: 307.6 px wide in the header (468 retail).
layout.TEAM_NAME = {
  {@crc:_base_team01@, -234.0, 30.0, 307.6, 60.0},
  {@crc:_base_focus01@, -234.0, 30.0, 307.6, 60.0},
  {@crc:_touch_base01@, -228.0, 24.0, 295.6, 48.0},
  {@crc:_pos_atc_free01@, -28.93, -10.0},
}
layout.TEAM_NAME_RETAIL = {
  {@crc:_base_team01@, -234.0, 30.0, 468.0, 60.0},
  {@crc:_base_focus01@, -234.0, 30.0, 468.0, 60.0},
  {@crc:_touch_base01@, -228.0, 24.0, 456.0, 48.0},
  {@crc:_pos_atc_free01@, 78.0, -10.0},
}
-- The header's measures: crest node and the crest mesh's top-left (the run-time scale reference), the kit's centre in
-- the bar and in its own layer, and the team level label (sprite, its slot, mesh and colour; the retail label's atlas).
layout.HEADER = {
  crest = @crc:_icon_emblem_dmy01@, crest_corner = {-535.0, 50.0},
  kit_x = -21.4, kit_y = -1.0, kit_own_x = -64.0, kit_own_y = -95.0,
  level_sprite = @crc:gtxt_lv_l01@, level_slot = @crc:gtxt_team_lv@, level_mesh = @crc:_gtxt_team_lv01@,
  level_rgb = {0.192, 0.463, 1.0},
}
-- The team plates' farthest apart a centred kit may sit between them (bar units).
layout.KIT_GAP_MAX = 600
-- The attack / defense block under the goalkeeper: offsets of its scale node and AT number, the field mesh from
-- the frame base, the target under the goalkeeper and the block's scale.
layout.ATTACK_DEFENSE = {
  layer = @crc:mainmenu04_06_team_atdf@, frame = @crc:soccer11_02_formation_frame@, scale_node = @crc:_pos_scl01@,
  number = @crc:_pos_num_team_at01@, field = @crc:_formation_field01@, goalkeeper = @crc:_pos_formation01@,
  dx = 221.0, dy = 46.0, field_x = -348.0, field_y = 280.0, target_x = -80.0, target_y = -58.0, scale = 0.5,
  scale_min = 0.2, scale_max = 1.5,
}
layout.DOCK_NUMBER = {
  {@crc:_arrow01_l@, 8.8, -16.0, 26.4, 48.0},
  {@crc:_arrow01_r@, 8.8, -16.0, 26.4, 48.0},
  {@crc:_text_btn_l01@, -336.8, 103.0},
  {@crc:_text_btn_r01@, 31.8, 103.0},
}
-- A mod's dock button: under the lower synergy button (step = the synergy buttons' pitch), in the pitch column or the
-- panel column; its reference mesh.
layout.DOCK_BUTTON = {
  step = -72.0, dx = 0.0, panel_dx = -139.0, dy = -384.5, mesh = @crc:_synergy_top_base01@, mesh_x = -66.0, mesh_y = 36.0,
}
-- The team icons (VRFW.team_editor spec.icons): a row under the synergy buttons.
layout.TEAM_ICONS = {dy = -292.6, panel_dx = -139.0, step = 132.8, scale = 0.9}
layout.TEAM_ICON_JOINTS = {
  {@crc:_atc_vrfw_icon01@, -271.8, -292.6},
  {@crc:_atc_vrfw_icon02@, -139.0, -292.6},
  {@crc:_atc_vrfw_icon03@, -6.2, -292.6},
}

-- The squad keys of the header (owner 2026-11-24): the active-team tick beside the Z key glyph; the V key and its
-- caption instead of the tick while the shown team is not the active one; the squad list strip (the N key, its caption
-- and the squad numbers) right of the attack / defense block. Every place is in screen px, Y up, from the anchor named
-- in its row; every colour tag and count is a tunable here.
layout.SQUAD_KEYS = {
  -- The Z glyph (its node in the dock number layer) every header key is placed from.
  anchor_node = @crc:_text_btn_l01@,
  -- The tick: its layer and where its base sits from the Z glyph's centre.
  mark = {layer = @crc:team01_06_team_dock_active_team_mark@, dx = 52.0, dy = 0.0},
  -- The key glyph layer the prompts and captions are drawn on (Interface/Menus/team_dock/squad_keys.toml: copies of the game's
  -- guide plate, team00_40_change_page_guide, as the tab bar caps use it).
  prompt = {
    layer = @crc:basicqol_dock_keys@, plate = 3491851413, button_node = @crc:_text_btn01@,
    text_node = @crc:_text_guide01@, text_cx = 102.0, glyph_w = 48.0, priority = 700, instances = 6,
  },
  -- Instances of the prompt layer: the V key, its caption, the N key, the strip's caption, the numbers, the plate.
  slot = {main_key = 0, main_text = 1, list_key = 2, list_text = 3, numbers = 4, plate = 5},
  glyph = {main = "<CMD_FUNC3>", list = "<CMD_FUNC6>"},
  -- The V key's place (like the tick's) and its caption under it; scale of the caption.
  main = {dx = 52.0, dy = 0.0, scale = 1.0, text_dx = 52.0, text_dy = -34.0, text_scale = 0.6},
  -- The squad list strip from the attack number node of the attack / defense block.
  strip = {
    dx = 250.0, dy = -4.0, plate_w = 300.0, plate_h = 60.0, plate_base_w = 92.0, plate_base_h = 52.0,
    key_dx = -110.0, key_dy = 0.0, key_scale = 1.0,
    caption_dx = -60.0, caption_dy = 14.0, caption_scale = 0.55,
    numbers_dx = -60.0, numbers_dy = -12.0, numbers_scale = 0.6,
    numbers_max = 9, separator = " 9483 ", highlight_open = "[CG]", highlight_close = "[C]",
  },
}
