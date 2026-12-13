@CONFIG@
-- BasicQOL match HUD, zone (soccer_zone_menu): the area activation banner (soccer08_18_zone_exec_chara: band, face
-- and gauge, one layer) at hud_layout.zone_exec_scale, its top on the bottom of the «ZONA DE ÁREA» title, pushed left
-- so its dark lead is off screen and the face starts at the screen's left edge (owner sketch A, 2026-11-29); the zone
-- stopwatch stays hidden and its time feeds the time line under the title.
-- Across: layout arithmetic in the layer's left anchor (x 0 = the screen's left edge, as the retail layout puts the
-- band's dark lead just inside it): the face's left edge (face quad + hud_layout.zone_exec_face_left of its width) goes
-- to x 0. Down: measured, not assumed: the area title menu sends the title's bottom (hud_area_title.lua, menu event
-- [anchor].event of zone_activation_layout.toml); while the banner is open each PostStep measures the band's top and,
-- once two frames agree (its open animation has stopped), moves the layer by the remaining error until it is within
-- hud_layout.zone_exec_snap (at most zone_exec_moves_max moves per anchor). Until a title anchor arrives the banner
-- sits zone_exec_dy up from its layout place.
local HLZ_ANCHOR = @ZONE_ANCHOR@
local HLZ_BANNER = @ZONE_BANNER@
local HLZ_LAYER = HLZ_BANNER.layer
local HLZ_CMND_POS = @crc:CMND_SET_LAYER_LOCAL_POS@
local HLZ_OWNER = "basicqol_zone_activation"
-- due: the banner needs measuring (set when it is set up or opened and when the anchor moves, cleared once it is
-- placed or seen closed after it was open), so a placed or closed banner costs no command per frame.
local hlz = {subscribed = false, anchor = nil, seen = nil, moves = 0, logged = false, failed = false, due = false,
  opened = false}

--@lib vrfw_menu_kit.lua#Pack,ParamPerMille
--@lib vrfw_block_helpers.lua#HiddenLayer

-- The zone stopwatch: the engine opens, updates and closes it as retail (so CMND_IS_OPEN_LAYER answers as retail),
-- never drawn; its time is the line under the banner (hud_area_title.lua).
KeepLayerHidden("BasicQOL.hud_layout.zone_timer", @crc:soccer04_07_zone_timer@)

local function HLZ_Apply()
  if type(funcLuaMenuCommand) ~= "function" then
    return
  end
  local L = BasicQOL.hud_layout
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, HLZ_LAYER, L.ZONE_EXEC_SCALE, L.ZONE_EXEC_SCALE, 1, 0)
  local face_left = HLZ_BANNER.face_x + L.ZONE_EXEC_FACE_LEFT * HLZ_BANNER.face_w
  local x = L.ZONE_EXEC_EDGE_DX - L.ZONE_EXEC_SCALE * face_left
  if hlz.anchor == nil then
    VRFW.host.menu_command(HLZ_CMND_POS, HLZ_LAYER, x, L.ZONE_EXEC_DY, 0, 0)
  else
    local _, y, z = VRFW.host.menu_command(VRFW.commands.GET_LAYER_LOCAL_POS, HLZ_LAYER, 0)
    VRFW.host.menu_command(HLZ_CMND_POS, HLZ_LAYER, x, type(y) == "number" and y or L.ZONE_EXEC_DY,
      type(z) == "number" and z or 0, 0)
  end
  hlz.seen, hlz.moves, hlz.logged = nil, 0, false
  hlz.due, hlz.opened = true, false
end

local function HLZ_Wrap(name, onlyLayer)
  VRFW.host.wrap_once(name, "BasicQOL.hud_layout.zone", function(previous, a1, ...)
    local r = Pack(previous(a1, ...))
    if not onlyLayer or a1 == HLZ_LAYER then
      pcall(HLZ_Apply)
    end
    return table.unpack(r, 1, r.n)
  end)
end

HLZ_Wrap("OnSetupLayer", true)
HLZ_Wrap("OnOpenLayer", true)
HLZ_Wrap("SetupZoneExecChara", false)

-- The title anchor of the area title menu: the bottom of the title and its time line, menu space (y up).
local function HLZ_OnAnchor(bottom)
  if type(bottom) ~= "number" then
    return
  end
  local a = hlz.anchor
  if a == nil or a.bottom ~= bottom then
    hlz.anchor = {bottom = bottom}
    hlz.moves, hlz.logged = 0, false
    hlz.due, hlz.opened = true, false
  end
end

local function HLZ_Joint(name)
  local x, y = VRFW.host.menu_command(VRFW.commands.GET_MESH_GLOBAL_POSITION, HLZ_LAYER, 0, name)
  if type(x) ~= "number" or type(y) ~= "number" then
    return nil
  end
  return x, y
end

-- The banner's drawn top (the band's top edge: its quad joint less the sprite's transparent rows) and the global units
-- of one layout unit (the face joint's drawn height over _pos_chr01 over its layout height, over the layer's scale).
local function HLZ_Measure()
  local _, origin_y = HLZ_Joint(HLZ_BANNER.origin)
  local _, face_y = HLZ_Joint(HLZ_BANNER.face)
  local _, band_y = HLZ_Joint(HLZ_BANNER.band)
  if origin_y == nil or face_y == nil or band_y == nil then
    return nil
  end
  local scale = BasicQOL.hud_layout.ZONE_EXEC_SCALE
  local unit = (face_y - origin_y) / HLZ_BANNER.face_dy / scale
  if math.abs(unit) < 0.01 then
    return nil
  end
  return band_y - HLZ_BANNER.band_top_inset * scale * unit, unit
end

local function HLZ_Follow()
  if not hlz.subscribed then
    -- Subscribed from a callback (never at load); asked again each PostStep until the framework takes it, then the
    -- area title menu is asked once for the anchor it holds (it sends it again only when it moves).
    hlz.subscribed = VRFW.menu_event.on(HLZ_ANCHOR.event, HLZ_ANCHOR.zone_menu, HLZ_OWNER, HLZ_OnAnchor)
    if hlz.subscribed then
      VRFW.menu_event.emit(HLZ_ANCHOR.event .. ":ask")
    end
  end
  local L, a = BasicQOL.hud_layout, hlz.anchor
  if a == nil or not hlz.due or hlz.moves >= L.ZONE_EXEC_MOVES_MAX then
    return
  end
  if VRFW.host.menu_command(@crc:CMND_IS_OPEN_LAYER@, HLZ_LAYER) ~= true then
    hlz.seen = nil
    hlz.due = not hlz.opened          -- closed after it was open: measured again at its next set-up / open
    return
  end
  hlz.opened = true
  if VRFW.host.menu_command(VRFW.commands.IS_LOADING_LAYER, HLZ_LAYER) == true then
    hlz.seen = nil
    return
  end
  local top, unit = HLZ_Measure()
  if top == nil then
    return
  end
  local seen = hlz.seen
  hlz.seen = top
  if seen == nil or math.abs(seen - top) > 0.01 then
    return
  end
  local error_y = a.bottom - L.ZONE_EXEC_GAP * unit - top
  if math.abs(error_y) <= L.ZONE_EXEC_SNAP then
    hlz.due = false
    if not hlz.logged then
      -- One line per placement: where the band's top ended and the title bottom it was put under.
      hlz.logged = true
      VRFW.host.command(@crc:CMND_VRFW_LOG_DEBUG@, "BasicQOL area activation banner", "placed: top", top,
        "title bottom", a.bottom, "moves", hlz.moves)
    end
    return
  end
  local x, y, z = VRFW.host.menu_command(VRFW.commands.GET_LAYER_LOCAL_POS, HLZ_LAYER, 0)
  if type(x) ~= "number" or type(y) ~= "number" then
    return
  end
  hlz.moves, hlz.seen = hlz.moves + 1, nil
  VRFW.host.menu_command(HLZ_CMND_POS, HLZ_LAYER, x, y + error_y / unit, type(z) == "number" and z or 0, 0)
end

-- frame-calls: measures the banner only while hlz.due (set up, opened or a new anchor, until placed or closed);
-- the wait for the open banner reads CMND_IS_OPEN_LAYER each frame until the engine shows it.
VRFW.host.wrap_once("PostStep", "BasicQOL.hud_layout.zone_activation", function(previous, ...)
  local r = Pack(previous(...))
  if not hlz.failed then
    local ok, err = pcall(HLZ_Follow)
    if not ok then
      hlz.failed = true
      VRFW.logger.new("BasicQOL area activation banner:")("follow error", tostring(err))
    end
  end
  return table.unpack(r, 1, r.n)
end)

-- (1 = full, 0 = over) goes to the parameter store as per-mille (key basicqol_hud_timeline_zone)

local HLZ_TL_KEY = @crc:basicqol_hud_timeline_zone@
local hlz_logged = false             -- one log line per zone menu
local hlz_wrapped, hlz_why = VRFW.host.wrap_once("UpdateZoneLimitTimer", "BasicQOL.hud_layout.zone_timeline", function(previous, ...)
  local r = Pack(previous(...))
  local rate = ...
  if type(rate) == "number" and rate == rate and type(funcLuaCommand) == "function" then
    if not hlz_logged then
      hlz_logged = true
      VRFW.host.command(@crc:CMND_VRFW_LOG_DEBUG@, "BasicQOL match HUD timeline", "zone rate", rate)
    end
    SetParamPerMille(HLZ_TL_KEY, rate)
  end
  return table.unpack(r, 1, r.n)
end)
if not hlz_wrapped then
  VRFW.host.command(@crc:CMND_VRFW_LOG_DEBUG@, "BasicQOL match HUD timeline", "UpdateZoneLimitTimer not wrapped: " .. tostring(hlz_why))
end
