-- lua_patch.scope: every (replaces the retail CalcFormationIconPosition at load in every script that has it)

-- The game's CalcFormationIconPosition (include/soccer/soccer_common), rewritten readable with a per-frame memo of the
-- pitch frame's locator poses (docs/framework/card-layout.md, «The placement function»). The game's version reads the
-- same five locators of the frame (CMND_GET_MESH_POSE on the frame layer, instance 0) for every card it places: about
-- 77 calls and 385 reads in one frame of the team dock (owner log 2026-12-09 17:51, `0x8D7494C2` under
-- `005_vrfw_host:1036`). A pose is layer-local, so only the frame's own skeleton changes it: its animation, which moves
-- between game frames, or the layer made again. The memo keeps the poses read in one game frame and drops them at a new
-- game frame (CMND_VRFW_FRAME_NUMBER), when the frame layer or the formation asked changes, and at any command of this
-- menu that moves, animates, opens or closes the frame layer. A read that found nothing is never kept. After each drop
-- the first call answered from the memo reads its poses again and logs a mismatch, so the owner's log proves the drops
-- cover every change. Everything else is the game's own arithmetic in the game's order, the working values it leaves
-- in globals (upperSide, bottomSide, totalH, currentH) included; the mods' wrappers (VRFW.card_layout.spread) wrap
-- this one.
VRFW.formation_place = VRFW.formation_place or {
  --- Advanced: The CMND_GET_SOCCER_FORMATION_INFO kind of a pitch slot's place (found, x, y, z). Safe at load.
  POSITION_INFO = 4,
  --- Advanced: The mode of that kind that answers a slot's card offset instead of its place. Safe at load.
  OFFSET_MODE = 10,
}
if type(rawget(_ENV, "CalcFormationIconPosition")) == "function" and type(VRFW.host) == "table"
    and type(VRFW.host.wrap_once) == "function" then
  local C = VRFW.commands
  local OWNER = "VRFW.formation_place"
  local FORMATION_INFO = C.GET_SOCCER_FORMATION_INFO   -- (kind, formation, slot, mode) -> found, x, y, z
  local POSITION_INFO = VRFW.formation_place.POSITION_INFO
  local OFFSET_MODE = VRFW.formation_place.OFFSET_MODE
  local MESH_POSE = C.GET_MESH_POSE                    -- (layer, idx, node) -> x, y, z, found (layer-local, y up)
  local FRAME_NUMBER = C.VRFW_FRAME_NUMBER
  local MOVERS = { C.SET_LAYER_LOCAL_POS, C.SET_LAYER_LOCAL_SCALE, C.SET_LAYER_LOCAL_ROT,
    C.SET_LAYER_ATTACH_LOCATOR_TRACE, C.PLAY_ANIME, C.PLAY_ANIME_TYPE, C.PLAY_ANIME_LOOP, C.STOP_ANIME,
    C.SET_ANIME_FRAME, C.OPEN_LAYER, C.CLOSE_LAYER }
  local abs = math.abs

  local P = {
    layer = nil, formation = nil,   -- the frame layer and the formation the kept poses belong to
    frame_no = nil,                 -- the game frame they were read in
    poses = {},                     -- locator -> { x, y, z, found }
    verify = false,                 -- the next call answered from the kept poses reads them again and compares
    why = nil,                      -- what dropped the kept poses last
    checked = 0, mismatches = 0,
  }
  --- Advanced: The pose memo of this script's CalcFormationIconPosition (kept poses, checks, mismatches). Read only.
  VRFW.formation_place.memo = P

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new(OWNER)
    logger(...)
  end

  local function drop(why)
    if next(P.poses) ~= nil then
      P.poses = {}
      P.verify = true
      P.why = why
    end
  end

  -- the frame layer moved, animated, opened or closed in this menu: its poses are read again
  VRFW.host.hook_command(MOVERS, function(nxt, id, layer, ...)
    if layer ~= nil and layer == P.layer then
      drop(string.format("command %08X", math.floor(id) % 4294967296))
    end
    return nxt(id, layer, ...)
  end, OWNER .. ".movers", { menu = true })

  -- a call starts: the kept poses of another game frame, frame layer or formation go; false = nothing can be kept
  -- (the loader answers no frame number)
  local function begin(formation, frame)
    local ok, n = pcall(VRFW.host.real_command, FRAME_NUMBER)
    n = ok and type(n) == "number" and n > 0 and n or nil
    if n == nil or n ~= P.frame_no then
      drop("game frame")
    elseif frame ~= P.layer then
      drop("frame layer")
    elseif formation ~= P.formation then
      drop("formation")
    end
    P.frame_no, P.layer, P.formation = n, frame, formation
    return n ~= nil
  end

  -- one locator pose (x, y, z, found) through the memo; `call` = { keep, verifying, hit }
  local function pose(frame, node, call)
    local kept = call.keep and P.poses[node] or nil
    if kept ~= nil then
      call.hit = true
      if not call.verifying then
        return kept[1], kept[2], kept[3], kept[4]
      end
    end
    local x, y, z, found = _ENV.funcLuaMenuCommand(MESH_POSE, frame, 0, node)
    if kept ~= nil then
      P.checked = P.checked + 1
      if kept[1] ~= x or kept[2] ~= y or kept[3] ~= z or kept[4] ~= found then
        P.mismatches = P.mismatches + 1
        log("pose memo MISMATCH: frame layer", frame, "locator", node, "kept", tostring(kept[1]), tostring(kept[2]),
          tostring(kept[3]), "read", tostring(x), tostring(y), tostring(z), "dropped by", tostring(P.why),
          "mismatches", P.mismatches)
      elseif P.checked == 1 then
        log("pose memo: first check matches (frame layer", frame, "dropped by", tostring(P.why) .. ")")
      end
    end
    if call.keep and found ~= false and type(x) == "number" and type(y) == "number" then
      P.poses[node] = { x, y, z, found }
    end
    return x, y, z, found
  end

  -- The card place of pitch slot `slot` of `formation` (mode `mode`) on the frame layer `frame`, between its locators
  -- centre, upper left, upper right, lower left and lower right; `width` and `depth` are the formation's units across
  -- and deep; `add_offset` (default true) adds the slot's card offset times `offset_scale` (default 1); `add_origin`
  -- (default true) answers in the frame's space (centre x, lower y added).
  local function place(slot, formation, mode, frame, centre, upper_l, upper_r, lower_l, lower_r, width, depth,
      add_offset, offset_scale, add_origin)
    local ok, px, py, pz = _ENV.funcLuaCommand(FORMATION_INFO, POSITION_INFO, formation, slot, mode)
    if not ok then
      px, py, pz = 0, 0, 0
    end
    local depth_rate = pz / depth
    local call = { keep = begin(formation, frame), verifying = P.verify, hit = false }
    -- the locators in the game's order; the first one not found ends the reads and answers (0, 0)
    local cx, cy, ulx, uly, urx, llx, lly, lrx
    local _, found
    cx, cy, _, found = pose(frame, centre, call)
    if found == nil or found ~= false then
      ulx, uly, _, found = pose(frame, upper_l, call)
      if found == nil or found ~= false then
        urx, _, _, found = pose(frame, upper_r, call)
        if found == nil or found ~= false then
          llx, lly, _, found = pose(frame, lower_l, call)
          if found == nil or found ~= false then
            lrx, _, _, found = pose(frame, lower_r, call)
          end
        end
      end
    end
    if call.verifying and call.hit then
      P.verify = false                -- one checked call per drop
    end
    if found ~= nil and found == false then
      return 0, 0
    end
    if add_offset == nil then
      add_offset = true
    end
    if offset_scale == nil then
      offset_scale = 1
    end
    local total_h = abs(uly - lly)
    upperSide = abs(ulx - urx)
    bottomSide = abs(llx - lrx)
    totalH = total_h
    currentH = -pz * (totalH / depth) + totalH * 0.5
    local row_width = (upperSide - bottomSide) * (currentH / totalH) + bottomSide
    px = px * (row_width / width)
    py = abs(cy - lly) - pz * (bottomSide / width)
    if depth_rate < 0 then
      py = py + totalH * depth_rate * abs(cy - uly) / abs(cy - lly)
    elseif 0 < depth_rate then
      py = py + abs(cy - uly) * depth_rate * abs(cy - lly) / (totalH * 0.5)
    end
    if add_offset == true then
      local okO, ox, oy = _ENV.funcLuaCommand(FORMATION_INFO, POSITION_INFO, formation, slot, OFFSET_MODE)
      if not okO then
        ox, oy = 0, 0
      end
      px = px + ox * offset_scale
      py = py + oy * offset_scale
    end
    if add_origin == nil then
      add_origin = true
    end
    if add_origin then
      px = px + cx
      py = py + lly
    end
    return px, py
  end

  VRFW.host.wrap_once("CalcFormationIconPosition", OWNER, function(_, ...)
    return place(...)
  end)
end
