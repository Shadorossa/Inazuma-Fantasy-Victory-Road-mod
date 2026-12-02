-- BasicQOL «Basic data» on the VS route team screens: X switches the cards between the game's preview and the basic
-- data view (the player's name on each card, badges hidden). Layers and objects: Menus/vs_basic_data.toml.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.vs_basic_data == nil then
  local crc32, commands = VRFW.crc32, VRFW.commands
  local V = {
    VIEW_PARAM = crc32("BasicQOL.vs_basic_data_view"),
    NAME_LAYER = crc32("basicqol_card_name"),
    COACH_NAME_LAYER = crc32("basicqol_card_name_leader"),
    NAME_NODE = crc32("_text_list01_on"),
    -- The plate's second text, kept empty.
    SPARE_NODE = crc32("_text_list01_off"),
    -- The text style of the name.
    NAME_STYLE = 3839036294,
    NAME_PLATES = {crc32("_list_base_s01_on"), crc32("_list_base_s01_off"), 1516082254, 3292070381, 376662541, 3232607807, 1712955010},
    CARD_NAME = crc32("_text_chr01"),
    BADGES = {crc32("_icon_base_l01"), 32585899, 1721769611, 4283246729, 378264806, 1910176454},
    LARGE = {x = -1.5, y = -33, scale = 0.85},
    SMALL = {x = -1.5, y = -21, scale = 0.58},
    -- The formation's slots after the starters are small cards; the coach slot is the coach (VRFW.team_slots()).
    NAME_KEYS = {preview = "BasicQOL.vs_preview", basic = "BasicQOL.vs_basic_data"},
    PILL = {LAYER = crc32("team00_16_nickname"), TEXT = crc32("_text_name01"), SIZE = crc32("size"), SCALE_GROUP = crc32("scl")},
    -- The pill text is fitted between these widths (as the game's UpdateNicknameButtonText fits it).
    PILL_MIN_WIDTH = 64,
    PILL_MAX_WIDTH = 400,
    -- Field of GET_CHARA_INFO: the full name, or the short name.
    FULL_NAME_FIELD = 0,
    SHORT_NAME_FIELD = 10,
    -- Field of the team info command: the member count.
    MEMBER_COUNT_FIELD = 8,
    C = {
      TEXT_ID = commands.VRFW_TEXT_ID,
      TEXT_GET = commands.TEXT_GET,
      -- Unnamed game command: the full names setting.
      FULL_NAMES = 1332416299,
      TEAM_INFO = commands.TEAM_INFO,
      TEXT_STYLE = commands.TEXT_STYLE,
      NODE_VISIBLE = commands.NODE_VISIBLE,
      GROUP_RESET = commands.GROUP_RESET,
      GROUP_RATE = commands.GROUP_RATE,
      CHARA_INFO = commands.GET_CHARA_INFO,
      OPEN = commands.OPEN_LAYER, IS_OPEN = commands.IS_OPEN_LAYER, LAYER_COUNT = commands.GET_CREATE_LAYER_NUM,
      VISIBLE = commands.SET_LAYER_VISIBLE, POS = commands.SET_LAYER_LOCAL_POS, SCALE = commands.SET_LAYER_LOCAL_SCALE,
      TEXT = commands.SET_MENU_TEXT_STRING, TEXT_VISIBLE = commands.SET_MENU_TEXT_VISIBLE,
      MESH_VISIBLE = commands.SET_MESH_VISIBLE, IS_MESH_VISIBLE = commands.IS_MESH_VISIBLE, GROUP_INDEX = commands.GET_GROUP_INDEX,
    },
    -- The X key's CMD_FUNCTION on the own team screen, and the game command that tells the rival screen to draw again.
    SWITCH_FUNCTION = VRFW.menu_keys.NAME_FORM_KEY,
    TELL_RIVAL = 586982911,
    hidden = {},
  }
  BasicQOL.vs_basic_data = V

  local Menu, Game = VRFW.host.menu_command, VRFW.host.command

  function V.is_basic()
    return VRFW.param.has(V.VIEW_PARAM)
  end

  function V.set_basic(on)
    VRFW.param.clear(V.VIEW_PARAM)
    if on then
      VRFW.param.set(V.VIEW_PARAM, 1)
    end
  end

  function V.text(which)
    local key = V.NAME_KEYS[which]
    local id = Game(V.C.TEXT_ID, key)
    if type(id) ~= "number" or id == 0 then
      id = crc32(key)
    end
    local s = Game(V.C.TEXT_GET, id)
    return type(s) == "string" and s or ""
  end

  -- The player's name as the game shows it (its full name / short name setting).
  function V.player_name(chara)
    local field = Game(V.C.FULL_NAMES) == false and V.SHORT_NAME_FIELD or V.FULL_NAME_FIELD
    local a, b = Game(V.C.CHARA_INFO, chara, field)
    local s = type(a) == "string" and a or b
    return type(s) == "string" and s or ""
  end

  -- The pill names the view X switches to, sized as the game sizes its nickname pill.
  function V.update_pill()
    local P = V.PILL
    local s = V.text(V.is_basic() and "preview" or "basic")
    Menu(V.C.TEXT, P.LAYER, P.TEXT, s)
    local group = Menu(V.C.GROUP_INDEX, P.LAYER, 0, P.SCALE_GROUP)
    if type(group) == "number" then
      Menu(V.C.GROUP_RESET, P.LAYER, P.SIZE, group, 0)
    end
    if type(MENU_DEF) == "table" and type(MENU_DEF.GetMenuTextRectSizeRate) == "function" then
      local ok, rate = pcall(MENU_DEF.GetMenuTextRectSizeRate, P.LAYER, P.TEXT, s, V.PILL_MIN_WIDTH, V.PILL_MAX_WIDTH)
      if ok and type(rate) == "number" then
        Menu(V.C.GROUP_RATE, P.LAYER, P.SIZE, 0, rate, 0, true, P.SCALE_GROUP)
      end
    end
  end

  local function key_of(layer, index)
    return tostring(layer) .. ":" .. tostring(index or 0)
  end

  local function hide_badges(layer, index)
    local list = {}
    for _, mesh in ipairs(V.BADGES) do
      if Menu(V.C.IS_MESH_VISIBLE, layer, mesh, index) ~= false then
        Menu(V.C.MESH_VISIBLE, layer, mesh, false, index)
        list[#list + 1] = mesh
      end
    end
    V.hidden[key_of(layer, index)] = {layer = layer, index = index, meshes = list}
  end

  local function show_badges()
    for key, entry in pairs(V.hidden) do
      for _, mesh in ipairs(entry.meshes) do
        Menu(V.C.MESH_VISIBLE, entry.layer, mesh, true, entry.index)
      end
      V.hidden[key] = nil
    end
  end

  local function dress_card(layer, index)
    Menu(V.C.TEXT_VISIBLE, layer, V.CARD_NAME, false, index)
    Menu(V.C.NODE_VISIBLE, layer, V.CARD_NAME, false, index)
    hide_badges(layer, index)
  end

  local function hide_names(layer)
    local count = Menu(V.C.LAYER_COUNT, layer)
    for k = 0, (type(count) == "number" and count or 0) - 1 do
      if Menu(V.C.IS_OPEN, layer, k) == true then
        Menu(V.C.VISIBLE, layer, k, false)
      end
    end
  end

  local function show_name(layer, index, name, place)
    if Menu(V.C.IS_OPEN, layer, index) ~= true then
      Menu(V.C.OPEN, layer, index)
      for _, mesh in ipairs(V.NAME_PLATES) do
        Menu(V.C.MESH_VISIBLE, layer, mesh, false, index)
      end
      Menu(V.C.TEXT_STYLE, layer, index, V.NAME_NODE, V.NAME_STYLE)
      Menu(V.C.TEXT, layer, V.SPARE_NODE, "", index)
      Menu(V.C.TEXT_VISIBLE, layer, V.SPARE_NODE, false, index)
    end
    Menu(V.C.SCALE, layer, place.scale, place.scale, 1, index)
    Menu(V.C.POS, layer, place.x, place.y, 0, index)
    Menu(V.C.TEXT, layer, V.NAME_NODE, name, index)
    Menu(V.C.TEXT_VISIBLE, layer, V.NAME_NODE, true, index)
    Menu(V.C.VISIBLE, layer, index, true)
  end

  -- «Basic data» on the cards the game's SetFormation(team, a2, a3, base, cards, blanks, coach_card, ...) just drew.
  function V.apply_basic(a)
    local team, a2, a3, cards, coach_card = a[1], a[2], a[3], a[5], a[7]
    hide_names(V.NAME_LAYER)
    hide_names(V.COACH_NAME_LAYER)
    if type(team) ~= "number" or team == 0 or type(GetTeamMemberInfo) ~= "function" then
      return
    end
    local ok, count = Game(V.C.TEAM_INFO, team, V.MEMBER_COUNT_FIELD)
    if not ok or type(count) ~= "number" then
      return
    end
    for k = 0, count - 1 do
      local got, chara, slot = GetTeamMemberInfo(team, k, a2, a3, true)
      if got and type(chara) == "number" and chara ~= 0 and type(slot) == "number" then
        local name = V.player_name(chara)
        local slots = VRFW.team_slots()
        if slot == slots.COACH_SLOT and type(coach_card) == "number" then
          dress_card(coach_card, 0)
          if name ~= "" then
            show_name(V.COACH_NAME_LAYER, 0, name, V.LARGE)
          end
        elseif slot >= 0 and slot < slots.COACH_SLOT and type(cards) == "number" then
          dress_card(cards, slot)
          if name ~= "" then
            show_name(V.NAME_LAYER, slot, name, slot >= slots.STARTER_COUNT and V.SMALL or V.LARGE)
          end
        end
      end
    end
  end

  function V.apply_preview()
    hide_names(V.NAME_LAYER)
    hide_names(V.COACH_NAME_LAYER)
    show_badges()
  end

  -- Around SetFormation: the game draws, then the view in force dresses the cards.
  function V.draw(nxt, ...)
    V.last = table.pack(...)
    local r = table.pack(nxt(...))
    pcall(V.is_basic() and V.apply_basic or V.apply_preview, V.last)
    return table.unpack(r, 1, r.n)
  end

  -- The same half drawn again (after X).
  function V.redraw()
    local a = V.last
    if a ~= nil and type(SetFormation) == "function" then
      SetFormation(table.unpack(a, 1, a.n))
    end
  end
end
