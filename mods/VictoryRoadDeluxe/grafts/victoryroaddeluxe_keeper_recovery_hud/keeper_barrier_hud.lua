-- ===== EVT VictoryRoadDeluxe keeper barrier hud BEGIN =====
-- The keeper barrier on the scoreboard (soccer_constant_menu, soccer_battle_constant_menu): a small bronze bar at the
-- outer end of each keeper's row under the team plate, left of the user's bar and right of the rival's; the bar is
-- shortened by the layout to leave it the room (Features/KeeperRecovery/keeper_recovery_hud.toml). One sprite per look
-- (keeper_barrier_art.toml): full_NN = NN parts left, they go toward the keeper's bar; broken = empty and off; while it
-- comes back the lighter filling_NN and full_NN take turns. Placed from the keeper bar's locators through the VRFW
-- hud:quad kit (docs/framework/hud-quad.md). The state comes from the menu feed VRFW.keeper_recovery
-- (docs/framework/keeper-recovery.md): each side's fill and, while it fills, the seconds until it is full; the growth
-- between two news runs here. A quiet frame compares two numbers and asks the game nothing.
@HUD_QUAD@

local KeeperBarrierHud = {
  OWNER = "VictoryRoadDeluxe.keeper_barrier_hud",
  FEED = "VRFW.keeper_recovery",
  FEED_FIELDS = 8,                   -- per side; the last two are the barrier's: fill (-1 = none), seconds until full
  LAYER = @crc:victoryroaddeluxe_keeper_barrier@,
  KEEPER_BARS = @crc:soccer00_01_kp_scoreboard_kp@,
  OWN_BAR = @crc:_keeper_hp_base01_s@,  -- the own keeper bar's cell: its node stands at the cell's outer (left) end
  FRAME = @crc:_hp_base01@,
  SLOT = @crc:hp_base01@,
  ART = @BARRIER_ART@,
  listened = false,
  version = nil,                     -- the layer version the last update saw
  follow = 0,                        -- frames left to follow the scoreboard
  dirty = false,                     -- the feed brought news
  clock = 0,                         -- seconds of the blink
  asked_open = false,
  was_open = false,                  -- the last update saw the layer open
  -- per side (1 own, 2 rival): fill, full_in, and what its instance shows: ready, sprite, shown, placer
  sides = {{fill = -1, full_in = 0}, {fill = -1, full_in = 0}},
}

-- Logs the state of the drawing when it changes.
function KeeperBarrierHud.Say(state)
  if KeeperBarrierHud.said ~= state then
    KeeperBarrierHud.said = state
    KeeperBarrierHud.log = KeeperBarrierHud.log or VRFW.logger.new("keeper_barrier_hud", VRFW.logger.FEW_LINES)
    KeeperBarrierHud.log(state)
  end
end

-- The feed's delivery.
function KeeperBarrierHud.Feed(...)
  local v = {...}
  for side, s in ipairs(KeeperBarrierHud.sides) do
    local last = side * KeeperBarrierHud.FEED_FIELDS
    if type(v[last]) == "number" then
      s.fill, s.full_in = v[last - 1], v[last]
    end
  end
  KeeperBarrierHud.dirty = true
end

-- The atlas came in: the next frame draws.
function KeeperBarrierHud.Redraw()
  KeeperBarrierHud.dirty = true
end

-- The paint at each setup of an instance (its setup puts the layout's defaults back): hidden, its frame quad on.
function KeeperBarrierHud.SetUp(layer, instance)
  local s = layer == KeeperBarrierHud.LAYER and KeeperBarrierHud.sides[instance + 1] or nil
  if s == nil then
    return
  end
  s.ready, s.sprite, s.shown = true, nil, false
  KeeperBarrierHud.was_open = false
  s.placer = VRFW.hud_quad.new(layer, instance, KeeperBarrierHud.FRAME, VRFW.hud_quad.STAMINA_FRAME)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, instance, false)
  VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, layer, KeeperBarrierHud.FRAME, true, instance)
  KeeperBarrierHud.version = nil
end

function KeeperBarrierHud.Visible(side, on)
  local s = KeeperBarrierHud.sides[side]
  if s.ready and s.shown ~= on then
    s.shown = on
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, KeeperBarrierHud.LAYER, side - 1, on)
  end
end

-- The sprite of a side's barrier now.
function KeeperBarrierHud.Look(side)
  local s, art = KeeperBarrierHud.sides[side], KeeperBarrierHud.ART
  local letter = art.sides[side].letter
  local filling = s.full_in > 0
  if s.fill <= 0 and not filling then
    return string.format(art.broken, letter)
  end
  -- a barrier with something left never looks empty, one that lacks something never looks full
  local parts = math.max(filling and 0 or 1, math.floor(s.fill * art.steps))
  local light = filling and (parts == 0 or KeeperBarrierHud.clock % (2 * art.blink_seconds) < art.blink_seconds)
  return string.format(light and art.filling or art.full, letter, parts)
end

-- Sets the sprite of each side whose look changed.
function KeeperBarrierHud.Paint()
  for side, s in ipairs(KeeperBarrierHud.sides) do
    if s.ready and s.fill >= 0 then
      local sprite = KeeperBarrierHud.Look(side)
      if s.sprite ~= sprite then
        s.sprite = sprite
        VRFW.host.menu_command(VRFW.commands.SET_SPRITE, KeeperBarrierHud.LAYER, VRFW.crc32(KeeperBarrierHud.ART.atlas),
          VRFW.crc32(sprite), KeeperBarrierHud.SLOT, 0, side - 1)
      end
    end
  end
end

-- The outer end of the keeper bars, layout units from each side's locator (own, rival; the rival's bar is the own one's
-- mirror), read from the game's layout of the open scoreboard; nil while the game gives no position.
function KeeperBarrierHud.BarEnds(own_x, board)
  local bar_x = VRFW.hud_quad.global(KeeperBarrierHud.KEEPER_BARS, 0, KeeperBarrierHud.OWN_BAR)
  if bar_x == nil then
    return nil
  end
  local outer = (bar_x - own_x) / board
  return outer, -outer
end

-- Places and shows the bars beside the open scoreboard, or hides them; false while the next frame must go on.
function KeeperBarrierHud.Update()
  local H, art = KeeperBarrierHud, KeeperBarrierHud.ART
  if H.sides[1].fill < 0 and H.sides[2].fill < 0 then  -- no barrier in this match
    H.Say("no barrier in this match")
    for side = 1, #H.sides do
      H.Visible(side, false)
    end
    return true
  end
  local own_x, own_y, rival_x, rival_y, board = VRFW.hud_quad.scoreboard()
  local own_end, rival_end = nil, nil
  if board ~= nil then
    own_end, rival_end = H.BarEnds(own_x, board)
  end
  if own_end == nil then
    H.Say("scoreboard closed or without a place")
    for side = 1, #H.sides do
      H.Visible(side, false)
    end
    -- closed, the scoreboard's opening is a layer change that wakes this up again; open but not placed yet (its
    -- layer still loads at the kick-off), keep following it: before, this counted as done and the barrier waited for
    -- the first shot's news to show (owner 2026-12-15: «se dibujan más tarde»)
    return VRFW.host.layers.open(H.KEEPER_BARS, 0) ~= true
  end
  if VRFW.host.layers.open(H.LAYER, 0) ~= true then
    -- only a layer that was open is forgotten: a setup runs frames before its layer counts as open (the HUD opens it
    -- itself at the kick-off), and what SetUp made must stay
    if H.was_open then
      H.was_open = false
      for _, s in ipairs(H.sides) do
        s.ready, s.shown, s.placer = false, false, nil
      end
    end
    H.Say("opening its layer")
    if not H.asked_open then
      H.asked_open = true
      VRFW.host.menu_command(@crc:CMND_OPEN_LAYER_ARRAY@, H.LAYER)
    end
    return false
  end
  H.asked_open, H.was_open = false, true
  if VRFW.host.menu_command(@crc:CMND_IS_LOADING_LAYER@, H.LAYER) == true then
    H.Say("its layer loads")
    return false
  end
  -- the game drops a sprite asked of an atlas that is not in yet: at the kick-off the bar kept no picture until the
  -- HUD opened again (owner 2026-12-15); its arrival draws again
  if not VRFW.paint.texture_in(art.atlas) and not VRFW.paint.texture(art.atlas, H.OWNER, H.Redraw) then
    H.Say("waiting for its picture")
    return true
  end
  H.Paint()
  local done = true
  -- each cell's left edge from its locator: the own one ends `gap` short of its (shortened) bar's outer end, the
  -- rival's starts `gap` past it; then both go `outward` further out, past where the retail bar ended
  local away = art.gap + art.outward
  local lefts = {own_end - away - art.width, rival_end + away}
  for side, anchor in ipairs({{own_x, own_y}, {rival_x, rival_y}}) do
    local s = H.sides[side]
    if s.fill < 0 then
      H.Visible(side, false)
    elseif s.ready and s.placer:probe() and s.placer:place(anchor[1], anchor[2], board, lefts[side], art.top, art.width, art.height) then
      H.Visible(side, true)
    else
      done = false
    end
  end
  H.Say(done and "shown" or "measuring its place")
  return done
end

-- The growth of the sides that fill since the last frame; whether one does.
function KeeperBarrierHud.Grow()
  local H = KeeperBarrierHud
  if H.sides[1].full_in <= 0 and H.sides[2].full_in <= 0 then
    return false
  end
  local dt = VRFW.host.command(VRFW.commands.FRAME_SECONDS)
  if type(dt) ~= "number" or dt <= 0 or dt > 0.25 then
    dt = 1 / 60
  end
  H.clock = H.clock + dt
  for _, s in ipairs(H.sides) do
    if s.full_in > 0 then
      local step = math.min(dt, s.full_in)
      s.fill = s.fill + (1 - s.fill) * step / s.full_in
      s.full_in = s.full_in - step
    end
  end
  return true
end

-- One HUD frame: a layer change or news draws, a filling barrier grows, else nothing.
function KeeperBarrierHud.Step()
  local H = KeeperBarrierHud
  if not H.listened then
    H.listened = true
    if not VRFW.menu_event.listen(H.FEED, H.OWNER, H.Feed) then
      H.Say("no menu feed reaches this menu: no keeper barrier is drawn")
    end
  end
  local version = VRFW.host.layers.version()
  if version == nil or version ~= H.version or H.dirty then
    H.version, H.dirty = version, false
    H.follow = H.ART.follow_frames
  end
  local grew = H.Grow()
  if H.follow > 0 then
    H.follow = H.follow - 1
    if not H.Update() then
      H.follow = math.max(H.follow, 1)
    end
    H.version = VRFW.host.layers.version()
  elseif grew then
    H.Paint()
  end
end

@PAINT_EVERY@
paint_every_when_loaded(KeeperBarrierHud.OWNER, KeeperBarrierHud.SetUp)

-- Runs on the match HUD's frames.
@HUD_FRAME@
-- frame-calls: a quiet frame returns on the kept layer version and the dirty flag the feed VRFW.keeper_recovery sets; only news, a layer change and a filling barrier draw
VRFW.hud_frame.on(KeeperBarrierHud.Step)
-- ===== EVT VictoryRoadDeluxe keeper barrier hud END =====
