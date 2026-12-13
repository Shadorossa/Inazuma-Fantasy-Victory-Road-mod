@CONFIG@
-- BasicQOL match HUD, area banners (soccer_area_title_menu): the ZONE / FOCUS banners smaller and aligned, with a time
-- line under them that shrinks as the zone, focus or scramble time runs out.
local HLA_LAYER = @crc:soccer00_14_area_title@
local HLA_FOCO_TEXT_LEFT, HLA_FOCO_BAR_BOTTOM = -31 + 86, -143 - 74
local HLA_ZONE_TEXT_LEFT, HLA_ZONE_BAR_BOTTOM = -1 + 30, -146 - 51
local HLA_MESH_X, HLA_MESH_Y, HLA_MESH_W, HLA_MESH_H = -31, -143, 456, 76
local HLA_ZMESH_X, HLA_ZMESH_Y, HLA_ZMESH_W, HLA_ZMESH_H = -1, -146, 268, 52 -- soccer00_15 _zonearea_title01
local HLA_ZONE_TYPE = 3
local HLA_CMND_POS = @crc:CMND_SET_LAYER_LOCAL_POS@
local HLA_CMND_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@
local HLA_CMND_SWAP = VRFW.commands.SET_SPRITE
local HLA_ATLAS_15 = 1215532632 --[[#/menu/00_soccer/soccer00/soccer00_15/<LG>/soccer00_15.g4tx]]
local HLA_ZONE_SPRITE = @crc:title_zonearea01@
local HLA_SLOT = @crc:title_focus01@ --[[slot of _mode_title01]]
local hla_type = 0
local hla_sx, hla_sy = 1, 1       -- layer scale applied by HLA_Apply (1 = retail)


--@lib vrfw_menu_kit.lua#Pack

local function HLA_Apply()
  if type(funcLuaMenuCommand) ~= "function" then
    return
  end
  local sx, sy, x, y
  if hla_type == HLA_ZONE_TYPE then
    sx, sy = HLA_ZMESH_W / HLA_MESH_W, HLA_ZMESH_H / HLA_MESH_H
    x = HLA_ZMESH_X - sx * HLA_MESH_X
    y = HLA_ZMESH_Y - sy * HLA_MESH_Y
    VRFW.host.menu_command(HLA_CMND_SWAP, HLA_LAYER, HLA_ATLAS_15, HLA_ZONE_SPRITE, HLA_SLOT, 0, 0)
  else
    sx = BasicQOL.hud_layout.AREA_TITLE_SCALE
    sy = sx
    x = HLA_ZONE_TEXT_LEFT - sx * HLA_FOCO_TEXT_LEFT + BasicQOL.hud_layout.AREA_TITLE_DX
    y = HLA_ZONE_BAR_BOTTOM - sy * HLA_FOCO_BAR_BOTTOM + BasicQOL.hud_layout.AREA_TITLE_DY
  end
  VRFW.host.menu_command(HLA_CMND_SCALE, HLA_LAYER, sx, sy, 1, 0)
  VRFW.host.menu_command(HLA_CMND_POS, HLA_LAYER, x, y, 0, 0)
  hla_sx, hla_sy = sx, sy
end

local function HLA_Wrap(name, onlyLayer, setsType)
  VRFW.host.wrap_once(name, "BasicQOL.hud_layout.area_title", function(previous, a1, ...)
    if setsType then
      hla_type = type(a1) == "number" and a1 or 0
    end
    local r = Pack(previous(a1, ...))
    if not onlyLayer or a1 == HLA_LAYER then
      pcall(HLA_Apply)
    end
    return table.unpack(r, 1, r.n)
  end)
end

HLA_Wrap("OnSetupLayer", true, false)
HLA_Wrap("OnOpenLayer", true, false)
HLA_Wrap("SetupAreaTitle", false, true)

-- Time line settings.

local HLT_KEY = {[1] = @crc:basicqol_hud_timeline_focus@, [2] = @crc:basicqol_hud_timeline_scramble@,
  [3] = @crc:basicqol_hud_timeline_zone@}
-- Displayed sprite.
local HLT_SPR = {[1] = {456, 76, 74, 297}, [2] = {456, 76, 74, 385}, [3] = {456, 76, 74, 296}}
local HLT_SPR_ZONEAREA = {268, 52, 51, 257}
local HLT_TEX_PATH = "#/menu/00_soccer/basicqol/basicqol_hud_timeline.g4tx"
local HLT_TEX = VRFW.crc32(HLT_TEX_PATH)
local HLT_SPRITE = @crc:bui_hl_timeline01@ --[[528 x 16 px, opaque rows 3..12]]
local HLT_SLOT = @crc:gtxt_speed_low01@ --[[slot of _speed01]]
local HLT_MESH = @crc:_speed01@
local HLT_PARENT_Y = -14
local HLT_ROWS, HLT_ROW0, HLT_OPAQUE = 16, 3, 10
local HLT_QUAD_W, HLT_QUAD_END = 264, 262   -- sprite width / its slanted end's top corner, screen layout units
local HLT_CMND_MESH_VIS = @crc:CMND_SET_MESH_VISIBLE@
local HLT_CMND_NODE_POS = VRFW.commands.NODE_POSITION
local HLT_CMND_NODE_SIZE = VRFW.commands.NODE_SIZE
-- The parameter store does not overwrite an existing key.
local hlt = {swapped = false, shown = nil, geo = nil, logs = 0, texture_asked = false}

local function HLT_Log(...)
  if hlt.logs < 20 and type(funcLuaCommand) == "function" then
    hlt.logs = hlt.logs + 1
    BasicQOL.hud_layout.timeline_logger = BasicQOL.hud_layout.timeline_logger or VRFW.logger.new("BasicQOL match HUD timeline")
    BasicQOL.hud_layout.timeline_logger.debug(...)
  end
end

-- Set by the zone title anchor below: the line showing or hiding moves the title's bottom.
local HLT_AnchorChanged = nil

local function HLT_Show(on)
  if hlt.shown ~= on then
    funcLuaMenuCommand(HLT_CMND_MESH_VIS, HLA_LAYER, HLT_MESH, on, 0)
    hlt.shown = on
    if HLT_AnchorChanged ~= nil then
      HLT_AnchorChanged()
    end
  end
end

local function HLT_Sprite()
  if hla_type == HLA_ZONE_TYPE then
    return HLT_SPR_ZONEAREA
  end
  return HLT_SPR[hla_type]
end

local HLT_Step

-- The time line's texture came in: the line is drawn at once.
local function HLT_TextureIn()
  local ok, err = pcall(HLT_Step)
  if not ok then
    HLT_Log("error", tostring(err))
  end
end

-- True once the time line's texture is in; the first call asks for it, and its arrival draws the line.
local function HLT_TextureReady()
  if not hlt.texture_asked then
    hlt.texture_asked = true
    VRFW.paint.texture(HLT_TEX_PATH, "BasicQOL.hud_layout.timeline", HLT_TextureIn)
  end
  return VRFW.paint.texture_in(HLT_TEX_PATH)
end

HLT_Step = function()
  if type(funcLuaMenuCommand) ~= "function" or type(funcLuaCommand) ~= "function" then
    return
  end
  local key, spr = HLT_KEY[hla_type], HLT_Sprite()
  if key == nil or spr == nil then
    return
  end
  if not VRFW.paint.ready(HLA_LAYER, 0) then
    hlt.swapped, hlt.shown, hlt.geo = false, nil, nil
    return
  end
  if not HLT_TextureReady() then
    return
  end
  local v
  if VRFW.param.has(key) then
    v = VRFW.param.get(key)
  end
  hlt.nf = (hlt.seen == hla_type and (hlt.nf or 0) or 0) + 1
  if hlt.seen ~= hla_type then
    hlt.seen, hlt.logged = hla_type, false
  end
  if not hlt.logged and ((type(v) == "number" and v >= 0) or hlt.nf == 60) then
    hlt.logged = true
    HLT_Log("banner", hla_type, "rate", tostring(v), "after", hlt.nf, "frames")
  end
  if type(v) ~= "number" or v < 0 or v ~= v then
    HLT_Show(false)
    return
  end
  if not hlt.swapped then
    funcLuaMenuCommand(HLA_CMND_SWAP, HLA_LAYER, HLT_TEX, HLT_SPRITE, HLT_SLOT, 0, 0)
    hlt.swapped, hlt.geo = true, nil
  end
  local rate = math.max(0, math.min(1, v / 1000))
  local sx, sy = hla_sx, hla_sy
  local quad_h = BasicQOL.hud_layout.TIMELINE_H / sy * HLT_ROWS / HLT_OPAQUE
  local bar_bottom = HLA_MESH_Y - HLA_MESH_H / spr[2] * spr[3]
  local line_top = bar_bottom - (BasicQOL.hud_layout.TIMELINE_GAP - BasicQOL.hud_layout.TIMELINE_DY) / sy
  local top = line_top + quad_h * HLT_ROW0 / HLT_ROWS
  local bar_left = HLA_MESH_X + BasicQOL.hud_layout.TIMELINE_DX / sx
  local w = HLA_MESH_W / spr[1] * spr[4] * BasicQOL.hud_layout.TIMELINE_LEN * rate   -- remaining width, layer units
  if w * sx < 0.5 then
    HLT_Show(false)
    return
  end
  local quad_w = HLT_QUAD_W / sx                      -- fixed size: the slant keeps its angle
  local left = bar_left + w - HLT_QUAD_END / sx       -- slanted end on the remaining width, the rest off screen
  local g = hlt.geo
  if g == nil or math.abs(g[1] - left) > 0.01 or g[2] ~= top or g[3] ~= quad_w or g[4] ~= quad_h then
    funcLuaMenuCommand(HLT_CMND_NODE_SIZE, HLA_LAYER, 0, HLT_MESH, quad_w, quad_h)
    funcLuaMenuCommand(HLT_CMND_NODE_POS, HLA_LAYER, 0, HLT_MESH, 0, left)
    funcLuaMenuCommand(HLT_CMND_NODE_POS, HLA_LAYER, 0, HLT_MESH, 1, top - HLT_PARENT_Y)
    hlt.geo = {left, top, quad_w, quad_h}
  end
  HLT_Show(true)
end

-- A new banner or set-up layer has the retail sprite back.
local function HLT_Reset(clearKeys)
  hlt.swapped, hlt.shown, hlt.geo, hlt.seen = false, nil, nil, nil
  if clearKeys and type(funcLuaCommand) == "function" then
    for _, k in pairs(HLT_KEY) do
      VRFW.param.clear(k)
      VRFW.param.set(k, -1, "plain")
    end
  end
end

local function HLT_Wrap(name, onlyLayer, clearKeys)
  -- through VRFW.host.wrap_once (recorded with the other wrappers; a menu point the script lacks is made, as before)
  local ok, why = VRFW.host.wrap_once(name, "BasicQOL.hud_layout.area_title_reset", function(previous, ...)
    local r = Pack(previous(...))
    local a1 = ...
    if not onlyLayer or a1 == HLA_LAYER then
      HLT_Reset(clearKeys)
    end
    if name == "PostStep" then
      local okp, err = pcall(HLT_Step)
      if not okp then
        HLT_Log("error", tostring(err))
      end
    end
    return table.unpack(r, 1, r.n)
  end, { create = true })
  if not ok then
    HLT_Log(name, "not wrapped:", tostring(why))
  end
end

if type(rawget(_ENV, "SetupAreaTitle")) == "function" then
  HLT_Wrap("SetupAreaTitle", false, true)
  HLT_Wrap("OnSetupLayer", true, false)
  HLT_Wrap("OnOpenLayer", true, false)
  -- frame-calls: the time line follows the banner rate the zone menu writes each frame (VRFW.param mailbox, read
  -- only while a timed banner shows); its quad is written only when the geometry moves.
  HLT_Wrap("PostStep", true, false)
end

-- Zone title anchor: while the «ZONA DE ÁREA» title shows, the lowest bottom of the title and its time line, menu
-- space (y up), goes to the zone menu as the menu event [anchor].event of zone_activation_layout.toml (hud_zone.lua puts
-- the area activation banner under it). Measured and sent when it changes: when the title is set up, opened or done
-- opening (its slide in ends where it stays), when its time line shows or hides, and when the zone menu asks
-- ([anchor].event .. ":ask", sent once it listens). Until 2026-12-11 it measured every PostStep after a zone title and
-- resent every zone_title_resend_frames frames.
local HLA_ANCHOR = @ZONE_ANCHOR@
local hla_anchor = {bottom = nil, failed = false, listening = false}

local function HLA_Joint(name)
  local x, y = VRFW.host.menu_command(VRFW.commands.GET_MESH_GLOBAL_POSITION, HLA_LAYER, 0, name)
  if type(x) ~= "number" or type(y) ~= "number" then
    return nil
  end
  return x, y
end

-- The bottom of the title and its time line, or nil while the zone title is not drawn.
local function HLA_AnchorMeasure()
  if hla_type ~= HLA_ZONE_TYPE or VRFW.host.menu_command(@crc:CMND_IS_OPEN_LAYER@, HLA_LAYER) ~= true then
    return nil
  end
  local _, origin_y = HLA_Joint(HLA_ANCHOR.origin)
  local _, top = HLA_Joint(HLA_ANCHOR.title)
  if origin_y == nil or top == nil then
    return nil
  end
  local unit = (top - origin_y) / HLA_ANCHOR.title_dy   -- global units per layer unit
  local bottom = top - HLA_ANCHOR.title_h * unit
  if hlt.shown and hlt.geo ~= nil then
    local _, line_top = HLA_Joint(HLA_ANCHOR.line)
    if line_top ~= nil then
      bottom = math.min(bottom, line_top - hlt.geo[4] * (HLT_ROW0 + HLT_OPAQUE) / HLT_ROWS * unit)
    end
  end
  return bottom
end

-- Measures and sends the anchor when it moved (`force`: also when it did not, for a zone menu that asked).
local function HLA_AnchorSend(force)
  local bottom = HLA_AnchorMeasure()
  if bottom == nil then
    hla_anchor.bottom = nil
    return
  end
  local moved = hla_anchor.bottom == nil or math.abs(bottom - hla_anchor.bottom) > BasicQOL.hud_layout.ZONE_EXEC_SNAP
  if not moved and not force then
    return
  end
  hla_anchor.bottom = bottom
  VRFW.menu_event.emit(HLA_ANCHOR.event, bottom)
end

local function HLA_AnchorGuarded(force)
  if hla_anchor.failed then
    return
  end
  local ok, err = pcall(HLA_AnchorSend, force)
  if not ok then
    hla_anchor.failed = true
    HLT_Log("zone title anchor error", tostring(err))
  end
end
HLT_AnchorChanged = function()
  HLA_AnchorGuarded(false)
end

-- The zone menu's ask: subscribed from the first layer callback (never at load).
local function HLA_Listen()
  if hla_anchor.listening then
    return
  end
  hla_anchor.listening = true
  local owner = "BasicQOL.zone_title_anchor@" .. tostring(hla_anchor):gsub("^table: ", "")
  VRFW.menu_event.on(HLA_ANCHOR.event .. ":ask", 0, owner, function() HLA_AnchorGuarded(true) end)
end

for _, point in ipairs({"OnSetupLayer", "OnOpenLayer", "OnOpenEndLayer"}) do
  VRFW.host.wrap_once(point, "BasicQOL.hud_layout.zone_title_anchor", function(previous, layer, ...)
    local r = Pack(previous(layer, ...))
    HLA_Listen()
    if layer == HLA_LAYER then
      HLA_AnchorGuarded(false)
    end
    return table.unpack(r, 1, r.n)
  end, {create = true})
end
