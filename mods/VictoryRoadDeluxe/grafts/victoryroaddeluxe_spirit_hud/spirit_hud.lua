-- The transformation cross of the Spirit and Mix slots in the match HUD: while the modifier (RB) is held, a ring like the
-- super-tactics widget with one plate per direct entry of the plates slot (CMND_VRFW_XSLOT_ENTRIES): the move's name, its
-- type icon, the input glyph, the reason or cost pill, the portrait of the aura's character or partner and the change
-- mode's cooldown bar. Layers: Features/Spirit/Menus/spirit_hud.toml; places: options.toml [config.transform_cross].
-- A slot that declares [list] gets the aura list instead: the same plates as a column of cards left of the retail technique
-- page (RB), shown exactly while the retail technique menu is shown (its own open and close events, reported to the list through
-- CMND_VRFW_XSLOT_LIST_SHOW), four fixed rows (an empty row keeps its place), each card's border filling while its chord is
-- held (places: [config.aura_list], border: [config.aura_border]).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.spirit_hud = type(VictoryRoadDeluxe.spirit_hud) == "table" and VictoryRoadDeluxe.spirit_hud or {}
local Hud = VictoryRoadDeluxe.spirit_hud
@SPIRIT_CARD@
local PlateLayer = @crc:soccer08_10_cmd_act_hiper_slot@
-- The atlas of the retail command plates (its grey-out sprites).
local PLATE_ATLAS = VRFW.crc32("#/menu/00_soccer/soccer08/soccer08_10/<LG>/soccer08_10.g4tx")
-- Anime tracks of the retail command plates whose names are not known: the ring's «active» anime
-- (OnSetupSoccerCommandActionMenuLayer) and the plate's «Active» anime (UpdateAnimeButtonCmdBase).
local RING_ANIME_TRACK, BUTTON_ANIME_TRACK = 365840886, 4054903817
-- The attach row of each plate instance on the ring (Features/Spirit/Menus/spirit_hud.toml).
local PLATE_ATTACH = {@crc:cr_transform_plate01@, @crc:cr_transform_plate02@, @crc:cr_transform_plate03@, @crc:cr_transform_plate04@}
-- The pill word of a usable aura list card whose entry is pressed by holding its chord: «Hold» alone, or «Hold» with the
-- technique's cost (`{1}`). Read once (nil until the first use).
local HoldWord = {
  alone = @crc:VictoryRoadDeluxe.aura_list_hold@,
  with_cost = @crc:VictoryRoadDeluxe.aura_list_hold_cost@,
  texts = nil,
}
-- Each entry of the transformation cross (in the order the mod declares its direct entries) has a plate instance.
local ENTRY_COUNT = 4
local ENTRY_LAST = ENTRY_COUNT - 1
local COMMAND_ENTRIES = @crc:CMND_VRFW_XSLOT_ENTRIES@  -- The direct entries of the plates slot running the match.
local SKILL_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@ --[[CMND_GET_SOCCER_SKILL_INFO: 4 name id, 7 element, 13 aura type]]
local PlateCubes = {@crc:_cmd_tp_cube01@, @crc:_cmd_tp_cube02@, @crc:_cmd_tp_cube03@, @crc:_cmd_tp_cube04@, @crc:_cmd_tp_cube05@}
local plateLast = {}
local ringAttachDue = -1
local spirit_ho_set = {}       -- LOCAL_POS applied to each plate instance ("dx,dy")
local spirit_ho_slide = {}
local spirit_ho_want = false   -- last corner placement (the list-open transition starts the slide)
-- Per-instance state.
local spirit_cd = {swapped = false, shown = nil, geo = nil, total = 0, logs = 0, inst = 1}
-- Writes one line of the hud's log.
local function hud_log(...)
  spirit_cd.logger = spirit_cd.logger or VRFW.logger.new("VictoryRoadDeluxe spirit hud")
  spirit_cd.logger(...)
end
local spirit_fold = {
  full_width = 436, input_x = -184, name_left = -163, logo_left = -103,
  quad_right = 185, band_margin = 19, visible_right = 172, icon_x = -246, icon_size = 43,
  -- the painted left end of the plate sprite (cmd_base_*: its columns 2..480 of 496 on the 436-wide quad from x -251; the
  -- right end is visible_right), the card's own bounds the hold border wraps
  painted_left = -249,
  quads = {
    {@crc:_cmd_base_sp01@, -251, 436, 68},
    {@crc:_cmd_base_sp_add01@, -251, 436, 68},
    {@crc:_cmd_base_sp_add02@, -251, 436, 68},
    {@crc:_cmd_base_sp_grayout01@, -251, 436, 68},
    {@crc:_sp_ring02@, -279, 480, 112},
    {@crc:_cmd_base_sp_effect01@, -232, 464, 64},
    {@crc:_cmd_base_sp_blank01@, -244, 488, 80},
  },
  progress = 0, input_shift = 0, width = nil, band = {}, shift = {}, icon = {}, logo = {},
}
-- The plates in the retail super-tactics look (Features/Spirit/Menus/spirit_hud.toml: layer cr_transform_tactics_plate, a copy of
-- soccer08_12_tactics_cmd hung on the ring's rows cr_transform_tactics01..04), drawn while a mod declares that look for the
-- command plates (CMND_VRFW_HUD_SKIN); `on` is read when the menu starts. The band is the painted part of the plate sprite in
-- its layout (x right, y up, origin at the plate's centre).
local TacticsPlate = {
  skin = false,   -- a mod declares the look for the command plates
  on = false,     -- the plates are drawn in it: the skin, except for the aura list, whose cards wear their aura kind's plate
  layer = @crc:cr_transform_tactics_plate@,
  attach = {@crc:cr_transform_tactics01@, @crc:cr_transform_tactics02@, @crc:cr_transform_tactics03@, @crc:cr_transform_tactics04@},
  name = @crc:_text_cmd01@,
  icon = @crc:_icon_tactics_dmy01@,
  icon_slot = @crc:icon_tactics_dmy01@,
  grayout = @crc:_cmd_base_t_grayout01@,
  special_marks = @crc:_pos_base03@ --[[the retail special tactic's marks]],
  band_left = -220, band_right = 220, band_half_height = 26,
}

-- The aura menu at the bottom left of the match HUD, open only while the modifier is held: a ring like the super-tactics widget
-- beside it, with the modifier's glyph in the centre and the type icon of each entry at its arrow's place, and one plate per
-- existing entry. A closed menu draws nothing, so the HUD shows only the retail widgets.
-- Its places are the part's [config.transform_cross], read through VRFW.host.config_or_warn (nil until then).
Hud.TRANSFORM_CROSS = nil
-- The aura list (the slot's [list], docs/framework/extra-slot.md §7.8.2): a column of cards left of the retail technique page,
-- one fixed row per direct entry (an entry with nothing for the player leaves its row empty), shown with the retail technique
-- menu; holding an entry's chord (RB + its D-pad direction) fills its card's border and presses it when full. `on` = the slot
-- declares the list; its places are the part's [config.aura_list] (`place`, nil until read); `anchor` is the technique page's
-- left end (x) and the height of its rows' centre (y), screen layout units from the left and the top, read once per opening of
-- the technique menu at the frame after its open event (`anchor_at`, the tick from which it is read: the page's own place and
-- scale, written by the game and Basic QOL in that event, are in the layer's global transform from then on); `holding` is the
-- entry being held (-1 = none), `progress` its hold (0..1), `fired` whether the hold pressed it.
Hud.list = {on = false, open = false, holding = -1, progress = 0, fired = false, place = nil, failed = false, anchor = nil, anchor_at = nil}
-- The retail technique menu (soccer_command_action_menu_inc): SetupSkillCmdInfo shows its rows while the technique mode is on
-- (UpdateAnimeMoveOffsetCmdBase(true): RB held in open play), the player's command mode runs (IsEnableExecCharaCmdMode) or a
-- battle asks for them (OnUpdateCtrlCharaBaseCommandActionInfo: (a3 or a4) and a5 == false). `reported` is the last open state
-- sent to the list; the LB tactics menu (`tactics`) takes the screen from both.
Hud.tech = {mode = false, battle = false, open = false, tactics = false, reported = nil}
-- The menu event that tells the open state of the technique menu to the match HUD (1 open, 0 closed).
Hud.TECH_MENU_EVENT = "VictoryRoadDeluxe.technique_menu"
local CROSS_DIRECTION_NAME = {[1] = "up", [2] = "left", [3] = "right", [4] = "down"}
local spirit_cross = {held = false, tactics_ring_hidden = false, reasons = nil, logged = {}, ring = {}, fit = {}, pill = {}, rows = {}, row_count = 0, config_failed = false, rects_logged = false, measure_logged = false}
-- The ring, a copy of the retail super-tactics widget (Features/Spirit/Menus/spirit_hud.toml).
local RingLayer = @crc:cr_transform_ring@
local RING_NATIVE_SIZE = 144
-- The ring's centre in its layout: the layer's origin is the bottom right corner of the 1920 x 1080 screen (x right, y up).
local RING_LAYOUT_X, RING_LAYOUT_Y = -130, 429
local SCREEN_WIDTH, SCREEN_HEIGHT = 1920, 1080
local RING_BAND = @crc:_tactics_guide_base01@
-- The ring's art nodes (the copied soccer08_14 widget), hidden while the aura list uses the ring only as the cards' anchor.
local RING_ART = {
  RING_BAND, @crc:_tactics_guide_eff01@, @crc:_tactics_guide_eff02@, @crc:_tactics_ring_base01@, @crc:_st_ring01@,
  @crc:_tactics_gage_base01@, @crc:_pos_tactics01@, @crc:_pos_tactics02@, @crc:_text_btn01@,
  @crc:_icon_tactics_g_dmy01@, @crc:_icon_tactics_g_dmy02@, @crc:_icon_tactics_g_dmy03@,
  @crc:_icon_sp_tactics_dmy01@,
}
local RING_GLYPH = @crc:_text_btn01@
local RING_PULSE_GROUP = @crc:_pos_sp_tactics01@ --[[the retail special tactic's pulsing base, never shown]]
local RING_ICON_ATLAS = VRFW.crc32("#/menu/200_icon/15_icon_common/<LG>/icon_common.g4tx")
-- The icon of each arrow by direction code: its mesh, its texture slot and its colour row.
local RING_ICONS = {
  [1] = {@crc:_icon_tactics_g_dmy01@, @crc:icon_tactics_g_dmy01@, @crc:tactics_dmy01@},
  [2] = {@crc:_icon_tactics_g_dmy02@, @crc:icon_tactics_g_dmy02@, @crc:tactics_dmy02@},
  [3] = {@crc:_icon_sp_tactics_dmy01@, @crc:icon_sp_tactics_dmy01@, @crc:tactics_dmy04@},
  [4] = {@crc:_icon_tactics_g_dmy03@, @crc:icon_tactics_g_dmy03@, @crc:tactics_dmy03@},
}
-- The two text layers of a plate (frozen built objects): layer, attach row on the plate, the text node it shows.
local CAPTION_LEFT_TEXT, CAPTION_PILL_TEXT = @crc:_text_btn01@, @crc:_text_btn02@
local CAPTION_PILL_BAND = @crc:_pw_guide01@
local CAPTION_TEXTS = {CAPTION_LEFT_TEXT, CAPTION_PILL_TEXT}
local PillLayer, NameLayer = @crc:cr_transform_pill@, @crc:cr_transform_name@
local CAPTION_PILL, CAPTION_NAME = 1, 2
local CAPTION_LAYERS = {
  [CAPTION_PILL] = {layer = PillLayer, attach = @crc:cr_transform_pill01@, text = CAPTION_PILL_TEXT},
  [CAPTION_NAME] = {layer = NameLayer, attach = @crc:cr_transform_name01@, text = CAPTION_LEFT_TEXT},
}
local COMMAND_TEXT_SIZE = @crc:CMND_GET_MENU_TEXT_RECT_SIZE@ -- (layer, instance, text node) -> width, height of the node's text
-- The recast ring of a greyed card (owner 2026-12-10, in place of the «N seg.» and «Ahora no» pills): the retail
-- technique cooldown ring (a copy of the retail object soccer08_10_p3_recast_gauge, Menus/spirit_hud.toml) where the pill
-- stands, instance i on plate i like the pill. Its bar is the retail one (group `bar`, rate recast01: the share of the
-- wait done, 0 = the red ring full): reason 6 (a cooldown) shows the entries command's cooldown per mille, reasons 2
-- and 3 (the aura cannot start here and now) the full ring; a ready card has none.
local REASON_COOLDOWN = 6
local RECAST_FULL_REASONS = {[2] = true, [3] = true}
local RecastRing = {layer = @crc:vrd_aura_recast_ring@, attach = @crc:vrd_aura_recast_ring01@, group = @crc:bar@,
  bar = @crc:recast01@, rate = {}, shown = {}}

-- The one-word reason of a greyed entry: the reason code of the entries command, then the menu_text row.
-- Reason 7 (the form is out) has no word: the owner removed the «Active» pill (2026-11-28); the card is only greyed.
local CROSS_REASON_ROWS = {
  [4] = "VictoryRoadDeluxe.spirit_cross_why_tension", [5] = "VictoryRoadDeluxe.spirit_cross_why_cost",
  [8] = "VictoryRoadDeluxe.spirit_cross_why_locked", [9] = "VictoryRoadDeluxe.spirit_cross_why_group", [10] = "VictoryRoadDeluxe.spirit_cross_why_limit",
  [12] = "VictoryRoadDeluxe.spirit_cross_why_limit", [13] = "VictoryRoadDeluxe.spirit_cross_why_limit", [14] = "VictoryRoadDeluxe.spirit_cross_why_armour",
  [15] = "VictoryRoadDeluxe.spirit_cross_why_locked", [16] = "VictoryRoadDeluxe.spirit_cross_why_locked", [17] = "VictoryRoadDeluxe.spirit_cross_why_duel",
  [19] = "VictoryRoadDeluxe.spirit_cross_why_furor",
}
local CROSS_REASON_IDS = {
  ["VictoryRoadDeluxe.spirit_cross_why_tension"] = @crc:VictoryRoadDeluxe.spirit_cross_why_tension@, ["VictoryRoadDeluxe.spirit_cross_why_furor"] = @crc:VictoryRoadDeluxe.spirit_cross_why_furor@,
  ["VictoryRoadDeluxe.spirit_cross_why_cost"] = @crc:VictoryRoadDeluxe.spirit_cross_why_cost@,
  ["VictoryRoadDeluxe.spirit_cross_why_locked"] = @crc:VictoryRoadDeluxe.spirit_cross_why_locked@,
  ["VictoryRoadDeluxe.spirit_cross_why_group"] = @crc:VictoryRoadDeluxe.spirit_cross_why_group@, ["VictoryRoadDeluxe.spirit_cross_why_limit"] = @crc:VictoryRoadDeluxe.spirit_cross_why_limit@,
  ["VictoryRoadDeluxe.spirit_cross_why_armour"] = @crc:VictoryRoadDeluxe.spirit_cross_why_armour@, ["VictoryRoadDeluxe.spirit_cross_why_duel"] = @crc:VictoryRoadDeluxe.spirit_cross_why_duel@,
  ["VictoryRoadDeluxe.spirit_cross_why_no_spirit"] = @crc:VictoryRoadDeluxe.spirit_cross_why_no_spirit@, ["VictoryRoadDeluxe.spirit_cross_why_no_miximax"] = @crc:VictoryRoadDeluxe.spirit_cross_why_no_miximax@,
}
-- Returns the reason word of a greyed entry on page `page` ("" when the text is missing).
local function ReasonWord(reason, page)
  local row = CROSS_REASON_ROWS[reason]
  if reason == 18 then
    -- The form the entry comes from is not out: the armour's keshin, the inherited spirit's Mix-Max.
    row = page == 4 and "VictoryRoadDeluxe.spirit_cross_why_no_miximax" or "VictoryRoadDeluxe.spirit_cross_why_no_spirit"
  end
  if row == nil then
    return ""
  end
  if spirit_cross.reasons == nil then
    spirit_cross.reasons = {}
  end
  local word = spirit_cross.reasons[row]
  if word == nil then
    word = VRFW.host.text(CROSS_REASON_IDS[row])
    spirit_cross.reasons[row] = word
  end
  return word
end

-- Forgets what every plate last drew: the next frame draws them all, and the plates hang on the ring again.
local function PlateReset()
  plateLast = {}
  for entry = 1, ENTRY_COUNT do
    plateLast[entry] = {st = -1, skill = 0, glyph = ""}
  end
  ringAttachDue = -1
  spirit_ho_set = {}
  spirit_ho_slide = {}
end
PlateReset()

function Hud.init()
  PlateReset()
  spirit_cross.held = false
  -- A new menu has its own tactics ring layer, whose root group starts shown.
  spirit_cross.tactics_ring_hidden = false
  spirit_cross.ring, spirit_cross.rows, spirit_cross.row_count = {}, {}, 0
  spirit_cross.fit = {}
  spirit_cross.rects_logged = false
  -- The look of the plates: the retail super-tactics plate when a mod declares it for the command plates, else the move-row plate.
  local okl, look = VRFW.host.try_command(@crc:CMND_VRFW_HUD_SKIN@, "command_plates")
  TacticsPlate.skin = okl and look == "tactics_plate"
  TacticsPlate.on = TacticsPlate.skin
  -- A new menu starts with the technique menu closed.
  Hud.tech.mode, Hud.tech.battle, Hud.tech.open, Hud.tech.tactics, Hud.tech.reported = false, false, false, false, nil
  Hud.list.anchor = nil
  Hud.tech_report()
end

function Hud.setup_layer(a1, a2)
  if a1 == PlateLayer then
    -- The card itself is the instance's paint (VRFW.paint), which runs again right after this setup.
    spirit_ho_set[a2 + 1] = nil
    Hud.border.swapped[a2 + 1], Hud.border.drawn[a2 + 1], Hud.border.progress[a2 + 1] = false, false, 0
    Hud.border.press[a2 + 1] = 0   -- a set-up layer draws its art in its own colour
    if a2 == spirit_cd.inst then
      spirit_cd.swapped, spirit_cd.shown, spirit_cd.geo = false, nil, nil   -- a set-up layer has its retail sprite back
    end
  elseif a1 == @crc:cr_hiper_chr_icon@ --[[the plate portrait, shown by Hud.plate_face]]
    or a1 == @crc:cr_hiper_input@ --[[the input column, shown by Hud.input_draw]] then
    VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2, false)
  elseif a1 == TacticsPlate.layer then
    VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2, false)
    if TacticsPlate.on and plateLast[a2 + 1] ~= nil then
      plateLast[a2 + 1].st = -1
      plateLast[a2 + 1].shown = false
      spirit_ho_set[a2 + 1] = nil
    end
  elseif a1 == PillLayer or a1 == NameLayer then
    VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2, false)
  elseif a1 == RecastRing.layer then
    -- as the retail recast gauges' OnSetupLayer: hidden, the bar bound at rest. The bind takes the group's index, the
    -- answer of GET_GROUP_INDEX itself (try_menu_command answers its status first: binding to that `true` left the bar
    -- unbound, so no rate moved it and the ring never filled, owner 2026-12-11)
    VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2, false)
    local group = VRFW.host.menu_command(VRFW.commands.GET_GROUP_INDEX, a1, a2, RecastRing.group)
    if type(group) ~= "number" then
      hud_log("recast ring " .. tostring(a2) .. ": no group index for its bar (" .. tostring(group) .. "): the ring cannot fill")
      return
    end
    VRFW.host.try_menu_command(VRFW.commands.GROUP_RESET, a1, RecastRing.bar, group, a2)
    VRFW.host.try_menu_command(VRFW.commands.GROUP_RATE, a1, RecastRing.bar, 0, 0, a2)
    RecastRing.rate[a2 + 1], RecastRing.shown[a2 + 1] = nil, false
  elseif a1 == RingLayer then
    -- The ring starts like the retail widget (its «active» animation), hidden until the aura menu opens.
    VRFW.host.try_menu_command(@crc:CMND_PLAY_ANIME_TYPE@, a1, a2, @crc:active@, 0, RING_ANIME_TRACK)
    VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2, false)
    spirit_cross.ring = {}
    ringAttachDue = -1
  end
end

-- Hangs every plate instance on its attach row of the ring.
local function PlatesAttach()
  for i = 1, #PLATE_ATTACH do
    VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, RingLayer, 0, PLATE_ATTACH[i], true)
  end
  for i = 1, #TacticsPlate.attach do
    VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, RingLayer, 0, TacticsPlate.attach[i], true)
  end
end

-- Returns the pill word of a card pressed by holding its chord: «Hold», or «Hold» with `cost` when the entry shows a cost.
local function HoldPillWord(cost)
  if HoldWord.texts == nil then
    HoldWord.texts = {alone = VRFW.host.text(HoldWord.alone), with_cost = VRFW.host.text(HoldWord.with_cost)}
  end
  if cost == nil then
    return HoldWord.texts.alone
  end
  return (string.gsub(HoldWord.texts.with_cost, "{1}", function() return tostring(cost) end))
end

-- Returns field `what` of move `skill` (CMND_GET_SOCCER_SKILL_INFO), nil when it has none.
local function SkillInfo(skill, what)
  local ok, v = funcLuaCommand(SKILL_INFO, skill, what)
  if ok and type(v) == "number" then
    return v
  end
  return nil
end

local COMMAND_MXP = @crc:CMND_VICTORYROADDELUXE_SPIRIT_FUSION_PARTNER@
local COMMAND_APPEARANCE = @crc:CMND_VRFW_APPEARANCE@
local SUB_MESH = @crc:_icon_sp_sub_dmy01@
-- The widget's placeholder meshes at the plate's right end, white boxes when left visible
local function PlateHideDummies(L, inst, face)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L, SUB_MESH, false, inst)   -- face: own layer
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L, @crc:_num_at_cmd_dmy01@, false, inst)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L, @crc:_gtxt_cmd_at01@, false, inst)
end
-- The card's portrait at the band's right end: the retail move plate's own portrait object
-- (soccer08_10_p5_aura_skill_chara_icon, Menus/spirit_hud.toml): a 156 x 156 face quad whose mask (cmd_chr_msk01) shows
-- only its 52 high middle strip. The graft scales it evenly so that strip is the card's band
-- ([config.transform_cross] portrait_top .. portrait_bottom), so the face fills the card and stays clipped to it.
local PortraitLayer = @crc:cr_hiper_chr_icon@
local PORTRAIT_ATTACH = @crc:cr_hiper_chr01_r@ --[[its attach row on the plate (the band's top right corner)]]
-- The retail shadow under the face, wider than the card: hidden.
local PORTRAIT_SHADOW = @crc:_cmd_chr_base01@
local PORTRAIT_FACE_R = 78                      -- right end of the face quad _cmd_chr_dmy01 (layout)
local PORTRAIT_WINDOW_H = 52                    -- height of the mask's window, centred on the layer origin (layout)
Hud.FACE_H = 52
Hud.FACE_DX, Hud.FACE_DY = 0, 0   -- extra shift of the card's band corner (plate layer units)
local spirit_chr_logs = 0
-- The plate's painted band (_cmd_base_sp01): its joint's height over _pos_base01 and the band's half height.
local PLATE_BASE, PLATE_BASE_Y, PLATE_BAND = @crc:_cmd_base_sp01@, 28, 26
local POSITION_BASE = @crc:_pos_base01@
-- The face each plate instance shows (key: own skill, partner, mode change partner; ok: a face is painted).
local spirit_face = {}
for entry = 1, ENTRY_COUNT do
  spirit_face[entry] = {}
end
-- The portrait is a paint of its own layer instance (VRFW.paint): drawn when that instance is set up, and again after
-- every later setup, whose Hud.setup_layer hides it. A face asked before the portrait instance's setup is never lost.
local PORTRAIT_PAINT = "VictoryRoadDeluxe.spirit_hud.portrait"
-- Every face of a plate (aura art or partner) goes on the portrait object's one face quad.
local PLATE_PORTRAIT_RULES = {frame = {mesh = @crc:_cmd_chr_dmy01@, slot = @crc:cmd_chr_dmy01@}}

-- The portrait's window on the card ([config.transform_cross], plate units from the plate's origin, y up): its top, its bottom
-- and its room from the band's right end. Nil until the config is read.
local function portrait_fit()
  local place = Hud.TRANSFORM_CROSS
  if place == nil then
    return nil
  end
  return place.portrait_top, place.portrait_bottom, place.portrait_inset
end

function Hud.plate_face_hide(inst)
  VRFW.paint.off(PortraitLayer, inst, PORTRAIT_PAINT)
  VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_VISIBLE@, PortraitLayer, inst, false)
  if spirit_face[inst + 1] ~= nil then
    spirit_face[inst + 1].key, spirit_face[inst + 1].ok = nil, false
  end
end

local function PortraitPlace(inst)
  VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, PlateLayer, inst, PORTRAIT_ATTACH, true)
  local top, bottom, inset = portrait_fit()
  if top == nil then
    return
  end
  -- One plate unit in the attach row's units; the mask window becomes the portrait window's height, scaled evenly (the
  -- art keeps its aspect, the mask crops it), the face quad's right end inset plate units left of the band's, the mask
  -- window's centre on the portrait window's centre (the attach row is the band's top, Hud.FACE_H / 2 over the origin).
  local unit = Hud.PLATE_SCALE or 1
  local k = (top - bottom) / PORTRAIT_WINDOW_H * unit
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, PortraitLayer, k, k, 1, inst)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, PortraitLayer, Hud.FACE_DX - inset * unit - PORTRAIT_FACE_R * k,
    Hud.FACE_DY - (Hud.FACE_H / 2 - (top + bottom) / 2) * unit, 0, inst)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, PortraitLayer, PORTRAIT_SHADOW, false, inst)
end

-- Asks the plate's portrait (the aura's art, the Mix partner or the mode change partner); returns true when plate `inst`
-- shows a face.
function Hud.plate_face(L, inst, hdl, pover, skill)
  if type(VictoryRoadDeluxe.spirit_card) ~= "table" or type(VictoryRoadDeluxe.spirit_card.portrait) ~= "function" then
    Hud.plate_face_hide(inst)
    return false
  end
  local t = nil
  if skill ~= nil and skill ~= 0 then
    t = VictoryRoadDeluxe.spirit_card.aura_type(skill)
  end
  local fusion, mc, own = nil, nil, skill
  local function key(param)
    local okk, k = VRFW.host.try_command(VRFW.commands.PARAM_TO_CHARA, param)
    if okk and type(k) == "number" and k ~= 0 then
      return k
    end
    return param
  end
  if pover ~= nil and pover ~= 0 then
    mc = {face = key(pover)}
  elseif t == 2 or t == nil or t == 255 then
    local okf, partner, spirit = VRFW.host.try_command(COMMAND_MXP, hdl, skill or 0)
    if okf and type(partner) == "number" and partner ~= 0 then
      fusion = {face = key(partner)}
    elseif okf and t == nil and type(spirit) == "number" and spirit ~= 0 then
      own = spirit
      t = VictoryRoadDeluxe.spirit_card.aura_type(spirit)
    end
  end
  if fusion == nil and mc == nil and (t == nil or VictoryRoadDeluxe.spirit_card.FACE_BY_TYPE[t] == nil) then
    Hud.plate_face_hide(inst)
    return false
  end
  local fc = spirit_face[inst + 1]
  local key = tostring(own or 0) .. ":" .. tostring(fusion and fusion.face or 0) .. ":" .. tostring(mc and mc.face or 0)
  if fc.key == key and fc.ok then
    -- The same face is painted.
    return true
  end
  fc.key, fc.ok = key, true
  VRFW.paint.on(PortraitLayer, inst, PORTRAIT_PAINT, function()
    Hud.portrait_paint(inst, hdl, skill, own, fusion, mc, t)
  end)
  return fc.ok
end

-- Paints the portrait of plate `inst` on its set-up portrait instance (Hud.plate_face's paint).
function Hud.portrait_paint(inst, hdl, skill, own, fusion, mc, t)
  local fc = spirit_face[inst + 1]
  PortraitPlace(inst)
  -- Context «hiper_plates» (VRFW appearance): the match's partner rule draws a fused base's face for his partner's key;
  -- these plates show the Mix partner himself on purpose.
  local okp, shown = pcall(VictoryRoadDeluxe.spirit_card.portrait, PortraitLayer, own or 0, fusion, mc, "hiper_plates", inst, PLATE_PORTRAIT_RULES)
  local ok = okp and shown ~= nil and shown ~= 0
  fc.ok = ok
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, PortraitLayer, inst, ok)
  if spirit_chr_logs < 12 then
    spirit_chr_logs = spirit_chr_logs + 1
    local what = "own"
    if fusion ~= nil then
      what = "partner"
    elseif mc ~= nil then
      what = "mode change"
    elseif own ~= skill then
      what = string.format("spirit %08X", own or 0)
    end
    VRFW.host.try_command(@crc:CMND_VRFW_LOG_DEBUG@, "spirit hud", "plate portrait", tostring(inst), tostring(hdl),
      string.format("%08X", skill or 0), "type " .. tostring(t), what,
      okp and tostring(shown) or ("error " .. tostring(shown)))
  end
end

-- The retail menu_text row of the miximax command («Miximax Trans», glossary row mixi_trans; menu_text -493935162).
local MIXI_TRANS_TEXT = 3801032134
-- The name text of a miximax / soul aura: a miximax card shows only the retail «Miximax Trans» row, no partner name
-- (owner 2026-12-05); a soul aura's name is built as retail UpdateSkillCmdSkillName builds it (its character's name).
function Hud.aura_name(skill, name, auraType)
  if IsAuraSkillMixiMax(auraType) then
    return VRFW.host.text(MIXI_TRANS_TEXT)
  end
  if not IsAuraSkillSoul(auraType) then
    return name
  end
  local s = ""
  local _, chara = funcLuaCommand(SKILL_INFO, skill, 17)
  if type(chara) == "number" and chara ~= 0 then
    local _, n = funcLuaCommand(@crc:CMND_GET_CHARA_INFO@, chara, 0)
    if type(n) == "string" then
      s = n
    end
  end
  local conv = funcLuaCommand(@crc:CMND_TEXT_CONVERT@, name, 0, @crc:CHARA_NAME@, s)
  if type(conv) == "string" then
    return conv
  end
  return name
end

local InputLayer = @crc:cr_hiper_input@
local INPUT_ATTACH = @crc:cr_hiper_input01@ --[[its attach row on the plate]]
local INPUT_TOP = @crc:_text_btn01@
local INPUT_BOTTOM = @crc:_text_btn02@
-- The layer's dark guide pill (_pw_guide01, parked off screen by the layout) becomes the modifier's pill behind the top glyph,
-- whose centre is (0, 17) in the layout (_text_btn01: 36 x 36 at -18, 35; y up).
local INPUT_PILL = @crc:_pw_guide01@
local INPUT_TOP_X, INPUT_TOP_Y = 0, 17
Hud.INPUT_K = 0.8
Hud.INPUT_DX, Hud.INPUT_DY = 0, 0  -- extra shift of the column (plate layer units)
local spirit_glyph_logs, spirit_glyph_last = 0, {}
-- The loader's face-button tags are the move cross's commands (<CMD_DECIDE_CMD_R_DOWN> and so on).
Hud.INPUT_TAGS = {["<CMD_DECIDE_CMD_R_DOWN>"] = "<CMD_ENTER>", ["<CMD_DECIDE_CMD_R_RIGHT>"] = "<CMD_BACK>",
  ["<CMD_DECIDE_CMD_R_LEFT>"] = "<CMD_FUNC4>", ["<CMD_DECIDE_CMD_R_UP>"] = "<CMD_FUNC3>"}

function Hud.input_hide(inst)
  VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_VISIBLE@, InputLayer, inst, false)
end

function Hud.input_draw(inst, top, bottom)
  VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, PlateLayer, inst, INPUT_ATTACH, true)
  local k = Hud.INPUT_K * (Hud.PLATE_SCALE or 1)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, InputLayer, k, k, 1, inst)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, InputLayer, Hud.INPUT_DX + spirit_fold.input_shift, Hud.INPUT_DY, 0, inst)
  local r1 = funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, InputLayer, INPUT_TOP, top, inst)
  local r2 = funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, InputLayer, INPUT_BOTTOM, bottom, inst)
  funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, InputLayer, INPUT_TOP, top ~= "", inst)
  funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, InputLayer, INPUT_BOTTOM, bottom ~= "", inst)
  local list = Hud.list.place
  if top ~= "" and list ~= nil then
    -- A square: one side for both
    local side = list.modifier_pill_size
    funcLuaMenuCommand(VRFW.commands.NODE_SIZE, InputLayer, inst, INPUT_PILL, side, side)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, InputLayer, inst, INPUT_PILL, 0,
      INPUT_TOP_X + list.modifier_pill_dx - side / 2)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, InputLayer, inst, INPUT_PILL, 1,
      INPUT_TOP_Y + list.modifier_pill_dy + side / 2)
  end
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, InputLayer, INPUT_PILL, top ~= "" and list ~= nil, inst)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, InputLayer, inst, top ~= "" or bottom ~= "")
  return r1, r2
end

function Hud.caption_hide(inst)
  for i = 1, #CAPTION_LAYERS do
    VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_VISIBLE@, CAPTION_LAYERS[i].layer, inst, false)
  end
  spirit_cross.pill[inst + 1] = nil
end

-- Sizes the pill's dark band and its word's box (its centred style shrinks a long word to the box's width) to
-- [config.transform_cross] pill_width x pill_height, right end on the layer's origin, centred on its height.
local function PillBoxPlace(layer, inst)
  local place = Hud.TRANSFORM_CROSS
  local w, h = place.pill_width, place.pill_height
  for _, node in ipairs({CAPTION_PILL_BAND, CAPTION_PILL_TEXT}) do
    funcLuaMenuCommand(VRFW.commands.NODE_SIZE, layer, inst, node, w, h)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, layer, inst, node, 0, -w)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, layer, inst, node, 1, h / 2)
  end
end

-- Shows `text` on one text layer of plate `inst` at `scale` against the plate, `dx`, `dy` from the input column.
local function CaptionLayer(index, inst, text, scale, dx, dy, red, green, blue)
  local caption = CAPTION_LAYERS[index]
  local layer = caption.layer
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, PlateLayer, inst, caption.attach, true)
  local k = scale * (Hud.PLATE_SCALE or 1)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, layer, k, k, 1, inst)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, layer, dx + spirit_fold.input_shift, dy, 0, inst)
  for i = 1, #CAPTION_TEXTS do
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, layer, CAPTION_TEXTS[i], CAPTION_TEXTS[i] == caption.text and text ~= "", inst)
  end
  if caption.text == CAPTION_PILL_TEXT and text ~= "" then
    PillBoxPlace(layer, inst)
  end
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, layer, CAPTION_PILL_BAND, caption.text == CAPTION_PILL_TEXT and text ~= "", inst)
  local set = funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, layer, caption.text, text, inst)
  funcLuaMenuCommand(VRFW.commands.TEXT_RGB, layer, inst, caption.text, red, green, blue)
  if text ~= "" and not spirit_cross.logged["text" .. index] then
    spirit_cross.logged["text" .. index] = true
    hud_log("cross text layer " .. index .. " plate " .. inst, text, "set " .. tostring(set), "scale " .. k, "at " .. dx .. "," .. dy)
  end
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, layer, inst, text ~= "")
end

-- The colour of a reason pill's word (a greyed entry).
local REASON_PILL_COLOUR = {1, 0.5, 0.45}

-- Draws the one text line of plate `inst`, centred on the plate: the name, then the cost or reason pill at the end of its room.
function Hud.caption_draw(inst, name, caption, usable, face)
  local place = Hud.TRANSFORM_CROSS
  local shade = usable and 1 or 0.5
  local pill_right = place.name_offset_x + (face and place.name_room_face or place.name_room)
  if caption.reason then
    CaptionLayer(CAPTION_PILL, inst, caption.pill, place.text_scale, pill_right, 0, table.unpack(REASON_PILL_COLOUR))
  else
    CaptionLayer(CAPTION_PILL, inst, caption.pill, place.text_scale, pill_right, 0, 1, 1, 1)
  end
  -- The name is drawn at its full size; the next step measures it and shrinks it to its room.
  CaptionLayer(CAPTION_NAME, inst, name, place.name_scale, place.name_offset_x, 0, shade, shade, shade)
  spirit_cross.fit[inst + 1] = name
  spirit_cross.pill[inst + 1] = caption.pill
  -- the recast ring centred where the pill's band stands (its right end at pill_right)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, PlateLayer, inst, RecastRing.attach, true)
  local k = place.recast_ring_scale * (Hud.PLATE_SCALE or 1)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, RecastRing.layer, k, k, 1, inst)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, RecastRing.layer,
    pill_right + spirit_fold.input_shift - place.pill_width * place.text_scale / 2, 0, 0, inst)
end

-- Shows the recast ring of plate `inst` with its bar at `rate` (the share of the wait done), or hides it (nil). Sent only
-- when it shows or hides or its rate moves a step of recast_ring_steps: the entries feed brings each change, nothing is
-- asked per frame.
function Hud.recast_ring(inst, rate)
  local on = rate ~= nil and Hud.TRANSFORM_CROSS ~= nil
  if on then
    local steps = Hud.TRANSFORM_CROSS.recast_ring_steps
    local step = math.floor(math.max(0, math.min(1, rate)) * steps) / steps
    if RecastRing.rate[inst + 1] ~= step then
      RecastRing.rate[inst + 1] = step
      funcLuaMenuCommand(VRFW.commands.GROUP_RATE, RecastRing.layer, RecastRing.bar, 0, step, inst)
    end
  end
  if RecastRing.shown[inst + 1] ~= on then
    RecastRing.shown[inst + 1] = on
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, RecastRing.layer, inst, on)
  end
end

-- Shrinks the name layer of plate `inst` as a whole until the drawn name fits its room left of the pill: a name is never cut.
local function NameFit(inst, face)
  local name = spirit_cross.fit[inst + 1]
  local pill = spirit_cross.pill[inst + 1]
  spirit_cross.fit[inst + 1] = nil
  local place = Hud.TRANSFORM_CROSS
  local room = face and place.name_room_face or place.name_room
  -- A shown pill takes its whole band (its word shrinks inside it), so the name never runs under it.
  if pill ~= nil and pill ~= "" then
    room = room - place.pill_width * place.text_scale - place.pill_gap
  end
  local ok, width = VRFW.host.try_menu_command(COMMAND_TEXT_SIZE, NameLayer, inst, CAPTION_LEFT_TEXT)
  if not ok or type(width) ~= "number" or width <= 0 then
    if not spirit_cross.measure_logged then
      spirit_cross.measure_logged = true
      hud_log("ERROR: the name's width cannot be measured: long names are not fitted", name, tostring(ok), tostring(width))
    end
    return
  end
  local scale = place.name_scale
  if width * scale > room then
    scale = room / width
  end
  local k = scale * (Hud.PLATE_SCALE or 1)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, NameLayer, k, k, 1, inst)
  if spirit_cross.logged["fit" .. inst] ~= name then
    spirit_cross.logged["fit" .. inst] = name
    hud_log("cross name plate " .. inst, name, "width " .. width, "room " .. room, "scale " .. scale)
  end
end

-- Returns the shown name of move `skill` (name id `nameId`): an aura's name as the aura plates write it.
function Hud.plate_name(skill, nameId, isAura, auraType)
  local name = funcLuaCommand(VRFW.commands.SKILL_NAME, nameId)
  if isAura and type(name) == "string" then
    local okn, conv = pcall(Hud.aura_name, skill, name, auraType)
    if okn and type(conv) == "string" then
      name = conv
    end
  end
  return name
end

-- Draws plate `inst` in the retail super-tactics look as retail SetupTacticsCmdInfo / UpdateTacticsCmdGrayout draw a tactics
-- plate: the icon of the move's kind at its left end, its name, lit or greyed.
function TacticsPlate.draw(inst, usable, appear, skill, nameId, isAura, auraType, category)
  local T = TacticsPlate
  local L = T.layer
  local name = nameId ~= 0 and Hud.plate_name(skill, nameId, isAura, auraType) or ""
  if type(name) ~= "string" then
    name = ""
  end
  local sprite = GetSkillCategoryIcon(category, skill, 0)
  if appear then
    funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, L, inst, @crc:Open@, 0)
  end
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, L, inst, true)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, L, T.name, name, inst)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_VISIBLE@, L, T.name, name ~= "", inst)
  funcLuaMenuCommand(VRFW.commands.COMMAND_BUTTON_ACTIVE, L, inst, usable)
  funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L, T.special_marks, false, inst)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L, T.icon, sprite ~= 0, inst)
  if sprite ~= 0 then
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L, RING_ICON_ATLAS, sprite, T.icon_slot, 0, inst)
  end
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L, T.grayout, not usable, inst)
  funcLuaMenuCommand(VRFW.commands.TEXT_SHADE, L, inst, T.name, usable and 0 or 0.5)
  funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, L, inst, VRFW.menu_keys.COMMAND_GREY_ANIME, usable and 2 or 0)
  return false
end

function Hud.draw(slot, st, hdl, skill, appear, glyph, armour, caption, pover)
  local L, inst = PlateLayer, slot
  if st == 0 or skill == 0 then
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, L, inst, false)
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, TacticsPlate.layer, inst, false)
    Hud.plate_face_hide(inst)
    Hud.input_hide(inst)
    Hud.caption_hide(inst)
    return
  end
  local usable = st == 1
  local element = SkillInfo(skill, 7) or 1
  local nameId = SkillInfo(skill, 4) or 0
  local auraType = SkillInfo(skill, 13)
  local isAura = auraType ~= nil and auraType ~= 255
  local category = isAura and 8 or (SkillInfo(skill, 9) or 1)
  local armed = isAura and IsAuraSkillKeshinArmed(auraType) or false
  if TacticsPlate.on then
    return TacticsPlate.draw(inst, usable, appear, skill, nameId, isAura, auraType, category)
  end
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, L, inst, true)
  -- plate, name (same calls as a move row of SetupSkillCmdInfo)
  local tex = GetSkillElementBaseTextureName(inst, hdl, skill, element, category)
  if tex ~= 0 then
    SwapTextureSkillCmd(L, inst, tex)
  end
  -- Each card's plate (skill, aura type, category, element, retail plate sprite, list open) is logged once per change.
  local pkey = "plate " .. inst
  local pseen = table.concat({skill, tostring(auraType), category, element, tex, tostring(Hud.list.on)}, " ")
  if spirit_cross.logged[pkey] ~= pseen then
    spirit_cross.logged[pkey] = pseen
    hud_log("card plate", "inst=" .. inst, "move " .. skill, "aura type " .. tostring(auraType), "category " .. category,
      "element " .. element, "plate sprite " .. tex, "list " .. tostring(Hud.list.on))
  end
  UpdateSkillCmdSkillName(L, inst, hdl, skill, nameId, category)
  spirit_fold.icon[slot + 1] = pcall(SetupCommandActionSkillInfoCategoryIcon, L, inst, skill)
  if not spirit_fold.icon[slot + 1] then
    funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L, @crc:_icon_sp_area_dmy01@, false, inst)
  end
  do
    local buttons = {}
    for tag in string.gmatch(glyph or "", "<[^>]+>") do buttons[#buttons + 1] = Hud.INPUT_TAGS[tag] or tag end
    -- The cross shows the modifier in the ring's centre, so its column shows the entry's own button alone; the aura list has no
    -- ring, so its column stacks the chord's modifier (the first tag, RB with the default chords) on its pill above it.
    local top, bottom = "", buttons[#buttons] or glyph or ""
    if Hud.list.on and #buttons >= 2 then
      top = buttons[1]
    end
    local okg, r1, r2 = pcall(Hud.input_draw, inst, top, bottom)
    local gkey = top .. "|" .. bottom
    if spirit_glyph_last[inst + 1] ~= gkey and spirit_glyph_logs < 40 then
      spirit_glyph_last[inst + 1] = gkey
      spirit_glyph_logs = spirit_glyph_logs + 1
      hud_log("glyph", "inst=" .. tostring(inst), "top=" .. top, "bottom=" .. bottom,
        "raw=" .. tostring(glyph), okg and ("set " .. tostring(r1) .. "/" .. tostring(r2)) or ("error " .. tostring(r1)))
    end
  end
  funcLuaMenuCommand(VRFW.commands.COMMAND_BUTTON_ACTIVE, L, inst, usable)
  -- Retail SetVisibleCmdButton shows the plate's own base node (_pos_base01: the plate sprite and everything on it) and hides
  -- the blank slot (_pos_base02); it is not the input glyph, which is the card's own input layer. Every shown card keeps it.
  SetVisibleCmdButton(L, inst, true)
  -- The name is drawn by its own text layer, which can shrink.
  SetVisibleSkillCmdName(L, inst, false)
  -- Hides the placeholder boxes at the plate's right end.
  local okf, drawn = pcall(Hud.plate_face, L, inst, hdl, pover, skill)
  local face = okf and drawn == true
  if (glyph ~= "" or Hud.list.on) and nameId ~= 0 then
    local name = Hud.plate_name(skill, nameId, isAura, auraType)
    if armour then
      -- Handles the armour plate.
      name = ""
    end
    if type(name) == "string" then
      local okc, errc = pcall(Hud.caption_draw, inst, name, caption, usable, face)
      if not okc and spirit_cross.logged["caption"] ~= tostring(errc) then
        spirit_cross.logged["caption"] = tostring(errc)
        hud_log("cross texts error", tostring(errc))
      end
    end
  else
    Hud.caption_hide(inst)
  end
  PlateHideDummies(L, inst, face)
  for i = 1, #PlateCubes do
    funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L, PlateCubes[i], false, inst)
  end
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L, @crc:_cmd_pw_cube01@, false, inst)
  spirit_fold.logo[slot + 1] = armour == true
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L, @crc:_gtxt_cmd_armed01@, spirit_fold.logo[slot + 1], inst)
  funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L, @crc:_pos_at01@, false, inst)
  funcLuaMenuCommand(VRFW.commands.PRIM_VISIBLE, L, inst, VRFW.card_prims.POWER_NUMBER, false)
  funcLuaMenuCommand(VRFW.commands.PRIM_VISIBLE, L, inst, VRFW.card_prims.POWER_NUMBER_ALT, false)
  -- lit / greyed (as SetSkillCmdGrayout)
  local gray = @crc:cmd_base_sp_grayout01@
  if isAura then
    gray = armed and @crc:cmd_base_sp_grayout03@ or @crc:cmd_base_sp_grayout02@
  end
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L, @crc:_cmd_base_sp_grayout01@, not usable, inst)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L, PLATE_ATLAS, gray, @crc:cmd_base_sp_grayout01@, 0, inst)
  -- The plates exist only while the modifier is held, so the move row's «modifier held» frame (_sp_ring02) and its pulse stay off.
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L, @crc:_sp_ring02@, false, inst)
  funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, L, inst, VRFW.menu_keys.COMMAND_GREY_ANIME, usable and 2 or 0)
  funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, L, inst, VRFW.menu_keys.COMMAND_GREY_ANIME_ALT, 2)
  funcLuaMenuCommand(VRFW.commands.PLAY_ANIME_ON_TRACK, L, inst, @crc:Active@, 2, BUTTON_ANIME_TRACK)
  if appear then
    funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, L, inst, @crc:Open@, 0, @crc:override@)
  end
  PlateHideDummies(L, inst, face)
  return face
end

-- Returns v when it is a number, else 0.
local function AsNumber(v)
  if type(v) == "number" then
    return v
  end
  return 0
end

-- Returns v when it is a string, else "".
local function AsText(v)
  if type(v) == "string" then
    return v
  end
  return ""
end

local plateTick = 0

-- The plate stays greyed until the charge bar fills again.
Hud.CHARGE_BAR = true
Hud.CHARGE_BAR_L = -226
Hud.CHARGE_BAR_R = 166            -- right end (the plate's visible right edge is ~172)
Hud.CHARGE_BAR_BOTTOM = -21       -- bottom of the line (the plate's visible bottom is -27)
Hud.CHARGE_BAR_H = 6              -- thickness (x 0.72: ~4 px)
local CHARGE_MESH = @crc:_cmd_pw_cube01@
local CHARGE_SLOT = @crc:cmd_pw_cube01@ --[[its sprite slot (40 x 40 power cube)]]
local CHARGE_TEXTURE_PATH = "#/menu/00_soccer/soccer00/soccer00_54/soccer00_54.g4tx"
local CHARGE_TEXTURE = VRFW.crc32(CHARGE_TEXTURE_PATH)
local CHARGE_SPRITE = @crc:gauge_recast_aura01@
local CHARGE_ROWS, CHARGE_OPAQUE = 12, 7

-- Nothing to do when a HUD texture comes in: the HUD's frame reads VRFW.paint.texture_in.
local function HudTextureArrived()
end

-- Answers whether texture file `path` is in; the first ask loads it and the framework waits for it (VRFW.paint.texture).
local function HudTextureIn(path)
  return VRFW.paint.texture_in(path) or VRFW.paint.texture(path, "VictoryRoadDeluxe.spirit_hud", HudTextureArrived)
end

local function ChargeLog(...)
  if spirit_cd.logs < 8 then
    spirit_cd.logs = spirit_cd.logs + 1
    spirit_cd.logger = spirit_cd.logger or VRFW.logger.new("VictoryRoadDeluxe spirit hud")
    spirit_cd.logger.debug("cooldown bar", ...)
  end
end

local function ChargeShow(on)
  if spirit_cd.shown ~= on then
    funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, PlateLayer, CHARGE_MESH, on, spirit_cd.inst)
    spirit_cd.shown = on
  end
end

-- Draws the charge bar for the fraction `frac`.
local function ChargeBar(frac)
  if frac == nil or not Hud.CHARGE_BAR or frac >= 1 then
    ChargeShow(false)
    return
  end
  if not HudTextureIn(CHARGE_TEXTURE_PATH) then
    ChargeShow(false)
    return
  end
  if not spirit_cd.swapped then
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, PlateLayer, CHARGE_TEXTURE, CHARGE_SPRITE, CHARGE_SLOT, 0, spirit_cd.inst)
    spirit_cd.swapped, spirit_cd.geo = true, nil
  end
  local span = (Hud.CHARGE_BAR_R - Hud.CHARGE_BAR_L) * (spirit_fold.width or spirit_fold.full_width) / spirit_fold.full_width
  local left = Hud.CHARGE_BAR_R - span
  local w = span * math.max(0, frac)
  if w < 1 then
    ChargeShow(false)
    return
  end
  local h = Hud.CHARGE_BAR_H
  local quad_h = h * CHARGE_ROWS / CHARGE_OPAQUE
  local top = Hud.CHARGE_BAR_BOTTOM + h * 9 / CHARGE_OPAQUE   -- opaque rows 2..8 of the quad end on the bottom
  local g = spirit_cd.geo
  if g == nil or math.abs(g[1] - w) > 0.05 or g[2] ~= top or g[3] ~= quad_h or math.abs(g[4] - left) > 0.05 then
    funcLuaMenuCommand(VRFW.commands.NODE_SIZE, PlateLayer, spirit_cd.inst, CHARGE_MESH, w, quad_h)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, PlateLayer, spirit_cd.inst, CHARGE_MESH, 0, left)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, PlateLayer, spirit_cd.inst, CHARGE_MESH, 1, top)
    spirit_cd.geo = {w, top, quad_h, left}
  end
  ChargeShow(true)
end

local function PlateUpdate(inst, st, hdl, skill, glyph, armour, caption, pover)
  local last = plateLast[inst + 1]
  local caption_key = caption.pill .. "|" .. tostring(caption.reason)
  pover = pover or 0
  if pover == 0 and (last.pover or 0) ~= 0 and skill == last.skill and hdl == last.hdl and st == last.st then
    pover = last.pover
  end
  if st == last.st and skill == last.skill and glyph == last.glyph and hdl == last.hdl and armour == last.armour
    and caption_key == (last.caption_key or "") and pover == (last.pover or 0) then
    return
  end
  local appear = last.st ~= 1 and last.st ~= 2
  last.st = st
  last.skill = skill
  last.glyph = glyph
  last.hdl = hdl
  last.armour = armour
  last.caption_key = caption_key
  last.caption = caption
  last.pover = pover
  -- The card is the instance's paint: drawn now when the instance is set up, else at its setup, and again after every
  -- later setup, so its plate sprite is never put on before the setup that would drop it. A later setup draws the
  -- caption shown then (a cooldown's word changes without a new card).
  local ok, face = true, false
  VRFW.paint.on(PlateLayer, inst, "VictoryRoadDeluxe.spirit_hud.card", function()
    ok, face = pcall(Hud.draw, inst, st, hdl, skill, appear, glyph, armour, last.caption, pover)
    last.face = ok and face == true
  end)
  last.face = ok and face == true
  if inst == spirit_cd.inst then
    spirit_cd.shown = nil
  end
  last.drawTick = plateTick
  last.shown = ok and st ~= 0 and skill ~= 0
  if appear and last.shown then
    spirit_ho_slide[inst + 1] = plateTick
  end
  if not ok then
    VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_VISIBLE@, PlateLayer, inst, false)
    VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_VISIBLE@, TacticsPlate.layer, inst, false)
    Hud.plate_face_hide(inst)
    Hud.input_hide(inst)
    Hud.caption_hide(inst)
  end
end

-- The plates slide in from the left screen edge when they appear.
Hud.SLIDE_FRAMES = 9
Hud.SLIDE_DX = 380            -- start offset: the whole plate past its place
-- The plate's scale is the cross's config value (set with it): the portrait and the input column follow it.

local RELEASE_GUIDE = @crc:soccer08_17b_aura_release_button_guide@
Hud.MODE_CHANGE_NO_RELEASE = false
-- A running form that refuses the retail release button keeps its guide hidden: the one place that hides it, after every
-- retail show of the guide and when the form starts refusing it (Hud.render, on the entries' change).
function Hud.release_guide_keep(inst)
  if Hud.MODE_CHANGE_NO_RELEASE then
    VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_VISIBLE@, RELEASE_GUIDE, inst, false)
  end
end
VRFW.host.wrap_once("UpdateVisibleAttachButtonGuide", "VictoryRoadDeluxe.spirit_hud", function(previous, a1, a2, ...)
  local r = table.pack(previous(a1, a2, ...))
  if a1 == RELEASE_GUIDE then
    Hud.release_guide_keep(a2)
  end
  return table.unpack(r, 1, r.n)
end)

-- Returns the visible band of a plate at band quad width `width`.
local function BandEnds(width)
  local f = width / spirit_fold.full_width
  return spirit_fold.quad_right - width + spirit_fold.band_margin * f, spirit_fold.visible_right
end

local function PlateSlideDx(inst)
  local start = spirit_ho_slide[inst + 1]
  if start == nil then
    return 0
  end
  local n = Hud.SLIDE_FRAMES or 0
  local t = n > 0 and (plateTick - start) / n or 1
  if t >= 1 or t < 0 then
    spirit_ho_slide[inst + 1] = nil
    return 0
  end
  local r = 1 - t
  return math.floor(Hud.SLIDE_DX * r * r * r + 0.5)
end

-- The numbers of [config.transform_cross] (options.toml).
local CROSS_CONFIG_KEYS = {
  "centre_x", "centre_y", "ring_size", "dim_brightness", "side_gap", "plate_scale", "plate_height_scale", "vertical_gap", "text_scale",
  "name_scale", "name_room", "name_room_face", "name_offset_x", "pill_gap", "pill_width", "pill_height", "tactics_plate_scale", "portrait_top", "portrait_bottom", "portrait_inset",
  "recast_ring_scale", "recast_ring_steps",
}
-- The arrow of an entry as its direction code.
local CROSS_DIRECTION_CODES = {up = 1, left = 2, right = 3, down = 4}

local function cross_config_value(key)
  return VRFW.host.config_or_warn("VictoryRoadDeluxe", "transform_cross." .. key, "number")
end

local function cross_config_fail(why)
  spirit_cross.config_failed = true
  hud_log("ERROR: [config.transform_cross] " .. why .. ": the cross is not drawn")
  return false
end

-- Reads the cross's places from the mod's config once; answers whether they are known.
local function CrossConfig()
  if Hud.TRANSFORM_CROSS ~= nil then
    return true
  end
  if spirit_cross.config_failed then
    return false
  end
  local place = {directions = {}}
  for i = 1, #CROSS_CONFIG_KEYS do
    local value = cross_config_value(CROSS_CONFIG_KEYS[i])
    if type(value) ~= "number" then
      return cross_config_fail(CROSS_CONFIG_KEYS[i] .. " is not a number")
    end
    place[CROSS_CONFIG_KEYS[i]] = value
  end
  local directions = table.pack(VRFW.host.config_or_warn("VictoryRoadDeluxe", "transform_cross.directions", "string"))
  for entry = 1, ENTRY_COUNT do
    local code = CROSS_DIRECTION_CODES[directions[entry]]
    if code == nil then
      return cross_config_fail("directions needs " .. ENTRY_COUNT .. " of up / left / right / down")
    end
    place.directions[entry] = code
  end
  Hud.TRANSFORM_CROSS = place
  Hud.PLATE_SCALE = place.plate_scale
  return true
end

-- The numbers of [config.aura_list] (options.toml).
local LIST_CONFIG_KEYS = {"gap_x", "offset_y", "row_gap", "plate_scale", "modifier_pill_size", "modifier_pill_dx",
  "modifier_pill_dy"}

-- Reads the aura list's places from the mod's config once; answers whether they are known.
local function AuraListConfig()
  if Hud.list.place ~= nil then
    return true
  end
  if Hud.list.failed then
    return false
  end
  local place = {}
  for i = 1, #LIST_CONFIG_KEYS do
    local value = VRFW.host.config_or_warn("VictoryRoadDeluxe", "aura_list." .. LIST_CONFIG_KEYS[i], "number")
    if value == nil then
      Hud.list.failed = true
      hud_log("ERROR: [config.aura_list] " .. LIST_CONFIG_KEYS[i] .. " is not a number: the aura list is not drawn")
      return false
    end
    place[LIST_CONFIG_KEYS[i]] = value
  end
  Hud.list.place = place
  return true
end

-- The screen centre of the ring and its width: the aura list's anchor (the retail super-tactics widget, its native size), else
-- the cross's configured place.
function Hud.menu_centre()
  if Hud.list.on then
    return Hud.list.anchor.x, Hud.list.anchor.y, RING_NATIVE_SIZE
  end
  local place = Hud.TRANSFORM_CROSS
  return place.centre_x, place.centre_y, place.ring_size
end

-- Shows or hides the ring; a shown ring sits at its place with the modifier's glyph `modifier_tag` in the centre.
local function RingShow(visible, modifier_tag)
  local ring = spirit_cross.ring
  local seen = tostring(visible) .. modifier_tag
  if ring.shown == seen then
    return
  end
  local opening = visible and ring.open ~= true
  ring.shown, ring.open = seen, visible
  if visible then
    local centre_x, centre_y, ring_size = Hud.menu_centre()
    local scale = ring_size / RING_NATIVE_SIZE
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, RingLayer, scale, scale, 1, 0)
    -- The layer moves from its layout place to the menu's screen place (layer y grows upwards).
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, RingLayer, centre_x - SCREEN_WIDTH - RING_LAYOUT_X, SCREEN_HEIGHT - centre_y - RING_LAYOUT_Y, 0, 0)
    funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, RingLayer, RING_PULSE_GROUP, false)
    funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, RingLayer, RING_GLYPH, modifier_tag, 0)
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, RingLayer, RING_GLYPH, modifier_tag ~= "", 0)
  end
  -- The aura list keeps the ring layer on for the cards that hang on it, but draws none of its art: no ring, no glyph, no icon.
  if visible then
    for i = 1, #RING_ART do
      VRFW.host.try_menu_command(VRFW.commands.NODE_VISIBLE, RingLayer, RING_ART[i], not Hud.list.on, 0)
      VRFW.host.try_menu_command(@crc:CMND_SET_MESH_VISIBLE@, RingLayer, RING_ART[i], not Hud.list.on, 0)
    end
  end
  -- The menu opens with the widget's own «Open» animation, played before the layer is shown as retail SetupTacticsCmdInfo does.
  if opening then
    funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, RingLayer, 0, @crc:Open@, 0)
  end
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, RingLayer, 0, visible)
end

-- Draws the type icon of entry `entry` on the ring: lit (state 1), dim (2) or absent (0).
local function RingIcon(entry, slot_skill, state)
  local ring = spirit_cross.ring
  local seen = slot_skill .. ":" .. state
  if ring[entry + 1] == seen then
    return
  end
  ring[entry + 1] = seen
  local place = Hud.TRANSFORM_CROSS
  local icon = RING_ICONS[place.directions[entry + 1]]
  local sprite = 0
  if state ~= 0 and slot_skill ~= 0 then
    local aura_type = SkillInfo(slot_skill, 13)
    local category = (aura_type ~= nil and aura_type ~= 255) and 8 or (SkillInfo(slot_skill, 9) or 0)
    sprite = GetSkillCategoryIcon(category, slot_skill, 0)
  end
  if sprite ~= 0 then
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, RingLayer, RING_ICON_ATLAS, sprite, icon[2], 0)
    local shade = state == 1 and 1 or place.dim_brightness
    funcLuaMenuCommand(VRFW.commands.MESH_RGB, RingLayer, 0, icon[3], shade, shade, shade)
  end
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, RingLayer, icon[1], sprite ~= 0)
end

-- Returns the screen left end of the visible band and the screen centre y of entry `entry`'s plate: the aura menu puts each plate
-- at its arrow around the ring, as the tactics menu puts its plates around its cross.
local function PlatePlace(entry, band_width, band_half_height)
  -- The aura list stacks the cards of the existing entries in one column, in the entries' order, ending gap_x left of the
  -- technique page and centred on the height of its rows (plus offset_y), row_gap apart; every entry keeps its row, an empty
  -- one stays blank.
  if Hud.list.on then
    local list, anchor = Hud.list.place, Hud.list.anchor
    local row = entry
    local row_step = 2 * band_half_height + list.row_gap
    local top = anchor.y + list.offset_y - (ENTRY_COUNT * row_step - list.row_gap) / 2
    return anchor.x - list.gap_x - band_width, top + row * row_step + band_half_height
  end
  local place = Hud.TRANSFORM_CROSS
  local half_ring = place.ring_size / 2
  local direction = place.directions[entry + 1]
  if direction == 2 then
    return place.centre_x - half_ring - place.side_gap - band_width, place.centre_y
  elseif direction == 3 then
    return place.centre_x + half_ring + place.side_gap, place.centre_y
  end
  local dy = half_ring + place.vertical_gap + band_half_height
  return place.centre_x - band_width / 2, direction == 1 and place.centre_y - dy or place.centre_y + dy
end

-- Places the plates of the existing entries at their arrows around the ring: each plate hangs on the ring's centre.
function Hud.open_place()
  local place = Hud.TRANSFORM_CROSS
  local centre_x, centre_y = Hud.menu_centre()
  local plate_layer = PlateLayer
  local scale, height_scale = place.plate_scale, place.plate_height_scale
  if Hud.list.on then
    scale, height_scale = Hud.list.place.plate_scale, Hud.list.place.plate_scale
  end
  local unit = 0.72 * scale
  local left_now, right_end = BandEnds(spirit_fold.full_width)
  local band_width, band_half_height = (right_end - left_now) * unit, PLATE_BAND * 0.72 * height_scale
  if TacticsPlate.on then
    plate_layer = TacticsPlate.layer
    scale, height_scale = place.tactics_plate_scale, place.tactics_plate_scale
    unit, left_now = scale, TacticsPlate.band_left
    band_width, band_half_height = (TacticsPlate.band_right - TacticsPlate.band_left) * scale, TacticsPlate.band_half_height * scale
  end
  for inst = 0, ENTRY_LAST do
    local band_left, row_y = PlatePlace(inst, band_width, band_half_height)
    -- The screen x of the plate's origin, then its place from the ring's centre (layer y grows upwards).
    local dx = math.floor(band_left - left_now * unit - centre_x + 0.5) - PlateSlideDx(inst)
    local dy = math.floor(centre_y - row_y + 0.5)
    local key = dx .. "," .. dy .. "," .. scale .. "," .. height_scale
    if spirit_ho_set[inst + 1] ~= key then
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, plate_layer, scale, height_scale, 1, inst)
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, plate_layer, dx, dy, 0, inst)
      spirit_ho_set[inst + 1] = key
    end
  end
  -- One line with the resolved screen places for the first in-game check (layout units, x from the left, y from the top).
  if not spirit_cross.rects_logged and spirit_cross.row_count > 0 then
    spirit_cross.rects_logged = true
    local _, _, ring_size = Hud.menu_centre()
    local half = ring_size / 2
    local okg, ring_x, ring_y = VRFW.host.try_menu_command(@crc:CMND_GET_MESH_GLOBAL_POSITION@, RingLayer, 0, RING_BAND)
    local parts = {"ring x " .. (centre_x - half) .. "-" .. (centre_x + half) .. " y " .. (centre_y - half) .. "-" .. (centre_y + half)
      .. " (its band's corner measured at " .. tostring(okg and ring_x) .. "," .. tostring(okg and ring_y) .. ")"}
    for entry = 0, ENTRY_LAST do
      local line = "entry " .. entry .. " " .. tostring(CROSS_DIRECTION_NAME[place.directions[entry + 1]])
      if spirit_cross.rows[entry + 1] ~= nil then
        local band_left, row_y = PlatePlace(entry, band_width, band_half_height)
        local okp, plate_x, plate_y = VRFW.host.try_menu_command(@crc:CMND_GET_MESH_GLOBAL_POSITION@, plate_layer, entry, POSITION_BASE)
        line = line .. " (origin measured at " .. tostring(okp and plate_x) .. "," .. tostring(okp and plate_y) .. ")"
        line = line .. " plate x " .. math.floor(band_left + 0.5) .. "-" .. math.floor(band_left + band_width + 0.5) .. " y " .. math.floor(row_y - band_half_height + 0.5) .. "-" .. math.floor(row_y + band_half_height + 0.5)
      end
      parts[#parts + 1] = line
    end
    hud_log("cross layout (1920 x 1080, " .. (TacticsPlate.on and "tactics_plate" or "move plate") .. " look): " .. table.concat(parts, "; "))
  end
end

-- The retail tactics ring (Basic QOL puts it left of the aura ring) sits under the aura menu's left plate: its root group is hidden
-- while the aura menu is open and shown again when it closes. The engine never sets that group, so the layer's own visibility
-- stays the engine's.
local function TacticsRingYield(menu_open)
  if spirit_cross.tactics_ring_hidden == menu_open then
    return
  end
  spirit_cross.tactics_ring_hidden = menu_open
  funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, @crc:soccer08_14_tactics_screen_guide@, @crc:_pos_base01@, not menu_open, 0)
end


-- Values of the entries command: after `hdl, held, device, count, release refused`, thirteen per entry (the last: its hold
-- time in the aura list, ms).
local ENTRY_FIRST_VALUE, ENTRY_VALUE_COUNT = 6, 13

-- The entries feed (docs/framework/menu-event.md «Menu feeds»): the numbers of the entries command; a delivery means
-- the command is asked again at the next step, never every frame.
Hud.ENTRIES_FEED = "VRFW.xslot.entries"

function Hud.entries_heard()
  Hud.entries_due = true
end

-- Subscribes this VM to the entries feed once (a refusal is logged: no feed, no plates).
function Hud.entries_listen()
  Hud.entries_listened = true
  if not VRFW.menu_event.listen(Hud.ENTRIES_FEED, "VictoryRoadDeluxe.spirit_hud.entries", Hud.entries_heard) then
    hud_log("no menu feed reaches this menu: no plates")
  end
end

-- Read: the numbers of the entries command, asked again only after an entries feed delivery.
function Hud.read()
  if not Hud.entries_listened then
    Hud.entries_listen()
  end
  if Hud.entries_due then
    Hud.entries_due = false
    Hud.entries = {VRFW.host.try_command(COMMAND_ENTRIES)}
    if Hud.entries[1] ~= true then
      Hud.entries = {}
    end
  end
  return Hud.entries or {}
end

-- Decide, the aura list: its state from the numbers after the entries (declared, open, the entry under its cursor, its
-- hold); with the list the menu is open while the list is.
local function DecideList(r, declared)
  local list_at = ENTRY_FIRST_VALUE + declared * ENTRY_VALUE_COUNT
  Hud.list.on = r[list_at + 1] == true and AuraListConfig()
  -- The list is drawn only with the technique menu: it hides on the menu's own close event, before the list hears of it.
  Hud.list.open = Hud.list.on and r[list_at + 2] == true and Hud.tech.reported == true and Hud.list.anchor ~= nil
  Hud.list.holding = Hud.list.open and AsNumber(r[list_at + 3]) or -1
  if r[list_at + 3] == nil then
    Hud.list.holding = -1
  end
  Hud.list.progress = AsNumber(r[list_at + 4]) / 1000
  Hud.list.fired = r[list_at + 5] == true
end

-- Decide, one entry: what its plate shows (state, move, glyph, pill, recast ring, ring icon), from its thirteen numbers.
local function DecideEntry(r, entry, shown)
  local base = ENTRY_FIRST_VALUE + entry * ENTRY_VALUE_COUNT
  local e = {
    page = AsNumber(r[base + 1]), skill = AsNumber(r[base + 2]), state = AsNumber(r[base + 3]),
    reason = AsNumber(r[base + 4]), cooldown = AsNumber(r[base + 8]),
    glyph = AsText(r[base + 9]), action = AsNumber(r[base + 10]), pover = AsNumber(r[base + 11]),
    icon_skill = AsNumber(r[base + 12]), caption = {pill = "", reason = false},
  }
  if not shown then
    e.state, e.skill = 0, 0
  end
  -- The icon of the entry's kind is set on the ring, which shows with the plates only while the modifier is held.
  e.icon_state = Hud.list.on and 0 or e.state
  -- The plate's pill: a greyed entry's reason (a cooldown, or no start here and now: the recast ring instead); on a usable
  -- entry the technique's cost when the mod declares one and, on an aura list card pressed by holding its chord (its hold
  -- time > 0), the «Hold» word before it.
  local cost = AsNumber(r[base + 6])
  local shown_cost = r[base + 5] == true and cost > 0 and cost or nil
  if e.state == 2 and e.reason == REASON_COOLDOWN then
    e.ring = e.cooldown / 1000
  elseif e.state == 2 and RECAST_FULL_REASONS[e.reason] then
    e.ring = 0
  end
  if e.ring ~= nil then
    e.caption.reason = true
  elseif e.state == 2 then
    e.caption.pill, e.caption.reason = ReasonWord(e.reason, e.page), true
  elseif e.state == 1 and Hud.list.on and AsNumber(r[base + 13]) > 0 then
    e.caption.pill = HoldPillWord(shown_cost)
  elseif e.state == 1 and shown_cost ~= nil then
    e.caption.pill = tostring(shown_cost)
  end
  return e
end

-- Decide: the frame's view of the plates from the entries' numbers (menu open, rows, each entry, the ring's centre
-- glyph, the swap entry and its cooldown, the release refusal).
function Hud.decide(r)
  local v = {hdl = AsNumber(r[2]), entries = {}, modifier_tag = "", no_release = r[6] == true}
  -- The aura menu is open only while the modifier (RB) is held; the keyboard has no modifier, so its menu stays closed.
  v.held = r[3] == true
  local declared = AsNumber(r[5])
  local count = math.min(declared, ENTRY_COUNT)
  DecideList(r, declared)
  TacticsPlate.on = TacticsPlate.skin and not Hud.list.on
  if Hud.list.on then
    v.held = Hud.list.open
    Hud.PLATE_SCALE = Hud.list.place.plate_scale
  end
  -- One menu at a time: the LB tactics menu (its own open and close event, Hud.tactics_changed) closes the aura menu and
  -- hides its ring.
  if Hud.tech.tactics then
    count, v.held = 0, false
    Hud.list.open = false
  end
  -- The rows: one per existing entry, in the entries' order.
  v.rows, v.row_count = {}, 0
  for entry = 0, ENTRY_LAST do
    local base = ENTRY_FIRST_VALUE + entry * ENTRY_VALUE_COUNT
    if entry < count and v.hdl ~= 0 and AsNumber(r[base + 3]) ~= 0 and AsNumber(r[base + 2]) ~= 0 then
      v.rows[entry + 1] = v.row_count
      v.row_count = v.row_count + 1
    end
  end
  for entry = 0, ENTRY_LAST do
    local e = DecideEntry(r, entry, v.rows[entry + 1] ~= nil)
    v.entries[entry + 1] = e
    -- The first tag of a two-button chord is the modifier, the ring's centre.
    if e.state ~= 0 and v.modifier_tag == "" then
      local first, second = string.match(e.glyph, "^(<[^>]+>)(<[^>]+>)")
      if second ~= nil then
        v.modifier_tag = first
      end
    end
    -- The swap (action 8) carries the other form's face and the cooldown bar.
    if e.state ~= 0 and e.action == 8 then
      v.swap_entry = entry
      if e.cooldown < 1000 then
        v.swap_fraction = e.cooldown / 1000
      end
    end
  end
  v.ring_open = v.held and v.row_count > 0
  return v
end

-- Logs an error of a draw part once per distinct message.
local function DrawError(key, what, ok, err)
  if not ok and spirit_cross.logged[key] ~= tostring(err) then
    spirit_cross.logged[key] = tostring(err)
    hud_log(what, tostring(err))
  end
end

-- Draw, one entry: its ring icon, its plate and its recast ring.
local function RenderEntry(v, entry)
  local e = v.entries[entry + 1]
  local okt, errt = pcall(RingIcon, entry, e.icon_state ~= 0 and e.icon_skill or 0, e.icon_state)
  DrawError("ring" .. entry, "cross icon " .. entry .. " error", okt, errt)
  PlateUpdate(entry, v.held and e.state or 0, v.hdl, v.held and e.skill or 0, e.glyph, false, e.caption, e.pover)
  local okg, errg = pcall(Hud.recast_ring, entry, v.held and e.ring or nil)
  DrawError("recast ring", "recast ring error", okg, errg)
  local seen = e.state .. ":" .. e.skill .. ":" .. e.reason
  if e.state ~= 0 and spirit_cross.logged[entry + 1] ~= seen then
    spirit_cross.logged[entry + 1] = seen
    hud_log("cross entry " .. entry, "page " .. e.page, "move " .. e.skill, "state " .. e.state, "reason " .. e.reason, "glyph " .. e.glyph)
  end
end

-- Draw, the swap plate's cooldown bar: it follows the swap entry's plate.
local function RenderCharge(v)
  local fraction = v.swap_fraction
  if v.swap_entry ~= nil and v.swap_entry ~= spirit_cd.inst then
    pcall(ChargeShow, false)                   -- the bar leaves the other plate
    spirit_cd.inst = v.swap_entry
    spirit_cd.swapped, spirit_cd.shown, spirit_cd.geo = false, nil, nil
  end
  if v.swap_entry == nil or not plateLast[spirit_cd.inst + 1].shown then
    fraction = nil
  end
  local okc, errc = pcall(ChargeBar, fraction)
  if not okc then
    ChargeLog("error", tostring(errc))
  end
end

-- Draw: the frame's view on the menu (only what changed reaches the game: every part keeps what it last drew).
function Hud.render(v)
  if ringAttachDue ~= 0 then
    PlatesAttach()
    ringAttachDue = 0
  end
  spirit_cross.held = v.held
  spirit_cross.rows, spirit_cross.row_count = v.rows, v.row_count
  for entry = 0, ENTRY_LAST do
    RenderEntry(v, entry)
  end
  -- The held card's border fills with the hold and runs back when the chord is released early.
  if Hud.list.on then
    local okb, errb = pcall(Hud.border_step)
    DrawError("border", "hold border error", okb, errb)
  end
  -- The ring is part of the aura menu: it opens and closes with the plates, never shown while the menu is closed.
  local okr, errr = pcall(RingShow, v.ring_open, v.modifier_tag)
  -- The aura list stands beside the super-tactics widget, which stays; the cross's left plate covers it.
  local oky, erry = pcall(TacticsRingYield, v.ring_open and not Hud.list.on)
  DrawError("yield", "tactics ring yield error", oky, erry)
  DrawError("ring", "cross ring error", okr, errr)
  -- A running form that refuses the retail release button hides its guide.
  if v.no_release ~= Hud.MODE_CHANGE_NO_RELEASE then
    Hud.MODE_CHANGE_NO_RELEASE = v.no_release
    Hud.release_guide_keep(0)
  end
  RenderCharge(v)
  -- A name drawn last frame is measured now (its text has its width one frame after it is set).
  for inst = 0, ENTRY_LAST do
    local last = plateLast[inst + 1]
    if last.shown and spirit_cross.fit[inst + 1] ~= nil and last.drawTick ~= plateTick then
      pcall(NameFit, inst, last.face)
    end
  end
  -- The aura list has no place until the technique page's is read (once per opening, the frame after the open event).
  if Hud.list.on and Hud.list.anchor == nil and Hud.list.anchor_at ~= nil and plateTick >= Hud.list.anchor_at then
    Hud.list.anchor_at = nil
    Hud.list_anchor()
  end
  if not Hud.list.on or Hud.list.anchor ~= nil then
    pcall(Hud.open_place)
  end
end

-- One frame of the plates: read the entries, decide the view, draw it.
function Hud.step()
  if not CrossConfig() then
    return
  end
  local r = Hud.read()
  plateTick = plateTick + 1
  Hud.render(Hud.decide(r))
end

-- The hold border of the aura list's cards ([config.aura_border]): a line around the card's band that starts at the middle of its
-- right edge and runs clockwise round the contour, drawn with the plate's five spare meshes (the retail TP cubes), each stretched
-- to one stretch of the line and showing the configured sprite tinted in the colour of the card's aura kind.
local BORDER_MESHES = PlateCubes
local BORDER_SLOTS = {@crc:cmd_tp_cube01@, @crc:cmd_tp_cube02@, @crc:cmd_tp_cube03@, @crc:cmd_tp_cube04@, @crc:cmd_tp_cube05@}
local BORDER_PARENT = @crc:_pos_cmd_tp_cube01@  -- the meshes' parent joint, apart from the plate's origin
local BORDER_NUMBERS = {
  "thickness", "inset", "retract_per_second", "sprite_rows", "sprite_first_opaque", "sprite_opaque_rows", "press_dim",
  "press_fade_seconds",
}
local BORDER_TEXTS = {"texture", "sprite"}
-- The [config.aura_border] colour of each aura kind with its retail aura type test (soccer_common); a card whose move
-- passes none of them takes BORDER_TECHNIQUE.
local BORDER_KINDS = {
  {"colour_keshin", "IsAuraSkillKeshin"}, {"colour_armed", "IsAuraSkillKeshinArmed"}, {"colour_miximax", "IsAuraSkillMixiMax"},
  {"colour_soul", "IsAuraSkillSoul"}, {"colour_bond", "IsAuraSkillKizunaTrans"}, {"colour_awakening", "IsAuraSkillAwakeningPower"},
  {"colour_mode_change", "IsAuraSkillModeChange"},
}
local BORDER_TECHNIQUE = "colour_technique"
-- The art a pressed card darkens (owner 2026-12-05): its plate band, its kind icon and its portrait; never the border meshes.
local PRESS_ART = {
  {PlateLayer, PLATE_BASE}, {PlateLayer, @crc:_icon_sp_area_dmy01@}, {PortraitLayer, @crc:_cmd_chr_dmy01@},
}
-- `press` = each card's press darkening, 0 (own colour) .. 1 (press_dim darker).
Hud.border = {config = nil, failed = false, swapped = {}, drawn = {}, progress = {}, press = {}}

-- Reads [config.aura_border] once; answers whether it is known.
local function BorderConfig()
  local B = Hud.border
  if B.config ~= nil then
    return true
  end
  if B.failed then
    return false
  end
  local function get(key)
    return table.pack(VRFW.host.config_or_warn("VictoryRoadDeluxe", "aura_border." .. key))
  end
  local config = {colours = {}}
  for i = 1, #BORDER_NUMBERS do
    local v = get(BORDER_NUMBERS[i])[1]
    if type(v) ~= "number" then
      B.failed = true
      hud_log("ERROR: [config.aura_border] " .. BORDER_NUMBERS[i] .. " is not a number: no hold border")
      return false
    end
    config[BORDER_NUMBERS[i]] = v
  end
  for i = 1, #BORDER_TEXTS do
    local v = get(BORDER_TEXTS[i])[1]
    if type(v) ~= "string" or v == "" then
      B.failed = true
      hud_log("ERROR: [config.aura_border] " .. BORDER_TEXTS[i] .. " is not a text: no hold border")
      return false
    end
    config[BORDER_TEXTS[i]] = v
  end
  local keys = {BORDER_TECHNIQUE}
  for i = 1, #BORDER_KINDS do
    keys[#keys + 1] = BORDER_KINDS[i][1]
  end
  for i = 1, #keys do
    local c = get(keys[i])
    if type(c[1]) ~= "number" or type(c[2]) ~= "number" or type(c[3]) ~= "number" then
      B.failed = true
      hud_log("ERROR: [config.aura_border] " .. keys[i] .. " needs [r, g, b]: no hold border")
      return false
    end
    config.colours[keys[i]] = {c[1], c[2], c[3]}
  end
  config.texture_id = VRFW.crc32(config.texture)
  config.sprite_id = VRFW.crc32(config.sprite)
  B.config = config
  return true
end

-- The border colour of the card showing move `skill`: its aura kind's, else the technique's.
local function BorderColour(skill)
  local colours = Hud.border.config.colours
  local aura_type = SkillInfo(skill, 13)
  if aura_type ~= nil and aura_type ~= 255 then
    for i = 1, #BORDER_KINDS do
      local test = _G[BORDER_KINDS[i][2]]
      if type(test) == "function" and test(aura_type) then
        return colours[BORDER_KINDS[i][1]]
      end
    end
  end
  return colours[BORDER_TECHNIQUE]
end

-- The place of the border meshes' parent joint (_pos_cmd_tp_cube01) from the plate's origin (_pos_base01), in plate units, read
-- from card `inst`'s own layer: the two joints' screen places, scaled by the plate sprite node's (_cmd_base_sp01) distance from
-- the origin, which the layout sets at (spirit_fold.quads[1] x, PLATE_BASE_Y). A mesh's node translation is local to that
-- parent, so the border's plate rectangle is moved by minus this place. Nil while the layer cannot be measured.
local function BorderParentPlace(inst)
  local function g(node)
    local ok, x, y = VRFW.host.try_menu_command(@crc:CMND_GET_MESH_GLOBAL_POSITION@, PlateLayer, inst, node)
    if ok and type(x) == "number" and type(y) == "number" then
      return x, y
    end
    return nil
  end
  local bx, by = g(POSITION_BASE)
  local qx, qy = g(PLATE_BASE)
  local px, py = g(BORDER_PARENT)
  if bx == nil or qx == nil or px == nil then
    return nil
  end
  local kx, ky = (qx - bx) / spirit_fold.quads[1][2], (qy - by) / PLATE_BASE_Y
  if math.abs(kx) < 0.001 or math.abs(ky) < 0.001 then
    return nil
  end
  return (px - bx) / kx, (py - by) / ky
end

-- Stretches border mesh `k` of card `inst` over the rectangle x0..x1, y0..y1 (plate units from the plate's origin, y up), its
-- parent joint standing at (ox, oy) in the same units; an empty one is hidden. The sprite's opaque rows (first_opaque ..
-- first_opaque + opaque_rows - 1 of sprite_rows, from the top) cover the rectangle.
local function BorderRect(inst, k, ox, oy, x0, y0, x1, y1)
  local c = Hud.border.config
  local mesh = BORDER_MESHES[k]
  local w, h = x1 - x0, y1 - y0
  local shown = w >= 0.5 and h >= 0.5
  if shown then
    local quad_h = h * c.sprite_rows / c.sprite_opaque_rows
    local top = y0 + h * (c.sprite_first_opaque + c.sprite_opaque_rows) / c.sprite_opaque_rows
    funcLuaMenuCommand(VRFW.commands.NODE_SIZE, PlateLayer, inst, mesh, w, quad_h)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, PlateLayer, inst, mesh, 0, x0 - ox)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, PlateLayer, inst, mesh, 1, top - oy)
  end
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, PlateLayer, mesh, shown, inst)
end

-- Draws card `inst`'s border filled to `progress` (0..1) in colour `rgb`: from the middle of the right edge down, along the
-- bottom to the left, up the left edge, along the top to the right and down to the start.
local function BorderDraw(inst, progress, rgb)
  local B, c = Hud.border, Hud.border.config
  if progress <= 0 then
    if B.drawn[inst + 1] then
      for k = 1, #BORDER_MESHES do
        funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, PlateLayer, BORDER_MESHES[k], false, inst)
      end
      B.drawn[inst + 1] = false
    end
    return
  end
  if not HudTextureIn(c.texture) then
    return
  end
  if not B.swapped[inst + 1] then
    for k = 1, #BORDER_MESHES do
      funcLuaMenuCommand(VRFW.commands.SET_SPRITE, PlateLayer, c.texture_id, c.sprite_id, BORDER_SLOTS[k], 0, inst)
    end
    B.swapped[inst + 1] = true
  end
  local ox, oy = BorderParentPlace(inst)
  if ox == nil then
    return
  end
  if B.place_logged ~= true then
    B.place_logged = true
    hud_log("hold border", "inst=" .. inst, string.format("mesh parent at %.1f, %.1f plate units from the plate origin", ox, oy))
  end
  local left = spirit_fold.painted_left + c.inset
  local right = spirit_fold.visible_right - c.inset
  local top, bottom = PLATE_BAND - c.inset, -PLATE_BAND + c.inset
  local mid = (top + bottom) / 2
  local t = c.thickness
  local width, height = right - left, top - bottom
  local lengths = {mid - bottom, width, height, width, top - mid}
  local run = progress * (2 * width + 2 * height)
  local len = {}
  for k = 1, 5 do
    len[k] = math.max(0, math.min(lengths[k], run))
    run = run - lengths[k]
  end
  BorderRect(inst, 1, ox, oy, right - t, mid - len[1], right, mid)
  BorderRect(inst, 2, ox, oy, right - len[2], bottom, right, bottom + t)
  BorderRect(inst, 3, ox, oy, left, bottom, left + t, bottom + len[3])
  BorderRect(inst, 4, ox, oy, left, top - t, left + len[4], top)
  BorderRect(inst, 5, ox, oy, right - t, top - len[5], right, top)
  for k = 1, #BORDER_MESHES do
    funcLuaMenuCommand(@crc:CMND_SET_PRIM_COLOR@, PlateLayer, inst, BORDER_MESHES[k], rgb[1], rgb[2], rgb[3])
  end
  B.drawn[inst + 1] = true
end

-- Multiplies card `inst`'s art (PRESS_ART) by `shade` (1 = its own colour); the border keeps its own tint.
local function PressShade(inst, shade)
  for i = 1, #PRESS_ART do
    funcLuaMenuCommand(@crc:CMND_SET_PRIM_COLOR@, PRESS_ART[i][1], inst, PRESS_ART[i][2], shade, shade, shade)
  end
end

-- The press darkening of card `inst` after `dt` seconds: the card whose direction is held darkens over press_fade_seconds,
-- whether or not its hold completes; every other card, and a released one at once, shows its own colour. Commands go out
-- only while the value changes (or the card was drawn again this tick).
local function PressStep(inst, dt, drawn_now)
  local B, c = Hud.border, Hud.border.config
  local old = B.press[inst + 1] or 0
  local d = 0
  if Hud.list.open and inst == Hud.list.holding then
    d = c.press_fade_seconds > 0 and math.min(1, old + dt / c.press_fade_seconds) or 1
  end
  if d ~= old or (d > 0 and drawn_now) then
    B.press[inst + 1] = d
    PressShade(inst, 1 - c.press_dim * d)
  end
end

-- One frame of the borders: the held card follows its hold; a card released early runs back at retract_per_second (of the
-- whole contour); a pressed card's border is gone, as is every border while the list is closed.
function Hud.border_step()
  if not BorderConfig() then
    return
  end
  local B = Hud.border
  local okd, dt = VRFW.host.try_command(VRFW.commands.FRAME_SECONDS)
  dt = (okd and type(dt) == "number") and dt or 0
  for inst = 0, ENTRY_LAST do
    local p = B.progress[inst + 1] or 0
    if not Hud.list.open or (inst == Hud.list.holding and Hud.list.fired) then
      p = 0
    elseif inst == Hud.list.holding then
      p = Hud.list.progress
    elseif p > 0 then
      p = math.max(0, p - B.config.retract_per_second * dt)
    end
    local last = plateLast[inst + 1]
    if p ~= (B.progress[inst + 1] or 0) or (p > 0 and last.drawTick == plateTick) then
      B.progress[inst + 1] = p
      BorderDraw(inst, p, BorderColour(last.skill or 0))
    end
    PressStep(inst, dt, last.drawTick == plateTick)
  end
end

-- The retail technique page (soccer08_07: the Y/X/B/A cross, the technique rows hung on it and the page arrows either side).
local TECH_PAGE = @crc:soccer08_07_cmd_act_btn_cmd_base@
-- Its left end: the left page arrow (_arrow01_l, 72 x 136, its joint the top left corner, 617 layout units left of the cross),
-- left of every technique row of the page.
local TECH_PAGE_LEFT = @crc:_arrow01_l@
-- The centre of its rows: the cross's centre.
local TECH_PAGE_ROWS = @crc:_pos_gaiji01@

-- Reads the technique page's left end and the height of its rows on screen (whatever moved or scaled it: the game's slide, a
-- mod's place or scale): the global places of its nodes, which are screen layout units (x from the left edge, y up from the
-- top edge, so negative). Without them the list is not drawn (logged).
function Hud.list_anchor()
  local okl, left_x = VRFW.host.try_menu_command(@crc:CMND_GET_MESH_GLOBAL_POSITION@, TECH_PAGE, 0, TECH_PAGE_LEFT)
  local okr, _, rows_y = VRFW.host.try_menu_command(@crc:CMND_GET_MESH_GLOBAL_POSITION@, TECH_PAGE, 0, TECH_PAGE_ROWS)
  if not okl or not okr or type(left_x) ~= "number" or type(rows_y) ~= "number" then
    Hud.list.anchor = nil
    hud_log("ERROR: the technique page's place is unknown (" .. tostring(left_x) .. ", " .. tostring(rows_y) .. "): the aura list is not drawn")
    return
  end
  Hud.list.anchor = {x = left_x, y = -rows_y}
  hud_log("aura list anchor: technique page left end x " .. string.format("%.1f", left_x) .. ", rows centre y " .. string.format("%.1f", -rows_y))
end

-- Sends the technique menu's open state to the list when it changed (CMND_VRFW_XSLOT_LIST_SHOW) and as a menu event; an opening menu has its
-- anchor read at the next frame (Hud.step).
function Hud.tech_report()
  local open = Hud.tech.open and not Hud.tech.tactics
  if Hud.tech.reported == open then
    return
  end
  Hud.tech.reported = open
  Hud.list.anchor, Hud.list.anchor_at = nil, open and plateTick + 1 or nil
  VRFW.host.try_command(@crc:CMND_VRFW_XSLOT_LIST_SHOW@, open and 1 or 0)
  -- the match HUD's other pieces hear it too (the Furor bar's start cost preview)
  VRFW.menu_event.emit(Hud.TECH_MENU_EVENT, open and 1 or 0)
end

-- The technique menu's open state after one of its events.
local function TechMenuChanged()
  Hud.tech.open = Hud.tech.mode or Hud.tech.battle or IsEnableExecCharaCmdMode() == true
  Hud.tech_report()
end

-- The LB tactics menu's state after its own change event: retail UpdateEnableTacticsCmd calls
-- UpdateViewTacticsDirectorIcon only when CMND_IS_SPECIAL_TACTICS_CMD_MODE changed, so the mode is read once per change.
-- The list also gives the pad back while the tactics menu has the screen, and takes it again after.
function Hud.tactics_changed()
  local okt, tac = VRFW.host.try_command(@crc:CMND_IS_SPECIAL_TACTICS_CMD_MODE@)
  Hud.tech.tactics = okt and tac == true
  Hud.tech_report()
end
VRFW.host.wrap_once("UpdateViewTacticsDirectorIcon", "VictoryRoadDeluxe.spirit_hud", function(previous, ...)
  local r = table.pack(previous(...))
  pcall(Hud.tactics_changed)
  return table.unpack(r, 1, r.n)
end)

-- The retail technique menu's own events open and close the aura list with it (Hud.tech).
VRFW.host.wrap_once("UpdateAnimeMoveOffsetCmdBase", "VictoryRoadDeluxe.spirit_hud", function(previous, a1, ...)
  local r = table.pack(previous(a1, ...))
  Hud.tech.mode = a1 == true
  pcall(TechMenuChanged)
  return table.unpack(r, 1, r.n)
end)
VRFW.host.wrap_once("OnUpdateCtrlCharaBaseCommandActionInfo", "VictoryRoadDeluxe.spirit_hud", function(previous, a1, a2, a3, a4, a5, ...)
  local r = table.pack(previous(a1, a2, a3, a4, a5, ...))
  Hud.tech.battle = ((a3 or a4) and a5 == false) == true
  pcall(TechMenuChanged)
  return table.unpack(r, 1, r.n)
end)

-- The menu's own init, layer set-up and frame run the cross after the game's.
VRFW.host.wrap_once("OnInit", "VictoryRoadDeluxe.spirit_hud", function(previous, ...)
  local r = table.pack(previous(...))
  Hud.init()
  return table.unpack(r, 1, r.n)
end)
VRFW.host.wrap_once("OnSetupLayer", "VictoryRoadDeluxe.spirit_hud", function(previous, a1, a2, ...)
  local r = table.pack(previous(a1, a2, ...))
  Hud.setup_layer(a1, a2)
  return table.unpack(r, 1, r.n)
end)
-- frame-calls: draws the plates' timed parts (slide-in, hold borders, charge bar); the entries command is asked only after
-- an entries feed delivery and the tactics mode only on its change event
VRFW.host.wrap_once("PostStep", "VictoryRoadDeluxe.spirit_hud", function(previous, ...)
  local r = table.pack(previous(...))
  local ok, err = pcall(Hud.step)
  if not ok and not spirit_cross.logged.step then
    spirit_cross.logged.step = true
    hud_log("step error", tostring(err))
  end
  return table.unpack(r, 1, r.n)
end)
