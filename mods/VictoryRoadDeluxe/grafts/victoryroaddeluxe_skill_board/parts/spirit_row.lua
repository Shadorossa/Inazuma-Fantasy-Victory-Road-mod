-- The Spirit / Mix row of victoryroaddeluxe_skill_board_menu as two pieces side by side, ported from CharacterReforged's
-- two Hiper slots: the Spirit half on the row's own plate tinted purple, the Mix half on the row's spare title set
-- tinted orange (Features/SkillBoard/Images/skill_board_half_plates.toml), each with its portrait (the Spirit's aura face, the Mix partner's
-- face) and its name, and the focus frame on the selected half. A half the player has not reached yet shows the learn
-- list move it gets later, its name greyed and the move rows' padlock with the learn level over its portrait. Left /
-- Right (the board's keys), the pointer's hover and a click on a plate select the half; leaving the row selects the
-- Spirit half again. A half names its aura as the game's command plates do (a keshin's «Lancelot»; a Mix-Max by its
-- partner's nickname); an empty half shows its kind's aura type icon alone.
local SPIRIT_ROW = {
  ANCHOR = {"left", 0.2},   -- the row layer's align and scale (the retail list row's)
  -- The row's nodes (the retail list row soccer11_08_equip_list_item).
  BASE1 = ROW_NODE.BASE, BASE2 = @crc:_title_list_base01@,
  POS1 = @crc:_pos_list01@, POS2 = @crc:_pos_list02@,
  FOCUS1 = @crc:_item_list_focus01@, FOCUS2 = @crc:_item_list_focus02@,
  TEXT1 = ROW_NODE.TEXT, TEXT2 = @crc:_text_item02@,
  ICON1 = ROW_NODE.ICON, ICON2 = @crc:_icon_title01@,
  TOUCH = @crc:_touch_list01@,
  -- The sprite slots the meshes draw and the texture slots of the icon quads.
  SLOT1 = @crc:item_list_base01@, SLOT2 = @crc:title_list_base01@,
  FOCUS_SPRITE = @crc:item_list_focus01@ --[[the plain frame]], FOCUS2_SLOT = @crc:item_list_focus02@,
  ICON_SLOT1 = @crc:icon_item_dmy01@, ICON_SLOT2 = @crc:icon_title01@,
  ROW_ATLAS = "#/menu/00_soccer/soccer11/soccer11_08/<LG>/soccer11_08.g4tx",   -- hashed where it is drawn
  -- The half plates (Features/SkillBoard/Images/skill_board_half_plates.toml, loaded by the menu's resources).
  PLATE_ATLAS = "#/menu/00_soccer/soccer11/victoryroaddeluxe_skill_board_halves/victoryroaddeluxe_skill_board_halves.g4tx",   -- hashed where it is drawn
  PLATE_SPIRIT = @crc:victoryroaddeluxe_half_plate_spirit@,
  PLATE_MIX = @crc:victoryroaddeluxe_half_plate_mix@,
  -- white, outlined, squeezed to its box
  TEXT_STYLE = @crc:fs_32_w_lc_2d2_001_nr_sclw@,
  -- Geometry in row units (CharacterReforged's): plates span -283..-1 and 5..287, 80 tall at y 36.
  PLATE_SIZE = {568, 80}, HALF_WIDTH = 282, SECOND_SHIFT = 288, PLATE_X = -283, PLATE_Y = 36,
  FOCUS_SIZE = {572, 88}, FOCUS_HALF_WIDTH = 286, FOCUS_X = -286,
  TEXT_SHIFT1 = 57, TEXT_SHIFT2 = 38, TEXT_WIDTH = 188, TEXT_HEIGHT = 54, NAME_UNITS = 14,
  FACE_SIZE = 54, FACE_Y = 27, SPIRIT_FACE_X = -7, MIX_FACE_X = -26,
  TOUCH_SPLIT = {570, 80, -283, 36},
  -- The pointer: a half's x span and the row's y span (row units, y up from the instance's origin).
  HIT_X = {{-283, -1}, {5, 287}}, HIT_Y = {-44, 36},
  POINTER_CLICKS = {@crc:CMD_VRFW_MOUSE_LEFT@, @crc:CMD_ENTER_CLICK@},
  -- The retail aura windows' portrait art by aura type (SwapLayerFaceIconTex), the Mix-Max art only for a character
  -- that has it.
  AURA_ART = {[0] = 8, 8, 12, 14},
  MIXIMAX_ART = 12,
  SKILL_CHARA = 17, SKILL_AURA_TYPE = 13,
  -- The aura names as retail UpdateSkillCmdSkillName writes them: a Mix-Max's name takes its character's nickname
  -- (CMND_GET_CHARA_INFO field 10), a soul's its character's name (field 0), through the name's own tag.
  CHARA_INFO = @crc:CMND_GET_CHARA_INFO@, NICKNAME_FIELD = 10, NAME_FIELD = 0,
  TEXT_CONVERT = @crc:CMND_TEXT_CONVERT@, AURA_NAME_TAG = @crc:CHARA_NAME@,
  -- An empty half: the aura type icon of its kind (VictoryRoadDeluxe.spirit_card.TYPE_ICON: 0 keshin, 2 Mix-Max) on its
  -- icon quad, from the common icon atlas the menu loads with its resources.
  EMPTY_ICON = {[0] = 0, [1] = 2},
  -- The slot kinds each half takes (CMND_VICTORYROADDELUXE_SLOT_OF's answer; the Spirit page's own table).
  SLOT_KINDS = @SPIRIT_SLOT_KINDS@,
  faces = {},                  -- texture slot -> the portrait drawn on it
  lock_need = {[0] = 0, [1] = 0},         -- half -> the learn level its padlock shows (0 = none)
}

local function row_node_position(node, axis, value)
  funcLuaMenuCommand(VRFW.commands.NODE_POSITION, L_ROW, 0, node, axis, value)
end

local function row_node_size(node, width, height)
  funcLuaMenuCommand(VRFW.commands.NODE_SIZE, L_ROW, 0, node, width, height)
end

local function row_mesh(mesh, on)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L_ROW, mesh, on, 0)
end

local function kind_set(kinds)
  local set = {}
  for _, kind in ipairs(kinds) do
    set[kind] = true
  end
  return set
end
local SPIRIT_KINDS, MIX_KINDS = kind_set(SPIRIT_ROW.SLOT_KINDS.spirit), kind_set(SPIRIT_ROW.SLOT_KINDS.mix)

-- The first move of card `card`'s learn list of a slot kind in `kinds` whose learn level is above `level`, and that
-- level; 0, 0 when none.
local function locked_learn_entry(card, level, kinds)
  local answered, moves, levels = VRFW.host.command(@crc:CMND_VRFW_CHARACTER_LEARNSET@, card)
  if answered ~= true or type(moves) ~= "table" or type(levels) ~= "table" then
    return 0, 0
  end
  for k = 1, #moves do
    local move = VRFW.ids.unsigned(moves[k] or 0)
    local need = tonumber(levels[k]) or 0
    if move ~= 0 and need > 1 and level < need and kinds[VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_SLOT_OF@, move)] then
      return move, need
    end
  end
  return 0, 0
end

--- The Spirit / Mix row of card `card` (player level `level`, Spirit `spirit` and Mix `mix` on his board): each half's
--- move and the learn level it still needs. An empty half shows the learn list move it gets at a level not reached;
--- below the level the framework's extra slot rule opens the row at (learn_lock), both halves need that level.
function Board.spirit_row_halves(card, level, spirit, mix)
  local halves = {spirit = spirit, spirit_need = 0, mix = mix, mix_need = 0}
  if halves.spirit == 0 then
    halves.spirit, halves.spirit_need = locked_learn_entry(card, level, SPIRIT_KINDS)
  end
  if halves.mix == 0 then
    halves.mix, halves.mix_need = locked_learn_entry(card, level, MIX_KINDS)
  end
  local param = funcLuaCommand(VRFW.commands.CHARA_STATUS, card, Board.HALF_LOCK.card_field)
  local row_need = tonumber((VRFW.host.command(@crc:CMND_VRFW_EXTRA_SLOT_LEARN_NEED@, card, tonumber(param) or 0))) or 0
  if row_need > 0 then
    halves.spirit_need, halves.mix_need = math.max(halves.spirit_need, row_need), math.max(halves.mix_need, row_need)
  end
  return halves
end

-- Shows half `half`'s padlock with learn level `need` inside (0: none): a row plate drawn as its lock alone, on
-- instance 0 of the move plates (the Spirit half) or of the Mix half's own layer, over the half's portrait.
local function half_lock(half, need)
  local R = SPIRIT_ROW
  local layer = half == 1 and Board.MIX_LOCK_LAYER or L_PLATE
  R.lock_need[half] = need
  if need <= 0 or not funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, layer) then
    Board.want_plate(layer, 0, false)
    return
  end
  -- The instance is open since the screen's base set up (Board.open_row_layers); the padlock is a paint of it
  -- (VRFW.paint through the move plate's lock_badge), drawn now when it is set up, else at its setup, and again after
  -- every later setup. Until 2026-11-24 a Step read the layer's loading flag every frame to draw it again.
  local badge = Board.HALF_LOCK.badge
  local drawn = VRFW.ui_plates.move_plate.lock_badge(layer, 0, need, badge[1] + half * R.SECOND_SHIFT, badge[2])
  Board.want_plate(layer, 0, drawn == true)
end

-- The shown player's own face on icon quad (mesh, slot): a half whose portrait can not be drawn shows him instead.
local function owner_face(mesh, slot)
  local character = funcLuaCommand(VRFW.commands.CHARA_STATUS, chara, 1) or 0
  if character == 0 then
    return false
  end
  local param = funcLuaCommand(VRFW.commands.CHARA_STATUS, chara, Board.HALF_LOCK.card_field) or 0
  local keeper_ok, keeper = pcall(MENU_DEF.IsKeeper, param)
  return VRFW.face_icon.face(L_ROW, 0, {handle = chara, kind = 255, chara = character}, mesh, slot,
    {kit = 0, keeper = keeper_ok and keeper == true})
end

-- The aura portrait of `move` on icon quad (mesh, slot) by the retail aura windows' rule.
local function aura_portrait(mesh, slot, move)
  local R = SPIRIT_ROW
  local ok, character = funcLuaCommand(@crc:CMND_GET_SOCCER_SKILL_INFO@, move, R.SKILL_CHARA)
  if not ok or type(character) ~= "number" or character == 0 then
    return false
  end
  local _, aura_type = funcLuaCommand(@crc:CMND_GET_SOCCER_SKILL_INFO@, move, R.SKILL_AURA_TYPE)
  local art = R.AURA_ART[aura_type]
  if art == R.MIXIMAX_ART and funcLuaMenuCommand(VRFW.commands.HAS_MIX_ART, character) ~= true then
    art = nil
  end
  return VRFW.face_icon.face(L_ROW, 0, character, mesh, slot, art ~= nil and {art = art} or nil)
end

-- Draws portrait `draw(mesh, slot)` on a half's icon quad at x `x`; `key` names it so the same portrait is not loaded
-- again; no `draw`: the quad hidden.
local function half_face(mesh, slot, x, draw, key)
  local R = SPIRIT_ROW
  row_node_position(mesh, 0, x)
  row_node_position(mesh, 1, R.FACE_Y)
  row_node_size(mesh, R.FACE_SIZE, R.FACE_SIZE)
  if draw ~= nil and R.faces[slot] == key then
    -- a row refresh hid the quad: the same portrait shows again once its texture has loaded
    if not VRFW.face_icon.loading(L_ROW, 0, mesh) then
      row_mesh(mesh, true)
    end
    return
  end
  R.faces[slot] = nil
  VRFW.face_icon.forget(L_ROW, 0, mesh)
  funcLuaMenuCommand(VRFW.commands.MODEL_SLOT_RESET, L_ROW, 0, slot)    -- the icon quad's face texture cleared
  if draw == nil then
    row_mesh(mesh, false)
    return
  end
  -- VRFW.face_icon keeps the quad hidden while the texture loads, so the cleared slot's white fill never shows
  local ok, drawn = pcall(draw, mesh, slot)
  if not (ok and drawn) then
    VRFW.face_icon.forget(L_ROW, 0, mesh)
    ok, drawn = pcall(owner_face, mesh, slot)
  end
  if ok and drawn then
    R.faces[slot] = key
  else
    VRFW.face_icon.forget(L_ROW, 0, mesh)
    row_mesh(mesh, false)
  end
end

-- The aura type icon of half `half`'s kind on icon quad (mesh, slot): the mark of an empty half.
local function empty_icon(half, mesh, slot)
  local icon = VictoryRoadDeluxe.spirit_card.TYPE_ICON[SPIRIT_ROW.EMPTY_ICON[half]]
  if icon == nil then
    return false
  end
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_ROW, VRFW.crc32(VRFW.atlases.ICON_COMMON), icon, slot, 0, 0)
  row_mesh(mesh, true)
  return true
end

-- The short name of character `character`: his nickname, else his name; "" when he has neither.
local function short_name(character)
  if character == nil or character == 0 then
    return ""
  end
  local known, nickname = funcLuaCommand(SPIRIT_ROW.CHARA_INFO, character, SPIRIT_ROW.NICKNAME_FIELD)
  if known == true and type(nickname) == "string" and nickname ~= "" then
    return nickname
  end
  local name = funcLuaCommand(VRFW.commands.CHARA_NAME, character)
  return type(name) == "string" and name or ""
end

-- The name of aura move `move` as the game's command plates write it (retail UpdateSkillCmdSkillName): the move's
-- localized name, a Mix-Max's or a soul's with its character's nickname / name put in.
local function aura_name(move)
  local R = SPIRIT_ROW
  local name = VRFW.ui_plates.move_plate.name(move)
  local _, aura_type = funcLuaCommand(@crc:CMND_GET_SOCCER_SKILL_INFO@, move, R.SKILL_AURA_TYPE)
  local mixi = type(IsAuraSkillMixiMax) == "function" and IsAuraSkillMixiMax(aura_type) == true
  local soul = type(IsAuraSkillSoul) == "function" and IsAuraSkillSoul(aura_type) == true
  if not (mixi or soul) then
    return name
  end
  local inner = ""
  local _, character = funcLuaCommand(@crc:CMND_GET_SOCCER_SKILL_INFO@, move, R.SKILL_CHARA)
  if type(character) == "number" and character ~= 0 then
    local _, text = funcLuaCommand(R.CHARA_INFO, character, mixi and R.NICKNAME_FIELD or R.NAME_FIELD)
    inner = type(text) == "string" and text or ""
  end
  local converted = funcLuaCommand(R.TEXT_CONVERT, name, 0, R.AURA_NAME_TAG, inner)
  return type(converted) == "string" and converted or name
end

-- A half's name cut to the plate (greyed while the half waits for learn level `need`); an empty half: no text.
local function half_name(text, need)
  if text == nil or text == "" then
    return ""
  end
  local name = VRFW.text_fold.cut(text, SPIRIT_ROW.NAME_UNITS)
  if need > 0 then
    name = GREY .. name .. "[C]"
  end
  return name
end

local function set_touch(box)
  local R = SPIRIT_ROW
  row_node_size(R.TOUCH, box[1], box[2])
  row_node_position(R.TOUCH, 0, box[3])
  row_node_position(R.TOUCH, 1, box[4])
end

--- Draws row 0 as its Spirit half and Mix half (`halves`: Board.spirit_row_halves), `half` selected; answers true.
function Board.draw_spirit_halves(halves, half)
  local R = SPIRIT_ROW
  local spirit, mix = halves.spirit, halves.mix
  -- the Spirit half: the row's own set, moved left
  row_node_position(R.POS1, 0, -R.TEXT_SHIFT1)
  row_node_position(R.BASE1, 0, R.PLATE_X + R.TEXT_SHIFT1)
  row_node_position(R.FOCUS1, 0, R.FOCUS_X + R.TEXT_SHIFT1)
  row_mesh(R.BASE1, true)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_ROW, VRFW.crc32(R.PLATE_ATLAS), R.PLATE_SPIRIT, R.SLOT1, 0, 0)
  row_node_size(R.BASE1, R.HALF_WIDTH, R.PLATE_SIZE[2])
  row_node_size(R.FOCUS1, R.FOCUS_HALF_WIDTH, R.FOCUS_SIZE[2])
  row_mesh(R.FOCUS1, half == 0)
  funcLuaMenuCommand(VRFW.commands.TEXT_STYLE, L_ROW, 0, R.TEXT1, R.TEXT_STYLE)
  row_node_size(R.TEXT1, R.TEXT_WIDTH, R.TEXT_HEIGHT)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, L_ROW, R.TEXT1,
    half_name(spirit ~= 0 and aura_name(spirit) or "", halves.spirit_need), 0)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_ALPHA@, L_ROW, 0, R.TEXT1, 1)
  funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, L_ROW, R.TEXT1, true, 0)
  half_face(R.ICON1, R.ICON_SLOT1, R.SPIRIT_FACE_X, function(mesh, slot)
    if spirit == 0 then
      return empty_icon(0, mesh, slot)
    end
    return aura_portrait(mesh, slot, spirit)
  end, string.format("%08X:%08X", VRFW.ids.unsigned(chara), VRFW.ids.unsigned(spirit)))
  half_lock(0, halves.spirit_need)
  -- the Mix half: the row's spare title set, on the Spirit half's line and as tall, its plate orange
  local partner = mix ~= 0 and Board.spirit_mix_partner(mix) or nil
  funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L_ROW, R.POS2, true, 0)
  row_node_position(R.POS2, 0, R.SECOND_SHIFT - R.TEXT_SHIFT2)
  row_node_position(R.BASE2, 0, R.PLATE_X + R.TEXT_SHIFT2)
  row_node_position(R.FOCUS2, 0, R.FOCUS_X + R.TEXT_SHIFT2)
  row_mesh(R.BASE2, true)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_ROW, VRFW.crc32(R.PLATE_ATLAS), R.PLATE_MIX, R.SLOT2, 0, 0)
  row_node_size(R.BASE2, R.HALF_WIDTH, R.PLATE_SIZE[2])
  row_node_position(R.BASE2, 1, R.PLATE_Y)
  set_touch(R.TOUCH_SPLIT)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_ROW, VRFW.crc32(R.ROW_ATLAS), R.FOCUS_SPRITE, R.FOCUS2_SLOT, 0, 0)
  row_node_size(R.FOCUS2, R.FOCUS_HALF_WIDTH, R.FOCUS_SIZE[2])
  row_mesh(R.FOCUS2, half == 1)
  funcLuaMenuCommand(VRFW.commands.TEXT_STYLE, L_ROW, 0, R.TEXT2, R.TEXT_STYLE)
  row_node_size(R.TEXT2, R.TEXT_WIDTH, R.TEXT_HEIGHT)
  local mix_name = partner ~= nil and short_name(partner.character) or ""
  if mix_name == "" and mix ~= 0 then
    mix_name = aura_name(mix)
  end
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, L_ROW, R.TEXT2, half_name(mix_name, halves.mix_need), 0)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_ALPHA@, L_ROW, 0, R.TEXT2, 1)
  funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, L_ROW, R.TEXT2, true, 0)
  half_face(R.ICON2, R.ICON_SLOT2, R.MIX_FACE_X, function(mesh, slot)
    if mix == 0 then
      return empty_icon(1, mesh, slot)
    end
    if partner ~= nil then
      return VRFW.face_icon.face(L_ROW, 0, partner.character, mesh, slot)
    end
    return aura_portrait(mesh, slot, mix)    -- a move of its own (an awakening): its aura face
  end, string.format("%08X:%08X:%08X", VRFW.ids.unsigned(chara), VRFW.ids.unsigned(mix),
    partner ~= nil and partner.character or 0))
  half_lock(1, halves.mix_need)
  return true
end

-- The half under the pointer (0 Spirit, 1 Mix), nil when it is not over a plate of row 0.
local function pointer_half()
  local R = SPIRIT_ROW
  local x, y = VRFW.screen_space.pointer(R.ANCHOR[1], R.ANCHOR[2])
  local gx, gy = funcLuaMenuCommand(VRFW.commands.LAYER_GLOBAL_POSITION, L_ROW, 0)    -- the row's global x, y (y up)
  if type(x) ~= "number" or type(y) ~= "number" or type(gx) ~= "number" or type(gy) ~= "number" then
    return nil
  end
  local lx, ly = x - gx, -y - gy
  if ly < R.HIT_Y[1] or ly > R.HIT_Y[2] then
    return nil
  end
  for half = 0, 1 do
    if lx >= R.HIT_X[half + 1][1] and lx <= R.HIT_X[half + 1][2] then
      return half
    end
  end
  return nil
end

--- Advanced: Where the Spirit / Mix row stands on screen: left, top, width, height of its two plates (px of the 1920x1080
--- screen, y down), from the row's place (row units = px, y up); nothing while the row is not placed. A guide stop's
--- `find` (docs/framework/guide.md).
VictoryRoadDeluxe.skill_board = VictoryRoadDeluxe.skill_board or {}
function VictoryRoadDeluxe.skill_board.spirit_row_place()
  local R = SPIRIT_ROW
  local gx, gy = funcLuaMenuCommand(VRFW.commands.LAYER_GLOBAL_POSITION, L_ROW, 0)
  if type(gx) ~= "number" or type(gy) ~= "number" then
    return nil
  end
  local left, right = gx + R.HIT_X[1][1], gx + R.HIT_X[2][2]
  return left, -(gy + R.HIT_Y[2]), right - left, R.HIT_Y[2] - R.HIT_Y[1]
end

--- A click (mouse button or Accept on the pointer) over a half plate selects that half before row 0 acts.
function Board.spirit_row_pointer_pick()
  local R = SPIRIT_ROW
  local clicked = false
  for _, input in ipairs(R.POINTER_CLICKS) do
    clicked = clicked or VRFW.input_news.down(input)
  end
  if not clicked then
    return
  end
  local half = pointer_half()
  if half ~= nil then
    Board.select_half(half, true)
  end
end

--- The engine's mouse event over row 0 (OnMouseMove names the row's layer and instance; it comes again at each move
--- over the row): the half under the pointer is selected. The pointer is read at that event only, as retail screens
--- read it at their own mouse events (the avatar editor's gauge in OnMouseLOn) to tell apart the areas of one layer:
--- the two halves are one list instance with one touch box. Until 2026-11-25 a Step read the pointer every frame.
function Board.spirit_row_mouse_over(layer, instance)
  if layer ~= L_ROW or instance ~= 0 or Board.busy() or Board.closing then
    return
  end
  local half = pointer_half()
  if half ~= nil then
    Board.select_half(half)
  end
end
