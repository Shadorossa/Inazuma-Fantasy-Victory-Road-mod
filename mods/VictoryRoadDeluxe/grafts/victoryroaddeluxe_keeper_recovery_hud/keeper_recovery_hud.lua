-- ===== EVT VictoryRoadDeluxe keeper recovery hud BEGIN =====
-- Recoverable keeper damage and the keeper barrier on the scoreboard (soccer_constant_menu, soccer_battle_constant_menu).
-- Four copies of the retail keeper bar layer (Features/KeeperRecovery/keeper_recovery_hud.toml), only their fills
-- shown, each over the one before: trail (red, the permanent part of a hit draining in 0.3 s), solid (the bar at its
-- level, so the trail shows only above it), soft (50 % alpha, the bar level plus the recoverable part), base (plain, up
-- to the barrier line). While a side's barrier stands, the retail fill, solid and soft of that side are tinted bronze
-- and base covers the bar up to the line: the bronze shows only between the line and the bar. A broken barrier takes
-- the tint and base away for the rest of the match. Each copy draws both sides through the retail rate groups
-- gauge_self (own) / gauge_enemy (rival), bound on each copy as the retail layer setup binds them on the retail bar (a
-- copy is not the retail layer: the game's setup skips it). The state comes from the menu feed VRFW.keeper_recovery
-- (docs/framework/keeper-recovery.md), sent only at a hit, a flow start or end, a give-back and a kick-off; the trail
-- and the pulse run here. Idle frames ask the game nothing.

-- one local for the whole block (the chunk's local budget is shared)
local keeper_recovery_hud = {
  FEED = "VRFW.keeper_recovery",
  FEED_FIELDS = 8,                   -- per side: share, bar, before, flowing, conversions, hits, barrier, line
  KEEPER_BARS = @crc:soccer00_01_kp_scoreboard_kp@,
  LAYERS = {
    trail = @crc:victoryroaddeluxe_keeper_recovery_trail@,
    solid = @crc:victoryroaddeluxe_keeper_recovery_solid@,
    soft = @crc:victoryroaddeluxe_keeper_recovery_soft@,
    base = @crc:victoryroaddeluxe_keeper_recovery_base@,
  },
  ORDER = {"trail", "solid", "soft", "base"},
  BARRIER_TINTED = {"solid", "soft"}, -- the copies tinted bronze on a side whose barrier stands (with the retail fill)
  GROUPS = {@crc:gauge_self@, @crc:gauge_enemy@},     -- per side (1 own, 2 rival)
  -- every mesh of the copies but the two fills
  HIDDEN_MESHES = {
    @crc:_keeper_hp_base01_s@, @crc:_keeper_hp_base02_s@,
    @crc:_icon_tired01_01@, @crc:_icon_tired01_02@, @crc:_icon_tired01_03@, @crc:_icon_tired01_04@, @crc:_icon_tired01_05@,
    @crc:_icon_tired02_01@, @crc:_icon_tired02_02@, @crc:_icon_tired02_03@, @crc:_icon_tired02_04@, @crc:_icon_tired02_05@,
  },
  FILL_MATERIALS = {@crc:keeper_hp_gauge01_s_mat_01@, @crc:keeper_hp_gauge02_s_mat_01@},
  TRAIL_RGB = {1.0, 0.18, 0.15},
  FLASH_RGB = {1.0, 1.0, 1.0},
  BARRIER_RGB = {0.85, 0.55, 0.25},  -- the bronze of a standing barrier
  PLAIN_RGB = {1.0, 1.0, 1.0},       -- a fill's own colour
  SOFT_ALPHA = 0.5,
  GLOW_ALPHA = 0.25,                 -- added to SOFT_ALPHA at the top of a pulse while the part flows back
  GLOW_SECONDS = 0.8,                -- one pulse
  TRAIL_SECONDS = 0.3,
  FLASH_SECONDS = 0.12,
  -- Frames after a show in which the meshes are set up again: a show (CMND_SET_LAYER_VISIBLE) plays the layer's open
  -- animation, which shows the hidden meshes again, and the game gives no event for its end (OnOpenEndLayer comes only
  -- with an open). Counted only while a copy was just shown; an idle frame runs none of it.
  SETUP_FRAMES = 10,
  EPSILON = 0.001,
  -- run state
  listened = false,                  -- the feed subscription was asked (once per VM)
  dirty = false,                     -- the feed brought news the layers do not show yet
  animating = false,                 -- a trail, a flash, a pulse or a mesh setup runs: the next frames draw
  ready = false,                     -- the layers are open and set up
  opening = false,
  sides = {{share = 0}, {share = 0}}, -- per side: share, bar, flowing, hits, conversions, trail_from, trail_t, flash_t, barrier, line
  tints = {},                        -- per side: the tint sent to the retail fill ("barrier" / "plain")
  shown = {},                        -- per layer: shown or not
  rates = {},                        -- per layer: {own, rival} last rates sent
  colour = nil,                      -- the trail tint sent ("trail" / "flash")
  alpha = nil,                       -- the soft alpha sent
  setup = {},                        -- per layer: frames of mesh setup left
  clock = 0,
  why = nil,
}

local KeeperRecoveryHud = {}         -- this block's functions

function KeeperRecoveryHud.Log(...)
  keeper_recovery_hud.logger = keeper_recovery_hud.logger or VRFW.logger.new("keeper_recovery_hud", VRFW.logger.FEW_LINES)
  keeper_recovery_hud.logger(...)
end

-- the step's state, one line per change
function KeeperRecoveryHud.Why(why)
  if keeper_recovery_hud.why ~= why then
    keeper_recovery_hud.why = why
    KeeperRecoveryHud.Log("step", why)
  end
end

function KeeperRecoveryHud.Menu(...)
  return VRFW.host.menu_command(...)
end

-- this frame's seconds
function KeeperRecoveryHud.FrameSeconds()
  local s = VRFW.host.command(VRFW.commands.FRAME_SECONDS)
  if type(s) == "number" and s > 0 and s < 0.25 then
    return s
  end
  return 1 / 60
end

-- One side's news from the feed: a new hit starts its trail (a converted part its flash).
function KeeperRecoveryHud.Heard(side, share, bar, before, flowing, conversions, hits, barrier, line)
  local s = keeper_recovery_hud.sides[side]
  if s.hits == nil then
    -- the first news this VM hears: no trail for hits before it
    s.hits, s.conversions = hits, conversions
  elseif hits ~= s.hits then
    -- a converted part flashes from the old top of the recoverable part, a plain hit trails from the old bar level
    local from = before
    if conversions ~= s.conversions then
      from = from + (s.share or 0)
      s.flash_t = 0
    end
    s.trail_from, s.trail_t = math.min(1, from), 0
    s.hits, s.conversions = hits, conversions
  end
  s.share, s.bar, s.flowing = share, bar, flowing == 1
  s.barrier, s.line = barrier == 1, line or 0
end

-- The feed's delivery: per side (own, rival) share, bar, before, flowing, conversions, hits, barrier, line.
function KeeperRecoveryHud.Feed(...)
  local h = keeper_recovery_hud
  local v = {...}
  for side = 1, 2 do
    local i = (side - 1) * h.FEED_FIELDS
    if type(v[i + 6]) == "number" then
      KeeperRecoveryHud.Heard(side, v[i + 1], v[i + 2], v[i + 3], v[i + 4], v[i + 5], v[i + 6], v[i + 7], v[i + 8])
    end
  end
  h.dirty = true
end

-- Subscribes this VM to the feed once.
function KeeperRecoveryHud.Listen()
  local h = keeper_recovery_hud
  h.listened = true
  if not VRFW.menu_event.listen(h.FEED, "VictoryRoadDeluxe.keeper_recovery_hud", KeeperRecoveryHud.Feed) then
    KeeperRecoveryHud.Log("no menu feed reaches this menu: the keeper bar shows no recoverable damage")
  end
end

-- Hides every mesh of a copy but the fills, binds its rate groups (the rates kept are sent again: a bind starts the
-- group over); the trail's fills take their tint.
function KeeperRecoveryHud.Setup(name)
  local h = keeper_recovery_hud
  local layer = h.LAYERS[name]
  for _, mesh in ipairs(h.HIDDEN_MESHES) do
    KeeperRecoveryHud.Menu(@crc:CMND_SET_MESH_VISIBLE@, layer, mesh, false, 0)
  end
  local rates = h.rates[name] or {}
  for side, group in ipairs(h.GROUPS) do
    -- VRFW.commands.GROUP_RESET (layer, group, 0, instance) binds a MenuRateSetting group to its animation. The retail
    -- OnSetupSoccerConstantMenuLayer sends it (then the rate 1) only for soccer00_01_kp_scoreboard_kp; without it a
    -- copy's GROUP_RATE moves nothing and its fill stays empty (owner 2026-12-08: the recoverable part never showed)
    KeeperRecoveryHud.Menu(VRFW.commands.GROUP_RESET, layer, group, 0, 0)
    if rates[side] ~= nil then
      KeeperRecoveryHud.Menu(VRFW.commands.GROUP_RATE, layer, group, 0, rates[side], 0)
    end
  end
  if name == "trail" then
    local rgb = h.colour == "flash" and h.FLASH_RGB or h.TRAIL_RGB
    for _, material in ipairs(h.FILL_MATERIALS) do
      KeeperRecoveryHud.Menu(VRFW.commands.MATERIAL_COLOR, layer, 0, material, rgb[1], rgb[2], rgb[3])
    end
  elseif name == "soft" then
    KeeperRecoveryHud.Menu(@crc:CMND_SET_LAYER_MODEL_ALPHA@, layer, 0, 0, h.alpha or h.SOFT_ALPHA)
  end
  if name == "solid" or name == "soft" then
    for side = 1, 2 do
      KeeperRecoveryHud.Tint(layer, side, h.sides[side].barrier and "barrier" or "plain")
    end
  end
end

-- Tints side 1 (own) / 2 (rival) of a layer's fill: "barrier" bronze or "plain".
function KeeperRecoveryHud.Tint(layer, side, tint)
  local h = keeper_recovery_hud
  local rgb = tint == "barrier" and h.BARRIER_RGB or h.PLAIN_RGB
  KeeperRecoveryHud.Menu(VRFW.commands.MATERIAL_COLOR, layer, 0, h.FILL_MATERIALS[side], rgb[1], rgb[2], rgb[3])
end

-- Whether a side's retail fill carries the barrier tint now.
function KeeperRecoveryHud.Tinted()
  for side = 1, 2 do
    if keeper_recovery_hud.tints[side] == "barrier" then
      return true
    end
  end
  return false
end

-- The barrier's look of each side: the retail fill and the tinted copies, sent when a side's barrier changed.
function KeeperRecoveryHud.Barriers()
  local h = keeper_recovery_hud
  for side = 1, 2 do
    local tint = h.sides[side].barrier and "barrier" or "plain"
    if h.tints[side] ~= tint then
      h.tints[side] = tint
      KeeperRecoveryHud.Tint(h.KEEPER_BARS, side, tint)
      for _, name in ipairs(h.BARRIER_TINTED) do
        KeeperRecoveryHud.Tint(h.LAYERS[name], side, tint)
      end
    end
  end
end

-- Opens the three layers once; true when they are open and set up. The loading answer (CMND_IS_LOADING_LAYER) is
-- asked only while the layers open, on frames that draw (news or a running animation), never on an idle frame.
function KeeperRecoveryHud.Ready()
  local h = keeper_recovery_hud
  if h.ready then
    return true
  end
  local open = true
  for _, name in ipairs(h.ORDER) do
    if VRFW.host.layers.open(h.LAYERS[name]) ~= true then
      open = false
      if not h.opening then
        KeeperRecoveryHud.Menu(@crc:CMND_OPEN_LAYER_ARRAY@, h.LAYERS[name])
      end
    elseif KeeperRecoveryHud.Menu(@crc:CMND_IS_LOADING_LAYER@, h.LAYERS[name]) == true then
      open = false
    end
  end
  h.opening = true
  if not open then
    return false
  end
  for _, name in ipairs(h.ORDER) do
    KeeperRecoveryHud.Menu(@crc:CMND_SET_LAYER_VISIBLE@, h.LAYERS[name], 0, false)
    h.shown[name], h.rates[name], h.setup[name] = false, {}, 0
  end
  h.colour, h.alpha, h.tints = "trail", h.SOFT_ALPHA, {}
  for _, name in ipairs(h.ORDER) do
    KeeperRecoveryHud.Setup(name)
  end
  h.ready, h.opening = true, false
  KeeperRecoveryHud.Log("layers open and set up, rate groups bound")
  return true
end

-- Hides every copy (nothing to draw, the scoreboard closed).
function KeeperRecoveryHud.HideAll()
  local h = keeper_recovery_hud
  if not h.ready then
    return
  end
  for _, name in ipairs(h.ORDER) do
    if h.shown[name] then
      h.shown[name] = false
      KeeperRecoveryHud.Menu(@crc:CMND_SET_LAYER_VISIBLE@, h.LAYERS[name], 0, false)
    end
  end
end

-- Shows or hides a copy; a show sets its meshes up again for a few frames. True while a setup is left.
function KeeperRecoveryHud.Show(name, on)
  local h = keeper_recovery_hud
  if h.shown[name] ~= on then
    h.shown[name] = on
    KeeperRecoveryHud.Menu(@crc:CMND_SET_LAYER_VISIBLE@, h.LAYERS[name], 0, on)
    if on then
      h.setup[name] = h.SETUP_FRAMES
    end
  end
  if on and h.setup[name] > 0 then
    h.setup[name] = h.setup[name] - 1
    KeeperRecoveryHud.Setup(name)
  end
  return on and h.setup[name] > 0
end

-- Sets a copy's rate for side 1 (own) / 2 (rival) when it changed.
function KeeperRecoveryHud.Rate(name, side, rate)
  local h = keeper_recovery_hud
  rate = math.max(0, math.min(1, rate))
  local last = h.rates[name][side]
  if last == nil or math.abs(last - rate) > h.EPSILON then
    h.rates[name][side] = rate
    KeeperRecoveryHud.Menu(VRFW.commands.GROUP_RATE, h.LAYERS[name], h.GROUPS[side], 0, rate, 0)
  end
end

-- Whether a side draws something: a recoverable part, a running trail or a standing barrier.
function KeeperRecoveryHud.Wants()
  for _, s in ipairs(keeper_recovery_hud.sides) do
    if (s.share or 0) > 0 or s.trail_t ~= nil or s.barrier then
      return true
    end
  end
  return false
end

-- Draws the copies from the kept state; answers whether the next frame must draw again (an animation runs).
function KeeperRecoveryHud.Draw()
  local h = keeper_recovery_hud
  if not KeeperRecoveryHud.Wants() then
    KeeperRecoveryHud.HideAll()
    if KeeperRecoveryHud.Tinted() then
      -- the last standing barrier broke: the retail fill loses its tint once the scoreboard is back (the cached
      -- layer answer while it is closed, no game call in a quiet frame)
      if VRFW.host.layers.open(h.KEEPER_BARS, 0) ~= true then
        KeeperRecoveryHud.Why("barrier broken, keeper bars closed")
        return true
      end
      KeeperRecoveryHud.Barriers()
    end
    KeeperRecoveryHud.Why("nothing to draw")
    return false
  end
  if VRFW.host.layers.open(h.KEEPER_BARS, 0) ~= true then
    KeeperRecoveryHud.HideAll()
    -- the scoreboard closed (a save's cut-in, a match's end): the copies open again with it. A hit's news comes
    -- while the save's cut-in has the scoreboard closed, and the next news is the flow's start, seconds after the
    -- scoreboard is back: keep waiting for it here (the cached layer answer, no game call in a quiet frame) so the
    -- recoverable part and the trail show as soon as the bars are back, not only once the part flows.
    h.ready, h.opening = false, false
    KeeperRecoveryHud.Why("keeper bars closed")
    return true
  end
  if h.ready and VRFW.host.layers.open(h.LAYERS.base) ~= true then
    h.ready, h.opening = false, false
  end
  if not KeeperRecoveryHud.Ready() then
    KeeperRecoveryHud.Why("opening the layers")
    return true
  end
  local dt = KeeperRecoveryHud.FrameSeconds()
  h.clock = h.clock + dt
  local trail_on, soft_on, flowing, flash, base_on = false, false, false, false, false
  for side = 1, 2 do
    local s = h.sides[side]
    local bar = s.bar or 0
    local trail = bar
    if s.trail_t ~= nil then
      s.trail_t = s.trail_t + dt
      if s.flash_t ~= nil then
        s.flash_t = s.flash_t + dt
        if s.flash_t >= h.FLASH_SECONDS then
          s.flash_t = nil
        else
          flash = true
        end
      end
      -- the flash holds the trail at its top, then the trail drains to the bar
      local t = s.flash_t ~= nil and 0 or math.min(1, s.trail_t / h.TRAIL_SECONDS)
      trail = math.max(bar, s.trail_from - (s.trail_from - bar) * t)
      if t >= 1 then
        s.trail_t, s.trail_from = nil, nil
      else
        trail_on = true
      end
    end
    if (s.share or 0) > 0 then
      soft_on = true
      flowing = flowing or s.flowing
    end
    KeeperRecoveryHud.Rate("trail", side, trail)
    KeeperRecoveryHud.Rate("solid", side, bar)
    -- while the part flows back the game's bar rises under it and their sum stays: no news needed until the end
    KeeperRecoveryHud.Rate("soft", side, bar + (s.share or 0))
    -- base: plain up to the line of a standing barrier, so its bronze shows only above the line
    KeeperRecoveryHud.Rate("base", side, s.barrier and s.line or 0)
    base_on = base_on or s.barrier
  end
  KeeperRecoveryHud.Barriers()
  -- the trail's tint: white while a converted part flashes
  local colour = flash and "flash" or "trail"
  if h.colour ~= colour then
    h.colour = colour
    local rgb = flash and h.FLASH_RGB or h.TRAIL_RGB
    for _, material in ipairs(h.FILL_MATERIALS) do
      KeeperRecoveryHud.Menu(VRFW.commands.MATERIAL_COLOR, h.LAYERS.trail, 0, material, rgb[1], rgb[2], rgb[3])
    end
  end
  -- the soft part pulses while it flows back
  local alpha = h.SOFT_ALPHA
  if flowing then
    local phase = (h.clock % h.GLOW_SECONDS) / h.GLOW_SECONDS
    alpha = h.SOFT_ALPHA + h.GLOW_ALPHA * (0.5 - 0.5 * math.cos(phase * 2 * math.pi))
  end
  if h.alpha == nil or math.abs(h.alpha - alpha) > 0.01 then
    h.alpha = alpha
    KeeperRecoveryHud.Menu(@crc:CMND_SET_LAYER_MODEL_ALPHA@, h.LAYERS.soft, 0, 0, alpha)
  end
  local setting_up = KeeperRecoveryHud.Show("trail", trail_on)
  setting_up = KeeperRecoveryHud.Show("solid", trail_on) or setting_up
  setting_up = KeeperRecoveryHud.Show("soft", soft_on) or setting_up
  setting_up = KeeperRecoveryHud.Show("base", base_on) or setting_up
  KeeperRecoveryHud.Why(trail_on and "trail" or (flowing and "flowing back" or (soft_on and "recoverable shown" or "barrier shown")))
  return trail_on or flash or flowing or setting_up
end

-- One HUD frame: idle frames return at once; news from the feed or a running animation draws.
function KeeperRecoveryHud.Step()
  local h = keeper_recovery_hud
  if not h.listened then
    KeeperRecoveryHud.Listen()
  end
  if not (h.dirty or h.animating) then
    return
  end
  h.dirty = false
  h.animating = KeeperRecoveryHud.Draw()
end

-- Runs on the match HUD's frames.
@HUD_FRAME@
-- frame-calls: an idle frame returns on the dirty flag the feed VRFW.keeper_recovery sets; only news, a running trail / pulse or the scoreboard's return draws
VRFW.hud_frame.on(function() KeeperRecoveryHud.Step() end)
-- ===== EVT VictoryRoadDeluxe keeper recovery hud END =====
