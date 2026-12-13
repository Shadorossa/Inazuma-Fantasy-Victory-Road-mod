-- Victory Road Deluxe totem level-up pop (match play HUD). Each time a totem gains a level, Features/Souls/Scripts/lib/souls/pop.lua queues a pop
-- (CMND_VICTORYROADDELUXE_TOTEM_LEVEL_POP(seen) -> seq, scene, hdl, text, bubbles, timing, sizes; [config.totem_level_pop]),
-- announced by the menu feed VictoryRoadDeluxe.totem_level_pop (newest seq, scene): the command is asked only when it
-- names a pop newer than the last one taken, and nothing runs while no pop is due or shown;
-- this block draws it over that player's head and keeps it there while he moves: a small speech bubble in the colours of
-- the aura type, its tail pointing down to the head, with «+Nv.2» in it. It pops in (scale and fade in), stays, then
-- rises and fades out. While a cut-in or a match scene plays (scene = 1) every pop is hidden; its time runs on, and it
-- shows again after the scene only while that time is not over.
-- Layer victoryroaddeluxe_totem_level_pop (Features/Souls/Menus/soul_level_pop/soul_level_pop.toml: 8 instances = 4 pops). Each pop is two
-- instances: the bubble (instance 2 x slot: its quad shows the aura type's bubble sprite of the image in Features/Souls/Menus/soul_level_pop/soul_level_pop.toml, scaled
-- to the bubble's size; no text) and the text (instance 2 x slot + 1: quad hidden, the telop's text node at the text
-- scale). The bubble's width is the narrowest of the type's sprites that holds the text (the game's measure of the text; a
-- per-character estimate when it answers nothing) plus the side room.
-- Placement is the game's own for the face bubbles over a player: the head position (the chara info 10) through the match
-- camera gives the layer position; layout offsets go through the game's layout -> position conversion. The node offset
-- is one for every instance (the same quad node of the same layer: the 2026-11-24 log measured -594, 98 on all 8 instances
-- of 15 HUDs): instance 0 measures it per HUD, again until two measures agree (the telop's open animation moves the node
-- at first), and every instance takes it. Wrapper of PostStep only; nothing runs at chunk load but definitions.
local pack, unpack = table.pack, table.unpack
-- An include patch runs at the including menu's INCLUDE call, before that menu's patch files: VRFW.host and
-- VRFW.commands do not exist yet there, so the wraps are queued (library/vrfw_early_wrap.lua) and the command ids are
-- read at call time.
@EARLY_WRAP@
local Cmd = setmetatable({}, {
  __index = function(_, name)
    return VRFW.commands[name]
  end,
})

-- The hash of a name, computed once per name.
local Id = setmetatable({}, {
  __index = function(ids, name)
    local id = VRFW.crc32(name)
    rawset(ids, name, id)
    return id
  end,
})

local Names = {
  layer = "victoryroaddeluxe_totem_level_pop",
  quad = "_camera_telop01",
  text = "_text_telop01",
  texture_slot = "camera_telop01",
  atlas = "#/menu/02_btl/victoryroaddeluxe_totem_pop/victoryroaddeluxe_totem_pop.g4tx",
  log_tag = "victoryroaddeluxe_totem_level_pop",
}

-- Commands of the game without a known name.
local Game = {
  chara_info = 3748253003,       -- (handle, 10) -> has, x, y, z: the player's head
  world_to_screen = 4235687578,  -- (x, y, z, true) -> screen x, y
  layout_to_position = 1192474820, -- (dx, dy) -> ok, x, y: a layout offset as a layer position offset
}

local Pop = {
  quad_width = 350, quad_height = 72,   -- the quad node's size at scale 1 (layout units)
  slots = 4,                            -- pops at once (two instances each)
  appear_from = 0.6,                    -- the pop's scale when it starts to appear
  overshoot = 1.70158,                  -- the ease-out's overshoot while it appears
  head_info = 10,                       -- the chara info that gives the head position
  probe_step = 100,
  probe_wait = 2,
  probe_agree = 1.5,                    -- two node measures closer than this (position units) are taken
  probe_rounds = 40,                    -- measures at most (then the last one is taken)
  measure_min = 1, measure_max = 4000,  -- a text width outside this is no measure
  longest_dt = 0.5,                     -- the longest frame counted (a hitch moves the pops this much)
}

local S = { seen = 0, init = false, texture_asked = false, conv = nil, node = {}, probe = {}, ready = {}, pops = {}, scene = false,
  newest = 0, listened = false, prepared = false }
local FEED = "VictoryRoadDeluxe.totem_level_pop"
local log = nil
local logged_node = nil   -- the node offset last written to the log (a HUD that measures the same one says nothing)

local function Log(...)
  log = log or VRFW.logger.new(Names.log_tag)
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
  log(table.concat(parts, " "))
end

local function Menu(...)
  return VRFW.host.menu_command(...)
end

local function Command(...)
  return VRFW.host.command(...)
end

local function Global(i, node)
  local x, y = Menu(Cmd.GET_MESH_GLOBAL_POSITION, Id[Names.layer], i, node)
  if type(x) ~= "number" or type(y) ~= "number" then return nil end
  return x, y
end

-- The node offset of the layer's instances from their layer position, in position units at scale 1:
-- global = origin + unit * position + scale * node. Measured on instance 0 again until two measures agree; every
-- instance takes the answer.
local function Probe(i)
  if S.node[i] ~= nil then return S.node[i] ~= false end
  if i ~= 0 then
    if S.node[0] == nil then return false end
    S.node[i] = S.node[0]
    return S.node[i] ~= false
  end
  local layer, node = Id[Names.layer], Id[Names.quad]
  local p = S.probe[i]
  if p == nil or p.stage == 0 then
    p = p or { rounds = 0 }
    p.stage, p.wait = 1, Pop.probe_wait
    S.probe[i] = p
    Menu(Cmd.SET_LAYER_LOCAL_SCALE, layer, 1, 1, 1, i)
    Menu(Cmd.SET_LAYER_LOCAL_POS, layer, 0, 0, 0, i)
    return false
  end
  if p.wait > 0 then
    p.wait = p.wait - 1
    return false
  end
  local x, y = Global(i, node)
  if x == nil then
    S.node[i] = false
    Log("instance", i, "no global position for its node: off")
    return false
  end
  local step = Pop.probe_step
  if p.stage == 1 then
    p.x1, p.y1, p.stage, p.wait = x, y, 2, Pop.probe_wait
    Menu(Cmd.SET_LAYER_LOCAL_POS, layer, step, step, 0, i)
    return false
  end
  if p.stage == 2 then
    p.x2, p.y2, p.stage, p.wait = x, y, 3, Pop.probe_wait
    Menu(Cmd.SET_LAYER_LOCAL_POS, layer, 0, 0, 0, i)
    Menu(Cmd.SET_LAYER_LOCAL_SCALE, layer, 2, 2, 1, i)
    return false
  end
  local unit_x, unit_y = (p.x2 - p.x1) / step, (p.y2 - p.y1) / step
  if math.abs(unit_x) < 0.01 or math.abs(unit_y) < 0.01 then
    S.node[i] = false
    Log("instance", i, "its position does not move its node: off")
    return false
  end
  local nx, ny = (x - p.x1) / unit_x, (y - p.y1) / unit_y
  p.rounds = p.rounds + 1
  local agree = p.nx ~= nil and math.abs(nx - p.nx) <= Pop.probe_agree and math.abs(ny - p.ny) <= Pop.probe_agree
  if not agree and p.rounds < Pop.probe_rounds then
    p.nx, p.ny, p.stage = nx, ny, 0
    return false
  end
  S.node[i] = { x = nx, y = ny }
  Menu(Cmd.SET_LAYER_LOCAL_SCALE, layer, 1, 1, 1, i)
  local said = string.format("%.1f %.1f", nx, ny)
  if said ~= logged_node or not agree then
    logged_node = said
    Log("node offset", said, "after", p.rounds, agree and "measures" or "measures (never agreed)")
  end
  return true
end

-- Layout units -> position units (the game's conversion, measured once per HUD; y up).
local function Conversion()
  if S.conv == nil then
    local probe = Pop.probe_step
    local ok, x, y = Menu(Game.layout_to_position, probe, probe)
    if ok and type(x) == "number" and type(y) == "number" and x ~= 0 and y ~= 0 then
      S.conv = { x = x / probe, y = y / probe }
    else
      S.conv = { x = 1, y = 1 }
    end
  end
  return S.conv
end

-- The player's head in layer position units; nil off the pitch or off camera.
local function Head(hdl)
  local has, x, y, z = Command(Game.chara_info, hdl, Pop.head_info)
  if has ~= true or type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then return nil end
  local sx, sy = Command(Game.world_to_screen, x, y, z, true)
  if type(sx) ~= "number" or type(sy) ~= "number" or (sx == x and sy == y) or (sx == 0 and sy == 0) then return nil end
  return sx, -sy
end

local function Hide(slot)
  local pop = S.pops[slot]
  if pop and pop.shown then
    pop.shown = false
    Menu(Cmd.SET_LAYER_VISIBLE, Id[Names.layer], 2 * slot, false)
    Menu(Cmd.SET_LAYER_VISIBLE, Id[Names.layer], 2 * slot + 1, false)
  end
end

-- An instance's fixed look: the bubble instance has no text, the text instance no quad.
local function Prepare(i)
  S.ready[i] = true
  if i % 2 == 0 then
    Menu(Cmd.SET_MENU_TEXT_STRING, Id[Names.layer], Id[Names.text], "", i)
  else
    Menu(Cmd.SET_MESH_VISIBLE, Id[Names.layer], Id[Names.quad], false, i)
  end
end

-- Whether the bubble atlas is in; it is asked for once and the framework waits for it (VRFW.paint.texture).
local function TextureReady()
  if not S.texture_asked then
    S.texture_asked = true
    VRFW.paint.texture(Names.atlas, Names.log_tag, function(path)
      Log("atlas in", path)
    end)
  end
  return VRFW.paint.texture_in(Names.atlas)
end

-- "crc:width;crc:width;..." -> { { sprite, width }, ... } narrowest first.
local function Bubbles(s)
  local list = {}
  for crc, w in string.gmatch(tostring(s or ""), "(%d+):(%d+)") do list[#list + 1] = { sprite = tonumber(crc), width = tonumber(w) } end
  table.sort(list, function(a, b) return a.width < b.width end)
  return list
end

-- A new pop takes a free slot, else the oldest one.
local function Start(r)
  local slot, oldest = nil, nil
  for s = 0, Pop.slots - 1 do
    local pop = S.pops[s]
    if pop == nil then
      slot = s
      break
    end
    if oldest == nil or pop.t > S.pops[oldest].t then oldest = s end
  end
  if slot == nil then
    slot = oldest
    Hide(slot)
  end
  S.pops[slot] = { hdl = r[3], text = tostring(r[4] or ""), bubbles = Bubbles(r[5]), appear = math.max(0.01, tonumber(r[6]) or 0),
    hold = math.max(0, tonumber(r[7]) or 0), out = math.max(0.01, tonumber(r[8]) or 0), body = tonumber(r[9]) or 0,
    tail = tonumber(r[10]) or 0, lift = tonumber(r[11]) or 0, rise = tonumber(r[12]) or 0, text_scale = tonumber(r[13]) or 1,
    pad = tonumber(r[14]) or 0, text_y = tonumber(r[15]) or 0, t = 0, shown = false,
    dressed = false }
  Log("pop", r[1], "hdl", r[3], S.pops[slot].text, "slot", slot)
end

-- The text's width at scale 1 (layout units): the game's measure, or nil (logged) when it gives none.
local function TextWidth(i, pop)
  local w = Menu(Cmd.GET_MENU_TEXT_RECT_SIZE, Id[Names.layer], i, Id[Names.text], pop.text)
  if type(w) == "number" and w > Pop.measure_min and w < Pop.measure_max then return w end
  Log("the game gave no width for", pop.text, "(", tostring(w), "): the pop is not shown")
  return nil
end

-- The pop's text and bubble sprite, on its instances before they are first shown.
local function Dress(slot, pop)
  local layer, bubble, label = Id[Names.layer], 2 * slot, 2 * slot + 1
  pop.dressed = true
  Menu(Cmd.SET_MENU_TEXT_STRING, layer, Id[Names.text], pop.text, label)
  local text_width = TextWidth(label, pop)
  if text_width == nil then return end   -- pop.width stays nil: the pop is hidden
  local need = text_width * pop.text_scale + 2 * pop.pad
  local pick = pop.bubbles[#pop.bubbles]
  for _, b in ipairs(pop.bubbles) do
    if b.width >= need then
      pick = b
      break
    end
  end
  if pick == nil then
    pop.width = need
    Menu(Cmd.SET_MESH_VISIBLE, layer, Id[Names.quad], false, bubble)
  else
    -- the widest sprite is stretched when even it is too narrow
    pop.width = math.max(pick.width, need)
    Menu(Cmd.SET_MESH_VISIBLE, layer, Id[Names.quad], true, bubble)
    Menu(Cmd.SET_SPRITE, layer, Id[Names.atlas], pick.sprite, Id[Names.texture_slot], 0, bubble)
  end
end

-- The feed's delivery: the newest queued pop and the scene flag (no numbers: no match).
local function Heard(newest, scene)
  S.newest = type(newest) == "number" and newest or 0
  S.scene = scene == 1
  if S.newest < S.seen then S.seen = 0 end   -- the queue was cleared (a new match): the next pop is new
end

-- Subscribes this VM to the pops' feed once.
local function Listen()
  S.listened = true
  if not VRFW.menu_event.listen(FEED, Names.log_tag, Heard) then
    Log("no menu feed reaches this menu: no level pops here")
  end
end

local function Poll()
  for _ = 1, Pop.slots do
    local r = pack(Command(Cmd.VICTORYROADDELUXE_TOTEM_LEVEL_POP, S.seen))
    local seq = r[1]
    S.scene = r[2] == 1
    if type(seq) ~= "number" or seq <= S.seen then
      S.seen = math.max(S.seen, S.newest)   -- the announced pops are past their age: taken as seen
      return
    end
    S.seen = seq
    Start(r)
  end
end

-- The pop's scale, alpha and rise (layout units) at its time; nil = over.
local function Look(pop)
  local t = pop.t
  if t < pop.appear then
    local u = t / pop.appear
    local c = Pop.overshoot
    local e = 1 + (c + 1) * (u - 1) ^ 3 + c * (u - 1) ^ 2
    return Pop.appear_from + (1 - Pop.appear_from) * e, u, 0
  end
  t = t - pop.appear
  if t < pop.hold then return 1, 1, 0 end
  t = t - pop.hold
  if t < pop.out then
    local v = t / pop.out
    return 1, 1 - v, pop.rise * (1 - (1 - v) ^ 2)
  end
  return nil
end

-- Instance i's box (w x h position units) centred on (cx, cy) at scale (sx, sy).
local function Place(i, cx, cy, w, h, sx, sy)
  local n = S.node[i]
  local layer = Id[Names.layer]
  Menu(Cmd.SET_LAYER_LOCAL_SCALE, layer, sx, sy, 1, i)
  Menu(Cmd.SET_LAYER_LOCAL_POS, layer, cx - w / 2 - sx * n.x, cy + h / 2 - sy * n.y, 0, i)
end

local function Draw(slot, pop, dt)
  pop.t = pop.t + dt
  local k, alpha, rise = Look(pop)
  if k == nil then
    Hide(slot)
    S.pops[slot] = nil
    return
  end
  if S.scene then
    Hide(slot)
    return
  end
  local bubble, label = 2 * slot, 2 * slot + 1
  if not S.node[bubble] or not S.node[label] then return end
  local hx, hy = Head(pop.hdl)
  if hx == nil then
    Hide(slot)
    return
  end
  if not pop.dressed then Dress(slot, pop) end
  if pop.width == nil then
    Hide(slot)
    return
  end
  local cv = Conversion()
  -- the bubble grows from its tail tip, which sits `lift` (+ the rise) above the head
  local w, body, tail = pop.width * k, pop.body * k, pop.tail * k
  local tip = hy + (pop.lift + rise) * cv.y
  local height = body + tail
  Place(bubble, hx, tip + height / 2 * cv.y, w * cv.x, height * cv.y, w / Pop.quad_width, height / Pop.quad_height)
  -- the text: centred on the body
  local s = pop.text_scale * k
  local text_y = tip + (tail + body / 2 + pop.text_y * k) * cv.y
  Place(label, hx, text_y, Pop.quad_width * s * cv.x, Pop.quad_height * s * cv.y, s, s)
  local layer = Id[Names.layer]
  Menu(Cmd.SET_LAYER_MODEL_ALPHA, layer, bubble, 0, alpha)
  Menu(Cmd.SET_MENU_TEXT_ALPHA, layer, label, Id[Names.text], alpha)
  if not pop.shown then
    pop.shown = true
    Menu(Cmd.SET_LAYER_VISIBLE, layer, bubble, true)
    Menu(Cmd.SET_LAYER_VISIBLE, layer, label, true)
  end
end

local function step()
  if not S.listened then Listen() end
  local layer = Id[Names.layer]
  if VRFW.host.layers.open(layer) ~= true then
    S.init, S.conv, S.prepared = false, nil, false
    S.node, S.probe, S.ready, S.pops = {}, {}, {}, {}
    Menu(Cmd.OPEN_LAYER_ARRAY, layer)
    return
  end
  -- prepared, no new pop announced and none shown: nothing to ask, nothing to draw
  if S.prepared and S.newest <= S.seen and next(S.pops) == nil then return end
  if Menu(Cmd.IS_LOADING_LAYER, layer) == true then return end
  -- the layer opens with its instances visible at the telop's place: hidden until a pop places them
  if not S.init then
    S.init = true
    for i = 0, 2 * Pop.slots - 1 do Menu(Cmd.SET_LAYER_VISIBLE, layer, i, false) end
  end
  if not TextureReady() then return end
  local all = true
  for i = 0, 2 * Pop.slots - 1 do
    if not S.ready[i] then Prepare(i) end
    if S.node[i] == nil then
      Probe(i)
      all = false
    end
  end
  if not all then return end
  S.prepared = true
  if S.newest > S.seen then Poll() end
  if next(S.pops) == nil then return end
  local dt = Command(Cmd.FRAME_SECONDS)
  if type(dt) ~= "number" or dt < 0 then
    -- no made-up frame time: the pops wait (logged once) until the game gives one
    if not S.no_clock then
      S.no_clock = true
      Log("the game gave no frame time (", tostring(dt), "): the pops do not move")
    end
    return
  end
  dt = math.min(dt, Pop.longest_dt)
  for slot = 0, Pop.slots - 1 do
    local pop = S.pops[slot]
    if pop then Draw(slot, pop, dt) end
  end
end

-- Draws the pops every frame after the game's step; a failure is logged once and the match goes on.
local function post_step(retail_post_step, ...)
  local result = pack(retail_post_step(...))
  local ok, problem = pcall(step)
  if not ok then
    log = log or VRFW.logger.new(Names.log_tag)
    log.once("step_failed", "step failed: " .. tostring(problem))
  end
  return unpack(result, 1, result.n)
end

wrap_when_hosted("PostStep", function(retail)
  return function(...)
    return post_step(retail, ...)
  end
end, { id = Names.log_tag .. ".PostStep" })
