-- ===== EVT Furor hud BEGIN =====
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.Furor = VictoryRoadDeluxe.Furor or {}
VictoryRoadDeluxe.Furor.hud = VictoryRoadDeluxe.Furor.hud or {}
VictoryRoadDeluxe.Furor.hud.KEY = "VictoryRoadDeluxe.furor_gauge"
-- The bars' place: fields of the part's native table (Code/scoreboard_edge.toml), the one source other mods' HUD
-- pieces read too; a bar's crest-side inset = inward reach - REACH[side].max, its middle = middle - RISE[side].max.
VictoryRoadDeluxe.Furor.hud.EDGE_TABLE = "VictoryRoadDeluxe/Hud.ScoreboardEdge"
VictoryRoadDeluxe.Furor.hud.EDGE_MIDDLE = 1
VictoryRoadDeluxe.Furor.hud.EDGE_INWARD = 2
VictoryRoadDeluxe.Furor.hud.FPS = 60                            -- Strikers' animation frames per second
VictoryRoadDeluxe.Furor.hud.STRIPE_FRAMES = 3                   -- Strikers frames per stripe frame (Up_tex / Down_tex IMGY keys)
VictoryRoadDeluxe.Furor.hud.PULSE_FRAMES = 60                   -- the flames' glow and Max's pulse (0 -> top at 30 -> 0 at 60)
VictoryRoadDeluxe.Furor.hud.GLOW_ALPHA = 0.5                    -- Base_eff's top alpha
VictoryRoadDeluxe.Furor.hud.STRIPE_ALPHA = 0.5                  -- Up_tex / Down_tex alpha
VictoryRoadDeluxe.Furor.hud.SPARK_SCALE = 0.3                   -- a sparkle's scale at its start (1 at its end)
VictoryRoadDeluxe.Furor.hud.EASE_SECONDS = 0.15
VictoryRoadDeluxe.Furor.hud.FRAME_SECONDS = VRFW.commands.FRAME_SECONDS          -- this frame's seconds (the retail command)
VictoryRoadDeluxe.Furor.hud.LOGS = 0
VictoryRoadDeluxe.Furor.hud.MAX_LOGS = 40                       -- loader.log lines of this block at most
VictoryRoadDeluxe.Furor.hud.FILL_FRAMES = 10                    -- frames after a show or a layer change in which the frame quad's look is set again
-- Layout of the button glyph.
VictoryRoadDeluxe.Furor.hud.PROMPT_INNER = 198
VictoryRoadDeluxe.Furor.hud.PROMPT_SCALE = 0.66
VictoryRoadDeluxe.Furor.hud.PROMPT_TRIES = 8                    -- placements until the glyph sits on its target, else it stays hidden
-- The start share preview (Furor/gauge.toml [add.form] preview_*, start_min_share, asked once per opening of the RB
-- technique menu, whose open and close the Spirit HUD sends as this menu event): the grey twin of the fill windows.
VictoryRoadDeluxe.Furor.hud.TECH_MENU_EVENT = "VictoryRoadDeluxe.technique_menu"
-- The phase start banner: this text key on VRFW's match banner (VRFW.match_banner.show) in the red strip look of
-- phase_banner.toml, for options.toml [config.furor_banner] seconds, when a side's phase starts while the HUD runs.
VictoryRoadDeluxe.Furor.hud.BANNER_TEXT = "VictoryRoadDeluxe.furor_phase_banner"
VictoryRoadDeluxe.Furor.hud.BANNER_LOOK = @BANNER_LOOK@
VictoryRoadDeluxe.Furor.hud.PREVIEW_OWNER = "VictoryRoadDeluxe.furor_hud.preview"
VictoryRoadDeluxe.Furor.hud.COST_ATLAS = "#/menu/02_btl/furor_gauge_cost/furor_gauge_cost.g4tx"
-- The gauges' art and geometry (gauge_art.toml); the sprite ids are the crcs of the sprite name patterns.
do
  local hud = VictoryRoadDeluxe.Furor.hud
  local gauge = @GAUGE@
  hud.STEPS = gauge.steps
  hud.ATLASES, hud.ATLAS_OF, hud.STRIPE_ATLAS, hud.SIZES = gauge.atlases, gauge.atlas_of, gauge.stripe_atlas, gauge.sizes
  -- a cut fill's layout units per picture px
  hud.UNITS_PER_PX = gauge.sizes.box[1] / gauge.sizes.box_px[1]
  hud.CLIP, hud.REACH, hud.RISE, hud.MAX_TO_CREST, hud.SPRITES = {}, {}, {}, {}, {}
  hud.SPRITE_NAMES = {}                  -- sprite id -> name, for the error lines of VRFW.sprite_clip
  local names = gauge.sprites
  for side, g in pairs(gauge.side) do
    local function id(pattern, ...)
      local name = string.format(pattern, g.letter, ...)
      local crc = VRFW.crc32(name)
      hud.SPRITE_NAMES[crc] = name
      return crc
    end
    local sprites = {max = id(names.max), trough = id(names.trough), spark = id(names.spark), base = id(names.base),
      glow = id(names.glow)}
    for look, frames in pairs(gauge.stripe_atlas) do
      sprites[look] = {}
      for frame = 1, #frames do
        sprites[look][frame] = id(names.stripe, look, frame)
      end
    end
    hud.CLIP[side] = {keep = g.keep, lead = g.lead}
    hud.REACH[side], hud.RISE[side], hud.MAX_TO_CREST[side], hud.SPRITES[side] = g.reach, g.rise, g.max_to_crest, sprites
  end
  -- The Strikers sparkle of a full gauge: UNIT = layout units per sparkle unit.
  hud.UNIT, hud.MAX_MIDDLE = gauge.sparkle.unit, gauge.sparkle.middle
  hud.SPARK_SLOTS, hud.SPARK_LIFE, hud.SPARKS = gauge.sparkle.slots, gauge.sparkle.life, gauge.sparkle.sparks
end
-- ATLAS_OF / STRIPE_ATLAS name an atlas by its place in ATLASES; their ids come from the atlas paths
do
  local hud = VictoryRoadDeluxe.Furor.hud
  local id = {}
  for i, path in ipairs(hud.ATLASES) do id[i] = VRFW.crc32(path) end
  hud.COST_ATLAS_ID = VRFW.crc32(hud.COST_ATLAS)
  hud.ATLAS_ID_OF = {}
  for part, i in pairs(hud.ATLAS_OF) do hud.ATLAS_ID_OF[part] = id[i] end
  hud.STRIPE_ATLAS_ID = {}
  for look, list in pairs(hud.STRIPE_ATLAS) do
    hud.STRIPE_ATLAS_ID[look] = {}
    for f, i in ipairs(list) do hud.STRIPE_ATLAS_ID[look][f] = id[i] end
  end
end

-- the scoreboard placement kit (VRFW.hud_quad, docs/framework/hud-quad.md) and the sprite cut (VRFW.sprite_clip,
-- docs/framework/sprite-clip.md)
@HUD_QUAD@
@SPRITE_CLIP@

-- one local for the whole block (the chunk's local budget is shared)
local furor_hud = {
  -- Layers from bottom to top.
  LAYERS = {
    {id = @crc:furor_trough@, kind = "trough", per_side = 1},
    {id = @crc:furor_cost@, kind = "cost", per_side = 1},
    {id = @crc:furor_gauge@, kind = "base", per_side = 1},
    {id = @crc:furor_glow@, kind = "glow", per_side = 1},
    {id = @crc:furor_stripes@, kind = "stripes", per_side = 1},
    {id = @crc:furor_max@, kind = "max", per_side = 1},
    {id = @crc:furor_spark@, kind = "spark", per_side = VictoryRoadDeluxe.Furor.hud.SPARK_SLOTS},
  },
  KEEPER_BARS = @crc:soccer00_01_kp_scoreboard_kp@,
  MESH_FRAME = @crc:_hp_base01@,
  TEXTURE_SLOT = @crc:hp_base01@, -- the frame's texture slot
  DRAW_NODE = @crc:_hp_base01@, -- the frame quad that draws the sprite
  LOCATORS = {@crc:_pos_hp01@, @crc:_pos_hp02@},
  SET_POS = @crc:CMND_SET_LAYER_LOCAL_POS@,
  SET_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,
  PRIM_ALPHA = @crc:CMND_SET_PRIM_ALPHA@ --[[CMND_SET_PRIM_ALPHA: (layer, instance, mesh, alpha)]],
  MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@,
  PRIM_COLOR = @crc:CMND_SET_PRIM_COLOR@ --[[CMND_SET_PRIM_COLOR: (layer, instance, mesh, r, g, b)]],
  PREVIEW = @crc:CMND_VRFW_RESOURCE_FORM_PREVIEW@,
  LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
  -- Layout of the button glyph.
  PROMPT = {
    LAYER = @crc:furor_prompt@, TEXT_NODE = @crc:_text_btn01@, ORIGIN_NODE = @crc:_dmy01@, TEXT_ROW = @crc:furor_phase_key@,
    SET_TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, STYLE = @crc:fs_36_cc_2d0_btn@,
  },
  prompt = {},                                -- the glyph's state: open, shown, settled, px, py, x, y, wait, tries
  slots = nil,                                -- built on the first step: {layer, instance, side, kind, index}
  slot_of = nil,                              -- kind -> side -> index -> slot
  -- per slot
  ready = {}, shown = {}, sprite = {}, sprite_atlas = {}, placers = {},   -- placers: VRFW.hud_quad placers of the frame quads
  fill = {}, fill_logged = {},
  layers_version = nil,                       -- VRFW.host.layers.version() after the last step's own commands
  lit = {},
  alpha = {},                                 -- the alpha last set
  tint = {},                                  -- the colour last set ({r, g, b})
  preview = nil,                              -- while the technique menu is open: {share, rgb, blink_s, since}
  drawn = {},
  sides = {[0] = {}, [1] = {}},               -- per side: last drawn ratio, the clock when the gauge became full
  tick = 0,
  clock = 0,
  dt = 1 / 60,
  locators = nil, locators_tick = -1,
  bars = {},                                  -- per side: {inner, middle} read from EDGE_TABLE (once)
  PAINT = "VictoryRoadDeluxe.furor_hud",       -- the id of the atlases' waits (VRFW.paint.texture)
  texture_asked = false,                      -- True once the furor atlases were requested.
  logged = {},
  init = {},                                  -- per layer: its instances hidden once after it opened
  why = nil,                                  -- the last reason the step stopped early (logged on a change)
  -- The gauge's menu feed (VRFW's team_momentum.lua): per side (own, rival) share, phase, full, trend; no numbers = no
  -- gauge.
  FEED = "VRFW.team_momentum." .. VictoryRoadDeluxe.Furor.hud.KEY,
  FEED_FIELDS = 4,
  feed = {},                                  -- the last delivered numbers
  heard = false,                              -- a delivery came: the gauge is read from it, not asked
  listened = false,                           -- the feed subscription was asked (once per VM)
  dirty = true,                               -- news since the last full step: a feed delivery, the technique menu, the glyph's layer
  busy = true,                                -- the last full step left something running (an ease, stripes, a Max pulse, a fill, a placing)
  glow = {[0] = false, [1] = false},          -- per side: its glow is wanted (a fill step is drawn): only its alpha pulses between full steps
}

local Hud = {}                    -- this graft's functions

-- Shows the phase banner when side's phase turns on (not at the first reading: a phase already running when the HUD came up).
function Hud.PhaseBanner(side, phase)
  local st = furor_hud.sides[side]
  if phase and st.phase == false then
    local hud = VictoryRoadDeluxe.Furor.hud
    if hud.banner_seconds == nil then
      hud.banner_seconds = VRFW.host.config_or_warn("VictoryRoadDeluxe", "furor_banner.seconds", "number") or false
    end
    if hud.banner_seconds then
      VRFW.match_banner.show(hud.BANNER_TEXT, hud.banner_seconds, hud.BANNER_LOOK)
    end
  end
  st.phase = phase
end

-- Builds the slot table.
function Hud.Slots()
  local slots, slot_of = {}, {}
  for index, layer in ipairs(furor_hud.LAYERS) do
    layer.first = #slots + 1
    slot_of[layer.kind] = {[0] = {}, [1] = {}}
    for side = 0, 1 do
      for k = 1, layer.per_side do
        slots[#slots + 1] = {layer = layer.id, instance = side * layer.per_side + k - 1, side = side, kind = layer.kind,
          layer_index = index}
        slot_of[layer.kind][side][k] = #slots
      end
    end
    layer.last = #slots
  end
  furor_hud.slots, furor_hud.slot_of = slots, slot_of
end

-- slot -> layer, instance, side
function Hud.Slot(slot)
  local s = furor_hud.slots[slot]
  return s.layer, s.instance, s.side
end

function Hud.Log(...)
  if VictoryRoadDeluxe.Furor.hud.LOGS >= VictoryRoadDeluxe.Furor.hud.MAX_LOGS or type(funcLuaCommand) ~= "function" then
    return
  end
  VictoryRoadDeluxe.Furor.hud.LOGS = VictoryRoadDeluxe.Furor.hud.LOGS + 1
  VictoryRoadDeluxe.Furor.hud.logger = VictoryRoadDeluxe.Furor.hud.logger or VRFW.logger.new("FUROR")
  VictoryRoadDeluxe.Furor.hud.logger.debug(...)
end

-- The feed's delivery: the gauges changed (no numbers: no gauge).
function Hud.Feed(...)
  local feed, n = furor_hud.feed, select("#", ...)
  for i = 1, n do
    feed[i] = select(i, ...)
  end
  for i = #feed, n + 1, -1 do
    feed[i] = nil
  end
  furor_hud.heard = true
  furor_hud.dirty = true
end

-- Subscribes this VM to the gauge feed once; until a delivery comes there is no gauge.
function Hud.ListenGauge()
  furor_hud.listened = true
  if not VRFW.menu_event.listen(furor_hud.FEED, "VictoryRoadDeluxe.furor_hud", Hud.Feed) then
    Hud.Log("no menu feed reaches this menu: no furor gauge")
  end
end

-- The value of a side (0 own, 1 rival) from the last delivery of the gauge feed: ratio, phase on, full, trend (-1
-- down, 1 up, 0 still in the feed's last step); nil = no gauge.
function Hud.Value(side)
  if not furor_hud.listened then
    Hud.ListenGauge()
  end
  if not furor_hud.heard then
    return nil
  end
  local at = side * furor_hud.FEED_FIELDS
  local ratio = furor_hud.feed[at + 1]
  if ratio == nil then
    return nil
  end
  return ratio, furor_hud.feed[at + 2] == 1, furor_hud.feed[at + 3] == 1, furor_hud.feed[at + 4] or 0
end

-- A side's bar place from its locator (crest-side inset, middle height), read once from the scoreboard edge table;
-- nil while it has no answer.
function Hud.Bar(side)
  local bar = furor_hud.bars[side]
  if bar == nil then
    local hud = VictoryRoadDeluxe.Furor.hud
    local get = @crc:CMND_VRFW_NATIVE_TABLE_GET@
    local inward = VRFW.host.command(get, hud.EDGE_TABLE, side, hud.EDGE_INWARD)
    local middle = VRFW.host.command(get, hud.EDGE_TABLE, side, hud.EDGE_MIDDLE)
    if type(inward) ~= "number" or type(middle) ~= "number" then
      Hud.Log("side", side, "no bar place in", hud.EDGE_TABLE)
      return nil
    end
    bar = {inner = inward - hud.REACH[side].max, middle = middle - hud.RISE[side].max}
    furor_hud.bars[side] = bar
  end
  return bar.inner, bar.middle
end

-- Reads the scoreboard's keeper bar locators once per frame (VRFW.hud_quad.scoreboard): own x, own y, rival x, rival y
-- and the global units of one layout unit across.
function Hud.Locators()
  if furor_hud.locators_tick ~= furor_hud.tick then
    furor_hud.locators_tick = furor_hud.tick
    local own_x, own_y, rival_x, rival_y, board = VRFW.hud_quad.scoreboard()
    furor_hud.locators = own_x ~= nil and {own_x, own_y, rival_x, rival_y, board} or nil
  end
  local l = furor_hud.locators
  if l == nil then
    return nil
  end
  return l[1], l[2], l[3], l[4], l[5]
end

-- The placer of a slot's frame quad (VRFW.hud_quad), made at its first use and dropped when its layer closes.
function Hud.Placer(slot)
  local placer = furor_hud.placers[slot]
  if placer == nil then
    local layer, i = Hud.Slot(slot)
    placer = VRFW.hud_quad.new(layer, i, furor_hud.DRAW_NODE, VRFW.hud_quad.STAMINA_FRAME)
    furor_hud.placers[slot] = placer
  end
  return placer
end

-- Measures a slot's layer units, one step per call; true once measured.
function Hud.Probe(slot)
  return Hud.Placer(slot):probe()
end

-- Places a slot's quad, look.width x look.height layout units, its crest-side end look.inner past the bar's inner end
-- and its middle look.rise above the bar's middle; true once it stands there (a moving look counts at once).
function Hud.Place(slot, look)
  local _, _, side = Hud.Slot(slot)
  local own_x, own_y, rival_x, rival_y, board = Hud.Locators()
  local bar_inner, bar_middle
  if own_x ~= nil then
    bar_inner, bar_middle = Hud.Bar(side)
  end
  if bar_inner == nil then
    return false
  end
  local inner = bar_inner + (look.inner or 0)
  local top = bar_middle + (look.rise or 0) + look.height / 2
  local anchor_x, anchor_y, left = rival_x, rival_y, -inner
  if side == 0 then
    anchor_x, anchor_y, left = own_x, own_y, inner - look.width
  end
  if not furor_hud.logged[slot] and slot <= 2 then
    furor_hud.logged[slot] = true
    Hud.Log("slot", slot, "locators", string.format("%.1f %.1f / %.1f %.1f", own_x, own_y, rival_x, rival_y), "size",
      string.format("%.1f %.1f", look.width, look.height))
  end
  return Hud.Placer(slot):place(anchor_x, anchor_y, board, left, top, look.width, look.height, look.moving)
end

function Hud.Hide(slot)
  if furor_hud.shown[slot] then
    local layer, i = Hud.Slot(slot)
    furor_hud.shown[slot] = false
    VRFW.host.menu_command(furor_hud.LAYER_VISIBLE, layer, i, false)
  end
  furor_hud.lit[slot], furor_hud.alpha[slot] = nil, nil
end

function Hud.Prepare(slot)
  local layer, i = Hud.Slot(slot)
  furor_hud.ready[slot] = true
  furor_hud.shown[slot] = false
  furor_hud.sprite[slot] = nil
  furor_hud.tint[slot] = nil
  VRFW.host.menu_command(furor_hud.LAYER_VISIBLE, layer, i, false)    -- hidden until placed
  Hud.Fill(slot)
end

-- Sets a slot's frame quad look again (the gauge's material tracks can change it while an animation runs); the gauge's
-- other quads stay off screen by the frame-only layout (VRFW hud_frame_layout.toml).
function Hud.Fill(slot)
  local layer, i = Hud.Slot(slot)
  VRFW.host.menu_command(furor_hud.MESH_VISIBLE, layer, furor_hud.MESH_FRAME, furor_hud.lit[slot] ~= false, i)
  furor_hud.alpha[slot] = nil
  if furor_hud.shown[slot] and not furor_hud.fill_logged[slot] and slot <= 2 then
    furor_hud.fill_logged[slot] = true
    Hud.Log("slot", slot, "frame quad drawn after the show")
  end
end

-- a shown slot's frame quad drawn or not (only on a change)
function Hud.Lit(slot, on)
  if furor_hud.lit[slot] ~= on then
    local layer, i = Hud.Slot(slot)
    furor_hud.lit[slot] = on
    VRFW.host.menu_command(furor_hud.MESH_VISIBLE, layer, furor_hud.MESH_FRAME, on, i)
  end
end

-- a shown slot's alpha (only on a change)
function Hud.Alpha(slot, alpha)
  if furor_hud.alpha[slot] == nil or math.abs(furor_hud.alpha[slot] - alpha) > 0.004 then
    local layer, i = Hud.Slot(slot)
    furor_hud.alpha[slot] = alpha
    VRFW.host.menu_command(furor_hud.PRIM_ALPHA, layer, i, furor_hud.MESH_FRAME, alpha)
  end
end

-- Returns whether the furor atlases (their own G4TX files, built by research/tools/InazumaStrikers/furor_owner_textures_build.py in the scratch repo, tracked in Features/Furor/Images/gauge) are in memory.
-- Each atlas is asked for once (VRFW.paint.texture); the frame code reads whether all came in.
function Hud.TextureReady()
  if not furor_hud.texture_asked then
    furor_hud.texture_asked = true
    for _, path in ipairs(Hud.Atlases()) do
      VRFW.paint.texture(path, furor_hud.PAINT, function(path)
        Hud.Log("atlas in", path)
        -- an atlas that came in (again) holds every rectangle whole: the next frame cuts and sets the sprites again
        Hud.Clipper():forget(VRFW.crc32(path))
        furor_hud.sprite = {}
      end)
    end
  end
  for _, path in ipairs(Hud.Atlases()) do
    if not VRFW.paint.texture_in(path) then
      return false
    end
  end
  return true
end

-- Every atlas the bars draw from: the generated ones and the start share preview's twin.
function Hud.Atlases()
  local hud = VictoryRoadDeluxe.Furor.hud
  hud.ALL_ATLASES = hud.ALL_ATLASES or {hud.COST_ATLAS, table.unpack(hud.ATLASES)}
  return hud.ALL_ATLASES
end

-- swaps a slot's sprite (of the atlas `atlas`) only on a change, or when `again` (its rectangle was cut anew: the
-- mesh is built again from it)
function Hud.Sprite(slot, sprite, atlas, again)
  if again or furor_hud.sprite[slot] ~= sprite or furor_hud.sprite_atlas[slot] ~= atlas then
    furor_hud.sprite_atlas[slot] = atlas
    local layer, i = Hud.Slot(slot)
    furor_hud.sprite[slot] = sprite
    VRFW.host.menu_command(VRFW.commands.SET_SPRITE, layer, atlas, sprite, furor_hud.TEXTURE_SLOT, 0, i)
  end
end

-- Computes this frame's seconds.
function Hud.Clock()
  local dt = 1 / 60
  if type(funcLuaCommand) == "function" then
    local s = VRFW.host.command(VictoryRoadDeluxe.Furor.hud.FRAME_SECONDS)
    if type(s) == "number" and s > 0 and s < 0.25 then
      dt = s
    end
  end
  furor_hud.dt = dt
  furor_hud.clock = furor_hud.clock + dt
end

-- Returns the ratio a side draws this frame.
function Hud.Drawn(side, ratio)
  local drawn = furor_hud.drawn[side]
  if drawn == nil then
    furor_hud.drawn[side] = ratio
    return ratio
  end
  drawn = drawn + (ratio - drawn) * (1 - math.exp(-furor_hud.dt / VictoryRoadDeluxe.Furor.hud.EASE_SECONDS))
  if math.abs(ratio - drawn) < 0.0005 then
    drawn = ratio
  end
  furor_hud.drawn[side] = drawn
  return drawn
end

-- The fill step nearest to share `share` (0 = nothing drawn); a fill is cut again only when its step changes.
function Hud.FillStep(share)
  return math.min(VictoryRoadDeluxe.Furor.hud.STEPS, math.floor(share * VictoryRoadDeluxe.Furor.hud.STEPS + 0.5))
end

-- Is the preview in the shown half of its blink (it starts shown at the menu's opening)?
function Hud.BlinkShown(preview)
  return math.floor((furor_hud.clock - preview.since) / (preview.blink_s / 2)) % 2 == 0
end

-- The technique menu opened (1) or closed (0): the start share preview is asked once, or dropped.
function Hud.TechMenu(open)
  furor_hud.preview = nil
  furor_hud.dirty = true
  if open ~= 1 then
    return
  end
  local ok, on, share, r, g, b, blink_s = VRFW.host.try_command(furor_hud.PREVIEW, VictoryRoadDeluxe.Furor.hud.KEY)
  if ok and on == true and type(share) == "number" and share > 0 and type(blink_s) == "number" and blink_s > 0 then
    furor_hud.preview = {share = share, rgb = {(r or 255) / 255, (g or 255) / 255, (b or 255) / 255}, blink_s = blink_s,
      since = furor_hud.clock}
  end
end

-- Hears the technique menu's open and close (the subscription ends with the menu; asked again then, no game call).
function Hud.Listen()
  local hud = VictoryRoadDeluxe.Furor.hud
  local by_owner = VRFW.menu_event.handlers[hud.TECH_MENU_EVENT]
  if by_owner ~= nil and by_owner[hud.PREVIEW_OWNER] ~= nil then
    return
  end
  local ok, why = VRFW.menu_event.on(hud.TECH_MENU_EVENT, 0, hud.PREVIEW_OWNER, Hud.TechMenu)
  if not ok and why ~= VRFW.menu_event.LATER then
    Hud.Log("technique menu event not heard: no start share preview")
  end
end

-- a shown slot's colour (only on a change)
function Hud.Tint(slot, rgb)
  local t = furor_hud.tint[slot]
  if t == nil or t[1] ~= rgb[1] or t[2] ~= rgb[2] or t[3] ~= rgb[3] then
    local layer, i = Hud.Slot(slot)
    furor_hud.tint[slot] = rgb
    VRFW.host.menu_command(furor_hud.PRIM_COLOR, layer, i, furor_hud.MESH_FRAME, rgb[1], rgb[2], rgb[3])
  end
end

-- 0 -> 1 -> 0 over u = 0..1 (Strikers' linear TRAN keys at 0, 30 and 60)
function Hud.Pulse(u)
  return 1 - math.abs(2 * u - 1)
end

function Hud.Looks(side, ratio, phase, full, trend)
  local st = furor_hud.sides[side]
  local sprites = VictoryRoadDeluxe.Furor.hud.SPRITES[side]
  local atlas = VictoryRoadDeluxe.Furor.hud.ATLAS_ID_OF
  local sizes = VictoryRoadDeluxe.Furor.hud.SIZES
  local reach = VictoryRoadDeluxe.Furor.hud.REACH[side]
  local slot_of = furor_hud.slot_of
  local frame = furor_hud.clock * VictoryRoadDeluxe.Furor.hud.FPS
  local looks = {}
  local off = {off = true}
  local box_rise = VictoryRoadDeluxe.Furor.hud.RISE[side].box
  looks[slot_of.trough[side][1]] = {sprite = sprites.trough, atlas = atlas.trough, width = sizes.box[1],
    height = sizes.box[2], inner = reach.box, rise = box_rise}
  local maxed = full and not phase and ratio >= 0.995
  furor_hud.glow[side] = false
  if maxed then
    st.full_since = st.full_since or furor_hud.clock
  else
    st.full_since = nil
  end
  local delta = ratio - (st.last or ratio)
  st.last = ratio
  local share = maxed and 1 or ratio
  -- the start share preview of the own bar, in its shown half-period: a fill below the share a start needs keeps its
  -- length and the segment shows the missing part up to that share (a start pays nothing: a fill that reaches it shows none)
  local cost = off
  local preview = furor_hud.preview
  if side == 0 and preview ~= nil and not phase and share < preview.share then
    furor_hud.running = true
  end
  if side == 0 and preview ~= nil and not phase and share < preview.share and Hud.BlinkShown(preview) then
    local k = Hud.FillStep(preview.share)
    if k >= 1 then
      cost = {sprite = sprites.base, atlas = VictoryRoadDeluxe.Furor.hud.COST_ATLAS_ID, clip = k / VictoryRoadDeluxe.Furor.hud.STEPS,
        height = sizes.box[2], inner = reach.box, rise = box_rise, rgb = preview.rgb}
    end
  end
  looks[slot_of.cost[side][1]] = cost
  -- the nearest fill step; every fill-type piece is its one sprite cut to that step and drawn at the cut's own width in
  -- the trough's box (never stretched; the width comes with the cut, Hud.Clip)
  local step = Hud.FillStep(share)
  -- a phase that still runs shows at least one step, however little is left (it stands still outside open play)
  if phase and share > 0 then
    step = math.max(step, 1)
  end
  local base, glow, stripes = off, off, off
  if step >= 1 then
    local clip, height = step / VictoryRoadDeluxe.Furor.hud.STEPS, sizes.box[2]
    base = {sprite = sprites.base, atlas = atlas.base, clip = clip, height = height, inner = reach.box,
      rise = box_rise}
    furor_hud.glow[side] = true
    local pulse = VictoryRoadDeluxe.Furor.hud.GLOW_ALPHA * Hud.Pulse((frame % VictoryRoadDeluxe.Furor.hud.PULSE_FRAMES) / VictoryRoadDeluxe.Furor.hud.PULSE_FRAMES)
    if pulse > 0.004 then
      glow = {sprite = sprites.glow, atlas = atlas.glow, clip = clip, height = height, inner = reach.box,
        rise = box_rise, alpha = pulse}
    end
    -- the stripes follow the feed's trend: it holds through a slow fill or drain (the open play fill, an awakening's
    -- drain) whose drawn share moves less than a feed step between deliveries, so they run as steadily as in the phase;
    -- the drawn share's own change covers the ease after a jump (a goal's gain) once the trend is back to 0
    local look = nil
    if not maxed then
      if trend < 0 or (trend == 0 and delta < -1e-6) then
        look = "down"
      elseif trend > 0 or (trend == 0 and delta > 1e-6) then
        look = "up"
      end
    end
    if look ~= nil then
      furor_hud.running = true
      local frames = sprites[look]
      local f = math.floor(frame / VictoryRoadDeluxe.Furor.hud.STRIPE_FRAMES) % #frames + 1
      stripes = {sprite = frames[f], atlas = VictoryRoadDeluxe.Furor.hud.STRIPE_ATLAS_ID[look][f], clip = clip,
        height = height, inner = reach.box, rise = box_rise, alpha = VictoryRoadDeluxe.Furor.hud.STRIPE_ALPHA}
    end
  end
  looks[slot_of.base[side][1]] = base
  looks[slot_of.glow[side][1]] = glow
  looks[slot_of.stripes[side][1]] = stripes
  looks[slot_of.max[side][1]] = off
  for k = 1, VictoryRoadDeluxe.Furor.hud.SPARK_SLOTS do
    looks[slot_of.spark[side][k]] = off
  end
  if maxed then
    furor_hud.running = true
    local g = ((furor_hud.clock - st.full_since) * VictoryRoadDeluxe.Furor.hud.FPS) % VictoryRoadDeluxe.Furor.hud.PULSE_FRAMES
    looks[slot_of.max[side][1]] = {sprite = sprites.max, atlas = atlas.max, width = sizes.max[1], height = sizes.max[2],
      inner = reach.max, rise = VictoryRoadDeluxe.Furor.hud.RISE[side].max, alpha = Hud.Pulse(g / VictoryRoadDeluxe.Furor.hud.PULSE_FRAMES)}
    for _, spark in ipairs(VictoryRoadDeluxe.Furor.hud.SPARKS) do
      if g >= spark.start and g < spark.start + VictoryRoadDeluxe.Furor.hud.SPARK_LIFE then
        local u = (g - spark.start) / VictoryRoadDeluxe.Furor.hud.SPARK_LIFE
        local scale = VictoryRoadDeluxe.Furor.hud.SPARK_SCALE + (1 - VictoryRoadDeluxe.Furor.hud.SPARK_SCALE) * u
        local w, h = sizes.spark[1] * scale, sizes.spark[2] * scale
        -- the centre past the flames' crest-side end and above their middle (texture pixels -> layout units)
        local past = (spark.x0 + (spark.x1 - spark.x0) * u - VictoryRoadDeluxe.Furor.hud.MAX_TO_CREST[side]) * VictoryRoadDeluxe.Furor.hud.UNIT
        local above = (VictoryRoadDeluxe.Furor.hud.MAX_MIDDLE - (spark.y0 + (spark.y1 - spark.y0) * u)) * VictoryRoadDeluxe.Furor.hud.UNIT
        looks[slot_of.spark[side][spark.slot]] = {sprite = sprites.spark, atlas = atlas.spark, width = w, height = h,
          inner = past + w / 2, rise = above, alpha = 1 - u, moving = true}
      end
    end
  end
  return looks
end

-- the step's state, one line per change (why it stops early, or "drawing")
function Hud.Why(why)
  if furor_hud.why ~= why then
    furor_hud.why = why
    Hud.Log("step", why)
  end
end

function Hud.HideAll()
  if furor_hud.slots ~= nil then
    for slot = 1, #furor_hud.slots do
      Hud.Hide(slot)
    end
  end
  Hud.PromptHide()
  -- hidden gauges put their sprites back whole (nothing to do once they are)
  Hud.Clipper():restore_all()
end

-- The gauges' cuts (a VRFW.sprite_clip clipper of their own), made on first use.
function Hud.Clipper()
  furor_hud.clip = furor_hud.clip or VRFW.sprite_clip.new()
  return furor_hud.clip
end

-- Cuts a fill-type look's sprite to its step (look.clip) and gives the look the cut's width; true when the sprite's
-- rectangle changed, nil when it cannot be cut (the reason is in loader.log: the slot keeps its last look).
function Hud.Clip(side, look)
  local hud = VictoryRoadDeluxe.Furor.hud
  local how = hud.CLIP[side]
  local _, changed, px = Hud.Clipper():set(look.atlas, look.sprite, look.clip,
    {keep = how.keep, lead = how.lead, name = hud.SPRITE_NAMES[look.sprite]})
  if px == nil then
    return nil
  end
  look.width = px * hud.UNITS_PER_PX
  return changed
end

-- Runs when the glyph's layer opened (the game's call, with the scoreboard).
function Hud.PromptOpened()
  local P = furor_hud.PROMPT
  furor_hud.prompt = {}
  VRFW.host.menu_command(furor_hud.LAYER_VISIBLE, P.LAYER, 0, false)
  local text = VRFW.host.text(P.TEXT_ROW)
  if text == "" then
    return
  end
  VRFW.host.menu_command(VRFW.commands.TEXT_STYLE, P.LAYER, 0, P.TEXT_NODE, P.STYLE)
  VRFW.host.menu_command(P.SET_TEXT, P.LAYER, P.TEXT_NODE, text, 0)
  VRFW.host.menu_command(furor_hud.SET_SCALE, P.LAYER, VictoryRoadDeluxe.Furor.hud.PROMPT_SCALE, VictoryRoadDeluxe.Furor.hud.PROMPT_SCALE, 1, 0)
  VRFW.host.menu_command(furor_hud.SET_POS, P.LAYER, 0, 0, 0, 0)
  furor_hud.prompt = {open = true, px = 0, py = 0, wait = VRFW.hud_quad.SETTLE, tries = 0}
  furor_hud.dirty = true
end

function Hud.PromptHide()
  local p = furor_hud.prompt
  if p.shown then
    p.shown = false
    VRFW.host.menu_command(furor_hud.LAYER_VISIBLE, furor_hud.PROMPT.LAYER, 0, false)
  end
end

-- Makes the prompt follow the own trough.
function Hud.Prompt()
  local p = furor_hud.prompt
  if not p.open then
    return false
  end
  local trough = furor_hud.slot_of.trough[0][1]
  local placer = furor_hud.placers[trough]
  local map = placer ~= nil and placer.mapping or nil
  local own_x, own_y, _, _, board_x = Hud.Locators()
  local _, bar_middle
  if own_x ~= nil then
    _, bar_middle = Hud.Bar(0)
  end
  if not furor_hud.shown[trough] or not map or bar_middle == nil then
    Hud.PromptHide()
    return false
  end
  local x = own_x + VictoryRoadDeluxe.Furor.hud.PROMPT_INNER * board_x
  local y = own_y + bar_middle * board_x * map.unit_y / map.unit_x
  if p.settled and math.abs(x - p.x) <= 0.5 and math.abs(y - p.y) <= 0.5 then
    if not p.shown then
      p.shown = true
      VRFW.host.menu_command(furor_hud.LAYER_VISIBLE, furor_hud.PROMPT.LAYER, 0, true)
    end
    return false
  end
  if p.settled then
    p.settled, p.tries = false, 0
  end
  if p.wait > 0 then
    p.wait = p.wait - 1
    return true
  end
  local at_x, at_y = VRFW.hud_quad.global(furor_hud.PROMPT.LAYER, 0, furor_hud.PROMPT.ORIGIN_NODE)
  if at_x == nil or p.tries >= VictoryRoadDeluxe.Furor.hud.PROMPT_TRIES then
    Hud.PromptHide()
    return false
  end
  local error_x, error_y = x - at_x, y - at_y
  if math.abs(error_x) <= 0.5 and math.abs(error_y) <= 0.5 then
    p.settled, p.x, p.y = true, x, y
    return true
  end
  p.tries = p.tries + 1
  p.px, p.py = p.px + error_x / map.unit_x, p.py + error_y / map.unit_y
  p.wait = VRFW.hud_quad.SETTLE
  VRFW.host.menu_command(furor_hud.SET_POS, furor_hud.PROMPT.LAYER, p.px, p.py, 0, 0)
  return true
end

-- Between two full steps only the glow's alpha pulse runs (CMND_SET_PRIM_ALPHA on each side that draws a glow);
-- true when it did all there was to do, false when the full step must run (a glow whose quad is not shown yet).
function Hud.PulseOnly()
  local hud = VictoryRoadDeluxe.Furor.hud
  for side = 0, 1 do
    if furor_hud.glow[side] then
      local slot = furor_hud.slot_of.glow[side][1]
      if not furor_hud.shown[slot] then
        return false
      end
      local pulse = hud.GLOW_ALPHA * Hud.Pulse(((furor_hud.clock * hud.FPS) % hud.PULSE_FRAMES) / hud.PULSE_FRAMES)
      Hud.Lit(slot, pulse > 0.004)
      if pulse > 0.004 then
        Hud.Alpha(slot, pulse)
      end
    end
  end
  return true
end

function Hud.Step()
  local version = VRFW.host.layers.version()
  if not furor_hud.dirty and not furor_hud.busy and version ~= nil and version == furor_hud.layers_version then
    -- a quiet frame: nothing arrived, nothing runs; only a drawn glow keeps pulsing (its alpha, nothing else)
    if furor_hud.slots == nil or not (furor_hud.glow[0] or furor_hud.glow[1]) then
      return
    end
    Hud.Clock()
    if Hud.PulseOnly() then
      return
    end
  end
  furor_hud.dirty, furor_hud.busy, furor_hud.running = false, true, false
  if VRFW.host.layers.open(furor_hud.KEEPER_BARS, 0) ~= true then
    Hud.Why("keeper bar layer closed")
    Hud.HideAll()
    return
  end
  if furor_hud.slots == nil then
    Hud.Slots()
  end
  Hud.Listen()
  furor_hud.tick = furor_hud.tick + 1
  Hud.Clock()
  local looks = {}
  local any = false
  local moving = false
  for side = 0, 1 do
    local ratio, phase, full, trend = Hud.Value(side)
    if ratio ~= nil then
      any = true
      Hud.PhaseBanner(side, phase)
      local drawn = Hud.Drawn(side, ratio)
      moving = moving or drawn ~= ratio
      for slot, look in pairs(Hud.Looks(side, drawn, phase, full, trend)) do
        looks[slot] = look
      end
    end
  end
  if not any then
    Hud.Why("no gauge answer (no match / module off)")
    furor_hud.drawn = {}
    furor_hud.sides = {[0] = {}, [1] = {}}
    furor_hud.glow = {[0] = false, [1] = false}
    Hud.HideAll()
    furor_hud.busy = false          -- idle until the feed brings a gauge
    return
  end
  for index, layer in ipairs(furor_hud.LAYERS) do
    if VRFW.host.layers.open(layer.id) ~= true then
      Hud.Clipper():restore_all()
      for slot = layer.first, layer.last do
        furor_hud.ready[slot], furor_hud.shown[slot], furor_hud.sprite[slot] = false, false, nil
        furor_hud.placers[slot] = nil
        furor_hud.lit[slot], furor_hud.alpha[slot], furor_hud.tint[slot] = nil, nil, nil
      end
      furor_hud.init[index] = false
      VRFW.host.menu_command(@crc:CMND_OPEN_LAYER_ARRAY@, layer.id)
      Hud.Why("opening layer " .. index)
      return
    end
    -- the load is asked only until the layer's first set-up: an open layer stays loaded (asked every frame before,
    -- owner log 2026-12-09: ~208,000 asks in two hours of matches)
    if not furor_hud.init[index] and VRFW.host.menu_command(@crc:CMND_IS_LOADING_LAYER@, layer.id) == true then
      Hud.Why("layer " .. index .. " loading")
      return
    end
    if not furor_hud.init[index] then
      furor_hud.init[index] = true
      for slot = layer.first, layer.last do
        local _, i = Hud.Slot(slot)
        VRFW.host.menu_command(furor_hud.LAYER_VISIBLE, layer.id, i, false)
        furor_hud.shown[slot] = false
      end
      Hud.Log("layer", index, "open: instances hidden")
    end
  end
  -- a layer of the menu changed (an open, show or animation another script started): the shown slots set their frame
  -- quad's look again for FILL_FRAMES frames
  local version = VRFW.host.layers.version()
  if version == nil or version ~= furor_hud.layers_version then
    for slot in pairs(furor_hud.fill) do
      furor_hud.fill[slot] = 0
    end
  end
  if not Hud.TextureReady() then
    Hud.Why("furor atlas loading")
    Hud.HideAll()
    return
  end
  Hud.Why("drawing")
  local working = moving or furor_hud.running
  for slot = 1, #furor_hud.slots do
    local look = looks[slot]
    if look == nil then
      Hud.Hide(slot)
    else
      if not furor_hud.ready[slot] then
        Hud.Prepare(slot)
      end
      if look.off then
        working = Hud.Probe(slot) ~= true or working     -- measured ahead, so it draws on its first frame
        if furor_hud.shown[slot] then
          Hud.Lit(slot, false)
        end
      else
        local again = false
        if look.clip ~= nil then
          local _, _, side = Hud.Slot(slot)
          again = Hud.Clip(side, look)
        end
        if again ~= nil then
          Hud.Sprite(slot, look.sprite, look.atlas, again)
        end
        local placed = again ~= nil and Hud.Probe(slot) and Hud.Place(slot, look)
        if not placed then
          working = true
        end
        if placed then
          if not furor_hud.shown[slot] then
            local layer, i = Hud.Slot(slot)
            furor_hud.shown[slot] = true
            furor_hud.fill[slot] = 0
            furor_hud.lit[slot] = true
            VRFW.host.menu_command(furor_hud.LAYER_VISIBLE, layer, i, true)
            if slot <= 2 then
              local x, y = VRFW.hud_quad.global(layer, i, furor_hud.DRAW_NODE)
              Hud.Log("shown", slot, "frame node at", string.format("%.1f %.1f", x or 0, y or 0))
            end
          end
          local frames = furor_hud.fill[slot] or 0
          furor_hud.fill[slot] = frames + 1
          if frames < VictoryRoadDeluxe.Furor.hud.FILL_FRAMES then
            Hud.Fill(slot)
            working = true
          end
          Hud.Lit(slot, true)
          if look.alpha ~= nil then
            Hud.Alpha(slot, look.alpha)
          end
          if look.rgb ~= nil then
            Hud.Tint(slot, look.rgb)
          end
        end
      end
    end
  end
  working = Hud.Prompt() or working
  furor_hud.busy = working
  furor_hud.layers_version = VRFW.host.layers.version()
end

-- Runs every frame of the match HUD.
-- frame-calls: a quiet frame returns on the kept layer version, the dirty flag the gauge feed (and the technique menu, the glyph's layer) sets and the busy flag a full step leaves (an ease, stripes, a Max pulse with its sparks, a start share blink, a fill, a placing, the glyph moving); only those run the full step (read, looks, slots). A drawn glow's alpha pulse is the only per-frame work left between them (Hud.PulseOnly: the frame clock and one CMND_SET_PRIM_ALPHA a side, sent only on a change): its prim lookup is the CMenuCreatePrimitiveComponent getter 0xAE890 (no unique pattern), so VRFW.layer_pulse cannot take it; with no fill and no gauge nothing runs
@HUD_FRAME@
VRFW.hud_frame.on(function() Hud.Step() end)
-- The glyph's layer opens with the scoreboard.
if type(OnOpenSoccerConstantMenuLayer) == "function" then
  Hud.GameOpenLayer = OnOpenSoccerConstantMenuLayer
  OnOpenSoccerConstantMenuLayer = function(layer, index, ...)
    if layer == furor_hud.PROMPT.LAYER then
      pcall(Hud.PromptOpened)
    end
    return Hud.GameOpenLayer(layer, index, ...)
  end
end
-- ===== EVT Furor hud END =====
