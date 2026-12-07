-- BasicQOL player plate page keys (Features/MenuPolish/page_keys.toml): the Q / E glyphs drawn beside the page dots of the player
-- plate, copied from the status base's own key glyphs.
BasicQOL = BasicQOL or {}
if BasicQOL.page_keys == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local K = {
    LAYER = crc32("basicqol_page_keys"),
    TRACES = { [0] = crc32("basicqol_page_keys0"), crc32("basicqol_page_keys1") },
    TEXTS = { [0] = "_text_btn_l01", "_text_btn_r01" },
    -- The layout place of each glyph in the status base (x of the left and the right one, y of both).
    AT_X = { [0] = 1039, 1811 },
    AT_Y = 496,
    -- The left glyph's left edge sits this far left of the first dot, the right one this far right of the last.
    GAP_LEFT = 40,
    GAP_RIGHT = 40,
    -- The glyphs sit this much higher than the dots.
    RAISE = 8,
    drawn = nil,
  }
  BasicQOL.page_keys = K
  -- The plate opens and closes the two copies (their layer group, default flags); each is hidden at its setup until it
  -- is placed (VRFW.paint.hidden; a copy opened by hand held the closing plate for ever).
  VRFW.paint.hidden({ K.LAYER })

  local function hide()
    for k = 0, 1 do
      if VRFW.host.menu_command(C.IS_OPEN_LAYER, K.LAYER, k) == true then
        VRFW.host.menu_command(C.SET_LAYER_VISIBLE, K.LAYER, k, false)
      end
    end
  end

  -- Places the two glyphs beside the dot row once both copies are ready, and again when the row moves.
  local function frame()
    local P = VRFW.player_pages
    if P == nil or P.row == nil then
      return
    end
    local row = P.dot_row()
    if row == nil or row.keys == false then
      if K.drawn ~= "" then
        K.drawn = ""
        hide()
      end
      return
    end
    local all = true
    for k = 0, 1 do
      local ready, fresh = P.status_copy(K.LAYER, k, K.TRACES[k], { [K.TEXTS[k]] = true })
      if not ready then
        all = false
      elseif fresh then
        K.drawn = nil
      end
    end
    if not all then
      return
    end
    local state = row.count .. ":" .. row.x0 .. ":" .. row.y
    if state == K.drawn then
      return
    end
    K.drawn = state
    local x = { [0] = row.x0 - K.GAP_LEFT, row.x0 + (row.count - 1) * row.pitch + K.GAP_RIGHT }
    local y = row.y - K.RAISE
    for k = 0, 1 do
      -- A copy's part lands at its layout place plus the layer position plus the status base's _pos_base01 (x right, y up).
      VRFW.host.menu_command(C.SET_LAYER_LOCAL_POS, K.LAYER, x[k] - K.AT_X[k] - P.row.BASE_X, P.row.BASE_Y + K.AT_Y - y, 0, k)
      VRFW.host.menu_command(C.SET_LAYER_VISIBLE, K.LAYER, k, true)
    end
  end

  -- frame-calls: reads the row through the kept layer answers (VRFW.host.layers); draws only when the row state changes
  VRFW.host.on("personal_plate_menu", "PostStep", {
    id = "BasicQOL.page_keys", phase = "after",
    fn = function()
      frame()
    end,
  })

  VRFW.host.on("personal_plate_menu", "OnCloseLayer", {
    id = "BasicQOL.page_keys.close", phase = "after",
    fn = function(_, a1)
      local P = VRFW.player_pages
      if P ~= nil and P.row ~= nil and a1 == P.row.L_STATUS then
        K.drawn = nil
      end
    end,
  })
end
