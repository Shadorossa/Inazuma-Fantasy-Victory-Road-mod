@CONFIG@
-- BasicQOL match HUD, team buff icons (soccer_team_buff_icon_list_menu): the icons smaller; the round icons of the
-- players whose aura runs at the left edge (passives_aura_left_x); the passive strip centred on the screen: each game
-- buff tile on its side of the row (hud_passives.lua lays the row out, BasicQOL.match_passives). This file tells it
-- which game tiles are shown and their side: a team buff tile's instance is its buff icon type (the game's
-- OnSetupLayer draws GeTeamBuffIconTextureName(instance)), its side is CMND_VRFW_BUFF_ICON_SCOPE of that type; the
-- special tactics and technical combo tiles are the team's (the game keeps them per team, teamNo).


local HLB_ANCHOR = @crc:soccer00_50_team_buff_icon_attach_locator@
local HLB_LOC_X = 65 --[[_atc_teambuff01 x]]
local HLB_STEP = 68
local HLB_LAYERS = {
  [@crc:soccer00_51_team_buff_icon@] = true, --[[soccer00_51_team_buff_icon x39]]
  [@crc:soccer00_51_team_buff_icon_super_tactics@] = true, --[[soccer00_51_team_buff_icon_super_tactics]]
  [@crc:soccer00_51_team_buff_icon_technical_combo@] = true, --[[soccer00_51_team_buff_icon_technical_combo]]
  [@crc:soccer00_53_aura_buff_chara_icon@] = true, --[[soccer00_53_aura_buff_chara_icon]]
}
local HLB_AURA = @crc:soccer00_53_aura_buff_chara_icon@
local HLB_TEAM_TILE = @crc:soccer00_51_team_buff_icon@
-- The game's team-wide tiles, in row order before the team buff tiles.
local HLB_TEAM_OBJECTS = { @crc:soccer00_51_team_buff_icon_super_tactics@, @crc:soccer00_51_team_buff_icon_technical_combo@ }
local HLB_CMND_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@
local HLB_CMND_POS = @crc:CMND_SET_LAYER_LOCAL_POS@
local HLB_CMND_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@
local HLB_vis = {}
local HLB_count = 0
local HLB_version = 0      -- counts the changes of the shown icons (the strip lays its row out again on a change)
local HLB_aura_count = 0   -- the round icons shown (the game puts the team tiles after them)
local HLB_anchor_x = 0     -- the row anchor's x as last placed
local HLB_last = nil       -- the anchor place last written (nil = write it at the next Step)
local HLB_applying = false -- this file writes the anchor now (its own write is no retail move)
local HLB_icon_side = {}   -- [buff icon type] = "player" / "team" (read once)


-- The x of an item of the centred row in the anchor joint's pixels, from its x in the game's tile units: the place of
-- every tile of the row, the game's (placed through the wrapper below) and the strip's own copies (hud_passives.lua).
local function HLB_PlaceX(units)
  return units * BasicQOL.hud_layout.BUFF_ICON_SCALE + BasicQOL.hud_layout.BUFF_ICON_DX
end

-- The y of a tile of the row in the anchor joint's pixels, from the y the game gives it (0 for every tile).
local function HLB_PlaceY(y)
  return (y or 0) + BasicQOL.hud_layout.BUFF_ICON_DY
end

-- Observes the visibility of the icon layers (arguments are passed through untouched)
local function HLB_Observe(id, layer, idx, on)
  if id ~= HLB_CMND_VISIBLE or not HLB_LAYERS[layer] then
    return
  end
  local t = HLB_vis[layer]
  if t == nil then
    t = {}
    HLB_vis[layer] = t
  end
  local k = type(idx) == "number" and idx or 0
  local v = on == true
  if (t[k] == true) ~= v then
    t[k] = v
    HLB_count = HLB_count + (v and 1 or -1)
    HLB_version = HLB_version + 1
    if layer == HLB_AURA then
      HLB_aura_count = HLB_aura_count + (v and 1 or -1)
    end
  end
end

-- The wrappers this file made (weak keys). Kept out of BasicQOL.hud_layout: an upper-case key read there is an
-- options.toml read, and at load (before the engine registers funcLuaCommand) it answers 0.
local HLB_wrapped = setmetatable({}, { __mode = "k" })
local function HLB_WrapCommand(f)
  if type(f) ~= "function" or HLB_wrapped[f] then
    return f
  end
  local w = function(id, ...)
    pcall(HLB_Observe, id, ...)
    local a = table.pack(...)
    if id == HLB_CMND_POS and a[1] == HLB_ANCHOR and not HLB_applying then
      HLB_last = nil               -- the game placed the anchor: ours is written again at the next Step
    end
    if id ~= HLB_CMND_POS or not HLB_LAYERS[a[1]] or type(a[2]) ~= "number" then
      return f(id, ...)
    end
    -- An icon placed by the game: smaller, shifted, then scaled. A round aura icon goes to the left edge; a team tile
    -- leaves the round icons' room and follows the controlled player's zone.
    local s = BasicQOL.hud_layout.BUFF_ICON_SCALE
    local strip = BasicQOL.match_passives
    if a[1] == HLB_AURA then
      a[2] = BasicQOL.hud_layout_value("passives_aura_left_x") - HLB_LOC_X - HLB_anchor_x + a[2] * s
    else
      local units = strip ~= nil and strip.game_units(a[1], a[5] or 0) or nil
      a[2] = HLB_PlaceX(units or a[2] - HLB_STEP * HLB_aura_count)
    end
    a[3] = HLB_PlaceY(a[3])
    local r = table.pack(f(id, table.unpack(a, 1, a.n)))
    pcall(f, HLB_CMND_SCALE, a[1], s, s, 1, a[5] or 0)
    return table.unpack(r, 1, r.n)
  end
  HLB_wrapped[w] = true
  return w
end

-- The engine registers funcLuaMenuCommand after the chunk ran, with lua_setglobal outside any protected call: an
-- error raised in this __newindex aborts the game (Lua panic, exit 0xC0000409). The wrap runs in a pcall, and the
-- game's own function is stored when it fails.
if type(rawget(_ENV, "funcLuaMenuCommand")) == "function" then
  rawset(_ENV, "funcLuaMenuCommand", HLB_WrapCommand(rawget(_ENV, "funcLuaMenuCommand")))
else
  local mt = getmetatable(_ENV)
  if mt == nil then
    mt = {}
    setmetatable(_ENV, mt)
  end
  local prev = mt.__newindex
  mt.__newindex = function(t, k, v)
    if k == "funcLuaMenuCommand" then
      local ok, w = pcall(HLB_WrapCommand, v)
      if ok then
        v = w
      end
    end
    if prev == nil then
      rawset(t, k, v)
    elseif type(prev) == "function" then
      if not pcall(prev, t, k, v) and rawget(t, k) == nil then
        rawset(t, k, v)
      end
    else
      prev[k] = v
    end
  end
end

-- The x of the last item of the centred row, in the game's tile units (the strip's layout; without it, the game's
-- tiles after the round icons).
local function HLB_LastUnits()
  local strip = BasicQOL.match_passives
  if strip ~= nil then
    return strip.last_units()
  end
  return HLB_STEP * math.max(0, HLB_count - HLB_aura_count - 1)
end

-- The side of the game's team buff tile of buff icon `icon`, read once.
local function HLB_IconSide(icon)
  local side = HLB_icon_side[icon]
  if side == nil then
    local word = VRFW.host.command(VRFW.commands.VRFW_BUFF_ICON_SCOPE, icon)
    local strip = BasicQOL.match_passives
    side = strip ~= nil and strip.side_of(word) or "team"
    HLB_icon_side[icon] = side
    BasicQOL.hud_layout.buff_logger = BasicQOL.hud_layout.buff_logger or VRFW.logger.new("BasicQOL passive strip:")
    BasicQOL.hud_layout.buff_logger("buff icon", icon, "scope", tostring(word), "-> side", side)
  end
  return side
end

-- The game's tiles shown now in the centred row, in row order: { layer, inst, side }.
local function HLB_GameTiles()
  local out = {}
  for _, layer in ipairs(HLB_TEAM_OBJECTS) do
    for inst, on in pairs(HLB_vis[layer] or {}) do
      if on then
        out[#out + 1] = { layer = layer, inst = inst, side = "team" }
      end
    end
  end
  local shown = {}
  for inst, on in pairs(HLB_vis[HLB_TEAM_TILE] or {}) do
    if on then
      shown[#shown + 1] = inst
    end
  end
  table.sort(shown)
  for _, inst in ipairs(shown) do
    out[#out + 1] = { layer = HLB_TEAM_TILE, inst = inst, side = HLB_IconSide(inst) }
  end
  return out
end

-- The game's tiles take their place from this row when the game draws them: a moved row has them drawn again.
local function HLB_RedrawGameTiles()
  if VRFW.buff_row ~= nil then
    VRFW.buff_row.redraw()
  end
end

-- What hud_passives.lua reads of the game's row: the game's step between two tiles (tile units), the place of a row
-- item in the anchor joint's pixels (x, y from its x in tile units), the shown game tiles with their side, the version
-- of the shown tiles (it changes whenever one is shown or hidden) and the ask to draw them again at a new place.
BasicQOL.match_buff = {
  step = HLB_STEP,
  place = function(units)
    return HLB_PlaceX(units), HLB_PlaceY(0)
  end,
  game_tiles = HLB_GameTiles,
  version = function()
    return HLB_version
  end,
  redraw_game_tiles = HLB_RedrawGameTiles,
}

local function HLB_Apply(force)
  if type(funcLuaMenuCommand) ~= "function" then
    return
  end
  local mid = HLB_PlaceX(HLB_LastUnits() / 2)
  local x = BasicQOL.hud_layout.BUFF_CENTER_X - HLB_LOC_X - mid
  HLB_anchor_x = x
  local key = x * 4096 + BasicQOL.hud_layout.BUFF_UP
  if force or key ~= HLB_last then
    HLB_last = key
    HLB_applying = true
    pcall(VRFW.host.menu_command, HLB_CMND_POS, HLB_ANCHOR, x, BasicQOL.hud_layout.BUFF_UP, 0, 0)
    HLB_applying = false
    HLB_RedrawGameTiles()        -- the round icons' place is measured from the anchor
  end
end

--@lib vrfw_block_helpers.lua#Wrap,WrapAfter

WrapAfter("BasicQOL.hud_layout.buff", "OnSetupLayer", function(a1)
  if a1 == HLB_ANCHOR then
    HLB_Apply(true)
  end
end)

-- frame-calls: computes the anchor place from the kept row (no game call); the anchor is written only when that place
-- changes or the game wrote the anchor itself (seen by the command wrapper above: no blind resend)
WrapAfter("BasicQOL.hud_layout.buff", "Step", function()
  HLB_Apply(false)
end)
