-- lua_patch.scope: lazy
-- VRFW.item_places: the window «Where to get it» over this menu (docs/framework/shop-locks.md): find(item) asks the script
-- side for the places that give an item (CMND_VRFW_ITEM_PLACES), show() opens the window with them (the screen
-- vrfw_item_places_menu reads the same answer). Defines functions only: no engine call at load time.
if VRFW.item_places == nil then
  local M = {}
  --- Advanced: Namespace of the window of the places that give an item: find(item), show().
  VRFW.item_places = M

  local SECTION = "item_places."
  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.ItemPlaces")
    logger(...)
  end

  --- Advanced: Asks for the places that give item `item`: how many are known (0 = none, logged by the script side with
  --- the item), or nil when the script side does not answer. Call only from OnInit, Step or another callback.
  function M.find(item)
    local code = VRFW.host.command(VRFW.commands.GET_LANGUAGE_CODE)
    local answer = VRFW.host.command(VRFW.commands.VRFW_ITEM_PLACES, item, code or -1)
    if type(answer) ~= "table" or type(answer.rows) ~= "table" then
      log("find: the script side does not answer for item", item)
      return nil
    end
    return #answer.rows
  end

  --- Advanced: Opens the window with the places of the last find and waits until it closes; this menu's bottom bars are
  --- hidden meanwhile. Answers whether it appeared. Call only from a menu coroutine.
  function M.show()
    local menu = VRFW.crc32(VRFW.host.config("VRFW", SECTION .. "menu", "string"))
    if VRFW.opened_menu.shown(menu) then
      return false
    end
    VRFW.host.command(VRFW.commands.SND_PLAY_SE, VRFW.crc32(VRFW.host.config("VRFW", SECTION .. "sound_open", "string")))
    local bars = VRFW.bottom_bars.hide(VRFW.bottom_bars.guides())
    local opened = VRFW.opened_menu.open(menu, VRFW.host.config("VRFW", SECTION .. "open_wait", "number"))
    VRFW.bottom_bars.show(bars)
    log("show:", opened and "shown" or "never shown")
    return opened
  end
end
