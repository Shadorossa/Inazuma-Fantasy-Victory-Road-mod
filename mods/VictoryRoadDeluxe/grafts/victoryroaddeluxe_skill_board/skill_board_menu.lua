-- victoryroaddeluxe_skill_board_menu: VictoryRoadDeluxe's skill board (docs/plans/mods/victoryroaddeluxe-skill-board.md).
-- The frame below is the retail equipment screen equip_menu_select: the player card, the 3D model and the L1 / R1 member switch.
-- The board part (parts/board.lua) draws the rows and the detail panels; the host part (parts/host.lua) runs the declared entries.
-- This chunk is a new file that loads before the framework's files, so nothing here calls VRFW before a callback runs.
INCLUDE("LUA_MENU_DEF")
INCLUDE("LUA_EQUIP_MENU_INC")
INCLUDE("LUA_SOCCER_COMMON")
INCLUDE("LUA_MAIN_MENU_INC")
INCLUDE("LUA_GENERAL_WINDOW_INC")
INCLUDE("LUA_PERSONAL_PLATE_INC")
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

--- Internal: The loader finds this screen's VM by this global function (the `require` of graft.toml's [[hooks]]).
function VictoryRoadDeluxe_skill_board_menu_screen()
end

local chara = 0                 -- the shown player's status handle
local position = -1             -- his place in the dock (0-10 on the field, 16-18 the staff places)
local dock_number = 0
local dock_type = 0             -- 0 a team dock, 2 the story party
local member_index = 0
local sort_index = 0
local formation = 0
local on_field = false
local is_director = false
local is_staff_place = false
local position_kind = -1
local member_list = false       -- L1 / R1 walk the dock's members
local main_menu = false         -- opened over the main menu (the model wears the costume)
local card_type = 0             -- 0 the large player card, 1 the small one
local parent_menu = 0
local guide_on_parent = false   -- the opener's footer shows this screen's guide
local rpg_params = false        -- the story attack / defence plate is shown
local button_hover = false
local focus_layer = 0
local member_count = 0
local card_layer = 0
local shoes = 0
local costume = 0
local members = {}
local member_positions = {}
local sort_order = {}
local Board = {}

-- The retail order of the dock's places for L1 / R1.
local PLACE_ORDER = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 20, 21, 22, 23, 24, 25, 26, 27, 28, 19}

-- The parameter keys the openers write: the equipment screen's keys and the retail skill board's player key.
local OPEN_KEY = {
  DOCK_TYPE = 4081600465, MEMBER_LIST = 2029825652, MAIN_MENU = 363718978, CARD_TYPE = 4145209998,
  GUIDE_ON_PARENT = 3308763177, RPG_PARAMS = 2719720834, DOCK_NUMBER = @crc:SHOW_TEAMDOCK@, PLAYER = 1038144478,
  MEMBER_INDEX = 622145442, FORMATION = 813466851, BOARD_PLAYER = 4161869490,
}
-- Game commands and ids whose names are not known, as the retail equipment screen uses them.
local GAME = {
  CARD_IS_CAPTAIN = 562046683,        -- (card) -> true: the card wears the captain's band
  TEAM_EMBLEM = 1187793486,           -- menu (team) -> its emblem
  POSITION_KIND_IS = 252985896,       -- (position kind, 16) -> true for a goalkeeper
  POSITION_KIND_OF = 2548972844,      -- (handle) -> his own position kind
  STAFF_COSTUME = 2641567432,         -- (model, pose, uniform) -> found, the staff's costume for that uniform
  UNIFORM_OF_ITEM = 845816129,        -- (item) -> has, the uniform or shoe model the item puts on
  HIDES_SHOES = 3372444427,           -- (handle) -> true: his model wears no equipped shoes
  SET_CAPTURE_CAMERA = 3986622543,    -- menu (layer, instance, slot, camera): the camera of a model
  MODEL_CAMERA = 3505099195,          -- the equipment screen's camera
  MODEL_POSE = 1553534011,            -- the pose set of CMND_UPDATE_CHARA_MODEL_POSE
  SHADOW_SCALE = 324469031,           -- menu (0) -> found, the model shadow's scale
  HIDE_AVATAR_FLAG = 908681340,       -- global bit flag: the avatar is left out of the story party
  AVATAR_HANDLE = 2668676119,         -- (0) -> the avatar's handle
  GUIDE_OPTION = 1432240275,          -- menu (menu, guide layer, on)
  TEXT_PREVIOUS_KEY = 1406349308, TEXT_NEXT_KEY = 1681049711,   -- the key glyphs of the two arrows
}
local L_ROW = @crc:soccer11_08_equip_list_item@
local L_BTN = @crc:cmn03_07_cmn_button_equip@
local L_BASE = @crc:team05_01_equip_base@
local L_CURSOR = @crc:cmn05_01_cursor@
local L_STATUS = @crc:soccer11_05_equip_status_base@
-- The status base's attaches the retail equipment screen switches with the stat radar's graph03: the plain ones are off
-- over the main menu, the _rpg ones elsewhere (the training mode turns the plain ones on over the main menu).
Board.STATUS_RADAR_ATTACHES = {plain = {162250999, @crc:graph03@}, rpg = {2810680323, @crc:graph03_rpg@}}
local L_SHADOW = @crc:mainmenu01_08_chara_3d_shadow@
-- The board's 3D model (its layer: the model draws in its own model menu, which a hide of the board does not reach) and
-- its shadow layer: hidden under a menu opened over the board and given back after, never closed (the status base
-- holds the plate, the card and the buttons too).
Board.MODEL = {models = {L_STATUS}, layers = {L_SHADOW}}
local L_PLATE_HEADER = @crc:team11_01_personal_plate@
local L_CHARA_STATUS = @crc:soccer11_04_chara_status@
local L_CARD_LARGE = @crc:team00_01_chara_card@
local L_CARD_SMALL = @crc:team00_02_chara_card@
local L_RPG_PARAMS = @crc:soccer11_16_rpg_attack_defense_param@
local L_SEASONAL = @crc:team11_03_seasonal_player_plate@
local ABILITY_DIRECTOR = @crc:abl_000002@
local ABILITY_COORDINATOR = @crc:abl_000003@
local KEY_PREVIOUS_PLAYER = 1933761232
local KEY_NEXT_PLAYER = 721364740

-- The screen functions below, declared first so every callback reaches them.
local update_chara_card, update_chara_status, change_chara, name_chara_card, setup_chara_model, setup_chara_shadow
local create_member_table, member_index_of, position_of, position_of_index, index_of_sort, sort_of_index, swap_plate_texture

local function take_parameter(key)
  if VRFW.param.has(key) then
    return VRFW.param.take(key)
  end
  return nil
end

local function has_ability(ability)
  -- VRFW.commands is read at call time: VRFW's `all` patches fill it after this chunk's body runs
  local ok, has = funcLuaCommand(VRFW.commands.CHARA_HAS_ABILITY, chara, ability)   -- (handle, ability) -> ok, has
  return ok == true and has == true
end

local function read_open_parameters()
  dock_type = take_parameter(OPEN_KEY.DOCK_TYPE) or dock_type
  dock_number = take_parameter(OPEN_KEY.DOCK_NUMBER) or dock_number
  formation = take_parameter(OPEN_KEY.FORMATION) or formation
  local equip_player = take_parameter(OPEN_KEY.PLAYER)
  local board_player = take_parameter(OPEN_KEY.BOARD_PLAYER)
  if equip_player ~= nil then
    chara = equip_player
    member_list = take_parameter(OPEN_KEY.MEMBER_LIST) == true
    main_menu = take_parameter(OPEN_KEY.MAIN_MENU) == true
    card_type = take_parameter(OPEN_KEY.CARD_TYPE) or 0
    guide_on_parent = take_parameter(OPEN_KEY.GUIDE_ON_PARENT) == true
    rpg_params = take_parameter(OPEN_KEY.RPG_PARAMS) == true
  else
    -- The retail board's openers name the player and the dock only: the screen walks that dock's members.
    chara = board_player or 0
    member_list = true
    main_menu = MAIN_MENU.IsEnableUseMainMenu() == true
    card_type = 0
    rpg_params = main_menu
  end
  member_index = take_parameter(OPEN_KEY.MEMBER_INDEX) or member_index
  -- the training's openers (VictoryRoadDeluxe.training_keys) open the board straight in its training mode
  Board.open_in_training = take_parameter(VictoryRoadDeluxe.training_keys.TRAINING) == true
end

--- Writes `title` on the header of the running top menu the board found at OnInit (skill_board_layout.toml [header]),
--- or the board's own title when `title` is nil (the role picker titles the header while it shows, then gives it back).
function Board.header_title(title)
  local header = Board.header
  if header ~= nil then
    funcLuaCommand(VRFW.commands.CROSS_CALL, header.top, header.text_call, header.type, title or header.title)
  end
end

function OnInit()
  MAIN_MENU.SetupCharaSlotExpansion()
  read_open_parameters()
  parent_menu = MENU_DEF.GetParentMenuID()
  -- The title goes on the running top menu's header as a text-only swap, and the header's team dock icon is hidden
  -- while the board shows (skill_board_layout.toml [header]); OnBack shows the icon again.
  local header = @HEADER@
  for _, top in ipairs(header.top_menus) do
    if VRFW.host.menu_command(@crc:CMND_IS_RUNNING_MENU_OBJECT@, top) then
      Board.header = {top = top, text_call = header.text_call, type = header.type, icon_call = header.icon_call,
        title = VRFW.host.text(header.title)}
      Board.header_title(nil)
      funcLuaCommand(VRFW.commands.CROSS_CALL, top, header.icon_call, false)
      break
    end
  end
  if member_list then
    if dock_type == 2 then
      create_member_table(funcLuaCommand(347870658, 2337854133) and 7 or 6)
    else
      create_member_table(20)
    end
    member_count = #members
  else
    create_member_table(11)
    member_count = 1
  end
  if chara == 0 then
    chara = members[member_index + 1] or members[1] or 0
  end
  Board.init()
end

function OnSetupLayer(a1, a2)
  if Board.setup_layer(a1, a2) then
    return
  end
  if a1 == L_STATUS then
    for _, locator in ipairs({@crc:_pos_page01@, @crc:_pos_page02@, @crc:_pos_page03@,
        @crc:_pos_page04@, @crc:_page01_off@, @crc:_page02_off@, @crc:_page03_off@,
        @crc:_page04_off@, @crc:_pos_arrow01_r@, @crc:_pos_arrow01_l@,
        @crc:_pos_page01_rpg@, @crc:_pos_page02_rpg@}) do
      funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, a1, locator, false, a2)
    end
    -- the retail page titles (the «Equipamiento» label and its bar marker) never show on this screen
    for _, mesh in ipairs((@STATUS_HIDDEN@).hidden_meshes) do
      funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, a1, mesh, false, a2)
    end
    -- the grey page base never shows: the board's rows and detail windows stand on the equipment base
    funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, a1, @crc:_sixth_base01@, false, a2)
    if main_menu then
      funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, a1, @crc:_pos_equip01@, false, a2)
      for _, attach in ipairs(Board.STATUS_RADAR_ATTACHES.plain) do
        funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, a1, a2, attach, false)
      end
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, a1, a2, @crc:equip01@, false)
    else
      funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, a1, @crc:_pos_equip01_rpg@, false, a2)
      for _, attach in ipairs(Board.STATUS_RADAR_ATTACHES.rpg) do
        funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, a1, a2, attach, false)
      end
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, a1, a2, @crc:equip01_rpg@, false)
    end
  elseif a1 == L_CARD_LARGE or a1 == L_CARD_SMALL then
    if a1 == L_CARD_LARGE then
      Board.card_set_up()
    else
      -- the small card never shows, as in retail; hidden in its own setup, since the base's may run before it
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2, false)
    end
    if card_type == 0 and a1 == L_CARD_SMALL or card_type == 1 and a1 == L_CARD_LARGE then
      return
    end
    card_layer = a1
    name_chara_card(a1, a2)
    if dock_type ~= 2 then
      position = position_of(chara)
      member_index = member_index_of(chara)
      sort_index = sort_of_index(member_index)
    else
      sort_index = member_index
    end
    is_director = IsDirectorInTeamDock(dock_number, dock_type, chara)
    is_staff_place = position >= 16 and position <= 18
    update_chara_card()
    funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, a1, a2, @crc:Focus@, 2, @crc:button@)
    if card_type == 1 then
      funcLuaMenuCommand(@crc:CMND_SET_DRAW_PRIORITY@, a1, a2, 652, true)
    end
  elseif a1 == L_BASE then
    funcLuaMenuCommand(@crc:CMND_SET_DRAW_PRIORITY@, a1, a2, 450, true)
    -- the retail equipment screen's «Equipamiento» title row never shows on this screen
    for _, mesh in ipairs((@BASE_HIDDEN@).hidden_meshes) do
      funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, a1, mesh, false, a2)
    end
    local hidden = main_menu and {@crc:equip01@, @crc:equip02@, @crc:equip03@, @crc:equip04@, @crc:equip05@}
      or {@crc:equip01_rpg@, @crc:equip02_rpg@, @crc:equip03_rpg@, @crc:equip04_rpg@, @crc:equip05_rpg@, @crc:equip06_rpg@, 482121444}
    for _, attach in ipairs(hidden) do
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, a1, a2, attach, false)
    end
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, a1, a2, @crc:chara02@, false)
    -- the plates and badge slots hung on the rows are open before the list makes its rows, so each row paints its
    -- plate in its own open (Board.open_row_layers)
    Board.open_row_layers()
    funcLuaMenuCommand(VRFW.commands.FOCUS_COUNT, L_ROW, Board.ROWS)
    if member_count > 1 then
      funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, a1, @crc:_arrow01_l01@, true, a2)
      funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, a1, @crc:_arrow01_r01@, true, a2)
      funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, a1, @crc:_text_btn01_l@, VRFW.host.text(GAME.TEXT_PREVIOUS_KEY), a2)
      funcLuaMenuCommand(VRFW.commands.TEXT_STYLE, a1, a2, @crc:_text_btn01_l@, @crc:fs_38_cc_2d0_btn@)
      funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, a1, @crc:_text_btn01_r@, VRFW.host.text(GAME.TEXT_NEXT_KEY), a2)
      funcLuaMenuCommand(VRFW.commands.TEXT_STYLE, a1, a2, @crc:_text_btn01_r@, @crc:fs_38_cc_2d0_btn@)
    end
    if guide_on_parent then
      Board.guide()
      funcLuaMenuCommand(GAME.GUIDE_OPTION, parent_menu, @crc:mainmenu01_06_base_button_guide@, false)
    end
  elseif a1 == L_PLATE_HEADER then
    funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, a1, main_menu and @crc:_param_plate01@ or @crc:_param_plate02@, false, a2)
    swap_plate_texture(chara)
    funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, a1, a2, @crc:offset@, 0, @crc:param@)
    if rpg_params then
      funcLuaMenuCommand(@crc:CMND_OPEN_LAYER_ARRAY@, L_RPG_PARAMS)
    end
  elseif a1 == L_SEASONAL then
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2, GetCharaIsSeasonal(chara))
  end
end

function OnOpenLayer(a1, a2)
  if Board.open_layer(a1, a2) then
    return
  end
  if a1 == L_BTN then
    funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, a1, a2, @crc:Focus@, 2, @crc:button@)
  elseif a1 == L_CHARA_STATUS then
    update_chara_status()
    swap_plate_texture(chara)
  elseif a1 == L_RPG_PARAMS then
    if a2 == 0 then
      MENU_DEF.UpdateRpgAttackDefenseParam(member_index, 0, a2)
    end
  elseif a1 == L_STATUS then
    waitTrue(function()
      return funcLuaMenuCommand(VRFW.commands.RESOURCES_BUILT, a1, a2)
    end)
    setup_chara_model(a1, a2)
  elseif a1 == L_SHADOW then
    setup_chara_shadow(a1, a2)
  end
end

function OnChangeFocus(a1, a2)
  if not funcLuaMenuCommand(@crc:CMND_IS_CTRL_FOCUS_ACTIVE@, a1) then
    return
  end
  focus_layer = a1
  if a1 == L_ROW or a1 == L_BTN then
    Board.show_focus()
  else
    Board.focus_other(a1)
    -- the page card follows every focus change (Board.show_focus runs it for the rows and the button)
    Board.page_card()
  end
end

function OnFocusLayerShift(a1, a2, a3, a4)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, a1, a2, @crc:cursor@, false)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, a3, a4, @crc:cursor@, true)
end

function OnChangeLayerGroup(a1)
  if a1 == Board.MENU then
    Board.show_focus()
    funcLuaMenuCommand(@crc:CMND_OPEN_LAYER@, L_SHADOW, 0)
    if Board.open_in_training then
      Board.open_in_training = false
      Board.run(Board.training_open)
    end
  end
end

function OnDecideFocus(a1, a2)
  Board.decide(a1, a2)
end

function OnBack(a1)
  Board.closing = true
  VRFW.shout.release()
  if Board.header ~= nil then
    funcLuaCommand(VRFW.commands.CROSS_CALL, Board.header.top, Board.header.icon_call, true)
    Board.header = nil
  end
  if member_list then
    VRFW.param.replace(OPEN_KEY.MEMBER_INDEX, member_index)
  end
end

function OnMouseMove(a1, a2)
  Board.mouse_over(a1, a2)
  if a1 == L_BTN then
    if not button_hover then
      button_hover = true
      funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0005@)
      funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, a1, a2, @crc:Focus@, 0, @crc:button@)
    end
  elseif button_hover then
    button_hover = false
    funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, L_BTN, 0, @crc:Focus@, 2, @crc:button@)
  end
end

--- Whether L1 / R1 have another member of the dock to show.
function Board.members_walkable()
  return member_count > 1
end

--- Steps `sort_index` by `step` (-1 the previous member, 1 the next) to the next filled member and shows him.
function Board.next_member(step)
  if member_count <= 1 then
    return
  end
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0004@)
  funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, L_BASE, 0, step < 0 and @crc:Active_l@ or @crc:Active_r@, 0, @crc:arrow@)
  repeat
    sort_index = (sort_index + step) % member_count
    member_index = index_of_sort(sort_index)
  until members[member_index + 1] ~= 0
  change_chara(member_index)
end

function OnFunction(a1, a2)
  if a1 == KEY_PREVIOUS_PLAYER or a1 == KEY_NEXT_PLAYER then
    if not Board.busy() then
      Board.next_member(a1 == KEY_PREVIOUS_PLAYER and -1 or 1)
    end
  else
    Board.on_function(a1, a2)
  end
end

function Step()
  Board.step()
end

function update_chara_card()
  local director = has_ability(ABILITY_DIRECTOR)
  local coordinator = has_ability(ABILITY_COORDINATOR)
  on_field = false
  if dock_type ~= 2 then
    on_field = position <= (dock_type == 1 and 4 or 10)
  end
  if director then
    position_kind = 19
  elseif on_field then
    local ok, kind = funcLuaCommand(@crc:CMND_GET_SOCCER_FORMATION_INFO@, 6, formation, position)
    if ok then
      position_kind = kind
    end
  else
    position_kind = ConvertPosTypeToScPosType(GetSoccerCharaCalcParamBestPositionTypeByStHdl(chara))
  end
  local captain = false
  if card_type == 0 then
    captain = IsCaptain(dock_number, dock_type, chara) or funcLuaCommand(GAME.CARD_IS_CAPTAIN, funcLuaCommand(VRFW.commands.CHARA_STATUS, chara, 4))
  end
  local title = GetCharaTitleAttr(dock_number, dock_type, chara)
  funcLuaMenuCommand(VRFW.commands.FILL_PLAYER_CARD_BY_STATUS, card_layer, 0, chara, true, director, position_kind, 0, 0, captain,
    card_type == 1, 0, 0, false, on_field, title, false, false, coordinator, false, false, 1, false,
    not director and not coordinator, dock_number)
  funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, card_layer, @crc:_pos_leader01@, is_director, 0)
  funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, card_layer, @crc:_pos_leader02@, is_director, 0)
  if dock_type == 2 then
    funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, card_layer, @crc:_icon_chr_position_dmy_l01@, false, 0)
  end
  if card_type == 0 then
    for _, mesh in ipairs({@crc:_icon_card01@, @crc:_icon_card02@, @crc:_icon_lock01@}) do
      funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, card_layer, mesh, false, 0)
    end
  else
    funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, card_layer, @crc:_icon_personality_s_dmy01@, false, 0)
    funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, card_layer, @crc:_icon_chr_grayout01@, false, 0)
    local at_cap = funcLuaCommand(VRFW.commands.CHARA_STATUS, chara, 0) >= funcLuaCommand(@crc:CMND_GET_LV_MAX@)
    funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, card_layer, @crc:_icon_lock_lv01@, at_cap)
  end
end

function update_chara_status()
  local director = has_ability(ABILITY_DIRECTOR)
  local coordinator = has_ability(ABILITY_COORDINATOR)
  if card_type == 1 then
    UpdateCharaStatusPlateInfoByCharaStHdlUseAttributeBg(L_CHARA_STATUS, 0, chara, 0, -1, 3, nil, nil, nil, true, false, nil,
      director, nil, nil, nil, nil, coordinator)
    return
  end
  local icon = 0
  if position_kind ~= -1 then
    if on_field then
      local ok, kind = funcLuaCommand(@crc:CMND_GET_SOCCER_FORMATION_INFO@, 5, formation, position)
      if ok then
        icon = GetSoccerCharaPositionIconByPosIconType(kind)
      end
    else
      icon = GetSoccerCharaBestPositionIconByPosType(GetSoccerCharaCalcParamBestPositionTypeByStHdl(chara))
    end
  end
  local emblem = 0
  local ok, team = funcLuaCommand(@crc:CMND_GET_TEAM_SET_INFO@, dock_number, dock_type, 7)
  if ok then
    emblem = funcLuaMenuCommand(GAME.TEAM_EMBLEM, team)
  end
  local slot = -1
  if dock_type ~= 2 then
    local found
    found, slot = funcLuaCommand(VRFW.commands.TEAM_SET_MEMBER, dock_number, dock_type, member_index, 2)
    slot = found and slot or 0
  end
  local captain = IsCaptain(dock_number, dock_type, chara) or funcLuaCommand(GAME.CARD_IS_CAPTAIN, funcLuaCommand(VRFW.commands.CHARA_STATUS, chara, 4))
  UpdateCharaStatusPlateInfoByCharaStHdl(L_CHARA_STATUS, 0, chara, emblem, slot, dock_type == 2 and 3 or 0, icon, false, nil,
    nil, nil, nil, nil, director, nil, nil, nil, nil, coordinator, nil, nil, nil, nil, nil, nil, nil, captain,
    GetCharaTitleAttr(dock_number, dock_type, chara), dock_number)
end

function change_chara(index)
  chara = members[index + 1]
  position = position_of_index(index)
  is_director = IsDirectorInTeamDock(dock_number, dock_type, chara)
  is_staff_place = position >= 16 and position <= 18
  Board.player_changed()
  update_chara_card()
  update_chara_status()
  Board.show_focus()
  setup_chara_model(L_STATUS, 0)
  swap_plate_texture(chara)
end

function name_chara_card(a1, a2)
  MENU_DEF.NameSettingBegin(a1, a2)
  for _, pair in ipairs({
    {"text_charaname", "_text_chr01"}, {"locator_base_pos_L", "_pos_base01"}, {"locator_base_pos_S", "_pos_base02"},
    {"numprim_level_L", "num_chr_l01"}, {"numprim_level_S", "num_chr_s01"}, {"numprim_level_gray_L", "num_chr_l01_gray"},
    {"numprim_level_gray_S", "num_chr_s01_gray"}, {"numprim_level_basara_L", "num_chr_l01_basara"},
    {"numprim_level_basara_S", "num_chr_s01_basara"}, {"rate_anim_exp", "exp_gauge01"}, {"rate_group_exp", "bar"},
    {"locator_gp_gauge_L", "_pos_gauge_gp_l01"}, {"locator_gp_gauge_S", "_pos_gauge_gp_s01"}, {"rate_anim_gp", "gp_gauge01"},
    {"rate_group_gp", "bar"}, {"locator_kp_gauge_L", "_pos_gauge_kp_l01"}, {"locator_kp_gauge_S", "_pos_gauge_kp_s01"},
    {"rate_anim_kp", "kp_gauge01"}, {"rate_group_kp", "bar"}, {"tex_chara_face_L", "icon_chr_dmy_l01"},
    {"tex_chara_face_S", "icon_chr_dmy_s01"}, {"mesh_chara_face_L", "_icon_chr_dmy_l01"}, {"mesh_chara_face_S", "_icon_chr_dmy_s01"},
    {"mesh_icon_element_L", "_icon_chr_type_dmy_l01"}, {"mesh_icon_element_S", "_icon_chr_type_dmy_s01"},
    {"mesh_base_element_L", "_icon_base_l01"}, {"mesh_base_element_S", "_icon_base_s01"},
    {"tex_element_L", "icon_chr_type_dmy_l01"}, {"tex_element_S", "icon_chr_type_dmy_s01"},
    {"tex_file_element", "#/menu/200_icon/15_icon_common/icon_common.g4tx"},
    {"tex_base_element_L", "icon_chr_base01_type_l01"}, {"tex_base_element_S", "icon_chr_base01_type_s01"},
    {"tex_base_file_element", "#/menu/102_team/team00/team00_02/<LG>/team00_02.g4tx"},
    {"tex_face_color_element_L", "icon_chr_color01_type_l01"}, {"tex_face_color_element_S", "icon_chr_color01_type_s01"},
    {"tex_file_face_color_element", "#/menu/102_team/team00/team00_02/<LG>/team00_02.g4tx"},
    {"mesh_icon_position_L", "_icon_chr_position_dmy_l01"}, {"mesh_icon_position_S", "_icon_chr_position_dmy_s01"},
    {"tex_position_L", "icon_chr_position_dmy_l01"}, {"tex_position_S", "icon_chr_position_dmy_s01"},
    {"tex_file_position", VRFW.atlases.POSITION_ICONS},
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
    {"tex_file_ai_role", "#/menu/200_icon/15_icon_common/<LG>/icon_common.g4tx"}, {"pos_leader_L", "_pos_leader01"},
    {"pos_leader_S", "_pos_leader02"}, {"pos_gauge_exp_L", "_pos_gauge_exp_l01"}, {"pos_gauge_exp_S", "_pos_gauge_exp_s01"},
    {"hidden_exp_gauge", "true"}, {"material_rarity_color", "rarity_color"},
  }) do
    MENU_DEF.AddName(pair[1], pair[2])
  end
  MENU_DEF.NameSettingEnd()
end

function setup_chara_model(a1, a2)
  local card = funcLuaCommand(VRFW.commands.CHARA_STATUS, chara, 4)
  local model = funcLuaCommand(VRFW.commands.PARAM_TO_CHARA, card)
  funcLuaMenuCommand(VRFW.commands.SET_MODEL_CHARA, a1, a2, model)
  local director = has_ability(ABILITY_DIRECTOR)
  local coordinator = has_ability(ABILITY_COORDINATOR)
  local in_formation = formation ~= 0
  local keeper = false
  if not director and funcLuaCommand(GAME.POSITION_KIND_IS, position_kind, 16) == true then
    keeper = true
  end
  if not in_formation and funcLuaCommand(GAME.POSITION_KIND_IS, funcLuaCommand(GAME.POSITION_KIND_OF, chara), 16) == true then
    keeper = true
  end
  local _, captain = funcLuaCommand(@crc:CMND_GET_TEAM_SET_INFO@, dock_number, dock_type, 8, chara)
  local pose = 0
  if director then
    pose = 16
  elseif coordinator then
    pose = 32
  elseif keeper and on_field then
    pose = captain and 10 or 2
  elseif captain then
    pose = 8
  end
  local uniform, slot = 0, 0
  if in_formation then
    local _, team_uniform = funcLuaCommand(@crc:CMND_GET_TEAM_SET_INFO@, dock_number, dock_type, 7)
    local _, formation_slot = funcLuaCommand(VRFW.commands.TEAM_SET_MEMBER, dock_number, dock_type, member_index, 2)
    uniform, slot = team_uniform or 0, formation_slot or 0
    if director or coordinator then
      local ok, own = funcLuaCommand(GAME.STAFF_COSTUME, model, pose, uniform)
      if ok == true and own ~= 0 then
        uniform = 0
      end
    end
  end
  local shoe_model = 0
  shoes = GetEquipShoesID(chara)
  if shoes ~= 0 then
    local ok, id = funcLuaCommand(GAME.UNIFORM_OF_ITEM, shoes)
    shoe_model = ok and id or 0
  end
  if main_menu then
    costume = GetEquipCostumeID(chara)
    if costume ~= 0 then
      local ok, id = funcLuaCommand(GAME.UNIFORM_OF_ITEM, costume)
      if ok and id ~= 0 then
        uniform = id
      end
    end
  end
  if funcLuaCommand(GAME.HIDES_SHOES, chara) then
    shoe_model = 0
  end
  -- his worn outfit, else his switched-on card look, wins over the kit (coaches and managers keep theirs)
  uniform = VRFW.worn_look(chara, uniform, pose)
  funcLuaMenuCommand(VRFW.commands.MODEL_KIT, a1, a2, uniform, slot, pose, 0, shoe_model)
  funcLuaMenuCommand(GAME.SET_CAPTURE_CAMERA, a1, a2, 0, GAME.MODEL_CAMERA)
  if main_menu then
    funcLuaMenuCommand(@crc:CMND_CHARA_MODEL_CHANGE@, a1, a2, 0, 9, 0, L_STATUS)
  else
    funcLuaMenuCommand(@crc:CMND_CHARA_MODEL_CHANGE@, a1, a2)
  end
  funcLuaMenuCommand(@crc:CMND_OPEN_LAYER@, L_SHADOW, 0)
  funcLuaMenuCommand(@crc:CMND_UPDATE_CHARA_MODEL_POSE@, a1, a2, GAME.MODEL_POSE)
  funcLuaMenuCommand(@crc:CMND_SET_CHARA_MODEL_SHADOW@, a1, a2, L_SHADOW)
end

function setup_chara_shadow(a1, a2)
  local model = funcLuaMenuCommand(VRFW.commands.MODEL_HANDLE, L_STATUS, a2, a2)
  local found, x, y, z = funcLuaCommand(@crc:CMND_GET_SCN_CHARA_POS@, model)
  if not found then
    return
  end
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, a1, x, y, z, a2)
  local scaled, scale = funcLuaMenuCommand(GAME.SHADOW_SCALE, 0)
  if scaled then
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, a1, scale, scale, scale, a2)
  end
  funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, a1, a2, @crc:Open@, 0, @crc:button@)
end

function create_member_table(count)
  local hide_avatar = funcLuaCommand(@crc:CMND_GET_GLOBAL_BIT_FLAG@, GAME.HIDE_AVATAR_FLAG)
  local avatar = funcLuaCommand(GAME.AVATAR_HANDLE, 0)
  for i = 0, count - 1 do
    local found, handle = funcLuaCommand(VRFW.commands.TEAM_SET_MEMBER, dock_number, dock_type, i, 0)
    if not found or hide_avatar and handle == avatar then
      handle = 0
    end
    members[#members + 1] = handle
    local placed, place = funcLuaCommand(VRFW.commands.TEAM_SET_MEMBER, dock_number, dock_type, i, 1)
    member_positions[#member_positions + 1] = placed and place or -1
  end
  if dock_type ~= 2 then
    for _, place in ipairs(PLACE_ORDER) do
      for i, member_place in ipairs(member_positions) do
        if member_place == place then
          sort_order[#sort_order + 1] = i - 1
          break
        end
      end
    end
  end
end

function member_index_of(handle)
  for i, h in ipairs(members) do
    if h == handle then
      return i - 1
    end
  end
  return -1
end

function position_of(handle)
  for i, h in ipairs(members) do
    if h == handle then
      return member_positions[i]
    end
  end
  return -1
end

function position_of_index(index)
  return member_positions[index + 1] or -1
end

function index_of_sort(index)
  if #sort_order <= 0 then
    return index
  end
  return sort_order[index + 1]
end

function sort_of_index(index)
  for i = 0, member_count - 1 do
    if sort_order[i + 1] == index then
      return i
    end
  end
  return 0
end

-- The personal plate behind the header in the look the player wears: the retail fill (LUA_PERSONAL_PLATE_INC), which
-- VRFW.card_style draws in his card skin's look. Until 2026-12-07 a copy of it here asked his saved rarity, so the
-- worn look's plate never showed on the board (owner report).
function swap_plate_texture(handle)
  SwapPersonalPlateTexture(handle, L_PLATE_HEADER, 0)
end

@PART_DETAIL@

@PART_BOARD@

@PART_HOST@

@PART_SPIRIT@

@PART_MIXIMAX_SCENE@

@PART_SPIRIT_ROW@

@SPIRIT_CARD@

@PART_SPIRIT_PANEL@

@PART_SET_LIST@

@PART_PLAYER_SETS@

@PART_SET_PREVIEW@

@PART_ROLE_MEDAL@

@PART_KEY_HINTS@

@PART_CARD_SKIN_BUTTON@

@PART_TRAINING_MODE@
