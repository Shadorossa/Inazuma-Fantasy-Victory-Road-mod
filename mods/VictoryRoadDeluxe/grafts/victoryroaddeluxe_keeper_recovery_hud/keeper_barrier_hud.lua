-- ===== EVT VictoryRoadDeluxe keeper barrier hud BEGIN =====
-- The keeper barrier on the scoreboard (soccer_constant_menu, soccer_battle_constant_menu): a small bronze bar at the
-- outer end of each keeper's row under the team plate, left of the user's bar and right of the rival's; the bar is
-- shortened by the layout to leave it the room (Features/KeeperRecovery/keeper_recovery_hud.toml). Two layers per side
-- (keeper_barrier_art.toml): the back one draws the empty bar (broken = empty and off); the fill one above it draws the
-- full bar cut to the barrier's level by VRFW.sprite_clip (docs/framework/sprite-clip.md), growing from the end toward
-- the keeper's bar; while it comes back the lighter filling look and the full one take turns. Placed from the keeper
-- bar's locators through the VRFW hud:quad kit (docs/framework/hud-quad.md). The state comes from the menu feed
-- VRFW.keeper_recovery (docs/framework/keeper-recovery.md): each side's fill and, while it fills, the seconds until it
-- is full; the growth between two news runs here. A quiet frame compares two numbers and asks the game nothing; the
-- fill's cut and place change only when its shown pixels change.
@HUD_QUAD@
@SPRITE_CLIP@

local KeeperBarrierHud = {
  OWNER = "VictoryRoadDeluxe.keeper_barrier_hud",
  FEED = "VRFW.keeper_recovery",
  FEED_FIELDS = 8,                   -- per side; the last two are the barrier's: fill (-1 = none), seconds until full
  LAYERS = {back = @crc:victoryroaddeluxe_keeper_barrier@, fill = @crc:victoryroaddeluxe_keeper_barrier_fill@},
  KEEPER_BARS = @crc:soccer00_01_kp_scoreboard_kp@,
  OWN_BAR = @crc:_keeper_hp_base01_s@,  -- the own keeper bar's cell: its node stands at the cell's outer (left) end
  FRAME = @crc:_hp_base01@,
  SLOT = @crc:hp_base01@,
  ART = @BARRIER_ART@,
  listened = false,
  clip = nil,                        -- the fills' cuts (VRFW.sprite_clip clipper), made on the first frame
  version = nil,                     -- the layer version the last update saw
  follow = 0,                        -- frames left to follow the scoreboard
  dirty = false,                     -- the feed brought news
  moved = false,                     -- a fill's cut changed: its quad is placed again
  clock = 0,                         -- seconds of the blink
  asked_open = {},
  was_open = false,                  -- the last update saw the layers open
  -- per side (1 own, 2 rival): fill, full_in, the fill's shown fraction, and per layer what its instance shows:
  -- ready, sprite, shown, placer
  sides = {{fill = -1, full_in = 0, back = {}, front = {}}, {fill = -1, full_in = 0, back = {}, front = {}}},
}

-- The layer name of each side table's part.
KeeperBarrierHud.PART_LAYER = {back = KeeperBarrierHud.LAYERS.back, front = KeeperBarrierHud.LAYERS.fill}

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

-- The atlas came in (again): its data holds every rectangle whole, the next frame cuts and draws.
function KeeperBarrierHud.Redraw()
  KeeperBarrierHud.clip:forget(VRFW.crc32(KeeperBarrierHud.ART.atlas))
  for _, s in ipairs(KeeperBarrierHud.sides) do
    s.back.sprite, s.front.sprite, s.frac = nil, nil, nil
  end
  KeeperBarrierHud.dirty = true
end

-- The paint at each setup of an instance (its setup puts the layout's defaults back): hidden, its frame quad on.
function KeeperBarrierHud.SetUp(layer, instance)
  local H = KeeperBarrierHud
  local s = H.sides[instance + 1]
  if s == nil then
    return
  end
  for part, id in pairs(H.PART_LAYER) do
    if layer == id then
      s[part] = {ready = true, shown = false, placer = VRFW.hud_quad.new(layer, instance, H.FRAME, VRFW.hud_quad.STAMINA_FRAME)}
      if part == "front" then
        s.frac = nil
      end
      H.was_open = false
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, instance, false)
      VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, layer, H.FRAME, true, instance)
      H.version = nil
    end
  end
end

-- Shows or hides a side's part (back / front) when that changes.
function KeeperBarrierHud.Visible(side, part, on)
  local p = KeeperBarrierHud.sides[side][part]
  if p.ready and p.shown ~= on then
    p.shown = on
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, KeeperBarrierHud.PART_LAYER[part], side - 1, on)
  end
end

-- Sets a part's sprite; `again` = its rectangle was cut anew (the mesh is built again from it).
function KeeperBarrierHud.Sprite(side, part, sprite, again)
  local p = KeeperBarrierHud.sides[side][part]
  if p.ready and (again or p.sprite ~= sprite) then
    p.sprite = sprite
    VRFW.host.menu_command(VRFW.commands.SET_SPRITE, KeeperBarrierHud.PART_LAYER[part], VRFW.crc32(KeeperBarrierHud.ART.atlas),
      VRFW.crc32(sprite), KeeperBarrierHud.SLOT, 0, side - 1)
  end
end

-- A side's looks now: the back sprite, the fill sprite (nil = none) and the fill's share.
function KeeperBarrierHud.Look(side)
  local s, art = KeeperBarrierHud.sides[side], KeeperBarrierHud.ART
  local letter = art.sides[side].letter
  local filling = s.full_in > 0
  if s.fill <= 0 and not filling then
    return string.format(art.broken, letter), nil, 0
  end
  if s.fill <= 0 then
    return string.format(art.empty, letter), nil, 0
  end
  local light = filling and KeeperBarrierHud.clock % (2 * art.blink_seconds) < art.blink_seconds
  return string.format(art.empty, letter), string.format(light and art.filling or art.full, letter), s.fill
end

-- Sets the sprites of each side whose look changed and cuts its fill; a changed cut asks a new placement.
function KeeperBarrierHud.Paint()
  local H, art = KeeperBarrierHud, KeeperBarrierHud.ART
  for side, s in ipairs(H.sides) do
    if s.fill >= 0 then
      local back, front, share = H.Look(side)
      H.Sprite(side, "back", back, false)
      if front == nil then
        s.frac = 0
        H.Visible(side, "front", false)
      elseif s.front.ready then
        local look = art.sides[side]
        local frac, cut = H.clip:set(VRFW.crc32(art.atlas), VRFW.crc32(front), share,
          {keep = look.keep, lead = look.lead, tail = look.tail, name = front})
        -- a sprite the loader cannot cut keeps the bar's last look (the reason is in loader.log)
        if frac ~= nil then
          H.Sprite(side, "front", front, cut)
          if frac ~= s.frac then
            s.frac, H.moved = frac, true
          end
        end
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

-- Hides every part and forgets the cuts (the rectangles back whole).
function KeeperBarrierHud.HideAll()
  for side = 1, #KeeperBarrierHud.sides do
    KeeperBarrierHud.Visible(side, "back", false)
    KeeperBarrierHud.Visible(side, "front", false)
  end
end

-- Whether both layers are open and loaded; asks their opening once while they are not.
function KeeperBarrierHud.LayersOpen()
  local H = KeeperBarrierHud
  local open = true
  for _, layer in pairs(H.LAYERS) do
    if VRFW.host.layers.open(layer, 0) ~= true then
      open = false
      if not H.asked_open[layer] then
        H.asked_open[layer] = true
        VRFW.host.menu_command(@crc:CMND_OPEN_LAYER_ARRAY@, layer)
      end
    end
  end
  if not open then
    -- only a layer that was open is forgotten: a setup runs frames before its layer counts as open (the HUD opens it
    -- itself at the kick-off), and what SetUp made must stay
    if H.was_open then
      H.was_open = false
      H.clip:restore_all()
      for _, s in ipairs(H.sides) do
        s.back, s.front, s.frac = {}, {}, nil
      end
    end
    H.Say("opening its layers")
    return false
  end
  H.asked_open, H.was_open = {}, true
  for _, layer in pairs(H.LAYERS) do
    if VRFW.host.menu_command(@crc:CMND_IS_LOADING_LAYER@, layer) == true then
      H.Say("its layers load")
      return false
    end
  end
  return true
end

-- Places a side's part, `left` and `width` its cell's; true once it stands there.
function KeeperBarrierHud.Place(side, part, anchor, board, left, width)
  local p, art = KeeperBarrierHud.sides[side][part], KeeperBarrierHud.ART
  return p.ready and p.placer:probe() and p.placer:place(anchor[1], anchor[2], board, left, art.top, width, art.height)
end

-- Places and shows the bars beside the open scoreboard, or hides them; false while the next frame must go on.
function KeeperBarrierHud.Update()
  local H, art = KeeperBarrierHud, KeeperBarrierHud.ART
  if H.sides[1].fill < 0 and H.sides[2].fill < 0 then  -- no barrier in this match
    H.Say("no barrier in this match")
    H.HideAll()
    return true
  end
  local own_x, own_y, rival_x, rival_y, board = VRFW.hud_quad.scoreboard()
  local own_end, rival_end = nil, nil
  if board ~= nil then
    own_end, rival_end = H.BarEnds(own_x, board)
  end
  if own_end == nil then
    H.Say("scoreboard closed or without a place")
    H.HideAll()
    -- closed, the scoreboard's opening is a layer change that wakes this up again; open but not placed yet (its
    -- layer still loads at the kick-off), keep following it: before, this counted as done and the barrier waited for
    -- the first shot's news to show (owner 2026-12-15: «se dibujan más tarde»)
    return VRFW.host.layers.open(H.KEEPER_BARS, 0) ~= true
  end
  if not H.LayersOpen() then
    return false
  end
  -- the game drops a sprite asked of an atlas that is not in yet: at the kick-off the bar kept no picture until the
  -- HUD opened again (owner 2026-12-15); its arrival draws again
  if not VRFW.paint.texture_in(art.atlas) and not VRFW.paint.texture(art.atlas, H.OWNER, H.Redraw) then
    H.Say("waiting for its picture")
    return true
  end
  H.Paint()
  H.moved = false
  local done = true
  -- each cell's left edge from its locator: the own one ends `gap` short of its (shortened) bar's outer end, the
  -- rival's starts `gap` past it; then both go `outward` further out, past where the retail bar ended
  local away = art.gap + art.outward
  local lefts = {own_end - away - art.width, rival_end + away}
  for side, anchor in ipairs({{own_x, own_y}, {rival_x, rival_y}}) do
    local s = H.sides[side]
    if s.fill < 0 then
      H.Visible(side, "back", false)
      H.Visible(side, "front", false)
    else
      if H.Place(side, "back", anchor, board, lefts[side], art.width) then
        H.Visible(side, "back", true)
      else
        done = false
      end
      -- the fill's quad is the shown part of the cell, at the end it grows from
      local frac = s.frac or 0
      if frac > 0 then
        local width = art.width * frac
        local left = art.sides[side].keep == "right" and lefts[side] + art.width - width or lefts[side]
        if H.Place(side, "front", anchor, board, left, width) then
          H.Visible(side, "front", true)
        else
          done = false
        end
      end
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
    H.clip = VRFW.sprite_clip.new()
    if not VRFW.menu_event.listen(H.FEED, H.OWNER, H.Feed) then
      H.Say("no menu feed reaches this menu: no keeper barrier is drawn")
    end
  end
  local version = VRFW.host.layers.version()
  if version == nil or version ~= H.version or H.dirty then
    H.version, H.dirty = version, false
    H.follow = H.ART.follow_frames
  end
  if H.Grow() and H.follow <= 0 then
    H.Paint()
  end
  -- a cut that changed places its quad again until it stands there
  if H.follow > 0 or H.moved then
    H.follow = math.max(H.follow - 1, 0)
    if not H.Update() then
      H.follow = math.max(H.follow, 1)
    end
    H.version = VRFW.host.layers.version()
  end
end

@PAINT_EVERY@
paint_every_when_loaded(KeeperBarrierHud.OWNER, KeeperBarrierHud.SetUp)

-- Runs on the match HUD's frames.
@HUD_FRAME@
-- frame-calls: a quiet frame returns on the kept layer version, the dirty flag the feed VRFW.keeper_recovery sets and the moved flag a changed cut sets; only news, a layer change, a filling barrier and a changed cut draw
VRFW.hud_frame.on(KeeperBarrierHud.Step)
-- ===== EVT VictoryRoadDeluxe keeper barrier hud END =====
