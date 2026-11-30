@CONFIG@
-- BasicQOL match HUD, shot chain prompt (soccer_zone_menu): the game's shot chain telop (the retail picture of each
-- language: «chance» on the shooter's side, «alert» on the rival's) becomes a small line right under the move name
-- banner of the shot chain strip, left-aligned with it, on a soft dark backing (the added layer of
-- Match/Presentation/ChainPrompt), so it no longer covers the duel plates' TOTAL AT / KP bar. The telop and the strip
-- share the screen-centre anchor, so the place is layout arithmetic on the banner's layout joint
-- (chain_prompt_layout.toml); the banner band has a fixed size, so a long move name never moves the line. Event-driven:
-- the telop's setup and open, the block telop that hides it, its end. Values: options.toml [config.hud_layout]
-- chain_prompt_*.
local ChainPrompt = {
  NAMES = @CHAIN@,
  hidden = false,   -- the game hid the telop for the block telop
  failed = false,
}

local function chain_menu(...)
  return VRFW.host.menu_command(...)
end

local function chain_log(...)
  ChainPrompt.logger = ChainPrompt.logger or VRFW.logger.new("BasicQOL chain prompt:")
  ChainPrompt.logger(...)
end

-- The line's text box (layout units, centre origin, y up) and the telop layer's local position at scale `scale`: the
-- text's left edge on the banner's left edge, its top chain_prompt_gap under the banner's bottom. The text's place
-- inside the picture is chain_prompt_text_* (fractions of the picture).
local function chain_geometry()
  local N, L = ChainPrompt.NAMES, BasicQOL.hud_layout
  local scale = L.CHAIN_PROMPT_SCALE
  local w, h = N.picture_w * scale, N.picture_h * scale
  local left = N.banner_left + L.CHAIN_PROMPT_DX
  local top = N.banner_bottom - L.CHAIN_PROMPT_GAP
  local picture_left = left - w * L.CHAIN_PROMPT_TEXT_LEFT
  local picture_top = top + h * L.CHAIN_PROMPT_TEXT_TOP
  return {
    scale = scale,
    x = picture_left - scale * N.picture_x,
    y = picture_top - scale * N.picture_y,
    left = left,
    top = top,
    right = picture_left + w * L.CHAIN_PROMPT_TEXT_RIGHT,
    bottom = picture_top - h * L.CHAIN_PROMPT_TEXT_BOTTOM,
  }
end

local function chain_place_telop(instance)
  local g = chain_geometry()
  local layer = ChainPrompt.NAMES.telop
  chain_menu(@crc:CMND_SET_LAYER_LOCAL_SCALE@, layer, g.scale, g.scale, 1, instance)
  chain_menu(@crc:CMND_SET_LAYER_LOCAL_POS@, layer, g.x, g.y, 0, instance)
end

-- The backing: its dark core covers the text box plus chain_prompt_back_pad_*, the blurred edge outside it. The layer
-- has no anchor: its origin is the layout's top-left corner, and its plate is centred on the object's origin.
local function chain_place_back()
  local N, L, g = ChainPrompt.NAMES, BasicQOL.hud_layout, chain_geometry()
  local layer = N.back
  local w = (g.right - g.left + 2 * L.CHAIN_PROMPT_BACK_PAD_X) * N.back_w / N.back_core_w
  local h = (g.top - g.bottom + 2 * L.CHAIN_PROMPT_BACK_PAD_Y) * N.back_h / N.back_core_h
  local cx, cy = (g.left + g.right) / 2, (g.top + g.bottom) / 2
  chain_menu(VRFW.commands.SET_SPRITE, layer, VRFW.crc32(N.back_atlas), N.back_sprite, N.back_slot, 0, 0)
  chain_menu(@crc:CMND_SET_MESH_VISIBLE@, layer, N.back_mesh, true, 0)
  chain_menu(@crc:CMND_SET_MESH_VISIBLE@, layer, N.back_glow, false, 0)
  chain_menu(@crc:CMND_SET_MENU_TEXT_STRING@, layer, N.back_text, "", 0)
  chain_menu(@crc:CMND_SET_LAYER_LOCAL_SCALE@, layer, w / N.back_w, h / N.back_h, 1, 0)
  chain_menu(@crc:CMND_SET_LAYER_LOCAL_POS@, layer, L.SCREEN_W / 2 + cx, cy - L.SCREEN_H / 2, 0, 0)
  chain_menu(@crc:CMND_SET_LAYER_VISIBLE@, layer, 0, not ChainPrompt.hidden)
end

local function chain_back_open()
  return chain_menu(@crc:CMND_IS_OPEN_LAYER@, ChainPrompt.NAMES.back) == true
end

local function chain_run(what, fn, ...)
  if ChainPrompt.failed then
    return
  end
  local ok, err = pcall(fn, ...)
  if not ok then
    ChainPrompt.failed = true
    chain_log(what, "error", tostring(err))
  end
end

local function chain_on_layer(a1, a2, opened)
  local N = ChainPrompt.NAMES
  if a1 == N.telop then
    chain_place_telop(a2 or 0)
    if opened then
      ChainPrompt.hidden = false
      if not chain_back_open() then
        chain_menu(@crc:CMND_OPEN_LAYER@, N.back)
      end
    end
  elseif a1 == N.back and opened then
    chain_place_back()
  end
end

VRFW.host.wrap_once("OnSetupLayer", "BasicQOL.chain_prompt", function(previous, a1, a2, ...)
  local result = table.pack(previous(a1, a2, ...))
  chain_run("setup", chain_on_layer, a1, a2, false)
  return table.unpack(result, 1, result.n)
end)

VRFW.host.wrap_once("OnOpenLayer", "BasicQOL.chain_prompt", function(previous, a1, a2, ...)
  local result = table.pack(previous(a1, a2, ...))
  chain_run("open", chain_on_layer, a1, a2, true)
  return table.unpack(result, 1, result.n)
end)

-- The game closes the telop: the backing goes with it.
VRFW.host.wrap_once("OnEndShootChainTelop", "BasicQOL.chain_prompt", function(previous, ...)
  local result = table.pack(previous(...))
  chain_run("end", function()
    ChainPrompt.hidden = false
    if chain_back_open() then
      chain_menu(@crc:CMND_CLOSE_LAYER@, ChainPrompt.NAMES.back)
    end
  end)
  return table.unpack(result, 1, result.n)
end)

-- The block telop hides the chain telop while it shows, and shows it again after: the backing follows.
local function chain_follow_block(hidden)
  ChainPrompt.hidden = hidden
  if chain_back_open() then
    chain_menu(@crc:CMND_SET_LAYER_VISIBLE@, ChainPrompt.NAMES.back, 0, not hidden)
  end
end

VRFW.host.wrap_once("OpenShootBlockTelop", "BasicQOL.chain_prompt", function(previous, ...)
  local result = table.pack(previous(...))
  chain_run("block open", chain_follow_block, true)
  return table.unpack(result, 1, result.n)
end)

VRFW.host.wrap_once("CloseShootBlockTelop", "BasicQOL.chain_prompt", function(previous, ...)
  local result = table.pack(previous(...))
  chain_run("block close", chain_follow_block, false)
  return table.unpack(result, 1, result.n)
end)
