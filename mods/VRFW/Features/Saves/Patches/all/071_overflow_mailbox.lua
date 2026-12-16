-- lua_patch.scope: lazy
-- item_engine: the OVERFLOW MAILBOX (docs/framework/overflow.md §3): hands the rewards that did not fit over, for the game's «Obtain promotions» screen (information_top_menu_group_delivery/100_overflow_delivery.lua). Defines functions only: no engine call at load time.
if VRFW.overflow_mailbox == nil then
  local M = {
    ROW = VRFW.commands.VRFW_MAILBOX_ROW,             -- () -> the id of the mailbox's row in «Obtain promotions», the rewards waiting in it
    PAY_BEGIN = VRFW.commands.VRFW_MAILBOX_PAY_BEGIN, -- () -> the rewards of this payout round
    PAY_NEXT = VRFW.commands.VRFW_MAILBOX_PAY_NEXT,   -- (index from 0) -> is a spirit, id, amount (0 = no room now), rarity, used
    PAY_END = VRFW.commands.VRFW_MAILBOX_PAY_END,     -- (1 when the game gave it, else 0; 1 when the game's command ran, else 0) -> how many left the queue
    ADD_ITEM = VRFW.commands.ADD_ITEM_ONLY,           -- (item, n): no window
    ADD_SPIRIT = VRFW.commands.ADD_ITEM_SPIRIT,       -- (card, n, rarity, used)
  }
  --- Advanced: Namespace: the rewards that did not fit, kept per save slot until the player collects them in «Obtain promotions».
  VRFW.overflow_mailbox = M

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

  --- Internal: The id of the mailbox's row in «Obtain promotions» and how many rewards wait in it. Call: in a handler.
  function M.row()
    local id, waiting = VRFW.host.command(M.ROW)
    return id, type(waiting) == "number" and waiting or 0
  end
end
