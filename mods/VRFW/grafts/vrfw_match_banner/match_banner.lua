-- ===== EVT VRFW match banner BEGIN =====
VRFW = VRFW or {}
VRFW.match_banner = VRFW.match_banner or {}
VRFW.match_banner.STATE = @crc:CMND_VRFW_RULE_BANNER@
VRFW.match_banner.SHOW = @crc:CMND_VRFW_RULE_BANNER_SHOW@
-- The default look (layout units): the retail telop's strip, used by every banner whose show picked no look.
VRFW.match_banner.TOP = 40               -- the strip's top under the keeper bar locators
VRFW.match_banner.HEIGHT = 72            -- the strip's height (the retail telop's own)
VRFW.match_banner.WIDTH = 1100           -- the strip's width
VRFW.match_banner.SLIDE = 2200           -- how far it slides in and out
-- text key -> the look its last VRFW.match_banner.show picked (nil = the default look)
VRFW.match_banner.looks = VRFW.match_banner.looks or {}
VRFW.match_banner.IN_MS = 350
VRFW.match_banner.OUT_MS = 350
-- the text's height as a share of the strip's height (the retail telop: 70 of 72 at 0.9); its width follows from
-- its own measured width at that height, so the letters keep their proportions on any strip
VRFW.match_banner.TEXT_SCALE = 0.9
-- the share of the strip's width (at most WIDTH) the text may fill; a longer text shrinks as a whole
VRFW.match_banner.TEXT_ROOM = 0.9
VRFW.match_banner.SETTLE = 1
VRFW.match_banner.SNAP = 2
VRFW.match_banner.LOGS = 0
VRFW.match_banner.MAX_LOGS = 30

-- one local for the whole block (the chunk's local budget is shared): the constants, the state and the functions
local match_banner = {
  LAYER = @crc:vrfw_match_banner@,
  KEEPER_BARS = @crc:soccer00_01_kp_scoreboard_kp@,
  QUAD = @crc:_camera_telop01@,
  TEXTURE_SLOT = @crc:camera_telop01@,        -- the quad's texture slot (a look's own strip sprite)
  PAINT = "VRFW.match_banner.strip",          -- the id of the painted strip's paint and of its atlas waits
  QUAD_W = 350, QUAD_H = 72,                  -- the quad node's size at scale 1 (layout units)
  TEXT = @crc:_text_telop01@,
  TEXT_W = 334, TEXT_H = 70,                  -- the text node's box at scale 1 (the game squeezes a wider text into it)
  TEXT_SIZE = @crc:CMND_GET_MENU_TEXT_RECT_SIZE@,
  SET_POS = @crc:CMND_SET_LAYER_LOCAL_POS@,
  SET_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,
  SET_TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,
  MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@,
  LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
  IS_OPEN = @crc:CMND_IS_OPEN_LAYER@,
  IS_LOADING = @crc:CMND_IS_LOADING_LAYER@,
  OPEN_ARRAY = @crc:CMND_OPEN_LAYER_ARRAY@,
  TEXT_ID = @crc:CMND_VRFW_TEXT_ID@,
  TEXT_GET = @crc:CMND_TEXT_GET@,
  -- Per-instance state (1 the retail strip, 2 the text, 3 the strip a look paints with its own sprite); a slot's measure
  -- of its layer's local units is its VRFW.hud_quad placer.
  SLOTS = 3,
  placers = {}, place = {}, shown = {}, ready = {},
  painted = nil,                              -- the atlas and sprite painted on slot 3 ("<atlas>|<sprite>")
  asked = {},                                 -- atlas path -> true once VRFW.paint.texture was asked for it
  texts = {},                                 -- text key -> the text in the game's language
  widths = {},                                -- text key -> its drawn width at scale 1 (false: not measurable)
  glyphs = {},                                -- character -> its drawn width at scale 1 ("" = the measure of «xx»)
  key = nil,                                  -- the text key on the text instance now
  init = false,
  why = nil,
  FEED = "VRFW.match_banner",                 -- the banners shown so far (Rust, at each banner's start)
  listened = false,                           -- the feed subscription was asked (once per VM)
  active = false,                             -- a banner may show: the state is asked each frame until it ends
}

function match_banner.Log(...)
  if VRFW.match_banner.LOGS >= VRFW.match_banner.MAX_LOGS then
    return
  end
  VRFW.match_banner.LOGS = VRFW.match_banner.LOGS + 1
  VRFW.match_banner.logger = VRFW.match_banner.logger or VRFW.logger.new("match_banner")
  VRFW.match_banner.logger.debug(...)
end

function match_banner.Why(why)
  if match_banner.why ~= why then
    match_banner.why = why
    match_banner.Log("step", why)
  end
end

--- VRFW.match_banner.show(key, seconds[, look]): shows text key `key` on the match banner for `seconds`
--- (CMND_VRFW_RULE_BANNER_SHOW) in `look`: nil = the default look, else a table of what differs: atlas (a texture
--- path) and sprite (a sprite name of it) paint the strip, top, height, width and slide (layout units) place it.
--- Answers the command's answer. Call only from OnInit, Step or another callback of a match HUD menu.
function VRFW.match_banner.show(key, seconds, look)
  VRFW.match_banner.looks[key] = look
  return VRFW.host.command(VRFW.match_banner.SHOW, key, seconds)
end

-- The banner now: {offset, key, top, height, width, slide, atlas, sprite}, or nil. offset -1 = out at the left, 0 = in
-- place, 1 = out at the right.
function match_banner.Look()
  local shown, since, length, key = VRFW.host.command(VRFW.match_banner.STATE)
  if shown ~= true or type(key) ~= "string" or key == "" then
    return nil
  end
  since, length = tonumber(since) or 0, tonumber(length) or 0
  local s = VRFW.match_banner
  local offset = 0
  if since < s.IN_MS then
    offset = -(1 - VRFW.tween.ease("smoothstep", since / s.IN_MS))
  elseif since > length - s.OUT_MS then
    offset = VRFW.tween.ease("smoothstep", (since - (length - s.OUT_MS)) / s.OUT_MS)
  end
  local own = s.looks[key] or {}
  return {offset = offset, key = key, top = own.top or s.TOP, height = own.height or s.HEIGHT,
    width = own.width or s.WIDTH, slide = own.slide or s.SLIDE, atlas = own.atlas, sprite = own.sprite}
end

function match_banner.Text(key)
  if match_banner.texts[key] == nil then
    local id = VRFW.host.command(match_banner.TEXT_ID, key)
    local s = (type(id) == "number" and id ~= 0) and VRFW.host.command(match_banner.TEXT_GET, id) or nil
    match_banner.texts[key] = type(s) == "string" and s or ""
    match_banner.Log("text", key, match_banner.texts[key])
  end
  return match_banner.texts[key]
end

-- The drawn width at scale 1 of the text of `key` on the text instance (scale set to 1 first), summed from its
-- characters: the game answers a text wider than the node's box with the width of the lines it breaks it into, so the
-- whole text is never measured at once (as VRFW's emblem grid labels). Each character between two «x», less «xx»,
-- measured once per VM. false when the instance cannot measure.
function match_banner.Measure(key)
  local layer = match_banner.LAYER
  VRFW.host.menu_command(match_banner.SET_SCALE, layer, 1, 1, 1, 1)
  match_banner.place[2] = nil                 -- placed again at its scale
  local function width(text)
    local ok, w = VRFW.host.try_menu_command(match_banner.TEXT_SIZE, layer, 1, match_banner.TEXT, text)
    w = ok and tonumber(w) or nil
    return w ~= nil and w > 0 and w < 4000 and w or nil
  end
  local glyphs = match_banner.glyphs
  glyphs[""] = glyphs[""] or width("xx")
  if glyphs[""] == nil then
    return false
  end
  local total = 0
  for ch in match_banner.Text(key):gmatch("[\1-\127\194-\244][\128-\191]*") do
    if glyphs[ch] == nil then
      local framed = width("x" .. ch .. "x")
      if framed == nil then
        return false
      end
      glyphs[ch] = math.max(0, framed - glyphs[""])
    end
    total = total + glyphs[ch]
  end
  match_banner.Log("text width", key, total)
  return total
end

-- slot 1 = the retail strip (layer instance 0), 2 = the text (layer instance 1), 3 = the painted strip (instance 2)
function match_banner.IsStrip(slot)
  return slot ~= 2
end

function match_banner.Node(slot)
  return match_banner.IsStrip(slot) and match_banner.QUAD or match_banner.TEXT
end

-- A slot's VRFW.hud_quad placer (its node's measure of the layer's local units), made on first use.
function match_banner.Placer(slot)
  local placer = match_banner.placers[slot]
  if placer == nil then
    placer = VRFW.hud_quad.new(match_banner.LAYER, slot - 1, match_banner.Node(slot), nil)
    match_banner.placers[slot] = placer
  end
  return placer
end

-- Measures a slot's mapping (layer local units -> screen) over a few frames; logs once when the slot cannot be placed.
function match_banner.Probe(slot)
  local placer = match_banner.Placer(slot)
  local was = placer.mapping
  local ok = placer:probe()
  if placer.mapping == false and was ~= false then
    match_banner.Log("slot", slot, "its node cannot be measured: hidden")
  end
  return ok
end

-- Returns the screen centre x, the locators' y and the scoreboard's scale.
function match_banner.Box()
  local own_x, own_y, rival_x, _, board_x = VRFW.hud_quad.scoreboard()
  if own_x == nil then
    return nil
  end
  return (own_x + rival_x) / 2, own_y, board_x
end

-- A slot's local position and scale so that its node's box fits the banner's box.
function match_banner.Target(slot, map, look)
  local centre_x, locator_y, board_x = match_banner.Box()
  if centre_x == nil then
    return nil
  end
  local board_y = board_x * map.unit_y / map.unit_x
  local width, height, source_w, source_h
  if match_banner.IsStrip(slot) then
    width, height = look.width, look.height
    source_w, source_h = match_banner.QUAD_W, match_banner.QUAD_H
  else
    -- one scale for both axes: the text's height follows the strip's as in the retail telop; a text wider than the
    -- node's box (squeezed into it by the game) gets its box widened by its measured width, so it draws unsqueezed;
    -- a text longer than the room shrinks as a whole
    local s = VRFW.match_banner
    local glyph = look.height / match_banner.QUAD_H * s.TEXT_SCALE
    local drawn = match_banner.widths[look.key] or match_banner.TEXT_W
    local room = math.min(look.width, s.WIDTH) * s.TEXT_ROOM
    if drawn * glyph > room then
      glyph = room / drawn
    end
    width = math.max(drawn, match_banner.TEXT_W) * glyph
    height = match_banner.TEXT_H * glyph
    source_w, source_h = match_banner.TEXT_W, match_banner.TEXT_H
  end
  local top = look.top + (match_banner.IsStrip(slot) and 0 or (look.height - height) / 2)
  local target_x = centre_x + (look.offset * look.slide - width / 2) * board_x
  local target_y = locator_y - top * board_y
  local sx = width * board_x / (map.unit_x * source_w)
  local sy = height * board_y / (map.unit_y * source_h)
  local px = (target_x - map.origin_x) / map.unit_x - sx * map.node_x / map.unit_x
  local py = (target_y - map.origin_y) / map.unit_y - sy * map.node_y / map.unit_y
  return px, py, sx, sy
end

-- Places a slot; answers whether it sits where it should (shown from then on).
function match_banner.Place(slot, look)
  local layer, i = match_banner.LAYER, slot - 1
  local map = match_banner.Placer(slot).mapping
  local place = match_banner.place[slot]
  if place and place.wait > 0 then
    place.wait = place.wait - 1
    return place.settled
  end
  if place then
    local x, y = VRFW.hud_quad.global(layer, i, match_banner.Node(slot))
    if x ~= nil then
      local origin_x = x - map.unit_x * place.px - place.sx * map.node_x
      local origin_y = y - map.unit_y * place.py - place.sy * map.node_y
      local error_x, error_y = origin_x - map.origin_x, origin_y - map.origin_y
      if math.abs(error_x) <= VRFW.match_banner.SNAP and math.abs(error_y) <= VRFW.match_banner.SNAP then
        place.settled = true
      end
      if math.abs(error_x) > 0.5 or math.abs(error_y) > 0.5 then
        map.origin_x, map.origin_y = origin_x, origin_y
      end
    end
  end
  local px, py, sx, sy = match_banner.Target(slot, map, look)
  if px == nil then
    return false
  end
  if place == nil or math.abs(place.px - px) > 0.05 or math.abs(place.py - py) > 0.05 or math.abs(place.sx - sx) > 0.0005
      or math.abs(place.sy - sy) > 0.0005 then
    VRFW.host.menu_command(match_banner.SET_SCALE, layer, sx, sy, 1, i)
    VRFW.host.menu_command(match_banner.SET_POS, layer, px, py, 0, i)
    place = {px = px, py = py, sx = sx, sy = sy, wait = VRFW.match_banner.SETTLE,
      settled = place ~= nil and place.settled, frames = place ~= nil and place.frames + 1 or 0}
    match_banner.place[slot] = place
  end
  return place.settled or place.frames > 1
end

-- The strips keep the retail telop's quad, without text; the text instance shows the text only.
function match_banner.Prepare(slot)
  local layer, i = match_banner.LAYER, slot - 1
  match_banner.ready[slot] = true
  if match_banner.IsStrip(slot) then
    VRFW.host.menu_command(match_banner.SET_TEXT, layer, match_banner.TEXT, "", i)
  else
    VRFW.host.menu_command(match_banner.MESH_VISIBLE, layer, match_banner.QUAD, false, i)
  end
end

function match_banner.Hide(slot)
  if match_banner.shown[slot] then
    match_banner.shown[slot] = false
    VRFW.host.menu_command(match_banner.LAYER_VISIBLE, match_banner.LAYER, slot - 1, false)
  end
end

-- Paints a look's own strip sprite on slot 3 (a VRFW.paint paint: again after every setup of the instance); false while
-- its atlas is still coming in (asked once per atlas, VRFW.paint.texture).
function match_banner.PaintStrip(look)
  if not VRFW.paint.texture_in(look.atlas) then
    if not match_banner.asked[look.atlas] then
      match_banner.asked[look.atlas] = true
      VRFW.paint.texture(look.atlas, match_banner.PAINT, function(path)
        match_banner.Log("atlas in", path)
      end)
    end
    return false
  end
  local painted = look.atlas .. "|" .. look.sprite
  if match_banner.painted ~= painted then
    match_banner.painted = painted
    local atlas, sprite = VRFW.crc32(look.atlas), VRFW.crc32(look.sprite)
    VRFW.paint.on(match_banner.LAYER, 2, match_banner.PAINT, function(layer, i)
      VRFW.host.menu_command(VRFW.commands.SET_SPRITE, layer, atlas, sprite, match_banner.TEXTURE_SLOT, 0, i)
    end)
  end
  return true
end

function match_banner.HideAll()
  for slot = 1, match_banner.SLOTS do
    match_banner.Hide(slot)
    if match_banner.place[slot] then
      match_banner.place[slot].frames = 0
    end
  end
end

-- Subscribes this VM to the feed once; a VM no feed reaches shows no banner.
function match_banner.Listen()
  match_banner.listened = true
  local function heard() match_banner.active = true end
  if not VRFW.menu_event.listen(match_banner.FEED, "VRFW.match_banner", heard, heard) then
    match_banner.Log("no menu feed reaches this menu: no rule banner")
  end
end

function match_banner.Step()
  if not match_banner.listened then
    match_banner.Listen()
  end
  if not match_banner.active then
    return
  end
  local look = match_banner.Look()
  if look == nil then
    match_banner.active = false
    match_banner.Why("no banner")
    match_banner.HideAll()
    return
  end
  if VRFW.host.menu_command(match_banner.IS_OPEN, match_banner.KEEPER_BARS, 0) ~= true then
    match_banner.Why("keeper bar layer closed")
    match_banner.HideAll()
    return
  end
  if VRFW.host.menu_command(match_banner.IS_OPEN, match_banner.LAYER) ~= true then
    for slot = 1, match_banner.SLOTS do
      match_banner.ready[slot], match_banner.shown[slot] = false, false
      match_banner.Placer(slot):reset()
      match_banner.place[slot] = nil
    end
    match_banner.init, match_banner.key, match_banner.painted = false, nil, nil
    VRFW.host.menu_command(match_banner.OPEN_ARRAY, match_banner.LAYER)
    match_banner.Why("opening the layer")
    return
  end
  if VRFW.host.menu_command(match_banner.IS_LOADING, match_banner.LAYER) == true then
    match_banner.Why("layer loading")
    return
  end
  if not match_banner.init then
    match_banner.init = true
    for slot = 1, match_banner.SLOTS do
      VRFW.host.menu_command(match_banner.LAYER_VISIBLE, match_banner.LAYER, slot - 1, false)
      match_banner.shown[slot] = false
    end
  end
  for slot = 1, match_banner.SLOTS do
    if not match_banner.ready[slot] then
      match_banner.Prepare(slot)
    end
    match_banner.Probe(slot)
  end
  if match_banner.key ~= look.key then
    match_banner.key = look.key
    VRFW.host.menu_command(match_banner.SET_TEXT, match_banner.LAYER, match_banner.TEXT, match_banner.Text(look.key), 1)
    if match_banner.widths[look.key] == nil then
      match_banner.widths[look.key] = match_banner.Measure(look.key)
    end
  end
  -- the strip of this look: its own painted sprite (slot 3, once its atlas is in) or the retail one (slot 1)
  local strip = 1
  if look.atlas ~= nil and look.sprite ~= nil then
    if not match_banner.PaintStrip(look) then
      match_banner.Why("strip atlas loading")
      match_banner.HideAll()
      return
    end
    strip = 3
  end
  match_banner.Hide(strip == 1 and 3 or 1)
  match_banner.Why("drawing")
  for _, slot in ipairs({strip, 2}) do
    if match_banner.Placer(slot).mapping and match_banner.Place(slot, look) and not match_banner.shown[slot] then
      match_banner.shown[slot] = true
      VRFW.host.menu_command(match_banner.LAYER_VISIBLE, match_banner.LAYER, slot - 1, true)
    end
  end
end

-- The quad probe and the scoreboard's locators.
@HUD_QUAD@
-- Runs every frame of the match HUD.
@HUD_FRAME@
-- frame-calls: asks the banner state only from a banner's start (the feed VRFW.match_banner) until it ends; idle frames call nothing
VRFW.hud_frame.on(function() match_banner.Step() end)
-- ===== EVT VRFW match banner END =====
