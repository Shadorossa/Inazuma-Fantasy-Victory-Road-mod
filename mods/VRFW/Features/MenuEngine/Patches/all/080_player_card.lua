-- lua_patch.scope: lazy

-- Advanced: Layers that mods add so that their cards count as formation cards.
if VRFW.player_card == nil then
  -- The retail commands with no CMND_ name, as the framework names them once (002_commands.lua).
  local Cmd = VRFW.commands
  local P = {
    FILL = Cmd.FILL_PLAYER_CARD,
    FILL_OWNED = Cmd.FILL_PLAYER_CARD_BY_STATUS,
    PRIM_VISIBLE = 1233047821,  -- (layer, idx, number prim, on)
    NODE_VISIBLE = 2158717427,  -- (layer, node, on, idx)
    -- the layers created from the game's team00_01 card objbins (all menus)
    CARD_LAYERS = {
      [VRFW.name_ids.team00_01_chara_card_for_soccer] = true, [VRFW.name_ids.team00_01_chara_card_for_leader] = true,
      [VRFW.name_ids.team00_01_chara_card_for_move] = true, [VRFW.name_ids.team00_01_chara_card_for_list] = true,
      [VRFW.name_ids.team00_01_chara_card] = true, [VRFW.name_ids.team00_01_chara_card_left] = true, [VRFW.name_ids.team00_01_chara_card_right] = true,
      [VRFW.name_ids.team00_01_chara_card_for_after_trade] = true, [VRFW.name_ids.team00_01_chara_card_for_paste_list] = true,
      [VRFW.name_ids.team00_01_chara_card_for_arrangment_slot] = true, [VRFW.name_ids.team00_01_chara_card_soccer_battle] = true,
      [VRFW.name_ids.team00_01_summon_chara_card_for_soccer] = true
    },
    -- the large card's body from the layer origin (layout px, y up): its height and centre
    BODY = { H = 132, CX = 0, CY = -6 },
    NAME = VRFW.name_ids._text_chr01,
    -- the parts never shown: card / lock icons, the focus frame, the grey-out, the EXP gauge
    HIDE = { VRFW.name_ids._icon_card01, VRFW.name_ids._icon_lock01, VRFW.name_ids._icon_chr_focus_l01,
      VRFW.name_ids._icon_chr_grayout01, VRFW.name_ids._gauge_exp_base_l01, VRFW.name_ids._gauge_exp_l01 },
    HIDE_NODES = { VRFW.name_ids._pos_gauge_exp_l01 },
    -- the level: its label and anchor meshes, its nodes and every number prim variant (plain, ?, grey, cap, basara)
    LEVEL_MESHES = { VRFW.name_ids._gtxt_lv_l01, VRFW.name_ids._gtxt_lv_s01, VRFW.name_ids._num_chr_dmy_l01, VRFW.name_ids._num_chr_dmy_s01 },
    LEVEL_NODES = { VRFW.name_ids._num_chr_l01, VRFW.name_ids._num_chr_l02 },
    LEVEL_PRIMS = { VRFW.name_ids.num_chr_l01, VRFW.name_ids.num_chr_s01, VRFW.name_ids.num_chr_l01_q, VRFW.name_ids.num_chr_s01_q, VRFW.name_ids.num_chr_l01_gray, VRFW.name_ids.num_chr_s01_gray, VRFW.name_ids.num_chr_l01_cup, VRFW.name_ids.num_chr_s01_cup,
      VRFW.name_ids.num_chr_l01_basara, VRFW.name_ids.num_chr_s01_basara },
    -- the retail name setting of a soccer card: the game's card fills find the card's parts by these tags
    NAMES = {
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
      {"tex_file_ai_role", "#/menu/200_icon/15_icon_common/<LG>/icon_common.g4tx"},
      {"pos_leader_L", "_pos_leader01"}, {"pos_leader_S", "_pos_leader02"},
      {"pos_gauge_exp_L", "_pos_gauge_exp_l01"}, {"pos_gauge_exp_S", "_pos_gauge_exp_s01"},
      {"hidden_exp_gauge", "true"}, {"material_rarity_color", "rarity_color"},
    },
    named = {},
    filled = {},                -- "layer:idx" -> the key of the fill shown (card and rules)
    told = {},                  -- the failures already logged
  }
  --- Advanced: Namespace of the player card helpers: which layers count as formation cards and card lookups.
  VRFW.player_card = P

  -- Layers that mods add so that their cards count as formation cards.
  VRFW.formation_card_extra = VRFW.formation_card_extra or {}

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.PlayerCard")
    logger(...)
  end

  local function tell(what, ...)
    if P.told[what] then
      return
    end
    P.told[what] = true
    log(what, ...)
  end

  -- the name setting of instance (layer, idx): true once written
  local function name_card(layer, idx, k)
    if P.named[k] then
      return true
    end
    if MENU_DEF == nil or type(MENU_DEF.NameSettingBegin) ~= "function" then
      tell("no name setting in this menu VM: cards not filled")
      return false
    end
    P.named[k] = true
    local ok, err = pcall(function()
      MENU_DEF.NameSettingBegin(layer, idx)
      for _, e in ipairs(P.NAMES) do
        MENU_DEF.AddName(e[1], e[2])
      end
      MENU_DEF.NameSettingEnd()
    end)
    if not ok then
      log("name setting failed", k, tostring(err))
    end
    return ok
  end

  -- the parts the rules leave out
  local function hide_parts(layer, idx, opts)
    for _, m in ipairs(P.HIDE) do
      VRFW.host.menu_command(VRFW.commands.SET_MESH_VISIBLE, layer, m, false, idx)
    end
    for _, n in ipairs(P.HIDE_NODES) do
      VRFW.host.menu_command(P.NODE_VISIBLE, layer, n, false, idx)
    end
    if opts.name ~= true then
      VRFW.host.menu_command(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, P.NAME, false, idx)
      VRFW.host.menu_command(P.NODE_VISIBLE, layer, P.NAME, false, idx)
    end
    if type(opts.level) ~= "number" then
      for _, m in ipairs(P.LEVEL_MESHES) do
        VRFW.host.menu_command(VRFW.commands.SET_MESH_VISIBLE, layer, m, false, idx)
      end
      for _, n in ipairs(P.LEVEL_NODES) do
        VRFW.host.menu_command(P.NODE_VISIBLE, layer, n, false, idx)
      end
      for _, pr in ipairs(P.LEVEL_PRIMS) do
        VRFW.host.menu_command(P.PRIM_VISIBLE, layer, idx, pr, false)
      end
    end
  end

  --- Advanced: Answers whether `layer` holds formation cards: a card layer of the game or one in `VRFW.formation_card_extra`.
  function P.is_formation_card_layer(layer)
    return P.CARD_LAYERS[layer] == true or VRFW.formation_card_extra[layer] == true
  end

  -- The height in layout px of the cards of (layer, idx): the size mark of its card layout, else the large card's body.
  local function body_h(layer, idx)
    local marks = VRFW.card_layout ~= nil and VRFW.card_layout.marks(layer, idx) or nil
    return type(marks) == "table" and tonumber(marks.h) or P.BODY.H
  end

  -- Places a card of `size` px high (at opts.scale when given) centred on (x, y) (screen px, y down), fills it with
  -- `fill(level)` once per `key` and hides the parts the options leave out; answers true, or false when the fill was
  -- refused.
  local function show(layer, idx, x, y, size, opts, key, fill, what)
    local k = layer .. ":" .. idx
    local B = P.BODY
    local s = type(opts.scale) == "number" and opts.scale or size / body_h(layer, idx)
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_LOCAL_SCALE, layer, s, s, 1, idx)
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_LOCAL_POS, layer, x - B.CX * s, -y - B.CY * s, 0, idx)
    key = table.concat({ key, tostring(opts.level), tostring(opts.name == true), tostring(opts.captain == true),
      opts.uniform or 0, opts.rarity or 0, opts.priority or 0 }, ",")
    if P.filled[k] == key then
      return true
    end
    if not name_card(layer, idx, k) then
      return false
    end
    if type(SetDisableForceCharaInvalidUseTarget) == "function" then
      pcall(SetDisableForceCharaInvalidUseTarget)
    end
    local done = fill(type(opts.level) == "number" and opts.level or 1)
    if type(SetEnableForceCharaInvalidUseTarget) == "function" then
      pcall(SetEnableForceCharaInvalidUseTarget)
    end
    if done == false then
      tell("refused " .. what, "card", what, "on", k)
      P.filled[k] = nil
      return false
    end
    hide_parts(layer, idx, opts)
    if type(opts.priority) == "number" then
      VRFW.host.menu_command(VRFW.commands.SET_DRAW_PRIORITY, layer, idx, opts.priority, true)
    end
    P.filled[k] = key
    return true
  end

  --- Advanced: Draws the card of character `card` (a chara param id); answers true, or false for no card. opts.stored =
  --- true draws it with exactly opts.rarity, the card styles left out (VRFW.card_style.stored); opts.scale draws it at
  --- that scale instead of `size` px high (VRFW.card_layout.card_size gives its size at scale 1).
  function P.draw(layer, idx, card, x, y, size, opts)
    opts = opts or {}
    if type(card) ~= "number" or card == 0 then
      P.filled[layer .. ":" .. idx] = nil
      return false
    end
    local function fill(level)
      return VRFW.host.menu_command(P.FILL, layer, idx, card, true, false, 0, 0, level, opts.captain == true, false,
        opts.rarity or 0, opts.uniform or 0)
    end
    local styles = VRFW.card_style
    local ok = show(layer, idx, x, y, size, opts, card, function(level)
      if opts.stored == true and type(styles) == "table" and type(styles.stored) == "function" then
        return styles.stored(fill, level)
      end
      return fill(level)
    end, card)
    if ok then
      P.drawn(layer, idx, card)
    end
    return ok
  end

  --- Advanced: Draws the card of the owned player `handle` (his chara status handle: his level, his look and the rarity
  --- the card styles give him), `size` px high centred on (x, y) (screen px, y down); opts as P.draw (opts.level: shown
  --- when a number; 0 = his own). On a formation card layer, as the team dock fills its cards: opts.position = the
  --- formation slot's position bits (16 GK / 32 DF / 64 MF / 128 FW; nil = his own position) and opts.main_member =
  --- false for a card off the starter places (bench, coach: the card styles then draw a staff card as the game's staff
  --- card). Answers true, or false for no card. The card is filled again when the look it is drawn in changes
  --- (VRFW.card_style.drawn_look: a card skin worn, or VRFW.card_style.in_look). Call only from a menu callback.
  function P.draw_owned(layer, idx, handle, x, y, size, opts)
    opts = opts or {}
    if type(handle) ~= "number" or handle == 0 then
      P.filled[layer .. ":" .. idx] = nil
      return false
    end
    local styles = VRFW.card_style
    local look = type(styles) == "table" and type(styles.drawn_look) == "function" and styles.drawn_look(handle) or nil
    local position = opts.position or 0
    local key = table.concat({"owned", handle, "look", tostring(look), "slot", position, tostring(opts.main_member)}, " ")
    return show(layer, idx, x, y, size, opts, key, function(level)
      level = opts.level == 0 and 0 or level
      if opts.main_member == nil then
        return VRFW.host.menu_command(P.FILL_OWNED, layer, idx, handle, true, false, position, 0, level,
          opts.captain == true, false, opts.rarity or 0, opts.uniform or 0)
      end
      return VRFW.host.menu_command(P.FILL_OWNED, layer, idx, handle, true, false, position, 0, level,
        opts.captain == true, false, opts.rarity or 0, opts.uniform or 0, false, opts.main_member == true)
    end, handle)
  end

  -- The retail grey-out of a card (soccer_formation_menu_inc SetCharaCardGrayOutColor / ResetCharaCardDefaultColor):
  -- the card material's colour, the name's shade and the level numbers' colour.
  local GREY = {MATERIAL = VRFW.crc32("gray_out"), LEVEL_PRIMS = {VRFW.crc32("num_chr_l01"), VRFW.crc32("num_chr_s01")},
    ON = 0.5, OFF = 1, NAME_ON = 0.5, NAME_OFF = 0}

  --- Advanced: Greys card (layer, idx) out as the game greys a card a screen refuses (`on` = true), or gives it its
  --- own colours back (false). Call after the card's fill, only from a menu callback.
  function P.grey(layer, idx, on)
    local c = on and GREY.ON or GREY.OFF
    VRFW.host.menu_command(VRFW.commands.TEXT_SHADE, layer, idx, P.NAME, on and GREY.NAME_ON or GREY.NAME_OFF)
    VRFW.host.menu_command(VRFW.commands.MATERIAL_COLOR, layer, idx, GREY.MATERIAL, c, c, c)
    for _, prim in ipairs(GREY.LEVEL_PRIMS) do
      VRFW.host.menu_command(VRFW.commands.SET_PRIM_COLOR, layer, idx, prim, c, c, c)
    end
  end

  -- The card:drawn listeners of this menu, by owner.
  local drawn_listeners = {}

  --- Advanced: The card:drawn hook: `fn(layer, idx, card)` runs after each card this module draws (a mod hides or adds
  --- parts on any card); one listener per owner, a new one replaces it, nil removes it.
  function P.on_drawn(owner, fn)
    drawn_listeners[owner] = fn
  end

  --- Internal: Tells every card:drawn listener that card `card` was drawn on (layer, idx); a failing listener is logged.
  function P.drawn(layer, idx, card)
    for owner, fn in pairs(drawn_listeners) do
      local ok, why = pcall(fn, layer, idx, card)
      if not ok then tell("card:drawn listener " .. tostring(owner) .. " failed: " .. tostring(why)) end
    end
  end

  --- Internal: Sets the card name of (layer, idx); answers true, or false.
  function P.name(layer, idx)
    if type(layer) ~= "number" or type(idx) ~= "number" then
      return false
    end
    return name_card(layer, idx, layer .. ":" .. idx)
  end

  --- Advanced: Forgets the card state of (layer, idx), or of `layer`.
  function P.forget(layer, idx)
    if idx ~= nil then
      P.filled[layer .. ":" .. idx] = nil
      return
    end
    local pre = layer .. ":"
    for k in pairs(P.filled) do
      if k:sub(1, #pre) == pre then
        P.filled[k] = nil
      end
    end
  end
end
