-- ability_list_menu: the pick mode of the VictoryRoadDeluxe skill board (victoryroaddeluxe_skill_board_menu).
-- Pick mode runs only while the board's slot parameter is present at OnInit; otherwise every wrapper passes straight to the game.
-- No engine call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.board_pick = VictoryRoadDeluxe.board_pick or {slot = 0}
do
  local Pick = VictoryRoadDeluxe.board_pick

  -- The parameters shared with the board screen.
  local KEY = {
    SLOT = @crc:VictoryRoadDeluxe.board_pick_slot@,      -- board slot 1..6 (moves), 7 (Spirit half), 8 (Mix half)
    CHARA = @crc:VictoryRoadDeluxe.board_pick_chara@,    -- the player's status handle
    RESULT = @crc:VictoryRoadDeluxe.board_pick_result@,  -- the chosen move id; absent means Back
    COVER = @crc:VictoryRoadDeluxe.board_pick_cover@,    -- set with a create entry: the list stays open as the flow's cover
  }
  local C = {
    CAN_PLACE = @crc:CMND_VICTORYROADDELUXE_BOARD_CAN_PLACE@,  -- (chara, slot, move) -> ok, reason, the limit the reason names (0 = none), explained
    SLOT_OF = @crc:CMND_VICTORYROADDELUXE_SLOT_OF@,            -- (move) -> kind (3 = a picker create entry), ...
    SLOT_TABS = @crc:CMND_VICTORYROADDELUXE_BOARD_SLOT_TABS@,  -- (slot) -> the skill tab group of its picker ("" = every tab)
    SKILL_TABS = @crc:CMND_VRFW_SKILL_TABS@,                    -- () -> n, categories (0 = registry off)
    TAB_WINDOW = @crc:CMND_VRFW_SKILL_TAB_WINDOW@,              -- (group) -> start, count
    PLAY_SE = @crc:CMND_SND_PLAY_SE@,
    CLOSE_MENU = @crc:CMND_CLOSE_MENU_OBJECT@,
    MENU_EXISTS = @crc:CMND_IS_EXIST_MENU_OBJECT@,
    MENU_CLOSED = @crc:CMND_IS_CLOSE_MENU_OBJECT@,
    SET_PRIM_COLOR = @crc:CMND_SET_PRIM_COLOR@,                 -- (layer, instance, prim, r, g, b)
    BASE_PRIM_COLOR = 3648327470,   -- (layer, instance, prim) -> r, g, b of the layout
    POINTER_INSIDE = VRFW.commands.POINTER_ON_TOUCH,    -- (menu, layer, instance, node) -> the pointer is inside the node
  }
  local UI = {
    STEM = "ability_list_menu",
    MENU = @crc:ability_list_menu@,
    LIST = @crc:team05_03_ability_list@,
    ITEM = @crc:team08_02_ability_list_item@,
    TAB_ITEM = @crc:cmn06_20_list_tab_item@,
    FILTER_MENU = @crc:item_filter_menu@,
    SORT_WINDOW = @crc:sub_window@,
    TOUCH_NODE = @crc:_touch_list01@,
    COUNT_PRIMS = {@crc:num_equip01@, @crc:num_have01@},
    NAME_TEXTS = {@crc:_text_list01_on@, @crc:_text_list01_off@},
    GRAY_MATERIAL = @crc:gray_out@,
    MENU_CTRL = @crc:MENU_CTRL@,
    ENTER = @crc:CMD_ENTER@,
    CLICK = @crc:CMD_ENTER_CLICK@,
    -- Presses that must be released before the list accepts a choice.
    LATCHED = {@crc:CMD_ENTER@, @crc:CMD_ENTER_CLICK@, @crc:CMD_VRFW_MOUSE_LEFT@, @crc:CMD_FUNC3@},
    SE_REFUSED = @crc:sy0003@,
    SE_DECIDE = @crc:sy0010@,
    GUIDE_ENTER_TEXT = 3790324331,   -- the retail Accept guide text of this list
    GUIDE_ENTER_GLYPH = VRFW.menu_keys.GLYPH_ENTER,  -- the retail Accept guide glyph
  }
  -- the board slots a pick may fill: the first move slot to the Mix of the card loadout VictoryRoadDeluxe declares
  -- (Features/PlayerSets/card_loadout.toml, VRFW.CardLoadout; written in at build, its last [[add]] entry)
  local LOADOUTS = @CARD_LOADOUT@
  local FIRST_SLOT, MIX_SLOT = 1, LOADOUTS[#LOADOUTS].mix_slot
  -- A create entry's row is a button that starts a creation, never a stock: its count boxes and numbers are hidden (and
  -- shown again when the list reuses that row for an item).
  local CREATE_ROW = {
    KIND = 3,
    MESHES = {@crc:_icon_cmd_type_dmy01@, @crc:_icon_cmd_type_base01@, @crc:_icon_sp_sub_dmy01@, @crc:_base_have01@,
      @crc:_base_equip01@, @crc:_icon_have01@, @crc:_gtxt_equip01@},
    LOCATORS = {@crc:_pos_equip01@, @crc:_pos_have01@},
  }
  -- The nodes of the retail miximax detail card (UpdateMixiMaxDetailInfo) a create entry's card hides: the four pages,
  -- their page marks, the partner's face and the page guide.
  local CREATE_DETAIL = {
    LAYER = @crc:team00_30_aura_mixi_max_detail_info@,
    PAGE_GUIDE = @crc:team00_40_change_page_guide@,
    LOCATORS = {@crc:_pos_page01@, @crc:_pos_page02@, @crc:_pos_page03@, @crc:_pos_page04@, @crc:_pos_page05@,
      @crc:_pos_list01@},
    TEXTS = {@crc:_text_fsp01@, @crc:_text_flavor01@, @crc:_text_flavor02@, @crc:_text_flavor05@, @crc:_text_area01@,
      @crc:_text_page_title01@, @crc:_text_page_title02@, @crc:_text_page_title04@, @crc:_text_scr_btn01@},
    MESHES = {@crc:_list02_01_on@, @crc:_list02_02_on@, @crc:_list02_03_on@, @crc:_list02_04_on@,
      @crc:_icon_chr_dmy01@, @crc:_gtxt_armed01@},
  }
  local OPEN_FRAMES = 10       -- frames that ignore the press which opened the list
  local STABLE_FRAMES = 2      -- frames a focus must hold before a click outside a known row decides it

  local Log = VRFW.logger.new("VictoryRoadDeluxe board pick")

  -- Sets the skill tab window the list builds from; "" means the whole list.
  local function SetTabWindow(group)
    local tabs = VRFW.host.command(C.SKILL_TABS)
    if type(tabs) ~= "number" or tabs <= 0 then
      return
    end
    local start, count = VRFW.host.command(C.TAB_WINDOW, group)
    if group ~= "" then
      Log("tab window", group, tostring(start), tostring(count))
    end
  end

  -- The tab window of board slot `slot`: the group the skill board declares for it, or the whole list outside the pick mode.
  local function SetSlotTabWindow(slot)
    if slot >= FIRST_SLOT and slot <= MIX_SLOT then
      local group = VRFW.host.command(C.SLOT_TABS, slot)
      SetTabWindow(type(group) == "string" and group or "")
    else
      SetTabWindow("")
    end
  end

  local function Start(slot, chara)
    Pick.slot, Pick.chara = slot, chara
    -- other mods follow the pick and refuse its rows through VRFW (docs/framework/ability-list-pick.md)
    VRFW.ability_list_pick.start("VictoryRoadDeluxe.skill_board", { chara = chara, slot = slot })
    VRFW.move_badges.list_player(UI.ITEM, chara)          -- the rows' badges show his shout
    Pick.allowed, Pick.explained, Pick.rows, Pick.detail, Pick.refused = {}, {}, {}, 0, {}
    Pick.create, Pick.dressed = {}, {}
    Pick.frames, Pick.decided_frame, Pick.last_focus, Pick.focus_frame, Pick.news = 0, -1, 0, 0, nil
    Pick.latched, Pick.popup, Pick.sort_open = true, false, false
  end

  -- Logs how many rows the board refused for each reason while the list was open.
  local function LogRefusals()
    local parts = {}
    for why, n in pairs(Pick.refused or {}) do
      parts[#parts + 1] = tostring(why) .. "=" .. tostring(n)
    end
    if #parts > 0 then
      table.sort(parts)
      Log("refused rows", Pick.slot, table.concat(parts, " "))
    end
  end

  local function Finish()
    LogRefusals()
    Pick.slot = 0
    VRFW.ability_list_pick.stop()
    VRFW.move_badges.list_player(UI.ITEM, nil)
    SetTabWindow("")
  end

  -- Asks the board whether the move fits the slot, once per move while the list is open.
  local function Allowed(move)
    if move == nil or move == 0 then
      return false
    end
    local ok = Pick.allowed[move]
    if ok == nil then
      local placed, why, _, explained = VRFW.host.command(C.CAN_PLACE, Pick.chara, Pick.slot, move)
      -- another mod's refusal of the row (VRFW.ability_list_pick.refused), asked after the board's own test
      local refused = placed == true and VRFW.ability_list_pick.refused(move) or nil
      if refused ~= nil then placed, why, explained = false, refused, false end
      ok = placed == true
      Pick.allowed[move] = ok
      Pick.explained[move] = not ok and explained == true
      if not ok then
        local reason = tostring(why or "failed")
        Pick.refused[reason] = (Pick.refused[reason] or 0) + 1
      end
    end
    return ok
  end

  -- True when the board refuses the move for a reason it explains to the player (the Talent limit, a Talent whose option is off).
  local function Explained(move)
    return not Allowed(move) and Pick.explained[move] == true
  end

  -- Shades a list row the way the retail board list greys a move that is not available.
  local function Shade(layer, instance, shade)
    for _, prim in ipairs(UI.COUNT_PRIMS) do
      local r, g, b = VRFW.host.menu_command(C.BASE_PRIM_COLOR, layer, instance, prim)
      if r ~= nil then
        VRFW.host.menu_command(C.SET_PRIM_COLOR, layer, instance, prim, r * shade, g * shade, b * shade)
      end
    end
    for _, node in ipairs(UI.NAME_TEXTS) do
      VRFW.host.menu_command(VRFW.commands.TEXT_SHADE, layer, instance, node, 1 - shade)
    end
    VRFW.host.menu_command(VRFW.commands.MATERIAL_COLOR, layer, instance, UI.GRAY_MATERIAL, shade, shade, shade)
  end

  -- True when `move` is a picker create entry (asked once per move while the list is open).
  local function IsCreateEntry(move)
    local known = Pick.create[move]
    if known == nil then
      known = move ~= 0 and tonumber((VRFW.host.command(C.SLOT_OF, move))) == CREATE_ROW.KIND
      Pick.create[move] = known
    end
    return known
  end

  --- True when move `move` is a create entry of the open picker: its detail card stays the retail one, stripped to its
  --- name and icon (DressCreateDetail); every other row's card is the «Habilidades» screen's (Keshin skill_card).
  function Pick.create_entry(move)
    return Pick.slot ~= 0 and type(move) == "number" and IsCreateEntry(VRFW.ids.unsigned(move))
  end

  -- Hides (create entry) or shows again (an item on a row that held one) the count boxes and numbers of a list row.
  local function DressCreateRow(layer, instance, create)
    if not create and not Pick.dressed[instance] then
      return
    end
    Pick.dressed[instance] = create or nil
    for _, mesh in ipairs(CREATE_ROW.MESHES) do
      VRFW.host.menu_command(VRFW.commands.SET_MESH_VISIBLE, layer, mesh, not create, instance)
    end
    for _, locator in ipairs(CREATE_ROW.LOCATORS) do
      VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, layer, locator, not create, instance)
    end
    for _, prim in ipairs(UI.COUNT_PRIMS) do
      VRFW.host.menu_command(VRFW.commands.PRIM_VISIBLE, layer, instance, prim, not create)
    end
  end

  -- Hides every part of the miximax detail card but the name and the icon, as the retail card of a keshin without a
  -- move does (UpdateKeshinDetailInfo_ChangeSkillEmpty), with its description page hidden too.
  local function DressCreateDetail()
    local layer = CREATE_DETAIL.LAYER
    if VRFW.host.menu_command(VRFW.commands.IS_EXIST_LAYER, layer) ~= true then
      return
    end
    for _, locator in ipairs(CREATE_DETAIL.LOCATORS) do
      VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, layer, locator, false, 0)
    end
    for _, text in ipairs(CREATE_DETAIL.TEXTS) do
      VRFW.host.menu_command(VRFW.commands.TEXT_VISIBLE, layer, text, false, 0)
    end
    for _, mesh in ipairs(CREATE_DETAIL.MESHES) do
      VRFW.host.menu_command(VRFW.commands.SET_MESH_VISIBLE, layer, mesh, false, 0)
    end
    VRFW.host.menu_command(VRFW.commands.PRIM_VISIBLE, layer, 0, VRFW.card_prims.PAGE1_NUMBER, false)
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, CREATE_DETAIL.PAGE_GUIDE, 0, false)
  end

  -- True while menu input `key` is on (asked only in a frame with input news).
  local function KeyDown(key)
    return VRFW.input_news.down(key, UI.MENU_CTRL)
  end

  -- The filter menu, the sort window or the game keyboard (a name search typed over the list) is open. The keyboard's
  -- own keys are not the list's: the Enter that ends the text stays latched until it is released, as a popup's close.
  local function PopupOpen()
    if Pick.popup or VRFW.host.menu_command(C.MENU_EXISTS, UI.FILTER_MENU) == true
        or VRFW.host.command(VRFW.commands.KEYBOARD_BUSY) == true then
      return true
    end
    if Pick.sort_open then
      if VRFW.host.command(C.MENU_CLOSED, UI.SORT_WINDOW) == false then
        return true
      end
      Pick.sort_open, Pick.latched = false, true
    end
    return false
  end

  -- Blocks input while a popup is open and until every latched press is released; the second answer is true when a
  -- popup blocks.
  local function InputBlocked()
    if PopupOpen() then
      Pick.latched = true
      return true, true
    end
    if Pick.latched then
      for _, key in ipairs(UI.LATCHED) do
        if KeyDown(key) then
          return true
        end
      end
      Pick.latched = false
    end
    return false
  end

  local function FocusedMove()
    local instance = VRFW.focus.get(UI.ITEM)
    local move = instance ~= nil and Pick.rows[instance] or nil
    if move ~= nil and move ~= 0 then
      return move
    end
    return Pick.detail
  end

  -- Writes the chosen move, saves the shown tab's filter through the retail Back and closes the list. A create entry
  -- leaves the list open with its input off instead: the board's creation flow opens the partner's bank over it and
  -- the bank pick closes it once the bank is up (VRFW.bank_pick cover), so the board never shows in between.
  local function Commit(instance)
    local move = (instance ~= nil and Pick.rows[instance]) or FocusedMove()
    local explained = Explained(move)
    if not Allowed(move) and not explained then
      VRFW.host.command(C.PLAY_SE, UI.SE_REFUSED)
      return
    end
    -- a move refused for an explained limit goes back too: the board refuses it and shows the reason
    local slot = Pick.slot
    VRFW.param.replace(KEY.RESULT, move)
    VRFW.host.command(C.PLAY_SE, explained and UI.SE_REFUSED or UI.SE_DECIDE)
    Finish()
    if type(OnBack) == "function" then
      OnBack()
    end
    if IsCreateEntry(move) then
      VRFW.menu_input.set(UI.MENU, false)
      VRFW.param.replace(KEY.COVER, 1)
      Log("picked", VRFW.ids.hex_text(move), "for slot", slot, "(create entry: the list stays as the cover)")
      return
    end
    VRFW.host.command(C.CLOSE_MENU, UI.MENU)
    Log("picked", VRFW.ids.hex_text(move), "for slot", slot)
  end

  -- Runs one choice per frame, never while a popup or a latched press is active.
  local function Decide(instance)
    if Pick.slot == 0 or Pick.latched or PopupOpen() or Pick.decided_frame == Pick.frames then
      return
    end
    Pick.decided_frame = Pick.frames
    local ok, err = pcall(Commit, instance)
    if not ok then
      Log("pick failed:", tostring(err))
      VRFW.host.command(C.PLAY_SE, UI.SE_REFUSED)
    end
  end

  -- The pointer is inside the focused row: true, false, or nil when the engine cannot tell.
  local function PointerOnFocusedRow()
    local instance = VRFW.focus.get(UI.ITEM)
    if instance == nil then
      return false, nil
    end
    local inside = VRFW.host.menu_command(C.POINTER_INSIDE, UI.MENU, UI.ITEM, instance, UI.TOUCH_NODE)
    if type(inside) ~= "boolean" then
      return nil, instance
    end
    return inside, instance
  end

  -- The viewer group handles Accept natively, so Step reads Accept and the click itself.
  -- One frame of the list's input. A frame with no input news (VRFW.input_news: no key, pointer or menu changed) asks
  -- nothing, unless the last one left a question open: a popup up, or a click waiting for its focus to settle.
  local function PollInput()
    Pick.frames = Pick.frames + 1
    if Pick.frames < OPEN_FRAMES then
      return
    end
    local news = VRFW.input_news.version()
    if news == Pick.news then
      return
    end
    Pick.news = news
    local blocked, popup = InputBlocked()
    local focus = FocusedMove()
    if focus ~= Pick.last_focus then
      Pick.last_focus, Pick.focus_frame = focus, Pick.frames
    end
    if blocked then
      if popup then
        Pick.news = nil                               -- the keyboard closes without input news: ask again next frame
      end
      return
    end
    if KeyDown(UI.ENTER) then
      Decide(nil)
    elseif KeyDown(UI.CLICK) then
      local inside, instance = PointerOnFocusedRow()
      if inside == true then
        Decide(instance)
      elseif inside == nil then
        if Pick.frames - Pick.focus_frame >= STABLE_FRAMES then
          Decide(nil)
        else
          Pick.news = nil                             -- the focus has not settled: ask again next frame
        end
      end
    end
  end

  -- The tab window is set before the skill tab registry rebuilds the list's tab tables. The host runs the edits at its
  -- first dispatch, which can come after OnInit took the slot parameter: the slot OnInit started wins then.
  VRFW.host.on(UI.STEM, "@edit", {id = "VictoryRoadDeluxe.board_pick_tabs", before = "menu_engine.skill_tabs", fn = function()
    local slot = VRFW.param.has(KEY.SLOT) and tonumber(VRFW.param.get(KEY.SLOT)) or Pick.slot
    SetSlotTabWindow(slot or 0)
  end})

  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      local slot = tonumber(VRFW.param.take(KEY.SLOT)) or 0
      if slot >= FIRST_SLOT and slot <= MIX_SLOT then
        VRFW.param.clear(KEY.RESULT)
        Start(slot, VRFW.param.get(KEY.CHARA) or 0)
        Log("pick for slot", slot)
      else
        Pick.slot = 0
        VRFW.ability_list_pick.stop()
      end
      -- the list builds its tabs from the window inside the game's OnInit
      SetSlotTabWindow(Pick.slot)
      local r = table.pack(game_init(...))
      if Pick.slot ~= 0 and type(UpdateButtonGuide) == "function" then
        UpdateButtonGuide()
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  -- frame-calls: reads the decide keys, the popups and the focused row only in a frame with input news while the list picks; loop left: while a popup is up or a click waits for the focus to settle they are asked each frame
  VRFW.host.wrap("Step", function(game_step)
    return function(...)
      local r = table.pack(game_step(...))
      if Pick.slot ~= 0 then
        local ok, err = pcall(PollInput)
        if not ok then
          Log("input failed:", tostring(err))
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  -- A drawn row is dressed and shaded after the game draws it. A host handler (not a global wrapper), so the row memo
  -- (VRFW Skills/Patches/ability_list_menu/125_row_memo.lua) skips it with the row in a frame where nothing changed.
  VRFW.host.on(UI.STEM, "UpdateListItem", {id = "VictoryRoadDeluxe.board_pick_rows", phase = "after",
    fn = function(_, layer, instance, inventory)
      if Pick.slot ~= 0 and layer == UI.ITEM then
        -- VRFW.commands is read here: the patch files fill it after the chunk loads
        local move = VRFW.ids.unsigned(VRFW.host.command(VRFW.commands.ITEM_TO_SKILL, inventory))
        Pick.rows[instance] = move
        DressCreateRow(layer, instance, IsCreateEntry(move))
        Shade(layer, instance, (move ~= 0 and not Allowed(move)) and VRFW.skill_board_lock.GREY or 1)
      end
    end})

  VRFW.host.wrap("UpdateSkillDetailWindow", function(game_detail)
    return function(move, ...)
      if Pick.slot ~= 0 then
        Pick.detail = type(move) == "number" and VRFW.ids.unsigned(move) or 0
      end
      return game_detail(move, ...)
    end
  end)

  -- A create entry's detail card keeps its name and icon only: the retail miximax card adds a partner's face, his move
  -- and four pages, and a create entry has none of them.
  VRFW.host.wrap("UpdateAuraSkillDetailInfo", function(game_aura_detail)
    return function(move, ...)
      local r = table.pack(game_aura_detail(move, ...))
      if Pick.slot ~= 0 and type(move) == "number" and IsCreateEntry(VRFW.ids.unsigned(move)) then
        DressCreateDetail()
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  -- A tab without items leaves no focused move.
  VRFW.host.wrap("OnChangeFocus", function(game_focus)
    return function(layer, ...)
      local r = table.pack(game_focus(layer, ...))
      if Pick.slot ~= 0 and layer == UI.TAB_ITEM then
        local count = VRFW.host.menu_command(VRFW.commands.LIST_COUNT, UI.LIST)
        if type(count) ~= "number" or count <= 0 then
          Pick.rows, Pick.detail = {}, 0
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("OnAfterReceiveFilterParam", function(game_filter)
    return function(...)
      if Pick.slot ~= 0 then
        Pick.detail = 0
      end
      return game_filter(...)
    end
  end)

  VRFW.host.wrap("OnEnter", function(game_enter)
    return function(layer, instance, ...)
      if Pick.slot ~= 0 and (layer == UI.LIST or layer == UI.ITEM) then
        Decide(nil)
      end
      return game_enter(layer, instance, ...)
    end
  end)

  VRFW.host.wrap("OnDecideFocus", function(game_decide)
    return function(layer, instance, ...)
      if Pick.slot ~= 0 and (layer == UI.LIST or layer == UI.ITEM) then
        Decide(layer == UI.ITEM and instance or nil)
      end
      return game_decide(layer, instance, ...)
    end
  end)

  -- Back leaves no result and gives the list its whole tab row again.
  VRFW.host.wrap("OnBack", function(game_back)
    return function(...)
      if Pick.slot ~= 0 then
        VRFW.param.clear(KEY.RESULT)
        Finish()
      end
      return game_back(...)
    end
  end)

  -- The filter menu and the sort window latch the press that closes them.
  local function PopupWrapper(sort)
    return function(game_open)
      return function(...)
        if Pick.slot == 0 then
          return game_open(...)
        end
        Pick.popup = true
        local r = table.pack(pcall(game_open, ...))
        Pick.popup, Pick.latched = false, true
        if sort then
          Pick.sort_open = r[1] == true
        end
        if not r[1] then
          error(r[2], 0)
        end
        return table.unpack(r, 2, r.n)
      end
    end
  end
  VRFW.host.wrap("OpenFilter", PopupWrapper(false))
  VRFW.host.wrap("OpenSortSubWindow", PopupWrapper(true))

  -- The retail Accept entry joins the button guide while the list picks.
  if VRFW.footer_prompts ~= nil then
    VRFW.footer_prompts.add({name = "VictoryRoadDeluxe.board_pick_accept", menu = UI.STEM, text = UI.GUIDE_ENTER_TEXT,
      icon = UI.GUIDE_ENTER_GLYPH, command = UI.ENTER, when = function()
        return Pick.slot ~= 0
      end})
    VRFW.footer_prompts.attach(UI.STEM, "UpdateButtonGuide")
  end
end
