-- BasicQOL passive editor on the player plate: a session walks the five passive rows, and a row opens a list of the
-- passives its slot may hold, by category (layers in Features/PassiveEditor/passive_editor.toml, commands CMND_VRFW_PASSIVE_CONFIG_*;
-- docs/mods/basicqol.md, B13). A session starts when a menu leaves a request in the session's menu parameters.
BasicQOL = BasicQOL or {}
if BasicQOL.passive_editor == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local STEM = VRFW.host.script()
  local log = VRFW.logger.new("BasicQOL passive editor")
  local E = {
    TEXT_INACTIVE = crc32("BasicQOL.PassiveInactive"),
    TEXT_REMOVE = crc32("BasicQOL.PassiveRemove"),
    TEXT_CHANGE = crc32("BasicQOL.PassiveGuideChange"),
    TEXT_CLEAR = crc32("BasicQOL.PassiveGuideClear"),
    TEXT_LOCKED = crc32("BasicQOL.PassiveLocked"),
    TEXT_DUPLICATE = crc32("BasicQOL.PassiveDuplicate"),
    TEXT_FAILED = crc32("BasicQOL.PassiveFailed"),
    TEXT_LIMIT = crc32("BasicQOL.PassiveLimit"),
    TEXT_SPECIAL_NONE = crc32("BasicQOL.PassiveSpecialNone"),
    TEXT_SLOT_CLOSED = crc32("BasicQOL.PassiveSlotClosed"),
    -- The category titles this mod writes; the archetype categories (6 and up, but 12) take the game's archetype names.
    TEXT_CATEGORY = {
      [0] = crc32("BasicQOL.PassiveCategoryAll"),
      [1] = crc32("BasicQOL.PassiveCategoryShot"),
      [2] = crc32("BasicQOL.PassiveCategoryFocus"),
      [3] = crc32("BasicQOL.PassiveCategoryDuel"),
      [4] = crc32("BasicQOL.PassiveCategoryWall"),
      [5] = crc32("BasicQOL.PassiveCategoryTeam"),
      [12] = crc32("BasicQOL.PassiveCategoryRewards"),
    },
    FIRST_ARCHETYPE_CATEGORY = 6,
    REWARDS_CATEGORY = 12,
    TEXT_SELECT = 2563379934,    -- The game's «Select» guide text.
    TEXT_BACK = VRFW.menu_keys.TEXT_BACK,
    GLYPH_ENTER = VRFW.menu_keys.GLYPH_ENTER,
    GLYPH_BACK = VRFW.menu_keys.GLYPH_BACK,
    GLYPH_FUNC3 = VRFW.menu_keys.GLYPH_FUNC3,
    KEY_ENTER = crc32("CMD_ENTER"),
    KEY_CLICK = crc32("CMD_ENTER_CLICK"),
    KEY_BACK = crc32("CMD_BACK"),
    KEY_RIGHT_CLICK = crc32("CMD_MOUSE_RIGHT_CLICK"),
    KEY_UP = crc32("CMD_UP"),
    KEY_DOWN = crc32("CMD_DOWN"),
    KEY_CLEAR = crc32("CMD_FUNC3"),
    KEY_SUB_PAGE = crc32("CMD_FUNC6"),   -- pad R3, keyboard N: the plate's next passive sub-page
    KEY_PREVIOUS_CATEGORY = crc32("CMD_FUNCL1"),
    KEY_NEXT_CATEGORY = crc32("CMD_FUNCR1"),
    -- The plate's five passive rows, and the layers of the list.
    ROWS = crc32("soccer11_20_formation_team_passive"),
    ROW_COUNT = 5,
    PASSIVES_PAGE = 2,             -- The plate's page type of the passive rows (the game's team passives page).
    LIST = crc32("basicqol_passive_list"),
    ITEM = crc32("basicqol_passive_row"),
    BACK = crc32("basicqol_passive_list_back"),
    FILTER = crc32("basicqol_passive_filter"),
    -- The draw priorities of the list layers, above the team dock.
    PRIORITY_BACK = 449,
    PRIORITY_LIST = 450,
    PRIORITY_ITEM = 451,
    PRIORITY_FILTER = 452,
    -- The list frame's empty-list text node shows the category title, in this style.
    CATEGORY_NODE = crc32("_text_list_empty01"),
    CATEGORY_STYLE = crc32("fs_28_w_cc_2d0_001_sclw"),
    FILTER_HIDDEN_MESHES = { crc32("_line_base01"), crc32("_gtxt_teamdock01"), crc32("_gtxt_rpg01") },
    LIST_HIDDEN_LOCATORS = { crc32("_pos_scr_base01"), crc32("_pos_scr_obj01") },
    BACK_ATLAS = crc32("#/menu/20_cmn/cmn02/cmn02_01/cmn02_01.g4tx"),
    BACK_SPRITE = crc32("bg_blue01"),
    BACK_SLOT = crc32("bg_black00"),
    CURSOR = crc32("cmn05_01_cursor"),
    GUIDE = crc32("mainmenu01_06_base_button_guide"),
    ROW_OUTLINE = crc32("_passive_base01_ol01"),
    CURSOR_TRACE = crc32("cursor"),
    ROW_GREY_MATERIAL = crc32("gray_out"),
    ROW_LOCK_ANIME = crc32("lock"),
    LOCKED_ROW_SHADE = 0.6,
    -- A list row (the technique list row): its plates, texts, icon quads and the parts the editor never shows.
    ITEM_PLATE_FOCUSED = crc32("_list_base_xs01_on"),
    ITEM_PLATE_IDLE = crc32("_list_base_xs01_off"),
    ITEM_HIDDEN_PLATES = { crc32("_list_base_xs01_ol"), crc32("_list_base_xs01_ok") },
    ITEM_TEXT_FOCUSED = crc32("_text_list01_on"),
    ITEM_TEXT_IDLE = crc32("_text_list01_off"),
    ITEM_ICON_MESH = crc32("_icon_sp_area_dmy01"),
    ITEM_ICON_SLOT = crc32("icon_sp_area_dmy01"),
    ITEM_BUILD_MESH = crc32("_icon_sixth_dmy01"),
    ITEM_BUILD_SLOT = crc32("icon_sixth_dmy01"),
    ITEM_CHECK_MESH = crc32("_icon_check01"),
    ITEM_HIDDEN_LOCATORS = { crc32("_pos_equip01"), crc32("_pos_have01") },
    ITEM_HIDDEN_NUMBERS = { crc32("num_have01"), crc32("num_equip01") },
    -- The list rows are pseudo handles: the first of VRFW's [config.passive_config] list_handles plus the row index
    -- (CMND_VRFW_PASSIVE_CONFIG_LIST; the one source of the range, read once).
    LIST_HANDLES = "passive_config.list_handles",
    -- The slot kind code of CMND_VRFW_PASSIVE_CONFIG_SLOT for the special slot.
    SLOT_KIND_SPECIAL = 1,
    -- The refusal codes of CMND_VRFW_PASSIVE_CONFIG_SET with a message of their own, and the lock reason «not in the layout».
    REFUSED_LOCKED = 2,
    REFUSED_DUPLICATE = 4,
    REFUSED_LIMIT = 7,
    LOCK_REASON_LAYOUT = 2,
    SOUND_MOVE = crc32("sy0005"),
    SOUND_OK = crc32("sy0000"),
    SOUND_REFUSED = crc32("sy0003"),
    SOUND_BACK = crc32("sy0006"),
    PASSIVE_TEXT = VRFW.commands.PASSIVE_DESCRIPTION,     -- (passive, 0) -> ok, its description
    -- The pointer zones (screen px): half sizes of a plate row, a list row's box from its layer position, the two
    -- category arrows from the filter layer's position, and the scroll bands above and below the list.
    PLATE_ROW_HALF_WIDTH = 414,
    PLATE_ROW_HALF_HEIGHT = 46,
    LIST_ROW_X = -98,
    LIST_ROW_WIDTH = 970,
    LIST_ROW_HEIGHT = 104,
    CATEGORY_LEFT = { 120, 95 },
    CATEGORY_RIGHT = { 563, 90 },
    CATEGORY_TOP = -172,
    CATEGORY_HEIGHT = 56,
    SCROLL_BAND_HEIGHT = 40,
    FOCUS_LOG_MAX = 200,
    -- The session: its coroutine, the player, the mode (above 0 while rows can be edited) and the guide's menu.
    session = nil,
    handle = nil,
    mode = 0,
    parent = 0,
    visible_rows = 6,
    off = nil,
    pointer = nil,
    focus_logs = 0,
    zones_logged = false,
  }
  BasicQOL.passive_editor = E

  local function command(...)
    return VRFW.host.command(...)
  end

  local function menu(...)
    return VRFW.host.menu_command(...)
  end


  local function input(key)
    return BasicQOL.menu_key.held(key)
  end

  -- Back also answers to the right click, as the retail CMD_MOUSE_RIGHT_CLICK -> CMD_BACK row of every menu layer.
  local function pressed(key)
    return input(key) or (key == E.KEY_BACK and input(E.KEY_RIGHT_CLICK))
  end

  local function sound(id)
    command(C.SND_PLAY_SE, id)
  end

  -- Shows an OK window with a text and waits until it closed.
  local function message(id)
    local s = VRFW.host.text(id)
    if s ~= "" then
      VRFW.question.notice(s)
    end
  end

  -- Sets the button guide: entries of { text, glyph, command }.
  local function guide(entries)
    local list = {}
    for k, entry in ipairs(entries) do
      list[k] = { text = entry[1], icon = entry[2], command = entry[3], offset = k == 1 and 0 or 18 }
    end
    VRFW.footer_prompts.set(nil, E.parent or 0, list, { guide = E.GUIDE, declared = false })
  end

  local function category_text(category)
    if category >= E.FIRST_ARCHETYPE_CATEGORY and category ~= E.REWARDS_CATEGORY and MENU_DEF ~= nil
        and type(MENU_DEF.GetBuildTypeNameTextIdFromTeamBuildType) == "function" then
      local id = MENU_DEF.GetBuildTypeNameTextIdFromTeamBuildType(category - E.FIRST_ARCHETYPE_CATEGORY)
      if id ~= nil and id ~= 0 then
        return id
      end
    end
    return E.TEXT_CATEGORY[category] or E.TEXT_CATEGORY[0]
  end

  local function open_layer(layer, instance)
    instance = instance or 0
    if menu(C.IS_EXIST_LAYER, layer) and not menu(C.IS_OPEN_LAYER, layer, instance) then
      menu(C.OPEN_LAYER, layer, instance)
    end
  end

  -- The answers of CMND_VRFW_PASSIVE_CONFIG_SLOT for a slot of the session's player.
  local function slot_state(slot)
    local passive, configured, locked, stored, kind, reason = command(C.VRFW_PASSIVE_CONFIG_SLOT, E.handle, slot)
    return { passive = passive, configured = configured == true, locked = locked == true,
      stored = type(stored) == "number" and stored or 0, kind = type(kind) == "number" and kind or 0, reason = reason }
  end

  -- Whether the slot rules or the card's roster place keep row `row` of player `handle` empty (the row is not shown).
  local function row_unused(handle, row)
    return not VRFW.passive_rows.shown(handle, row)
  end

  -- The next shown row from `row` in direction `step` (+1 / -1), nil when none.
  local function next_row(row, step)
    local r = row + step
    while r >= 0 and r < E.ROW_COUNT do
      if not row_unused(E.handle, r) then
        return r
      end
      r = r + step
    end
    return nil
  end

  local function locked(slot)
    if E.mode <= 0 or not E.handle then
      return false
    end
    return slot_state(slot).locked
  end

  local function lock_text(slot)
    local reason = slot_state(slot).reason
    if reason == E.LOCK_REASON_LAYOUT then
      log("locked", slot, "slot limit max_slots", E.max_slots)
      return E.TEXT_SLOT_CLOSED
    end
    log("locked", slot, "rules", tostring(reason))
    return E.TEXT_LOCKED
  end

  -- The plate's player (the session's player while it runs).
  local function plate_player()
    for _, name in ipairs({ "GetPersonalPlateSelectCharaStHdlAuto", "GetPersonalPlateSelectCharaStHdl" }) do
      local get = rawget(_ENV, name)
      if type(get) == "function" then
        local ok, handle = pcall(get)
        if ok and type(handle) == "number" and handle ~= 0 then
          return handle
        end
      end
    end
    return E.handle or 0
  end

  local function plate_row_shown(row)
    local layers = VRFW.host.layers
    return VRFW.host.layer_exists(E.ROWS) and layers.open(E.ROWS, row) and layers.shown(E.ROWS, row)
  end

  -- The passive rows while they show: a mod's declared effect icons and the special slot's tile.
  local function decorate()
    local Icons = BasicQOL.passive_icons
    if Icons == nil or not plate_row_shown(0) then
      return
    end
    local handle = plate_player()
    for row = 0, E.ROW_COUNT - 1 do
      local has_passive, passive = command(C.GET_CHARA_TEAM_PASSIVE_INFO, handle, row, 0, false, false)
      if has_passive and type(passive) == "number" and passive ~= 0 then
        local has_effect, effect = command(C.PASSIVE_EFFECT, passive)
        if has_effect then
          Icons.row_effect_icon(E.ROWS, row, effect)
        end
      end
    end
    local has_special, _, tile, special_slot = command(C.VRFW_PASSIVE_CONFIG_SPECIAL, handle)
    Icons.special_tile = type(tile) == "number" and tile or 0
    if has_special == true and Icons.special_tile ~= 0 and type(special_slot) == "number" and special_slot >= 0 then
      menu(C.SET_SPRITE, E.ROWS, Icons.PLATE_ATLAS, Icons.special_tile, Icons.SLOT_TILE, 0, special_slot)
    end
  end

  -- Whether the current game mode has no passives.
  local function passives_off()
    E.off = command(C.VRFW_PASSIVES_OFF) == true
    return E.off
  end

  local function hide_plate_rows()
    if not VRFW.host.layer_exists(E.ROWS) then
      return
    end
    local layers = VRFW.host.layers
    for row = 0, E.ROW_COUNT - 1 do
      if layers.open(E.ROWS, row) and layers.shown(E.ROWS, row) then
        menu(C.SET_LAYER_VISIBLE, E.ROWS, row, false)
      end
    end
  end

  -- Redraws the five rows; a locked row is greyed and shows its lock.
  local function draw_rows()
    for row = 0, E.ROW_COUNT - 1 do
      if type(UpdatePassiveLayer) == "function" then
        pcall(UpdatePassiveLayer, E.ROWS, row)
      end
      local is_locked = locked(row)
      local shade = is_locked and E.LOCKED_ROW_SHADE or 1
      menu(C.MATERIAL_COLOR, E.ROWS, row, E.ROW_GREY_MATERIAL, shade, shade, shade)
      if is_locked then
        menu(C.PLAY_ANIME_TYPE, E.ROWS, row, E.ROW_LOCK_ANIME, 0)
      end
    end
  end

  -- Outlines row `selected` and puts the cursor on it (-1: none).
  local function mark(selected)
    for row = 0, E.ROW_COUNT - 1 do
      menu(C.SET_MESH_VISIBLE, E.ROWS, E.ROW_OUTLINE, row == selected, row)
      menu(C.SET_LAYER_ATTACH_LOCATOR_TRACE, E.ROWS, row, E.CURSOR_TRACE, row == selected)
    end
    menu(C.SET_LAYER_VISIBLE, E.CURSOR, 0, selected >= 0)
    -- The plate shows the focused row (its passives sub-page).
    VRFW.player_pages.set_row_focus(E.PASSIVES_PAGE, selected >= 0 and selected or nil)
  end

  local function rows_guide(selected)
    local entries = {}
    if not locked(selected) then
      entries[#entries + 1] = { E.TEXT_CHANGE, E.GLYPH_ENTER, E.KEY_ENTER }
      if slot_state(selected).configured then
        entries[#entries + 1] = { E.TEXT_CLEAR, E.GLYPH_FUNC3, E.KEY_CLEAR }
      end
    end
    entries[#entries + 1] = { E.TEXT_BACK, E.GLYPH_BACK, E.KEY_BACK }
    guide(entries)
  end

  local function list_guide()
    guide({ { E.TEXT_SELECT, E.GLYPH_ENTER, E.KEY_ENTER }, { E.TEXT_BACK, E.GLYPH_BACK, E.KEY_BACK } })
  end

  -- The list rows on screen: the row layer's instances, up to options.toml [config.passives] editor_max_rows.
  local function visible_row_count()
    local count = menu(C.GET_CREATE_LAYER_NUM, E.ITEM)
    if type(count) ~= "number" or count < 1 then
      return E.visible_rows
    end
    local most = BasicQOL.passive_session.tunable("editor_max_rows")
    return most ~= nil and math.min(count, most) or count
  end

  -- The width of a text in latin characters (a CJK character counts as 2).
  local function text_width(s)
    local width = 0
    for character in string.gmatch(s, "[\1-\127\194-\244][\128-\191]*") do
      width = width + ((string.byte(character) >= 224) and 2 or 1)
    end
    return width
  end

  local function flat_text(s)
    return (string.gsub(string.gsub(s, "\\n", " "), "\n", " "))
  end

  -- A description on one line when it fits the row's text box (editor_line_width characters), else on two lines.
  local function fit(s)
    local flat = string.gsub(flat_text(s), "  +", " ")
    local line = BasicQOL.passive_session.tunable("editor_line_width")
    local width = text_width(flat)
    if line == nil or width <= line then
      return flat
    end
    local own_break = string.find(s, "\\n", 1, true)
    if own_break ~= nil then
      local first, second = string.sub(s, 1, own_break - 1), flat_text(string.sub(s, own_break + 2))
      if text_width(first) <= line + 4 and text_width(second) <= line + 4 then
        return first .. "\\n" .. second
      end
    end
    local half, best, best_distance, position, counted, cut = width / 2, nil, nil, 1, 0, nil
    for character in string.gmatch(flat, "[\1-\127\194-\244][\128-\191]*") do
      if character == " " then
        local distance = math.abs(counted - half)
        if best_distance == nil or distance < best_distance then
          best, best_distance = position, distance
        end
      end
      counted = counted + ((string.byte(character) >= 224) and 2 or 1)
      position = position + #character
      if cut == nil and counted >= half then
        cut = position
      end
    end
    if best ~= nil and best_distance <= half / 2 then
      return string.sub(flat, 1, best - 1) .. "\\n" .. string.sub(flat, best + 1)
    end
    if cut ~= nil and cut <= #flat then
      return string.sub(flat, 1, cut - 1) .. "\\n" .. string.sub(flat, cut)
    end
    return flat
  end

  -- The description of a passive with its value filled in.
  local function passive_text(passive, effect, value)
    local decimals, shown = 0, value
    if MENU_DEF ~= nil and type(MENU_DEF.CalcPassiveEffectNeedDecimalDigitAndDisplayValue) == "function" then
      local ok, d1, d2 = pcall(MENU_DEF.CalcPassiveEffectNeedDecimalDigitAndDisplayValue, effect, value)
      if ok then
        decimals, shown = d1, d2
      end
    end
    local has_text, s = command(E.PASSIVE_TEXT, passive, 0)
    if not has_text or type(s) ~= "string" then
      return ""
    end
    local filled = command(C.TEXT_FILL_VALUE, s, "VALUE", shown, 0, 2, false, decimals)
    return fit(type(filled) == "string" and filled or s)
  end

  -- Row `index` of the last list CMND_VRFW_PASSIVE_CONFIG_LIST built: its passive, text, effect icon and build badge.
  local list_first
  local function list_entry(index, current)
    if list_first == nil then
      list_first = tonumber((command(C.VRFW_CONFIG_GET, "VRFW", E.LIST_HANDLES))) or false
      if not list_first then
        log("error: VRFW [config.passive_config] list_handles missing: the passive lists stay empty")
      end
    end
    local entry = { index = index, current = current, text = "", icon = 0, build = -1 }
    if not list_first then
      return entry
    end
    entry.handle = list_first + index
    local _, passive = command(C.GET_CHARA_TEAM_PASSIVE_INFO, entry.handle, 0, 0, true, false)
    local _, value = command(C.GET_CHARA_TEAM_PASSIVE_INFO, entry.handle, 0, 1, true, false)
    if type(passive) ~= "number" or passive == 0 then
      return entry
    end
    entry.passive = passive
    local has_effect, effect = command(C.PASSIVE_EFFECT, passive)
    effect = (has_effect and type(effect) == "number") and effect or 0
    entry.text = passive_text(passive, effect, type(value) == "number" and value or 0)
    local _, icon_type = command(C.GET_PASSIVE_EFFECT_INFO, effect, 2, 0)
    if type(icon_type) == "number" and type(GeTeamBuffIconTextureName) == "function" then
      local Icons = BasicQOL.passive_icons
      entry.icon = (Icons ~= nil and Icons.effect_icon(effect)) or GeTeamBuffIconTextureName(icon_type) or 0
    end
    local _, build_count = command(C.GET_PASSIVE_EFFECT_INFO, effect, 3)
    if type(build_count) == "number" and build_count > 0 then
      local _, build = command(C.GET_PASSIVE_EFFECT_INFO, effect, 4, 0)
      if type(build) == "number" then
        entry.build = build
      end
    end
    return entry
  end

  -- The list of a slot in a category: the entries, the category used and the index of the slot's current passive.
  local function build_list(slot, category)
    local count, used, current = command(C.VRFW_PASSIVE_CONFIG_LIST, E.handle, slot, category)
    if type(count) ~= "number" then
      count, used = 0, 0
    end
    if type(current) ~= "number" then
      current = -1
    end
    local state = slot_state(slot)
    local list, first = {}, 0
    for index = 0, count - 1 do
      local entry = list_entry(index, index == current)
      entry.special = state.kind == E.SLOT_KIND_SPECIAL
      list[#list + 1] = entry
      if index == current then
        first = index
      end
    end
    if state.configured then
      list[#list + 1] = { index = -1, clear = true, text = VRFW.host.text(E.TEXT_REMOVE), icon = 0, build = -1 }
    end
    return list, (type(used) == "number" and used or category), first
  end

  -- One list row, as the skill slot screen's passive picker draws it.
  local function draw_list_row(instance, entry, focused)
    local Icons = BasicQOL.passive_icons
    local layer = E.ITEM
    for _, plate in ipairs(E.ITEM_HIDDEN_PLATES) do
      menu(C.SET_MESH_VISIBLE, layer, plate, false, instance)
    end
    menu(C.SET_MESH_VISIBLE, layer, E.ITEM_PLATE_FOCUSED, focused, instance)
    menu(C.SET_MESH_VISIBLE, layer, E.ITEM_PLATE_IDLE, not focused, instance)
    menu(C.SET_MENU_TEXT_STRING, layer, E.ITEM_TEXT_FOCUSED, entry.text or "", instance)
    menu(C.SET_MENU_TEXT_STRING, layer, E.ITEM_TEXT_IDLE, entry.text or "", instance)
    menu(C.TEXT_VISIBLE, layer, E.ITEM_TEXT_FOCUSED, focused, instance)
    menu(C.TEXT_VISIBLE, layer, E.ITEM_TEXT_IDLE, not focused, instance)
    local has_icon = entry.icon ~= nil and entry.icon ~= 0
    local has_build = entry.build ~= nil and entry.build >= 0 and type(GeTeamBuffBuildTypeIconTextureName) == "function"
    if Icons ~= nil then
      Icons.row_backing(layer, instance, has_icon, has_build, entry.special)
    end
    menu(C.SET_MESH_VISIBLE, layer, E.ITEM_ICON_MESH, has_icon, instance)
    if has_icon and Icons ~= nil then
      menu(C.SET_SPRITE, layer, Icons.EFFECT_ATLAS, entry.icon, E.ITEM_ICON_SLOT, 0, instance)
    end
    menu(C.SET_MESH_VISIBLE, layer, E.ITEM_BUILD_MESH, has_build, instance)
    if has_build and Icons ~= nil then
      menu(C.SET_SPRITE, layer, Icons.PLATE_ATLAS, GeTeamBuffBuildTypeIconTextureName(entry.build), E.ITEM_BUILD_SLOT, 0, instance)
    end
    menu(C.SET_MESH_VISIBLE, layer, E.ITEM_CHECK_MESH, entry.current == true, instance)
    for _, locator in ipairs(E.ITEM_HIDDEN_LOCATORS) do
      menu(C.NODE_VISIBLE, layer, locator, false, instance)
    end
    for _, number in ipairs(E.ITEM_HIDDEN_NUMBERS) do
      menu(C.PRIM_VISIBLE, layer, instance, number, false)
    end
  end

  -- The category header: the arrows, the L1 / R1 glyphs and the category title.
  local function show_filter(show, category)
    if show then
      open_layer(E.FILTER)
      for _, mesh in ipairs(E.FILTER_HIDDEN_MESHES) do
        menu(C.SET_MESH_VISIBLE, E.FILTER, mesh, false, 0)
      end
      menu(C.TEXT_STYLE, E.LIST, 0, E.CATEGORY_NODE, E.CATEGORY_STYLE)
      menu(C.SET_MENU_TEXT_STRING, E.LIST, E.CATEGORY_NODE, VRFW.host.text(category_text(category or 0)), 0)
    end
    menu(C.SET_LAYER_VISIBLE, E.FILTER, 0, show)
    menu(C.SET_MESH_VISIBLE, E.LIST, E.CATEGORY_NODE, show, 0)
  end

  -- Shows the list from entry `first` with entry `selected` focused, or hides it.
  local function show_list(show, list, first, selected)
    if not show then
      show_filter(false)
    end
    menu(C.SET_LAYER_VISIBLE, E.BACK, 0, show)
    if show then
      menu(C.SET_SPRITE, E.BACK, E.BACK_ATLAS, E.BACK_SPRITE, E.BACK_SLOT, 0, 0)
    end
    open_layer(E.LIST)
    menu(C.SET_LAYER_VISIBLE, E.LIST, 0, show)
    for instance = 0, E.visible_rows - 1 do
      local entry = show and list[first + instance + 1] or nil
      open_layer(E.ITEM, instance)
      if entry ~= nil then
        pcall(draw_list_row, instance, entry, first + instance == selected)
      end
      menu(C.SET_LAYER_VISIBLE, E.ITEM, instance, entry ~= nil)
    end
  end

  -- The plate row of `slot` previews an entry of the list (nil: the slot's own passive again). A preview fills the row
  -- outside UpdatePassiveLayer, so the row's paints (a plate's own look of the row) run again after it.
  local function preview(slot, entry)
    if type(UpdatePassiveSkillLayerInfo) ~= "function" then
      return
    end
    if entry == nil then
      pcall(UpdatePassiveLayer, E.ROWS, slot)
      return
    elseif entry.clear then
      pcall(UpdatePassiveSkillLayerInfo, E.ROWS, slot, E.handle, slot, nil, nil, true, true)
    else
      pcall(UpdatePassiveSkillLayerInfo, E.ROWS, 0, entry.handle, slot, nil, nil, true, false)
    end
    VRFW.paint.again(E.ROWS, slot)
  end

  local function layer_position(layer, instance)
    local x, y = menu(C.LAYER_GLOBAL_POSITION, layer, instance)
    if type(x) == "number" and type(y) == "number" then
      return x, y
    end
    return nil
  end

  local function log_focus(where, row, by)
    E.focus_logs = E.focus_logs + 1
    if E.focus_logs <= E.FOCUS_LOG_MAX then
      log("focus", where, "row", row, "by", by)
    end
  end

  -- The pointer zones of the session: the plate rows that show.
  local function plate_row_zones(pointer)
    pointer.begin()
    for row = 0, E.ROW_COUNT - 1 do
      if plate_row_shown(row) then
        pointer.inst(E.ROWS, row, E.PLATE_ROW_HALF_WIDTH, E.PLATE_ROW_HALF_HEIGHT, row)
        if not E.zones_logged then
          local x, y = layer_position(E.ROWS, row)
          log("pointer zone plate row", row, "centre", tostring(x), tostring(y and -y))
        end
      end
    end
    E.zones_logged = true
  end

  -- The pointer zones of the list: the two category arrows, the rows on screen and the scroll bands.
  local function list_zones(pointer, list, first)
    pointer.begin()
    local filter_x, filter_y = layer_position(E.FILTER, 0)
    if filter_x ~= nil then
      local top = -(filter_y + E.CATEGORY_TOP)
      pointer.rect(filter_x + E.CATEGORY_LEFT[1], top, E.CATEGORY_LEFT[2], E.CATEGORY_HEIGHT, "category_previous")
      pointer.rect(filter_x + E.CATEGORY_RIGHT[1], top, E.CATEGORY_RIGHT[2], E.CATEGORY_HEIGHT, "category_next")
    end
    local top, bottom = nil, nil
    for instance = 0, E.visible_rows - 1 do
      if list[first + instance + 1] ~= nil then
        local x, y = layer_position(E.ITEM, instance)
        if x ~= nil then
          local row_top = -y - E.LIST_ROW_HEIGHT / 2
          pointer.rect(x + E.LIST_ROW_X, row_top, E.LIST_ROW_WIDTH, E.LIST_ROW_HEIGHT, instance)
          top = top or { x + E.LIST_ROW_X, row_top }
          bottom = { x + E.LIST_ROW_X, row_top + E.LIST_ROW_HEIGHT }
        end
      end
    end
    if top ~= nil and first > 0 then
      pointer.rect(top[1], top[2] - E.SCROLL_BAND_HEIGHT, E.LIST_ROW_WIDTH, E.SCROLL_BAND_HEIGHT, "scroll_up", -1)
    end
    if bottom ~= nil and first + E.visible_rows < #list then
      pointer.rect(bottom[1], bottom[2], E.LIST_ROW_WIDTH, E.SCROLL_BAND_HEIGHT, "scroll_down", 1)
    end
  end

  local function session_pointer()
    if E.pointer == nil and VRFW.pointer ~= nil then
      local ok, pointer = pcall(VRFW.pointer.new)
      if ok then
        E.pointer = pointer
      end
    end
    return E.pointer
  end

  local function pointer_reset()
    local pointer = session_pointer()
    if pointer ~= nil then
      pcall(pointer.reset)
    end
  end

  -- One frame of pointer input over `zones`: the event, and whether this frame's accept press is the pointer's.
  local function pointer_poll(zones, ...)
    local pointer = session_pointer()
    if pointer == nil or not pcall(zones, pointer, ...) then
      return {}, false
    end
    local ok, event = pcall(pointer.poll)
    if not ok or type(event) ~= "table" then
      return {}, false
    end
    local owns_ok, owns = pcall(pointer.owns)
    return event, owns_ok and owns == true
  end

  -- Redraws the header after a change, as the plate's own OnOpenLayer does.
  local function redraw_header()
    if type(UpdateCharaStatusPlateInfo) ~= "function" then
      return
    end
    local handle = nil
    if type(GetPersonalPlateSelectCharaStHdl) == "function" then
      local ok, shown = pcall(GetPersonalPlateSelectCharaStHdl)
      if ok and type(shown) == "number" and shown ~= 0 then
        handle = shown
      end
    end
    handle = handle or E.handle
    if handle ~= nil then
      pcall(UpdateCharaStatusPlateInfo, handle)
    end
  end

  -- The answer of a set request: the sound, and the message of a refusal.
  local function set_result(slot, done, code)
    if done then
      sound(E.SOUND_OK)
      redraw_header()
      return
    end
    sound(E.SOUND_REFUSED)
    preview(slot, nil)
    if code == E.REFUSED_LOCKED then
      message(E.TEXT_LOCKED)
    elseif code == E.REFUSED_LIMIT then
      message(E.TEXT_LIMIT)
    elseif code == E.REFUSED_DUPLICATE then
      message(E.TEXT_DUPLICATE)
    else
      message(E.TEXT_FAILED)
    end
  end

  local function first_row_showing(selected, count)
    return math.max(0, math.min(selected, count - E.visible_rows))
  end

  -- The list of a slot until a row is chosen or the player backs out; a chosen passive is stored.
  local function pick(slot)
    E.visible_rows = visible_row_count()
    local list, category, selected = build_list(slot, 0)
    if #list == 0 and slot_state(slot).kind == E.SLOT_KIND_SPECIAL then
      -- A special slot with no special passive for this player shows one row that says so.
      list = { { index = -1, none = true, text = VRFW.host.text(E.TEXT_SPECIAL_NONE), icon = 0, build = -1, special = true } }
      selected = 0
    end
    if #list == 0 then
      sound(E.SOUND_REFUSED)
      return
    end
    local first = first_row_showing(selected, #list)
    mark(-1)
    show_list(true, list, first, selected)
    show_filter(true, category)
    preview(slot, list[selected + 1])
    list_guide()
    coroutine.yield()
    local chosen = nil
    pointer_reset()
    while true do
      coroutine.yield()
      local moved, by, direction = false, "pad", nil
      local event, owns = pointer_poll(list_zones, list, first)
      local clicked = event.click
      local scroll = event.wheel or event.edge
      if pressed(E.KEY_BACK) then
        sound(E.SOUND_BACK)
        break
      elseif type(clicked) == "number" or (not owns and (pressed(E.KEY_ENTER) or pressed(E.KEY_CLICK))) then
        if type(clicked) == "number" and list[first + clicked + 1] ~= nil then
          selected = first + clicked
          log_focus("list", selected, "mouse click")
        end
        chosen = list[selected + 1]
        break
      elseif clicked == "category_previous" or clicked == "category_next" then
        direction = clicked == "category_previous" and -1 or 1
        by = "mouse"
      elseif type(event.hover) == "number" and list[first + event.hover + 1] ~= nil and first + event.hover ~= selected then
        selected = first + event.hover
        moved, by = true, "mouse"
      elseif scroll ~= nil then
        -- The wheel and the scroll bands move the window; the focus stays under the pointer or inside the window.
        local scrolled = math.max(0, math.min(first + scroll, #list - E.visible_rows))
        if scrolled ~= first then
          first = scrolled
          if type(event.hot) == "number" and list[first + event.hot + 1] ~= nil then
            selected = first + event.hot
          else
            selected = math.max(first, math.min(selected, first + E.visible_rows - 1))
          end
          moved, by = true, "mouse"
        end
      elseif pressed(E.KEY_DOWN) and selected < #list - 1 then
        selected = selected + 1
        if selected >= first + E.visible_rows then
          first = first + 1
        end
        moved = true
      elseif pressed(E.KEY_UP) and selected > 0 then
        selected = selected - 1
        if selected < first then
          first = first - 1
        end
        moved = true
      elseif pressed(E.KEY_PREVIOUS_CATEGORY) or pressed(E.KEY_NEXT_CATEGORY) then
        direction = pressed(E.KEY_PREVIOUS_CATEGORY) and -1 or 1
      end
      if direction ~= nil then
        local next_category = command(C.VRFW_PASSIVE_CONFIG_CATEGORY_NEXT, E.handle, slot, category, direction)
        if type(next_category) == "number" and next_category ~= category then
          local next_list, used = build_list(slot, next_category)
          if #next_list > 0 then
            list, category = next_list, used
            selected = 0
            for k, entry in ipairs(list) do
              if entry.current then
                selected = k - 1
              end
            end
            first = first_row_showing(selected, #list)
            show_filter(true, category)
            moved = true
          end
        end
      end
      if moved then
        sound(E.SOUND_MOVE)
        show_list(true, list, first, selected)
        preview(slot, list[selected + 1])
        log_focus("list", selected, by)
      end
    end
    show_list(false, list, first, selected)
    if chosen ~= nil and not chosen.none then
      local passive = 0
      if not chosen.clear then
        passive = funcLuaCommand(C.VRFW_PASSIVE_CONFIG_LIST_ID, chosen.index)
      end
      local done, code = funcLuaCommand(C.VRFW_PASSIVE_CONFIG_SET, E.handle, slot, passive)
      log("set", E.handle, slot, passive, done, code)
      set_result(slot, done, code)
    else
      preview(slot, nil)
    end
    coroutine.yield()
  end

  -- A session for a player: the five rows take the focus until the player backs out.
  local function run_session(handle)
    local got, mode, _, _, max_slots, inactive = command(C.VRFW_PASSIVE_CONFIG_INFO, handle)
    if got ~= true or type(mode) ~= "number" or mode <= 0 then
      return
    end
    E.handle, E.mode = handle, mode
    E.max_slots = type(max_slots) == "number" and max_slots or E.ROW_COUNT
    log("session", handle, "mode", mode, "max_slots", E.max_slots, "inactive", inactive)
    if type(UpdatePersonalPlatePage) == "function" then
      pcall(UpdatePersonalPlatePage, E.PASSIVES_PAGE)
    end
    coroutine.yield()
    draw_rows()
    if type(inactive) == "number" and inactive > 0 then
      -- Stored choices the current rules do not apply (more than max_slots, or of the wrong kind).
      message(E.TEXT_INACTIVE)
    end
    local selected = 0
    while selected < E.ROW_COUNT - 1 and (locked(selected) or row_unused(handle, selected)) do
      selected = selected + 1
    end
    mark(selected)
    rows_guide(selected)
    coroutine.yield()
    E.zones_logged = false
    pointer_reset()
    local function focus_row(row, by)
      selected = row
      sound(E.SOUND_MOVE)
      mark(selected)
      rows_guide(selected)
      log_focus("plate", selected, by)
    end
    local function after_change()
      draw_rows()
      mark(selected)
      rows_guide(selected)
      pointer_reset()
    end
    while true do
      coroutine.yield()
      local event, owns = pointer_poll(plate_row_zones)
      local clicked = type(event.click) == "number" and event.click or nil
      if pressed(E.KEY_BACK) then
        sound(E.SOUND_BACK)
        break
      elseif clicked ~= nil or (not owns and (pressed(E.KEY_ENTER) or pressed(E.KEY_CLICK))) then
        if clicked ~= nil and clicked ~= selected then
          selected = clicked
          mark(selected)
          log_focus("plate", selected, "mouse click")
        end
        if locked(selected) then
          sound(E.SOUND_REFUSED)
          message(lock_text(selected))
          rows_guide(selected)
          pointer_reset()
        else
          sound(E.SOUND_OK)
          pick(selected)
          after_change()
        end
      elseif type(event.hover) == "number" and event.hover ~= selected then
        focus_row(event.hover, "mouse")
      elseif pressed(E.KEY_DOWN) and next_row(selected, 1) ~= nil then
        focus_row(next_row(selected, 1), "pad")
      elseif pressed(E.KEY_UP) and next_row(selected, -1) ~= nil then
        focus_row(next_row(selected, -1), "pad")
      elseif pressed(E.KEY_SUB_PAGE) then
        -- A plate that pages its rows names the row of its next sub-page; the plate follows the focus there.
        local row = VRFW.player_pages.next_row_page(E.PASSIVES_PAGE, selected)
        if row ~= nil and row ~= selected and not row_unused(handle, row) then
          focus_row(row, "sub-page key")
        end
      elseif pressed(E.KEY_CLEAR) then
        -- A configured row, or a stored choice that is not active, goes back to the slot's own passive.
        local state = slot_state(selected)
        if not state.locked and (state.configured or state.stored ~= 0) then
          local done, code = funcLuaCommand(C.VRFW_PASSIVE_CONFIG_SET, handle, selected, 0)
          set_result(selected, done, code)
          after_change()
        else
          sound(E.SOUND_REFUSED)
        end
      end
    end
    mark(-1)
    E.mode = 0
    draw_rows()
  end

  -- Ends the session and tells the asking menu.
  local function finish()
    E.session = nil
    E.pointer = nil
    local ok, err = pcall(mark, -1)
    if not ok then
      log("row mark not cleared", tostring(err))
    end
    ok, err = pcall(show_list, false, {}, 0, 0)
    if not ok then
      log("list not hidden", tostring(err))
    end
    log("session end")
    VRFW.param.replace(BasicQOL.passive_session.KEY_DONE, 1)
  end

  local function resume(...)
    local ok, err = coroutine.resume(E.session, ...)
    if not ok then
      log("session error", err)
      finish()
    elseif coroutine.status(E.session) == "dead" then
      finish()
    end
  end

  -- Every frame: the running session goes on, or a request of a menu starts one.
  -- Whether a request may wait in the session's parameters: once when the plate comes up (a menu may have sent it
  -- before) and again when a menu sends the request event (BasicQOL.passive_session.REQUEST_EVENT). Until 2026-11-29
  -- the plate asked the parameter every frame.
  local request_due = true

  local function poll()
    if E.session ~= nil then
      resume()
      return
    end
    if not request_due then
      return
    end
    request_due = false
    local Session = BasicQOL.passive_session
    if Session == nil or not VRFW.param.has(Session.KEY_REQUEST) then
      return
    end
    local handle = VRFW.param.take(Session.KEY_REQUEST)
    E.parent = VRFW.param.take(Session.KEY_PARENT) or 0
    E.session = coroutine.create(run_session)
    resume(handle)
  end

  local function own_layer(layer)
    return layer == E.BACK or layer == E.LIST or layer == E.ITEM or layer == E.FILTER
  end

  -- In a game mode without passives the plate shows no passive rows; else the game's row (not a row the slot rules keep
  -- empty for the player), then its decorations.
  VRFW.host.on(STEM, "UpdatePassiveLayer", { id = "BasicQOL.passive_editor_rows", phase = "around",
    fn = function(update, layer, row, ...)
      if layer == E.ROWS and E.session == nil and passives_off() then
        menu(C.SET_LAYER_VISIBLE, layer, row, false)
        return
      end
      local r = table.pack(update(layer, row, ...))
      if layer == E.ROWS then
        if row_unused(plate_player(), row) then
          menu(C.SET_LAYER_VISIBLE, layer, row, false)
        end
        pcall(decorate)
      end
      return table.unpack(r, 1, r.n)
    end })

  VRFW.host.on(STEM, "OnInit", { id = "BasicQOL.passive_editor_request", phase = "after", create = true,
    fn = function()
      request_due = true
      local Session = BasicQOL.passive_session
      if Session ~= nil then
        VRFW.menu_event.on(Session.REQUEST_EVENT, crc32(STEM), "BasicQOL.passive_editor_request@" .. STEM, function()
          request_due = true
        end)
      end
    end })

  -- frame-calls: runs a session's coroutine while one is open; the request is read only when request_due is set
  -- (the plate's opening and the request event), so idle frames call nothing. An error ends the session, logged, so
  -- the asking menu gets its input back.
  VRFW.host.on(STEM, "PostStep", { id = "BasicQOL.passive_editor_step", phase = "after", create = true,
    fn = function()
      if E.session == nil and not request_due then
        return
      end
      local ok, err = pcall(poll)
      if not ok then
        log("session poll error", tostring(err))
        if E.session ~= nil then
          finish()
        end
      end
    end })

  -- The rows' look follows the events that change it, not every frame (until 2026-11-29 PostStep hid the rows and
  -- decorated them again each frame: ~3 + 13 commands a frame on every plate, audit 2026-11-29 P5 / R7): the row
  -- update above, a row's set-up or open, and the plate's two visibility passes, which may show every row again.
  local function rows_changed()
    if E.off and E.session == nil then
      pcall(hide_plate_rows)
    end
    pcall(decorate)
  end
  for _, point in ipairs({"OnSetupLayer", "OnOpenLayer"}) do
    VRFW.host.on(STEM, point, { id = "BasicQOL.passive_editor_rows_" .. point, phase = "after",
      fn = function(_, layer)
        if layer == E.ROWS then
          rows_changed()
        end
      end })
  end
  for _, point in ipairs({"SetVisiblePersonalPlateLayerAll", "SetVisibleStatusBaseChildLayerAll"}) do
    VRFW.host.on(STEM, point, { id = "BasicQOL.passive_editor_rows_" .. point, phase = "after", fn = rows_changed })
  end

  -- A plate closed during a session ends it, so the asking menu stops waiting and gets its input back.
  VRFW.host.on(STEM, "FinalizeMenu", { id = "BasicQOL.passive_editor_close", phase = "before", create = true,
    fn = function()
      if E.session ~= nil then
        log("plate closed during the session")
        finish()
      end
    end })

  -- The list layers start hidden, above the team dock; the game's own set-up does not run for them.
  VRFW.host.on(STEM, "OnSetupLayer", { id = "BasicQOL.passive_editor_setup", phase = "around",
    fn = function(setup, layer, instance, ...)
      if not own_layer(layer) then
        return setup(layer, instance, ...)
      end
      local priority = (layer == E.BACK and E.PRIORITY_BACK) or (layer == E.LIST and E.PRIORITY_LIST)
        or (layer == E.FILTER and E.PRIORITY_FILTER) or E.PRIORITY_ITEM
      menu(C.SET_DRAW_PRIORITY, layer, instance, priority, true)
      if layer == E.LIST then
        for _, locator in ipairs(E.LIST_HIDDEN_LOCATORS) do
          menu(C.NODE_VISIBLE, layer, locator, false, instance)
        end
        menu(C.SET_MESH_VISIBLE, layer, E.CATEGORY_NODE, false, instance)
      end
      menu(C.SET_LAYER_VISIBLE, layer, instance, false)
    end })

  VRFW.host.on(STEM, "OnOpenLayer", { id = "BasicQOL.passive_editor_open", phase = "around",
    fn = function(open, layer, instance, ...)
      if not own_layer(layer) then
        return open(layer, instance, ...)
      end
      if E.session == nil then
        menu(C.SET_LAYER_VISIBLE, layer, instance, false)
      end
    end })
end
