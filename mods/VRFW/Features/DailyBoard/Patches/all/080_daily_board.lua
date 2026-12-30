-- lua_patch.scope: lazy
-- VRFW.daily_board: the daily boards for the menus (docs/framework/daily-board.md): opening a board's screen, its
-- points for a card, buying an offer and giving the prizes earned. What a day holds is the script VM's answer
-- (CMND_VRFW_DAILY_BOARD_*). Defines functions only: no engine call at load time.
if VRFW.daily_board == nil then
  local Cmd = VRFW.commands
  local M = {
    SCREEN = VRFW.crc32("vrfw_daily_board_menu"),
    BOARD = "VRFW.DailyBoard.board",               -- the menu parameter: the crc32 of the board to show
    TEXT_PRIZES = "vrfw_daily_board_paid",         -- {1} = the prizes given
  }
  --- Advanced: Namespace of the daily boards in the menus.
  VRFW.daily_board = M

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("daily_board")
    logger(...)
  end

  local function name_of(item)
    return tostring(VRFW.host.command(Cmd.GET_ITEM_PARAM, item, 0) or "")
  end

  --- VRFW.daily_board.choose(board): board `board` ("<mod>.<id>") is the one the screen opens on; answers the screen's
  --- menu id, to open. Call only from OnInit, Step or another callback.
  function M.choose(board)
    VRFW.param.set_u32(M.BOARD, VRFW.crc32(board))
    return M.SCREEN
  end

  --- Internal: The day of the board M.choose set, as CMND_VRFW_DAILY_BOARD_TODAY answers it, with its `ref`; nil for none.
  function M.today()
    local ref = VRFW.param.get_u32(M.BOARD)
    local today = ref ~= nil and VRFW.host.command(Cmd.VRFW_DAILY_BOARD_TODAY, ref) or nil
    if type(today) ~= "table" then
      return nil
    end
    today.ref = ref
    return today
  end

  --- VRFW.daily_board.done(board): how many of today's missions of board `board` ("<mod>.<id>") are done. Call only from OnInit, Step or another callback.
  function M.done(board)
    local done = VRFW.host.command(Cmd.VRFW_DAILY_BOARD_DONE, board)
    return type(done) == "number" and math.floor(done) or 0
  end

  local function owed()
    local list = VRFW.host.command(Cmd.VRFW_DAILY_BOARD_OWED)
    return type(list) == "table" and list or {}
  end

  --- Internal: Gives every prize earned that the bag has room for; answers the text that names them, or nil when none
  --- was given, and true when one still waits for room. A prize with no room stays owed.
  function M.pay()
    local given, waits = {}, false
    for _, prize in ipairs(owed()) do
      if VRFW.recruit.give(prize.item, prize.count) then
        VRFW.host.command(Cmd.VRFW_DAILY_BOARD_PAID, prize.board, prize.name)
        given[#given + 1] = string.format("%s ×%d", name_of(prize.item), prize.count)
        log("prize given", prize.board, prize.name, prize.count)
      else
        waits = true
        log("no room now for the prize", prize.board, prize.name, prize.count)
      end
    end
    if #given == 0 then
      return nil, waits
    end
    local text = VRFW.host.command(Cmd.TEXT_GET, VRFW.crc32(M.TEXT_PRIZES))
    return VRFW.text_fold.fill_template(type(text) == "string" and text or "", table.concat(given, "\n")), waits
  end

  --- Internal: One menu visit (VRFW.obtained_menus): the prizes earned, and a window that names them in list `notices`.
  function M.visit(notices)
    local text = M.pay()
    if text ~= nil then
      notices[#notices + 1] = { text = text }
    end
  end

  --- Internal: Buys offer `offer` of the day `today`: pays today's price (its own, already lowered: the free-prices
  --- option does not touch it), gives the item and notes it. Answers true, or false and "short" (too few), "room" (no room
  --- for it, the price given back) or "refused".
  function M.buy(today, offer)
    local paid, why = VRFW.recruit.charge(today.currency, offer.price)
    if not paid then
      return false, why
    end
    if not VRFW.recruit.give(offer.item, 1) then
      VRFW.recruit.give(today.currency, offer.price)
      return false, "room"
    end
    VRFW.host.command(Cmd.VRFW_DAILY_BOARD_BOUGHT, today.ref, today.day, offer.slot)
    log("bought", offer.slot, "item", offer.item, "price", offer.price)
    return true
  end
end
