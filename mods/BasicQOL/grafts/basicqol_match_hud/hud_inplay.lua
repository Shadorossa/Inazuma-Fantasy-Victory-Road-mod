@CONFIG@
-- BasicQOL match HUD, in play (soccer_inplay_menu and its twins): the Commander mode and the other stacked guides as
-- square plates centred under the top of the screen; the small «ZONA DE ÁREA» title stays hidden (the area banner of
-- hud_area_title.lua shows it, with its time line).
local HLC_ATTACH = @crc:soccer00_66_change_ai_mode_button_attach@
local HLC_GUIDE = @crc:soccer00_67_change_ai_mode_button@
local HLC_ERROR = @crc:soccer00_58_common_error_message@
local HLC_LOC_X = 102
local HLC_LOC_Y = {141, 198, 255} --[[instances 0, 1, 2]]
local HLC_ERR_X, HLC_ERR_Y = 261, 258
local HLC_CMND_POS = @crc:CMND_SET_LAYER_LOCAL_POS@
local HLC_CMND_SWAP = VRFW.commands.SET_SPRITE
local HLC_ATLAS_0808 = HUD_ATLAS_0808
local HLC_PLATE = @crc:cmd_base01@
local HLC_SLOT = @crc:ai_guide_base01@ --[[nine-slice pill of soccer00_67]]


-- Computes the attach layer offset.
local function HLC_AttachOffset()
  local ax = BasicQOL.hud_layout.CMDR_X - BasicQOL.hud_layout.CMDR_HALF_W - HLC_LOC_X
  local ay = (BasicQOL.hud_layout.SCREEN_H - BasicQOL.hud_layout.CMDR_TOP) - HLC_LOC_Y[2]
  return ax, ay
end

local function HLC_Swap()
  for i = 0, 2 do
    VRFW.host.menu_command(HLC_CMND_SWAP, HLC_GUIDE, HLC_ATLAS_0808, HLC_PLATE, HLC_SLOT, 0, i)
  end
end

local hlc_placing = false   -- this file writes the plates now (its own writes are no game move)

-- Writes the plates' places.
local function HLC_Write()
  local ax, ay = HLC_AttachOffset()
  local top = HLC_LOC_Y[2] + ay
  VRFW.host.menu_command(HLC_CMND_POS, HLC_ATTACH, ax, ay, 0, 0)
  -- Instance 0 is already one gap under instance 1.
  VRFW.host.menu_command(HLC_CMND_POS, HLC_GUIDE, 0, 0, 0, 0)
  VRFW.host.menu_command(HLC_CMND_POS, HLC_GUIDE, 0, 0, 0, 1)
  VRFW.host.menu_command(HLC_CMND_POS, HLC_GUIDE, 0, (top - 2 * BasicQOL.hud_layout.CMDR_GAP) - (HLC_LOC_Y[3] + ay), 0, 2)
  local ey = top - (2 + BasicQOL.hud_layout.CMDR_ERROR_BELOW) * BasicQOL.hud_layout.CMDR_GAP
  VRFW.host.menu_command(HLC_CMND_POS, HLC_ERROR, BasicQOL.hud_layout.CMDR_X - (HLC_ERR_X + ax), ey - (HLC_ERR_Y + ay), 0, 0)
end

local function HLC_Place()
  hlc_placing = true
  local ok, err = pcall(HLC_Write)
  hlc_placing = false
  if not ok then error(err, 0) end
end

-- A game write of a plate's position (the retail stacking of the guides): ours is written again right after it.
local HLC_PLACED = { [HLC_ATTACH] = true, [HLC_GUIDE] = true, [HLC_ERROR] = true }
VRFW.host.hook_command(HLC_CMND_POS, function(nxt, id, layer, ...)
  if hlc_placing or not HLC_PLACED[layer] then
    return nxt(id, layer, ...)
  end
  local r = table.pack(nxt(id, layer, ...))
  pcall(HLC_Place)
  return table.unpack(r, 1, r.n)
end, "BasicQOL.hud_layout.inplay", { menu = true })

--@lib vrfw_block_helpers.lua#Wrap,WrapAfter,HiddenLayer

-- Still opened and closed by the game, never drawn.
KeepLayerHidden("BasicQOL.hud_layout.zone_title", @crc:soccer00_15_zone_area_title@)

local function HLC_OnLayer(a1)
  if a1 == HLC_GUIDE then
    HLC_Swap()
  end
  if a1 == HLC_ATTACH or a1 == HLC_GUIDE or a1 == HLC_ERROR then
    HLC_Place()
  end
end

-- The plates are placed when their layers are set up, opened and done opening, and after any game write of their
-- position (the hook above); until 2026-11-29 every frame as well (5 position writes a frame), for a game move that was
-- never seen: a menu script's move goes through the command hook, and the open's motion ends at OnOpenEndLayer.
WrapAfter("BasicQOL.hud_layout.inplay", "OnSetupLayer", HLC_OnLayer)
WrapAfter("BasicQOL.hud_layout.inplay", "OnOpenLayer", HLC_OnLayer)
WrapAfter("BasicQOL.hud_layout.inplay", "OnOpenEndLayer", HLC_OnLayer)
