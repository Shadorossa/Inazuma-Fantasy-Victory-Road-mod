-- lua_patch.scope: lazy
-- VRFW.how_to_get: the window «How to get it» over this menu (docs/framework/how-to-get.md): the matches, shops and
-- achievements that give an item, with pictures. open() asks the script side (CMND_VRFW_HOW_TO_GET) and shows the screen
-- vrfw_how_to_get_menu, which reads the same answer. Defines functions only: no engine call at load time.
if VRFW.how_to_get == nil then
  local M = {}
  --- VRFW.how_to_get: the window with the ways to get an item: open(item, opts), start(item, opts), is_up().
  VRFW.how_to_get = M
  --- Internal: the parameter in which the window leaves the shop the player goes to (VRFW.param.set_u32).
  M.GO = "vrfw_how_to_get_go"
  --- Internal: the parameter that tells the window whether the menu that asks can open a shop (1).
  M.MAY_GO = VRFW.crc32("vrfw_how_to_get_may_go")

  local SECTION = "how_to_get."
  -- A task of VRFW.host.once cannot ask for itself again: the window's steps take turns under two names.
  local TURNS = {"VRFW.how_to_get.1", "VRFW.how_to_get.2"}
  local logger, window = nil, nil

  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.HowToGet")
    logger(...)
  end

  local function option(name, kind)
    return VRFW.host.config("VRFW", SECTION .. name, kind)
  end

  -- Asks for the ways to get `item`; answers how many, or nil when the script side does not answer.
  local function find(item, opts)
    local picture = opts.picture or {}
    local language = VRFW.host.command(VRFW.commands.GET_LANGUAGE_CODE)
    local ways = VRFW.host.command(VRFW.commands.VRFW_HOW_TO_GET, item or 0, language or -1, opts.shop or 0, opts.key or "",
      opts.name or "", picture.atlas or "", picture.sprite or "", picture.hexagon == true, opts.player == true,
      opts.player == true and not VRFW.spirit_policy.refuses_every_spirit(0))
    if type(ways) ~= "number" then
      log("the script side does not answer for item", item)
      return nil
    end
    return ways
  end

  -- Shows the window with the last answer until it closes, then the shop the player chose there; this menu's bottom bars
  -- are hidden meanwhile. `opts.back` runs once that shop closed: the player may hold the item now.
  local function show(opts)
    local menu = VRFW.crc32(option("menu", "string"))
    if VRFW.opened_menu.shown(menu) then
      return false
    end
    VRFW.host.command(VRFW.commands.SND_PLAY_SE, VRFW.crc32(option("sound_open", "string")))
    VRFW.param.set_u32(M.GO, 0)
    VRFW.param.replace(M.MAY_GO, opts.menu ~= nil and 1 or 0)
    local bars = VRFW.bottom_bars.hide(VRFW.bottom_bars.guides())
    local opened = VRFW.opened_menu.open(menu, option("open_wait", "number"))
    local shop, went = VRFW.param.get_u32(M.GO) or 0, false
    if shop ~= 0 and opts.menu ~= nil then
      local why
      -- this menu's own Step may drive the coroutine: it keeps running under the shop
      went, why = VRFW.shop_redirect.open_over(shop, opts.menu, true)
      log("shop", VRFW.ids.hex_text(shop), went and "closed" or tostring(why))
    end
    VRFW.bottom_bars.show(bars)
    if not opened then
      log("the window did not appear")
    end
    if went and opts.back ~= nil then
      opts.back()
    end
    return opened
  end

  --- VRFW.how_to_get.open(item[, opts]): shows how to get `item` (its item id) and waits until the player closes the
  --- window; answers whether it was shown. `opts` (all optional): `shop` = the id of the shop that asks, left out of the
  --- ways; `only_known` = true shows nothing when no way is known (else the window says so); and for a thing that is no
  --- item of the bag (item 0): `key` = its key, handed to the mods' own origins, `name` = its name, `picture` = { atlas = ,
  --- sprite = , hexagon = true when it is cut to a cell of VRFW.honeycomb: it then fills the window's hexagons };
  --- `player` = true: `item` is the card of a player (his chara_param id): his name and face, and the matches against
  --- him; `menu` = the id of this menu: Accept on a shop of the Market then goes to it, over this menu; `back` = a function
  --- run after the player went to a shop from the window and came back: it reads again what he holds. Call only from a menu
  --- coroutine; elsewhere use start.
  function M.open(item, opts)
    opts = opts or {}
    local ways = find(item, opts)
    if ways == nil or (ways == 0 and opts.only_known) then
      return false
    end
    return show(opts)
  end

  local function step(turn)
    local waits, reason = VRFW.host.once(TURNS[turn], function()
      local ok, why = coroutine.resume(window)
      if not ok then
        log("the window failed:", tostring(why))
      end
      if coroutine.status(window) == "dead" then
        window = nil
      else
        step(3 - turn)
      end
    end)
    if not waits then
      log("the window cannot be shown here:", tostring(reason))
      window = nil
    end
  end

  --- VRFW.how_to_get.start(item[, opts]): open() from any callback of a menu (OnEnter ...): the window goes on by itself
  --- and nothing stays running once it closes. Answers false when nothing is shown (only_known).
  function M.start(item, opts)
    opts = opts or {}
    if window ~= nil then
      return true
    end
    local ways = find(item, opts)
    if ways == nil or (ways == 0 and opts.only_known) then
      return false
    end
    window = coroutine.create(function() show(opts) end)
    step(1)
    return M.is_up()
  end

  --- VRFW.how_to_get.is_up(): true while a window asked with start is open or opening.
  function M.is_up()
    return window ~= nil
  end
end
