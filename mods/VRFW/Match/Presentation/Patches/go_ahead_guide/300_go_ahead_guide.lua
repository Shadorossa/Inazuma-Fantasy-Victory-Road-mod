--- Internal: table of the go-ahead guide hooks.
VRFW.go_ahead_guide = VRFW.go_ahead_guide or {}
do
  local C = {
    GUIDE_STATE = VRFW.commands.VRFW_RULE_GO_AHEAD_GUIDE,  -- CMND_VRFW_RULE_GO_AHEAD_GUIDE () -> sprite, grey
    LOG = VRFW.commands.VRFW_LOG,         -- CMND_VRFW_LOG
  }
  local GUIDE = VRFW.name_ids.soccer08_17_go_ahead_guide
  local RETAIL_SPRITE = VRFW.menu_keys.GO_AHEAD_GUIDE_SPRITE
  local state = { shown = 0, active = false, logged = {} }

  -- the state VRFW.hud.go_ahead_guide set: the sprite (0 = the game's guide) and whether it is drawn grey
  local function guide_state()
    local sprite, gray = VRFW.host.command(C.GUIDE_STATE)
    if type(sprite) ~= "number" then
      return 0, false
    end
    return sprite, gray == true
  end

  -- put `sprite` (0 = the retail one) on the guide's word mesh, once per change
  local function show(sprite)
    if sprite == state.shown or type(SwapTextureAttachButtonGuide) ~= "function" then
      return
    end
    state.shown = sprite
    pcall(SwapTextureAttachButtonGuide, GUIDE, 0, sprite ~= 0 and sprite or RETAIL_SPRITE)
    if not state.logged[sprite] then
      state.logged[sprite] = true
      VRFW.host.command(C.LOG, "VRFW go_ahead_guide sprite", string.format("%.0f", sprite))
    end
  end

  local set = SetGoAheadButtonGuideStatus
  if type(set) == "function" and VRFW.go_ahead_guide.status ~= set then
    --- Internal: wrapped status function (visible, gray, area); marks the guide active while the sprite flag is set.
    VRFW.go_ahead_guide.status = function(visible, gray, area)
      local sprite, sprite_gray = guide_state()
      state.active = sprite ~= 0 and not visible and gray == true
      if state.active then
        show(sprite)
        return set(true, sprite_gray, area)
      end
      if visible then
        show(0)
      end
      return set(visible, gray, area)
    end
    SetGoAheadButtonGuideStatus = VRFW.go_ahead_guide.status
  end

  local gauge = UpdateGoAheadRecastGauge
  if type(gauge) == "function" and VRFW.go_ahead_guide.gauge ~= gauge then
    --- Internal: wrapped gauge function (visible, rate); hides the gauge while the guide is active.
    VRFW.go_ahead_guide.gauge = function(visible, rate)
      if state.active then
        return gauge(false, 0)
      end
      return gauge(visible, rate)
    end
    UpdateGoAheadRecastGauge = VRFW.go_ahead_guide.gauge
  end

  local texture = UpdateTextureAttachButtonGuide
  if type(texture) == "function" and VRFW.go_ahead_guide.texture ~= texture then
    --- Internal: wrapped texture function (layer, ...); adjusts the guide layer's texture.
    VRFW.go_ahead_guide.texture = function(layer, ...)
      local r = table.pack(texture(layer, ...))
      if layer == GUIDE then
        state.shown = 0
      end
      return table.unpack(r, 1, r.n)
    end
    UpdateTextureAttachButtonGuide = VRFW.go_ahead_guide.texture
  end
end
