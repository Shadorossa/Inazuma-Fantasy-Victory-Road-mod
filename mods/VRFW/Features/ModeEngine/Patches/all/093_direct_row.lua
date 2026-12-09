-- lua_patch.scope: lazy

-- VRFW › direct row (every menu VM): after a straight reset into one of the game's menus, the row a mode's `direct.row`
-- names is pressed for the player once that menu takes input (docs/framework/modes-hub.md §4); a `direct.screen` is
-- given to that menu as the game's return menu at its OnInit instead, so it opens that screen straight at its own open,
-- as after a match, and never draws its page (docs/framework/modes-hub.md §49).
-- That menu is only passed through and never seen: the screen is black from its OnInit until the menu its row opened
-- starts drawing (that menu's first OnOpenLayer fades the screen in), its own fade-ins are held back and its rows are
-- left as the game draws them, but its green cursor (drawn over the fade) stays hidden and it takes no input while
-- unseen (§25); when the menu its row opened closes, the screen goes black at once, and once the
-- passed-through menu takes itself back (its own back path) it hands over to the host the card was chosen on with no
-- game reset (VRFW.reset.hand_over, docs/framework/modes-hub.md §46). A close that goes forward (the passed-through menu closes itself or is closed: a match starts) never
-- leads back to the host. A row asked with an option has its own question (sub-window, confirmation) answered with it
-- by VRFW.row_choice, and the question's windows are never taken for the menu the row reached.
-- A library: 093_direct_row_hooks.lua sets the command hooks and callback wraps at load and calls the M.on_* handlers
-- below, so it loads at the first hooked call of a VM.
if VRFW.direct_row == nil then
  local C = VRFW.commands
  local M = {}
  --- Advanced: The row a `direct` start presses in the game's menu it resets into: ask before the reset, the menu does the rest.
  VRFW.direct_row = M

  -- the request, kept in menu parameters across the reset: the target menu, the row's readable key (u32 crc32) or the
  -- screen the menu opens straight (u32 crc32), its reset and the option (+1) that answers the row's own question
  local P = {menu = "vrfw_direct_row_menu", item = "vrfw_direct_row_item", screen = "vrfw_direct_row_screen",
    reset = "vrfw_direct_row_reset", option = "vrfw_direct_row_option", mark = "vrfw_direct_row_mark"}
  -- the pass-through, kept as long as no other reset comes: the passed-through menu (u32 crc32), its reset, the menu
  -- its row reached (u32 crc32), whose own close covers the screen in its VM, and whether that menu is drawing (1)
  local PASS = {menu = "vrfw_direct_pass_menu", reset = "vrfw_direct_pass_reset", destination = "vrfw_direct_pass_destination",
    shown = "vrfw_direct_pass_shown", forward = "vrfw_direct_pass_forward"}
  -- the menus that draw the destination's screen besides the destination itself: the other menus of the open that
  -- reached it (a menu opened with its variant, CMND_OPEN_MENU_OBJECT(enjoy_team_select_menu, enjoy_team_select_menu_offline))
  -- and the menus the destination opens. One parameter per menu (this prefix and its hex id) holding the reset it
  -- belongs to, so a part of an earlier reset is no part.
  local PART = "vrfw_direct_pass_part_"
  -- the root of a `direct` start with no row and no screen (the game's menu is the player's own screen), kept as long
  -- as no other reset comes: that menu (u32 crc32) and its reset; its own Back to the title leads back to the host, or
  -- into the root menu `back` (u32 crc32) the request names
  local ROOT = {menu = "vrfw_direct_root_menu", reset = "vrfw_direct_root_reset", back = "vrfw_direct_root_back"}
  local BACK_FUNCTION = VRFW.crc32("back")   -- the function key id a menu's OnFunction gets for Back
  -- the game's list layers whose rows the request may name, as the menu hubs lay them out
  local LIST_LAYERS = {}
  for _, name in ipairs({"mainmenu90_10_list_item_large", "mainmenu90_11_list_item_middle", "mainmenu90_12_list_item_small"}) do
    LIST_LAYERS[#LIST_LAYERS + 1] = VRFW.crc32(name)
  end
  local IS_LIST_LAYER = {}
  for _, layer in ipairs(LIST_LAYERS) do
    IS_LIST_LAYER[layer] = true
  end
  local CURSOR = VRFW.crc32("cursor")
  -- the game's green list cursor layer: it is drawn over the screen's fade, so a passed-through menu keeps it hidden
  local cursor_layer_id = nil
  local function cursor_layer()
    cursor_layer_id = cursor_layer_id or VRFW.ids.unsigned(VRFW.crc32("cmn05_01_cursor"))
    return cursor_layer_id
  end
  -- the game script of this VM (nil outside a menu script), given by the hooks file at the first call (M.attach)
  local HERE = nil
  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW direct_row")
    logger(...)
  end
  -- a warning line (issues.log): a card that does not reach its row's menu
  local function warn(...)
    logger = logger or VRFW.logger.new("VRFW direct_row")
    logger.warn(...)
  end
  -- `press`: true from the row's press until its decide returns (the game runs the decide in the menu's callback
  -- coroutine, as for the player's Accept); `pressing`: true only while the game is asked to run it
  local pending, frames, press, checked = nil, 0, nil, false
  local pressing, decided = false, false
  -- CMND_VRFW_MENU_DECIDE(menu, layer, row): the game's own decide of a list row (the menu object's DecideFocus slot)
  local DECIDE = VRFW.crc32("CMND_VRFW_MENU_DECIDE")
  local option = nil              -- the option the row's own question is answered with (0-based), nil for none
  local answer_frames = 0         -- frames VRFW.row_choice has answered since the press
  local target = nil              -- the readable key (crc32) of the row this menu presses, for the log lines
  local redrawn = false           -- the menu's rows were set up again once: no row sprite was seen before the request
  local settle, wait = nil, nil   -- [config.direct_row] settle_frames / wait_frames, read with the request
  local defer_saves = nil         -- [config.direct_row] defer_saves, read with the pass-through (1: its own autosaves are owed to the host)
  local drawn = {}                -- [sprite crc32] = {layer, row}: where this menu last drew the sprite
  local pass = nil                -- this menu is passed through: {frames, quiet, opened = {menu = true}, destination, held, back, shows_itself}
  local pass_checked = false      -- whether this VM asked once if it is the pass-through
  local cursor_wanted = true      -- the cursor visibility the menu itself last asked for, given back when it is the player's
  local hiding = false            -- this file sets the cursor's visibility itself (not the menu's own wish)
  local backed = false            -- this menu ran its own Back (OnBack, or OnFunction with the Back key)
  local root_back = nil           -- the way back to the host that replaced this menu's own reset to the title (resumed in Step)
  local request_item = nil        -- the row this menu took from the request (crc32), kept to press it again after the game's own question
  local request_option = nil      -- the option the request answers the row's own question with, kept for that press
  local request_mark = nil        -- the card's mark parameter (crc32) the request set, set again for that press

  -- a [config.direct_row] tunable of VRFW's options.toml
  local function Tunable(key)
    local value = VRFW.host.command(C.VRFW_CONFIG_GET, "VRFW", "direct_row." .. key)
    if type(value) ~= "number" then
      log("options.toml [config.direct_row] has no number", key, ": the row is not pressed")
    end
    return value
  end

  -- the game resets since boot (CMND_VRFW_GAME_RESETS), nil when the loader does not answer
  local function GameResets()
    local count = VRFW.host.command(C.VRFW_GAME_RESETS)
    return type(count) == "number" and count or nil
  end

  -- this VM's menu (crc32), nil outside a menu script
  local function HereMenu()
    return HERE ~= nil and VRFW.ids.unsigned(VRFW.crc32(HERE)) or nil
  end

  --- Internal: The game script `script` of this VM (093_direct_row_hooks.lua reads it at load); the first one given stays.
  function M.attach(script)
    if HERE == nil then
      HERE = script
    end
  end

  --- Advanced: Drops the request.
  function M.cancel()
    for _, name in ipairs({P.menu, P.item, P.screen, P.mark}) do
      VRFW.param.clear(name .. "_hi")
      VRFW.param.clear(name .. "_lo")
    end
    VRFW.param.clear(P.reset)
    VRFW.param.clear(P.option)
  end

  -- drops the root's way back to the host (M.ask_root)
  local function CancelRoot()
    VRFW.param.clear(ROOT.menu .. "_hi")
    VRFW.param.clear(ROOT.menu .. "_lo")
    VRFW.param.clear(ROOT.back .. "_hi")
    VRFW.param.clear(ROOT.back .. "_lo")
    VRFW.param.clear(ROOT.reset)
  end

  --- Advanced: Drops the pass-through (the request and the way back to the host), a root's way back too (M.ask_root).
  function M.cancel_pass()
    for _, name in ipairs({PASS.menu, PASS.destination}) do
      VRFW.param.clear(name .. "_hi")
      VRFW.param.clear(name .. "_lo")
    end
    VRFW.param.clear(PASS.reset)
    VRFW.param.clear(PASS.shown)
    VRFW.param.clear(PASS.forward)
    CancelRoot()
  end

  --- Advanced: Asks the game's menu `menu` (crc32), opened next as the root of a `direct` start with no row and no screen, to go back to the host (VRFW.mode.return_to_host) when its own Back resets the game to the title (docs/framework/modes-hub.md §50); `ahead` as M.ask; `back` (optional, a root menu's crc32): the game resets straight into that menu instead of the host (a mode's own screen that sent the player to one of the game's menus, docs/framework/modes-hub.md §54). Kept until a later reset; answers true when asked.
  function M.ask_root(menu, ahead, back)
    local resets = GameResets()
    ahead = ahead == 0 and 0 or 1
    if resets == nil or type(menu) ~= "number" then
      log("no root request: the loader does not count the game resets, or no menu")
      return false
    end
    M.cancel()
    M.cancel_pass()
    VRFW.param.set_u32(ROOT.menu, menu)
    if type(back) == "number" then
      VRFW.param.set_u32(ROOT.back, back)
    end
    VRFW.param.replace(ROOT.reset, resets + ahead)
    return true
  end

  -- the pass-through of menu `menu` (crc32) for the reset `reset`: when the screen it opens closes, the game goes back to
  -- the host (VRFW.mode.return_to_host). A new pass-through starts clean: an earlier one's forward close, destination and
  -- shown flag (kept for a match that comes back to its menu) would otherwise read as this one's
  local function PassThrough(menu, reset)
    M.cancel_pass()
    VRFW.param.set_u32(PASS.menu, menu)
    VRFW.param.replace(PASS.reset, reset)
  end

  --- Advanced: Asks the game's menu `menu` (crc32), opened next, to press the row `row.item` names (its readable key); answers true when asked.
  --- Advanced: `ahead` is the game resets before that menu opens: 1 (default) after a straight reset, 0 after a hand-over (VRFW.reset.hand_over, no reset).
  --- Advanced: That menu is passed through until a later reset: when the menu its row opens closes, the game goes back to the host (VRFW.mode.return_to_host).
  --- Advanced: `choice` (0-based, optional) answers the row's own question with that option (VRFW.row_choice).
  --- Advanced: `row.mark` (optional, a readable key) is set to 1 as a menu parameter in that menu when it takes the request (docs/framework/modes-hub.md §17).
  function M.ask(menu, row, choice, ahead)
    local resets = GameResets()
    ahead = ahead == 0 and 0 or 1
    if resets == nil or type(row) ~= "table" or type(row.item) ~= "string" then
      log("no request: the loader does not count the game resets, or the row has no item")
      return false
    end
    M.cancel()
    VRFW.param.set_u32(P.menu, menu)
    VRFW.param.set_u32(P.item, VRFW.crc32(row.item))
    VRFW.param.replace(P.reset, resets + ahead)
    if type(choice) == "number" and choice >= 0 then
      VRFW.param.replace(P.option, choice + 1)
    end
    PassThrough(menu, resets + ahead)
    if type(row.mark) == "string" and row.mark ~= "" then
      VRFW.param.set_u32(P.mark, VRFW.crc32(row.mark))
    end
    return true
  end

  --- Advanced: Asks the game's menu `menu` (crc32), opened next, to open its screen `screen` (a menu's registry name) straight at its own open, as after a match: it gets it as the game's return menu at its OnInit (VRFW.menu_redirect.return_menu) and never draws its own page (docs/framework/modes-hub.md §49); answers true when asked.
  --- Advanced: `ahead` as VRFW.direct_row.ask. That menu is passed through as with a row: when the screen closes, the game goes back to the host.
  function M.ask_screen(menu, screen, ahead)
    local resets = GameResets()
    ahead = ahead == 0 and 0 or 1
    if resets == nil or type(screen) ~= "string" or screen == "" or VRFW.menu_redirect == nil then
      log("no request: the loader does not count the game resets, or the screen has no menu name")
      return false
    end
    M.cancel()
    VRFW.param.set_u32(P.menu, menu)
    VRFW.param.set_u32(P.screen, VRFW.crc32(screen))
    VRFW.param.replace(P.reset, resets + ahead)
    PassThrough(menu, resets + ahead)
    return true
  end

  -- the row's item and the option of its own question (nil for none) when the request names this VM's menu (taken:
  -- asked once), else nil; a request of an earlier reset is dropped here
  local function Take()
    local menu = VRFW.param.get_u32(P.menu)
    if menu == nil then
      return nil
    end
    local reset, now = tonumber(VRFW.param.get(P.reset)), GameResets()
    if reset == nil or now == nil or now > reset then
      M.cancel()
      log("dropped the request of reset", tostring(reset), "at reset", tostring(now))
      return nil
    end
    local stem = VRFW.host.script()
    if now < reset or stem == nil or VRFW.ids.unsigned(VRFW.crc32(stem)) ~= menu or VRFW.param.get_u32(P.screen) ~= nil then
      return nil
    end
    local item = VRFW.param.get_u32(P.item)
    local choice = tonumber(VRFW.param.get(P.option))
    -- the card's mark is set only in the menu that takes the request; that menu's own script reads and clears it
    local mark = VRFW.param.get_u32(P.mark)
    M.cancel()
    request_mark = mark
    if mark ~= nil then
      VRFW.param.replace(mark, 1)
    end
    log(stem, "takes the row", tostring(item), choice ~= nil and ("option " .. tostring(choice - 1)) or "")
    return item, choice ~= nil and choice - 1 or nil
  end

  -- true when the pass-through's params belong to the running reset (a later reset dropped them)
  local function PassOfThisReset()
    local reset, now = tonumber(VRFW.param.get(PASS.reset)), GameResets()
    return reset ~= nil and now ~= nil and now == reset
  end

  -- true when this VM's menu is the pass-through of the running reset (it stays one after a match comes back to it)
  local function TakePass()
    local menu = VRFW.param.get_u32(PASS.menu)
    if menu == nil or HereMenu() ~= menu then
      return false
    end
    local reset, now = tonumber(VRFW.param.get(PASS.reset)), GameResets()
    if reset == nil or now == nil or now ~= reset then
      M.cancel_pass()
      return false
    end
    log(HERE, "is passed through")
    return true
  end

  -- the rows of list layer `layer`: the menu's own count (GetNumUsedButtons) where its script has one, else the layer's
  -- instances (the game's Competition menu has no GetNumUsedButtons)
  local function Rows(layer)
    if type(GetNumUsedButtons) == "function" then
      return GetNumUsedButtons(layer) or 0
    end
    return VRFW.focus.count(layer)
  end

  -- the layer and place of the row an item names: the menu its row opens (GetLitItemInfo) or a sprite drawn on it; nil while none does
  local function Find(item)
    if type(GetLitItemInfo) == "function" then
      for _, layer in ipairs(LIST_LAYERS) do
        for i = 0, Rows(layer) - 1 do
          local info = GetLitItemInfo(layer, i)
          if info ~= nil and type(info.menuObjectName) == "number" and VRFW.ids.unsigned(info.menuObjectName) == item then
            return layer, i
          end
        end
      end
    end
    local row = drawn[item]
    if row ~= nil then
      return row[1], row[2]
    end
    return nil
  end

  -- true while a screen fade runs
  local function FadeRunning()
    return VRFW.host.command(C.BRIGHT_IS_FADE) == true
  end

  -- true while a fade runs or the screen is black; a passed-through menu is black on purpose, so only a running fade counts
  local function Fading()
    if pass ~= nil then
      return FadeRunning()
    end
    return VRFW.host.command(C.BRIGHT_IS_CLOSED) == true or FadeRunning()
  end

  -- the screen goes black at once: a passed-through menu is never on screen
  local function Cover()
    VRFW.host.command(C.FADE, 1, 0)
  end

  -- true while this menu is passed through and none of its own screens is shown (VRFW.direct_row.inside): it is never
  -- seen and never takes the player's input
  local function Unseen()
    return pass ~= nil and not pass.inside
  end

  -- the green cursor goes: the screen's fade does not cover it (owner 2026-11-20, the stadium menu's cursor on black)
  local function HideCursor()
    hiding = true
    VRFW.host.menu_command(C.SET_LAYER_VISIBLE, cursor_layer(), 0, false)
    hiding = false
  end

  -- the menu is the player's again (a request given up, a screen of its own inside it): its cursor as it last asked
  local function GiveCursorBack()
    hiding = true
    VRFW.host.menu_command(C.SET_LAYER_VISIBLE, cursor_layer(), 0, cursor_wanted)
    hiding = false
  end

  -- the passed-through menu's own layers, read with the pass-through from VRFW's options.toml ([layer crc32] = true):
  -- its page (`[config.direct_row.page_layers]`, hidden while it is unseen) and the layers the menus it opens draw
  -- through (`[config.direct_row.child_layers]`, shown only while one of them is up); a menu with no list keeps its own
  local page_layers, child_layers = {}, {}
  -- [layer crc32] = {[instance] = the visibility the menu last asked}: the instances of those layers set up so far
  local layer_wanted = {}

  -- the layers of this menu that `[config.direct_row.<section>.<menu>]` names, as a set of crc32
  local function LayerSet(section)
    local set = {}
    local names = table.pack(VRFW.host.command(C.VRFW_CONFIG_GET, "VRFW", "direct_row." .. section .. "." .. tostring(HERE)))
    for i = 1, names.n do
      if type(names[i]) == "string" then
        set[VRFW.ids.unsigned(VRFW.crc32(names[i]))] = true
      end
    end
    return set
  end

  -- true once the menu the row reached has started drawing (its VM's first OnOpenLayer faded the screen in)
  local function DestinationShown()
    return VRFW.param.has(PASS.shown)
  end

  -- notes menu `menu` (crc32) as a part of the destination's screen for the running reset
  local function NotePart(menu)
    local resets = GameResets()
    if resets ~= nil and type(menu) == "number" then
      VRFW.param.replace(PART .. VRFW.ids.hex_text(menu), resets)
    end
  end

  -- true when menu `menu` (crc32) draws the destination's screen: the destination itself or one of its parts
  local function DestinationPart(menu)
    if menu == nil then
      return false
    end
    if menu == VRFW.param.get_u32(PASS.destination) then
      return true
    end
    local resets = GameResets()
    return resets ~= nil and tonumber(VRFW.param.get(PART .. VRFW.ids.hex_text(menu))) == resets
  end

  -- the pass-through of this VM, asked once (at its first fade or its first step, whichever comes first); nil when
  -- this menu is not passed through
  local function Pass()
    if not pass_checked then
      pass_checked = true
      if TakePass() then
        -- a forward close before this open means a match was started from this menu and it came back after it
        local after_match = VRFW.param.has(PASS.forward)
        VRFW.param.clear(PASS.forward)   -- open again (after a match): its next close is a new one
        pass = {frames = 0, quiet = 0, opened = {}, held = false, resumed = false, after_match = after_match}
        settle, wait = Tunable("settle_frames"), Tunable("wait_frames")
        defer_saves = Tunable("defer_saves")
        page_layers, child_layers = LayerSet("page_layers"), LayerSet("child_layers")
      end
    end
    return pass
  end

  -- the first menu the pass-through opened that is up now, or nil while none is; the windows of the row's own question
  -- are not the menu it reached; of a menu opened with its variant, the menu itself (the first of its open)
  local function OpenedMenuUp()
    for menu, call in pairs(pass.opened) do
      if not VRFW.row_choice.window(menu) and VRFW.host.menu_command(C.IS_EXIST_MENU_OBJECT, menu) == true then
        return VRFW.host.menu_command(C.IS_EXIST_MENU_OBJECT, call[1]) == true and call[1] or menu
      end
    end
    return nil
  end

  -- true while layer `layer` (crc32) of this menu is kept hidden: a page layer while the menu is unseen, a child layer
  -- while it is unseen and none of the menus it opened is up
  local function LayerHidden(layer)
    if pass == nil or pass.inside then
      return false
    end
    if page_layers[layer] then
      return true
    end
    return child_layers[layer] == true and OpenedMenuUp() == nil
  end

  -- every set-up instance of those layers takes the visibility the pass-through gives it now: hidden while
  -- LayerHidden, else what the menu last asked (a screen of its own inside it, a request given up, a child menu up)
  local function ApplyLayers()
    hiding = true
    for layer, instances in pairs(layer_wanted) do
      local hidden = LayerHidden(layer)
      for inst, on in pairs(instances) do
        if VRFW.paint.ready(layer, inst) then
          VRFW.host.menu_command(C.SET_LAYER_VISIBLE, layer, inst, on and not hidden)
        end
      end
    end
    hiding = false
  end

  -- the menu is the player's again (a request given up, an error): its cursor and its own layers as it last asked them,
  -- and the screen fades in on it
  local function GiveMenuBack()
    GiveCursorBack()
    ApplyLayers()
    VRFW.reset.fade(false)
  end

  -- the passed-through menu takes itself back after the menu its row reached closed: from now on only `settle` frames
  -- pass before the way back to the host. Its own back path says so (MENU_RESUME of itself, the reopen of one of its
  -- lists, the focus set on one, its own fade-in); a close that goes forward closes the menu instead
  local function TakesItselfBack(why)
    if pass == nil or pass.destination == nil or pass.resumed or pass.back ~= nil or pass.inside
      or VRFW.param.has(PASS.forward) or OpenedMenuUp() ~= nil then
      return
    end
    pass.resumed = true
    ApplyLayers()   -- no menu of it is up: the layers its menus drew through are hidden again
    log(HERE, "takes itself back after menu", VRFW.ids.hex_text(pass.destination), "closed:", why)
  end

  -- true while one of the menu's lists holds the control focus (the menu takes input): the layer's control focus is
  -- on, or one of its rows holds the focus (whichever the menu's script sets up)
  local function TakesInput()
    for _, layer in ipairs(LIST_LAYERS) do
      if VRFW.host.menu_command(C.IS_CTRL_FOCUS_ACTIVE, layer) == true or VRFW.focus.get(layer) ~= nil then
        return true
      end
    end
    return false
  end

  -- true while the menu cannot take a press: a fade runs, a message window is open or no list takes input yet
  -- (a row of a list the focus is not on is pressed once another list of the menu takes input)
  local function Busy()
    return Fading() or VRFW.host.command(C.MESSAGE_BUSY) == true or not TakesInput()
  end

  -- what the menu shows while a request waits, for the log line of a request given up
  local function Waiting(item)
    local layer, index = Find(item)
    local rows = {}
    for _, list in ipairs(LIST_LAYERS) do
      rows[#rows + 1] = tostring(Rows(list)) .. (VRFW.focus.get(list) ~= nil and "*" or "")
    end
    local sprites = 0
    for _ in pairs(drawn) do
      sprites = sprites + 1
    end
    return string.format("row %s/%s, rows per list %s, %d row sprite(s) seen, fading %s, input %s",
      tostring(layer), tostring(index), table.concat(rows, ","), sprites, tostring(Fading()), tostring(TakesInput()))
  end

  -- puts the focus on the row and presses it, as the player's Accept does
  local function Press(layer, index)
    log(HERE, "presses the row", VRFW.ids.hex_text(target), ": row", index, "of layer", VRFW.ids.hex_text(layer))
    VRFW.host.menu_command(C.FOCUS_SET, layer, index, true)
    VRFW.host.menu_command(C.SET_CURSOR_LOCATOR, layer, CURSOR, index, Rows(layer))
    if type(SelectListItem) == "function" then
      SelectListItem(layer)
    end
    if option ~= nil and VRFW.row_choice.start(option) then
      answer_frames = 0
    end
    -- the game runs the decide (docs/framework/modes-hub.md §56): the menu's own callback coroutine calls
    -- OnDecideFocus and resumes it every frame, as after the player's Accept. A decide run in a coroutine of this
    -- library lived on this menu's Steps alone, which stop once the class select fades every menu for a match:
    -- soccer_top_menu's OpenList then never closed the menu and the free match never loaded (owner log 2026-12-04).
    press, pressing, decided = true, true, false
    local ok, answer = pcall(VRFW.host.command, DECIDE, HereMenu() or 0, layer, index)
    pressing = false
    if not decided then
      log(HERE, "the game did not run the row's decide:", tostring(answer))
      press = nil
    end
  end

  -- stops answering the row's own question, with the reason for the log
  local function StopAnswering(why)
    if VRFW.row_choice.active() then
      VRFW.row_choice.stop()
      log(HERE, "the row's own question is no longer answered:", why)
    end
  end

  -- true while the row's question is answered but its sub-window has not asked yet: nothing the row opened is its menu
  -- yet (at most `wait_frames` frames, for a row that asks nothing this time)
  local function QuestionPending()
    if not VRFW.row_choice.active() then
      return false
    end
    answer_frames = answer_frames + 1
    if VRFW.row_choice.given() then
      return false
    end
    if wait ~= nil and answer_frames > wait then
      StopAnswering("its sub-window never asked")
      return false
    end
    return true
  end

  -- back to the host the card was chosen on, under the black screen
  local function Back(why)
    log(HERE, "passed through, back to the host:", why)
    M.cancel_pass()
    if pending ~= nil then
      -- a press still waiting would run the row again on the way back (a new online connection under the hand-over)
      log(HERE, "the row's waiting press is dropped: the way back runs")
      pending, option = nil, nil
    end
    pass.back = coroutine.create(function()
      if VRFW.host.command(C.BRIGHT_IS_CLOSED) == true then
        log(HERE, "the screen is already black: no fade before the way back")
      else
        VRFW.reset.fade(true)
        VRFW.reset.wait_fade()
      end
      -- the passed-through menu is the open root menu: it hands over to the host with no game reset
      VRFW.mode.return_to_host(HERE)
    end)
  end

  -- a screen request naming this menu (VRFW.direct_row.ask_screen), taken at its OnInit, before its first layer opens:
  -- the game's return menu is that screen, so the menu's own open routes straight to it (the Competition menu's
  -- background OnOpenLayer: the Free Match list, the own teams pick, the online menu) and its page is never set up. The
  -- save the menu makes when its page opens is owed as on the way in through its page (on_save, `defer_saves`)
  local function GiveScreen()
    local menu, screen = VRFW.param.get_u32(P.menu), VRFW.param.get_u32(P.screen)
    if menu == nil or screen == nil or HereMenu() ~= menu then
      return
    end
    local reset, now = tonumber(VRFW.param.get(P.reset)), GameResets()
    M.cancel()
    checked = true   -- no row is pressed in this menu
    if reset == nil or now == nil or now ~= reset then
      log("dropped the screen request of reset", tostring(reset), "at reset", tostring(now))
      return
    end
    target = screen
    if not VRFW.menu_redirect.return_menu(screen) then
      warn(HERE, "could not give the screen", VRFW.ids.hex_text(screen), "as the game's return menu: its own page opens")
      M.cancel_pass()
      pass = nil
      GiveMenuBack()   -- the menu is the player's: it is not left black
      return
    end
    if defer_saves == 1 then
      VRFW.reset.owe_save()
    end
    log(HERE, "opens screen", VRFW.ids.hex_text(screen), "straight (the game's return menu): its page is never drawn",
      defer_saves == 1 and "; the save of its page is owed until the way to the title" or "")
  end

  --- Advanced: The menu's own script answers the row's question itself (docs/framework/modes-hub.md §17): answers the option chosen on the card (0-based), or nil when none was; VRFW.row_choice stops answering. Call it from the row's decide.
  --- Advanced: `peek` true only reads the option: VRFW.row_choice goes on answering the row's own question with it (the script lets the game's own decide run).
  function M.option(peek)
    local chosen = option
    if peek then
      return chosen
    end
    option = nil
    if chosen ~= nil then
      StopAnswering("the menu's own script answers it")
    end
    return chosen
  end

  --- Advanced: The passed-through menu's own script draws the row's screen inside this menu (an overlay, no menu of its own; docs/framework/modes-hub.md §17). `on` true: that screen is where the row leads and the screen fades in on it. `on` false: it closed, and the pass-through goes on as after a menu of the row closed: back to the host once this menu takes input again, never when a match starts. Answers false outside a pass-through. Call only from OnInit, Step or another callback.
  function M.inside(on, why)
    if Pass() == nil or pass.back ~= nil then
      return false
    end
    log(HERE, "the row's screen inside this menu", on and "opens:" or "closed:", tostring(why))
    if on then
      StopAnswering("the row's screen is up")
      pass.inside = true
      pass.destination = pass.destination or HereMenu()
      pass.held = false
      GiveMenuBack()
    else
      pass.inside = false
      pass.resumed = true
      pass.quiet = 0
      HideCursor()
      ApplyLayers()
    end
    return true
  end

  -- true while a general window or a message window of the game is open
  local function MessageUp()
    return VRFW.host.command(C.GENERAL_WINDOW_GONE) ~= true or VRFW.host.command(C.MESSAGE_BUSY) == true
  end

  -- true while the game's own question (M.on_message) is still up: a window is open, a fade runs or the menu has not
  -- taken input back
  local function QuestionUp()
    return MessageUp() or FadeRunning() or not TakesInput()
  end

  -- the game's own question was answered and the menu took input back: the screen is black again and, once, the row is
  -- pressed again (the question stood in for the row's menu: the Battle Bay tutorial question); a menu that closed going
  -- forward (the tutorial's match) is left to the game, and a second question ends as a row that reaches no menu
  local function QuestionAnswered()
    pass.asking, pass.held, pass.quiet, pass.frames = false, true, 0, 0
    Cover()
    HideCursor()
    if pass.asked_on_the_way then
      -- the row's own press asked it (the Multiplayer row's connection messages): that press goes on to its menu,
      -- a second press would run the row again over it (a second online connection under the open room menus)
      log(HERE, "the game's own message was a step of the row's press: the row is not pressed again")
      return
    end
    if VRFW.param.has(PASS.forward) or pass.pressed_again or request_item == nil then
      log(HERE, "the game's own question was answered: the row is not pressed again")
      return
    end
    pass.pressed_again = true
    if request_mark ~= nil then
      VRFW.param.replace(request_mark, 1)
    end
    pending, option, frames = request_item, request_option, 0
    log(HERE, "the game's own question was answered: the row", VRFW.ids.hex_text(request_item), "is pressed again")
  end

  -- one frame of a passed-through menu: while a menu it opened is up, that menu is on screen (a held fade-in is let
  -- through); while none is, the screen stays black, and once the menu its row reached closed and this menu takes input
  -- again (no fade running) for `settle` frames, the game goes back to the host
  local function StepPass()
    if not pass.inside and (pass.held or pass.asking or pass.back ~= nil) then
      HideCursor()   -- every black frame and under the game's own question: the menu's cursor is never seen
    end
    if pass.back ~= nil then
      if coroutine.status(pass.back) ~= "dead" then
        local ok, err = coroutine.resume(pass.back)
        if not ok then log("the way back failed:", tostring(err)) end
      end
      return
    end
    if pass.inside then
      -- the row's screen is drawn inside this menu (VRFW.direct_row.inside): it stays on screen
      pass.quiet = 0
      return
    end
    if pass.asking and OpenedMenuUp() ~= nil then
      -- the message was on the row's way to its menu, which is up now: the screen is that menu's, no press again
      pass.asking = false
      log(HERE, "the game's own message led to the row's menu: the row is not pressed again")
    elseif pass.asking then
      -- the game's own question is on screen until it is answered and the menu takes input back for `settle` frames
      if QuestionUp() then
        pass.quiet = 0
      else
        pass.quiet = pass.quiet + 1
        if settle ~= nil and pass.quiet >= settle then
          QuestionAnswered()
        end
      end
      return
    end
    if QuestionPending() then
      if VRFW.host.command(C.BRIGHT_IS_CLOSED) ~= true and not FadeRunning() then
        Cover()
      end
      return
    end
    local up = OpenedMenuUp()
    if up ~= nil then
      StopAnswering("menu " .. VRFW.ids.hex_text(up) .. " is up")
      if pass.destination == nil then
        pass.destination = up
        VRFW.param.clear(PASS.shown)
        VRFW.param.set_u32(PASS.destination, up)
        for _, part in ipairs(pass.opened[up]) do
          if part ~= up then
            NotePart(part)   -- the menu's variant, opened with it: its own script draws the screen
          end
        end
        log(HERE, "row", VRFW.ids.hex_text(target), "reached menu", VRFW.ids.hex_text(up))
      end
      pass.quiet = 0
      if not pass.held then
        return
      end
      -- the menu exists before it draws (its script loads later): the screen stays black until it draws, or, for a
      -- menu with no OnOpenLayer, until `wait_frames` frames passed
      pass.up_frames = (pass.up_frames or 0) + 1
      if DestinationShown() or (wait ~= nil and pass.up_frames > wait) then
        pass.held = false
        if not DestinationShown() then
          VRFW.reset.fade(false)
        end
        log(HERE, "menu", VRFW.ids.hex_text(up), "is drawn: the screen is its", "after", pass.up_frames, "frames")
      elseif VRFW.host.command(C.BRIGHT_IS_CLOSED) ~= true and not FadeRunning() then
        Cover()
      end
      return
    end
    pass.up_frames = 0
    if pass.destination ~= nil and MessageUp() then
      -- a message on the way back, after the row's menu closed (the Battle Bay online room's closing notice): it is
      -- on screen until it is answered, and the way back to the host waits for it; handed over under it, the host
      -- opened with the game's message still holding the input (owner log 2026-12-05 18:11:30: softlock)
      if not pass.notice then
        pass.notice, pass.held = true, false
        VRFW.reset.fade(false)
        log(HERE, "shows a message on its way back: the screen fades in on it, back to the host once it is answered")
      end
      pass.quiet = 0
      return
    end
    if pass.notice then
      pass.notice = false
      log(HERE, "its message on the way back was answered")
    end
    if not pass.held then
      -- no menu of the pass-through is up (the one the row reached closed): this menu is never shown
      pass.held = true
      Cover()
    elseif VRFW.host.command(C.BRIGHT_IS_CLOSED) ~= true and not FadeRunning() then
      -- a fade-in the game ran natively (not through a Lua fade): the screen is covered again
      Cover()
    end
    if pass.destination == nil then
      if VRFW.param.has(PASS.forward) then
        -- the passed-through menu was closed before any menu of it was up: the row's own answer starts a match (the
        -- campaign's Continue), the game goes on its own way
        StopAnswering("this menu is closed")
        return
      end
      if pass.after_match then
        -- back from the match its row started: no row is asked again. The menu takes input before it reopens the
        -- screen the match came from (the stadium reopens the team grid from a coroutine of its Step, well after
        -- its list takes input), so input alone is no sign: it goes back once it asked its own fade-in (its page is
        -- what it shows, no screen comes) and took input for `settle` frames; a screen it reopens is the
        -- destination above. A menu that neither fades in nor opens a screen goes back after `wait_frames`.
        -- Before 2026-12-09 it went back after `settle` frames of input: the hand-over to the host ran while the
        -- stadium opened the grid, which stayed drawn over the modes hub (owner, train79).
        if Fading() or not TakesInput() then
          pass.quiet = 0
        else
          pass.quiet = pass.quiet + 1
          if (pass.shows_itself and settle ~= nil and pass.quiet >= settle) or (wait ~= nil and pass.quiet >= wait) then
            Back(pass.shows_itself and "back from the match its row started" or "back from the match: no screen reopened")
          end
        end
        return
      end
      if pending == nil and press == nil and VRFW.host.command(C.MESSAGE_BUSY) ~= true and not Fading() then
        pass.frames = pass.frames + 1
        if wait ~= nil and pass.frames > wait then
          warn(HERE, "row", VRFW.ids.hex_text(target), "reached no menu")
          Back("no menu opened")
        end
      end
      return
    end
    if VRFW.param.has(PASS.forward) then
      -- the passed-through menu was closed: a match starts from the card's menu, the game goes on its own way
      if not pass.forward_seen then
        pass.forward_seen = true
        log(HERE, "is closed after menu", VRFW.ids.hex_text(pass.destination), ": forward, not back to the host")
      end
      return
    end
    if Fading() or not TakesInput() then
      pass.quiet = 0
      return
    end
    pass.quiet = pass.quiet + 1
    -- back to the host only once the passed-through menu took itself back (its MENU_RESUME of itself, its own back
    -- path); a menu that never says so goes back after `wait_frames` quiet frames, so no one is left black
    if (pass.resumed and settle ~= nil and pass.quiet >= settle) or (wait ~= nil and pass.quiet >= wait) then
      Back("menu " .. tostring(pass.destination) .. " closed" .. (pass.resumed and ", this menu took itself back" or ", quiet"))
    end
  end

  -- one frame: the press runs, or the request waits for its row
  local function Step()
    if root_back ~= nil then
      if coroutine.status(root_back) == "dead" then
        return   -- the reset into the host was asked: this VM ends with it
      end
      local ok, err = coroutine.resume(root_back)
      if not ok then
        -- the way back failed: the menu's own reset to the title, as the game asked
        log("the root's way back to the host failed:", tostring(err), ": the title")
        root_back = nil
        VRFW.reset.to_title()
      end
      return
    end
    if Pass() ~= nil then
      StepPass()
    end
    if press ~= nil then
      return   -- the row's decide runs in the game's callback coroutine; the request waits until it returns
    end
    if not checked then
      checked = true
      pending, option = Take()
      request_item, request_option = pending, option
      frames = 0
      target = pending
      if pending ~= nil and settle == nil then
        settle, wait = Tunable("settle_frames"), Tunable("wait_frames")
      end
    end
    if pending == nil then
      return
    end
    frames = frames + 1
    if settle == nil or wait == nil or frames > wait then
      -- the menu is the player's again: the screen fades in on it and nothing leads back to the host by itself
      warn("gave up: the row never took input:", Waiting(pending))
      pending = nil
      if pass ~= nil then
        M.cancel_pass()
        pass = nil
        GiveMenuBack()
      end
      return
    end
    local layer, index = Find(pending)
    if layer == nil and frames >= settle and not redrawn and next(drawn) == nil and type(OnSetupLayer) == "function" then
      -- no row sprite reached the command hook before the request (the menu set its rows up earlier): its own
      -- OnSetupLayer draws them again, once, through the hook
      redrawn = true
      log(HERE, "saw no row sprite after", frames, "frames: its rows are set up again")
      for _, list in ipairs(LIST_LAYERS) do
        for i = 0, Rows(list) - 1 do
          local ok, err = pcall(OnSetupLayer, list, i)
          if not ok then log("set up row", i, "of layer", VRFW.ids.hex_text(list), "failed:", tostring(err)) end
        end
      end
      return
    end
    if layer == nil or frames < settle or Busy() then
      return
    end
    pending = nil
    Press(layer, index)
  end

  -- The menu a pass-through's row reached covers the screen the moment it is closed (from its own VM or another), so
  -- the passed-through menu under it never shows for a frame on the way back to the host.
  --- Internal: The CLOSE_MENU_OBJECT hook of 093_direct_row_hooks.lua.
  function M.on_close(next_call, id, menu, ...)
    local destination = VRFW.param.get_u32(PASS.destination)
    if destination ~= nil and type(menu) == "number" and VRFW.ids.unsigned(menu) == destination and PassOfThisReset() then
      Cover()
      VRFW.param.clear(PASS.shown)
    end
    -- the passed-through menu itself is closed (by itself or by the card's menu): the scene's root goes, a match starts
    local passed = VRFW.param.get_u32(PASS.menu)
    if passed ~= nil and type(menu) == "number" and VRFW.ids.unsigned(menu) == passed and PassOfThisReset() then
      VRFW.param.set(PASS.forward, 1)
    end
    return next_call(id, menu, ...)
  end

  -- The menus the destination opens draw its screen too (its parts).
  --- Internal: The OPEN_MENU_OBJECT hook (the destination's parts) of 093_direct_row_hooks.lua.
  function M.on_parts(next_call, id, ...)
    if PassOfThisReset() and DestinationPart(HereMenu()) then
      for _, value in ipairs({...}) do
        if type(value) == "number" then
          NotePart(VRFW.ids.unsigned(value))
        end
      end
    end
    return next_call(id, ...)
  end

  -- The menu a pass-through's row reached fades the screen in when it starts drawing (the first OnOpenLayer of it or of
  -- one of its parts: enjoy_team_select_menu draws through its variant's script): it is the first screen seen, never
  -- the passed-through menu under it.
  -- A menu with no script of its own (network_menu: its screens are other menus, opened natively, whose VMs never
  -- learn they draw it) would leave the screen black for `wait_frames` frames (owner's loader.log 2026-11-23: 601
  -- frames, 4.7 s, on «Compete online»): so once the row reached its menu, any other menu whose script starts drawing
  -- is that menu's screen too; the passed-through menu itself never is.
  local drawing = false
  local function DrawsDestination()
    local here = HereMenu()
    if DestinationPart(here) then
      return true
    end
    return VRFW.param.get_u32(PASS.destination) ~= nil and here ~= VRFW.param.get_u32(PASS.menu)
  end
  --- Internal: The OnOpenLayer wrap of 093_direct_row_hooks.lua.
  function M.on_open_layer(original, ...)
    if not drawing then
      drawing = true
      if PassOfThisReset() and not DestinationShown() and DrawsDestination() then
        VRFW.param.set(PASS.shown, 1)
        VRFW.reset.fade(false)
        log(HERE, "is the pass-through's menu and starts drawing: the screen fades in on it")
      end
    end
    return original(...)
  end

  -- the list menus' handlers (093_direct_row_hooks.lua hooks them only in a VM whose script has OnDecideFocus)
  -- the sprites the menu draws on its list rows: a row named by its icon is found by them. Through the host's
  -- command hooks, which also take a funcLuaMenuCommand the engine sets after the patch files ran: the wrapper this
  -- file set with rawset at load saw no row sprite in the game's Competition menu (log 2026-11-18: «0 row sprite(s)
  -- seen»), so its cards never pressed their row
  --- Internal: The SET_SPRITE hook of 093_direct_row_hooks.lua.
  function M.on_drawn(next_call, id, ...)
    local layer, _, sprite, _, _, row = ...
    if type(layer) == "number" and IS_LIST_LAYER[VRFW.ids.unsigned(layer)] and type(sprite) == "number"
      and type(row) == "number" then
      drawn[VRFW.ids.unsigned(sprite)] = {layer, row}
    end
    return next_call(id, ...)
  end
  -- the menus a passed-through menu opens: the first one up is where its row leads (some take the menu second); one
  -- opened later (after the row's menu closed) brings the screen back too
  --- Internal: The OPEN_MENU_OBJECT hook (the menus a passed-through menu opens) of 093_direct_row_hooks.lua.
  function M.on_opened(next_call, id, ...)
    if pass ~= nil then
      -- each menu of the call, with the call's menus: a menu opened with its variant draws through it
      local call = {}
      for _, value in ipairs({...}) do
        if type(value) == "number" then
          call[#call + 1] = VRFW.ids.unsigned(value)
        end
      end
      for _, menu in ipairs(call) do
        pass.opened[menu] = call
      end
      local r = table.pack(next_call(id, ...))
      ApplyLayers()   -- a menu it opened is up: the layers that menu draws through show
      return table.unpack(r, 1, r.n)
    end
    return next_call(id, ...)
  end
  -- a passed-through menu fades nothing in while none of the menus it opened is up: the fade-in is held back until
  -- one is (StepPass lets it through), so the menu itself is never on screen
  --- Internal: The FADE / WHITE_FADE hook of 093_direct_row_hooks.lua.
  function M.on_fade(next_call, id, cover, ...)
    if cover == 0 and Pass() ~= nil and pass.back == nil and not pass.inside and not pass.asking and not pass.notice
      and OpenedMenuUp() == nil then
      if not pass.held then
        log(HERE, "is passed through: its fade-in is held until a menu it opened is up")
      end
      pass.held = true
      if pass.after_match and pass.destination == nil and not pass.shows_itself then
        pass.shows_itself = true   -- back from a match to its own page: no screen of it reopens
        log(HERE, "back from the match, it fades in on its own page")
      end
      TakesItselfBack("its own fade-in")
      return true
    end
    return next_call(id, cover, ...)
  end
  -- a passed-through menu that asks the player a question of its own before any menu of its row is up (the Battle Bay
  -- stadium menu asks its tutorial question in a system message before its Campaign, One on one and Multiplayer rows
  -- while the save has not answered it) shows it: the screen fades in on the question, never left black with the menu
  -- waiting for an answer no one sees; the row's own question, which VRFW.row_choice answers, is never one
  --- Internal: The MESSAGE_OPEN hook of 093_direct_row_hooks.lua.
  function M.on_message(next_call, id, ...)
    if Pass() ~= nil and pass.back == nil and not pass.inside and not pass.asking and pass.destination == nil
      and not VRFW.row_choice.active() and not VRFW.param.has(PASS.forward) then
      pass.asking, pass.held, pass.quiet = true, false, 0
      -- asked inside the row's own press (its decide still runs: the Multiplayer row's connection messages) or by the
      -- menu after the press ended (the tutorial question, which stands in for the row's menu)
      pass.asked_on_the_way = press ~= nil
      HideCursor()
      VRFW.reset.fade(false)
      log(HERE, "asks the player a question of its own before its row's menu: the screen fades in on it")
    end
    return next_call(id, ...)
  end
  -- the passed-through menu takes itself back after the menu its row reached closed (its own back path: MENU_RESUME of
  -- itself, as the Competition menu; the menu-input tokens stay untouched, owner rule); a match start never does, it
  -- closes the menu instead
  --- Internal: The MENU_RESUME hook of 093_direct_row_hooks.lua.
  function M.on_resumed(next_call, id, menu, on, ...)
    if pass ~= nil and type(menu) == "number" and VRFW.ids.unsigned(menu) == HereMenu() then
      TakesItselfBack("MENU_RESUME")
    end
    return next_call(id, menu, on, ...)
  end
  -- the Battle Bay stadium menu takes itself back with its input token only (never hooked): the first thing of its
  -- back path that is seen here is the reopen of its lists and the focus on one (WaitExecOtherMenu, v7.1.2), so the
  -- way back no longer waits `wait_frames` quiet frames (owner 2026-11-20: 4.5 s of black with its cursor)
  --- Internal: The OPEN_LAYER / FOCUS_SET hook of 093_direct_row_hooks.lua.
  function M.on_layers(next_call, id, layer, ...)
    if pass == nil or type(layer) ~= "number" then
      return next_call(id, layer, ...)
    end
    local r = table.pack(next_call(id, layer, ...))
    local which = VRFW.ids.unsigned(layer)
    if which == cursor_layer() and id == C.OPEN_LAYER then
      cursor_wanted = true
    end
    if IS_LIST_LAYER[which] then
      TakesItselfBack(id == C.OPEN_LAYER and "its list opens again" or "the focus on its list")
    end
    if Unseen() then
      HideCursor()
    end
    return table.unpack(r, 1, r.n)
  end
  -- the green cursor of a passed-through menu is drawn over the screen's fade: it stays hidden, whatever the menu
  -- asks; what it asked is given back when the menu is the player's (a screen of its own, a request given up)
  --- Internal: The SET_LAYER_VISIBLE / SET_CURSOR_LOCATOR hook of 093_direct_row_hooks.lua.
  function M.on_cursor(next_call, id, layer, instance, on, ...)
    if pass == nil or type(layer) ~= "number" then
      return next_call(id, layer, instance, on, ...)
    end
    local which = VRFW.ids.unsigned(layer)
    if which ~= cursor_layer() then
      local instances = layer_wanted[which]
      if id == C.SET_LAYER_VISIBLE and instances ~= nil and type(instance) == "number" and type(on) == "boolean" then
        -- a layer of its own the pass-through keeps hidden: what the menu asks is kept for when it is the player's
        if not hiding then
          instances[instance] = on
        end
        on = on and not LayerHidden(which)
      end
      local r = table.pack(next_call(id, layer, instance, on, ...))
      if id == C.SET_CURSOR_LOCATOR and Unseen() then
        HideCursor()   -- the cursor moved onto a row of a list
      end
      return table.unpack(r, 1, r.n)
    end
    if id == C.SET_LAYER_VISIBLE and type(on) == "boolean" and not hiding then
      cursor_wanted = on
    end
    if id == C.SET_LAYER_VISIBLE and Unseen() then
      on = false
    end
    return next_call(id, layer, instance, on, ...)
  end
  -- a passed-through menu's own layers (`[config.direct_row.page_layers]` / `child_layers`) are hidden at each
  -- instance's setup, before the engine draws it, while LayerHidden says so: nothing of the menu shows for a frame
  -- on the way in, on its own back path or when it reopens after a match (docs/framework/modes-hub.md §62)
  --- Internal: The VRFW.paint.every setup handler of 093_direct_row_hooks.lua.
  function M.on_setup(layer, inst)
    if Pass() == nil or type(layer) ~= "number" or type(inst) ~= "number" then
      return
    end
    local which = VRFW.ids.unsigned(layer)
    if not page_layers[which] and not child_layers[which] then
      return
    end
    local instances = layer_wanted[which]
    if instances == nil then
      instances = {}
      layer_wanted[which] = instances
    end
    instances[inst] = true   -- a setup puts the layout's default back: shown
    if LayerHidden(which) then
      hiding = true
      VRFW.host.menu_command(C.SET_LAYER_VISIBLE, layer, inst, false)
      hiding = false
    end
  end
  -- a passed-through menu's own autosave (the Competition menu saves each time its list opens, on the way in and on
  -- the way back) is left out while the menu is unseen and no match was started from it: the save is owed and the
  -- next way to the title or to another slot pays it (VRFW.reset.owe_save, docs/framework/modes-hub.md §29); the
  -- save after a match, a screen of the menu's own and `defer_saves = 0` run as the game asks
  --- Internal: The SYSTEM_AUTO_SAVE hook (and the command that prepares it) of 093_direct_row_hooks.lua.
  function M.on_save(next_call, id, ...)
    if defer_saves ~= 1 or Pass() == nil or not Unseen() or pass.after_match or VRFW.param.has(PASS.forward) then
      return next_call(id, ...)
    end
    if id == C.SYSTEM_AUTO_SAVE then
      VRFW.reset.owe_save()
      log(HERE, "autosave left out", pass.destination == nil and "on the way in" or "on the way back",
        ": the save is owed until the way to the title")
    end
    return nil
  end
  -- a passed-through menu takes no input of the player while it is unseen (its rows are pressed by the request only):
  -- a key on the black screen never leaves it for the title or opens one of its rows
  --- Internal: The OnDecideFocus / OnBack / OnFunction wrap of 093_direct_row_hooks.lua (`name` = the callback's name).
  function M.on_input(original, name, ...)
    if name == "OnDecideFocus" and pressing and not decided then
      -- the row's press, run by the game: this frame lives in the menu's callback coroutine until the decide returns
      decided = true
      local r = table.pack(pcall(original, ...))
      press = nil
      if not r[1] then
        log(HERE, "the row's decide failed:", tostring(r[2]))
        return nil
      end
      log(HERE, "the row's press ended (its decide returned)")
      return table.unpack(r, 2, r.n)
    end
    if Unseen() and press == nil then
      return nil
    end
    if name == "OnBack" or (name == "OnFunction" and select(1, ...) == BACK_FUNCTION) then
      backed = true
    end
    return original(...)
  end

  -- true when this VM is the root of the running reset's root request (M.ask_root): its own menu when the VM is named,
  -- else that menu is up
  local function RootOfThisReset()
    local menu = VRFW.param.get_u32(ROOT.menu)
    if menu == nil then
      return false
    end
    local reset, now = tonumber(VRFW.param.get(ROOT.reset)), GameResets()
    if reset == nil or now == nil or now ~= reset then
      CancelRoot()
      return false
    end
    local here = HereMenu()
    if here ~= nil then
      return here == menu
    end
    return VRFW.host.menu_command(C.IS_EXIST_MENU_OBJECT, menu) == true
  end

  -- The root of a `direct` start goes back to the host on its own Back: the game reset its Back asks for (the title) is
  -- left out and the way back runs from this menu's next Step (VRFW.mode.return_to_host, a straight reset into the host).
  --- Internal: The GAME_RESET hook of 093_direct_row_hooks.lua.
  function M.on_reset(next_call, id, ...)
    if not backed or root_back ~= nil or not RootOfThisReset() then
      return next_call(id, ...)
    end
    local back = VRFW.param.get_u32(ROOT.back)
    CancelRoot()
    if back ~= nil then
      log(HERE or "the root menu", "resets to the title on its own Back: into the root menu", VRFW.ids.hex_text(back), "instead")
      root_back = coroutine.create(function()
        VRFW.reset.cover()
        VRFW.reset.straight({ menu = back, bgm_stop = true, need_carry = true, log = log })
      end)
      return nil
    end
    log(HERE or "the root menu", "resets to the title on its own Back: back to the host instead")
    root_back = coroutine.create(function()
      VRFW.mode.return_to_host()
    end)
    return nil
  end
  -- a passed-through menu is black from its first callback: nothing of it is drawn before the Step that presses its row
  --- Internal: The OnInit wrap of 093_direct_row_hooks.lua.
  function M.on_init(original, ...)
    if Pass() ~= nil then
      pass.held = true
      Cover()
      GiveScreen()
    end
    return original(...)
  end
  --- Internal: The Step wrap of 093_direct_row_hooks.lua.
  function M.on_step(original, ...)
    local r = table.pack(original(...))
    local ok, err = pcall(Step)
    if not ok then
      log("error", tostring(err))
      pending, press = nil, nil
      StopAnswering("error")
      local held = pass ~= nil and pass.held
      pass = nil
      if held then
        GiveMenuBack()   -- the menu is the player's: it is not left black
      else
        ApplyLayers()    -- its own layers as it last asked them
      end
    end
    return table.unpack(r, 1, r.n)
  end
end
