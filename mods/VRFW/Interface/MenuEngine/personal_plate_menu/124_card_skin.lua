-- The card skin key of the player plate (Interface/Menus/Inputs/card_skin.toml): on the shown owned player it opens the skin
-- panel of VRFW.card_skin_menu (docs/framework/card-skins.md). Nothing is hooked when no mod declares a skin.
if VRFW.host ~= nil then
  local K = {
    CHECK_INPUT = VRFW.commands.CHECK_INPUT_CMD,
    INPUT = VRFW.crc32(VRFW.card_skin_menu.OPEN_COMMAND),
    CTRLS = {VRFW.crc32("MENU_CTRL"), VRFW.crc32("MENU_CTRL_WITH_ANALOG_MOVE_FOCUS"), VRFW.crc32("MENU_CTRL_SEPARATE_CROSS_KEY")},
    DECLARED = VRFW.commands.VRFW_CARD_SKIN_DECLARED,
    SHOWN = {"GetPersonalPlateSelectCharaStHdlAuto", "GetPersonalPlateSelectCharaStHdl"},
    PLATE = VRFW.crc32("personal_plate_menu"),   -- its input is off while the panel shows (no player switch under it)
  }
  local st = {declared = nil, was = false, co = nil}
  -- The logger is made at the first line logged, not at the chunk's load.
  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW card skins")
    logger(...)
  end

  -- The handle of the player the plate shows; nil when none.
  local function shown()
    for _, name in ipairs(K.SHOWN) do
      local fn = rawget(_ENV, name)
      if type(fn) == "function" then
        local ok, handle = pcall(fn)
        if ok and type(handle) == "number" and handle ~= 0 then return handle end
      end
    end
    return nil
  end

  local function pressed()
    for _, ctrl in ipairs(K.CTRLS) do
      if VRFW.host.command(K.CHECK_INPUT, ctrl, K.INPUT) == true then return true end
    end
    return false
  end

  local function step()
    if st.declared == nil then
      st.declared = VRFW.host.command(K.DECLARED) == true
    end
    if not st.declared then return end
    -- the panel opens only out of online play (checked at the press below), so its steps need no online check
    if st.co ~= nil then
      local ok, err = coroutine.resume(st.co)
      if not ok then log("the skin panel failed: " .. tostring(err)) end
      if not ok or coroutine.status(st.co) == "dead" then st.co = nil end
      return
    end
    -- the key first: idle frames read only the input, online play is asked at a press
    local down = pressed()
    local edge = down and not st.was
    st.was = down
    if not edge or VRFW.online_play() then return end
    -- A screen over the plate that shows another card (VRFW.card_skin_menu.show_card) owns the key: its card, or nothing
    -- while it offers none (a menu over it, such as a move picker, reads that key itself). Only the plate's input is
    -- turned off (no player switch under the panel); the screen over the plate keeps its input, as the panel's input
    -- priority is above it.
    local over, card = VRFW.card_skin_menu.shown_card()
    local handle = over ~= nil and card or shown()
    if handle == nil or handle == 0 then return end
    log("open for", over ~= nil and "the screen over the plate" or "the plate", handle)
    st.co = coroutine.create(function() VRFW.menu_input.while_off(K.PLATE, VRFW.card_skin_menu.open, handle) end)
  end

  -- frame-calls: polls the skin key each frame: no engine input event yet (native input event follow-up); the
  -- rest runs at a press or while the panel opens
  VRFW.host.wrap("PostStep", function(post)
    return function(...)
      local r = table.pack(post(...))
      local ok, err = pcall(step)
      if not ok then log("step failed: " .. tostring(err)) end
      return table.unpack(r, 1, r.n)
    end
  end, {id = "VRFW.card_skin.PostStep"})
end
