-- The general window's side of the miximax pair panel (CharacterReforged's pair confirmation, ported): while the bank
-- asks about a pair (VRFW.bank_pick spec.confirm, or a bank notice that shows a pair through VRFW.bank_pick.show_pair,
-- with panel VictoryRoadDeluxe.pair_panel_link.PANEL), the game's card window (type 190 / 191) opens the panel's own
-- display-only screen victoryroaddeluxe_pair_panel_menu (Menus/pair_panel.toml, drawn by
-- Menus/victoryroaddeluxe_pair_panel_menu.lua) instead of showing its single card, and closes it with itself. Any other
-- window opens nothing: the window carries none of the panel's layers (a layer of the window is created, with its
-- animation, at every window opening; the panel's 75 filled the anim registry, player crash 2026-12-06).
-- The window (band, text, buttons) is held hidden from its open on until the panel has drawn, so it is first seen
-- whole; the panel learns where the window stands (its centre measured from the game's card, its draw priority) through
-- the menu events of the link. Everything runs on the window's own callbacks and the panel's events, nothing per frame.
-- Definitions only at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.pair_panel == nil and VRFW.host.stem() ~= nil then
  local M = {}
  VictoryRoadDeluxe.pair_panel = M
  local LINK = VictoryRoadDeluxe.pair_panel_link
  M.ID = "VictoryRoadDeluxe.pair_panel"
  M.OWNER = "VictoryRoadDeluxe.pair_panel@general_window"
  M.MENU = VRFW.crc32(VRFW.host.stem())
  M.WINDOW = VRFW.name_ids.general_win             -- general_win (the window layer of type 191)
  M.C = {
    VIS = VRFW.commands.SET_LAYER_VISIBLE, PRIO = VRFW.commands.SET_DRAW_PRIORITY, TEXT_PRIO = VRFW.commands.SET_MENU_TEXT_PRIORITY,
    GET_PRIO = VRFW.commands.GET_DRAW_PRIORITY, GPOS = VRFW.commands.LAYER_GLOBAL_POSITION,
    OPEN_MENU = VRFW.commands.OPEN_MENU_OBJECT, CLOSE_MENU = VRFW.commands.CLOSE_MENU_OBJECT, MENU_EXISTS = VRFW.commands.IS_EXIST_MENU_OBJECT,
  }
  -- OPEN_MENU / CLOSE_MENU are game commands (VRFW.host.command, funcLuaCommand), not menu commands: sent with
  -- VRFW.host.menu_command they did nothing, the panel screen never opened and the pair question showed as a plain
  -- yes / no window (owner 2026-12-06, «¿Miximax con …? Aprende …» without the pair). MENU_EXISTS is a menu command.
  -- the question's buttons and cursor (placed by VRFW: [config.window_buttons]; their text node VRFW.window_buttons.TEXT_NODE):
  -- a yes / no question's two on general_win_yn_btn, an OK notice's one on general_win_one_btn
  M.YN = {LAYERS = {VRFW.name_ids.general_win_yn_btn, VRFW.name_ids.general_win_one_btn},
    CURSOR = VRFW.name_ids.general_win_btn_cursor}
  -- Window centre measured from the game's card attach (screen pixels, y down).
  M.RETAIL_CARD = VRFW.name_ids.team00_01_chara_card_for_soccer       -- team00_01_chara_card_for_soccer (general_window's own card)
  M.CARD_ABOVE_CENTRE = 101
  M.DESIGN_CENTRE = {960, 540}
  M.ANCHOR_BOX = {400, 200, 1520, 900}   -- a plausible window centre lies within x / y min..max

  local log = VRFW.logger.new("VictoryRoadDeluxe pair panel")

  local function cmd(...)
    return VRFW.host.menu_command(...)
  end

  -- The instance's screen position (y down), nil when unread.
  local function screen_pos(L, i)
    local x, y = cmd(M.C.GPOS, L, i)
    if type(x) ~= "number" or type(y) ~= "number" then
      return nil
    end
    return x, -y
  end

  -- True while the question shows a button of its own (a yes / no or OK window): VRFW places it under the text
  -- (general_window/125_window_buttons.lua, VRFW.window_buttons.placed).
  local function has_buttons()
    for _, layer in ipairs(M.YN.LAYERS) do
      if VRFW.host.layers.open(layer, 0) == true then
        return true
      end
    end
    return false
  end

  -- The window's draw priority the panel draws over (at least LINK.WINDOW_PRIO), read once.
  function M.follow_window()
    if M.window_prio ~= nil then
      return
    end
    local prio = cmd(M.C.GET_PRIO, M.WINDOW, 0)
    if type(prio) ~= "number" then
      return
    end
    M.window_prio = math.max(prio, LINK.WINDOW_PRIO)
  end

  -- The question's buttons and their cursor drawn over the panel.
  function M.buttons()
    local B, btn = M.YN, (M.window_prio or LINK.WINDOW_PRIO) + LINK.OVER_WINDOW.BTN
    for _, layer in ipairs(B.LAYERS) do
      for i = 0, 1 do
        if VRFW.host.layers.open(layer, i) == true then
          cmd(M.C.PRIO, layer, i, btn, true)
          cmd(M.C.TEXT_PRIO, layer, i, VRFW.window_buttons.TEXT_NODE, btn + 1)
        end
      end
    end
    if VRFW.host.layers.open(B.CURSOR, 0) == true then
      cmd(M.C.PRIO, B.CURSOR, 0, btn + 2, true)
    end
  end

  -- The window centre, measured once from the game's own card (kept hidden: the panel replaces it).
  function M.measure_anchor()
    local open = VRFW.host.layers.open(M.RETAIL_CARD, 0) == true
    if open then
      cmd(M.C.VIS, M.RETAIL_CARD, 0, false)
    end
    if M.anchor ~= nil or not open then
      return
    end
    local x, y = screen_pos(M.RETAIL_CARD, 0)
    if x == nil then
      return
    end
    y = y + M.CARD_ABOVE_CENTRE
    local box = M.ANCHOR_BOX
    if x < box[1] or x > box[3] or y < box[2] or y > box[4] then
      log("anchor not plausible", math.floor(x + 0.5), math.floor(y + 0.5))
      return
    end
    M.anchor = {x, y}
    M.dx, M.dy = x - M.DESIGN_CENTRE[1], y - M.DESIGN_CENTRE[2]
    log("window centre", math.floor(x + 0.5), math.floor(y + 0.5))
  end

  function M.reset()
    M.pair, M.shown, M.standing = false, false, false
    M.anchor, M.dx, M.dy = nil, 0, 0
    M.window_prio = nil
    M.window_up, M.held = false, {}
    M.sent = nil
  end
  M.reset()

  -- Hides instance i of the window's layer L until the window is revealed (the window is always shown then).
  local function hold(L, i)
    M.held[L .. ":" .. i] = true
    cmd(M.C.VIS, L, i, false)
  end

  -- The window shown whole: its held layers back, its buttons shown.
  local function reveal(why)
    if M.shown then
      return
    end
    M.shown = true
    for key, visible in pairs(M.held) do
      if visible then
        local L, i = key:match("^(%d+):(%d+)$")
        cmd(M.C.VIS, tonumber(L), tonumber(i), true)
      end
    end
    M.held = {}
    VRFW.window_buttons.keep(false)
    VRFW.window_buttons.show()
    log("window shown", why)
  end

  -- Tells the panel where the window stands, once the window stands and whenever that changes.
  local function send_place()
    if not M.standing then
      return
    end
    local key = M.dx .. ":" .. M.dy .. ":" .. tostring(M.window_prio)
    if M.sent == key then
      return
    end
    M.sent = key
    VRFW.menu_event.emit(LINK.PLACE, M.dx, M.dy, M.window_prio or LINK.WINDOW_PRIO)
  end

  -- The window stands once its band is up and its buttons stand under the text: the panel is told where; with no
  -- panel screen at all (it failed to open) the window shows alone.
  local function stand()
    if M.standing or not M.window_up or not (VRFW.window_buttons.placed or not has_buttons()) then
      return
    end
    M.standing = true
    M.follow_window()
    if cmd(M.C.MENU_EXISTS, LINK.SCREEN) ~= true then
      log("panel screen not open: the window alone")
      reveal("without the panel")
      return
    end
    send_place()
  end

  local function closed()
    if not M.pair then
      return
    end
    VRFW.menu_event.emit(LINK.HIDE)
    if cmd(M.C.MENU_EXISTS, LINK.SCREEN) == true then
      VRFW.host.command(M.C.CLOSE_MENU, LINK.SCREEN)
    end
    log("panel closed with the window")
    M.reset()
  end

  -- The type 190 / 191 setup: the panel's screen opens instead of the game's single card when the bank asks about a pair.
  VRFW.host.wrap_once("setupChangeAvatarRarity", M.ID, function(prev, ...)
    M.reset()
    if VRFW.bank_pick.confirmation(LINK.PANEL) ~= nil then
      M.pair = true
      VRFW.menu_event.on(LINK.READY, M.MENU, M.OWNER .. ":ready", function()
        if M.pair then
          M.sent = nil                                 -- a panel that listens now hears where the window stands
          send_place()
        end
      end)
      VRFW.menu_event.on(LINK.DRAWN, M.MENU, M.OWNER .. ":drawn", function()
        if M.pair then
          pcall(M.buttons)
          reveal("with the panel")
        end
      end)
      VRFW.window_buttons.keep(true)                 -- shown with the window, whole (reveal)
      VRFW.host.command(M.C.OPEN_MENU, LINK.SCREEN)
      log("panel screen opening")
    end
    return prev(...)
  end)

  VRFW.host.wrap_once("OnOpenLayer", M.ID, function(prev, layer, instance, ...)
    local r = table.pack(prev(layer, instance, ...))
    if M.pair then
      if layer == M.RETAIL_CARD then
        cmd(M.C.VIS, M.RETAIL_CARD, 0, false)        -- the panel replaces the game's own card
      elseif layer == M.WINDOW and not M.shown then
        hold(layer, instance or 0)
      end
    end
    return table.unpack(r, 1, r.n)
  end)

  -- The game's card has its place once its open animation ends (the window centre is measured from it, the card
  -- hidden); the band is up when the window's open animation ends; the buttons stand when theirs ends.
  VRFW.host.wrap_once("OnOpenEndLayer", M.ID, function(prev, layer, ...)
    local r = table.pack(prev(layer, ...))
    if not M.pair then
      return table.unpack(r, 1, r.n)
    end
    if layer == M.RETAIL_CARD then
      pcall(M.measure_anchor)
      send_place()
    elseif layer == M.WINDOW and not M.window_up then
      M.window_up = true
      if not M.shown then
        hold(M.WINDOW, 0)                            -- its open animation may have shown it again
      end
      pcall(M.measure_anchor)
    elseif layer == M.YN.LAYERS[1] or layer == M.YN.LAYERS[2] then
      local ok, err = pcall(M.buttons)
      if not ok then
        log("buttons failed", tostring(err))
      end
    end
    stand()
    return table.unpack(r, 1, r.n)
  end)

  VRFW.host.wrap_once("CloseBasaraShopLayer", M.ID, function(prev, ...)
    closed()
    return prev(...)
  end)

  -- a window torn down without its close (a reset) takes the panel with it
  VRFW.host.wrap_once("FinalizeMenu", M.ID, function(prev, ...)
    closed()
    return prev(...)
  end, {create = true})
end
