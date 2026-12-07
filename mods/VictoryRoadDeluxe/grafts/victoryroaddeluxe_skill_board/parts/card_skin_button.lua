-- The card skin button part of victoryroaddeluxe_skill_board_menu: right of the role medal, the key that opens VRFW's
-- card skin panel (its glyph is the game's key tag of the action VRFW.CardSkin.Open, so it follows the device: SELECT on
-- a pad, K on the keyboard) and a small card of the shown player in the look he wears, with VRFW's «Card look» label
-- under the card (docs/framework/card-skins.md). Shown only while some mod declares a card skin, the player is an owned
-- card and the game is not online; the medal row is then centred on the card (Board.medal_shift). The open key is a
-- command of the board's focus layers (Menus/player_sets.toml: CMD_VRFW_CARD_SKIN -> function [card_skin_button] open):
-- the engine sends it to OnFunction while the board has the input, and it opens the skin screen for the shown player
-- (VRFW.card_skin_menu.open) as the board's action. Its three layers
-- (the glyph, the label, the small card) hang on the large card with the medal, so their places are in the card's pixels
-- and the engine carries them with the card. Layout: player_sets_layout.toml [card_skin_button]; layers:
-- Interface/Menus/SkillBoard/player_sets.toml.
-- The part runs as its own function so its locals do not count against the screen chunk's 200.
local function card_skin_button_part()
  local S = Board.SETS
  local L, H, B = S.layers, S.key_hints, S.card_skin_button
  local CMD = {
    LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
    PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@,
    LOCAL_POSITION = @crc:CMND_SET_LAYER_LOCAL_POS@,     -- (layer, x, y, z, instance)
    LOCAL_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,      -- (layer, x, y, z, instance)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,
  }
  -- What the button shows: for which player, whether it shows, the card drawn (player, look, place), the pieces' places.
  -- `opened`: the instances the menu opened ("layer:instance"), recorded at their OnOpenLayer (Board.open_layer below).
  local state = {chara = nil, owned = false, declared = nil, card_at = nil, covered = false, on = false,
    placed = {}, opened = {}, failed = false}

  local function open(layer, instance)
    return state.opened[layer .. ":" .. instance] == true
  end

  -- The button's width from the medal plate's right edge to the card's right edge.
  local function width()
    return B.gap + B.glyph_w + B.card_gap + B.card_w
  end

  -- True while the button has something to show for the shown player.
  local function wanted(chara)
    if state.declared == nil then
      state.declared = VRFW.host.command(VRFW.commands.VRFW_CARD_SKIN_DECLARED) == true
    end
    if not state.declared or state.covered or VRFW.online_play() or type(chara) ~= "number" or chara == 0 then
      return false
    end
    if state.chara ~= chara then
      state.chara = chara
      state.owned = type(VRFW.host.command(VRFW.commands.VRFW_CARD_SKIN_LIST, chara)) == "table"
    end
    return state.owned
  end

  -- The key of what instance `instance` of `layer` was last given (`what`: "on" or "at"). Layer names and card handles
  -- are 32-bit unsigned values, beyond the game Lua's %d (a 32-bit signed long), so keys are joined, never %d-formatted.
  local function placed_key(layer, instance, what)
    return layer .. ":" .. instance .. ":" .. what
  end

  -- Shows or hides instance `instance` of `layer`, once per change.
  local function show(layer, instance, on)
    local key = placed_key(layer, instance, "on")
    if open(layer, instance) and state.placed[key] ~= on then
      state.placed[key] = on
      funcLuaMenuCommand(CMD.LAYER_VISIBLE, layer, instance, on)
    end
  end

  -- Puts instance `instance` of `layer` at (x, y), once per change.
  local function place(layer, instance, x, y)
    local key = placed_key(layer, instance, "at")
    local at = string.format("%.1f,%.1f", x, y)
    if open(layer, instance) and state.placed[key] ~= at then
      state.placed[key] = at
      funcLuaMenuCommand(CMD.LOCAL_POSITION, layer, x, y, 0, instance)
    end
  end

  local function hide()
    show(L.skin_key, 0, false)
    show(L.skin_label, 0, false)
    show(L.skin_card, 0, false)
    state.on = false
  end

  -- The small card in the look the player wears: the player's card (VRFW.player_card.draw_owned: the card object of the
  -- layer, which a mod's card layout may give; the card commands draw the worn look's frame and its rarity frame
  -- effect), drawn again when the player, its place or his look changes. The card's y is passed negated: draw_owned
  -- takes y down (its place is in the large card's pixels, y up).
  local function draw_card(chara, cx, cy)
    if not open(L.skin_card, 0) then
      return
    end
    local at = chara .. ":" .. tostring(VRFW.card_style.drawn_look(chara)) .. ":" .. string.format("%.1f,%.1f", cx, cy)
    if state.card_at ~= at then
      state.card_at = at
      VRFW.player_card.draw_owned(L.skin_card, 0, chara, cx, -cy, B.card_size, {priority = S.priority.skin_card})
    end
  end

  local function draw()
    local chara = Board.chara()
    local was_on = state.on
    local mx, my, half = Board.role_medal_at()
    if mx == nil or not wanted(chara) then
      if state.on then
        hide()
      end
    else
      local glyph_x = mx + half + B.gap + B.glyph_w / 2
      local card_x = glyph_x + B.glyph_w / 2 + B.card_gap + B.card_w / 2
      place(L.skin_key, 0, glyph_x - H.glyph_centre[1], my - H.glyph_centre[2])
      local s = B.label_scale
      place(L.skin_label, 0, card_x - H.text_centre[1] * s, my + B.label_dy - H.text_centre[2] * s)
      draw_card(chara, card_x, my)
      show(L.skin_key, 0, true)
      show(L.skin_label, 0, true)
      show(L.skin_card, 0, true)
      state.on = true
    end
    -- The button came or went: the medal row is centred again (the medal moves, and this button follows it).
    if state.on ~= was_on then
      Board.medal_shift_changed()
    end
  end

  -- The medal row (the room left of the medal, the medal, this button) centred where the medal stood alone.
  function Board.medal_shift()
    if not state.on then
      return 0
    end
    return -(width() - S.medal.left_room) / 2
  end

  local function own_layer(layer)
    return layer == L.skin_key or layer == L.skin_label or layer == L.skin_card
  end

  -- Forgets what instance `instance` of `layer` was given: its setup and its open start it again.
  local function forget(layer, instance)
    state.placed[placed_key(layer, instance, "at")] = nil
    state.placed[placed_key(layer, instance, "on")] = false
    if layer == L.skin_card then
      state.card_at = nil
    end
  end

  local setup_layer = Board.setup_layer
  function Board.setup_layer(layer, instance)
    if own_layer(layer) then
      state.opened[layer .. ":" .. instance] = false
    end
    if layer == L.skin_card then
      funcLuaMenuCommand(CMD.PRIORITY, layer, instance, S.priority.skin_card, true)
      funcLuaMenuCommand(CMD.LAYER_VISIBLE, layer, instance, false)
      VRFW.player_card.forget(layer, instance)
      Board.hang_on_card(layer)
      forget(layer, instance)
      pcall(draw)
      return true
    end
    if layer ~= L.skin_key and layer ~= L.skin_label then
      return setup_layer(layer, instance)
    end
    Board.key_hint_setup(layer, instance)
    if layer == L.skin_key then
      funcLuaMenuCommand(CMD.TEXT, layer, H.glyph_node, VRFW.card_skin_menu.glyph(), instance)
    else
      funcLuaMenuCommand(CMD.TEXT, layer, H.words_node, Board.text(B.label_text), instance)
      funcLuaMenuCommand(CMD.LOCAL_SCALE, layer, B.label_scale, B.label_scale, 1, instance)
    end
    Board.hang_on_card(layer)
    forget(layer, instance)
    pcall(draw)
    return true
  end

  -- The open of one of the button's instances: the button draws as at a player change, so the screen's first open
  -- shows it. Until 2026-11-28 it drew only before its layers' open (the medal's place comes with the board's first
  -- focus, before the group's layers open) and stayed hidden until the first L1 / R1.
  local open_layer = Board.open_layer
  function Board.open_layer(layer, instance)
    if not own_layer(layer) then
      return open_layer(layer, instance)
    end
    state.opened[layer .. ":" .. instance] = true
    forget(layer, instance)
    pcall(draw)
    return true
  end

  -- The shown player's card look changed (a wear on the skin screen): the board draws him again in it.
  local LOOK_OWNER = "VictoryRoadDeluxe.skill_board.card_look"
  local function look_changed(handle)
    if handle == Board.chara() then
      Board.look_changed()
    end
  end

  -- The open key (the board's function [card_skin_button] open): the skin screen of the shown player, as the board's
  -- action, with the board's input off under it (no cursor or player switch under the screen). Nothing while the button
  -- has nothing to offer (no skin declared, not an owned card, online, the rows covered by a list or the training).
  local on_function = Board.on_function
  function Board.on_function(key, ...)
    if key ~= B.open then
      return on_function(key, ...)
    end
    local chara = Board.chara()
    if Board.busy() or Board.closing or not wanted(chara) then
      return
    end
    -- A wear on the skin screen redraws the shown player's look on the board, header included (event, once a wear).
    VRFW.card_style.on_look_change(LOOK_OWNER, look_changed)
    Board.run(VRFW.menu_input.while_off, Board.MENU, VRFW.card_skin_menu.open, chara)
  end

  local cover_changed = Board.sets_cover_changed
  function Board.sets_cover_changed(cover)
    cover_changed(cover)
    state.covered = cover
    pcall(draw)
  end

  -- The button follows the board's events, never a frame: a player change, the end of an action, the role medal's
  -- move, the rows' cover (above) and the setup and open of its instances (Board.setup_layer, Board.open_layer above). Until 2026-11-24 a Step
  -- drew it every frame.
  local function draw_safely()
    local ok, err = pcall(draw)
    if not ok and not state.failed then
      state.failed = true
      Board.log("card skin button failed", tostring(err))
    end
  end
  for _, name in ipairs({"player_changed", "action_ended", "medal_moved"}) do
    local inner = Board[name]
    Board[name] = function(...)
      inner(...)
      draw_safely()
    end
  end
end
card_skin_button_part()
