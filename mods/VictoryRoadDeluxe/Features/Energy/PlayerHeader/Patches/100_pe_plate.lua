-- lua_patch.scope: lazy
-- The PE block of the player header (piece «pe» of the host VictoryRoadDeluxe.header, Menus/player_header.toml): the
-- «PE» tag, the bar filled to the current PE / max PE and the number, the six layers of Menus/pe_plate.toml. Outside a
-- match the bar is full and the number is the max PE, plus the PE his miximax adds while the player page shows the
-- miximax; in a match both follow the player's current PE (the running miximax is already in it).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
-- A library: the header (VictoryRoadDeluxe.header) reaches it through its piece «pe», so it loads only in the VMs that draw
-- the player header.
if VictoryRoadDeluxe.pe_plate == nil then
  local P = {}
  VictoryRoadDeluxe.pe_plate = P
  local C = VRFW.commands
  P.STAMINA = VRFW.commands.VICTORYROADDELUXE_POINTS_STAMINA           -- (hdl) -> true, cur, max, ...
  P.STAMINA_MAX = VRFW.commands.VICTORYROADDELUXE_POINTS_STAMINA_MAX   -- (physical, hdl) -> true, max, 1
  -- The player page's form gains (VictoryRoadDeluxe.page.gains_raw: {true, ok, mask, g0 .. g8, kind, pe, ...}, the Spirit
  -- part's CMND_VICTORYROADDELUXE_MIXIMAX_GAINS): the index of the max PE the miximax adds.
  P.GAINS_PE_INDEX = 14
  P.PHYSICAL_INDEX = 18                  -- chara status 14 + stat 4 (Físico), as the plate radar reads it
  P.BAR = VRFW.crc32("victoryroaddeluxe_pe_plate_bar")
  P.FILL = VRFW.crc32("victoryroaddeluxe_pe_plate_fill")
  P.TAG = VRFW.crc32("victoryroaddeluxe_pe_plate_tag")
  P.DIGIT_LAYERS = {VRFW.crc32("victoryroaddeluxe_pe_plate_num"), VRFW.crc32("victoryroaddeluxe_pe_plate_num2"),
    VRFW.crc32("victoryroaddeluxe_pe_plate_num3")}           -- units, tens, hundreds
  P.LAYERS = {P.BAR, P.FILL, P.TAG, P.DIGIT_LAYERS[1], P.DIGIT_LAYERS[2], P.DIGIT_LAYERS[3]}
  P.LAYER_SET = {}
  for _, layer in ipairs(P.LAYERS) do
    P.LAYER_SET[layer] = true
  end

  P.HIDDEN_MESHES = {VRFW.crc32("_gtxt_stamina01"), VRFW.crc32("_hp_empty01"), VRFW.crc32("_hp_bar02")}
  P.FRAME_SPRITE = VRFW.crc32("hp_base01")
  P.GAUGE_ATLAS = VRFW.crc32("#/menu/02_btl/btl06/btl06_13/<LG>/btl06_13.g4tx")
  P.FILL_SPRITE = VRFW.crc32("hp_bar02")
  -- the points HUD's atlases (Features/MatchResources/Images/victoryroaddeluxe_points_hud): the lettered «PE» tag in the
  -- one with a file for each language, the digits in the one for every language
  P.TAG_ATLAS = VRFW.crc32("#/menu/02_btl/victoryroaddeluxe_points_hud/<LG>/victoryroaddeluxe_points_tags.g4tx")
  P.DIGIT_ATLAS = VRFW.crc32("#/menu/02_btl/victoryroaddeluxe_points_hud/victoryroaddeluxe_points_hud.g4tx")
  P.TAG_SPRITE = VRFW.crc32("victoryroaddeluxe_points_pe_tag01")
  P.DIGIT_SPRITES = {}
  for d = 0, 9 do
    P.DIGIT_SPRITES[d] = VRFW.crc32("victoryroaddeluxe_points_pe_digit" .. d)
  end

  -- The retail gauge's boxes and the block's placement: options.toml [config.pe_plate], read at the first fill
  -- (P.read_geometry); nil while unread, false when it cannot be read (the block then draws nothing).
  P.geometry = nil
  P.CONFIG = "pe_plate."
  P.left, P.tag_top = 0, 0               -- set from the strip at each fill

  P.want = nil                           -- {plate, inst, hdl, base, rate, live, miximax, number}: what the header shows
  P.pending = false                      -- a draw waits for the layers to load
  P.shown = false
  P.ready = {}                           -- per layer: set up since it was opened
  P.loaded = {}                          -- per layer: its instance finished loading since its setup (VRFW.paint.loaded)
  P.digit = {}                           -- per digit layer: the digit its frame shows now

  local function Menu(...)
    return VRFW.host.menu_command(...)
  end

  local logger
  local function Warn(...)
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe.pe_plate")
    logger.warn(...)
  end

  -- The numbers of config key `key` of [config.pe_plate]; nil unless it holds exactly `count` numbers.
  local function Numbers(key, count)
    local values = {VRFW.host.config_or_warn("VictoryRoadDeluxe", P.CONFIG .. key, "number")}
    if #values ~= count then
      return nil
    end
    for _, v in ipairs(values) do
      if type(v) ~= "number" then
        return nil
      end
    end
    return values
  end

  -- Reads [config.pe_plate] once: true when every key is there, else false for good (logged with the key).
  function P.read_geometry()
    if P.geometry ~= nil then
      return P.geometry ~= false
    end
    local want = {gauge = 4, gauge_visible_top = 1, fill_rect = 4, tag_drop = 1, tag_height = 1, bar = 2, digit = 2,
      number_inset = 1}
    local g = {}
    for key, count in pairs(want) do
      g[key] = Numbers(key, count)
      if g[key] == nil then
        Warn("options.toml [config.pe_plate] " .. key .. " is missing or not " .. count .. " number(s): no PE block")
        P.geometry = false
        return false
      end
    end
    P.GAUGE = {x = g.gauge[1], y = g.gauge[2], w = g.gauge[3], h = g.gauge[4], visible_top = g.gauge_visible_top[1]}
    P.FILL_RECT = {x = g.fill_rect[1], y = g.fill_rect[2], w = g.fill_rect[3], h = g.fill_rect[4]}
    P.TAG_DY, P.TAG_H = g.tag_drop[1], g.tag_height[1]
    P.BAR_W, P.BAR_H = g.bar[1], g.bar[2]
    P.DIGIT_W, P.DIGIT_H = g.digit[1], g.digit[2]
    P.NUMBER_INSET = g.number_inset[1]
    P.geometry = g
    return true
  end

  -- The max PE of the card with chara status handle hdl; nil = nothing to show.
  function P.max_of(hdl)
    if type(hdl) ~= "number" or hdl == 0 then
      return nil
    end
    local physical = VRFW.host.command(C.CHARA_STATUS, hdl, P.PHYSICAL_INDEX, true, false)
    if type(physical) ~= "number" or physical ~= physical then
      return nil
    end
    local has, max, on = VRFW.host.command(P.STAMINA_MAX, physical, hdl)
    if has ~= true or on ~= 1 or type(max) ~= "number" or max <= 0 then
      return nil
    end
    return math.floor(max + 0.5)
  end

  -- His match PE: the share left (0..1) and the current PE; 1, nil outside a match.
  function P.rate_of(hdl)
    local has, cur, max = VRFW.host.command(P.STAMINA, hdl)
    if has ~= true or type(cur) ~= "number" or type(max) ~= "number" or max <= 0 then
      return 1, nil
    end
    return math.max(0, math.min(1, cur / max)), math.max(0, math.floor(cur + 0.5))
  end

  -- True while the player page shows the miximax: ATRIBUTOS' Miximax chart, or a form that wears the miximax
  -- (VictoryRoadDeluxe.stat_radar.mx, set by the player page graft).
  function P.miximax_shown()
    local radar = VictoryRoadDeluxe.stat_radar
    return type(radar) == "table" and radar.mx == true
  end

  -- The max PE the running miximax of status handle hdl adds; 0 = none.
  function P.miximax_gain(hdl)
    local page = VictoryRoadDeluxe.page
    if type(page) ~= "table" or type(page.gains_raw) ~= "function" then
      return 0
    end
    local ok, r = pcall(page.gains_raw, hdl)
    if not ok or type(r) ~= "table" or r[1] ~= true or r[2] ~= true then
      return 0
    end
    local gain = tonumber(r[P.GAINS_PE_INDEX]) or 0
    return gain > 0 and math.floor(gain) or 0
  end

  -- The number outside a match: the max PE, plus the miximax's while the page shows it.
  local function RestNumber(w)
    return w.base + (w.miximax and P.miximax_gain(w.hdl) or 0)
  end

  -- The local position and scale that put the gauge's frame on the box (left, top, width, height).
  local function FrameOn(left, top, width, height)
    local sx, sy = width / P.GAUGE.w, height / P.GAUGE.h
    return left - P.GAUGE.x * sx, top - P.GAUGE.y * sy, sx, sy
  end

  function P.bar_box()
    local top = P.tag_top - P.TAG_H + P.GAUGE.visible_top * P.BAR_H / P.GAUGE.h
    return P.left, top, P.BAR_W, P.BAR_H
  end

  -- The fill: the frame quad over the left `rate` of the bar's fill rect.
  function P.fill_box(rate)
    local left, top = P.bar_box()
    local sx, sy = P.BAR_W / P.GAUGE.w, P.BAR_H / P.GAUGE.h
    return left + (P.FILL_RECT.x - P.GAUGE.x) * sx, top + (P.FILL_RECT.y - P.GAUGE.y) * sy,
      P.FILL_RECT.w * rate * sx, P.FILL_RECT.h * sy
  end

  function P.tag_box()
    return P.left, P.tag_top, 2 * P.TAG_H, P.TAG_H
  end

  -- Digit cell k (1 = units): right-aligned at the bar's right end, its bottom on the tag's bottom.
  function P.digit_box(k)
    local left = P.left + P.BAR_W - P.NUMBER_INSET - k * P.DIGIT_W
    return left, P.tag_top - P.TAG_H + P.DIGIT_H, P.DIGIT_W, P.DIGIT_H
  end

  -- The digits of n, units first; nil for a leading zero.
  function P.digits_of(n)
    n = math.max(0, math.min(999, math.floor(n)))
    local d = {n % 10}
    if n >= 10 then
      d[2] = math.floor(n / 10) % 10
    end
    if n >= 100 then
      d[3] = math.floor(n / 100)
    end
    return d
  end

  local function Place(layer, left, top, width, height)
    local x, y, sx, sy = FrameOn(left, top, width, height)
    Menu(C.SET_LAYER_LOCAL_SCALE, layer, sx, sy, 1, 0)
    Menu(C.SET_LAYER_LOCAL_POS, layer, x, y, 0, 0)
  end

  local function HideAll()
    for _, layer in ipairs(P.LAYERS) do
      VRFW.paint.show(layer, 0, false)
    end
    P.shown = false
  end

  function P.hide()
    P.want, P.pending = nil, false
    if P.shown then
      HideAll()
    end
  end

  -- True when the layer is set up and its instance loaded (P.set_up asks VRFW.paint.loaded, which calls back once).
  local function Ready(layer)
    return VRFW.paint.ready(layer, 0) and P.loaded[layer] == true
  end

  -- True when all six layers are ready.
  local function AllReady()
    for _, layer in ipairs(P.LAYERS) do
      if not Ready(layer) then
        return false
      end
    end
    return true
  end

  -- The six layers join the plate's layer group with the default flags (Menus/pe_plate.toml): the screen opens and
  -- closes them, each one hidden at its setup until the block shows it (VRFW.paint.show). Opened by hand they were
  -- outside the screen's close and held the closing screen in State 4 for ever (docs/framework/paint.md section 5).
  -- Run at the start of the script's OnInit, before any layer setup (the header's fn("declare")); safe where the layers
  -- do not exist.
  function P.declare()
    VRFW.paint.hidden(P.LAYERS)
    VRFW.paint.every("VictoryRoadDeluxe.pe_plate", P.set_up)
  end

  -- A setup of one of the layers puts its defaults back: the framework waits for the instance to load (the game's
  -- per-layer loading flag, in Rust, no Lua per frame) and calls back once; the pending block is drawn when the last
  -- of the six is in.
  function P.set_up(layer)
    if not P.LAYER_SET[layer] then
      return
    end
    P.ready[layer], P.digit[layer], P.loaded[layer] = false, nil, false
    if P.want ~= nil then
      P.pending = true
    end
    VRFW.paint.loaded(layer, 0, "VictoryRoadDeluxe.pe_plate", function()
      P.loaded[layer] = true
      if P.pending and AllReady() then
        P.draw()
      end
    end, C.IS_LOADING_LAYER)
  end

  -- Every layer shows the gauge's frame only, its sprite swapped for the layer's own.
  local function Setup(layer)
    for _, mesh in ipairs(P.HIDDEN_MESHES) do
      Menu(C.SET_MESH_VISIBLE, layer, mesh, false, 0)
    end
    if layer == P.TAG then
      Menu(C.SET_SPRITE, layer, P.TAG_ATLAS, P.TAG_SPRITE, P.FRAME_SPRITE, 0, 0)
    elseif layer == P.FILL then
      Menu(C.SET_SPRITE, layer, P.GAUGE_ATLAS, P.FILL_SPRITE, P.FRAME_SPRITE, 0, 0)
    else
      P.digit[layer] = nil
    end
  end

  -- Draws P.want on its plate; false = a layer is still loading (the step tries again).
  function P.draw()
    local w = P.want
    if w == nil then
      return true
    end
    P.pending = not AllReady()
    if P.pending then
      return false
    end
    for _, layer in ipairs(P.LAYERS) do
      if not P.ready[layer] then
        P.ready[layer] = true
        Setup(layer)
      end
      Menu(C.SET_LAYER_ATTACH_LOCATOR_TRACE, w.plate, w.inst, layer, true)
    end
    Place(P.BAR, P.bar_box())
    local filled = w.rate > 0.001
    if filled then
      Place(P.FILL, P.fill_box(w.rate))
    end
    Place(P.TAG, P.tag_box())
    local digits = P.digits_of(w.number)
    for k, layer in ipairs(P.DIGIT_LAYERS) do
      local d = digits[k]
      if d ~= nil then
        Place(layer, P.digit_box(k))
        if P.digit[layer] ~= d then
          P.digit[layer] = d
          Menu(C.SET_SPRITE, layer, P.DIGIT_ATLAS, P.DIGIT_SPRITES[d], P.FRAME_SPRITE, 0, 0)
        end
      end
      VRFW.paint.show(layer, 0, d ~= nil)
    end
    VRFW.paint.show(P.BAR, 0, true)
    VRFW.paint.show(P.FILL, 0, filled)
    VRFW.paint.show(P.TAG, 0, true)
    P.shown = true
    return true
  end

  -- One header refresh: the width the block takes (0 = nothing drawn).
  function P.fill(ctx)
    if Menu(C.IS_EXIST_LAYER, P.BAR) ~= true then
      return 0                             -- a screen without the PE layers
    end
    if not P.read_geometry() then
      return 0
    end
    local max = P.max_of(ctx.hdl)
    if max == nil then
      P.hide()
      return 0
    end
    P.left, P.tag_top = ctx.x, ctx.top - P.TAG_DY
    local rate, current = P.rate_of(ctx.hdl)
    local w = {plate = ctx.layer, inst = ctx.inst or 0, hdl = ctx.hdl, base = max, rate = rate, live = current ~= nil,
      miximax = P.miximax_shown()}
    w.number = current or RestNumber(w)
    P.want = w
    P.draw()
    return P.BAR_W
  end

  -- Every frame (the header's step): follows the plate's visibility (a kept answer) and the page's Normal / Miximax
  -- view (Lua state): no game call on a steady frame. A pending draw waits for its layers' load callback (P.set_up).
  function P.step()
    if P.pending then
      return
    end
    local w = P.want
    if w == nil then
      return
    end
    local miximax = P.miximax_shown()
    if miximax ~= w.miximax then
      w.miximax = miximax
      if not w.live then
        w.number = RestNumber(w)
      end
      if P.shown then
        P.draw()
        return
      end
    end
    -- the plate's visibility kept by VRFW.host.layers: asked again only after a layer change of this menu
    local visible = VRFW.host.layers.shown(w.plate, w.inst)
    if P.shown and not visible then
      HideAll()
    elseif not P.shown and visible then
      P.draw()
    end
  end

  -- The header piece: fn("declare") runs at the start of OnInit, fn("fill", ctx) answers its width, fn("step", ctx) runs
  -- every frame.
  function P.piece(phase, ctx)
    if phase == "fill" then
      return P.fill(ctx)
    elseif phase == "step" then
      P.step()
    elseif phase == "declare" then
      P.declare()
    end
    return 0
  end
end
