-- lua_patch.scope: lazy

-- Used by the team menu's «Banco oculto» row (soccer_team_dock_menu/145_card_box_row.lua); any menu may open it.
-- VRFW.card_box_menu: opens the hidden card box screen vrfw_card_box_menu (docs/framework/card-box.md §4,
-- Features/MenuEngine/Menus/card_box) over this menu and waits until it closes. Only commands of Features/CharacterBank/Scripts/card_box.lua; no rule or number
-- lives here. Defines functions only: no engine call at load time.
if VRFW.card_box_menu == nil then
  local Cmd = VRFW.commands
  local M = {}
  --- Advanced: Namespace of the hidden card box screen: active(), count(), hides_when_empty(), layout() and open() (open runs inside the caller's coroutine).
  VRFW.card_box_menu = M

  local EMPTY = "vrfw_card_box_empty"
  local FAILED = "vrfw_card_box_failed"
  -- The hidden bank's header: the team menu row's own name.
  local TITLE = "vrfw_card_box_row"

  -- The logger is made at the first line logged: the library load only defines (library_guard G20).
  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW card box")
    logger(...)
  end

  local function shown(menu)
    return VRFW.host.menu_command(Cmd.IS_EXIST_MENU_OBJECT, menu) == true
      or VRFW.host.command(Cmd.IS_OPENING_MENU_OBJECT, menu) == true
  end

  --- Advanced: True while a slot the box works on is loaded (a player slot, not the locked or a reserved one). Call: in a handler.
  function M.active()
    return VRFW.host.command(Cmd.VRFW_CARD_BOX_ACTIVE) == true
  end

  --- Advanced: How many cards the loaded slot's box holds. Call: in a handler.
  function M.count()
    local n = VRFW.host.command(Cmd.VRFW_CARD_BOX_COUNT)
    return type(n) == "number" and n or 0
  end

  --- Advanced: True while an active mod asks the team menu row to be left out while the box is empty ([config.card_box] hide_when_empty). Call: in a handler.
  function M.hides_when_empty()
    return VRFW.host.command(Cmd.VRFW_CARD_BOX_HIDE_WHEN_EMPTY) == true
  end

  --- Advanced: The box screen's layout ([config.card_box.menu] of VRFW's options.toml, with dock_row_after); nil when it is missing. Call: in a handler.
  function M.layout()
    local layout = VRFW.host.command(Cmd.VRFW_CARD_BOX_LAYOUT)
    return type(layout) == "table" and layout or nil
  end

  local function text_of(key, n)
    local text = VRFW.host.command(Cmd.TEXT_GET, VRFW.crc32(key))
    text = type(text) == "string" and text or key
    return VRFW.text_fold.fill_template(text, n or 0)
  end

  --- Advanced: Opens the game's own bank in hidden bank mode and waits until it closes: the box's cards are live cards of the bank while it is open (never in a save), its header is the row's name «Banco oculto» (docs/framework/card-box.md §4b). Answers true when the bank was shown. Call only from the team dock's coroutine: it opens the bank with the dock's own OpenCharaBank.
  function M.open_bank()
    local open_bank = rawget(_ENV, "OpenCharaBank")
    if not VRFW.host.in_coroutine() or type(open_bank) ~= "function" then
      log("open_bank: not in the team dock's coroutine")
      return false
    end
    if M.count() == 0 then
      VRFW.question.notice(text_of(EMPTY))
      return false
    end
    local shown, waiting, why = VRFW.host.command(Cmd.VRFW_CARD_BOX_BANK_OPEN)
    shown, waiting = tonumber(shown) or 0, tonumber(waiting) or 0
    if shown == 0 then
      log("open_bank: no card shown:", tostring(why), "waiting", waiting)
      VRFW.question.notice(text_of(FAILED))
      return false
    end
    -- the bank's own header swap, with the hidden bank's name instead of «Banco»
    local named = false
    local function name_first_header(swap)
      return function(id, ...)
        if not named then
          named = true
          id = VRFW.crc32(TITLE)
        end
        return swap(id, ...)
      end
    end
    local ok, err = pcall(VRFW.host.with_function, "SwapHeaderText", name_first_header, open_bank)
    local removed = VRFW.host.command(Cmd.VRFW_CARD_BOX_BANK_CLOSE)
    log("open_bank:", shown, "listed,", waiting, "waiting past the reserved handles,", tostring(removed), "no longer listed", ok and "" or ("; the bank failed: " .. tostring(err)))
    return ok
  end

  --- Advanced: Opens the hidden bank (in the team dock: the game's own bank in hidden bank mode, M.open_bank; elsewhere the box screen) and waits until it closes; answers true when it was shown (an empty box shows its notice instead). `spec` (optional, box screen only): params = {{key, value}, ...} menu parameters set before the open, as the game sets them; up = fn() run once the screen is up. Call only from a menu coroutine (OnInit, Step or another callback).
  function M.open(spec)
    spec = type(spec) == "table" and spec or {}
    if not VRFW.host.in_coroutine() then
      log("open: not in a coroutine")
      return false
    end
    if type(rawget(_ENV, "OpenCharaBank")) == "function" then
      return M.open_bank()
    end
    if M.count() == 0 then
      VRFW.question.notice(text_of(EMPTY))
      return false
    end
    local layout = M.layout()
    if layout == nil or type(layout.menu) ~= "string" then
      log("open: [config.card_box.menu] is missing")
      return false
    end
    local menu = VRFW.crc32(layout.menu)
    if shown(menu) then
      log("open: the box screen is already up")
      return false
    end
    for _, param in ipairs(spec.params or {}) do
      VRFW.host.command(Cmd.PARAM_DELETE, param[1])
      VRFW.host.command(Cmd.PARAM_SET, param[1], 0, param[2], 1)
    end
    VRFW.host.command(Cmd.OPEN_MENU_OBJECT, menu)
    local waited = 0
    while not shown(menu) and waited < (tonumber(layout.open_wait) or 0) do
      waited = waited + 1
      coroutine.yield()
    end
    local opened = shown(menu)
    if opened and type(spec.up) == "function" then
      local ok, why = pcall(spec.up)
      if not ok then
        log("open: the up callback failed:", tostring(why))
      end
    end
    while shown(menu) do
      coroutine.yield()
    end
    log("open", opened and "shown" or "never shown")
    return opened
  end
end
