-- lua_patch.scope: lazy
-- VRFW.attach_guide: the match command menu's button guides (L2 «¡Subid!», dash, cancel, catch...) as one mechanism
-- (docs/framework/attach-guide.md). The engine sets each guide every frame through the retail SetXxxButtonGuideStatus,
-- which all end in SetAttachButtonGuideStatus(layer, instance, visible, gray, area); this piece wraps that one funnel
-- (in the VM, once, at the first registration). A mod changes what a guide shows (override, hide) or hangs a layer of
-- its own on a guide (follow): the layer shows, hides and greys in the frame the game shows, hides or greys the guide,
-- with menu commands only on a change. Followers follow the game's own request, before any override.
if VRFW.attach_guide == nil then
  local G = {
    FUNNEL = "SetAttachButtonGuideStatus",
    OWNER = "VRFW.attach_guide",
    guides = {},       -- "<layer>:<instance>" -> { overrides = {}, followers = {}, game = { visible, gray, area } | nil }
    followers = {},    -- "<layer>:<instance>" of a follower -> its record
    wrapped = false,
  }
  VRFW.attach_guide = G

  local log
  local function Log(...)
    log = log or VRFW.logger.new(G.OWNER)
    log(...)
  end

  local function key_of(layer, instance)
    return tostring(layer) .. ":" .. tostring(instance or 0)
  end

  -- The record of a guide (layer crc, instance), made on first use.
  local function guide(layer, instance)
    local key = key_of(layer, instance)
    local g = G.guides[key]
    if g == nil then
      g = { overrides = {}, followers = {}, game = nil }
      G.guides[key] = g
    end
    return g
  end

  local function menu(...)
    return VRFW.host.menu_command(...)
  end

  -- The follower's state for the game's request `game` (nil = not asked yet): shown, grey; layer commands only on a change.
  local function apply(f, game)
    local shown = game ~= nil and game.visible == true
    if shown and f.gate ~= nil then
      local ok, allowed = pcall(f.gate)
      if not ok then
        Log("gate of", tostring(f.layer), "failed:", tostring(allowed))
      end
      shown = ok and allowed == true
    end
    if shown ~= f.shown then
      f.shown = shown
      menu(VRFW.commands.SET_LAYER_VISIBLE, f.layer, f.instance, shown)
      if f.on_change ~= nil then
        local ok, err = pcall(f.on_change, shown)
        if not ok then Log("on_change of", tostring(f.layer), "failed:", tostring(err)) end
      end
    end
    if shown and f.gray_mesh ~= nil then
      local gray = game.gray == true
      if gray ~= f.gray then
        f.gray = gray
        menu(VRFW.commands.SET_MESH_VISIBLE, f.layer, f.gray_mesh, gray, f.instance)
      end
    end
  end

  -- The funnel's wrapper: the followers hear the game's request when it changes, then the overrides change what the
  -- guide itself shows, in registration order.
  local function status(nxt, layer, instance, visible, gray, area)
    local g = G.guides[key_of(layer, instance)]
    if g == nil then
      return nxt(layer, instance, visible, gray, area)
    end
    local game = g.game
    if game == nil or game.visible ~= visible or game.gray ~= gray or game.area ~= area then
      game = { visible = visible, gray = gray, area = area }
      g.game = game
      for _, f in ipairs(g.followers) do
        apply(f, game)
      end
    end
    for _, o in ipairs(g.overrides) do
      local ok, v, gr, a = pcall(o.fn, visible, gray, area)
      if ok then
        visible, gray, area = v, gr, a
      else
        Log("override", o.owner, "failed:", tostring(v))
      end
    end
    return nxt(layer, instance, visible, gray, area)
  end

  local function wrap()
    if G.wrapped then return true end
    local ok, why = VRFW.host.wrap_once(G.FUNNEL, G.OWNER, status)
    if not ok then
      Log("not wrapped:", tostring(why))
      return false
    end
    G.wrapped = true
    return true
  end

  --- VRFW.attach_guide.override(layer, instance, owner, fn): fn(visible, gray, area) -> visible, gray, area changes what
  --- the guide (layer crc, instance) shows, every time the game sets it; the same owner replaces its function. Returns
  --- true, or false when this menu has no button guides.
  function G.override(layer, instance, owner, fn)
    if type(fn) ~= "function" or type(owner) ~= "string" then
      Log("override(layer, instance, owner, fn): a string owner and a function expected")
      return false
    end
    if not wrap() then return false end
    local list = guide(layer, instance).overrides
    for _, o in ipairs(list) do
      if o.owner == owner then
        o.fn = fn
        return true
      end
    end
    list[#list + 1] = { owner = owner, fn = fn }
    return true
  end

  --- VRFW.attach_guide.hide(layer, instance, owner): the guide never shows (its followers still follow the game).
  function G.hide(layer, instance, owner)
    return G.override(layer, instance, owner, function(_, gray, area)
      return false, gray, area
    end)
  end

  --- VRFW.attach_guide.follow(own_layer, own_instance, opts): hangs own_layer on the guide opts.guide (crc), instance
  --- opts.guide_instance (0): it shows while the game shows that guide and opts.gate() (optional, asked only when the
  --- game's request changes or on refresh) answers true; opts.gray_mesh (crc, optional) mirrors the guide's grey;
  --- opts.on_change(shown) hears each show and hide. A second call for the same layer replaces it. Returns true, or false
  --- when this menu has no button guides.
  function G.follow(own_layer, own_instance, opts)
    if type(opts) ~= "table" or type(opts.guide) ~= "number" then
      Log("follow(layer, instance, opts): opts.guide (a layer crc) expected")
      return false
    end
    if not wrap() then return false end
    own_instance = own_instance or 0
    local own_key = key_of(own_layer, own_instance)
    local old = G.followers[own_key]
    if old ~= nil then
      local list = old.target.followers
      for i = #list, 1, -1 do
        if list[i] == old then table.remove(list, i) end
      end
    end
    local target = guide(opts.guide, opts.guide_instance or 0)
    local f = {
      layer = own_layer, instance = own_instance, target = target,
      gate = opts.gate, gray_mesh = opts.gray_mesh, on_change = opts.on_change,
      shown = old ~= nil and old.shown or nil, gray = nil,
    }
    G.followers[own_key] = f
    target.followers[#target.followers + 1] = f
    apply(f, target.game)
    return true
  end

  --- VRFW.attach_guide.refresh(own_layer, own_instance[, reset]): asks the follower's gate again (its policy changed);
  --- with reset, the layer was set up again (hidden by its owner), so its state is sent again.
  function G.refresh(own_layer, own_instance, reset)
    local f = G.followers[key_of(own_layer, own_instance)]
    if f == nil then return false end
    if reset then
      f.shown, f.gray = false, nil
    end
    apply(f, f.target.game)
    return true
  end
end
