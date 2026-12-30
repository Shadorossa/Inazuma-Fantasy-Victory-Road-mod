-- «Compete against my team» (soccer_vs_mydock_menu; docs/mods/basicqol.md B4): the rival is picked in a carousel of
-- crests at the top (drawn with VRFW.crest_screen) that goes over the templates that hold a team, or over the game's docks
-- that hold one when the save has no usable templates. The one at the centre is the rival: his team fills the game's own formation panel, moved to the
-- middle, once the carousel rests. The game's list stays open off the screen on its first row, so its input, its match
-- question and its options work as they do; every team set from ROW_SETS up answers with the pointed team.
-- Places, colours and times: BasicQOL's options.toml [config.vs_my_teams]; layers and keys: Menus/rival_carousel.toml.
do
  local STEM = "soccer_vs_mydock_menu"
  local MOD, CONFIG, OWNER = "BasicQOL", "vs_my_teams.", "BasicQOL.vs_my_teams"
  local R = {
    INFO = @crc:CMND_BASICQOL_TEMPLATE_INFO@,
    OF_DOCK = @crc:CMND_BASICQOL_TEMPLATE_OF_DOCK@,
    NUMBERS = @crc:CMND_BASICQOL_TEMPLATE_LIST@,    -- -> the numbers of the templates that are not empty "1,2,..."
    RIVAL_FREE = @crc:CMND_BASICQOL_TEMPLATE_RIVAL_FREE@,
    RIVAL = @crc:CMND_BASICQOL_TEMPLATE_RIVAL@,
    MENU_ID = @crc:soccer_vs_mydock_menu@,
    -- the game's layers of the screen
    LIST = @crc:mainmenu90_26_list_item_locator@,
    LIST_ROOT = @crc:mainmenu90_26_output@,         -- the root node of the list's layout: its rows' places hang on it
    ITEM = @crc:mainmenu90_19_02_list_item@,
    DOCK = @crc:mainmenu90_31_doc_item@,
    BUTTON = @crc:vs01_49_soccer_game_option_list_button@,
    PANEL = @crc:mainmenu90_34_cpu_team_formation@,
    FRAME = @crc:soccer11_02_formation_frame@,
    CARD = @crc:team00_01_chara_card_for_soccer@,
    -- never drawn here: the name form button (its key changes the own team), the list's line and the own team's level
    -- sync mark, which hung on the game's team plate (the plates of the screen show the levels in force)
    NEVER = { @crc:team00_16_nickname@, @crc:mainmenu90_05_content_guide_line01@, @crc:cmn01_26_level_sync_icon@ },
    -- this screen's layers (Menus/rival_carousel.toml)
    PLATE = @crc:basicqol_vs_teams_plate@,
    CREST = @crc:basicqol_vs_teams_crest@,
    TEXT = @crc:basicqol_vs_teams_text@,
    -- commands
    TEAM_SET_INFO = @crc:CMND_GET_TEAM_SET_INFO@,   -- (set, team, field, ...) -> ok, value
    VS_SET = @crc:CMND_GET_VS_USE_TEAM_SET@,        -- -> the team set of the own team
    RESERVE = @crc:CMND_RESERVE_SOCCER@,
    CAN_BE_ACTIVE = VRFW.commands.TEAM_CAN_BE_ACTIVE,       -- (set, team) -> the team can play
    LEVEL_CAP_ON = 2031506843,         -- (level, { team sets }): their levels read capped (the retail SetLevelCapByteFlag)
    LEVEL_CAP_OFF = 3201450014,        -- (): the cap ends (ClearLevelCapByteFlag)
    SOUND = @crc:CMND_SND_PLAY_SE@,
    SE_MOVE = @crc:sy0009@,
    SE_OPEN = @crc:sy0000@,
    SE_REFUSED = @crc:sy0003@,
    -- the keys that move the carousel, then the arguments of the screen's key rows (Menus/rival_carousel.toml)
    LEFT = { @crc:CMD_LEFT@, @crc:CMD_FUNCL1@ },
    RIGHT = { @crc:CMD_RIGHT@, @crc:CMD_FUNCR1@ },
    KEY_TEMPLATES = @crc:BasicQOL.VsMyTeams.Templates@,
    KEY_OWN_TEAM = @crc:BasicQOL.VsMyTeams.OwnTeam@,
    MEMBER_HANDLE = 0, MEMBER_POSITION = 1,
    ROW_SETS = 256,                    -- row r of the list is team set ROW_SETS + r - 1: above every real team set (a byte in the game)
    REACH = 4,                         -- crests at each side of the centre one
    PARAM = "BasicQOL.vs_my_teams.rival",          -- the last pointed template, for the next opening
    TEXT_COUNT = 11, PLATE_COUNT = 44,             -- instances of Menus/rival_carousel.toml
    -- text line instances
    LINE = { NAME = 0, LEVEL = 1, COUNTER = 2, OWN_LABEL = 3, OWN_NAME = 4, OWN_LEVEL = 5, RIVAL_LABEL = 6,
      RIVAL_NAME = 7, RIVAL_LEVEL = 8, KEY_LEFT = 9, KEY_RIGHT = 10 },
    active = false, templates = false, cards = {}, count = 0,
    items = {},                        -- the carousel's teams in order: each one's template number, or its dock's place from 1
    index = 0,                         -- the item at the carousel's centre (0-based)
    shown = nil,                       -- the item the panel shows and the match plays; nil until the first draw
    told = nil,                        -- the item the listeners last heard of
    level = nil,                       -- the level the game gave the panel
    level_cap = 0,
    reading_rows = false, dirty = false, ready = false, wait = nil,
  }
  -- crest instances after the carousel's ring: the panel's head, the own team's plate, the rival's
  R.HEAD_CREST, R.OWN_CREST, R.RIVAL_CREST = 2 * R.REACH + 2, 2 * R.REACH + 3, 2 * R.REACH + 4

  local function log(...)
    R.logger = R.logger or VRFW.logger.new("BasicQOL vs my teams")
    R.logger(...)
  end

  local function wrap(name, fn)
    VRFW.host.on(STEM, name, {id = "BasicQOL.team_templates_rival." .. name, phase = "around", fn = fn})
  end

  local function menu(...)
    return VRFW.host.menu_command(...)
  end

  local function sound(id)
    VRFW.host.command(R.SOUND, id)
  end

  VRFW.paint.hidden(R.NEVER)
  VRFW.crest_screen.hide_guide()

  -- ---------------------------------------------------------------- settings

  local NUMBERS = { "settle_seconds", "crest_dim", "key_y", "key_scale", "body_x", "body_y", "body_w", "body_h", "body_corner",
    "body_alpha", "head_h", "head_crest_x", "head_crest_size", "head_name_x", "head_name_room", "head_name_scale",
    "head_level_x", "head_level_scale", "counter_y", "counter_w", "counter_h", "counter_scale", "own_x", "rival_x", "plate_y",
    "plate_w", "plate_h", "plate_alpha", "plate_bar", "plate_margin", "plate_crest_x", "plate_crest_size", "plate_words_x",
    "counter_corner", "label_dy", "label_scale", "name_dy", "name_scale", "level_scale", "name_gap", "priority_body",
    "priority_head", "priority_crest" }
  local COLOURS = { "body_colour", "head_colour", "plate_colour" }

  local screen = VRFW.crest_screen.new({ menu = STEM, owner = OWNER, mod = MOD, config = CONFIG, numbers = NUMBERS,
    colours = COLOURS, plate = R.PLATE, crest = R.CREST, text = R.TEXT, plate_count = R.PLATE_COUNT, reach = R.REACH,
    log = log })

  -- ---------------------------------------------------------------- the teams

  -- Whether every starter place of team set `set` holds a player.
  local function has_starters(set)
    for place = 0, VRFW.team_slots().STARTER_COUNT - 1 do
      local ok, handle = VRFW.host.command(VRFW.commands.TEAM_SET_MEMBER, set, 0, place, R.MEMBER_HANDLE)
      if ok ~= true or type(handle) ~= "number" or handle == 0 then
        return false
      end
    end
    return true
  end

  local function dock_set(number)
    return VRFW.host.real_command(VRFW.commands.FIRST_DOCK_SET) + number - 1
  end

  -- The number of item `index`: its template's, or its dock's place from 1.
  local function number_of(index)
    return R.items[index + 1]
  end

  -- The item of number `number`, or nil: no team there.
  local function item_of(number)
    for i, known in ipairs(R.items) do
      if known == number then
        return i - 1
      end
    end
    return nil
  end

  -- The game's docks with the eleven starters; the first one when none has them (the screen always points at a place).
  local function list_docks()
    R.items = {}
    for number = 1, MENU_DEF.GetTeamDockNum() do
      if has_starters(dock_set(number)) then
        R.items[#R.items + 1] = number
      end
    end
    if #R.items == 0 then
      R.items[1] = 1
    end
    R.count = #R.items
  end

  -- The card of item `index` (BasicQOL.template_cards; a dock's: its team set alone), read once; false without its starters.
  local function card_of(index)
    local card = R.cards[index]
    if card ~= nil then
      return card
    end
    local number = number_of(index)
    if R.templates then
      card = BasicQOL.template_cards.read(number) or false
      if card and card.starters < VRFW.team_slots().STARTER_COUNT then
        card = false
      end
    else
      local set = dock_set(number)
      card = has_starters(set) and { set = set, members = {} }
    end
    R.cards[index] = card
    return card
  end

  -- The templates without the eleven starters leave the carousel; the others keep the card read here.
  local function list_whole_templates()
    local whole, cards = {}, {}
    R.templates = true
    for index = 0, #R.items - 1 do
      local card = card_of(index)
      if card then
        whole[#whole + 1] = number_of(index)
        cards[#whole - 1] = card
      end
    end
    R.items, R.cards = whole, cards
  end

  -- Field `name` (BasicQOL.template_cards.FIELD) of a team card, or `missing`.
  local function field(card, name, missing)
    local cards = BasicQOL.template_cards
    if name == "EMBLEM" and card.set == nil then
      return card.emblem or missing
    end
    -- a team set answers its emblem only when asked with this last argument, as the game's lists ask it
    return cards.field(card, missing, cards.FIELD[name], name == "EMBLEM" and 0 or nil)
  end

  -- The name of a team: its own, else «Template N».
  local function name_of(name, number)
    if type(name) == "string" and name ~= "" then
      return name
    end
    return VRFW.text_fold.fill_template(VRFW.host.text("basicqol_template_bank_unnamed"), number or "")
  end

  -- The level of the own team, team set `set`, as the match plays it: the retail capped level when the level sync takes
  -- it down (GetTeamCappedLevel reads the own team).
  local function own_level(set)
    local capped = GetTeamCappedLevel(set)
    if type(capped) == "number" and capped ~= 0 then
      return capped
    end
    local ok, level = VRFW.host.command(R.TEAM_SET_INFO, set, 0, BasicQOL.template_cards.FIELD.LEVEL)
    return ok == true and level or nil
  end

  local function level_text(level)
    if type(level) ~= "number" then
      return ""
    end
    return VRFW.text_fold.fill_template(VRFW.host.text("basicqol_vs_my_teams_level"), string.format("%.0f", level))
  end

  local function own_set()
    local set = VRFW.host.command(R.VS_SET)
    return type(set) == "number" and set or nil
  end

  -- The template of the own team; nil without templates.
  local function own_template()
    local set = R.templates and own_set() or nil
    local template = set ~= nil and VRFW.host.command(R.OF_DOCK, set) or nil
    return type(template) == "number" and template or nil
  end

  -- What VRFW.vs_my_teams.rival answers (docs/framework/team-templates.md «The pointed rival»); nil before the first draw.
  local function rival()
    if R.shown == nil then
      return nil
    end
    if R.answer ~= nil then
      return R.answer
    end
    local card = card_of(R.shown)
    local out = { index = R.shown + 1, count = R.count, template = R.templates and number_of(R.shown) or nil,
      empty = card == false, own_set = own_set() }
    if card then
      local person, kit, why = VRFW.menu_scene_team_captain(R.ROW_SETS)
      out.set, out.read_set = card.set, R.ROW_SETS
      out.name, out.emblem = name_of(field(card, "NAME", ""), number_of(R.shown)), field(card, "EMBLEM", 0)
      out.person, out.uniform = person, kit
      if why ~= nil then
        log("the pointed team has no captain to show:", tostring(why))
      end
    end
    R.answer = out
    return out
  end

  -- ---------------------------------------------------------------- the pointed team's set

  local function is_row_set(set)
    return type(set) == "number" and set >= R.ROW_SETS
  end

  local function pointed_card()
    return R.shown ~= nil and card_of(R.shown) or nil
  end

  -- A team set command hook that answers a row set from the pointed team's card through `fn(card, ...)`: another set goes
  -- on, an empty team answers false, a card stored as a game set asks the game about that set.
  local function with_card(fn)
    return function(nxt, id, set, ...)
      if not is_row_set(set) then
        return nxt(id, set, ...)
      end
      local card = pointed_card()
      if not card then
        return false
      elseif card.set then
        return nxt(id, card.set, ...)
      end
      return fn(card, ...)
    end
  end

  local function hook_row_sets()
    VRFW.host.hook_command(R.TEAM_SET_INFO, with_card(function(card, ...)
      local _, what, extra = ...
      return BasicQOL.template_cards.stored_info(card, what, extra, R.level_cap)
    end), OWNER)
    VRFW.host.hook_command(VRFW.commands.TEAM_SET_MEMBER, with_card(function(card, ...)
      local _, index, what = ...
      local member = card.members[(tonumber(index) or -1) + 1]
      if member and what == R.MEMBER_HANDLE then
        return true, member.handle
      elseif member and what == R.MEMBER_POSITION then
        return true, member.position
      end
      return false
    end), OWNER)
    VRFW.host.hook_command(R.CAN_BE_ACTIVE, with_card(function(card)
      return card.starters == VRFW.team_slots().STARTER_COUNT
    end), OWNER)
    VRFW.host.hook_command(VRFW.commands.TEAM_MEMBER_CHECK, function(nxt, id, set, ...)
      if not is_row_set(set) then
        return nxt(id, set, ...)
      end
      local card = pointed_card()
      if card and card.set then
        return nxt(id, card.set, ...)
      end
      return 0
    end, OWNER)
    -- the rival: a docked template plays from its dock, a stored one from its copy in the rival team set
    VRFW.host.hook_command(R.RESERVE, function(nxt, id, game, stadium, a, b, c, d, e, f, g, set, ...)
      if is_row_set(set) then
        local card = pointed_card()
        set = card and card.set
        if card and set == nil then
          set = VRFW.host.real_command(R.RIVAL, card.template)
        end
        if type(set) ~= "number" then
          log("match refused: team", tostring(R.shown and number_of(R.shown)), "has no team set")
          return false
        end
      end
      return nxt(id, game, stadium, a, b, c, d, e, f, g, set, ...)
    end, OWNER)
    -- the level sync's cap: the game caps its own team sets, a stored team reads its members' levels under the cap
    VRFW.host.hook_command(R.LEVEL_CAP_ON, function(nxt, id, level, sets, ...)
      R.level_cap = type(level) == "number" and level or 0
      local real, card = {}, pointed_card()
      for _, set in ipairs(type(sets) == "table" and sets or {}) do
        if is_row_set(set) then
          set = card and card.set or nil
        end
        real[#real + 1] = set
      end
      return nxt(id, level, real, ...)
    end, OWNER)
    VRFW.host.hook_command(R.LEVEL_CAP_OFF, function(nxt, id, ...)
      R.level_cap = 0
      return nxt(id, ...)
    end, OWNER)
  end

  -- Runs a retail function that computes its rows' team sets from the first dock: they start at ROW_SETS.
  local function read_rows(nxt, ...)
    if not R.active or R.reading_rows then
      return nxt(...)
    end
    R.reading_rows = true
    local r = table.pack(pcall(VRFW.host.with_commands, {[VRFW.commands.FIRST_DOCK_SET] = R.ROW_SETS}, nxt, ...))
    R.reading_rows = false
    if not r[1] then
      error(r[2], 0)
    end
    return table.unpack(r, 2, r.n)
  end

  -- ---------------------------------------------------------------- drawing

  -- The emblem of a team card, 0 without one.
  local function emblem_of(card)
    return card and field(card, "EMBLEM", 0) or 0
  end

  -- The game's list, own team plate and options button leave the screen; the list keeps the input.
  local function park(layer)
    screen.park(layer, layer == R.LIST and R.LIST_ROOT or nil)
  end

  local function draw_counter()
    local L = screen.L
    screen:write(R.LINE.COUNTER, string.format("%d / %d", R.index + 1, R.count), 960, L.counter_y, L.counter_scale, 0.5,
      L.gold_colour)
  end

  local function draw_own()
    if not R.ready then
      return
    end
    local L, set = screen.L, own_set()
    local name, level = "", ""
    if set ~= nil then
      local ok, own = VRFW.host.command(R.TEAM_SET_INFO, set, 0, BasicQOL.template_cards.FIELD.NAME)
      name, level = name_of(ok == true and own or "", own_template()), level_text(own_level(set))
    end
    -- the crest on the outer side of each plate, so the two plates mirror each other
    screen:still_crest(R.OWN_CREST, emblem_of(set ~= nil and { set = set }), L.own_x + L.plate_crest_x, L.plate_y + L.plate_h / 2,
      L.plate_crest_size)
    local left, right = L.own_x + L.plate_words_x, L.own_x + L.plate_w - L.plate_margin
    screen:write(R.LINE.OWN_LEVEL, level, right, L.plate_y + L.name_dy, L.level_scale, 1, L.text_colour)
    screen:write(R.LINE.OWN_NAME, name, left, L.plate_y + L.name_dy, L.name_scale, 0, L.text_colour, right - left - L.name_gap)
  end

  -- The pointed team's name and level, on the panel's head (with its crest) and on the plate of the rival.
  local function draw_rival()
    if not R.ready then
      return
    end
    local L, card = screen.L, pointed_card()
    local name, level = VRFW.host.text("basicqol_template_bank_empty"), ""
    if card then
      name, level = name_of(field(card, "NAME", ""), number_of(R.shown)), level_text(R.level)
    end
    local head_y, emblem = L.body_y + L.head_h / 2, emblem_of(card)
    screen:still_crest(R.HEAD_CREST, emblem, L.head_crest_x, head_y, L.head_crest_size)
    screen:still_crest(R.RIVAL_CREST, emblem, L.rival_x + L.plate_w - L.plate_crest_x, L.plate_y + L.plate_h / 2,
      L.plate_crest_size)
    screen:write(R.LINE.NAME, name, L.head_name_x, head_y, L.head_name_scale, 0.5, L.text_colour, L.head_name_room)
    screen:write(R.LINE.LEVEL, level, L.head_level_x, head_y, L.head_level_scale, 1, L.text_colour)
    local left, right = L.rival_x + L.plate_margin, L.rival_x + L.plate_w - L.plate_words_x
    screen:write(R.LINE.RIVAL_LEVEL, level, left, L.plate_y + L.name_dy, L.level_scale, 0, L.text_colour)
    screen:write(R.LINE.RIVAL_NAME, name, right, L.plate_y + L.name_dy, L.name_scale, 1, L.text_colour, right - left - L.name_gap)
  end

  -- The plates and the words that never change while the screen is up.
  local function draw_frame()
    local L = screen.L
    screen:begin()
    screen:box(L.body_x, L.body_y + L.head_h, L.body_w, L.body_h - L.head_h, L.body_corner, L.body_colour, L.body_alpha,
      L.priority_body, "bottom")
    screen:plate("square", L.head_colour, 1, L.body_x, L.body_y, L.body_w, L.head_h, L.priority_head)
    screen:box(960 - L.counter_w / 2, L.counter_y - L.counter_h / 2, L.counter_w, L.counter_h, L.counter_corner, L.plate_colour,
      L.plate_alpha, L.priority_body)
    screen:box(L.own_x, L.plate_y, L.plate_w, L.plate_h, L.body_corner, L.plate_colour, L.plate_alpha, L.priority_body, "right")
    screen:box(L.rival_x, L.plate_y, L.plate_w, L.plate_h, L.body_corner, L.plate_colour, L.plate_alpha, L.priority_body, "left")
    screen:plate("square", L.gold_colour, 1, L.own_x, L.plate_y, L.plate_bar, L.plate_h, L.priority_head)
    screen:plate("square", L.gold_colour, 1, L.rival_x + L.plate_w - L.plate_bar, L.plate_y, L.plate_bar, L.plate_h, L.priority_head)
    screen:arrows(L.priority_head)
    screen:write(R.LINE.KEY_LEFT, "<CMD_FUNCL1>", 960 - L.arrow_x, L.key_y, L.key_scale, 0.5, L.text_colour)
    screen:write(R.LINE.KEY_RIGHT, "<CMD_FUNCR1>", 960 + L.arrow_x, L.key_y, L.key_scale, 0.5, L.text_colour)
    local function label(id) return VRFW.text_fold.upper(VRFW.host.text(id)) end
    screen:write(R.LINE.OWN_LABEL, label("basicqol_vs_my_teams_own"), L.own_x + L.plate_words_x, L.plate_y + L.label_dy,
      L.label_scale, 0, L.gold_colour)
    screen:write(R.LINE.RIVAL_LABEL, label("basicqol_vs_my_teams_rival"), L.rival_x + L.plate_w - L.plate_words_x,
      L.plate_y + L.label_dy, L.label_scale, 1, L.gold_colour)
  end

  -- The key guide, in the button guide of the top menu or, without one, in the screen's own (Back is the return arrow).
  -- The carousel's keys stand under its arrows.
  local function draw_footer()
    local K, crc = VRFW.menu_keys, VRFW.crc32
    local entries = { { text = crc("basicqol_vs_my_teams_key_play"), icon = K.GLYPH_ENTER, command = crc("CMD_ENTER") } }
    if R.templates then
      entries[#entries + 1] = { text = crc("basicqol_vs_my_teams_key_templates"), icon = K.GLYPH_FUNC3, command = crc("CMD_FUNC3") }
    end
    entries[#entries + 1] = { text = crc("basicqol_vs_my_teams_key_own_team"), icon = K.GLYPH_FUNC4, command = crc("CMD_FUNC4") }
    entries[#entries + 1] = { text = crc("basicqol_vs_my_teams_key_settings"), icon = crc("basicqol_vs_my_teams_glyph_settings"),
      command = crc("CMD_BASICQOL_VS_MY_TEAMS_SETTINGS") }
    VRFW.footer_prompts.set(STEM, screen.guide_menu, entries)
  end

  -- The team at the centre becomes the rival: the panel reads it, the listeners hear of it.
  local function commit()
    R.wait = nil
    if R.shown == R.index then
      return
    end
    R.shown, R.answer = R.index, nil
    if R.templates and card_of(R.shown) then
      VRFW.param.replace(R.PARAM, number_of(R.shown))
    end
    menu(VRFW.commands.LIST_REFRESH, R.LIST)
    OnChangeFocus(R.ITEM, 0)
    if R.told ~= R.shown then
      R.told = R.shown
      VRFW.vs_my_teams.changed("rival")
    end
  end

  -- Draws the whole screen again after its layers opened: an open puts every instance back where the layout has it.
  local function draw_all()
    R.dirty = false
    screen:forget()
    screen:place_panel()
    for _, layer in ipairs({ R.LIST, R.DOCK, R.BUTTON }) do
      park(layer)
    end
    screen:hide_bars()
    draw_frame()
    screen:open_carousel(R.count, R.index, function(item) return emblem_of(card_of(item)) end, screen.L.priority_crest,
      R.RIVAL_CREST + 1)
    R.ready = true
    draw_counter()
    draw_own()
    R.shown = nil
    commit()
    draw_footer()
  end

  -- ---------------------------------------------------------------- moving over the teams

  local function changed_place()
    sound(R.SE_MOVE)
    draw_counter()
    R.wait = VRFW.key_repeat.wait_seconds(screen.L.settle_seconds)   -- counted again from every step
    R.wait:start()
  end

  local function move(direction)
    local item = screen:slide(direction)
    if item ~= nil then
      R.index = item
      changed_place()
    end
  end

  -- Item `index` at the centre at once, as the rival.
  local function go_to(index)
    if index == R.index then
      return commit()
    end
    R.index = index
    screen:jump(index)
    changed_place()
    commit()
  end

  -- -1 / 1 while a key that moves the carousel is held.
  local function held_direction()
    local held = VRFW.key_repeat.held
    if held(R.LEFT[1]) or held(R.LEFT[2]) then
      return -1
    elseif held(R.RIGHT[1]) or held(R.RIGHT[2]) then
      return 1
    end
    return nil
  end

  local function step()
    if R.dirty then
      draw_all()
      screen:lay_zones()
      R.beat:hold(held_direction())    -- a key still held from the screen before moves nothing
      return
    end
    if not R.ready then
      return
    end
    screen:step()
    local direction = held_direction()
    if R.beat:beat(direction, true) ~= nil and not screen.locked then
      move(direction)
    end
    screen:poll_pointer(move, go_to)
    if R.wait ~= nil and R.wait:over() then
      commit()
    end
  end

  -- ---------------------------------------------------------------- the template bank

  local function pick_template()
    if not R.templates then
      sound(R.SE_REFUSED)
      return
    end
    commit()
    local picked = VRFW.menu_input.while_off(R.MENU_ID, function()
      sound(R.SE_OPEN)
      return (BasicQOL.template_bank.open({ shown = number_of(R.index), active = own_template() or 0, guide_owner = screen.guide_menu,
        pick_only = true }))
    end)
    draw_footer()
    if picked == nil then
      return
    end
    local item = item_of(picked)
    if item ~= nil and card_of(item) then
      go_to(item)
    else
      sound(R.SE_REFUSED)
    end
  end

  -- The own team, picked as the rival is: in the template bank, or in the game's list of docks without templates.
  local function pick_own_team()
    if BasicQOL.template_bank.count() == nil then
      return OpenSubWinTeamDock()
    end
    commit()
    local picked = BasicQOL.template_bank.pick_own_team({ menu = R.MENU_ID, owner = OWNER, guide_owner = screen.guide_menu })
    draw_footer()
    if picked ~= nil then
      -- the pick may have put another template out of its dock: the teams are read again
      R.cards, R.shown = {}, nil
      if not R.templates then
        local number = number_of(R.index)
        list_docks()
        R.index = item_of(number) or 0
        R.dirty = true         -- the number of teams may have changed: the carousel opens again
      else
        commit()
      end
    end
  end

  -- ---------------------------------------------------------------- the screen

  local function setup()
    R.active = false
    screen:open()
    R.beat = VRFW.key_repeat.new()
    R.cards, R.items, R.shown, R.answer, R.level_cap = {}, {}, nil, nil, 0
    if VRFW.host.command(R.INFO) == true and VRFW.host.command(R.RIVAL_FREE) == true then
      for number in tostring(VRFW.host.command(R.NUMBERS) or ""):gmatch("%d+") do
        R.items[#R.items + 1] = tonumber(number)
      end
      table.sort(R.items)
      list_whole_templates()
    end
    R.templates = #R.items > 0
    R.index = 0
    if R.templates then
      R.count = #R.items
      R.index = item_of(VRFW.param.get(R.PARAM)) or 0
    else
      list_docks()
    end
    if not R.hooked then
      R.hooked = true
      hook_row_sets()
    end
    VRFW.vs_my_teams.set_source(rival)
    R.active = true
    log("open:", R.count, R.templates and "templates" or "docks (no usable template), ", "at", number_of(R.index))
  end

  wrap("OnInit", function(nxt, ...)
    local r = table.pack(nxt(...))
    local ok, e = pcall(setup)
    if not ok then
      R.active = false
      log("setup error", tostring(e))
    end
    return table.unpack(r, 1, r.n)
  end)

  local MINE = { [R.PLATE] = true, [R.CREST] = true, [R.TEXT] = true }
  local PARKED = { [R.LIST] = true, [R.DOCK] = true, [R.BUTTON] = true }

  wrap("OnSetupLayer", function(nxt, layer, inst, ...)
    local r = table.pack(nxt(layer, inst, ...))
    if R.active and screen:setup_layer(layer, inst) then
      R.dirty = R.dirty or R.ready
    elseif R.active and PARKED[layer] then
      park(layer)        -- before the list places its first rows
    end
    return table.unpack(r, 1, r.n)
  end)

  wrap("OnOpenLayer", function(nxt, layer, inst, ...)
    local r = table.pack(nxt(layer, inst, ...))
    if R.active then
      if layer == R.PANEL then
        screen:place_panel()
      elseif PARKED[layer] then
        park(layer)
      end
      if MINE[layer] or PARKED[layer] or layer == R.PANEL or layer == R.FRAME or layer == R.CARD then
        R.dirty = true
      end
    end
    return table.unpack(r, 1, r.n)
  end)

  -- frame-calls: the keys (VRFW.key_repeat, VRFW.input_news) and the pointer (VRFW.pointer) are asked of the game only on
  -- input news; the crests are placed only while they slide.
  wrap("Step", function(nxt, ...)
    local r = table.pack(nxt(...))
    if R.active and not R.failed then
      local ok, e = pcall(step)
      if not ok then
        R.failed = true
        log("step error", tostring(e))
      end
    end
    return table.unpack(r, 1, r.n)
  end)

  -- Accept plays against the team at the centre, also before the panel has read it; a click on the carousel is no Accept.
  wrap("OnEnter", function(nxt, ...)
    if R.ready then
      if screen:clicked() then
        return 1
      end
      commit()
    end
    return read_rows(nxt, ...)
  end)
  wrap("OnChangeFocus", read_rows)
  wrap("SetListItemPrimitiveByListIdx", read_rows)
  wrap("UpdateItem", read_rows)

  -- The screen draws the panel's title itself. The cards are placed in the frame's own space, which the panel scales.
  wrap("SetTeamDockFormation", function(nxt, ...)
    if not R.active then
      return nxt(...)
    end
    local r = table.pack(screen:draw_panel(nxt, ...))
    R.level = r[1]       -- the team's level, capped when the level sync takes it down
    draw_rival()
    return table.unpack(r, 2, r.n)
  end)

  wrap("UpdateHeaderSyncedIcon", function(nxt, ...)
    if not R.active then
      return nxt(...)
    end
  end)

  wrap("OnFunction", function(nxt, what, ...)
    if R.active and what == R.KEY_OWN_TEAM then
      return pick_own_team()
    elseif R.active and what == R.KEY_TEMPLATES then
      return pick_template()
    end
    return nxt(what, ...)
  end)

  -- The options may turn the level sync on or off: the own team's level is read again (the panel reads the rival's). The
  -- game hides the top menu's button guide under the options window; the screen's own hides here.
  wrap("OpenSetting", function(nxt, ...)
    local own_guide = R.active and not screen.under
    if own_guide then
      screen:show_guide(false)
    end
    local r = table.pack(nxt(...))
    if own_guide then
      screen:show_guide(true)
      draw_footer()
    end
    if R.active then
      draw_own()
    end
    return table.unpack(r, 1, r.n)
  end)

  -- `place`: the dock picked as the own team, -1 for Back.
  wrap("CallbackCloseTeamDockSubWin", function(nxt, place, ...)
    local r = table.pack(nxt(place, ...))
    if R.active and place ~= -1 then
      R.answer = nil
      draw_own()
      VRFW.vs_my_teams.changed("own")
    end
    return table.unpack(r, 1, r.n)
  end)

  wrap("OnBack", function(nxt, ...)
    screen:show_bars()
    return nxt(...)
  end)
end
