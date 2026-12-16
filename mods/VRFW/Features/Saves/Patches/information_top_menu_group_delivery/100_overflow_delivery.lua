-- item_engine: the overflow mailbox's row in the game's «Obtain promotions» list (docs/framework/overflow.md §3). The framework
-- adds the row and its contents; here it gets its title, and collecting it hands the waiting rewards over.
local MAILBOX = VRFW.overflow_mailbox
local OWNER = "VRFW.overflow_delivery"
-- the retail script's own ids, which have no CMND_ name
local D = {
  INFO = 1132142761,            -- menu (what, delivery) -> known, value: INFO_NAME, INFO_RECEIVED, INFO_NEW
  INFO_NAME = 0,
  INFO_RECEIVED = 2,
  INFO_NEW = 3,
  CAN_RECEIVE = 3610199333,     -- (delivery) -> it can be received now
  RECEIVE = 4265710005,         -- (delivery) -> received, result
  RESULT_HANDLED = -1,          -- no result of the game's: the script shows no window of its own and refreshes the list
  RECEIVE_ALL = 2981778018,     -- OnFunction: the «receive all» key
  SEND_EVENT = 2253672176,      -- menu (event, argument, layer)
  REFRESH_LIST = 4030086366,    -- event: build the list again
  LIST_LAYER = 4123786826,
  SHOW_WINDOW = 3281387746,     -- (0, GENERAL_WINDOW_ID): shows the reserved general window
  GENERAL_WINDOW_ID = 515167937,
  TEXT_NO_ROOM = 4001087057,    -- the game's «no room» text of this screen
  TEXT_TITLE = "vrfw_mailbox_title",
  TEXT_DELIVERED = "vrfw_mailbox_paid", -- {1} = the rewards delivered
}

local function is_row(delivery)
  local id = MAILBOX.row()
  return type(delivery) == "number" and type(id) == "number" and delivery % 4294967296 == id
end

local function some_wait()
  local _, waiting = MAILBOX.row()
  return waiting > 0
end

-- Hands over what fits; one window tells how many arrived and whether some stay.
local function collect()
  local delivered = MAILBOX.pay()
  local lines = {}
  if delivered > 0 then
    lines[#lines + 1] = VRFW.text_fold.fill_template(VRFW.host.text(D.TEXT_DELIVERED), delivered)
  end
  if some_wait() then
    lines[#lines + 1] = VRFW.host.text(D.TEXT_NO_ROOM)
  end
  return table.concat(lines, "\n")
end

local function show(text)
  if text ~= "" then
    GENERAL_WINDOW.ReserveGeneralWindow("", "", "", text, 0)
    VRFW.host.command(D.SHOW_WINDOW, 0, D.GENERAL_WINDOW_ID)
  end
end

VRFW.host.hook_command(D.INFO, function(nxt, id, what, delivery, ...)
  if not is_row(delivery) then
    return nxt(id, what, delivery, ...)
  end
  if what == D.INFO_NAME then
    return true, VRFW.host.text(D.TEXT_TITLE)
  end
  return what == D.INFO_RECEIVED or what == D.INFO_NEW, false
end, OWNER, { menu = true })

VRFW.host.hook_command(D.CAN_RECEIVE, function(nxt, id, delivery, ...)
  if is_row(delivery) then
    return some_wait()
  end
  return nxt(id, delivery, ...)
end, OWNER)

VRFW.host.hook_command(D.RECEIVE, function(nxt, id, delivery, ...)
  if not is_row(delivery) then
    return nxt(id, delivery, ...)
  end
  show(collect())
  return false, D.RESULT_HANDLED
end, OWNER)

VRFW.host.wrap("UpdateDelivery", function(game_update)
  return function(instance, delivery, name)
    return game_update(instance, delivery, is_row(delivery) and VRFW.host.text(D.TEXT_TITLE) or name)
  end
end, { id = OWNER .. ".title" })

-- «Receive all» is on while a delivery of the game or the mailbox's row waits.
local game_waits = false
VRFW.host.wrap("SetIsEnableGetAllItem", function(game_set)
  return function(on)
    game_waits = on == true
    return game_set(game_waits or some_wait())
  end
end, { id = OWNER .. ".receive_all_on" })

VRFW.host.wrap("OnFunction", function(game_function)
  return function(key, ...)
    if key ~= D.RECEIVE_ALL or not some_wait() then
      return game_function(key, ...)
    end
    local text = collect()
    if game_waits then
      return game_function(key, ...) -- the game's result screen follows
    end
    show(text)
    VRFW.host.menu_command(D.SEND_EVENT, D.REFRESH_LIST, 0, D.LIST_LAYER)
  end
end, { id = OWNER .. ".receive_all" })
