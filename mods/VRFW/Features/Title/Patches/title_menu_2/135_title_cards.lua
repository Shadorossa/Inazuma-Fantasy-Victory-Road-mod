-- VRFW.title_cards: the mods' cards beside the game's «Información» card on the main menu (title_card.toml,
-- docs/framework/title-card.md): their pictures, word and key, a click on one of them, and its key. The click and the
-- keys reach the title only as command rows, so nothing runs between presses.
if VRFW.title_cards == nil then
  local crc32, C = VRFW.crc32, VRFW.commands
  local MENU = "title_menu_2"
  local W = {
    PILL = crc32("title02_06_information_banner"),   -- the layer the cards hang on
    ANCHOR = "left",                                 -- the pill layer's align (the game's; VRFW.title_cards.anchor)
    CLICK = crc32("vrfw_title_card_click"),
    CENTRE = crc32("_pos_base01"),                   -- a card's centre, a layout's origin
    PICTURE = crc32("info_img_dmy01"), WORD = crc32("_info_gtxt_dmy01"),   -- the word: its quad and its slot
    BADGE = crc32("info_banner_badge01"), ICON = crc32("info_banner_icon01"),
    BLANK = { crc32("_text_banner_title01"), crc32("_text_banner_mes01"), crc32("_text_mes_under01") },
    KEYS_ATLAS = crc32("#/menu/55_information/info01/vrfw_title_card/vrfw_title_card.g4tx"),
    KEYS = {
      right = { mesh = crc32("_info_banner_base01_key_right"), slot = crc32("vrfw_title_card_key_right_slot"),
        text = crc32("_text_key_right01"), sprite = "vrfw_title_card_key_right", way = 1 },
      left = { mesh = crc32("_info_banner_base01_key_left"), slot = crc32("vrfw_title_card_key_left_slot"),
        text = crc32("_text_key_left01"), sprite = "vrfw_title_card_key_left", way = -1 },
    },
    OFF = "_off",                                    -- the ending of a picture's grey twin
    cards = {},                                      -- in the order they were added
    by_layer = {}, by_press = {},                    -- card layer / key function -> card
    zones = {},                                      -- in the order a click asks them
  }
  --- Advanced: Namespace of the mods' cards on the main menu.
  VRFW.title_cards = {}
  local log = VRFW.logger.new("title_cards")
  local menu = VRFW.host.menu_command

  local function size(name)
    return VRFW.host.config("VRFW", "title_cards." .. name, "number")
  end

  local function is_open(card)
    return card.opens == nil or card.opens() == true
  end

  -- The sprite of a card's picture now.
  local function picture_of(card)
    if type(card.picture) == "function" then
      return card.picture()
    end
    return card.picture
  end

  -- Every picture before the layer's setup draws it: a texture slot with no picture closes the game.
  VRFW.paint.before_setup("VRFW.title_cards", function(layer, instance)
    local card = W.by_layer[layer]
    if card == nil then
      return
    end
    local ending = is_open(card) and "" or W.OFF
    local function put(sprite, slot, atlas)
      if sprite ~= nil then
        menu(C.SET_SPRITE, layer, crc32(atlas or card.atlas), crc32(sprite .. ending), slot, 0, instance)
      end
    end
    local picture = picture_of(card)
    put(picture, W.PICTURE)
    if card.word ~= nil then
      put(card.word, W.WORD, card.word_atlas)
    else
      put(picture, W.WORD)        -- not drawn: `draw` hides its quad
    end
    put(card.badge, W.BADGE)
    put(card.icon, W.ICON)
    for _, key in pairs(W.KEYS) do
      menu(C.SET_SPRITE, layer, W.KEYS_ATLAS, crc32(key.sprite .. ending), key.slot, 0, instance)
    end
  end)

  -- The rest of a card, after its layer's setup: the game card's texts emptied, its word, its one key square.
  local function draw(card, instance)
    for _, node in ipairs(W.BLANK) do   -- a blank, never an empty text: the game does not take one
      menu(C.SET_MENU_TEXT_STRING, card.layer, node, " ", instance)
    end
    menu(C.SET_MESH_VISIBLE, card.layer, W.WORD, card.word ~= nil, instance)
    for side, key in pairs(W.KEYS) do
      local mine = side == card.key_side
      menu(C.SET_MESH_VISIBLE, card.layer, key.mesh, mine, instance)
      menu(C.SET_MENU_TEXT_STRING, card.layer, key.text, mine and "<" .. card.key .. ">" or " ", instance)
    end
    if not is_open(card) then
      VRFW.disabled_rows.dim_text(card.layer, instance, W.KEYS[card.key_side].text, true)
    end
  end

  -- The cards ride the pill's layout: its hold on each one goes on when it opens. A picture that changes is asked again
  -- then: the pill opens each time the main menu comes back from a screen.
  VRFW.host.on(MENU, "OnOpenLayer", {
    id = "VRFW.title_cards.hang",
    phase = "after",
    fn = function(_, layer)
      if layer == W.PILL then
        for _, card in ipairs(W.cards) do
          menu(C.SET_LAYER_ATTACH_LOCATOR_TRACE, W.PILL, 0, card.layer, true)
          if type(card.picture) == "function" and VRFW.paint.ready(card.layer, 0) then
            local ending = is_open(card) and "" or W.OFF
            menu(C.SET_SPRITE, card.layer, crc32(card.atlas), crc32(picture_of(card) .. ending), W.PICTURE, 0, 0)
          end
        end
      end
    end,
  })

  -- True when the pointer is over zone `z` (the pointer in the pill layer's px, y down; a joint's place y up).
  local function pointer_on(z)
    local px, py = VRFW.screen_space.pointer(W.ANCHOR, 1, "top")
    local x, y = menu(C.GET_MESH_GLOBAL_POSITION, z.layer, 0, W.CENTRE)
    if type(px) ~= "number" or type(py) ~= "number" or type(x) ~= "number" or type(y) ~= "number" then
      return false
    end
    local dx, dy, half_w, half_h = z.place()
    return math.abs(px - (x + dx)) <= half_w and math.abs(-py - (y + dy)) <= half_h
  end

  local function press(card, nxt, ...)
    if not is_open(card) then
      log("card " .. card.id .. " is closed: nothing opens")
      return
    end
    log("card " .. card.id .. " opens")
    return card.open(nxt, ...)
  end

  VRFW.host.on(MENU, "OnFunction", {
    id = "VRFW.title_cards.press",
    phase = "around",
    fn = function(nxt, a1, ...)
      local card = W.by_press[a1]
      if card ~= nil then
        return press(card, nxt, ...)
      end
      if a1 ~= W.CLICK then
        return nxt(a1, ...)
      end
      for _, z in ipairs(W.zones) do
        if pointer_on(z) then
          return z.press(nxt, ...)
        end
      end
    end,
  })

  --- VRFW.title_cards.zone(z): a place of the main menu that takes a mouse click. z = { layer = its layer's crc32,
  --- place = fn() -> x, y of its centre from the layout's joint _pos_base01 (px, y up), half its width, half its height;
  --- press = fn(nxt, ...) }: `nxt(function id, ...)` runs one of the title's own functions. Call at load.
  function VRFW.title_cards.zone(z)
    W.zones[#W.zones + 1] = z
  end

  --- VRFW.title_cards.anchor(anchor): the pill layer's horizontal `align` ("center"), told by the mod whose
  --- [[VRFW.MenuPatch]] changes it; the cards on it and their click zones follow. Call at load.
  function VRFW.title_cards.anchor(anchor)
    W.ANCHOR = anchor
  end

  --- VRFW.title_cards.add(card): a mod's card. card = { id, layer = the name of its layer, small = true for a layer of the
  --- object vrfw_title_card_small (optional), atlas, picture, badge, icon =
  --- sprite names of `atlas` (`picture` may be a function that answers it, asked each time the cards open; no badge or icon = the game's own star and gift), key = the input of its key
  --- ("CMD_FUNCR1"), key_side = "right" or "left", press = the name of the function its key's command rows ask,
  --- word, word_atlas = the sprite of its word in letters and its atlas, one picture per language (`<LG>`; optional),
  --- opens = fn() -> true while it opens (optional; closed, it wears the `<sprite>_off` pictures), open = fn(nxt, ...) }. Call at load, once per id.
  function VRFW.title_cards.add(card)
    if W.KEYS[card.key_side] == nil then
      log.warn("card " .. tostring(card.id) .. ": key_side must be right or left: the card is left out")
      return
    end
    card.layer = crc32(card.layer)
    W.cards[#W.cards + 1] = card
    W.by_layer[card.layer], W.by_press[crc32(card.press)] = card, card
    VRFW.paint.on(card.layer, 0, "VRFW.title_cards", function(_, instance) draw(card, instance) end)
    local function on_click(nxt, ...)
      return press(card, nxt, ...)
    end
    VRFW.title_cards.zone({ layer = card.layer, press = on_click, place = function()
      return 0, 0, size(card.small and "small_half_w" or "half_w"), size("half_h")
    end })
    VRFW.title_cards.zone({ layer = card.layer, press = on_click, place = function()
      return W.KEYS[card.key_side].way * size(card.small and "small_key_x" or "key_x"), 0, size("key_half"), size("key_half")
    end })
  end
end
