-- lua_patch.scope: lazy
-- menu_engine: VRFW.screen_space, where a menu layer stands on a screen wider or higher than the 1920 x 1080 design
-- (docs/framework/screen-space.md). The engine places a layer by its row's `align` and `scale` only when it draws it: a
-- position a script writes or reads (SET_LAYER_LOCAL_POS, LAYER_GLOBAL_POSITION, GET_MESH_GLOBAL_POSITION) is always the
-- place in the design, so a script needs these for the pointer, for a cover and to line up layers of two anchors.
if VRFW.screen_space == nil then
  local C = VRFW.commands
  local CENTRED = 10                                 -- POINTER_POSITION's anchor argument: center (2) + middle (8)
  local SCREEN_W, SCREEN_H, DESIGN_W, DESIGN_H = 0, 1, 2, 3   -- C.SCREEN_SIZE's arguments
  local DESIGN = { w = 1920, h = 1080 }               -- the space every menu layer is placed in
  local SIGN = { left = -1, right = 1, top = -1, bottom = 1 }
  --- Advanced: Namespace: the design's place on a screen that is not 16:9; holds side, above, bounds, cover, shift,
  --- drop and pointer.
  VRFW.screen_space = {}

  -- Design px the screen shows beyond each side and beyond the top and the bottom: one of them is always 0.
  local function beyond()
    local size = {}
    for _, what in ipairs({ SCREEN_W, SCREEN_H, DESIGN_W, DESIGN_H }) do
      local value = VRFW.host.command(C.SCREEN_SIZE, what)
      if type(value) ~= "number" or value <= 0 then
        return 0, 0
      end
      size[what] = value
    end
    local w, h, design_w, design_h = size[SCREEN_W], size[SCREEN_H], size[DESIGN_W], size[DESIGN_H]
    return math.max(0, (w * design_h / h - design_w) / 2), math.max(0, (h * design_w / w - design_h) / 2)
  end

  --- VRFW.screen_space.side(): design px the screen shows beyond each side of the design (0 at 16:9, 330 at 3440 x 1440).
  --- Call it when a screen lays itself out, not every frame.
  function VRFW.screen_space.side()
    local side = beyond()
    return side
  end

  --- VRFW.screen_space.above(): design px the screen shows over the design and under it (0 at 16:9 and wider, 60 at
  --- 16:10). Call it as `side`.
  function VRFW.screen_space.above()
    local _, above = beyond()
    return above
  end

  --- VRFW.screen_space.bounds(): the whole screen in the design px of centred layers: left, top, width, height (y down).
  function VRFW.screen_space.bounds()
    local side, above = beyond()
    return -side, -above, DESIGN.w + 2 * side, DESIGN.h + 2 * above
  end

  --- VRFW.screen_space.cover(): the width and height a centred piece needs to cover the whole screen: the design's own
  --- size at 16:9, larger in the same proportion on any other screen, so a picture is never stretched.
  function VRFW.screen_space.cover()
    local _, _, w, h = VRFW.screen_space.bounds()
    local grow = math.max(w / DESIGN.w, h / DESIGN.h)
    return DESIGN.w * grow, DESIGN.h * grow
  end

  --- VRFW.screen_space.shift(anchor, rate): px a layer of `align = [anchor, ...]`, `scale = rate` stands right of a
  --- centred one with the same design place: "left" goes left, "right" goes right, any other anchor is centred (0).
  function VRFW.screen_space.shift(anchor, rate)
    local sign = SIGN[anchor]
    return sign ~= nil and sign * (rate or 1) * VRFW.screen_space.side() or 0
  end

  --- VRFW.screen_space.drop(edge): px a layer of `align = [..., edge]`, `scale = 1` stands under a middle one with the
  --- same design place: "top" goes up, "bottom" goes down, any other edge is the middle (0).
  function VRFW.screen_space.drop(edge)
    local sign = SIGN[edge]
    return sign ~= nil and sign * VRFW.screen_space.above() or 0
  end

  --- VRFW.screen_space.pointer(anchor, rate, edge): the pointer's x, y (y down) in the design px of the layers of
  --- `align = [anchor, edge]` (none: centred layers), so it compares with the places a script gave them; nil when the
  --- game answers none.
  function VRFW.screen_space.pointer(anchor, rate, edge)
    local x, y = VRFW.host.menu_command(C.POINTER_POSITION, CENTRED)
    if type(x) ~= "number" or type(y) ~= "number" then
      return nil
    end
    return x - VRFW.screen_space.shift(anchor, rate), y - VRFW.screen_space.drop(edge)
  end
end
