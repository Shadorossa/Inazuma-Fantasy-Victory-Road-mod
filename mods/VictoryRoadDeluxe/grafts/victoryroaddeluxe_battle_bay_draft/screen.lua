-- Draft screen of the Battle Bay grids (enjoy_team_select_menu_campaign / _offline)
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_draft = {
  INFO = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_INFO@,
  BEGIN = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_BEGIN@,
  SLOTS = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_SLOTS@,
  SLOT_INFO = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_SLOT@,
  CANDS = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_CANDIDATES@,
  PICK = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_PICK@,
  CAPTAINS = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_CAPTAINS@,
  CAPTAIN_PICK = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_CAPTAIN_PICK@,
  LEAVE = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_LEAVE@, -- the draft waits in the save slot
  DECIDE = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_DECIDE@,
  FORMATIONS = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_FORMATIONS@,
  SET_FORMATION = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_SET_FORMATION@,
  PLACE = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_FORMATION_PLACE@,
  FN_Y = @crc:victoryroaddeluxe_battle_bay_roster_y@, -- the mode switch key on the anchor: swallowed during the draft
  PAGE_SLOT = @crc:CMND_VRFW_BB_PAGE_SLOT@,
  PAGE_REFRESH = @crc:CMND_VRFW_BB_PAGE_REFRESH@,
  team = 0, -- the Draft tile's team id, from CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_INFO (VictoryRoadDeluxe.battle_bay_draft_team)
  teamAsked = false, -- the script was asked for the team id (asked once: no answer means the Draft's script is off)
  MENU = @crc:enjoy_team_select_menu@,
  GRID = @crc:vs01_43_enjoy_team_select_emblem_icon@,
  ATTACH = @crc:vs01_42_enjoy_team_select_emblem_attach_base@,
  LOCK = @crc:mainmenu90_30_lock_icon@,
  DIFFWIN = @crc:win05_11_select_difficulty_win_base@,
  LEFT = @crc:team00_01_chara_card_left@,
  RIGHT = @crc:team00_01_chara_card_right@,
  -- Layers hidden in the free match.
  FREE_HIDE = {@crc:team00_01_chara_card_right@, @crc:vs01_46_enjoy_team_select_formation_frame_right@,
               @crc:vs01_45_p1_enjoy_team_select_teamInfo@, @crc:soccer08_12_tactics_cmd_right@,
               @crc:team00_10_tactics_base_right@, @crc:soccer00_40_username_left@,
               @crc:soccer00_40_username_right@, @crc:vs01_29_ready_ok_balloon_left@,
               @crc:vs01_29_ready_ok_balloon_right@, @crc:vs01_49_soccer_game_option_list_button@,
               @crc:vs01_21_room_setting_button@, @crc:victoryroaddeluxe_battle_bay_local_sides_button@},
  FRAME = @crc:vs01_46_enjoy_team_select_formation_frame_left@,
  M_FIELD = @crc:_formation_field_s01@ --[[_formation_field_s01: the frame's pitch]],
  FRAME_NODES = {@crc:_pos_formation01_cc@, @crc:_pos_formation01_ld@,
                 @crc:_pos_formation01_ru@},
  TEAMINFO = @crc:vs01_44_p1_enjoy_team_select_teamInfo@,
  M_TACTICS_LABEL = @crc:_gtxt_tactics01@ --[[_gtxt_tactics01: TACTICS]],
  TACTICS_BASE = @crc:team00_10_tactics_base_left@,
  TACTICS_CMD = @crc:soccer08_12_tactics_cmd_left@,
  SLOT = @crc:victoryroaddeluxe_battle_bay_draft_slot@,
  CARD = @crc:victoryroaddeluxe_battle_bay_draft_card@,
  N_CANDS = 5, -- the candidate cards of a pack (instances of CARD)
  -- the tactic plates (soccer08_12): the side's slots from instance 0, the tactic pack's cards from TACTIC_PACK
  TACTIC = @crc:victoryroaddeluxe_battle_bay_draft_tactic@, TACTIC_PACK = 4, N_TACTIC = 9,
  KIT = @crc:victoryroaddeluxe_battle_bay_draft_kit@, -- the retail kit unit (team00_13_uniform_icon)
  SIDE_TXT = @crc:victoryroaddeluxe_battle_bay_draft_side_text@, N_SIDE_TXT = 30,
  SIDE_QUAD = @crc:victoryroaddeluxe_battle_bay_draft_side_quad@, N_SIDE_QUAD = 26, -- the left panel's quads (screen_loadout.lua)
  NODE_BASE = @crc:_pos_base01@ --[[The retail focus rule measures from this card node.]],
  -- direction types of the retail formation focus rule (soccer_formation_menu_inc GetFocusDirType)
  DIR_UP = 1, DIR_DOWN = 2, DIR_LEFT = 3, DIR_RIGHT = 4,
  ANCHOR = @crc:victoryroaddeluxe_battle_bay_draft_anchor@,
  FN_UP = @crc:victoryroaddeluxe_battle_bay_draft_up@,
  FN_DOWN = @crc:victoryroaddeluxe_battle_bay_draft_down@,
  FN_LEFT = @crc:victoryroaddeluxe_battle_bay_draft_left@,
  FN_RIGHT = @crc:victoryroaddeluxe_battle_bay_draft_right@,
  FN_KIT_PREVIOUS = @crc:victoryroaddeluxe_battle_bay_draft_kit_previous@, -- L1 on the anchor
  FN_KIT_NEXT = @crc:victoryroaddeluxe_battle_bay_draft_kit_next@, -- R1 on the anchor
  FN_AUTO = @crc:victoryroaddeluxe_battle_bay_draft_auto@, -- Select on the anchor (CMD_FUNC2): pick the open places automatically
  AUTO = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_AUTO@,
  GUIDE = @crc:mainmenu01_06_base_button_guide_right@,
  GUIDE_TEXT = @crc:_text_guide01@,
  CURSOR = @crc:cmn05_01_cursor@,
  GRID_CURSOR = @crc:cursor@,
  CARD_CURSOR = 945715707, CARD_CURSOR2 = 1967169874, -- the card objbin's cursor labels
  EMBLEM_TEX = @crc:enjoy_list_icon_dmy01@,
  EMBLEM_NODE = @crc:_pos_enjoy_list01@,
  -- Card meshes (NameSetting_CharaCardForSoccer names, large and small pairs).
  M_TAG = {@crc:_icon_card01@, @crc:_icon_card02@, @crc:_icon_lock01@, @crc:_icon_lock02@},
  M_FOCUS = {@crc:_icon_chr_focus_l01@, @crc:_icon_chr_focus_s01@},
  M_FACE = {@crc:_icon_chr_dmy_l01@, @crc:_icon_chr_dmy_s01@, @crc:_icon_chr_type_dmy_l01@, @crc:_icon_chr_type_dmy_s01@,
            @crc:_icon_base_l01@, @crc:_icon_base_s01@, @crc:_icon_chr_position_dmy_l01@, @crc:_icon_chr_position_dmy_s01@,
            @crc:_icon_chr_gradation_l01@, @crc:_icon_chr_gradation_s01@},
  M_EMPTY = {@crc:_num_chr_dmy_l01@, @crc:_num_chr_dmy_l02@, @crc:_num_chr_dmy_s01@, @crc:_num_chr_dmy_s02@,
             @crc:_gtxt_lv_l01@, @crc:_gtxt_lv_s01@, @crc:_icon_captain01@, @crc:_icon_captain02@,
             @crc:_icon_chr_grayout01@, @crc:_icon_chr_grayout01_s@, @crc:_seasonal_frame_l01@, @crc:_seasonal_frame_s01@,
             @crc:_avatar_frame_l01@, @crc:_avatar_frame_s01@, @crc:_basara_avatar_l01@, @crc:_basara_avatar_s01@},
  M_CAPTAIN = {@crc:_icon_captain01@, @crc:_icon_captain02@}, -- large and small
  M_STAFF = {@crc:_leader_base01@, @crc:_leader_base02@, @crc:_gtxt_leader01@, @crc:_gtxt_leader02@,
             @crc:_icon_ai_role_dmy01@, @crc:_icon_ai_role_dmy02@, @crc:_icon_synergy_l01@, @crc:_icon_synergy_l02@,
             @crc:_icon_synergy_s01@, @crc:_icon_synergy_s02@, @crc:_icon_teamdock01@},
  N_STAFF = {@crc:_pos_leader01@, @crc:_pos_leader02@, @crc:_pos_ai_role01@, @crc:_pos_ai_role02@},
  M_BASE = {@crc:_icon_chr_base_l01@, @crc:_icon_chr_base_s01@},
  M_DEF = {@crc:_icon_chr_def01_l@, @crc:_icon_chr_def01_s@},
  -- Size index of the slot cards.
  SZ = 2,
  -- Size index of the candidate cards.
  SZ_CARD = 1,
  -- (node scale = size in px, node translation = its top-left corner)
  Q_W = 60, Q_H = 88, Q_SCALE = 0.78, Q_BOLD_X = 1.2, -- smaller, strokes thicker (width stretched)
  Q_SCALE_L = 0.94,
  NODE_POS = VRFW.commands.NODE_POSITION --[[(layer, idx, node, axis 0/1/2, value): local node translation]],
  NODE_SCALE = VRFW.commands.NODE_SIZE --[[(layer, idx, node, sx, sy): local node scale]],
  -- Sprite swap command 558735651 takes (layer, texture file, sprite, material texture, 0, idx).
  TEX_NUM = VRFW.crc32("#/menu/200_icon/100_num/num_menu01.g4tx") --[[MENU_RES of this menu]],
  SPR_GREY = @crc:icon_chr_grayout01_s@ --[[icon_chr_grayout01_s: the small card's grey (136 x 100)]],
  SPR_GREY_L = @crc:icon_chr_base01_type_gray01@ --[[icon_chr_base01_type_gray01: the large card's grey (212 x 132), the pack's backs]],
  SPR_Q = @crc:num_menu01_01_q@,
  SLOT_BASE = {@crc:icon_chr_base01_l01@, @crc:icon_chr_base01_s01@},
  SLOT_DEF = {@crc:icon_chr_def01_l@, @crc:icon_chr_def01_s@},
  T_NAME = @crc:_text_chr01@,
  -- the pack's round title of each place's position («Choose a forward»), of a special tactic and the side's texts
  TXT_PICK_POS = {[0] = @crc:VictoryRoadDeluxe.battle_bay_draft_pick_pos_0@, @crc:VictoryRoadDeluxe.battle_bay_draft_pick_pos_1@,
                  @crc:VictoryRoadDeluxe.battle_bay_draft_pick_pos_2@, @crc:VictoryRoadDeluxe.battle_bay_draft_pick_pos_3@,
                  @crc:VictoryRoadDeluxe.battle_bay_draft_pick_pos_4@, @crc:VictoryRoadDeluxe.battle_bay_draft_pick_pos_5@,
                  @crc:VictoryRoadDeluxe.battle_bay_draft_pick_pos_6@},
  TXT_PICK_TACTIC = @crc:VictoryRoadDeluxe.battle_bay_draft_pick_tactic@,
  TXT_PICK_CAPTAIN = @crc:VictoryRoadDeluxe.battle_bay_draft_pick_captain@,
  TXT_TACTICS_LATER = @crc:VictoryRoadDeluxe.battle_bay_draft_tactics_later@,
  TXT_SIDE_KEYS = @crc:VictoryRoadDeluxe.battle_bay_draft_side_keys@,
  TXT_KIT_OWN = @crc:VictoryRoadDeluxe.battle_bay_draft_kit_own@,
  TXT_POS = {[0] = @crc:VictoryRoadDeluxe.battle_bay_draft_pos_0@, @crc:VictoryRoadDeluxe.battle_bay_draft_pos_1@, @crc:VictoryRoadDeluxe.battle_bay_draft_pos_2@, @crc:VictoryRoadDeluxe.battle_bay_draft_pos_3@, @crc:VictoryRoadDeluxe.battle_bay_draft_pos_4@,
             @crc:VictoryRoadDeluxe.battle_bay_draft_pos_5@, @crc:VictoryRoadDeluxe.battle_bay_draft_pos_6@},
  -- Staff places (CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_SLOT kinds).
  POS_COACH = 5, POS_MANAGER = 6,
  COACH_X = 600, COACH_Y = -745, COACH_SCALE = 1.1, HALF_COACH = {85, 64},
  MANAGER_PLACES = {}, -- the triangle under the bench column (VictoryRoadDeluxe.battle_bay_draft_manager_places)
  TXT_SLOT = @crc:VictoryRoadDeluxe.battle_bay_draft_slot@,
  TXT_PLAYER = @crc:VictoryRoadDeluxe.battle_bay_draft_player@,
  TXT_START = @crc:VictoryRoadDeluxe.battle_bay_draft_start@,
  TXT_START_MATCH = @crc:VictoryRoadDeluxe.battle_bay_draft_start_match@, -- the free match's question
  TXT_QUIT_ASK = @crc:VictoryRoadDeluxe.battle_bay_draft_quit_ask@,
  TXT_AUTO_ASK = @crc:VictoryRoadDeluxe.battle_bay_draft_auto_ask@,
  TXT_AUTO_KEY = @crc:VictoryRoadDeluxe.battle_bay_draft_auto_key@,
  TXT_PICK_ONE = @crc:VictoryRoadDeluxe.battle_bay_draft_pick_one@,
  SE_NG = @crc:sy0003@,
  TXT_KEYS = @crc:VictoryRoadDeluxe.battle_bay_draft_keys@,
  TXT_ERROR = @crc:VictoryRoadDeluxe.battle_bay_draft_error@,
  -- Layout in menu pixels (x from the left, y 0 at the top edge, negative downwards).
  PITCH_CX = 1150, MIRROR = 1, PITCH_TOP = -195, SLOT_SCALE = 1.05,
  FRAME_FIELD_CX = 119, FRAME_DY = -102, FRAME_SX = 2.05, FRAME_SY = 1.94,
  -- Bench layout.
  BENCH_X = 1680, BENCH_Y = -195, BENCH_DY = -112,
  BENCH_GREY = true,
  PRIO = 700,
  ANCHOR_X = -4000, ANCHOR_Y = 4000,
  REFRESH_FRAMES = 8,
  REAPPLY_FRAMES = 30,
  PROBE_FRAMES = 12,
  LEVEL = 40,
  -- The card draw's rarity argument for the card's own rarity, which VRFW's card style composer restyles.
  OWN_RARITY = 0,
  -- Mouse support (config.toml [draft] mouse).
  MOUSE = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_MOUSE@,
  HALF_SLOT = {56, 50},
  ZONE_KIT = -1, ZONE_TACTICS = -2, -- pointer zones of the kit unit and the tactic plates (not places)
  -- VictoryRoadDeluxe.battle_bay_draft_stray_scan logs visible instances of these layers within STRAY_X px of the left edge
  STRAY_X = 120,
  STRAY_LAYERS = {
    {"victoryroaddeluxe_battle_bay_draft_anchor", @crc:victoryroaddeluxe_battle_bay_draft_anchor@}, {"victoryroaddeluxe_battle_bay_draft_slot", @crc:victoryroaddeluxe_battle_bay_draft_slot@},
    {"victoryroaddeluxe_battle_bay_draft_card", @crc:victoryroaddeluxe_battle_bay_draft_card@}, {"victoryroaddeluxe_battle_bay_draft_pack_quad", @crc:victoryroaddeluxe_battle_bay_draft_pack_quad@},
    {"victoryroaddeluxe_battle_bay_draft_tactic", @crc:victoryroaddeluxe_battle_bay_draft_tactic@}, {"victoryroaddeluxe_battle_bay_draft_kit", @crc:victoryroaddeluxe_battle_bay_draft_kit@},
    {"victoryroaddeluxe_battle_bay_draft_pack_text", @crc:victoryroaddeluxe_battle_bay_draft_pack_text@}, {"victoryroaddeluxe_battle_bay_draft_pack_crest", @crc:victoryroaddeluxe_battle_bay_draft_pack_crest@},
    {"cmn05_01_cursor", @crc:cmn05_01_cursor@},
    {"vrfw_bb_page_guide", @crc:vrfw_bb_page_guide@},
    {"victoryroaddeluxe_battle_bay_roster_background", @crc:victoryroaddeluxe_battle_bay_roster_background@}, {"victoryroaddeluxe_battle_bay_roster_frame", @crc:victoryroaddeluxe_battle_bay_roster_frame@},
    {"victoryroaddeluxe_battle_bay_roster_title", @crc:victoryroaddeluxe_battle_bay_roster_title@}, {"victoryroaddeluxe_battle_bay_roster_blank", @crc:victoryroaddeluxe_battle_bay_roster_blank@},
    {"victoryroaddeluxe_battle_bay_roster_card", @crc:victoryroaddeluxe_battle_bay_roster_card@},
  },
  -- state
  -- mode: nil (closed), "formation", "pitch", "cands" (a player pack), "tactics" (a special tactic pack), "start", "quit"
  mode = nil, tile = -1, sel = 0, csel = 0, k = -1, tslot = -1, shown = nil, formation = 0, nextTactic = false,
  -- captain: the open player pack is the captain's; nextCaptain: it opens at the next step on the pitch
  captain = false, nextCaptain = false,
  slots = {}, cands = {}, pos = {}, where = {}, ready = {}, slotArgs = {}, opened = false, used = false, bypass = false,
  refresh = nil, reapply = nil, probe = nil, quitCo = nil,
  named = {},
  pk = nil,
  -- State of the free match.
  side = true, drawn = {}, ours = false, stash = {}, autoDecide = false,
  ptr = nil, mouse = true, polled = false, mouseDecided = false,
}

-- The managers' triangle under the last bench slot, centred on the bench column, with the bench column's gap between cards.
function VictoryRoadDeluxe.battle_bay_draft_manager_places()
  local B, L = VictoryRoadDeluxe.battle_bay_draft, VictoryRoadDeluxe.battle_bay_draft_layout
  VictoryRoadDeluxe.battle_bay_draft_pitch_look()
  local rowGap = -B.BENCH_DY
  local lastBench = B.BENCH_Y + 4 * B.BENCH_DY
  local top = lastBench - 2 * rowGap
  local gap = rowGap - L.CARD_HEIGHT * L.CARD_SCALE
  local half = (L.CARD_WIDTH * L.CARD_SCALE + gap) / 2
  B.MANAGER_PLACES = {{B.BENCH_X, top}, {B.BENCH_X - half, top - rowGap}, {B.BENCH_X + half, top - rowGap}}
end


function VictoryRoadDeluxe.battle_bay_draft_free()
  return VictoryRoadDeluxe.battle_bay_draft_host == "free_match"
end

-- State and look of the pack opening (players' and special tactics' candidates).
VictoryRoadDeluxe.battle_bay_draft_pack = {
  CMD = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_PACK@,
  QUAD = @crc:victoryroaddeluxe_battle_bay_draft_pack_quad@,
  TXT = @crc:victoryroaddeluxe_battle_bay_draft_pack_text@,
  CREST = @crc:victoryroaddeluxe_battle_bay_draft_pack_crest@,
  ART = VRFW.crc32("#/menu/220_img/victoryroaddeluxe_battle_bay_draft_pack/victoryroaddeluxe_battle_bay_draft_pack.g4tx"),
  -- The game's art of the effects: the card shines of the cards' atlas (VRFW.atlases.CARD_BASES) and two four-point
  -- stars (Modes/BattleBay/Menus/battle_bay_draft.toml loads their atlases); their crc32 are set by the look.
  ART_CARD = nil, ART_STAR = nil, ART_STAR_BEST = nil,
  STAR_ATLAS = "#/menu/102_team/team12/team12_11/team12_11.g4tx", STAR_BEST_ATLAS = "#/menu/102_team/team12/team12_07/team12_07.g4tx",
  SPR_SHINE = @crc:helper_ef01@, SPR_HOLO = @crc:basara_ef01@, SPR_STAR = @crc:gauge_eff_star01@, SPR_STAR_BEST = @crc:photo_star02@,
  MESH_QUAD = @crc:_icon_new01@,
  NODE_QUAD = @crc:icon_new01@,
  TXT_ON = @crc:_text_list01_on@, TXT_OFF = @crc:_text_list01_off@,
  STYLE = @crc:fs_28_w_cc_2d0_001@ --[[fs_28_w_cc_2d0_001: centred white, no outline]],
  STYLE_NAME = @crc:fs_28_b_cc_2d0_001@ --[[fs_28_b_cc_2d0_001: centred blue, no outline: the names on the light panel]],
  STYLE_TITLE = @crc:fs_32_w_lc_2d0_001@ --[[left aligned white: the round's title on the navy header]],
  TXT_SKIP = @crc:VictoryRoadDeluxe.battle_bay_draft_pack_skip@,
  -- commands
  VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@, POS = @crc:CMND_SET_LAYER_LOCAL_POS@, SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@, SPRITE = VRFW.commands.SET_SPRITE, PRIM_COLOR = @crc:CMND_SET_PRIM_COLOR@,
  PRIM_ALPHA = @crc:CMND_SET_PRIM_ALPHA@, TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, TEXT_VISIBLE = @crc:CMND_SET_MENU_TEXT_VISIBLE@, TEXT_STYLE = VRFW.commands.TEXT_STYLE,
  TEXT_ALPHA = @crc:CMND_SET_MENU_TEXT_ALPHA@, MODEL_ALPHA = @crc:CMND_SET_LAYER_MODEL_ALPHA@, PRIO = @crc:CMND_SET_DRAW_PRIORITY@, CHARA_INFO = @crc:CMND_GET_CHARA_INFO@, SE = @crc:CMND_SND_PLAY_SE@,
  -- Layout of the row under a card.
  N_CREST = 5, CREST_PX = 68, CREST_CX = 78, CREST_PAINT = "VictoryRoadDeluxe.battle_bay_draft_pack_crest",
  CREST_HIDE = {@crc:_list_base_xs01_off@, @crc:_list_base_xs01_on@, @crc:_list_base_xs01_ok@, @crc:_list_base_xs01_ol@,
                @crc:_icon_check01@},
  MESH_VISIBLE = VRFW.commands.NODE_VISIBLE,
  ROW_CREST = 44, ROW_GAP = 12, ROW_MARGIN = 14, NAME_SCALE = 0.82, NAME_MIN = 0.5, GLYPH = 13.5, ROW_Y = 30,
  crests = {}, -- the team each crest instance shows (VRFW.team.emblem)
  -- quad instances: the darkness, the panel and its header, per card a glow, a flash and a shine, the screen tint, the stars
  I_DIM = 0, I_PANEL = 1, I_HEADER = 2, I_GLOW = 3, I_FLASH = 8, I_SCREEN = 13, I_SHINE = 14, I_STAR = 19, N_STAR = 30, N_QUAD = 49,
  -- text instances: the title, the names under the cards, the skip line
  T_TITLE = 0, T_NAME = 1, T_HINT = 6, N_TXT = 7,
  PRIO_DIM = 705, PRIO_PANEL = 706, PRIO_HEADER = 707, PRIO_GLOW = 712, CARD_PRIO = 720, PRIO_FLASH = 726, PRIO_FX = 728,
  PRIO_TEXT = 740, PRIO_SCREEN = 745,
  -- Timings and sizes of the pack animation: [config.draft.pack] replaces them (VictoryRoadDeluxe.battle_bay_draft_pack_look).
  intro = 0.25, deal = 0.22, deal_stagger = 0.07, flip = 0.22, settle = 0.12, flash = 0.30, gap = 0.45,
  suspense = 0.40, outro = 0.28, dim = 0.72, scale = 1.6, spacing = 330,
  se_open = @crc:sy0000@, se_deal = @crc:sy0009@, se_reveal = @crc:sy0010@,
  se_best = @crc:sy0080@,
  panel_alpha = 0.82, panel_margin = 90, header_height = 64, glow_alpha = 0.32, gold_alpha = 0.55, shine = 0.40,
  shine_alpha = 0.6, holo_alpha = 0.85, stars = 5, stars_best = 10, star_life = 0.37, star_size = 18, star_reach = 190,
  rarity_glow = {@crc:victoryroaddeluxe_battle_bay_draft_pack_glow@},
  FPS = 60, CX = 960, CY = 540, SCREEN_W = 1920, SCREEN_H = 1080, BLEED = 780,
  -- the panel: its height over the cards' (header, name rows and margins), the cards' drop under its centre, the title
  PANEL_ROOM = 240, CARDS_DY = 4, TITLE_X = 50, TITLE_SCALE = 1.05, TEXT_HALF = 304, HINT_DY = 44, HINT_SCALE = 0.8,
  -- the large card at scale 1 (body _touch_chr01 154 x 116) and the tactic plate (soccer08_12 _cmd_base_t01 480 x 92),
  -- both centred on their layer origin
  CARD_W = 154, CARD_H = 116, TACTIC_W = 480, TACTIC_H = 92,
  LAND = 106.6 / 154.4, -- a large card landing at the small slot card's size
  DEAL_FROM_Y = 1180, GLOW_GROW = 1.16,
  -- Places the cursor arrow (cmn05_01_cursor, tip at the layer's origin, arrow to its left) at the focused card.
  CUR_DX = 6, CUR_DY = 0,
  PAUSE = 0.12,
  OVER = 0.12, OVER_BEST = 0.25, -- the turned card's bounce
  SEL_GROW = 1.08, SEL_LIFT = 16, -- the chosen card on the panel
  -- the shine's drift across the card, the best card's holo at rest (a part of holo_alpha) and its breathing
  SHINE_DRIFT = 0.25, HOLO_REST = 0.35, HOLO_SPEED = 0.08,
  -- the stars' spread: a golden-angle fan per card, the nearest at STAR_NEAR of the reach, wider than high, rising
  STAR_SEED = 7, GOLDEN_ANGLE = 2.39996, STAR_NEAR = 0.25, STAR_SPREAD = 0.618034, STAR_WIDE = 1.5, STAR_RISE = 12,
  STAR_BEST_GROW = 1.3,
  COL_DIM = @crc:victoryroaddeluxe_battle_bay_draft_pack_dim@, COL_PANEL = @crc:victoryroaddeluxe_battle_bay_draft_pack_panel@,
  COL_HEADER = @crc:victoryroaddeluxe_battle_bay_draft_pack_header@, COL_EDGE = @crc:victoryroaddeluxe_battle_bay_draft_pack_edge@,
  COL_GOLD = @crc:victoryroaddeluxe_battle_bay_draft_pack_gold@,
  COL_FLASH = @crc:victoryroaddeluxe_battle_bay_draft_pack_flash@, COL_SCREEN = @crc:victoryroaddeluxe_battle_bay_draft_pack_screen@, SCREEN_ALPHA = 0.55,
  spr = {},
  loaded = false,
}

-- Registers the Draft's card layers for the formation-card look of soccer_common's position_cards
-- (VRFW.formation_card_extra); called from the layers' setup, never at load.
function VictoryRoadDeluxe.battle_bay_draft_card_layers()
  local B = VictoryRoadDeluxe.battle_bay_draft
  VRFW.formation_card_extra = VRFW.formation_card_extra or {}
  VRFW.formation_card_extra[B.SLOT] = true
  VRFW.formation_card_extra[B.CARD] = true
end

function VictoryRoadDeluxe.battle_bay_draft_logger()
  return VictoryRoadDeluxe.battle_bay_logger(VictoryRoadDeluxe.battle_bay_draft, "VictoryRoadDeluxe.battle_bay_draft")
end

function VictoryRoadDeluxe.battle_bay_draft_log(...)
  VictoryRoadDeluxe.battle_bay_draft_logger()(...)
end

function VictoryRoadDeluxe.battle_bay_draft_text(id)
  return VRFW.host.text(id)
end

-- Reads the state of the draft script.
function VictoryRoadDeluxe.battle_bay_draft_info()
  local B = VictoryRoadDeluxe.battle_bay_draft
  local ok, team, phase, filled, total = funcLuaCommand(B.INFO)
  B.teamAsked = true
  -- The script names the Draft tile's team even when it has no pool (ok false), as the old constant did.
  if type(team) == "number" and team ~= 0 then
    B.team = team
  end
  if ok ~= true or type(phase) ~= "number" then
    -- Returns zeros when the mod's script gives no answer (it is off).
    return false, 0, 0, 0
  end
  return true, phase, filled or 0, total or 0
end

-- The Draft tile's team id (asked once from the script); 0 while the Draft is off.
function VictoryRoadDeluxe.battle_bay_draft_team()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if B.team == 0 and not B.teamAsked then
    VictoryRoadDeluxe.battle_bay_draft_info()
  end
  return B.team
end

function VictoryRoadDeluxe.battle_bay_draft_team_name()
  local ok, name = funcLuaCommand(VRFW.commands.TEAM_INFO, VictoryRoadDeluxe.battle_bay_draft_team(), 2)
  if ok and type(name) == "string" and name ~= "" then
    return name
  end
  return "Draft"
end

-- Returns the team on a grid tile.
function VictoryRoadDeluxe.battle_bay_draft_tile_team(tile)
  local B = VictoryRoadDeluxe.battle_bay_draft
  local rec = B.slotArgs[tile]
  local team = rec and rec[1] or nil
  if team == nil then
    local t = funcLuaCommand(B.PAGE_SLOT, tile)
    team = type(t) == "number" and t or 0
  end
  return team
end

function VictoryRoadDeluxe.battle_bay_draft_is_slot(slot)
  local team = VictoryRoadDeluxe.battle_bay_draft_team()
  return team ~= 0 and VictoryRoadDeluxe.battle_bay_draft_tile_team(slot) == team
end

function VictoryRoadDeluxe.battle_bay_draft_layer_visible(layer, count, on)
  for i = 0, count - 1 do
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, layer, i, on)
  end
end

-- both cursor labels of a card instance unhooked
function VictoryRoadDeluxe.battle_bay_draft_cursor_labels_off(layer, i)
  local B = VictoryRoadDeluxe.battle_bay_draft
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, layer, i, B.CARD_CURSOR, false)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, layer, i, B.CARD_CURSOR2, false)
end

-- Closes the team panel when it is open, since it holds the picker's 3D character.
function VictoryRoadDeluxe.battle_bay_draft_team_panel_close()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if VRFW.host.layers.open(B.TEAMINFO, 0) == true then
    funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER@, B.TEAMINFO)
    return true
  end
  return false
end

-- the anchor instance kept off screen and never drawn
function VictoryRoadDeluxe.battle_bay_draft_anchor_park(i)
  local B = VictoryRoadDeluxe.battle_bay_draft
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, B.ANCHOR, B.ANCHOR_X, B.ANCHOR_Y, 0, i)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, B.ANCHOR, i or 0, false)
end

-- Returns the card layer and instance that the D-pad direction (dx, dy) (dy > 0 = up) reaches from instance i of
-- layer by the retail formation screen's rule (soccer_formation_menu_inc CalcMoveFocusLayerByCircleCollision over the
-- shown instances 0..count-1); nil when no card lies that way, so the focus stays as on the retail screen.
function VictoryRoadDeluxe.battle_bay_draft_focus_move(layer, i, count, dx, dy)
  local B = VictoryRoadDeluxe.battle_bay_draft
  if type(CalcMoveFocusLayerByCircleCollision) ~= "function" then
    VictoryRoadDeluxe.battle_bay_draft_log("move: the retail formation focus rule is not in this script, the focus stays")
    return nil
  end
  local dir = (dy > 0 and B.DIR_UP) or (dy < 0 and B.DIR_DOWN) or (dx < 0 and B.DIR_LEFT) or (dx > 0 and B.DIR_RIGHT) or nil
  if dir == nil then
    return nil
  end
  local to, to_layer = CalcMoveFocusLayerByCircleCollision(layer, i, dir, count, B.NODE_BASE)
  if type(to) ~= "number" or to < 0 then
    return nil
  end
  return to_layer, to
end

-- a Draft card instance's name table, written once for the life of the menu (a second write corrupts the heap)
function VictoryRoadDeluxe.battle_bay_draft_name(layer, i)
  local B = VictoryRoadDeluxe.battle_bay_draft
  local key = layer .. ":" .. i
  if B.named[key] then
    return
  end
  B.named[key] = true
  NameSetting_CharaCardForSoccer(layer, i)
end

function VictoryRoadDeluxe.battle_bay_draft_guide(s)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, VictoryRoadDeluxe.battle_bay_draft.GUIDE, VictoryRoadDeluxe.battle_bay_draft.GUIDE_TEXT, s, 0)
  funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, VictoryRoadDeluxe.battle_bay_draft.GUIDE, VictoryRoadDeluxe.battle_bay_draft.GUIDE_TEXT, true, 0)
end

function VictoryRoadDeluxe.battle_bay_draft_filled()
  local n = 0
  for k = 0, #VictoryRoadDeluxe.battle_bay_draft.slots - 1 do
    if VictoryRoadDeluxe.battle_bay_draft.slots[k + 1].param ~= 0 then
      n = n + 1
    end
  end
  return n
end

-- the guide line of the current mode
function VictoryRoadDeluxe.battle_bay_draft_show_guide()
  local B = VictoryRoadDeluxe.battle_bay_draft
  local head = string.format("%s %d/%d  ·  ", VictoryRoadDeluxe.battle_bay_draft_team_name(), VictoryRoadDeluxe.battle_bay_draft_filled(), #B.slots)
  if B.mode == "pitch" then
    -- Clears the controls guide because the board has none.
    VRFW.footer_prompts.set(nil, B.MENU, {}, {guide = B.GUIDE, declared = false})
    local auto = ""
    if VictoryRoadDeluxe.battle_bay_draft_filled() < #B.slots then
      auto = VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_AUTO_KEY) .. "   "
    end
    VictoryRoadDeluxe.battle_bay_draft_guide(string.format("Draft %d/%d   ", VictoryRoadDeluxe.battle_bay_draft_filled(), #B.slots)
      .. auto .. VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_SIDE_KEYS))
  elseif B.mode == "cands" and B.captain then
    VictoryRoadDeluxe.battle_bay_draft_guide(head .. VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_PICK_CAPTAIN))
  elseif B.mode == "cands" then
    local rec = B.slots[B.k + 1]
    VictoryRoadDeluxe.battle_bay_draft_guide(head .. VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_POS[rec and rec.pos or 0]) .. ": " .. VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_PLAYER))
  elseif B.mode == "tactics" then
    VictoryRoadDeluxe.battle_bay_draft_guide(head .. VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_PICK_TACTIC))
  elseif B.mode == "start" then
    VictoryRoadDeluxe.battle_bay_draft_guide(VictoryRoadDeluxe.battle_bay_draft_text(VictoryRoadDeluxe.battle_bay_draft_free() and B.TXT_START_MATCH or B.TXT_START) .. "   " .. VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_KEYS)
      .. "   " .. VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_SIDE_KEYS))
  elseif B.mode == "quit" or B.mode == "auto" then
    VictoryRoadDeluxe.battle_bay_draft_guide(head .. VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_SLOT))
  end
end

-- Loads the slots from the script, one command per slot, because a single call's return values are capped.
function VictoryRoadDeluxe.battle_bay_draft_load_slots()
  local B = VictoryRoadDeluxe.battle_bay_draft
  local r = table.pack(funcLuaCommand(B.SLOTS))
  if r[1] ~= true then
    return false
  end
  B.slots, B.pos, B.where = {}, {}, {}
  VictoryRoadDeluxe.battle_bay_draft_manager_places()
  local bench, managers = 0, 0
  for k = 0, (r[2] or 0) - 1 do
    local q = table.pack(funcLuaCommand(B.SLOT_INFO, k))
    if q[1] ~= true or type(q[2]) ~= "number" then
      return false
    end
    -- role: the place's label text ids, left and right of the pitch's centre ([config.draft.roles]; 0 = none)
    local rec = {slot = q[2], pos = q[3], x = q[4], y = q[5], param = q[6], ph = q[7], role = {q[8] or 0, q[9] or 0}, captain = q[10] == true}
    rec.field = rec.pos ~= 0 and rec.slot >= 0 and rec.slot <= 10
    rec.staff = rec.pos == B.POS_COACH or rec.pos == B.POS_MANAGER
    B.slots[k + 1] = rec
    B.where[k] = {B.SLOT, k}
    if rec.field then
      B.pos[k] = {B.PITCH_CX, B.PITCH_TOP}
    elseif rec.pos == B.POS_COACH then
      B.pos[k] = {B.COACH_X, B.COACH_Y}
    elseif rec.pos == B.POS_MANAGER then
      managers = managers + 1
      B.pos[k] = B.MANAGER_PLACES[math.min(managers, #B.MANAGER_PLACES)]
    else
      B.pos[k] = {B.BENCH_X, B.BENCH_Y + bench * B.BENCH_DY}
      bench = bench + 1
    end
  end
  local okf, fm = funcLuaCommand(VRFW.commands.TEAM_INFO, VictoryRoadDeluxe.battle_bay_draft_team(), 3)
  B.formation = (okf and type(fm) == "number") and fm or 0
  VictoryRoadDeluxe.battle_bay_draft_place_field()
  return #B.slots > 0
end
