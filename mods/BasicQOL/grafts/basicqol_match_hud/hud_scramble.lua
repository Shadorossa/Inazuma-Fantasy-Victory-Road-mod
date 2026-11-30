@CONFIG@
-- BasicQOL match HUD, scramble (soccer_scramble_menu): the scramble timer feeds the time line under the banner.
local HLS_STEM = "soccer_scramble_menu"
local HLS_OWNER = "BasicQOL.hud_scramble"
local HLS_KEY = @crc:basicqol_hud_timeline_scramble@
local HLS_LAYER = @crc:soccer08_40_scramble_gauge@
local HLS_MESH = @crc:ring_size@
local HLS_CMND_RATE = VRFW.commands.GROUP_RATE

--@lib vrfw_menu_kit.lua#ParamPerMille

-- ring index -> the gauge rate the menu set this frame (filled by the command hook, read and emptied after Step)
local hls_seen = {}

VRFW.host.hook_command(HLS_CMND_RATE, function(nxt, ...)
  local _, layer, mesh, _, v, idx = ...
  if layer == HLS_LAYER and mesh == HLS_MESH and type(v) == "number" then
    hls_seen[(type(idx) == "number") and idx or 0] = v
  end
  return nxt(...)
end, HLS_OWNER, { menu = true })

local function hls_rate()
  local okSel, sel = pcall(rawget(_ENV, "GetSelectScrambleRingIndex") or function() return -1 end)
  if okSel and type(sel) == "number" and sel >= 0 then
    return hls_seen[sel]
  end
  local rate
  for _, v in pairs(hls_seen) do
    if rate == nil or v > rate then
      rate = v
    end
  end
  return rate
end

VRFW.host.on(HLS_STEM, "Step", { id = HLS_OWNER .. ".timeline", phase = "after", fn = function()
  local rate = hls_rate()
  for k in pairs(hls_seen) do
    hls_seen[k] = nil
  end
  if rate ~= nil and rate == rate then
    SetParamPerMille(HLS_KEY, rate)
  end
end })
