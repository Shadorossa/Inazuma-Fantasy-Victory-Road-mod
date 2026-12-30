-- lua_patch.scope: lazy
-- menu_engine: tab bar end-cap prompts, VRFW.tab_bar_caps (VRFW base feature).
if VRFW.tab_bar_caps == nil then
  local T = {
    EXIST = VRFW.commands.IS_EXIST_LAYER,
    OPEN = VRFW.commands.OPEN_LAYER,
    IS_OPEN = VRFW.commands.IS_OPEN_LAYER,
    LOADING = VRFW.commands.IS_LOADING_LAYER,
    LAYER_VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,
    MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE,
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,
    TEXT_PLATE = VRFW.commands.UPDATE_TEXT_PLATE,       -- (layer, instance, text node)
    PRIORITY = VRFW.commands.SET_DRAW_PRIORITY,         -- (layer, instance, priority, children)
    LOCAL_POS = VRFW.commands.SET_LAYER_LOCAL_POS,      -- (layer, x, y, z, instance)
    LOCAL_SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE,  -- (layer, sx, sy, sz, instance)
    MESH_POS = VRFW.commands.GET_MESH_GLOBAL_POSITION,  -- (layer, instance, mesh) -> x, y (screen px, y up)
    TEXT_NODE = VRFW.name_ids._text_guide01,
    BUTTON_NODE = VRFW.name_ids._text_btn01,
    PLATE_BASE = 3491851413,      -- _win_guide_base01
    SLOT_CENTRE = VRFW.name_ids._pos_base01,     -- _pos_base01 (the tab item's centre)
    SLOT_CORNER = VRFW.name_ids._icon_base01,     -- _icon_base01 (the tab plate's top-left corner)
    CORNER_DX = 46, CORNER_DY = -26,   -- the plate's centre from that corner (92 x 52 plate, y up)
    -- The glyph stands in the plate's key box, a square hanging from its joint with the glyph centred in it, as the
    -- game's L1 / R1 stand in the bar. In the plate's text it moved 54 px when the player changed from the keyboard to a
    -- pad with the screen open (2026-12-27): the game fits the plate to its text again on that change.
    TEXT_STYLE = VRFW.commands.TEXT_STYLE,              -- (layer, instance, text node, style)
    KEY_STYLE = VRFW.crc32("fs_38_cc_2d0_btn"),
    KEY_SCALE = 0.7,              -- the glyph's size beside the bar's own L1 / R1
    KEY_HALF = 26,                -- half the key box, at scale 1
    KEY_CX = 209,                 -- the plate's origin to the box's centre as the layout rests, until it is measured
    GLYPH_W = 48,
    DEFAULT_LEFT = "<CMD_FUNCL2>", DEFAULT_RIGHT = "<CMD_FUNCR2>",
    DEFAULT_OFFSET = 430.5, DEFAULT_WIDTH = 139,
    DEFAULT_PRIORITY = 700,
    TRIES = 300,                  -- Step calls the placement waits for the layer at most
    logs = 0,
  }
  --- Advanced: Namespace: the tab bar caps helpers of the menu VM.
  VRFW.tab_bar_caps = T

  local logger
  local function log(...)
    if T.logs >= 10 then
      return
    end
    --- Internal: count of log lines written, capped at 10.
    T.logs = T.logs + 1
    logger = logger or VRFW.logger.new("VRFW tab_bar_caps")
    logger(...)
  end

  local function mesh(...)
    local x, y = VRFW.host.menu_command(T.MESH_POS, ...)
    if type(x) == "number" and type(y) == "number" and (x ~= 0 or y ~= 0) then
      return x, y
    end
    return nil
  end

  -- the centre of one tab slot on screen
  local function slot_centre(layer, slot)
    local x, y = mesh(layer, slot, T.SLOT_CENTRE)
    if x ~= nil then
      return x, y
    end
    x, y = mesh(layer, slot, T.SLOT_CORNER)
    if x ~= nil then
      return x + T.CORNER_DX, y + T.CORNER_DY
    end
    return nil
  end

  -- first tab centre x, last tab centre x, centre y; nil while the bar is not measurable yet
  local function measure(spec)
    if type(spec.measure) == "function" then
      local ok, a, b, c = pcall(spec.measure)
      if ok and type(a) == "number" and type(b) == "number" and type(c) == "number" then
        return a, b, c
      end
      return nil
    end
    local s = spec.slots
    if type(s) ~= "table" then
      return nil
    end
    local xf, y = slot_centre(s.layer, s.first or 0)
    local xl = slot_centre(s.layer, s.last)
    if xf == nil or xl == nil then
      return nil
    end
    return xf, xl, y
  end

  --- Advanced: Where the tabs of `spec`'s bar stand on screen: left, top, width, height from the first tab's plate to the
  --- last one's (px of the 1920x1080 screen, y down), read from the tabs themselves; nothing while the bar is not
  --- measurable yet. A guide stop's `find` (docs/framework/guide.md) through the screen's own function.
  function T.place(spec)
    local xf, xl, y = measure(spec)
    if xf == nil then
      return nil
    end
    return xf - T.CORNER_DX, -y + T.CORNER_DY, xl - xf + 2 * T.CORNER_DX, -2 * T.CORNER_DY
  end

  --- Advanced: A new caps state table.
  function T.new()
    return {opened = false, pending = false, tries = 0, set = false}
  end

  --- Advanced: Opens the tab bar caps for `spec` once (`spec.screen_opens`: the screen's layer group opens and closes
  --- the cap layer, so it is only placed; a layer opened here must be closed by its screen's script).
  function T.open(state, spec)
    if state.opened then
      return
    end
    state.opened = true
    local ok, exist = pcall(funcLuaMenuCommand, T.EXIST, spec.layer)
    if not ok or exist ~= true then
      log("no cap prompt layer")
      return
    end
    if spec.screen_opens ~= true then
      for i = 0, 1 do
        pcall(funcLuaMenuCommand, T.OPEN, spec.layer, i)
      end
    end
    state.pending, state.tries = true, 0
  end

  --- Advanced: The caps spec of a paged tab bar (the bank's and the equip pickers'): `o.layer` the prompt layer (two
  --- instances of `team00_40_change_page_guide` in the screen's layer group, which opens and closes it), the prompts
  --- measured on the first and last tab of the page shown when they open (`o.tab_layer`, `o.per_page` tabs), `o.offset` / `o.width` the
  --- caps' cap_offset / cap_width, `o.edge_inset` their edge_inset.
  function T.bar_spec(o)
    return {
      layer = o.layer, cap_offset = o.offset, cap_width = o.width, edge_inset = o.edge_inset, screen_opens = true,
      slots = {layer = o.tab_layer, first = 0, last = o.per_page - 1},
    }
  end

  --- Advanced: The screen's OnSetupLayer of (a1, a2) for caps `state` of `spec`: a prompt instance is hidden until the
  --- caps place it (a bar of one page: never). Answers true when a1 is the prompt layer.
  function T.setup_layer(state, spec, a1, a2)
    if a1 ~= spec.layer then
      return false
    end
    if not (state ~= nil and state.set) then
      funcLuaMenuCommand(T.LAYER_VISIBLE, spec.layer, a2 or 0, false)
    end
    return true
  end

  --- Advanced: The screen's OnOpenLayer of (a1, a2) for caps `state` of `spec`: the first tab's opening opens the caps of
  --- a bar of `pages` pages, when there are two or more (the caps then wait, `pending`, for the bar to be measurable).
  function T.open_layer(state, spec, pages, a1, a2)
    if state ~= nil and a1 == spec.slots.layer and a2 == 0 and type(pages) == "number" and pages > 1 then
      T.open(state, spec)
    end
  end

  --- Advanced: Hides the caps of `state`.
  function T.hide(state, spec)
    state.pending = false
    if state.set then
      for i = 0, 1 do
        pcall(funcLuaMenuCommand, T.LAYER_VISIBLE, spec.layer, i, false)
      end
      state.set = false
    end
  end

  --- Advanced: One frame of the caps: places them once the bar is up.
  function T.step(state, spec)
    if not state.pending then
      return
    end
    state.tries = state.tries + 1
    if state.tries > T.TRIES then
      state.pending = false
      log("cap prompts not placed")
      return
    end
    for i = 0, 1 do
      local ok, open = pcall(funcLuaMenuCommand, T.IS_OPEN, spec.layer, i)
      if not ok or open ~= true then
        return
      end
    end
    local okl, loading = pcall(funcLuaMenuCommand, T.LOADING, spec.layer)
    if okl and loading == true then
      return
    end
    local xf, xl, y = measure(spec)
    if xf == nil then
      return
    end
    local offset = tonumber(spec.cap_offset) or T.DEFAULT_OFFSET
    local width = tonumber(spec.cap_width) or T.DEFAULT_WIDTH
    local scale = math.min(1, (width + 6) / T.GLYPH_W)
    local centre = (xf + xl) / 2
    y = y - (tonumber(spec.cap_dy) or 0)      -- how far under the bar's middle the prompts stand (px, y down)
    local at = {centre - offset, centre + offset}
    local inset = tonumber(spec.edge_inset)
    if inset ~= nil then
      -- glyph centre = the cap's outer edge pulled in by the inset and half the (scaled) glyph
      local pull = width / 2 - inset - T.GLYPH_W * scale / 2
      at = {centre - offset - pull, centre + offset + pull}
    end
    local screen_left = tonumber(spec.screen_left)
    if screen_left ~= nil then
      local least = screen_left + (inset or 0) + T.GLYPH_W * scale / 2
      if at[1] < least then
        at[1] = least
      end
    end
    if spec.symmetric == true then
      at[2] = 2 * centre - at[1]
    end
    local key_scale = scale * T.KEY_SCALE
    local half = T.KEY_HALF * key_scale
    if state.set then
      -- how far each glyph stands from its place, once two frames in a row read it at the same point: a reading may
      -- still tell the place before the last move
      local settled = true
      for i = 0, 1 do
        local key = state.keys[i + 1]
        local kx, ky = mesh(spec.layer, i, T.BUTTON_NODE)
        local still = kx ~= nil and kx == key.x and ky == key.y
        key.x, key.y = kx, ky
        if still then
          local dx, dy = at[i + 1] - (kx + half), y - (ky - half)
          if math.abs(dx) >= 0.5 or math.abs(dy) >= 0.5 then
            settled = false
            key.origin_x, key.origin_y, key.x = key.origin_x + dx, key.origin_y + dy, nil
            funcLuaMenuCommand(T.LOCAL_POS, spec.layer, key.origin_x, key.origin_y, 0, i)
          end
        else
          settled = false
        end
      end
      state.pending = not settled      -- settled: the bar stopped moving too (its open animation is over)
      return
    end
    local texts = {spec.left_text or T.DEFAULT_LEFT, spec.right_text or T.DEFAULT_RIGHT}
    state.keys = {}      -- each prompt: the layer's place, and where the glyph was last read
    for i = 0, 1 do
      funcLuaMenuCommand(T.LAYER_VISIBLE, spec.layer, i, true)
      funcLuaMenuCommand(T.MESH_VISIBLE, spec.layer, T.PLATE_BASE, false, i)
      funcLuaMenuCommand(T.SET_TEXT, spec.layer, T.TEXT_NODE, "", i)
      funcLuaMenuCommand(T.TEXT_PLATE, spec.layer, i, T.TEXT_NODE)
      funcLuaMenuCommand(T.TEXT_STYLE, spec.layer, i, T.BUTTON_NODE, T.KEY_STYLE)
      funcLuaMenuCommand(T.SET_TEXT, spec.layer, T.BUTTON_NODE, texts[i + 1], i)
      funcLuaMenuCommand(T.PRIORITY, spec.layer, i, tonumber(spec.priority) or T.DEFAULT_PRIORITY, true)
      funcLuaMenuCommand(T.LOCAL_SCALE, spec.layer, key_scale, key_scale, 1, i)
      local x = at[i + 1] + T.KEY_CX * key_scale
      state.keys[i + 1] = {origin_x = x, origin_y = y}
      funcLuaMenuCommand(T.LOCAL_POS, spec.layer, x, y, 0, i)
    end
    state.set = true
    log("cap prompts at", math.floor(at[1]), math.floor(at[2]), math.floor(y), "scale", scale)
  end
end
