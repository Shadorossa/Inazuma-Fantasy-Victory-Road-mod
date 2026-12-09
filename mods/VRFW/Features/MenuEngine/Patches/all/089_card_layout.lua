-- lua_patch.scope: lazy
-- Card layouts (docs/framework/card-layout.md): the menu half of [[VRFW.MenuCardLayout]]. The build leaves the hidden
-- elements out of every card layout and card object (no menu hides them while it runs) and marks the card's size on the
-- layout of every winning card object: joints _vrfw_card_origin / _vrfw_card_size. This file reads the size marks on
-- the card itself (so it needs no list of mods, objects or menus) and spreads the formation cards apart for a mod that
-- asks for it (VRFW.card_layout.spread). Loads on first use; 089_card_layout_hooks.lua hooks the card fills.
if VRFW.card_layout == nil then
  local unpack = table.unpack
  local function pack(...)
    return { n = select("#", ...), ... }
  end

  local L = {
    OWNER = "VRFW.card_layout",
    ORIGIN_MARK = VRFW.crc32("_vrfw_card_origin"),
    SIZE_MARK = VRFW.crc32("_vrfw_card_size"),
    MESH_POSE = VRFW.commands.GET_MESH_POSE,      -- (layer, idx, node) -> x, y, z, found (layer-local, y up)
    LAYER_EXISTS = VRFW.commands.IS_EXIST_LAYER,  -- (layer, idx) -> true
    by_layer = {},     -- layer -> its size marks { w, h }, or false (a card of the game's own size)
  }
  --- Advanced: Namespace of the card layouts: the size marks of a card's layout and the formation card spread.
  VRFW.card_layout = L

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new(L.OWNER)
    logger(...)
  end

  local function key(layer, idx)
    return tostring(layer) .. ":" .. tostring(idx or 0)
  end

  -- the layer-local position of `node` on card (layer, idx), or nil when its layout has no such node
  local function pose(layer, idx, node)
    local ok, x, y, _, found = pcall(VRFW.host.real_menu_command, L.MESH_POSE, layer, idx or 0, node)
    if ok and found ~= false and type(x) == "number" and type(y) == "number" then
      return x, y
    end
    return nil
  end

  --- Advanced: The size marks of the cards of `layer` ({ w, h }), or false for a card of the game's own size. Marks
  --- found are kept for the menu; «no marks» is kept only once a card was filled on (layer, idx) (`filled`): a card
  --- asked before its first fill (the spread asks its place first) may not answer its joints yet. Call only from a
  --- callback.
  function L.marks(layer, idx, filled)
    local m = L.by_layer[layer]
    if m ~= nil then
      return m
    end
    m = false
    if type(layer) == "number" then
      local ox, oy = pose(layer, idx, L.ORIGIN_MARK)
      local sx, sy = pose(layer, idx, L.SIZE_MARK)
      if ox ~= nil and sx ~= nil then
        m = { w = sx - ox, h = sy - oy }
        log("layer", layer, "card layout size", string.format("%g x %g", m.w, m.h))
      elseif not filled or VRFW.host.menu_command(L.LAYER_EXISTS, layer, idx or 0) ~= true then
        return false                -- no card drawn there yet: asked again on the next card
      end
    end
    L.by_layer[layer] = m
    return m
  end

  --- Internal: a card was filled on (layer, idx) (089_card_layout_hooks.lua hooks the fills): a card's first fill on a
  --- layer settles its marks, «no marks» is kept from then on.
  function L.filled(layer, idx)
    if layer ~= nil and L.by_layer[layer] == nil then
      L.marks(layer, idx or 0, true)
    end
  end

  -- ---------------------------------------------------------------------------------------------- formation card spread
  -- Every formation screen of the game places its pitch cards with CalcFormationIconPosition (include/soccer/soccer_common):
  -- the formation screens and the team dock through SetupFormationIconPosition, the Battle Bay team panels, the Victory
  -- Road / Chronicle pre-match line-ups and the rival's formation, the class select and the free match lists directly.
  -- The spread wraps that one function: when two of a formation's pitch cards overlap, the cards move sideways, then (a
  -- line wider than the pitch) stack in rows, each round at a smaller scale down to smallest_scale, and every caller gets
  -- the spread place of its card. The card scale a shrink needs is set on the card layer the caller then places.
  local S = {
    POSITION_INFO = VRFW.formation_place.POSITION_INFO,   -- a pitch slot's place in the formation (089_formation_place)
    KEEPER_INFO = 5,                  -- CMND_GET_SOCCER_FORMATION_INFO kind: 0 = the keeper's slot (formation, slot)
    BIG_CARD_ARG = 8,                 -- the CalcFormationIconPosition argument (after slot, formation, mode, frame) that
                                      -- turns the callers' keeper lift on
    -- the frame locators CalcFormationIconPosition places the cards between: centre, upper and lower corners
    CENTRE = 1, UPPER = { 2, 3 }, LOWER = { 4, 5 },
    PITCH_CARDS = 11,                 -- pitch slots 0..10 of an 11-a-side formation
    FORMATION_INFO = VRFW.commands.GET_SOCCER_FORMATION_INFO,
    SET_POS = VRFW.commands.SET_LAYER_LOCAL_POS,       -- (layer, x, y, z, idx)
    SET_SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE,   -- (layer, x, y, z, idx)
    PANEL_SCALE = 3362798188,         -- (layer, idx, x, y): the 2D scale the Battle Bay team panels give their cards
    CONFIG_GET = VRFW.commands.VRFW_CONFIG_GET,        -- (mod, "table.key") -> value
    -- the tunables of [config.<table>] a spread reads: the gap between cards, the size steps, the pitch margins
    KEYS = { "gap", "smallest_scale", "scale_step", "margin_side", "margin_top", "margin_bottom" },
    SOLVER_ROUNDS = 200,              -- separation rounds per card size
    source = nil,                     -- { mod, config } of VRFW.card_layout.spread
    settings = nil,                   -- the tunables; false = off (missing or out of range)
    pitch = nil,                      -- { cards = { layer... }, layers = { [layer] = true }, game_size = { w, h } }; false = off
    game_size = nil,                  -- { w, h } of the game's own card at scale 1; false = the config lacks it
    keeper_lift = nil,                -- the callers' keeper lift (layout px, y up); false = the config lacks it
    formations = {},                  -- solve key -> { offset = { [slot] = { dx, dy } }, scale }
    current = nil,                    -- { slot, scale, base } of the last placement asked
    scales = {},                      -- "layer:idx" -> { panel = bool, base } the game gave a pitch layer
    shrunk = {},                      -- "layer:idx" -> the spread scale of a shrunk pitch layer
  }
  L.spread_state = S

  local function settings()
    if S.settings == nil then
      S.settings = false
      local t = {}
      for _, k in ipairs(S.KEYS) do
        t[k] = VRFW.host.command(S.CONFIG_GET, S.source.mod, S.source.config .. "." .. k)
        if type(t[k]) ~= "number" then
          log("spread: options.toml [config." .. S.source.config .. "] of " .. S.source.mod .. " has no number " .. k .. ": no spread")
          return false
        end
      end
      if t.scale_step > 0 and t.smallest_scale > 0 and t.smallest_scale <= 1 then
        S.settings = t
      else
        log("spread: scale_step must be above 0 and smallest_scale in (0, 1]: no spread")
      end
    end
    return S.settings
  end

  -- the size of the game's own card at scale 1 (VRFW options.toml [config.formation_pitch] game_card_size), read once;
  -- nil when the config lacks it
  local function game_card_size()
    if S.game_size == nil then
      local w, h = VRFW.host.command(S.CONFIG_GET, "VRFW", "formation_pitch.game_card_size")
      S.game_size = type(w) == "number" and type(h) == "number" and w > 0 and h > 0 and { w, h } or false
    end
    if S.game_size then
      return S.game_size[1], S.game_size[2]
    end
    return nil
  end

  -- the y every caller of CalcFormationIconPosition adds to the keeper's place after the call when its big-card argument is
  -- set (VRFW options.toml [config.formation_pitch] keeper_lift), read once; nil when the config lacks it
  local function keeper_lift()
    if S.keeper_lift == nil then
      local v = VRFW.host.command(S.CONFIG_GET, "VRFW", "formation_pitch.keeper_lift")
      S.keeper_lift = type(v) == "number" and v or false
      if not S.keeper_lift then
        log("spread: VRFW options.toml [config.formation_pitch] has no number keeper_lift: the keeper is spread unlifted")
      end
    end
    return S.keeper_lift or nil
  end

  -- whether pitch slot `slot` of `formation` is the keeper's (the callers' own test before their lift)
  local function is_keeper(formation, slot)
    local ok, kind = VRFW.host.real_command(S.FORMATION_INFO, S.KEEPER_INFO, formation, slot)
    return ok and kind == 0
  end

  --- Advanced: The size in layout px of one card of (layer, idx) at scale 1: its card layout's size marks, else the
  --- game's own card ([config.formation_pitch] game_card_size); nil when neither is known. Call only from a callback.
  function L.card_size(layer, idx)
    local m = L.marks(layer, idx)
    if type(m) == "table" and (m.w or 0) > 0 and (m.h or 0) > 0 then
      return m.w, m.h
    end
    return game_card_size()
  end

  --- Advanced: The box card (layer, idx) is drawn in on screen (layer space, y up) as left, bottom, right, top: its card
  --- layout's size marks read where they are drawn, else the game's own card centred on the instance's root at `scale`
  --- (the scale the screen set on it) times the formation spread's shrink of that card. Nil when unknown. Call only from
  --- a callback.
  function L.screen_box(layer, idx, scale)
    local m = L.marks(layer, idx)
    if type(m) == "table" then
      local mesh_at = VRFW.commands.GET_MESH_GLOBAL_POSITION
      local ax, ay = VRFW.host.menu_command(mesh_at, layer, idx, L.ORIGIN_MARK)
      local bx, by = VRFW.host.menu_command(mesh_at, layer, idx, L.SIZE_MARK)
      if type(ax) == "number" and type(ay) == "number" and type(bx) == "number" and type(by) == "number" then
        return math.min(ax, bx), math.min(ay, by), math.max(ax, bx), math.max(ay, by)
      end
    end
    local gx, gy = VRFW.host.menu_command(VRFW.commands.LAYER_GLOBAL_POSITION, layer, idx)
    local w, h = game_card_size()
    if type(gx) ~= "number" or type(gy) ~= "number" or w == nil then
      return nil
    end
    local s = (scale or 1) * (S.shrunk[key(layer, idx)] or 1)
    return gx - w * s / 2, gy - h * s / 2, gx + w * s / 2, gy + h * s / 2
  end

  -- the pitch layers (VRFW options.toml [config.formation_pitch]): card layers, the empty slots placed with them, the size
  -- of the game's own card
  local function pitch()
    if S.pitch == nil then
      S.pitch = false
      local function names(path)
        local list = table.pack(VRFW.host.command(S.CONFIG_GET, "VRFW", path))
        local out = {}
        for i = 1, list.n do
          if type(list[i]) == "string" then
            out[#out + 1] = VRFW.crc32(list[i])
          end
        end
        return out
      end
      local cards, blanks = names("formation_pitch.card_layers"), names("formation_pitch.blank_layers")
      local w, h = game_card_size()
      if #cards == 0 or w == nil then
        log("spread: VRFW options.toml [config.formation_pitch] needs card_layers and game_card_size: no spread")
        return false
      end
      local layers = {}
      for _, l in ipairs(cards) do
        layers[l] = true
      end
      for _, l in ipairs(blanks) do
        layers[l] = true
      end
      S.pitch = { cards = cards, layers = layers, game_size = { w, h } }
    end
    return S.pitch
  end

  -- the size of one pitch card at scale 1 in this menu: the card layout's size marks of a pitch card layer, else the
  -- game's own card when a pitch card layer exists; and that layer
  local function card_size(p)
    local plain = nil
    for _, layer in ipairs(p.cards) do
      local m = L.marks(layer, 0)
      if m and m.w ~= nil and m.w > 0 and m.h > 0 then
        return m.w, m.h, layer
      end
      if plain == nil and VRFW.host.real_menu_command(L.LAYER_EXISTS, layer, 0) == true then
        plain = layer
      end
    end
    if plain ~= nil then
      return p.game_size[1], p.game_size[2], plain
    end
    return nil
  end

  -- the pairs of cards (centres p, card size w x h, gap g) that overlap
  local function overlaps(p, w, h, g)
    local found = {}
    for i = 1, #p - 1 do
      for j = i + 1, #p do
        local px = w + g - math.abs(p[i][1] - p[j][1])
        local py = h + g - math.abs(p[i][2] - p[j][2])
        if px > 0.5 and py > 0.5 then
          found[#found + 1] = { i, j, px, py }
        end
      end
    end
    return found
  end

  -- `stack`: a pair whose sideways move would push a card past the pitch side moves up / down instead; `box` is the pitch
  -- the cards may move in: its centre x, half width, top and bottom (a card already outside it may stay where it is)
  local function separate(raw, w, h, g, box, stack)
    local p, limit = {}, {}
    for i, c in ipairs(raw) do
      p[i] = { c[1] - box.cx, c[2] }
      limit[i] = { side = math.max(box.side, math.abs(c[1] - box.cx)), top = math.max(box.top, c[2]), bottom = math.min(box.bottom, c[2]) }
    end
    for _ = 1, S.SOLVER_ROUNDS do
      local list = overlaps(p, w, h, g)
      if #list == 0 then
        break
      end
      for _, o in ipairs(list) do
        local i, j, px, py = o[1], o[2], o[3], o[4]
        local dir = p[j][1] >= p[i][1] and 1 or -1
        local room = not stack or (math.abs(p[i][1] - dir * px / 2) <= limit[i].side and math.abs(p[j][1] + dir * px / 2) <= limit[j].side)
        if px <= py and room then
          p[i][1], p[j][1] = p[i][1] - dir * px / 2, p[j][1] + dir * px / 2
        else
          local up = p[j][2] >= p[i][2] and 1 or -1
          p[i][2], p[j][2] = p[i][2] - up * py / 2, p[j][2] + up * py / 2
        end
      end
      for i, c in ipairs(p) do
        local l = limit[i]
        c[1] = math.max(-l.side, math.min(l.side, c[1]))
        c[2] = math.max(l.bottom, math.min(l.top, c[2]))
      end
    end
    for _, c in ipairs(p) do
      c[1] = c[1] + box.cx
    end
    return p, #overlaps(p, w, h, 0) == 0
  end

  -- the offset of every pitch card (raw: { x, y, slot }) and the card scale they need (1 = as drawn); w, h, g = card size
  -- and gap at the card's scale
  local function solve(id, raw, s, w, h, g, box)
    local f = { offset = {}, scale = 1 }
    local before = #overlaps(raw, w, h, 0)
    if before == 0 then
      return f
    end
    for _, stack in ipairs({ false, true }) do
      local scale = 1
      while scale >= s.smallest_scale - 1e-6 do
        local p, clear = separate(raw, w * scale, h * scale, g * scale, box, stack)
        if clear then
          for i, c in ipairs(raw) do
            f.offset[c[3]] = { p[i][1] - c[1], p[i][2] - c[2] }
          end
          f.scale = scale
          log("spread: formation", id, "overlaps", before, "spread at scale", scale, stack and "(stacked)" or "")
          return f
        end
        scale = scale - s.scale_step
      end
    end
    log("spread: formation", id, "overlaps", before, "left as drawn: no room even at scale", s.smallest_scale)
    return f
  end

  -- the pitch box of the frame in the space CalcFormationIconPosition answers in: the corner locators of `frame`, the
  -- frame's centre x and lower corner y taken off when the caller asks for positions without them (`origin` false),
  -- less the margins at card scale `scale`
  local function pitch_box(frame, locators, origin, s, scale)
    local p = {}
    for i, node in ipairs(locators) do
      local x, y = pose(frame, 0, node)
      if x == nil then
        return nil
      end
      p[i] = { x, y }
    end
    local ox, oy = 0, 0
    if origin == false then
      ox, oy = p[S.CENTRE][1], p[S.LOWER[1]][2]
    end
    local cx = p[S.CENTRE][1]
    local side = 0
    for i = 2, #p do
      side = math.max(side, math.abs(p[i][1] - cx))
    end
    local top = math.max(p[S.UPPER[1]][2], p[S.UPPER[2]][2])
    local bottom = math.min(p[S.LOWER[1]][2], p[S.LOWER[2]][2])
    return { cx = cx - ox, side = side - s.margin_side * scale, top = top - oy - s.margin_top * scale,
             bottom = bottom - oy + s.margin_bottom * scale }
  end

  -- the spread of the formation a CalcFormationIconPosition call places, or nil when the spread leaves it as drawn
  local function spread_for(prev, slot, formation, mode, frame, args)
    local s, p = settings(), pitch()
    if not s or not p or type(slot) ~= "number" or type(frame) ~= "number" then
      return nil
    end
    local small = rawget(_ENV, "IsAlwaysCardSizeSmallMode")
    if type(small) == "function" and small() == true then
      return nil
    end
    local w, h, layer = card_size(p)
    if w == nil then
      return nil
    end
    local given = S.scales[key(layer, slot)]
    local scale = given and given.base or (type(args[9]) == "number" and args[9] > 0 and args[9]) or 1
    local parts = { tostring(formation), tostring(mode), tostring(frame), tostring(scale), tostring(w), tostring(h) }
    for i = 1, 10 do
      parts[#parts + 1] = tostring(args[i])
    end
    local fk = table.concat(parts, "/")
    local f = S.formations[fk]
    if f == nil then
      local box = pitch_box(frame, { args[1], args[2], args[3], args[4], args[5] }, args[10], s, scale)
      if box == nil then
        return nil                    -- the frame is not posed yet: asked again on the next card
      end
      -- the keeper is solved where the caller draws him: lifted after the call, so the offset given back is the
      -- solved place less the lifted one
      local lift = args[S.BIG_CARD_ARG] and keeper_lift() or nil
      local raw = {}
      for i = 0, S.PITCH_CARDS - 1 do
        if VRFW.host.real_command(S.FORMATION_INFO, S.POSITION_INFO, formation, i, mode) then
          local x, y = prev(i, formation, mode, frame, table.unpack(args, 1, 10))
          if type(x) == "number" and type(y) == "number" then
            if lift ~= nil and is_keeper(formation, i) then
              y = y + lift
            end
            raw[#raw + 1] = { x, y, i }
          end
        end
      end
      f = solve(formation, raw, s, w * scale, h * scale, s.gap * scale, box)
      f.base = scale
      S.formations[fk] = f
    end
    return f
  end

  -- sets the card scale of pitch layer (layer, idx): its game scale times the spread scale
  local function apply_scale(layer, idx, spread, fallback)
    local k = key(layer, idx)
    if spread >= 1 and S.shrunk[k] == nil then
      return
    end
    local given = S.scales[k] or { panel = false, base = fallback }
    local v = given.base * spread
    if given.panel then
      VRFW.host.real_menu_command(S.PANEL_SCALE, layer, idx, v, v)
    else
      VRFW.host.real_menu_command(S.SET_SCALE, layer, v, v, 1, idx)
    end
    S.shrunk[k] = spread < 1 and spread or nil
  end

  local function wrap_placement()
    VRFW.host.wrap_once("CalcFormationIconPosition", L.OWNER, function(prev, slot, formation, mode, frame, ...)
      local args = pack(...)
      local ok, f = pcall(spread_for, prev, slot, formation, mode, frame, args)
      if not ok then
        log("spread error:", tostring(f))
        f = nil
      end
      -- the game's own call last: it leaves its working values in globals
      local x, y = prev(slot, formation, mode, frame, ...)
      local o = f and f.offset[slot]
      S.current = { slot = slot, scale = o and f.scale or 1, base = f and f.base or 1 }
      if o ~= nil and type(x) == "number" and type(y) == "number" then
        return x + o[1], y + o[2]
      end
      return x, y
    end)
  end

  -- a pitch layer the caller places right after asking its place takes the spread scale; the game's own scale commands on
  -- a pitch layer are kept as its base, times the spread scale of a shrunk card
  local function hook_pitch_layers()
    VRFW.host.hook_command({ S.SET_POS, S.SET_SCALE, S.PANEL_SCALE }, function(nxt, id, layer, ...)
      local p = pitch()
      if not p or not p.layers[layer] then
        return nxt(id, layer, ...)
      end
      local a = pack(...)
      if id == S.SET_POS then
        local r = pack(nxt(id, layer, ...))
        local c, idx = S.current, a[4] or 0
        if c ~= nil and c.slot == idx then
          local ok, err = pcall(apply_scale, layer, idx, c.scale, c.base)
          if not ok then
            log("spread error:", tostring(err))
          end
        end
        return unpack(r, 1, r.n)
      end
      -- (layer, idx, x, y) for a panel, (layer, x, y, z, idx) else
      local panel = id == S.PANEL_SCALE
      local ix, iy = panel and 2 or 1, panel and 3 or 2
      local k = key(layer, panel and a[1] or (a[4] or 0))
      if type(a[ix]) == "number" and type(a[iy]) == "number" then
        S.scales[k] = { panel = panel, base = a[ix] }
        local spread = S.shrunk[k]
        if spread ~= nil then
          a[ix], a[iy] = a[ix] * spread, a[iy] * spread
        end
      end
      return nxt(id, layer, unpack(a, 1, a.n))
    end, L.OWNER .. ".spread", { menu = true })
  end

  --- Advanced: VRFW.card_layout.spread(mod, config): spreads the overlapping pitch cards of every formation the game draws
  --- (CalcFormationIconPosition) apart, with the tunables of mod `mod`'s options.toml [config.<config>] (gap,
  --- smallest_scale, scale_step, margin_side, margin_top, margin_bottom), the pitch layers of VRFW's
  --- [config.formation_pitch] and the card size of the card layout's marks. The first call wins. Safe at load.
  function L.spread(mod, config)
    if type(mod) ~= "string" or type(config) ~= "string" then
      return false, "VRFW.card_layout.spread(mod, config): two strings expected"
    end
    if S.source ~= nil then
      return S.source.mod == mod and S.source.config == config, "the spread already reads " .. S.source.mod
    end
    S.source = { mod = mod, config = config }
    wrap_placement()
    hook_pitch_layers()
    return true
  end

  --- Advanced: Forgets the size marks of `layer` (a layer made again with another object).
  function L.forget(layer)
    L.by_layer[layer] = nil
  end
end
