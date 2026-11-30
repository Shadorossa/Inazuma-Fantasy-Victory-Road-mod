-- lua_patch.scope: used
-- item_engine: the OVERFLOW MAILBOX (docs/framework/overflow.md §3): the first step of a menu of VRFW's [config.recruit] obtained_menus pays back the rewards that did not fit while there is room, and one OK window tells what was kept and what was delivered. Defines functions only: no engine call at load time.
if VRFW.overflow_mailbox == nil and VRFW.recruit ~= nil then
  local M = {
    NOTICE = VRFW.commands.VRFW_MAILBOX_NOTICE,       -- () -> rewards kept, rewards the full queue did not keep, since the last call
    PAY_BEGIN = VRFW.commands.VRFW_MAILBOX_PAY_BEGIN, -- () -> the rewards of this payout round
    PAY_NEXT = VRFW.commands.VRFW_MAILBOX_PAY_NEXT,   -- (index from 0) -> is a spirit, id, amount (0 = no room now), rarity, used
    PAY_END = VRFW.commands.VRFW_MAILBOX_PAY_END,     -- (1 when the game gave it, else 0; 1 when the game's command ran, else 0) -> how many left the queue
    ADD_ITEM = VRFW.commands.ADD_ITEM_ONLY,           -- (item, n): no window
    ADD_SPIRIT = VRFW.commands.ADD_ITEM_SPIRIT,       -- (card, n, rarity, used)
    CONFIG_GET = VRFW.commands.VRFW_CONFIG_GET,       -- (mod, path) -> the values of VRFW's [config.recruit] obtained_menus
    TEXT_GET = VRFW.commands.TEXT_GET,
    IN_STORY = VRFW.recruit.C.IN_STORY,
    TEXT_KEPT = "vrfw_mailbox_stored",
    TEXT_NOT_KEPT = "vrfw_mailbox_not_kept",
    TEXT_DELIVERED = "vrfw_mailbox_paid",             -- {n} = the rewards delivered
  }
  --- Advanced: Namespace: the rewards that did not fit, kept per save slot and paid back when there is room.
  VRFW.overflow_mailbox = M

  local script = type(VRFW.patch) == "table" and VRFW.patch.script or nil
  local stem = type(script) == "string" and script:gsub("_%d+%.%d+%.%d+[%.%d]*$", "") or nil

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("overflow_mailbox")
    logger(...)
  end

  local function text_of(id)
    local text = VRFW.host.command(M.TEXT_GET, VRFW.crc32(id))
    return type(text) == "string" and text or ""
  end

  --- Internal: Pays the waiting rewards the bag has room for; answers how many rewards were delivered. Call: in a handler.
  function M.pay()
    local waiting = VRFW.host.command(M.PAY_BEGIN)
    local delivered = 0
    for index = 0, (type(waiting) == "number" and waiting or 0) - 1 do
      local spirit, id, amount, rarity, used = VRFW.host.command(M.PAY_NEXT, index)
      if type(amount) == "number" and amount > 0 then
        local ok, answer
        if spirit == true then
          ok, answer = VRFW.host.try_command(M.ADD_SPIRIT, id, amount, rarity, used == true)
        else
          ok, answer = VRFW.host.try_command(M.ADD_ITEM, id, amount)
        end
        local given = VRFW.host.command(M.PAY_END, (ok and answer ~= false and answer ~= 0) and 1 or 0, ok and 1 or 0)
        if type(given) == "number" and given > 0 then
          delivered = delivered + 1
        end
      end
    end
    return delivered
  end

  --- Internal: One menu visit: pays, then answers the text of the OK window (nil when there is nothing to tell). Call: in a handler.
  function M.visit()
    local delivered = M.pay()
    local kept, not_kept = VRFW.host.command(M.NOTICE)
    local lines = {}
    if type(kept) == "number" and kept > 0 then
      lines[#lines + 1] = text_of(M.TEXT_KEPT)
    end
    if type(not_kept) == "number" and not_kept > 0 then
      lines[#lines + 1] = text_of(M.TEXT_NOT_KEPT)
    end
    if delivered > 0 then
      lines[#lines + 1] = (text_of(M.TEXT_DELIVERED):gsub("{n}", tostring(delivered)))
    end
    local text = table.concat(lines, "\n")
    return text ~= "" and text or nil
  end

  -- the menus of a loaded save where a grant and the autosave are safe: the same list as the obtained players
  local function pays_here()
    for _, menu in ipairs({ VRFW.host.command(M.CONFIG_GET, "VRFW", "recruit.obtained_menus") }) do
      if menu == stem then
        return true
      end
    end
    return false
  end

  local checked, notice = false, nil
  -- the notice goes on after the game's step, whose results are passed on (no table per frame)
  local function after_step(...)
    if notice ~= nil then
      local ok, err = coroutine.resume(notice)
      if not ok then
        log(stem, "the notice failed:", tostring(err))
      end
      if not ok or coroutine.status(notice) == "dead" then
        notice = nil
      end
    end
    return ...
  end
  -- frame-calls: pays out once, at the first step of the menu (checked), then steps its notice while it is shown
  VRFW.host.wrap("Step", function(game_step)
    return function(...)
      if not checked then
        checked = true
        if stem ~= nil and pays_here() and not VRFW.online_play() and VRFW.host.command(M.IN_STORY) ~= true then
          local ok, text = pcall(M.visit)
          if not ok then
            log(stem, "the payout failed:", tostring(text))
          elseif text ~= nil then
            notice = coroutine.create(function() VRFW.question.notice(text) end)
          end
        end
      end
      return after_step(game_step(...))
    end
  end, { id = "VRFW.overflow_mailbox.visit" })
end
