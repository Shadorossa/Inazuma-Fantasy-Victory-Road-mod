@CONFIG@
-- BasicQOL match HUD, the effects stacked in the match (soccer_team_buff_icon_list_menu; docs/mods/basicqol.md B15): a
-- row of tiles under the pitch minimap, one per effect the user's team gained in the match (a passive that stacks: a
-- goal, a steal, a save...) and per one a rival gained against it (red plate). The passives a player always carries stay
-- in the passive strip (hud_passives.lua). An effect that reaches one player alone shows while he is the controlled one.
-- A tile is a copy of the game's team buff tile: its icon, and its amount now in the percent bar under it. Under the bar
-- one mark per stack it can take, the gained ones lit; at the foot of the icon a line that empties, for an effect that
-- ends by itself.
-- Data: the menu feed VRFW.passive_stacks (VRFW passive engine, sent only when a number changed). Place: the menu event
-- BasicQOL.MinimapBox of minimap.lua, so nothing shows until the map stands on its place nor while the game hides the
-- map (a duel, a cut-in). Layers:
-- Features/HudLayout/match_stacks.toml; names and sizes: stacks_layout.toml; tunables: options.toml stacks_*.
@HUD_QUAD@

BasicQOL = BasicQOL or {}

local L = @STACKS@
local FEED, FIELDS = "VRFW.passive_stacks", 9
local OWNER = "BasicQOL.match_stacks"
local BOX_EVENT = @BOX_EVENT@   -- the menu event of minimap.lua
local TILE, BAR = VRFW.crc32(L.tile), VRFW.crc32(L.bar)
local ATLAS = VRFW.crc32(L.atlas)
-- The thin quads of tile i are the instances i * PARTS + part of the bar layer.
local PARTS, BACK, LEFT, MARKS = 3, 0, 1, 2
local TIME_H, TIME_IN, MARK_H, MARK_GAP = 5, 4, 5, 3   -- tile units: the line's height and its margin, the marks' height and gap
-- The tile's other parts (layout soccer00_51), as in hud_passives.lua.
local ICON_SLOT = @crc:icon_teambuff_dmy01@
local TARGET_MESH = @crc:_icon_teambuff_tgt_dmy01@
local PERCENT_BASE = @crc:_gtxt_teambuff_per_base01@
local PERCENT_NODE = @crc:_num_teambuff_per01@
local DECIMAL_NODE = @crc:_num_teambuff_per02@
local PERCENT_NUMBER = @crc:num_teambuff_per01@
local PERCENT_DEBUFF = @crc:num_teambuff_per02@
local TIME_NUMBER = @crc:num_teambuff_time01@
local COUNT_NUMBER = @crc:num_combo01@

local M = BasicQOL.match_stacks or {}
BasicQOL.match_stacks = M
M.effects = M.effects or {}   -- the feed's effects: { id, to, n, max, value, percent, rival, ends, lasts } (`ends` below 0: the match stands still, minus the ms left)
M.quads = M.quads or {}       -- ["<layer>:<instance>"] = { layer, inst, placer, shown, settled, at }
M.tiles = M.tiles or {}       -- the effects drawn now, by tile
M.drawn = M.drawn or {}       -- [tile] = the key of what it draws
M.frame = M.frame or 0

local function cfg(name)
  return BasicQOL.hud_layout[name]
end

local function menu(...)
  return VRFW.host.menu_command(...)
end

local function log(...)
  M.logger = M.logger or VRFW.logger.new("BasicQOL match stacks:", VRFW.logger.FEW_LINES)
  M.logger(...)
end

-- The feed: FIELDS numbers per effect (passives.lua K.GAINS_FEED).
local function on_feed(...)
  local v = { ... }
  M.effects = {}
  for at = 1, #v - FIELDS + 1, FIELDS do
    M.effects[#M.effects + 1] = { id = v[at], to = v[at + 1], n = v[at + 2], max = v[at + 3], value = v[at + 4],
      percent = v[at + 5] == 1, rival = v[at + 6] == 1, ends = v[at + 7], lasts = v[at + 8] }
  end
  M.dirty = true
end

local function on_box(left, right, bottom, unit, map_shown)
  if type(left) == "number" and type(unit) == "number" and unit > 0 then
    local b = M.box
    M.map_shown, M.dirty = map_shown == true, true
    if b ~= nil and b.left == left and b.right == right and b.bottom == bottom and b.unit == unit then
      return   -- the map only came or went: the tiles stand where they stood
    end
    M.box = { left = left, right = right, bottom = bottom, unit = unit }
    for _, q in pairs(M.quads) do
      q.settled = false
    end
  end
end

-- Subscribes once, from the first layer set-up (never at load).
local function listen()
  if M.listening then
    return
  end
  M.listening = true
  if not VRFW.menu_event.listen(FEED, OWNER, on_feed) then
    log("no menu feed reaches this menu: no stacked effects under the map")
  end
  local function ask()
    VRFW.menu_event.emit(BOX_EVENT .. ":ask")
  end
  if VRFW.menu_event.on(BOX_EVENT, 0, OWNER .. "_box", on_box, ask) then
    ask()
  end
end

-- The time now on the clock the feed's ends are on (the difference of the two clocks is asked once).
local function now()
  local ms = VRFW.host.command(VRFW.commands.VRFW_CLOCK_MS)
  if M.clock_ahead == nil then
    M.clock_ahead = VRFW.host.command(VRFW.commands.VRFW_PASSIVE_CLOCK) - ms
  end
  return ms + M.clock_ahead
end

local function show(q, on)
  if q ~= nil and q.shown ~= on then
    q.shown = on
    menu(VRFW.commands.SET_LAYER_VISIBLE, q.layer, q.inst, on)
  end
end

local function number(inst, name, value)
  menu(VRFW.commands.PRIM_VISIBLE, TILE, inst, name, value ~= nil)
  if value ~= nil then
    menu(VRFW.commands.PRIM_VALUE, TILE, inst, menu(VRFW.commands.PRIM_INDEX, TILE, inst, name), value)
  end
end

local function bar_quad(tile, part)
  return M.quads[BAR .. ":" .. (tile * PARTS + part)]
end

local function bar_sprite(tile, part, sprite)
  menu(VRFW.commands.SET_SPRITE, BAR, ATLAS, VRFW.crc32(sprite), VRFW.crc32(L.bar_slot), 0, tile * PARTS + part)
end

local function has_marks(e)
  return e.max >= L.marks_min and e.max <= L.marks_max
end

-- Draws effect `e` on tile `i`: plate, icon, amount, marks (or the count, for an effect with more stacks than marks).
local function draw(i, e)
  menu(VRFW.commands.SET_SPRITE, TILE, ATLAS, VRFW.crc32(e.rival and L.rival_plate or L.plate), VRFW.crc32(L.slot), 0, i)
  local icon = BasicQOL.match_passives.sprite(e.id)
  menu(VRFW.commands.SET_SPRITE, TILE, icon[1], icon[2], ICON_SLOT, 0, i)
  menu(VRFW.commands.SET_MESH_VISIBLE, TILE, TARGET_MESH, false, i)
  -- a flat amount has no place on the game's tile (its bar is a percent row)
  local percent = e.percent and e.value ~= 0
  menu(VRFW.commands.SET_MESH_VISIBLE, TILE, PERCENT_BASE, percent, i)
  menu(VRFW.commands.NODE_VISIBLE, TILE, PERCENT_NODE, percent, i)
  menu(VRFW.commands.NODE_VISIBLE, TILE, DECIMAL_NODE, false, i)
  menu(VRFW.commands.PRIM_VISIBLE, TILE, i, PERCENT_DEBUFF, false)
  number(i, PERCENT_NUMBER, percent and math.max(1, math.floor(math.abs(e.value) + 0.5)) or nil)
  number(i, TIME_NUMBER, nil)
  number(i, COUNT_NUMBER, e.n > 1 and not has_marks(e) and math.min(9, math.floor(e.n)) or nil)
  if has_marks(e) then
    local sprite = string.format("%s%d_%d", L.marks, math.min(math.floor(e.n), e.max), e.max)
    bar_sprite(i, MARKS, sprite)
  end
  if e.ends ~= 0 then
    bar_sprite(i, BACK, L.time_back)
    bar_sprite(i, LEFT, L.time_left)
  end
end

-- A placer corrects its own measure, so each quad takes a copy of the one it starts from.
local function copy_of(mapping)
  local copy = {}
  for key, value in pairs(mapping) do
    copy[key] = value
  end
  return copy
end

-- Puts quad `q` at (left, top) layout units from the map's bottom left corner; true once it stands there.
-- One instance measures its layer's units, the others take them (every instance of a layer moves alike).
local function place(q, left, top, width, height, moving)
  local known = M[q.layer]
  if q.placer.mapping == nil and known ~= nil then
    q.placer.mapping = copy_of(known)
  end
  if not q.placer:probe() then
    return false
  end
  M[q.layer] = known or copy_of(q.placer.mapping)
  local b = M.box
  return q.placer:place(b.left, b.bottom, b.unit, left, top, width, height, moving)
end

-- Places quad `q` until it stands on its place, then shows it.
local function settle(q, left, top, width, height)
  if q == nil then
    return
  end
  local at = left .. ":" .. top
  if q.at ~= at then
    q.at, q.settled = at, false
  end
  if not q.settled then
    q.settled = place(q, left, top, width, height)
  end
  show(q, q.settled)
end

-- The effects shown now: the team's, and the controlled player's own; the newest when they do not all fit.
local function pick()
  local hdl = BasicQOL.match_passives.ctrl or 0
  local out = {}
  for _, e in ipairs(M.effects) do
    if e.to == 0 or e.to == hdl then
      out[#out + 1] = e
    end
  end
  while #out > (M.count or 0) do
    table.remove(out, 1)
  end
  return out
end

-- The place of tile i's top left corner, from the map's bottom left corner (layout units, y up).
local function corner(i)
  local step, s = cfg("STACKS_STEP"), cfg("STACKS_SCALE")
  local per_row = math.max(1, math.floor(((M.box.right - M.box.left) / M.box.unit + step - L.percent_width * s + 0.5) / step))
  return (i % per_row) * step, -cfg("STACKS_GAP") - math.floor(i / per_row) * cfg("STACKS_ROW_STEP")
end

-- The line of the time left of tile i: full when the effect was gained.
local function draw_time(i, e, x, y, s)
  local back, left = bar_quad(i, BACK), bar_quad(i, LEFT)
  if back == nil or left == nil then
    return
  end
  local width = (L.quad.w - 2 * TIME_IN) * s
  local top = y - (L.quad.h - TIME_IN - TIME_H) * s
  if e.ends == 0 or e.lasts <= 0 then
    show(back, false)
    show(left, false)
    return
  end
  settle(back, x + TIME_IN * s, top, width, TIME_H * s)
  local ms_left = e.ends < 0 and -e.ends or e.ends - M.now
  local share = math.max(0, math.min(1, ms_left / e.lasts))
  if back.settled and share > 0.01 then
    -- it moves on, so no correction is read: it starts from the measure its back corrected
    left.placer.mapping = left.placer.mapping or copy_of(back.placer.mapping)
    show(left, place(left, x + TIME_IN * s, top, width * share, TIME_H * s, true))
  else
    show(left, false)
  end
end

-- A quad of the added layers at its own set-up: hidden, with a new placer.
local function setup(layer, inst)
  if layer ~= TILE and layer ~= BAR then
    return
  end
  listen()
  menu(VRFW.commands.SET_LAYER_VISIBLE, layer, inst, false)
  local node = VRFW.crc32(layer == TILE and L.node or L.bar_node)
  M.quads[layer .. ":" .. inst] = { layer = layer, inst = inst, shown = false,
    placer = VRFW.hud_quad.new(layer, inst, node, layer == TILE and L.quad or VRFW.hud_quad.STAMINA_FRAME) }
  M[layer] = nil
  M.dirty = true
  if layer == TILE then
    M.drawn[inst] = nil
    M.count = math.max(inst + 1, M.count or 0)
    return
  end
  menu(VRFW.commands.SET_MESH_VISIBLE, BAR, node, true, inst)
end

local function step()
  local ctrl = BasicQOL.match_passives.ctrl
  if ctrl ~= M.ctrl then
    M.ctrl, M.dirty = ctrl, true
  end
  if not M.map_shown then
    -- hidden with the map; what changes meanwhile is drawn when the map comes back (M.dirty stays set)
    if M.row_shown then
      M.row_shown = false
      for _, q in pairs(M.quads) do
        show(q, false)
      end
    end
    return
  end
  M.row_shown = true
  M.frame = M.frame + 1
  if M.box == nil or not (M.dirty or M.unsettled or (M.timed and M.frame % cfg("PASSIVES_REFRESH_FRAMES") == 0)) then
    return
  end
  if M.dirty then
    M.dirty = false
    M.tiles = pick()
    M.timed = false
    for i = 0, (M.count or 0) - 1 do
      local e = M.tiles[i + 1]
      local key = e and table.concat({ e.id, e.n, e.max, e.value, tostring(e.percent), tostring(e.rival), tostring(e.ends ~= 0) }, ":") or nil
      if e ~= nil and M.drawn[i] ~= key then
        draw(i, e)
      end
      M.drawn[i] = key
      if e == nil then
        show(M.quads[TILE .. ":" .. i], false)
        for part = 0, PARTS - 1 do
          show(bar_quad(i, part), false)
        end
      elseif e.ends ~= 0 then
        M.timed = true
      end
    end
  end
  M.now = M.timed and now() or 0
  local s = cfg("STACKS_SCALE")
  M.unsettled = false
  for i, e in ipairs(M.tiles) do
    local x, y = corner(i - 1)
    local tile, marks = M.quads[TILE .. ":" .. (i - 1)], bar_quad(i - 1, MARKS)
    settle(tile, x, y, L.quad.w * s, L.quad.h * s)
    if marks ~= nil and has_marks(e) then
      settle(marks, x, y - (L.quad.y - L.percent_bottom + MARK_GAP) * s, L.quad.w * s, MARK_H * s)
    else
      show(marks, false)
    end
    draw_time(i - 1, e, x, y, s)
    local back = bar_quad(i - 1, BACK)
    M.unsettled = M.unsettled or not tile.settled or (marks ~= nil and has_marks(e) and not marks.settled)
      or (e.ends ~= 0 and back ~= nil and not back.settled)
  end
end

--@lib vrfw_block_helpers.lua#Wrap,WrapAfter

WrapAfter(OWNER, "OnSetupLayer", function(layer, inst)
  setup(layer, inst or 0)
end)

-- frame-calls: a frame with nothing new asks the game nothing. Tiles are drawn when the feed, the map or the controlled
-- player changed and placed until they stand; a running time line moves every passives_refresh_frames frames.
WrapAfter(OWNER, "Step", step, function(err)
  if not M.failed then
    M.failed = true
    log("step error", tostring(err))
  end
end)
