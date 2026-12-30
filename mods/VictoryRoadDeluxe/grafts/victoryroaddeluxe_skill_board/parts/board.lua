-- The board part of victoryroaddeluxe_skill_board_menu: the Spirit / Mix row, the six move rows, the detail panels, the move
-- pickers and the keys. The board itself is the mod's runtime (CMND_VICTORYROADDELUXE_BOARD_*); this part only shows and asks it.
Board.MENU = @crc:victoryroaddeluxe_skill_board_menu@
Board.STEM = "victoryroaddeluxe_skill_board_menu"
-- The card loadout VictoryRoadDeluxe declares (Features/PlayerSets/card_loadout.toml, VRFW.CardLoadout), written in at
-- build: its last [[add]] entry. Row 0 is the Spirit / Mix row, rows 1..moves are the match moves; SPIRIT_SLOT and
-- MIX_SLOT are the board slots of the Spirit and the Mix.
Board.LOADOUT = @CARD_LOADOUT@
Board.LOADOUT = Board.LOADOUT[#Board.LOADOUT]
Board.ROWS = Board.LOADOUT.moves + 1
Board.SPIRIT_SLOT = Board.LOADOUT.spirit_slot
Board.MIX_SLOT = Board.LOADOUT.mix_slot
Board.closing = false

local BOARD = {
  READ = @crc:CMND_VICTORYROADDELUXE_BOARD_READ@,              -- (handle) -> true, open slots, move 1..moves, aura, mix | false, reason
  SLOT_LEVEL = @crc:CMND_VICTORYROADDELUXE_BOARD_SLOT_LEVEL@,  -- (handle, slot 1..6) -> the player level that opens it
  PLACE = @crc:CMND_VICTORYROADDELUXE_BOARD_PLACE@,            -- (handle, slot 1..8, move | 0) -> ok, reason, the limit the reason names
  RESET = @crc:CMND_VICTORYROADDELUXE_BOARD_RESET@,            -- (handle, slot 1..8) -> ok, reason
}
-- The move list ability_list_menu in the board's pick mode (graft victoryroaddeluxe_skill_board_pick).
local PICK = {
  MENU = @crc:ability_list_menu@,
  SLOT = @crc:VictoryRoadDeluxe.board_pick_slot@,
  CHARA = @crc:VictoryRoadDeluxe.board_pick_chara@,
  RESULT = @crc:VictoryRoadDeluxe.board_pick_result@,
  -- Set by the list when it hands back a create entry: it stays open, stopped, as the cover of the creation flow.
  COVER = @crc:VictoryRoadDeluxe.board_pick_cover@,
}
-- The CMD_FUNCTION arguments of the board's keys (Features/SkillBoard/Menus/menu.toml).
local KEY = {
  HALF_LEFT = @crc:VictoryRoadDeluxe.board_half_left@,
  HALF_RIGHT = @crc:VictoryRoadDeluxe.board_half_right@,
  RESET = @crc:VictoryRoadDeluxe.board_reset@,
  ROW_ACTION = 3918588344,       -- CMD_FUNC1
  X_ACTION = 1141890006,         -- CMD_FUNC4
  L2_ACTION = @crc:VictoryRoadDeluxe.board_l2_action@,
  SHOUT = @crc:VictoryRoadDeluxe.board_shout@,
}
-- The footer guide: the key commands and their glyphs.
local GUIDE = {
  LINE_LAYER = @crc:mainmenu90_05_content_guide_line01@,
  LINE_NODE = @crc:_text_guide01@,
  ENTER = {command = @crc:CMD_ENTER@, icon = 2750714971},
  FUNC1 = {command = @crc:CMD_FUNC1@, icon = 203473330},
  FUNC3 = {command = @crc:CMD_FUNC3@, icon = 3794706590},
  FUNC4 = {command = @crc:CMD_FUNC4@, icon = 2085238077},
  FUNCL2 = {command = @crc:CMD_FUNCL2@, icon = 619948187},
  FUNC6 = {command = @crc:CMD_FUNC6@, icon = @crc:VictoryRoadDeluxe.SkillBoardShoutKey@},
}
local TEXT = {
  MOVE_GUIDE = @crc:VictoryRoadDeluxe.SkillBoardMoveGuide@,
  SHOUT = @crc:VictoryRoadDeluxe.SkillBoardShout@,
  LOCKED_GUIDE = @crc:VictoryRoadDeluxe.SkillBoardLockedGuide@,
  SPIRIT_GUIDE = @crc:VictoryRoadDeluxe.SkillBoardSpiritGuide@,
  MIX_GUIDE = @crc:VictoryRoadDeluxe.SkillBoardMixGuide@,
  SPIRIT_HALF = @crc:VictoryRoadDeluxe.SkillBoardSpiritHalf@,
  MIX_HALF = @crc:VictoryRoadDeluxe.SkillBoardMixHalf@,
  EMPTY_HALF = @crc:VictoryRoadDeluxe.SkillBoardEmptyHalf@,
  -- The sentence of each refusal reason the board explains; <VALUE> is the limit the reason names.
  REFUSAL = {
    passive_limit = @crc:VictoryRoadDeluxe.SkillBoardTalentLimit@,
    talent_option_off = @crc:VictoryRoadDeluxe.SkillBoardTalentOptionOff@,
    in_other_slot = @crc:VictoryRoadDeluxe.SkillBoardInOtherSlot@,
    no_free_copy = @crc:VictoryRoadDeluxe.SkillBoardNoFreeCopy@,
  },
}
local SOUND = {OK = @crc:sy0000@, MOVE = @crc:sy0032@, DECIDE = @crc:sy0010@, BACK = @crc:sy0006@, REFUSED = @crc:sy0003@, REMOVE = @crc:sy0011@}
local ROW_NODE = {
  TEXT = @crc:_text_item01@,
  FONT = 1254616204,
  BASE = @crc:_item_list_base01@,
  ICON = @crc:_icon_item_dmy01@,
  KIND_ICON = @crc:_icon_equip01@,
  KIND_TEXT = @crc:_gtxt_item01@,
  SECOND_SET = @crc:_pos_list02@,
  THIRD_SET = @crc:_pos_list03@,
}
local L_PLATE = @crc:victoryroaddeluxe_skill_board_row_plate@
local PLATE_PRIORITY = 553        -- the list row draws at 552
-- Each layer of row plates (instance r hangs on list row r) and the instances it wants shown: the move plates, and the
-- Mix half's level lock (parts/spirit_row.lua; instance 0 only).
local plate_wanted = {[L_PLATE] = {}, [Board.MIX_LOCK_LAYER] = {}}
Board.PLATE_FOCUS_PAINT = "VictoryRoadDeluxe.skill_board.plate_focus"   -- the plate focus frame's paint (VRFW.paint)
-- The list rows' shown state, kept from the board's own events: a row shows from its open (OnOpenLayer) while no cover
-- (the player sets list, the training mode) hides the rows. The engine's layer visibility of a list row reads false
-- inside its own OnOpenLayer and no later event comes before the first focus change, so it is not read for this.
local row_open = {}         -- list row -> whether it has opened
local rows_covered = false
Board.ROW_FOCUS_MESH = @crc:_item_list_focus01@    -- the list row's plain focus rectangle
Board.PLATE_FOCUS_MESH = @crc:_sp_list_focus01@   -- _sp_list_focus01, the move plate's own focus frame (VRFW_UI.MovePlate FOCUS)
local L_DETAIL = @crc:team02_02_skill_detail_info@
Board.MOVE_DETAIL_LAYER = L_DETAIL
local L_LEVEL_LOCK = @crc:team13_26b_open_level_lock@
local LEVEL_LOCK_NUMBERS = {2772869257, 4268123864}
-- The game's aura detail windows by aura type, and the page that holds each type's description.
local AURA_LAYER = {[0] = @crc:team00_30_aura_keshin_detail_info@ --[[keshin]], @crc:team00_30_aura_keshin_armed_detail_info@ --[[keshin armed]], @crc:team00_30_aura_mixi_max_detail_info@ --[[Mix-Max]],
  @crc:team00_30_aura_soul_detail_info@ --[[soul or totem]], @crc:team00_30_aura_kizuna_trans_detail_info@ --[[bond transform]], @crc:team00_30_aura_awakening_power_detail_info@ --[[awakening power]], @crc:team00_30_aura_mode_change_detail_info@ --[[mode change]]}
local AURA_DESCRIPTION_PAGE = {[0] = 2, 0, 1, 1, 0, 0, 0}
-- The engine's named commands (filled at build). The commands only VRFW names (VRFW.commands) are read at their call
-- sites: VRFW's patch files build VRFW.commands after this chunk's body runs (docs/framework/recipes.md).
local MENU_COMMAND = {
  TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, TEXT_ALPHA = @crc:CMND_SET_MENU_TEXT_ALPHA@,
  MESH = @crc:CMND_SET_MESH_VISIBLE@, LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
  PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@, EXIST = @crc:CMND_IS_EXIST_LAYER@, OPEN = @crc:CMND_OPEN_LAYER@, IS_VISIBLE = @crc:CMND_IS_LAYER_VISIBLE@,
  CURSOR = @crc:CMND_SET_CURSOR_LOCATOR@, PRIM_INDEX = @crc:CMND_SEARCH_PRIM_INDEX@, SKILL_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@,
  OPEN_MENU = @crc:CMND_OPEN_MENU_OBJECT@, EXIST_MENU = @crc:CMND_IS_EXIST_MENU@,
  SOUND = @crc:CMND_SND_PLAY_SE@,
}
local GREY = "[CGRAYOUT04]"
-- The board's refusal of a picker create entry: the Spirit part makes the pair instead (parts/spirit.lua).
local CREATE_REASON = "create"
local DOCK_NUMBER_KEY = @crc:SHOW_TEAMDOCK@

-- The shown player's board as the runtime answers it, read again for each player and after each change; the Spirit /
-- Mix row shows `halves` (parts/spirit_row.lua): each half's move and the learn level it still needs.
-- `learned` holds each move slot's learn list move: a closed empty row shows the move it learns there.
local shown = {chara = -1, ok = false, moves = {0, 0, 0, 0, 0, 0}, spirit = 0, mix = 0, level = 0, levels = {},
  learned = {}, halves = {spirit = 0, spirit_need = 0, mix = 0, mix_need = 0}}
-- The half of the Spirit / Mix row the keys act on: 0 the Spirit half, 1 the Mix half.
local spirit_half = 0
local action = nil
local refusal_notice = nil   -- { row, text }: why the last placement on that row was refused, shown until the focus leaves the row
local logger = nil

function Board.log(...)
  logger = logger or VRFW.logger.new("skill board screen")
  logger(...)
end

function Board.sound(name)
  funcLuaCommand(MENU_COMMAND.SOUND, SOUND[name] or SOUND.OK)
end

--- The menu_text row `id` with {1}, {2}... filled from the arguments, or "" when the row is missing.
function Board.text(id, ...)
  return VRFW.text_fold.fill_template(VRFW.host.text(id), ...)
end

local function read_board()
  local unsigned = VRFW.ids.unsigned
  local answer = table.pack(VRFW.host.command(BOARD.READ, chara))
  shown.chara = chara
  shown.ok = answer[1] == true
  local moves = Board.LOADOUT.moves
  for i = 1, moves do
    shown.moves[i] = shown.ok and unsigned(answer[2 + i] or 0) or 0
  end
  shown.spirit = shown.ok and unsigned(answer[3 + moves] or 0) or 0
  shown.mix = shown.ok and unsigned(answer[4 + moves] or 0) or 0
  shown.level = tonumber((funcLuaCommand(VRFW.commands.CHARA_STATUS, chara, 0))) or 0
  for slot = 1, moves do
    shown.levels[slot] = tonumber((VRFW.host.command(BOARD.SLOT_LEVEL, chara, slot))) or 0
  end
  local listed, learn_moves = VRFW.host.command(@crc:CMND_VRFW_CHARACTER_LEARNSET@, chara)
  for slot = 1, moves do
    shown.learned[slot] = listed == true and type(learn_moves) == "table" and unsigned(learn_moves[slot] or 0) or 0
  end
  local halves_read, halves = pcall(Board.spirit_row_halves, chara, shown.level, shown.spirit, shown.mix)
  if not halves_read then
    Board.log("spirit row locks not read", tostring(halves))
    halves = {spirit = shown.spirit, spirit_need = 0, mix = shown.mix, mix_need = 0}
  end
  shown.halves = halves
  if not shown.ok then
    Board.log("board not read", VRFW.ids.hex_text(chara), tostring(answer[2]))
  end
end

local function current()
  if shown.chara ~= chara then
    read_board()
  end
  return shown
end

--- The board slot of row `row`: the focused half of the Spirit / Mix row, else the move slot of the same number.
function Board.slot_of(row)
  if row == 0 then
    return spirit_half == 0 and Board.SPIRIT_SLOT or Board.MIX_SLOT
  end
  return row
end

--- The move on row `row` (the focused half on the Spirit / Mix row), 0 when empty.
function Board.move_at(row)
  local board = current()
  if row == 0 then
    return spirit_half == 0 and board.spirit or board.mix
  end
  return board.moves[row] or 0
end

--- The move row `row` shows: the move it holds, else, while the row is closed, the learn list move of its slot (the
--- Spirit / Mix row: the focused half's move or the learn list move it gets later).
function Board.shown_move(row)
  if row == 0 then
    local halves = current().halves
    return spirit_half == 0 and halves.spirit or halves.mix
  end
  local move = Board.move_at(row)
  if move ~= 0 or not Board.locked(row) then
    return move
  end
  return current().learned[row] or 0
end

--- Whether row `row` is still closed for the shown player, and the level it opens at (the Spirit / Mix row: the
--- focused half's).
function Board.locked(row)
  if row == 0 then
    local halves = current().halves
    local need = spirit_half == 0 and halves.spirit_need or halves.mix_need
    return need > 0, need
  end
  local board = current()
  local need = board.levels[row] or 0
  return need == 0 or board.level < need, need
end

--- The player the board shows (a saved character handle).
function Board.chara()
  return chara
end

function Board.read_only()
  return VRFW.skill_board_lock.locked() == true
end

function Board.focused_row()
  if focus_layer == L_BTN then
    return nil
  end
  local row = VRFW.focus.get(L_ROW)
  return row ~= nil and row < Board.ROWS and row or nil
end

local function half_text(format, move, selected)
  local name = move ~= 0 and VRFW.ui_plates.move_plate.name(move) or Board.text(TEXT.EMPTY_HALF)
  local s = Board.text(format, name)
  if not selected then
    s = GREY .. s .. "[C]"
  end
  return s
end

local function open_layer(layer, instance)
  instance = instance or 0
  if funcLuaMenuCommand(MENU_COMMAND.EXIST, layer) and not VRFW.host.layers.open(layer, instance) then
    funcLuaMenuCommand(MENU_COMMAND.OPEN, layer, instance)
  end
end

--- The half of the Spirit / Mix row the keys act on: 0 the Spirit half, 1 the Mix half.
function Board.spirit_half()
  return spirit_half
end

--- Selects half `half` of the Spirit / Mix row and redraws it (`quiet`: no cursor sound, no panel refresh).
function Board.select_half(half, quiet)
  if half == spirit_half then
    return
  end
  spirit_half = half
  Board.draw_row(0)
  if not quiet then
    Board.sound("MOVE")
    Board.show_focus()
  end
end

local function draw_spirit_row()
  local board = current()
  -- the two half plates (parts/spirit_row.lua); the one-line text row when they can not be drawn
  local ok, err = pcall(Board.draw_spirit_halves, board.halves, spirit_half)
  if ok and err == true then
    return
  end
  Board.log("spirit row halves not drawn", tostring(err))
  local s = half_text(TEXT.SPIRIT_HALF, board.spirit, spirit_half == 0) .. "      "
    .. half_text(TEXT.MIX_HALF, board.mix, spirit_half == 1)
  funcLuaMenuCommand(MENU_COMMAND.TEXT, L_ROW, ROW_NODE.TEXT, s, 0)
  funcLuaMenuCommand(MENU_COMMAND.TEXT_ALPHA, L_ROW, 0, ROW_NODE.TEXT, 1)
  funcLuaMenuCommand(MENU_COMMAND.MESH, L_ROW, ROW_NODE.BASE, true, 0)
  funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, L_ROW, ROW_NODE.TEXT, true, 0)
end

-- A move row is the shared move plate on its own layer over the list row; the row's own text comes back when the plate fails.
-- An empty slot is the same plate in the retail neutral grey cmd_base_sp06, as CharacterReforged drew it (no icon, name
-- or power), not the game's dark blank slot box.
local function draw_move_row(row)
  local move = Board.shown_move(row)
  local locked, need = Board.locked(row)
  local ok, why = VRFW.ui_plates.move_plate.row(L_PLATE, row, chara, move, {page = L_ROW, open = open_layer,
    locked = locked, need = need, lock_color = GREY, empty_text = ""})
  if not ok then
    Board.log("row plate failed", row, VRFW.ids.hex_text(move), tostring(why))
  end
  funcLuaMenuCommand(MENU_COMMAND.MESH, L_ROW, ROW_NODE.BASE, not ok, row)
  funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, L_ROW, ROW_NODE.TEXT, not ok, row)
  if not ok then
    funcLuaMenuCommand(MENU_COMMAND.TEXT, L_ROW, ROW_NODE.TEXT, move ~= 0 and VRFW.ui_plates.move_plate.name(move) or "", row)
  end
  Board.want_plate(L_PLATE, row, ok == true)
  Board.sync_focus()
end

function Board.draw_row(row)
  if row == nil or row < 0 or row >= Board.ROWS then
    return
  end
  for _, mesh in ipairs({ROW_NODE.KIND_ICON, ROW_NODE.KIND_TEXT, ROW_NODE.ICON}) do
    funcLuaMenuCommand(MENU_COMMAND.MESH, L_ROW, mesh, false, row)
  end
  if row == 0 then
    funcLuaMenuCommand(MENU_COMMAND.LAYER_VISIBLE, L_CURSOR, 0, true)
    draw_spirit_row()
  else
    draw_move_row(row)
  end
end

function Board.draw_rows()
  for row = 0, Board.ROWS - 1 do
    Board.draw_row(row)
  end
end

-- Shows instance `row` of row plate layer `layer` only while it is wanted and its list row shows. Run on the events that
-- change either: the plate's fill or want, its instance's setup and open, the list row's open, the rows' cover and
-- every focus or layer group change (Board.show_focus); the badge slots hung on the plate follow it.
local function sync_plate(layer, row)
  local layers = VRFW.host.layers    -- kept per frame entry: Board.sync_plates asks every plate row at each event
  if not VRFW.host.layer_exists(layer) or not layers.open(layer, row) then
    return
  end
  local wanted = plate_wanted[layer][row] == true and row_open[row] == true and not rows_covered
  if layers.shown(layer, row) ~= wanted then
    funcLuaMenuCommand(MENU_COMMAND.LAYER_VISIBLE, layer, row, wanted)
    VRFW.move_badges.follow_rows()
  end
end

--- Shows every row plate only while it is wanted and its list row shows (sync_plate on every plate), and the badge
--- slots with them: a plate that shows already can have a slot the board's resume left hidden.
function Board.sync_plates()
  for layer in pairs(plate_wanted) do
    for row = 0, Board.ROWS - 1 do
      sync_plate(layer, row)
    end
  end
  VRFW.move_badges.follow_rows()
end

-- Paints the focus frame of plate instance `row`: shown on the focused row only.
local function paint_plate_focus(layer, row)
  funcLuaMenuCommand(MENU_COMMAND.MESH, layer, Board.PLATE_FOCUS_MESH, Board.focused_row() == row, row)
end

--- Paints the focus frame of move row `row`'s plate through VRFW.paint: now when the plate instance is set up, else at
--- its setup, and again after every later setup and plate fill (both put the frame off). It is added again so that it
--- runs after the plate's own paint.
function Board.paint_focus_on(row)
  VRFW.paint.off(L_PLATE, row, Board.PLATE_FOCUS_PAINT)
  VRFW.paint.on(L_PLATE, row, Board.PLATE_FOCUS_PAINT, paint_plate_focus)
end

--- The focus frame of a move row is the plate's own (the retail _sp_list_focus01, cut to the card: round cap, same size
--- and place as the card), not the list row's plain rectangle: the row's frame stays off, the plate's frame shows on the
--- focused row, for a filled and an empty card alike. Run on every focus change (Board.show_focus) and plate fill.
function Board.sync_focus()
  local focused = Board.focused_row()
  for row = 1, Board.ROWS - 1 do
    if focused == row and VRFW.host.layers.open(L_PLATE, row) then
      funcLuaMenuCommand(MENU_COMMAND.MESH, L_ROW, Board.ROW_FOCUS_MESH, false, row)
    end
    Board.paint_focus_on(row)
  end
end

--- Whether instance `row` of row plate layer `layer` is wanted shown (it shows while its list row shows).
function Board.want_plate(layer, row, wanted)
  plate_wanted[layer][row] = wanted == true
  sync_plate(layer, row)
end

--- The board's list rows are hidden by a cover (`covered`) or shown again; the cover then runs Board.sync_plates.
function Board.rows_cover(covered)
  rows_covered = covered == true
end

--- Hides every detail window: the move window, the level tab, the aura windows and the move panel.
function Board.hide_details()
  local layers = {L_DETAIL, L_LEVEL_LOCK}
  for _, layer in pairs(AURA_LAYER) do
    layers[#layers + 1] = layer
  end
  for _, layer in ipairs(layers) do
    if funcLuaMenuCommand(MENU_COMMAND.EXIST, layer) then
      funcLuaMenuCommand(MENU_COMMAND.LAYER_VISIBLE, layer, 0, false)
    end
  end
  Board.detail_panel_hide()
  SetVisibleEquipInfoWindow(false)
end

-- The learn level tab of a row that opens above level 1: closed while the player is below it, open once he reached it.
local function show_level_lock(need, locked)
  if need <= 1 or not funcLuaMenuCommand(MENU_COMMAND.EXIST, L_LEVEL_LOCK) then
    return
  end
  open_layer(L_LEVEL_LOCK)
  funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L_LEVEL_LOCK, @crc:_pos_base01@, locked, 0)
  funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L_LEVEL_LOCK, @crc:_pos_base02@, not locked, 0)
  funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L_LEVEL_LOCK, @crc:_pos_num01@, true, 0)
  for _, number in ipairs(LEVEL_LOCK_NUMBERS) do
    local index = funcLuaMenuCommand(MENU_COMMAND.PRIM_INDEX, L_LEVEL_LOCK, 0, number)
    if type(index) == "number" and index >= 0 then
      funcLuaMenuCommand(VRFW.commands.SET_PRIM_NUMBER, L_LEVEL_LOCK, 0, index, need)
      funcLuaMenuCommand(VRFW.commands.PRIM_VISIBLE, L_LEVEL_LOCK, 0, number, true)
    end
  end
  funcLuaMenuCommand(MENU_COMMAND.LAYER_VISIBLE, L_LEVEL_LOCK, 0, true)
end

-- The move of row `row` as the move panel's row beside the retail window's tags.
local function show_move(move, team_info, row)
  open_layer(L_DETAIL)
  Board.detail_restore()
  SetSkillItemLayerName(nil, L_DETAIL, 0, nil, nil)
  SetupPersonalPlateSkillDetailInfo(move, chara, nil, team_info, VRFW.ui_plates.move_plate.position(chara, move), true)
  local locked = Board.locked(row)
  Board.detail_move(move, team_info, locked, open_layer)
end

local function show_aura(move, team_info)
  if Board.spirit_panel(move, team_info, open_layer) then
    return
  end
  local ok, kind = funcLuaCommand(MENU_COMMAND.SKILL_INFO, move, 13)
  local layer = ok and AURA_LAYER[kind] or nil
  if layer == nil or not funcLuaMenuCommand(MENU_COMMAND.EXIST, layer) then
    Board.log("no aura window", VRFW.ids.hex_text(move), "type", tostring(kind))
    return
  end
  open_layer(layer)
  Board.detail_aura_place(layer)
  local page = AURA_DESCRIPTION_PAGE[kind] or 0
  if type(WarpAuraSkillDetailInfoPageIdx) == "function" then
    local warped, to = pcall(WarpAuraSkillDetailInfoPageIdx, page, kind, move)
    if warped and type(to) == "number" then
      page = to
    end
  end
  UpdateAuraSkillDetailInfo(move, chara, nil, team_info, page, true)
  funcLuaMenuCommand(MENU_COMMAND.MESH, layer, @crc:_fs_win_base01@ --[[card frame]], false, 0)
  funcLuaMenuCommand(MENU_COMMAND.MESH, layer, @crc:_ai_use01@, false, 0)
  funcLuaMenuCommand(MENU_COMMAND.LAYER_VISIBLE, layer, 0, true)
end

-- Opens the detail window of row `row` and answers the move whose move detail window is now shown (0 when none is).
local function open_detail(row)
  if row == nil then
    return 0
  end
  local move = Board.shown_move(row)
  local locked, need = Board.locked(row)
  local move_view = row ~= 0 and move ~= 0
  Board.detail_view(move_view and "move" or "compact")
  if row ~= 0 and (locked or move_view) then
    show_level_lock(need, locked)    -- a half of the Spirit / Mix row shows its padlock on the row itself
  end
  if move == 0 then
    return 0
  end
  local _, team_info = GetSoccerTeamInfo(0)
  local ok, err = pcall(row == 0 and show_aura or show_move, move, team_info, row)
  if not ok then
    Board.log("detail failed", row, VRFW.ids.hex_text(move), tostring(err))
  end
  return ok and row ~= 0 and move or 0
end

local function show_detail(row)
  Board.hide_details()
  Board.move_detail_changed(open_detail(row))
end

-- Keeps the sentence of a refused placement on row `row` for the guide line; a reason without a sentence keeps none.
local function explain_refusal(row, reason, limit)
  local text = TEXT.REFUSAL[tostring(reason)]
  refusal_notice = text ~= nil and {row = row, text = Board.text(text, limit)} or nil
end

-- The refusal sentence of row `row`, or nil; the notice ends when another row takes the focus.
local function refusal_of(row)
  if refusal_notice ~= nil and refusal_notice.row ~= row then
    refusal_notice = nil
  end
  return refusal_notice ~= nil and refusal_notice.text or nil
end

local function guide_line(row)
  local s
  local refusal = refusal_of(row)
  if refusal ~= nil then
    s = refusal
  elseif Board.read_only() then
    local _, text = VRFW.skill_board_lock.locked()
    s = Board.text(text)
  elseif row == nil then
    s = ""
  elseif row == 0 then
    s = Board.text(spirit_half == 0 and TEXT.SPIRIT_GUIDE or TEXT.MIX_GUIDE)
  else
    local locked, need = Board.locked(row)
    s = locked and Board.text(TEXT.LOCKED_GUIDE, need) or Board.text(TEXT.MOVE_GUIDE)
  end
  if row == nil and focus_layer == L_BTN then
    s = Board.button_guide() or s
  end
  funcLuaMenuCommand(MENU_COMMAND.TEXT, GUIDE.LINE_LAYER, GUIDE.LINE_NODE, s, 0)
end

local function entry(text, key)
  return {text = text, icon = key.icon, command = key.command, offset = VRFW.footer_prompts.STEP}
end

--- The move of row `row` when the shown player shouts it, or nil (a row without a move too, the Spirit / Mix row 0).
function Board.shout_of(row)
  local move = row ~= nil and row >= 1 and Board.move_at(row) or 0
  if move ~= nil and move ~= 0 and VRFW.shout.has(Board.chara(), move) then
    return move
  end
end

--- The footer guide of the focused row or button.
function Board.guide()
  local row = Board.focused_row()
  local list = {}
  local editable_row = row ~= nil and not Board.read_only() and not Board.locked(row)
  if editable_row or (row == nil and Board.button_entry() ~= nil) then
    list[1] = entry(VRFW.menu_keys.TEXT_ACCEPT --[[the game's «Accept»]], GUIDE.ENTER)
  end
  if editable_row then
    -- Y (reset) and the level-up key are not in the guide line: the focused row shows them beside it (parts/key_hints.lua)
    Board.add_row_guides(list, row, {{Board.HOST.ROW, GUIDE.FUNC1}, {Board.HOST.X, GUIDE.FUNC4}, {Board.HOST.L2, GUIDE.FUNCL2}})
  end
  if Board.shout_of(row) ~= nil then
    list[#list + 1] = entry(TEXT.SHOUT, GUIDE.FUNC6)
  end
  if list[1] ~= nil then
    list[1].offset = 0
  end
  VRFW.footer_prompts.set(Board.STEM, parent_menu, list, VRFW.footer_prompts.GUIDE)
  guide_line(row)
end

--- Draws the panels and the guide of the focused row or button.
function Board.show_focus()
  if Board.closing or Board.training_active() then
    return
  end
  local row = Board.focused_row()
  if row ~= nil then
    funcLuaMenuCommand(MENU_COMMAND.CURSOR, L_ROW, @crc:cursor@, row, Board.ROWS + 1)
  end
  -- the Spirit / Mix row's half goes back to the Spirit half when the focus leaves the row
  if row ~= 0 and spirit_half ~= 0 then
    Board.select_half(0, true)
  end
  show_detail(row)
  Board.guide()
  Board.sync_plates()
  Board.sync_focus()
  Board.page_card()
end

--- The end of the screen's action (a placement, a picker, a level up, the training mode): the parts that follow the
--- board's state redraw from it (key hints, card skin button). Run by Board.step_action when the action's coroutine ends.
function Board.action_ended()
end

--- The role medal stands somewhere new (parts/role_medal.lua): the pieces placed beside it follow.
function Board.medal_moved()
end

-- The layers hung on the large card's free attach point (Features/SkillBoard/Menus/player_sets.toml [[VRFW.MenuPatch]] attach):
-- each attach row's trace is its layer's name, turned on again at every setup of the card.
local card_pieces = {}

--- Hangs layer `layer` on the large card: turns its attach row on, so the engine carries it with the card. Its
--- CMND_SET_LAYER_LOCAL_POS is then in the card's pixels from the card's free attach point (y up).
function Board.hang_on_card(layer)
  card_pieces[layer] = true
  if funcLuaMenuCommand(MENU_COMMAND.EXIST, L_CARD_LARGE) and VRFW.host.layers.open(L_CARD_LARGE, 0) then
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, L_CARD_LARGE, 0, layer, true)
  end
end

--- The large card was set up (skill_board_menu.lua): its hung pieces' attach rows are turned on again.
function Board.card_set_up()
  for layer in pairs(card_pieces) do
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, L_CARD_LARGE, 0, layer, true)
  end
end

--- Reads the board again and redraws the rows, the plate header and the panels (after any change of the moves).
function Board.refresh()
  read_board()
  Board.radar_hide()
  Board.draw_rows()
  update_chara_status()
  Board.show_focus()
end

--- The shown player wears another card look (VRFW.card_style.on_look_change, parts/card_skin_button.lua): his card, the
--- header plate (its band and rarity title, VRFW.card_style.header_band) and the personal plate behind it are drawn
--- again in the new look, once, on the wear.
function Board.look_changed()
  update_chara_card()
  update_chara_status()
  swap_plate_texture(Board.chara())
end

function Board.player_changed()
  VRFW.shout.release()
  spirit_half = 0
  read_board()
  Board.draw_rows()
end

-- The screen's action coroutine: one at a time, resumed by Step; the keys wait while it runs.
function Board.busy()
  return action ~= nil
end

function Board.run(fn, ...)
  if action ~= nil then
    return false
  end
  local args = table.pack(...)
  action = coroutine.create(function()
    fn(table.unpack(args, 1, args.n))
  end)
  Board.step_action()
  return true
end

function Board.step_action()
  if action == nil then
    return
  end
  local ok, err = coroutine.resume(action)
  if not ok then
    Board.log("action failed", tostring(err))
    VRFW.menu_input.set(Board.MENU, true)
  end
  if coroutine.status(action) == "dead" then
    action = nil
    Board.action_ended()
  end
end

local function refuse()
  Board.sound("REFUSED")
end

--- Whether menu `menu` exists: VRFW.menu.presence keeps the answer until a menu opens or closes somewhere, so a wait for
--- a child menu sends no game command in the frames nothing changes.
function Board.menu_exists(menu)
  return VRFW.menu.presence.ask(MENU_COMMAND.EXIST_MENU, menu)
end

--- Opens menu `menu` over the board and waits until it is closed (inside the action coroutine); the board takes no input meanwhile and the focused row keeps the focus.
--- With `held` (a function), the wait also ends while the menu is still open once held() answers true: the menu stays
--- on screen over the board as a cover and true is answered; the board stays hidden and stopped under it until
--- Board.close_cover gives it back (the creation flow's bank opens over the cover, never over the board). Showing the
--- board here opened its layers again under the cover: its move plates drew over the list and its 3D model was built
--- again after the bank had hidden the old one, behind the bank (owner 2026-12-06).
function Board.open_child_menu(menu, held)
  local row = Board.focused_row()
  VRFW.menu_input.set(Board.MENU, false)
  funcLuaMenuCommand(MENU_COMMAND.LAYER_VISIBLE, L_CURSOR, 0, false)
  if row ~= nil then
    funcLuaMenuCommand(VRFW.commands.FOCUS_MOVE, L_ROW, row)
  end
  funcLuaMenuCommand(VRFW.commands.MENU_HIDE_SUSPEND, Board.MENU)
  -- the board's footer leaves the parent's guide before the child draws its own, as the retail learning board clears
  -- it before its move list (ResetFooterButtonGuide); Board.child_menu_closed draws it again
  VRFW.footer_prompts.set(Board.STEM, parent_menu, {}, {guide = VRFW.footer_prompts.GUIDE, declared = false})
  funcLuaCommand(MENU_COMMAND.OPEN_MENU, menu, menu)
  coroutine.yield()
  local still_open = false
  while Board.menu_exists(menu) do
    if held ~= nil and held() then
      still_open = true
      break
    end
    coroutine.yield()
  end
  if still_open then
    Board.under_cover = true
    return true
  end
  funcLuaMenuCommand(VRFW.commands.MENU_SHOW_RESUME, Board.MENU)
  coroutine.yield()
  return false
end

--- Closes menu `menu` left open over the board (Board.open_child_menu with `held`) and waits until it is gone (nothing
--- to close when it is gone already, as when the creation flow's bank closed it), then shows and resumes the board the
--- cover kept hidden.
function Board.close_cover(menu)
  if menu ~= nil and Board.menu_exists(menu) then
    funcLuaCommand(VRFW.commands.CLOSE_MENU_OBJECT, menu)
    while Board.menu_exists(menu) do
      coroutine.yield()
    end
  end
  if Board.under_cover then
    Board.under_cover = false
    funcLuaMenuCommand(VRFW.commands.MENU_SHOW_RESUME, Board.MENU)
  end
end

-- True once the move list has handed back a create entry and stays open as the cover of the creation flow.
local function pick_held()
  return VRFW.param.has(PICK.COVER)
end

--- Gives the board its input and cursor back and redraws it, after Board.open_child_menu.
function Board.child_menu_closed()
  funcLuaMenuCommand(MENU_COMMAND.LAYER_VISIBLE, L_CURSOR, 0, true)
  Board.refresh()
  VRFW.menu_input.set(Board.MENU, true)
end

-- Opens the move list in pick mode for row `row` and places the move it hands back.
local function pick(row)
  local slot = Board.slot_of(row)
  VRFW.param.replace(PICK.SLOT, slot)
  VRFW.param.replace(PICK.CHARA, chara)
  VRFW.param.replace(DOCK_NUMBER_KEY, dock_number)
  VRFW.param.clear(PICK.RESULT)
  VRFW.param.clear(PICK.COVER)
  Board.spirit_picker_open(slot)
  -- a create entry keeps the list on screen until the creation flow's bank is up: the board never shows in between
  local cover = Board.open_child_menu(PICK.MENU, pick_held) and PICK.MENU or nil
  VRFW.param.clear(PICK.COVER)
  Board.spirit_picker_closed()
  VRFW.param.clear(PICK.SLOT)
  VRFW.param.clear(PICK.CHARA)
  local move = VRFW.param.take(PICK.RESULT)
  if move ~= nil then
    move = VRFW.ids.unsigned(move)
    local placed, why, limit = VRFW.host.command(BOARD.PLACE, chara, slot, move)
    if placed ~= true and why == CREATE_REASON then
      Board.spirit_create(move, cover)
      Board.close_cover(cover)
      Board.child_menu_closed()
      return
    end
    Board.close_cover(cover)
    if placed ~= true then
      refuse()
      explain_refusal(row, why, limit)
      Board.log("place refused", "slot", slot, VRFW.ids.hex_text(move), tostring(why))
    else
      refusal_notice = nil
    end
  end
  Board.close_cover(cover)
  Board.child_menu_closed()
end

-- Puts the start move back on the slot of row `row` (Y); a Mix half that holds a pair is reset only after its pair is
-- undone.
local function change(row)
  local slot = Board.slot_of(row)
  if slot == Board.MIX_SLOT then
    local clear, partner_chara = Board.spirit_mix_pair(Board.move_at(row))
    if clear ~= nil then
      -- the reset of an undone pair sounds as every other reset (until 2026-11-24 it played no sound)
      if Board.spirit_undo_pair(clear, partner_chara) and VRFW.host.command(BOARD.RESET, chara, slot) == true then
        Board.sound("REMOVE")
      end
      Board.refresh()
      return
    end
  end
  local done, why = VRFW.host.command(BOARD.RESET, chara, slot)
  if done ~= true then
    refuse()
    Board.log("reset refused", "slot", slot, tostring(why))
    return
  end
  -- Y takes the slot's move off as the retail equipment screen's remove does, with its sound (owner 2026-11-24)
  Board.sound("REMOVE")
  Board.refresh()
end

-- Whether row `row` may be changed now; plays the refused sound when not.
local function editable(row)
  if row == nil or Board.read_only() or Board.locked(row) then
    refuse()
    return false
  end
  return true
end

function Board.decide(layer, instance)
  if Board.busy() or Board.closing then
    return
  end
  if layer == L_ROW then
    local row = Board.focused_row() or instance
    if row == 0 then
      Board.spirit_row_pointer_pick()       -- a click on a half plate acts on that half
    end
    if editable(row) then
      Board.run(pick, row)
    end
  elseif layer == L_BTN then
    Board.run(Board.button_press)
  end
end

function Board.on_function(key)
  if Board.busy() or Board.closing then
    return
  end
  local row = Board.focused_row()
  if key == KEY.HALF_LEFT or key == KEY.HALF_RIGHT then
    if row == 0 then
      Board.select_half(key == KEY.HALF_LEFT and 0 or 1)
    end
  elseif key == KEY.RESET then
    if editable(row) then
      Board.run(change, row)
    end
  elseif key == KEY.SHOUT then
    local move = Board.shout_of(row)
    if move ~= nil then
      Board.run(VRFW.shout.play, Board.chara(), move, coroutine.yield)
    end
  elseif key == KEY.ROW_ACTION or key == KEY.X_ACTION or key == KEY.L2_ACTION then
    -- a padlocked row refuses the row actions (raise, partners, power) with the refusal sound; its guide line already
    -- says at which level the slot opens (Board.run_row_action offers nothing on it either)
    if row ~= nil and Board.locked(row) then
      refuse()
      return
    end
    Board.run_row_action(key == KEY.ROW_ACTION and Board.HOST.ROW or key == KEY.X_ACTION and Board.HOST.X
      or Board.HOST.L2, row)
  end
end

--- Layers whose setup the board owns; answers true when it handled `layer`.
function Board.setup_layer(layer, instance)
  if Board.detail_setup_layer(layer, instance) then
    return true
  elseif layer == L_ROW then
    funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L_ROW, ROW_NODE.SECOND_SET, false, instance)
    funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L_ROW, ROW_NODE.THIRD_SET, false, instance)
    funcLuaMenuCommand(VRFW.commands.TEXT_STYLE, L_ROW, instance, ROW_NODE.TEXT, ROW_NODE.FONT)
    if instance == 0 then
      funcLuaMenuCommand(VRFW.commands.FOCUS_KEY_ENABLE, layer, @crc:CMD_FCS_BACK@, false)
    end
    return true
  elseif plate_wanted[layer] ~= nil then
    funcLuaMenuCommand(MENU_COMMAND.PRIORITY, layer, instance, PLATE_PRIORITY, true)
    funcLuaMenuCommand(MENU_COMMAND.LAYER_VISIBLE, layer, instance, false)
    sync_plate(layer, instance)
    return true
  elseif layer == L_BTN then
    Board.button_setup(layer, instance)
    return true
  end
  return false
end

--- Layers whose opening the board owns; answers true when it handled `layer`.
function Board.open_layer(layer, instance)
  if layer == L_ROW then
    row_open[instance] = true
    Board.draw_row(instance)
    return true
  elseif plate_wanted[layer] ~= nil then
    -- a row plate shows once it is filled and while its list row shows
    sync_plate(layer, instance)
    return true
  elseif Board.is_radar_layer(layer) then
    -- the stat radar stays hidden
    funcLuaMenuCommand(MENU_COMMAND.LAYER_VISIBLE, layer, instance, false)
    return true
  elseif layer == GUIDE.LINE_LAYER then
    guide_line(Board.focused_row())
    return true
  end
  return false
end

-- The layers hung on the list rows that the script opens itself: the move plates and the Mix half's level lock (row 0
-- only). Plate instance 0 is the Spirit half's level lock (parts/spirit_row.lua), the other plates are the move rows'.
-- The second and third badge slots over the plates (Features/SkillBoard/Menus/move_badge_slots.toml) open and close
-- with the screen (their layer group): opened here by hand they stayed outside the screen's close (2026-12-04).
local ROW_HUNG_LAYERS = {
  {layer = L_PLATE, first = 0},
}

--- Opens every layer instance hung on a list row before the list makes its rows (run from the screen base's setup,
--- before the list count is set). A layer instance a script opens is set up one engine pass later; opened from the
--- row's own open, the plates were set up after the rows had shown, so the board's first frames showed every slot empty
--- and the plates popped in together (owner bug 2026-11-24). Opened here, each instance is ready when its row opens and
--- the row's fill paints it in that same call, as a retail row draws its move in its own open. Each instance stays
--- hidden until its row shows (sync_plate); the badge slots, opened with the screen, likewise (VRFW.move_badges.sync_own_slot).
function Board.open_row_layers()
  for _, hung in ipairs(ROW_HUNG_LAYERS) do
    for row = hung.first, Board.ROWS - 1 do
      open_layer(hung.layer, row)
    end
  end
  open_layer(Board.MIX_LOCK_LAYER, 0)
end

function Board.init()
  Board.closing = false
  spirit_half = 0
  shown.chara = -1
  for _, wanted_rows in pairs(plate_wanted) do
    for row in pairs(wanted_rows) do
      wanted_rows[row] = nil
    end
  end
  for row in pairs(row_open) do
    row_open[row] = nil
  end
  rows_covered = false
  VRFW.skill_board_lock.read()
  Board.host_init()
end

function Board.step()
  Board.step_action()
end
