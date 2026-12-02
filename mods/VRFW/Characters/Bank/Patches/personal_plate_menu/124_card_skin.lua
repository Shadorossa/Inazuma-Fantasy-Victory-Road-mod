-- The card skin key (Interface/Menus/Inputs/card_skin.toml), polled under the player plate: it opens the skin panel of
-- VRFW.card_skin_menu (docs/framework/card-skins.md) only for the card of a screen over the plate that owns the key
-- (VRFW.card_skin_menu.show_card: VictoryRoadDeluxe's skill board). The plate's own player opens nothing (owner
-- 2026-12-02: never from the team dock). Nothing is hooked when no mod declares a skin.
if VRFW.host ~= nil then
  local K = {
    CHECK_INPUT = VRFW.commands.CHECK_INPUT_CMD,
    INPUT = VRFW.crc32(VRFW.card_skin_menu.OPEN_COMMAND),
    CTRLS = {VRFW.crc32("MENU_CTRL"), VRFW.crc32("MENU_CTRL_WITH_ANALOG_MOVE_FOCUS"), VRFW.crc32("MENU_CTRL_SEPARATE_CROSS_KEY")},
    DECLARED = VRFW.commands.VRFW_CARD_SKIN_DECLARED,
    PLATE = VRFW.crc32("personal_plate_menu"),   -- its input is off while the panel shows (no player switch under it)
  }
  local st = {declared = nil, was = false, co = nil}
  -- The logger is made at the first line logged, not at the chunk's load.
  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW card skins")
    logger(...)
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
    -- Only a screen over the plate that shows a card (VRFW.card_skin_menu.show_card) owns the key: its card, or nothing
    -- while it offers none (a menu over it, such as a move picker, reads that key itself). No owner (the team dock, the
    -- plate alone): the key opens nothing. Only the plate's input is turned off (no player switch under the panel); the
    -- screen over the plate keeps its input, as the panel's input priority is above it.
    local over, handle = VRFW.card_skin_menu.shown_card()
    if over == nil or handle == 0 then return end
    log("open for the screen over the plate", handle)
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
