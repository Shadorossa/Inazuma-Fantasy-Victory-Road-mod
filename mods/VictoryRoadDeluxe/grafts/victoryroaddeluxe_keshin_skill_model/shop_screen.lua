-- shop_menu_buy: what is the item shops' own in the look of «Habilidades» (shop_screen.toml; the narrow list, the cards and
-- the models are the blocks before this one). Last block: its wraps are the outermost.
-- * The focused row's card is the game's fill inside UpdateSkillDetailWindow (shop_fill.lua) with the move its item grants,
--   so the shared blocks show its model, its description and its boxes; the shop fills its aura cards with the item, the
--   shared blocks read moves: the item is turned into its move on the way.
-- * An item without a model keeps the game's card at the game's place, and nothing stands in the middle; a ball turns
--   there in 3D.
-- * A strip with how many the player owns, how many are equipped and the price, filled by the game's own item fill
--   (FILL_ITEM through the number names set at the layer's setup); the held tokens at the top right.
-- * While the tokens have the focus the game's token card shows alone.
-- Event-driven: the card fill, the token focus, a tab left empty. No engine call while the chunk loads.
--@lib vrfw_model_view.lua#ModelView
--@lib vrfw_model_view.lua#Turntable
do
  local W = VictoryRoadDeluxe.skill_screen
  local G = @SHOP@
  local STRIP, TOKENS, BALL = G.strip, G.tokens, G.ball
  local INFO, CARDS = VictoryRoadDeluxe.skill_info, VictoryRoadDeluxe.skill_card
  local C = {
    VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,             -- (layer, instance, on)
    POS = @crc:CMND_SET_LAYER_LOCAL_POS@,               -- (layer, x, y, z, instance)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,             -- (layer, text node, string, instance)
    MESH = @crc:CMND_SET_MESH_VISIBLE@,                 -- (layer, mesh, on, instance)
    FILL_ITEM = 4198834685,                             -- (layer, instance, item): the game's fill of an item's card by
                                                        -- the names MENU_DEF gave the instance (icon, numbers)
  }
  -- the value cell's parts (shop_3d.toml: the shop's token plate without its plate)
  local N = {
    ICON = @crc:_icon_token_dmy01@, ICON_SLOT = @crc:icon_token_dmy01@, NUMBER = @crc:num_token01_04@,
    ROW_NAMES = { @crc:_text_coach01_on@, @crc:_text_coach01_off@ },
    NUMBER_AT = @crc:_num_token01@, TEXT = @crc:_text_token01@, PLATE = @crc:_fs_win_base01@,
  }
  local AXIS = { X = 0, Y = 1 }
  local CELL = { ITEM = 0, KINDS = 3, TOKEN = 4 }        -- GetShopListItemInfo (cell, row[, index])
  local BALLOON = @crc:team00_30_p1_balloon@             -- the item's text under the game's aura card
  local PLATE, VALUE = VRFW.crc32(STRIP.plate), VRFW.crc32(STRIP.cell)
  -- the instances of the value layer: the numbers of the strip, the prices, the ball's flat picture
  local OWNED, EQUIPPED, PRICE = 0, 1, 2
  local LARGE = PRICE + STRIP.most_prices
  local PAINT = "VictoryRoadDeluxe.shop_screen"
  local log = VRFW.logger.new("VictoryRoadDeluxe shop_screen")
  local KIT_CATEGORY = {}
  for _, category in ipairs(G.kit_categories) do
    KIT_CATEGORY[category] = true
  end

  -- What is focused on this opening: row = the arguments of the last row's fill, tokens = the tokens have the focus,
  -- filling = a row's fill runs, guide = the button guide is the list's, view = the armour prompt it was drawn with.
  local st = {}

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  local function guarded(why, f, ...)
    local ok, err = pcall(f, ...)
    if not ok then
      log(why, "failed:", tostring(err))
    end
  end

  -- The move item `item` grants, 0 when it grants none.
  local function move_of(item)
    local move = type(item) == "number" and item ~= 0 and VRFW.host.command(VRFW.commands.ITEM_TO_SKILL, item) or 0
    return type(move) == "number" and move or 0
  end

  -- ---------------------------------------------------------------- the strip and the ball's flat picture

  local function place(layer, inst, x, y)
    menu(C.POS, layer, x, -y, 0, inst)
  end

  -- Paints instance `inst` of the value layer with `fn(inst)` (now, or once it is set up) and shows it.
  local function show_value(inst, fn)
    VRFW.paint.on(VALUE, inst, PAINT, function(_, i)
      fn(i)
    end)
    VRFW.paint.show(VALUE, inst, true)
  end

  local function hide_value(inst)
    VRFW.paint.off(VALUE, inst, PAINT)
    VRFW.paint.show(VALUE, inst, false)
  end

  local function digits(value)
    return #tostring(math.max(0, math.floor(value)))
  end

  -- Cell `inst` (from 0) of the strip whose middle is `middle` and which shows `prices` prices: on one line, centred in
  -- the cell, its label (nil: none), `icon` px of icon and a number of `count` digits.
  local function lay_cell(inst, prices, middle, label, icon, count)
    local wide = STRIP.size[1] / (PRICE + 1 + (prices - 1) * STRIP.more_price)
    local width = inst > PRICE and wide * STRIP.more_price or wide
    local left = math.min(inst, PRICE + 1) * wide + math.max(0, inst - PRICE - 1) * width
    place(VALUE, inst, middle[1] - STRIP.size[1] / 2 + left + width / 2, middle[2])
    local text, label_width = "", 0
    menu(VRFW.commands.TEXT_STYLE, VALUE, inst, N.TEXT, VRFW.crc32(STRIP.style))
    if label ~= nil then
      text = VRFW.host.text(label)
      label_width = (VRFW.text_fold.measure(VALUE, inst, N.TEXT, text) or #text * STRIP.letter) + STRIP.label_gap
    end
    menu(C.TEXT, VALUE, N.TEXT, text, inst)
    local icon_width = icon > 0 and icon + STRIP.icon_gap or 0
    local x = -(label_width + icon_width + count * STRIP.digit) / 2
    menu(VRFW.commands.NODE_POSITION, VALUE, inst, N.TEXT, AXIS.X, x)
    menu(VRFW.commands.NODE_SIZE, VALUE, inst, N.ICON, icon, icon)
    menu(VRFW.commands.NODE_POSITION, VALUE, inst, N.ICON, AXIS.X, x + label_width)
    menu(VRFW.commands.NODE_POSITION, VALUE, inst, N.NUMBER_AT, AXIS.X, -x)
    menu(VRFW.commands.PRIM_VISIBLE, VALUE, inst, N.NUMBER, true)
  end

  -- What the row costs: { { token, amount }, … }, at most [strip] most_prices.
  local function prices_of(row)
    local kinds = tonumber((GetShopListItemInfo(CELL.KINDS, row))) or 0
    local out = {}
    for i = 0, math.min(kinds, STRIP.most_prices) - 1 do
      local there, token, amount = GetShopListItemInfo(CELL.TOKEN, row, i)
      if there == true and type(token) == "number" and type(amount) == "number" then
        out[#out + 1] = { token = token, amount = amount }
      end
    end
    return out
  end

  local function hide_strip()
    VRFW.paint.show(PLATE, 0, false)
    for inst = OWNED, LARGE - 1 do
      hide_value(inst)
    end
  end

  local function show_strip(item, middle)
    VRFW.paint.on(PLATE, 0, PAINT, function()
      VictoryRoadDeluxe.keshin_passive_box.dress_copy(PLATE, {}, {}, true)
      place(PLATE, 0, middle[1], middle[2])
      menu(VRFW.commands.NODE_SIZE, PLATE, 0, N.PLATE, STRIP.size[1], STRIP.size[2])
      menu(VRFW.commands.NODE_POSITION, PLATE, 0, N.PLATE, AXIS.X, -STRIP.size[1] / 2)
      menu(VRFW.commands.NODE_POSITION, PLATE, 0, N.PLATE, AXIS.Y, STRIP.size[2] / 2)
    end)
    VRFW.paint.show(PLATE, 0, true)
    local row = menu(VRFW.commands.FOCUSED_ROW, W.list)
    local prices = prices_of(type(row) == "number" and row or nil)
    local owned = tonumber((VRFW.host.command(VRFW.commands.GET_ITEM_NUM, item))) or 0
    -- the equipped count is known to the game's fill only: its number is placed as one of two digits
    for inst, count in pairs({ [OWNED] = digits(owned), [EQUIPPED] = 2 }) do
      show_value(inst, function()
        menu(C.FILL_ITEM, VALUE, inst, item)
        lay_cell(inst, #prices, middle, inst == OWNED and STRIP.owned or STRIP.equipped, 0, count)
      end)
    end
    for i = 1, STRIP.most_prices do
      local inst, price = PRICE + i - 1, prices[i]
      if price == nil then
        hide_value(inst)
      else
        show_value(inst, function()
          lay_cell(inst, #prices, middle, i == 1 and STRIP.price or nil, STRIP.icon, digits(price.amount))
          menu(VRFW.commands.SET_ITEM_ICON, VALUE, inst, N.ICON, N.ICON_SLOT, price.token)
          menu(C.MESH, VALUE, N.ICON, true, inst)
          menu(VRFW.commands.PRIM_VALUE, VALUE, inst, menu(VRFW.commands.PRIM_INDEX, VALUE, inst, N.NUMBER), price.amount)
        end)
      end
    end
  end

  -- The flat picture of the ball `item`, in the ball's place.
  local function show_picture(item)
    local size = BALL.picture
    show_value(LARGE, function()
      place(VALUE, LARGE, BALL.place[1], BALL.place[2])
      menu(VRFW.commands.NODE_SIZE, VALUE, LARGE, N.ICON, size, size)
      menu(VRFW.commands.NODE_POSITION, VALUE, LARGE, N.ICON, AXIS.X, -size / 2)
      menu(VRFW.commands.NODE_POSITION, VALUE, LARGE, N.ICON, AXIS.Y, size / 2)
      menu(VRFW.commands.PRIM_VISIBLE, VALUE, LARGE, N.NUMBER, false)
      menu(VRFW.commands.TEXT_VISIBLE, VALUE, N.TEXT, false, LARGE)
      menu(VRFW.commands.SET_ITEM_ICON, VALUE, LARGE, N.ICON, N.ICON_SLOT, item)
      menu(C.MESH, VALUE, N.ICON, true, LARGE)
    end)
  end

  -- ---------------------------------------------------------------- the ball in 3D

  local SHADOW = VRFW.crc32(BALL.shadow.layer)
  -- item -> its ball (CMND_VRFW_BALL_LIST), and the 3D view (VictoryRoadDeluxe.ball_model), made for the first ball
  local balls, view = nil, nil

  local function ball_of(item)
    if balls == nil then
      balls = {}
      local list = VRFW.host.command(VRFW.commands.VRFW_BALL_LIST)
      for _, ball in ipairs(type(list) == "table" and list or {}) do
        balls[VRFW.ids.unsigned(ball.item)] = ball
      end
    end
    return balls[VRFW.ids.unsigned(item)]
  end

  local function show_shadow()
    VRFW.paint.on(SHADOW, 0, PAINT, function(layer, inst)
      local K, s = VRFW.screen_kit, BALL.shadow
      menu(K.C.SPRITE, layer, VRFW.crc32(s.atlas), VRFW.crc32(s.sprite), K.QUAD_SLOT, 0, inst)
      menu(K.C.SCALE, layer, s.size[1] / K.QUAD_SIDE, s.size[2] / K.QUAD_SIDE, 1, inst)
      menu(K.C.POS, layer, s.place[1], -s.place[2], 0, inst)
    end)
    VRFW.paint.show(SHADOW, 0, true)
  end

  -- `ball` in 3D, its icon until the model stands.
  local function show_ball(ball, item)
    if view == nil then
      local layer = VRFW.crc32(BALL.layer)
      menu(VRFW.commands.OPEN_LAYER, layer, 0)
      view = VictoryRoadDeluxe.ball_model({ layer = layer, wait = BALL.wait, log = log, keys = false,
        place = { x = BALL.place[1], y = BALL.place[2], w = BALL.place[3] },
        changed = function(on)
          if on then
            hide_value(LARGE)
          end
        end })
    end
    show_picture(item)
    show_shadow()
    st.ball = true
    view.ask(ball)
  end

  -- Puts the ball away (`free`: its slot too); the game draws the team's ball again.
  local function drop_ball(free)
    if view ~= nil and free then
      view.release()
    elseif view ~= nil and st.ball then
      view.hide()
    end
    if st.ball then
      st.ball = nil
      VRFW.paint.show(SHADOW, 0, false)
      VRFW.host.command(VRFW.commands.VRFW_BALL_PREVIEW)
    end
  end

  -- frame-calls: the ball's build and its turn, only while a ball shows, builds or is freed
  VRFW.host.wrap("Step", function(game_step)
    return function(...)
      if view ~= nil and view.busy() then
        guarded("ball", view.step)
      end
      if game_step ~= nil then
        return game_step(...)
      end
    end
  end)

  -- ---------------------------------------------------------------- the card fill

  -- The guide names the armour key only for a keshin that has one: drawn again when the row changed that.
  local function refresh_guide()
    local K = VictoryRoadDeluxe.keshin_skill_model
    local view = K.has_armour(false) and 1 or K.has_armour(true) and 2 or 0
    if st.guide and view ~= st.view and type(UpdateButtonGuide) == "function" then
      UpdateButtonGuide(true)
    end
  end

  -- Shows no row: no model, no box, no strip; `fill` draws what shows instead.
  local function show_nothing(fill)
    hide_strip()
    hide_value(LARGE)
    drop_ball()
    W.card_bottom = nil
    return UpdateSkillDetailWindow(0, fill)
  end

  local function nothing() end

  -- The focused row: `fill` is the game's fill of its card. A row of the spirit shops (`spirit`) keeps the game's own page.
  local function show_row(fill, item, category, spirit)
    if type(item) ~= "number" or item == 0 or (type(spirit) == "number" and spirit ~= 0 and not KIT_CATEGORY[category]) then
      return show_nothing(fill)
    end
    local move = move_of(item)
    local aside = INFO.first(STRIP.aside_tests, move) ~= nil
    W.card_bottom = not aside and G.card_bottom or nil
    local r = table.pack(UpdateSkillDetailWindow(move, fill))
    local kind = CARDS.kind(move)
    if kind ~= nil or aside then
      -- the top card shows the move's description where the game's balloon would cover the boxes
      menu(C.VISIBLE, BALLOON, 0, false)
    end
    guarded("strip", show_strip, item, aside and STRIP.aside or kind ~= nil and STRIP.place or STRIP.under_card)
    local ball = ball_of(item)
    if ball ~= nil then
      guarded("ball", show_ball, ball, item)
    else
      drop_ball()
      hide_value(LARGE)
    end
    guarded("guide", refresh_guide)
    return table.unpack(r, 1, r.n)
  end

  VRFW.host.wrap("UpdateSelectItemInfo", function(game_select)
    return function(row, item, category, spirit, ...)
      if not W.on() then
        return game_select(row, item, category, spirit, ...)
      end
      local args = table.pack(row, item, category, spirit, ...)
      st.row, st.tokens = args, false
      local filling = st.filling
      st.filling = true
      local r = table.pack(pcall(show_row, function()
        return game_select(table.unpack(args, 1, args.n))
      end, item, category, spirit))
      st.filling = filling
      if not r[1] then
        error(r[2], 0)
      end
      return table.unpack(r, 2, r.n)
    end
  end)

  -- The shop gives its aura card's fill the item; the shared blocks (and the game's fill, which takes either) get its move.
  VRFW.host.wrap("UpdateAuraSkillDetailInfo", function(game_fill)
    return function(item, ...)
      local move = W.on() and move_of(item) or 0
      return game_fill(move ~= 0 and move or item, ...)
    end
  end)

  -- The tokens take the focus: only the game's token card. Back on the list the row's card is filled again (the game shows
  -- it as it was, which the shared blocks no longer do).
  VRFW.host.wrap("ChangeFocusTokenItem", function(game_change)
    return function(on, ...)
      if W.on() and on == true and not st.tokens then
        st.tokens = true
        guarded("tokens", show_nothing, nothing)
      end
      local r = table.pack(game_change(on, ...))
      if on == false and st.tokens and not st.filling and st.row ~= nil then
        st.tokens = false
        guarded("back on the list", UpdateSelectItemInfo, table.unpack(st.row, 1, st.row.n))
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("OnChangeFocus", function(game_focus)
    return function(layer, ...)
      local r = table.pack(game_focus(layer, ...))
      if layer == W.tab and W.on() then
        local rows = menu(VRFW.commands.LIST_COUNT, W.list)
        if type(rows) ~= "number" or rows <= 0 then
          guarded("empty tab", show_nothing, nothing)
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("UpdateButtonGuide", function(game_guide)
    return function(list, ...)
      local K = VictoryRoadDeluxe.keshin_skill_model
      st.guide = list == true
      st.view = K.has_armour(false) and 1 or K.has_armour(true) and 2 or 0
      return game_guide(list, ...)
    end
  end)

  -- A drawn row of an aura move names it whole, as «Habilidades» does (the shop writes a short name). Before the game's own
  -- step, so a locked row's sentence (VRFW.shop_locks, on the same step) stays over it.
  VRFW.host.wrap("SetupGrayout", function(game_shade)
    return function(layer, inst, ...)
      if layer == W.row and W.on() then
        local _, _, _, _, _, item = VRFW.host.command(VRFW.commands.VRFW_SHOP_LOCKED, inst, GetShopId())
        local move = move_of(item)
        local name = INFO.is_aura(move) and INFO.get(move, INFO.FIELD.name) or nil
        if name ~= nil then
          name = VRFW.host.command(VRFW.commands.SKILL_NAME, name)
          for _, node in ipairs(N.ROW_NAMES) do
            menu(C.TEXT, layer, node, name, inst)
          end
        end
      end
      return game_shade(layer, inst, ...)
    end
  end)

  -- ---------------------------------------------------------------- the layers

  -- The names by which the game's item fill finds the parts of the strip's owned and equipped cells.
  local function name_parts(inst)
    MENU_DEF.NameSettingBegin(VALUE, inst)
    MENU_DEF.AddName("mesh_iconmesh", "_icon_token_dmy01")
    MENU_DEF.AddName("tex_iconmesh", "icon_token_dmy01")
    MENU_DEF.AddName(inst == OWNED and "num_inv_stock" or "num_equipment", "num_token01_04")
    MENU_DEF.NameSettingEnd()
  end

  local function hide_parts(layer, parts)
    for _, part in ipairs(parts) do
      menu(C.MESH, layer, VRFW.crc32(part), false, 0)
    end
  end

  local TOKEN_LIST, BACKGROUND = VRFW.crc32(TOKENS.layer), VRFW.crc32(TOKENS.background.layer)

  VRFW.host.wrap("OnSetupLayer", function(game_setup)
    return function(layer, inst, ...)
      if layer == VALUE and (inst == OWNED or inst == EQUIPPED) then
        guarded("names", name_parts, inst)
      end
      local r = table.pack(game_setup(layer, inst, ...))
      if layer == TOKEN_LIST and W.on() then
        for i, node in ipairs(TOKENS.nodes) do
          menu(VRFW.commands.NODE_POSITION, layer, 0, VRFW.crc32(node), AXIS.X, TOKENS.places[i][1])
          menu(VRFW.commands.NODE_POSITION, layer, 0, VRFW.crc32(node), AXIS.Y, -TOKENS.places[i][2])
        end
        hide_parts(layer, TOKENS.hide)
      elseif layer == BACKGROUND and W.on() then
        hide_parts(layer, TOKENS.background.hide)
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      st = {}
      W.card_bottom = nil
      if W.on() then
        VRFW.shop_row.set(G.row)
      end
      return game_init(...)
    end
  end)

  -- The way out: the shared blocks free the model and put their boxes away at every back, the strip and the icon go with
  -- them. A back that stays in the shop (rows chosen with X let go: the game's own back does not run) fills the card again.
  local leaving = false
  VRFW.host.on(VRFW.host.stem(), "OnBack", { id = "VictoryRoadDeluxe.shop_screen_leaving", phase = "around",
    priority = math.huge,
    fn = function(nxt, ...)
      local r = table.pack(nxt(...))
      leaving = r[1] ~= nil
      return table.unpack(r, 1, r.n)
    end })

  VRFW.host.wrap("OnBack", function(game_back)
    return function(...)
      if not W.on() or st.row == nil then
        return game_back(...)
      end
      leaving = false
      hide_strip()
      hide_value(LARGE)
      drop_ball(true)
      local r = table.pack(game_back(...))
      if not leaving and not st.tokens then
        guarded("stay", UpdateSelectItemInfo, table.unpack(st.row, 1, st.row.n))
      end
      return table.unpack(r, 1, r.n)
    end
  end)
end
