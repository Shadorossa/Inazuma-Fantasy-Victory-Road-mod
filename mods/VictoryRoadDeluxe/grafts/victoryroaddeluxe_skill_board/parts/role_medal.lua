-- The role medal part of victoryroaddeluxe_skill_board_menu, ported from CharacterReforged's skill table: the ability
-- board's coach / manager slot drawn small above the player card. Pointing at it lights it and names the role; a click
-- (or Enter on it, or L2 on the board) opens the role picker, whose pick goes through CMND_VICTORYROADDELUXE_SET_ROLE
-- (Framework/Scripts/PlayerSets/board_role.lua). The medal hangs on the large card's free attach point (Board.hang_on_card), so the
-- engine carries it through the card's open and L1 / R1 animations; the script sets its place on the card only at its
-- events. Layout: player_sets_layout.toml [medal] and [roles].
-- The part runs as its own function so its locals do not count against the screen chunk's 200.
local function role_medal_part()
  local S = Board.SETS
  local L, M, R, K = S.layers, S.medal, S.roles, S.keys
  -- VRFW.commands is filled after the chunk loads: its commands are read where they are called.
  local CMD = {
    GET_ROLE = @crc:CMND_VICTORYROADDELUXE_GET_ROLE@,
    LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
    PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@,
    LOCAL_POSITION = @crc:CMND_SET_LAYER_LOCAL_POS@,     -- (layer, x, y, z, instance)
    LOCAL_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,      -- (layer, x, y, z, instance)
    MESH_POSE = @crc:CMND_GET_MESH_POSE@,                -- (layer, instance, node) -> x, y, z, found (layer-local, y up)
    MESH = @crc:CMND_SET_MESH_VISIBLE@,
    CURSOR = @crc:CMND_SET_CURSOR_LOCATOR@,
  }
  local TEXT = {
    GUIDE = @crc:VictoryRoadDeluxe.RoleGuide@, TITLE = @crc:VictoryRoadDeluxe.RoleTitle@,
    NOW = @crc:VictoryRoadDeluxe.RoleNow@, FAILED = @crc:VictoryRoadDeluxe.RoleFailed@,
    NO_RECORD = @crc:VictoryRoadDeluxe.RoleNoRecord@, SERVICE_MISSING = @crc:VictoryRoadDeluxe.PlayerSetServiceMissing@,
    NEED_MATCHES = @crc:basicqol_role_need_matches@,
  }
  local STATUS = {OK = 1, NO_RECORD = -5, NEED_MATCHES = -10}
  -- The medal's place on the card (card pixels from its free attach point, y up), whether it was placed, the shift it
  -- was placed for and the card frame's top it stands on.
  local medal = {placed = false, x = nil, y = nil, shift = nil, top = nil, covered = false, hover = false}

  local function text(id, value)
    return Board.sets_text(id, value)
  end

  -- The shown player's role (0 none, 1 coach, 2 manager, 3 another badge); -5 without a saved record, -1 when off.
  local function role()
    local ok, r = pcall(VRFW.host.command, CMD.GET_ROLE, chara)
    return (ok and type(r) == "number") and r or -1
  end

  local function show()
    funcLuaMenuCommand(CMD.LAYER_VISIBLE, L.medal, 0, medal.placed and not medal.covered)
  end

  -- The top of the card's frame in the card's own pixels (y up): the highest frame node its layout has, nil while the
  -- card's layout is not loaded (the card's setup places the medal again).
  local function card_top()
    local top = nil
    for _, node in ipairs(M.card_top_nodes) do
      local ok, _, y, _, found = VRFW.host.try_menu_command(CMD.MESH_POSE, L.card, 0, node)
      if ok and found ~= false and type(y) == "number" and (top == nil or y > top) then
        top = y
      end
    end
    return top
  end

  -- Places the medal above the card's frame, Board.medal_shift() px right of the card's middle, when the shift or the
  -- frame's top changed. The plate is centred on the medal layer's origin, so that origin is the plate's centre.
  local function place()
    local shift = Board.medal_shift()
    medal.top = medal.top or card_top()
    if medal.top == nil or (medal.placed and shift == medal.shift) then
      return
    end
    medal.shift = shift
    medal.x, medal.y = shift, medal.top + M.gap + M.plate_half * M.scale
    funcLuaMenuCommand(CMD.LOCAL_POSITION, L.medal, medal.x, medal.y, 0, 0)
    local first = not medal.placed
    medal.placed = true
    if first then
      show()
    end
    Board.medal_moved()
  end

  --- The medal row's width changed (a piece beside the medal came or went): the medal takes its new place.
  function Board.medal_shift_changed()
    pcall(place)
  end

  -- Draws the slot as the ability board draws its coach / manager piece: the plate of the role and its badge's medal.
  local function draw()
    local r = role()
    for _, locator in ipairs(M.hidden_locators) do
      funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L.medal, locator, false, 0)
    end
    funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, L.medal, M.shown_locator, true, 0)
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, L.medal, M.hidden_text, false, 0)
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L.medal, M.plate_atlas, M.plate[r + 1] or M.plate[1], M.plate_target, 0, 0)
    local item = R.items[r]
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L.medal, M.medal_atlas, item or M.medal_target, M.medal_target, 0, 0)
    funcLuaMenuCommand(CMD.MESH, L.medal, M.medal_mesh, item ~= nil, 0)
  end

  -- The refusal of the role picker for role answer `r`, or nil when the picker may open.
  local function refusal(r)
    if r == -1 then
      return text(TEXT.SERVICE_MISSING)
    elseif r < 0 then
      return text(TEXT.NO_RECORD)
    end
    return nil
  end

  local function guide_line()
    local r = role()
    return refusal(r) or text(TEXT.NOW, text(R.names[r + 1] or R.names[1]))
  end

  local function cursor(on)
    if on then
      funcLuaMenuCommand(CMD.CURSOR, L_ROW, M.cursor, Board.ROWS + 1, Board.ROWS + 1)
      funcLuaMenuCommand(CMD.CURSOR, L.medal, M.cursor, 0, 1)
    else
      funcLuaMenuCommand(CMD.CURSOR, L.medal, M.cursor, 1, 1)
      Board.show_focus()
    end
  end

  local function hover(on)
    if medal.hover == on then
      return
    end
    medal.hover = on
    cursor(on)
    if on then
      Board.sound("MOVE")
      Board.sets_guide_line(guide_line())
    end
  end

  local function role_row(k, e, selected)
    local LIST = S.list
    Board.sets_row_base(L.row, k, {name = e.name, check = e.current}, selected)
    local item = R.items[e.role]
    if item ~= nil then
      funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L.row, M.medal_atlas, item, LIST.icon_slot, 0, k)
    else
      funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L.row, M.plate_atlas, M.plate[1], LIST.icon_slot, 0, k)
    end
    funcLuaMenuCommand(CMD.MESH, L.row, LIST.icon_mesh, true, k)
  end

  local function role_focus(e)
    local description, effect = text(R.descriptions[e.role + 1]), text(R.effects[e.role + 1])
    Board.sets_panel(e.name, (description ~= "" and effect ~= "") and (description .. " " .. effect) or (description .. effect))
  end

  --- Opens the role picker for the shown player (inside the screen's action coroutine) and sets the role he picks.
  function Board.role_picker_open()
    local now = role()
    local why = refusal(now)
    if why ~= nil then
      Board.sound("REFUSED")
      VRFW.menu_input.while_off(Board.MENU, VRFW.question.notice, why)
      return
    end
    Board.sound("DECIDE")
    local list = {}
    for r = 0, R.last do
      list[#list + 1] = {role = r, name = text(R.names[r + 1]), current = r == now}
    end
    Board.header_title(text(TEXT.TITLE))
    local ok, pick = pcall(Board.sets_list, list, math.max(0, math.min(R.last, now)), {
      row = role_row, focus = role_focus, guide = text(TEXT.GUIDE),
      keys = function()
        return {{text = K.select_text, glyph = K.glyph_enter, input = K.enter, act = "pick"}}
      end,
      act = function()
        Board.sound("DECIDE")
        return "close"
      end})
    Board.header_title(nil)
    if not ok then
      error(pick, 0)
    end
    if pick >= 0 and pick ~= now then
      local status, after = Board.sets_set_role(pick)
      if status == STATUS.OK then
        Board.sound("DECIDE")
      else
        Board.sound("REFUSED")
        local message = status == STATUS.NO_RECORD and text(TEXT.NO_RECORD)
          or status == STATUS.NEED_MATCHES and text(TEXT.NEED_MATCHES, after)
          or text(TEXT.FAILED, status)
        VRFW.menu_input.while_off(Board.MENU, VRFW.question.notice, message)
      end
    end
    pcall(draw)
    update_chara_status()
  end

  Board.sets_add_zone({
    id = "role_medal",
    layer = L.medal,
    hover = hover,
    guide = guide_line,
    click = function()
      Board.run(Board.role_picker_open)
    end,
  })

  local cover_changed = Board.sets_cover_changed
  function Board.sets_cover_changed(covered)
    cover_changed(covered)
    medal.covered = covered
    show()
  end

  local setup_layer = Board.setup_layer
  function Board.setup_layer(layer, instance)
    if layer ~= L.medal then
      return setup_layer(layer, instance)
    end
    funcLuaMenuCommand(CMD.PRIORITY, layer, instance, S.priority.medal, true)
    medal.placed, medal.covered, medal.hover = false, false, false
    funcLuaMenuCommand(CMD.CURSOR, L.medal, M.cursor, 1, 1)
    funcLuaMenuCommand(CMD.LOCAL_SCALE, L.medal, M.scale, M.scale, 1, 0)
    Board.hang_on_card(L.medal)
    show()
    pcall(place)
    pcall(draw)
    return true
  end

  -- The card's setup: its layout may be another card's now (a mod's card layout), so its frame's top is read again.
  local card_set_up = Board.card_set_up
  function Board.card_set_up()
    card_set_up()
    medal.top, medal.placed = nil, false
    show()
    pcall(place)
  end

  -- A new player: the medal shows his role (until 2026-11-25 a Step compared the shown player every frame).
  local player_changed = Board.player_changed
  function Board.player_changed(...)
    player_changed(...)
    pcall(draw)
  end

  -- The card's layout answers its frame's top once it is loaded: until the medal is placed, the board's first focus
  -- events (the screen's entry) ask again.
  local show_focus = Board.show_focus
  function Board.show_focus(...)
    show_focus(...)
    if not medal.placed then
      pcall(place)
    end
  end

  -- L2 on the board opens the role picker, as Enter or a click on the medal does (its glyph stands beside the medal).
  local on_function = Board.on_function
  function Board.on_function(key_id, ...)
    if key_id == K.open_role then
      if not Board.busy() and not Board.closing then
        Board.run(Board.role_picker_open)
      end
      return
    end
    return on_function(key_id, ...)
  end

  --- How far right of the card's middle the medal stands (px); a later part that puts a piece beside it answers more.
  function Board.medal_shift()
    return 0
  end

  --- The medal plate's centre (in the card's pixels from its free attach point, y up) and half size while it shows, else
  --- nil.
  function Board.role_medal_at()
    if not medal.placed or medal.covered then
      return nil
    end
    return medal.x, medal.y, M.plate_half * M.scale
  end
end
role_medal_part()
