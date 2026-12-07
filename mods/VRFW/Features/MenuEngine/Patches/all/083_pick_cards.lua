-- lua_patch.scope: lazy
-- VRFW pick cards, game Lua side (every menu VM; script side scripts\pick_cards.lua; docs/framework/pick-cards.md).
if VRFW.pick_cards == nil then
  local K = {
    MENU = VRFW.name_ids.vrfw_pick_cards_menu,
    KEY_PICK = 3913043416,
    CARDS = VRFW.commands.VRFW_PICK_CARDS,           -- CMND_VRFW_PICK_CARDS (0) -> the set's header
    BEGIN = VRFW.commands.VRFW_PICK_CARDS_BEGIN,
    ADD = VRFW.commands.VRFW_PICK_CARDS_ADD,
    OPEN_MENU = VRFW.commands.OPEN_MENU_OBJECT,       -- CMND_OPEN_MENU_OBJECT
    IS_MENU = VRFW.commands.IS_EXIST_MENU_OBJECT,        -- CMND_IS_EXIST_MENU_OBJECT (funcLuaMenuCommand)
    START_WAIT = 60,             -- frames the screen may take to appear
  }
  --- Advanced: State of the card picker helpers.
  VRFW.pick_cards = K

  --- Advanced: Logs through the pick-cards tag.
  function K.log(...)
    if PRINT ~= nil then pcall(PRINT, "VRFW.pick_cards", ...) end
  end

  local function up()
    local r = VRFW.host.menu_command(K.IS_MENU, K.MENU)
    return r == true
  end

  local function take()
    local v = VRFW.param.take(K.KEY_PICK)
    if v == nil then
      return 0
    end
    v = math.floor(tonumber(v) or 0)
    if v >= 2147483648 then
      v = v - 4294967296
    end
    return math.max(v, 0)
  end

  --- Advanced: Sets the cards from game Lua (the spec of the script side's PickCards.Set); answers true when a card was set.
  function K.set(spec)
    local begun = VRFW.host.command(K.BEGIN, spec.title or "", spec.subtitle or "", spec.skip == true, spec.skip_text or "",
      spec.focus or 1)
    if begun ~= true then
      K.log("set: the script side does not answer")
      return false
    end
    local any = false
    for _, c in ipairs(spec.cards or {}) do
      local added = VRFW.host.command(K.ADD, c.kind or "text", c.title or "", c.subtitle or "", c.desc or "",
        c.badge or "", c.icon_atlas or "", c.icon_sprite or "", c.disabled == true, c.rarity or 0, c.card or 0)
      any = any or added == true
    end
    return any
  end

  --- Advanced: Opens the card picker in a coroutine; answers the pick, nil on a cancel.
  function K.show(opts)
    opts = opts or {}
    if not VRFW.host.in_coroutine() then
      K.log("show: not in a coroutine")
      return nil
    end
    local head = VRFW.host.command(K.CARDS, 0)
    if type(head) ~= "table" or (tonumber(head.count) or 0) <= 0 then
      K.log("show: no cards set")
      return nil
    end
    VRFW.param.clear(K.KEY_PICK)
    local hidden = VRFW.pose_row ~= nil and VRFW.pose_row.hide_layers(opts.hide) or {}
    VRFW.host.command(K.OPEN_MENU, K.MENU)
    local t = 0
    while not up() and t < K.START_WAIT do
      t = t + 1
      coroutine.yield()
    end
    local opened = up()
    while up() do
      coroutine.yield()
    end
    if VRFW.pose_row ~= nil then VRFW.pose_row.show_layers(hidden) end
    local pick = take()
    K.log("show", opened and "shown" or "never shown", "cards", tostring(head.count), "pick", pick)
    if not opened then return nil end
    return pick
  end
end
