-- Included in chronicle_command_hooks.lua (a hook file of the VRFW's command menu script, graft route_board).
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.chronicle_lineup = VictoryRoadDeluxe.chronicle_lineup or {}
local P = VictoryRoadDeluxe.chronicle_lineup

P.BAND_ID = "VictoryRoadDeluxe.chronicle_lineup"
P.BAND_ORDER = 20                  -- after the match challenge line (10)
P.LAYER = {PITCH = @crc:chronicle_deluxe_lineup_pitch@, CARD = @crc:chronicle_deluxe_lineup_card@,
  TEXT = @crc:chronicle_deluxe_lineup_text@, MARK = @crc:chronicle_deluxe_lineup_mark@}
P.TEXT_FORMATION, P.TEXT_BUTTON = 0, 1
P.TEXT_KEY = 2                     -- the fold's key glyph beside the Heroic row (chronicle_command_hooks.lua)
P.STARTERS = 11                    -- formation slots 0..10
P.MEMBER_SLOTS = 29                -- team set members 0..28 (as the VS screen reads them)
P.FUNCTION_TEAM_DOCK = @crc:chronicle_deluxe_team_dock@  -- the Y row's function
P.BUTTON_TEXT = @crc:chronicle_deluxe_team_dock_button@
P.ITEM_TEAM_DOCK = 0
P.MENU = @crc:vs_route_town_command_select_menu@
P.ROWS = @crc:vsroute01_16_sub_list@                 -- (the battle rows)
P.CHRONICLE_DIFFICULTY = 1
P.RESULT = 2612514222              -- the menu's result parameter (the board reads it)
P.C = {
  OPEN = @crc:CMND_OPEN_LAYER@, VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@, SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@, POS = @crc:CMND_SET_LAYER_LOCAL_POS@, MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@,
  TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, LAYER_NUM = @crc:CMND_GET_CREATE_LAYER_NUM@,
  DRAW_PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@,      -- (layer, instance, priority, children)
  FILL_CARD = @crc:CMND_SPECIFY_CONTENT_BAR@,
  TEAM_SET = @crc:CMND_GET_VS_USE_TEAM_SET@,
  TEAM_SET_INFO = @crc:CMND_GET_TEAM_SET_INFO@,      -- (set, 0, what): 4 formation, 7 uniform, 8 (+ member) captain
  TEAM_MEMBER = VRFW.commands.TEAM_SET_MEMBER,        -- (set, 0, member, what): 0 player handle, 1 formation slot
  CHARA_INFO = VRFW.commands.CHARA_STATUS,        -- (handle, 0): level
  FORMATION_INFO = @crc:CMND_GET_SOCCER_FORMATION_INFO@,
  TEXT_GET = @crc:CMND_TEXT_GET@,           -- (menu_text id)
  TEXT_OF_ID = VRFW.commands.TEXT_OF_ID,   -- (text id) -> the string (the formation's name)
  CHECK_INPUT = @crc:CMND_CHECK_INPUT_CMD@, MENU_CTRL = 1332654303,
  POINTER = VRFW.commands.POINTER_POSITION,      -- the pointer's screen px (y down)
  ENTER_CLICK = @crc:CMD_ENTER_CLICK@,        -- mouse, Enter, A
  ENTER = @crc:CMD_ENTER@,              -- Enter, A (so a click is ENTER_CLICK without ENTER)
  SE = @crc:CMND_SND_PLAY_SE@, SE_DECIDE = @crc:sy0000@,
  FOCUS_GET = VRFW.commands.FOCUS_INDEX,      -- (layer) -> the focused row index (0-based)
  CHRONICLE_TEAM = 634509816,
  TEAM_PARAM = VRFW.commands.TEAM_INFO,      -- (team, what): 3 formation, 4 uniform, 8 member count
  FILL_MEMBER_CARD = VRFW.commands.FILL_PLAYER_CARD,
  SPRITE = VRFW.commands.SET_SPRITE,      -- (layer, texture, sprite, texture slot, 0, instance)
  NODE_VISIBLE = VRFW.commands.NODE_VISIBLE,      -- (layer, node, on, instance)
  CHARA_OF_PARAM = VRFW.commands.PARAM_TO_CHARA,
  NODE_SCALE = VRFW.commands.NODE_SIZE,      -- (layer, instance, node, width, height): a text node's box
  TEXT_SIZE = @crc:CMND_GET_MENU_TEXT_RECT_SIZE@,
  CLOSE_MENU = @crc:CMND_CLOSE_MENU_OBJECT@,
}
P.PITCH = {CENTRE_X = 1394, CENTRE_Y = -533, TOP_Y = -296, BOTTOM_Y = -856, TOP_WIDTH = 428, BOTTOM_WIDTH = 588,
  FIELD_TOP_Y = -294, FIELD_HEIGHT = 564}
-- Slot position rule (CalcFormationIconPosition as the VS screen calls it).
P.FORMATION = {WIDTH_UNITS = 60, DEPTH_UNITS = 90, BASE_SET = 2, OFFSET_SET = 10, OFFSET_SCALE = 0.85, KEEPER_LIFT = 20}
-- Layout of the band (screen pixels).
P.LAYOUT = {TOP_GAP = 10, NAME_HEIGHT = 30, NAME_GAP = 14, PITCH_SCALE_X = 0.6, PITCH_SCALE_Y = 0.348, PITCH_GAP = 16,
  BUTTON_HEIGHT = 40, CARD_SCALE = 0.336, NAME_SCALE = 0.7, BUTTON_SCALE = 0.6,
  PRIORITY_PITCH = 850, PRIORITY_CARD = 852, PRIORITY_TEXT = 856, PRIORITY_MARK = 858,   -- over the panel (845), rows (847)
  -- Mark offset in pixels from the card's origin, y up.
  MARK_SCALE = 0.5, MARK_X = 104, MARK_Y = 54}
P.CARD_NAMES = {
  {"text_charaname", "_text_chr01"}, {"locator_base_pos_L", "_pos_base01"}, {"locator_base_pos_S", "_pos_base02"},
  {"numprim_level_L", "num_chr_l01"}, {"numprim_level_S", "num_chr_s01"},
  {"numprim_level_q_L", "num_chr_l01_q"}, {"numprim_level_q_S", "num_chr_s01_q"},
  {"numprim_level_gray_L", "num_chr_l01_gray"}, {"numprim_level_gray_S", "num_chr_s01_gray"},
  {"numprim_level_cap_L", "num_chr_l01_cup"}, {"numprim_level_cap_S", "num_chr_s01_cup"},
  {"numprim_level_basara_L", "num_chr_l01_basara"}, {"numprim_level_basara_S", "num_chr_s01_basara"},
  {"rate_anim_exp", "exp_gauge01"}, {"rate_group_exp", "bar"},
  {"locator_gp_gauge_L", "_pos_gauge_gp_l01"}, {"locator_gp_gauge_S", "_pos_gauge_gp_s01"},
  {"rate_anim_gp", "gp_gauge01"}, {"rate_group_gp", "bar"},
  {"locator_kp_gauge_L", "_pos_gauge_kp_l01"}, {"locator_kp_gauge_S", "_pos_gauge_kp_s01"},
  {"rate_anim_kp", "kp_gauge01"}, {"rate_group_kp", "bar"},
  {"tex_chara_face_L", "icon_chr_dmy_l01"}, {"tex_chara_face_S", "icon_chr_dmy_s01"},
  {"mesh_chara_face_L", "_icon_chr_dmy_l01"}, {"mesh_chara_face_S", "_icon_chr_dmy_s01"},
  {"mesh_icon_element_L", "_icon_chr_type_dmy_l01"}, {"mesh_icon_element_S", "_icon_chr_type_dmy_s01"},
  {"mesh_base_element_L", "_icon_base_l01"}, {"mesh_base_element_S", "_icon_base_s01"},
  {"tex_element_L", "icon_chr_type_dmy_l01"}, {"tex_element_S", "icon_chr_type_dmy_s01"},
  {"tex_file_element", "#/menu/200_icon/15_icon_common/icon_common.g4tx"},
  {"mesh_icon_position_L", "_icon_chr_position_dmy_l01"}, {"mesh_icon_position_S", "_icon_chr_position_dmy_s01"},
  {"tex_position_L", "icon_chr_position_dmy_l01"}, {"tex_position_S", "icon_chr_position_dmy_s01"},
  {"tex_file_position", "#/menu/200_icon/15_icon_common2/<LG>/icon_common2.g4tx"},
  {"tex_file_rarity", "#/menu/102_team/team00/team00_01/<LG>/team00_01.g4tx"},
  {"mesh_base_rarity_L", "_icon_chr_base_l01"}, {"mesh_base_rarity_S", "_icon_chr_base_s01"},
  {"tex_base_rarity_L", "icon_chr_base01_l01"}, {"tex_base_rarity_S", "icon_chr_base01_s01"},
  {"mesh_color_rarity_L", "_icon_chr_dmy_l01"}, {"mesh_color_rarity_S", "_icon_chr_dmy_s01"},
  {"tex_color_rarity_L", "icon_chr_color01_l01"}, {"tex_color_rarity_S", "icon_chr_color01_s01"},
  {"tex_gradation_rarity_L", "icon_chr_gradation_l01"}, {"tex_gradation_rarity_S", "icon_chr_gradation_s01"},
  {"mesh_captain_L", "_icon_captain01"}, {"mesh_captain_S", "_icon_captain02"},
  {"mesh_seasonal_flame_L", "_seasonal_frame_l01"}, {"mesh_seasonal_flame_S", "_seasonal_frame_s01"},
  {"mesh_ai_role_setting_icon_L", "_icon_ai_role_dmy01"}, {"mesh_ai_role_setting_icon_S", "_icon_ai_role_dmy02"},
  {"tex_ai_role_setting_icon_L", "icon_ai_role_dmy01"}, {"tex_ai_role_setting_icon_S", "icon_ai_role_dmy01"},
  {"tex_file_ai_role", "#/menu/200_icon/15_icon_common/<LG>/icon_common.g4tx"},
  {"pos_leader_L", "_pos_leader01"}, {"pos_leader_S", "_pos_leader02"},
  {"pos_gauge_exp_L", "_pos_gauge_exp_l01"}, {"pos_gauge_exp_S", "_pos_gauge_exp_s01"},
  {"hidden_exp_gauge", "true"}, {"material_rarity_color", "rarity_color"},
}
-- Text object (the framework's vrfw_mp_label, the retail corner button cmn03_01).
P.LABEL = {TEXT_NODE = @crc:_text_cmd_back01@, PLATE = @crc:_cmd_back_base01@,
  PLATE_ADD = @crc:_cmd_back_base01_add@, TEXT_LEFT = -384, TEXT_MID_Y = 144, CHAR_WIDTH = 12.5,
  PLATE_LEFT = -397, PLATE_WIDTH = 416, PLATE_HEIGHT = 76,
  TEXT_BOX_WIDTH = 1600, TEXT_BOX_HEIGHT = 76}   -- a centred line's box: wide enough that the game never squeezes it
-- Pieces of the card that the board does not show.
P.CARD_HIDE = {@crc:_icon_card01@, @crc:_icon_card02@, @crc:_icon_lock01@,
  @crc:_icon_lock02@, @crc:_icon_chr_focus_l01@, @crc:_icon_chr_focus_s01@}
-- Card drawn from its own sprites (a fill the game refused).
P.SPRITE_CARD = {
  TEXTURE = VRFW.crc32(VRFW.atlases.CARD_BASES),   -- the player cards' atlas
  PLATE = @crc:_icon_chr_base_s01@, PLATE_SLOT = @crc:icon_chr_base01_s01@,
  FACE = @crc:_icon_chr_dmy_s01@, FACE_SLOT = 372537510,
  PLATES = {{16, @crc:icon_chr_base01_s05@}, {32, @crc:icon_chr_base01_s02@},
    {64, @crc:icon_chr_base01_s01@}, {128, @crc:icon_chr_base01_s06@}},
  NODES_OFF = {@crc:_pos_base01@, @crc:_pos_leader01@, @crc:_pos_leader02@,
    @crc:_pos_gauge_exp_s01@, @crc:_pos_ai_role02@, @crc:_num_chr_s01@,
    @crc:_num_chr_s02@},
  MESHES_OFF = {@crc:_icon_chr_gradation_s01@, @crc:_seasonal_frame_s01@, @crc:_avatar_frame_s01@, @crc:_icon_chr_focus_s01@, @crc:_icon_chr_position_dmy_s01@, @crc:_icon_base_s01@, @crc:_icon_chr_type_dmy_s01@, @crc:_icon_captain02@,
    @crc:_icon_teamdock01@, @crc:_icon_ai_role_dmy02@, @crc:_gtxt_lv_s01@, @crc:_icon_chr_def01_s@, @crc:_icon_chr_grayout01_s@, @crc:_basara_avatar_s01@, @crc:_num_chr_dmy_s01@, @crc:_num_chr_dmy_s02@, 3899116140,
    3397635553, @crc:_icon_synergy_s01@, @crc:_icon_synergy_s02@},
}

local function reset()
  P.on, P.pending, P.shown, P.opened = false, false, false, {}
  P.cards, P.base, P.shift, P.button, P.click_prev, P.source, P.logged = {}, {}, nil, nil, false, nil, {}
  P.named, P.row = {}, nil
end
reset()

local function log(...)
  P.logger = P.logger or VRFW.logger.new("VictoryRoadDeluxe.Lineup")
  P.logger(...)
end

local function instances(layer)
  local n = VRFW.host.menu_command(P.C.LAYER_NUM, layer)
  return type(n) == "number" and n or 0
end

-- the menu has the layers of Interface/Menus/Chronicle/team_lineup.toml
local function layers_ready()
  return instances(P.LAYER.PITCH) >= 1 and instances(P.LAYER.CARD) >= P.STARTERS and instances(P.LAYER.TEXT) >= 2
end

-- the retail name setting of a soccer card on instance `slot` of the card layer (once per instance)
local function name_card(slot)
  if P.named[slot] or MENU_DEF == nil or MENU_DEF.NameSettingBegin == nil then
    return
  end
  P.named[slot] = true
  local ok, err = pcall(function()
    MENU_DEF.NameSettingBegin(P.LAYER.CARD, slot)
    for _, entry in ipairs(P.CARD_NAMES) do
      MENU_DEF.AddName(entry[1], entry[2])
    end
    MENU_DEF.NameSettingEnd()
  end)
  if not ok then
    log("card name setting failed", slot, tostring(err))
  end
end

P.BAND_HEIGHT = math.ceil(P.LAYOUT.TOP_GAP + P.LAYOUT.NAME_HEIGHT + P.LAYOUT.NAME_GAP
  + P.PITCH.FIELD_HEIGHT * P.LAYOUT.PITCH_SCALE_Y + P.LAYOUT.PITCH_GAP + P.LAYOUT.BUTTON_HEIGHT)

-- width of a text at scale 1 (a button tag <...> counts as two characters, a CJK glyph as two)
local function text_width(s)
  local units, i, n = 0, 1, string.len(s)
  while i <= n do
    local b = string.byte(s, i)
    if b == 60 then   -- "<"
      local close = string.find(s, ">", i, true)
      if close ~= nil then
        units = units + 2
        i = close + 1
      else
        units = units + 1
        i = i + 1
      end
    else
      local len = b >= 0xF0 and 4 or (b >= 0xE0 and 3 or (b >= 0xC0 and 2 or 1))
      units = units + (len >= 3 and 2 or 1)
      i = i + len
    end
  end
  return math.max(units, 1) * P.LABEL.CHAR_WIDTH
end

-- Returns a slot's position from the pitch's centre (pitch pixels, y up).
function P.slot_offset(formation, slot)
  local G, R = P.PITCH, P.FORMATION
  local ok, x, _, y = VRFW.host.command(P.C.FORMATION_INFO, 4, formation, slot, R.BASE_SET)
  if ok ~= true then
    x, y = 0, 0
  end
  x, y = x or 0, y or 0
  local total = math.abs(G.TOP_Y - G.BOTTOM_Y)
  local above = math.abs(G.CENTRE_Y - G.TOP_Y)
  local below = math.abs(G.CENTRE_Y - G.BOTTOM_Y)
  local depth = y / R.DEPTH_UNITS
  local height_here = -y * (total / R.DEPTH_UNITS) + total * 0.5
  local width_here = (G.TOP_WIDTH - G.BOTTOM_WIDTH) * (height_here / total) + G.BOTTOM_WIDTH
  local px = x * (width_here / R.WIDTH_UNITS)
  local py = below - y * (G.BOTTOM_WIDTH / R.WIDTH_UNITS)
  if depth < 0 then
    py = py + total * depth * above / below
  elseif depth > 0 then
    py = py + above * depth * below / (total * 0.5)
  end
  local okO, dx, dy = VRFW.host.command(P.C.FORMATION_INFO, 4, formation, slot, R.OFFSET_SET)
  if okO == true then
    px = px + (dx or 0) * R.OFFSET_SCALE
    py = py + (dy or 0) * R.OFFSET_SCALE
  end
  py = py - below
  local okK, kind = VRFW.host.command(P.C.FORMATION_INFO, 5, formation, slot)
  if okK == true and kind == 0 then
    py = py + R.KEEPER_LIFT
  end
  return px, py
end

local function formation_name(formation)
  local ok, text = VRFW.host.command(P.C.FORMATION_INFO, 7, formation)
  if ok == true and text ~= nil then
    local name = VRFW.host.command(P.C.TEXT_OF_ID, text)
    return type(name) == "string" and name or ""
  end
  return ""
end

-- Reads the user's active team.
function P.read_dock_team()
  local set = VRFW.host.command(P.C.TEAM_SET)
  if type(set) ~= "number" then
    return nil
  end
  local okF, formation = VRFW.host.command(P.C.TEAM_SET_INFO, set, 0, 4)
  if okF ~= true or type(formation) ~= "number" or formation == 0 then
    return nil
  end
  local okU, uniform = VRFW.host.command(P.C.TEAM_SET_INFO, set, 0, 7)
  local team = {key = "dock:" .. set, formation = formation, name = formation_name(formation), starters = {}}
  for i = 0, P.MEMBER_SLOTS - 1 do
    local okH, handle = VRFW.host.command(P.C.TEAM_MEMBER, set, 0, i, 0)
    local okS, slot = VRFW.host.command(P.C.TEAM_MEMBER, set, 0, i, 1)
    if okH == true and okS == true and type(handle) == "number" and handle ~= 0 and type(slot) == "number"
        and slot >= 0 and slot < P.STARTERS then
      local okP, position = VRFW.host.command(P.C.FORMATION_INFO, 6, formation, slot)
      local okC, captain = VRFW.host.command(P.C.TEAM_SET_INFO, set, 0, 8, handle)
      local level = VRFW.host.command(P.C.CHARA_INFO, handle, 0)
      position = okP == true and position or 0
      team.starters[slot] = {handle = handle, position = position, fill = {
        layerName = P.LAYER.CARD, layerIdx = slot, charaStHdl = handle, isBigCardType = true,
        isForceLeader = false, overwritePosType = position, charaFaceType = 0,
        level = type(level) == "number" and level or 0, isCaptain = okC == true and captain == true,
        uniformId = okU == true and uniform or 0, isMainMember = true, titleAttr = 0, isForceUpdateBustup = false,
        isManager = false, isGrayout = false, isDisableTeamUniform = false, rarityFrameEffectDrawType = 0,
        isTeamDockIconVisible = false, isForcePlayerUniform = true, teamSet = set, faceIconChrStHdl = 0,
        isUpdateTempAvatar = true,
      }}
    end
  end
  return team
end

function P.read_chronicle_team(game, difficulty)
  local okT, id = VRFW.host.command(P.C.CHRONICLE_TEAM, game, 8)
  if okT ~= true or type(id) ~= "number" or id == 0 then
    return nil
  end
  local okF, formation = VRFW.host.command(P.C.TEAM_PARAM, id, 3)
  if okF ~= true or type(formation) ~= "number" or formation == 0 then
    return nil
  end
  local okN, count = VRFW.host.command(P.C.TEAM_PARAM, id, 8)
  local okU, uniform = VRFW.host.command(P.C.TEAM_PARAM, id, 4)
  local team = {key = "chronicle:" .. id, formation = formation, name = formation_name(formation), starters = {}}
  if okN ~= true or type(count) ~= "number" or GetTeamMemberInfo == nil then
    return team
  end
  for i = 0, count - 1 do
    local ok, chara, slot, level, captain, kit = GetTeamMemberInfo(id, i, game, difficulty, true)
    if ok and type(slot) == "number" and slot >= 0 and slot < P.STARTERS then
      local okP, position = VRFW.host.command(P.C.FORMATION_INFO, 6, formation, slot)
      team.starters[slot] = {chara = chara, position = okP == true and position or 0, level = level,
        captain = captain, kit = kit, uniform = okU == true and uniform or 0}
    end
  end
  return team
end

-- the team of the focused row's battle
function P.read_focused_team()
  local L = VRFW.route_board_commands.L
  local rows = L.t3
  local index = VRFW.host.menu_command(P.C.FOCUS_GET, P.ROWS)
  local row = type(rows) == "table" and type(index) == "number" and rows[index + 1] or nil
  if row ~= nil and row.difficultyType == P.CHRONICLE_DIFFICULTY and P.kind == 0 then
    local team = P.read_chronicle_team(L.n4, P.CHRONICLE_DIFFICULTY)
    if team ~= nil then
      return team
    end
    log("no Chronicle team for game", L.n4, "- the active team is shown")
  end
  local team = P.read_dock_team()
  if team ~= nil and row ~= nil then
    P.mark_offenders(team, L.n4, row.difficultyType or 0)
  end
  return team
end

function P.mark_offenders(team, game, difficulty)
  if VRFW.match_challenge == nil or difficulty <= 0 or type(game) ~= "number" then
    return
  end
  local i = VRFW.match_challenge.applies(game, difficulty)
  if i == nil then
    return
  end
  local called, _, _, offenders, players = pcall(VRFW.match_challenge.check, i, 0, VRFW.match_challenge.won(game, difficulty))
  if not called or type(offenders) ~= "table" or type(players) ~= "table" then
    return
  end
  local bad, count = {}, 0
  for _, k in ipairs(offenders) do
    local player = players[k]
    if player ~= nil then
      bad[player.hdl] = true
    end
  end
  for _, card in pairs(team.starters) do
    if card.handle ~= nil and bad[card.handle] then
      card.offender = true
      count = count + 1
    end
  end
  team.key = team.key .. ":challenge" .. i .. ":" .. count
end

local function place(layer, k)
  local b = P.base[layer .. ":" .. k]
  if b == nil then
    return
  end
  local dx, dy = 0, 0
  if (VRFW.route_board_commands ~= nil and VRFW.route_board_commands.panel_shift ~= nil) then
    dx, dy = VRFW.route_board_commands.panel_shift()
  end
  VRFW.host.menu_command(P.C.POS, layer, b[1] + dx, b[2] + dy, 0, k)
end

local function open(layer, k, priority)
  local key = layer .. ":" .. k
  if not P.opened[key] then
    P.opened[key] = true
    VRFW.host.menu_command(P.C.OPEN, layer, k)
  end
  VRFW.host.menu_command(P.C.DRAW_PRIORITY, layer, k, priority, true)
end

-- Draws a card from its own sprites.
local function sprite_card(slot, card)
  local L, S = P.LAYER.CARD, P.SPRITE_CARD
  for _, node in ipairs(S.NODES_OFF) do
    VRFW.host.menu_command(P.C.NODE_VISIBLE, L, node, false, slot)
  end
  for _, mesh in ipairs(S.MESHES_OFF) do
    VRFW.host.menu_command(P.C.MESH_VISIBLE, L, mesh, false, slot)
  end
  local plate = S.PLATE_SLOT
  for _, entry in ipairs(S.PLATES) do
    if math.floor((card.position or 0) / entry[1]) % 2 == 1 then
      plate = entry[2]
      break
    end
  end
  VRFW.host.menu_command(P.C.SPRITE, L, S.TEXTURE, plate, S.PLATE_SLOT, 0, slot)
  VRFW.host.menu_command(P.C.MESH_VISIBLE, L, S.PLATE, true, slot)
  VRFW.face_icon.forget(L, slot)
  if card.handle ~= nil then
    -- a team dock player is drawn from his handle
    VRFW.face_icon.face(L, slot, {handle = card.handle}, S.FACE, S.FACE_SLOT, {kit = 0, keeper = false})
  else
    local chara = VRFW.host.command(P.C.CHARA_OF_PARAM, card.chara)
    if type(chara) ~= "number" or chara == 0 then
      chara = card.chara
    end
    VRFW.face_icon.face(L, slot, chara, S.FACE, S.FACE_SLOT, {kit = 0, keeper = false, use_args = true})
  end
end

-- Fills one card.
local function fill_card(slot)
  local card = P.cards[slot]
  if card == nil then
    VRFW.host.menu_command(P.C.VISIBLE, P.LAYER.CARD, slot, false)
    return
  end
  VRFW.host.menu_command(P.C.VISIBLE, P.LAYER.CARD, slot, true)
  name_card(slot)
  pcall(SetDisableForceCharaInvalidUseTarget)
  local filled
  if card.handle ~= nil then
    filled = VRFW.host.menu_command(P.C.FILL_CARD, card.fill)
  else
    filled = VRFW.host.menu_command(P.C.FILL_MEMBER_CARD, P.LAYER.CARD, slot, card.chara, true, false, card.position, 0, card.level,
      card.captain, false, card.kit, card.uniform)
  end
  if filled == false then
    sprite_card(slot, card)
  end
  pcall(SetEnableForceCharaInvalidUseTarget)
  for _, mesh in ipairs(P.CARD_HIDE) do
    VRFW.host.menu_command(P.C.MESH_VISIBLE, P.LAYER.CARD, mesh, false, slot)
  end
  VRFW.host.menu_command(P.C.SCALE, P.LAYER.CARD, P.LAYOUT.CARD_SCALE, P.LAYOUT.CARD_SCALE, 1, slot)
  place(P.LAYER.CARD, slot)
  VRFW.host.menu_command(P.C.DRAW_PRIORITY, P.LAYER.CARD, slot, P.LAYOUT.PRIORITY_CARD, true)
  VRFW.host.menu_command(P.C.VISIBLE, P.LAYER.CARD, slot, true)
  P.mark(slot, card.offender == true)
  return card.handle ~= nil and "dock" or "chronicle", filled
end

function P.mark(slot, on)
  if instances(P.LAYER.MARK) <= slot then
    return
  end
  if not on then
    if P.opened[P.LAYER.MARK .. ":" .. slot] then
      VRFW.host.menu_command(P.C.VISIBLE, P.LAYER.MARK, slot, false)
    end
    return
  end
  local A = P.LAYOUT
  local b = P.base[P.LAYER.CARD .. ":" .. slot]
  if b == nil then
    return
  end
  open(P.LAYER.MARK, slot, A.PRIORITY_MARK)
  VRFW.host.menu_command(P.C.SCALE, P.LAYER.MARK, A.MARK_SCALE, A.MARK_SCALE, 1, slot)
  P.base[P.LAYER.MARK .. ":" .. slot] = {b[1] + A.MARK_X * A.CARD_SCALE, b[2] + A.MARK_Y * A.CARD_SCALE}
  place(P.LAYER.MARK, slot)
  VRFW.host.menu_command(P.C.VISIBLE, P.LAYER.MARK, slot, true)
end

-- Draws a text line.
local function text_line(k, s, scale, cx, cy, plate)
  local L = P.LABEL
  open(P.LAYER.TEXT, k, P.LAYOUT.PRIORITY_TEXT)
  VRFW.host.menu_command(P.C.MESH_VISIBLE, P.LAYER.TEXT, L.PLATE, plate == true, k)
  VRFW.host.menu_command(P.C.MESH_VISIBLE, P.LAYER.TEXT, L.PLATE_ADD, false, k)
  if not plate then
    VRFW.host.menu_command(P.C.NODE_SCALE, P.LAYER.TEXT, k, L.TEXT_NODE, L.TEXT_BOX_WIDTH, L.TEXT_BOX_HEIGHT)
  end
  VRFW.host.menu_command(P.C.SCALE, P.LAYER.TEXT, 1, 1, 1, k)
  VRFW.host.menu_command(P.C.TEXT, P.LAYER.TEXT, L.TEXT_NODE, s, k)
  VRFW.host.menu_command(P.C.SCALE, P.LAYER.TEXT, scale, scale, 1, k)
  local x
  if plate then
    x = cx - (L.PLATE_LEFT + L.PLATE_WIDTH / 2) * scale   -- the plate centred, the text at its left as retail
  else
    local width = VRFW.host.menu_command(P.C.TEXT_SIZE, P.LAYER.TEXT, k, L.TEXT_NODE)   -- the game's measure (scale 1)
    if type(width) ~= "number" or width <= 0 then
      width = text_width(s)
    end
    x = cx - width * scale / 2 - L.TEXT_LEFT * scale
  end
  P.base[P.LAYER.TEXT .. ":" .. k] = {x, -cy - L.TEXT_MID_Y * scale}
  place(P.LAYER.TEXT, k)
  VRFW.host.menu_command(P.C.VISIBLE, P.LAYER.TEXT, k, s ~= "")
end

-- Shows `s` centred at screen px (cx, cy) on the text layer's key instance, following the panel's shift; nil hides it.
function P.key_label(s, cx, cy, scale)
  if instances(P.LAYER.TEXT) <= P.TEXT_KEY then
    return
  end
  if s == nil then
    VRFW.host.menu_command(P.C.VISIBLE, P.LAYER.TEXT, P.TEXT_KEY, false)
    return
  end
  text_line(P.TEXT_KEY, s, scale, cx, cy, false)
end

function P.hide()
  P.key_label(nil)
  if not P.shown then
    return
  end
  P.shown = false
  VRFW.host.menu_command(P.C.VISIBLE, P.LAYER.PITCH, 0, false)
  for slot = 0, P.STARTERS - 1 do
    VRFW.host.menu_command(P.C.VISIBLE, P.LAYER.CARD, slot, false)
  end
  VRFW.host.menu_command(P.C.VISIBLE, P.LAYER.TEXT, P.TEXT_FORMATION, false)
  VRFW.host.menu_command(P.C.VISIBLE, P.LAYER.TEXT, P.TEXT_BUTTON, false)
  for slot = 0, P.STARTERS - 1 do
    P.mark(slot, false)
  end
end

function P.draw()
  local team = (VRFW.route_board_commands ~= nil and VRFW.route_board_commands.panel_band_top ~= nil) and P.read_focused_team() or nil
  if team == nil then
    P.source = nil
    return P.hide()
  end
  P.source = team.key
  local count = 0
  for _ in pairs(team.starters) do
    count = count + 1
  end
  log("draw", team.key, "formation", team.formation, team.name, "starters", count)
  local A, G = P.LAYOUT, P.PITCH
  local top = VRFW.route_board_commands.panel_band_top(P.BAND_ID)
  local cx = VRFW.route_board_commands.GEOMETRY.PANEL_MID_X
  -- the formation name
  text_line(P.TEXT_FORMATION, team.name, A.NAME_SCALE, cx, top + A.TOP_GAP + A.NAME_HEIGHT / 2, false)
  -- Computes the pitch layout.
  local pitch_top = top + A.TOP_GAP + A.NAME_HEIGHT + A.NAME_GAP
  local sx, sy = A.PITCH_SCALE_X, A.PITCH_SCALE_Y
  local cy = pitch_top + (G.FIELD_TOP_Y - G.CENTRE_Y) * sy
  open(P.LAYER.PITCH, 0, A.PRIORITY_PITCH)
  VRFW.host.menu_command(P.C.SCALE, P.LAYER.PITCH, sx, sy, 1, 0)
  P.base[P.LAYER.PITCH .. ":0"] = {cx - G.CENTRE_X * sx, -cy - G.CENTRE_Y * sy}
  place(P.LAYER.PITCH, 0)
  VRFW.host.menu_command(P.C.VISIBLE, P.LAYER.PITCH, 0, true)
  -- the starters
  P.cards = team.starters
  local kinds, refused = {}, 0
  for slot = 0, P.STARTERS - 1 do
    local rx, ry = P.slot_offset(team.formation, slot)
    P.base[P.LAYER.CARD .. ":" .. slot] = {cx + rx * sx, -cy + ry * sy}
    open(P.LAYER.CARD, slot, A.PRIORITY_CARD)
    local kind, filled = fill_card(slot)
    if kind ~= nil then kinds[kind] = (kinds[kind] or 0) + 1 end
    if filled == false then refused = refused + 1 end
  end
  -- one line per line-up shown and source, never one per card
  local logged = tostring(P.source)
  if not P.logged[logged] then
    P.logged[logged] = true
    log("cards filled", "dock", kinds.dock or 0, "chronicle", kinds.chronicle or 0, "drawn from sprites", refused)
  end
  -- the button
  local by = pitch_top + G.FIELD_HEIGHT * sy + A.PITCH_GAP + A.BUTTON_HEIGHT / 2
  local label = VRFW.host.command(P.C.TEXT_GET, P.BUTTON_TEXT)
  text_line(P.TEXT_BUTTON, type(label) == "string" and label or "", A.BUTTON_SCALE, cx, by, true)
  local L = P.LABEL
  P.button = {x = cx, y = by, half_w = L.PLATE_WIDTH * A.BUTTON_SCALE / 2, half_h = L.PLATE_HEIGHT * A.BUTTON_SCALE / 2}
  P.click_prev = true
  P.shown = true
end

function P.open_team_dock()
  local L = VRFW.route_board_commands.L
  if not P.shown or L.flag or L.flag2 then
    return false
  end
  funcLuaCommand(P.C.SE, P.C.SE_DECIDE)
  P.hide()
  pcall(SetupButtonGuide)
  VRFW.param.clear(P.RESULT)
  VRFW.param.set(P.RESULT, P.ITEM_TEAM_DOCK)
  funcLuaCommand(P.C.CLOSE_MENU, P.MENU)
  L.flag = true
  return true
end

local function button_clicked()
  local held = funcLuaCommand(P.C.CHECK_INPUT, P.C.MENU_CTRL, P.C.ENTER_CLICK) == true
    and funcLuaCommand(P.C.CHECK_INPUT, P.C.MENU_CTRL, P.C.ENTER) ~= true
  local pressed = held and not P.click_prev
  P.click_prev = held
  if not pressed or P.button == nil then
    return false
  end
  local mx, my = VRFW.host.menu_command(P.C.POINTER)
  if type(mx) ~= "number" or type(my) ~= "number" then
    return false
  end
  local dx, dy = 0, 0
  if (VRFW.route_board_commands ~= nil and VRFW.route_board_commands.panel_shift ~= nil) then
    dx, dy = VRFW.route_board_commands.panel_shift()
  end
  local b = P.button
  return math.abs(mx - (b.x + dx)) <= b.half_w and math.abs(my - (b.y - dy)) <= b.half_h
end

function P.follow_focus()
  local index = VRFW.host.menu_command(P.C.FOCUS_GET, P.ROWS)
  if index == P.row then
    return
  end
  P.row = index
  local team = P.read_focused_team()
  if team == nil or team.key ~= P.source then
    P.draw()
  end
end

function P.step()
  if P.pending then
    P.pending = false
    if VRFW.route_board_commands.L.flag then
      return
    end
    P.row = VRFW.host.menu_command(P.C.FOCUS_GET, P.ROWS)
    P.draw()
    return
  end
  if not P.shown then
    return
  end
  if not VRFW.route_board_commands.L.flag then
    P.follow_focus()
  end
  local dx, dy = 0, 0
  if (VRFW.route_board_commands ~= nil and VRFW.route_board_commands.panel_shift ~= nil) then
    dx, dy = VRFW.route_board_commands.panel_shift()
  end
  if P.shift == nil or P.shift[1] ~= dx or P.shift[2] ~= dy then
    P.shift = {dx, dy}
    place(P.LAYER.PITCH, 0)
    for slot = 0, P.STARTERS - 1 do
      place(P.LAYER.CARD, slot)
      place(P.LAYER.MARK, slot)
    end
    place(P.LAYER.TEXT, P.TEXT_FORMATION)
    place(P.LAYER.TEXT, P.TEXT_BUTTON)
    place(P.LAYER.TEXT, P.TEXT_KEY)
  end
  if button_clicked() then
    P.open_team_dock()
  end
end

-- Registers the handlers on the command menu `stem`.
function P.register(stem, owns)
  if VRFW.host == nil then
    return
  end
  local id = "VictoryRoadDeluxe.chronicle_lineup"
  VRFW.formation_card_extra = VRFW.formation_card_extra or {}
  VRFW.formation_card_extra[P.LAYER.CARD] = true
  VRFW.host.on(stem, "OnInit", {id = id, phase = "before", fn = function()
    reset()
  end})
  -- Runs once the panel is placed.
  VRFW.host.on(stem, "VRFW.route_board_commands.list_layer", {id = id, phase = "after", fn = function(r, layer, kind, rows)
    P.kind = kind
    P.on = owns(kind) and (VRFW.route_board_commands ~= nil and VRFW.route_board_commands.panel_band ~= nil) and layers_ready()
    if P.on then
      VRFW.route_board_commands.panel_band(P.BAND_ID, P.BAND_HEIGHT, P.BAND_ORDER)
      P.pending = true
    end
  end})
  -- Runs when a card instance is set up.
  VRFW.host.on(stem, "OnSetupLayer", {id = id, phase = "after", fn = function(r, a1, a2)
    if a1 == P.LAYER.CARD and type(a2) == "number" and a2 < P.STARTERS then
      name_card(a2)
    end
  end})
  -- Runs when an instance is built.
  VRFW.host.on(stem, "OnOpenLayer", {id = id, phase = "after", fn = function(r, a1, a2)
    if not P.shown or type(a2) ~= "number" then
      return
    end
    if a1 == P.LAYER.CARD and a2 < P.STARTERS then
      VRFW.host.menu_command(P.C.DRAW_PRIORITY, a1, a2, P.LAYOUT.PRIORITY_CARD, true)
      fill_card(a2)
    elseif a1 == P.LAYER.PITCH then
      VRFW.host.menu_command(P.C.DRAW_PRIORITY, a1, a2, P.LAYOUT.PRIORITY_PITCH, true)
    elseif a1 == P.LAYER.TEXT then
      VRFW.host.menu_command(P.C.DRAW_PRIORITY, a1, a2, P.LAYOUT.PRIORITY_TEXT, true)
    end
  end})
  -- Runs when another row is focused.
  VRFW.host.on(stem, "OnChangeFocus", {id = id, phase = "after", fn = function(r, a1)
    if a1 ~= P.ROWS or not P.on or P.pending or VRFW.route_board_commands.L.flag then
      return
    end
    P.follow_focus()
  end})
  -- frame-calls: loop left: while the lineup shows it asks the rows' focus (a backstop for OnChangeFocus) and the panel's position (the panel slides with no layer event) each frame, and polls the click keys (no engine input event yet)
  VRFW.host.on(stem, "Step", {id = id, phase = "after", fn = function()
    if P.on then
      P.step()
    end
  end})
  VRFW.host.on(stem, "OnFunction", {id = id, phase = "before", fn = function(a1)
    if a1 ~= P.FUNCTION_TEAM_DOCK then
      return
    end
    if P.on then
      P.open_team_dock()
    end
    return VRFW.host.HALT
  end})
  -- Runs when the menu closes (a row decided, Back).
  VRFW.host.on(stem, "OnDecideFocus", {id = id, phase = "before", fn = function()
    P.hide()
  end})
  VRFW.host.on(stem, "OnBack", {id = id, phase = "before", fn = function()
    P.hide()
  end})
end
