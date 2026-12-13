-- lua_patch.scope: lazy
-- VRFW.page_dots: a row of page dots under or over a paged view (docs/framework/page-dots.md): one dot per page, the
-- shown page's dot bigger and gold on a light ring, the others small and grey; none for a single page. The dots are
-- the instances of a screen's layer of the object `vrfw_page_dot` (a copy of the plain quad, Menus/page_dots.toml):
-- instance 0 the ring, 1.. the dots; the screen declares the layer VRFW.paint.hidden (each instance hidden until shown)
-- and the dots draw through VRFW.paint (a paint and a show, kept over a later setup of the instance). Look: VRFW's
-- options.toml [config.page_dots]. Event-driven: the screen calls show when its page or its pages change, never per
-- frame. No engine call while the chunk loads.
if VRFW.page_dots == nil then
  local D = {}
  --- Advanced: Namespace: page dots on a screen's `vrfw_page_dot` layer.
  VRFW.page_dots = D

  local KEYS = {"size", "current_size", "ring", "pitch", "limit"}
  local COLOURS = {"colour", "current_colour", "ring_colour"}
  local look = nil
  local warned = {}
  local PAINT = "VRFW.page_dots"

  local function Menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW page_dots")
    logger(...)
  end

  -- [config.page_dots], read once; nil (logged) when a number is missing.
  local function Look()
    if look ~= nil then
      return look or nil
    end
    local out = {}
    for _, key in ipairs(KEYS) do
      local v = VRFW.host.config_or_warn("VRFW", "page_dots." .. key, "number")
      if v == nil then
        look = false
        return nil
      end
      out[key] = v
    end
    for _, key in ipairs(COLOURS) do
      local rgb = table.pack(VRFW.host.config_or_warn("VRFW", "page_dots." .. key, "number"))
      if rgb[1] == nil or type(rgb[2]) ~= "number" or type(rgb[3]) ~= "number" then
        log("[config.page_dots]", key, "is not 3 numbers: no dots")
        look = false
        return nil
      end
      out[key] = {rgb[1], rgb[2], rgb[3]}
    end
    look = out
    return look
  end

  local function Count(layer)
    local n = Menu(VRFW.commands.GET_CREATE_LAYER_NUM, layer)
    return type(n) == "number" and n or 0
  end

  -- Instance `idx` of `layer`: a plain circle `size` px wide in colour `rgb`, centred on (x, y) (layer space, y up).
  local function Paint(layer, idx, size, rgb, x, y, priority)
    local K = VRFW.screen_kit
    local tex, sprite = VRFW.screen_art.plain("circle")
    VRFW.paint.on(layer, idx, PAINT, function(l, i)
      Menu(K.C.SPRITE, l, tex, sprite, K.QUAD_SLOT, 0, i)
      Menu(K.C.SCALE, l, size / K.QUAD_SIDE, size / K.QUAD_SIDE, 1, i)
      K.tint(l, i, rgb[1], rgb[2], rgb[3])
      Menu(K.C.POS, l, x, y, 0, i)
      if priority ~= nil then
        Menu(K.C.SET_PRIO, l, i, priority, true)
      end
    end)
    VRFW.paint.show(layer, idx, true)
  end

  --- Advanced: The row of `count` page dots with page `current` (0-based) shown, at most `limit` dots (nil = the look's
  --- limit): a list of {dot = k (0-based) or "ring", x = px from the row's centre, size = px, colour = {r, g, b}}, the
  --- ring (only for a look `ring` over 0) before the shown dot; empty for fewer than 2 pages or without a look. For a screen that draws the dots on its
  --- own instances (the modes hub's bands); a page dot layer takes D.show.
  function D.plan(count, current, limit)
    local L = Look()
    local out = {}
    if L == nil then
      return out
    end
    limit = math.min(limit or L.limit, L.limit)
    local shown = count >= 2 and math.min(count, limit) or 0
    for k = 0, shown - 1 do
      local x = (k - (shown - 1) / 2) * L.pitch
      if k == current then
        if L.ring > 0 then
          out[#out + 1] = {dot = "ring", x = x, size = L.current_size + 2 * L.ring, colour = L.ring_colour}
        end
        out[#out + 1] = {dot = k, x = x, size = L.current_size, colour = L.current_colour}
      else
        out[#out + 1] = {dot = k, x = x, size = L.size, colour = L.colour}
      end
    end
    return out
  end

  --- Advanced: Shows `count` dots on page dot layer `layer`, the dot of page `current` (0-based) the shown one, in a row
  --- centred on (x, y) (the layer's space, y up), at draw priority `priority` (nil = the layer's own; the dots one above
  --- the ring); hides them all for fewer than 2 pages. More pages than the layer's instances (or [config.page_dots]
  --- limit) show the first ones and log once per layer.
  function D.show(layer, count, current, x, y, priority)
    local L = Look()
    local dots = Count(layer) - 1
    if L == nil or dots < 1 then
      return D.hide(layer)
    end
    if count > math.min(dots, L.limit) and not warned[layer] then
      warned[layer] = true
      log("layer", VRFW.ids.hex_text(layer), "has", count, "pages, dots for the first", math.min(dots, L.limit))
    end
    local drawn = {}
    for _, d in ipairs(D.plan(count, current, dots)) do
      local idx = d.dot == "ring" and 0 or d.dot + 1
      drawn[idx] = true
      Paint(layer, idx, d.size, d.colour, x + d.x, y, priority and (idx == 0 and priority or priority + 1))
    end
    for idx = 0, dots do
      if not drawn[idx] then
        VRFW.paint.show(layer, idx, false)
      end
    end
  end

  --- Advanced: Hides every dot of page dot layer `layer`.
  function D.hide(layer)
    for idx = 0, Count(layer) - 1 do
      VRFW.paint.show(layer, idx, false)
    end
  end
end
