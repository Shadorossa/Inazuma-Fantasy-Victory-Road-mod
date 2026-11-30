-- The role medal part of victoryroaddeluxe_skill_board_menu, ported from CharacterReforged's skill table: the ability
-- board's coach / manager slot drawn small above the player card. It only shows the role (owner 2026-11-30): the team
-- slot gives it (Characters/PlayerSets/Scripts/board_role.lua), so it takes no focus and opens no picker; it is drawn
-- again for each player the board shows (CMND_VICTORYROADDELUXE_GET_ROLE). The medal hangs on the large card's free attach point (Board.hang_on_card), so the
-- engine carries it through the card's open and L1 / R1 animations; the script sets its place on the card only at its
-- events. Layout: player_sets_layout.toml [medal] and [roles].
-- The part runs as its own function so its locals do not count against the screen chunk's 200.
local function role_medal_part()
  local S = Board.SETS
  local L, M, R = S.layers, S.medal, S.roles
  -- VRFW.commands is filled after the chunk loads: its commands are read where they are called.
  local CMD = {
    GET_ROLE = @crc:CMND_VICTORYROADDELUXE_GET_ROLE@,
    LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
    PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@,
    LOCAL_POSITION = @crc:CMND_SET_LAYER_LOCAL_POS@,     -- (layer, x, y, z, instance)
    LOCAL_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,      -- (layer, x, y, z, instance)
    MESH_POSE = @crc:CMND_GET_MESH_POSE@,                -- (layer, instance, node) -> x, y, z, found (layer-local, y up)
    MESH = @crc:CMND_SET_MESH_VISIBLE@,
    CURSOR = @crc:CMND_SET_CURSOR_LOCATOR@,              -- the medal's own cursor locator: kept off (it takes no focus)
  }
  -- The medal's place on the card (card pixels from its free attach point, y up), whether it was placed, the shift it
  -- was placed for and the card frame's top it stands on.
  local medal = {placed = false, x = nil, y = nil, shift = nil, top = nil, covered = false}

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
    medal.placed, medal.covered = false, false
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
