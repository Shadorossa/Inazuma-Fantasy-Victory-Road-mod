-- lua_patch.scope: used
-- item_engine: the SHOP BANK GUARD's window (docs/framework/overflow.md §4): when VRFW refused the purchase of a player because the bank is full, the menu shows one OK window. Defines functions only: no engine call at load time.
if VRFW.shop_bank_full == nil then
  local S = {
    REFUSED = VRFW.commands.VRFW_SHOP_BANK_FULL, -- () -> the purchases refused since the last call
    TEXT_GET = VRFW.commands.TEXT_GET,
    TEXT = "vrfw_bank_full_purchase",
    POLL_STEPS = 10,                             -- the steps between two questions to the guard
    OWNER = "VRFW.shop_bank_full",
  }
  --- Advanced: Namespace: the window of a player purchase refused on a full bank.
  VRFW.shop_bank_full = S

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("shop_bank_full")
    logger(...)
  end

  --- Internal: The text of the window when a purchase was refused since the last call, else nil. Call: in a handler.
  function S.refused_text()
    local refused = VRFW.host.command(S.REFUSED)
    if type(refused) ~= "number" or refused <= 0 then
      return nil
    end
    local text = VRFW.host.command(S.TEXT_GET, VRFW.crc32(S.TEXT))
    return type(text) == "string" and text ~= "" and text or nil
  end

  local waited, notice = 0, nil
  -- Runs one step of the notice or of the wait, then passes the game's answers on (no table per frame).
  local function after_step(...)
    if notice ~= nil then
      local ok, err = coroutine.resume(notice)
      if not ok then
        log("the notice failed:", tostring(err))
      end
      if not ok or coroutine.status(notice) == "dead" then
        notice = nil
      end
    else
      waited = waited + 1
      if waited >= S.POLL_STEPS then
        waited = 0
        local ok, text = pcall(S.refused_text)
        if ok and text ~= nil then
          notice = coroutine.create(function() VRFW.question.notice(text) end)
        elseif not ok then
          log("the question to the guard failed:", tostring(text))
        end
      end
    end
    return ...
  end
  VRFW.host.wrap("Step", function(game_step)
    return function(...)
      return after_step(game_step(...))
    end
  end, { id = S.OWNER .. ".notice" })
end
