@CONFIG@
-- BasicQOL match HUD, the passive strip (soccer_team_buff_icon_list_menu; docs/mods/basicqol.md B15): one row centred
-- on the screen, the controlled player's side, a «|» bar, then the team side. His side: his round face, then every tile
-- whose effects reach only him; the team side: every tile whose effects reach more players. The tiles are the passives
-- of his card's slots, the passives another script grants him right now (a totem reel result: tinted tile, seconds left
-- when it has a timer), his moves of the passive category (Talents: purple tile) and the game's own buff tiles
-- (hud_buff.lua places those from this file's layout). The side comes from the data:
-- CMND_VRFW_PASSIVE_SCOPE for a passive, CMND_VRFW_BUFF_ICON_SCOPE for a game buff tile (passives_mixed_on_team and
-- passives_unscoped_on_team for a tile whose data names both sides or none).
-- Data: CMND_VRFW_PLAYER_PASSIVES, CMND_VRFW_PASSIVE_GRANTED, CMND_VRFW_PASSIVE_MOVES (VRFW passive engine). Layers:
-- mods/BasicQOL/Characters/Passives/match_passive_strip.toml: in the menu's layer group and hung on the row anchor's joint, as the
-- game's buff tiles are, so the menu opens, closes and animates them with the game's tiles. This file only draws them,
-- shows or hides them in the Step the game shows or hides its own (the controlled player, the same handle the game's
-- row asks) and places them in the anchor joint's pixels with the game tiles' formula (BasicQOL.match_buff.place).
-- Every passive tile shows its value by the same rule (HPS_DrawValue): a percent amount in the percent bar under the
-- tile, as the game's buff row draws its own; a level (a levels passive's live level, a grant's level) in the tile's
-- one-digit counter while it fits (passives_level_digit_max), else in the bar, never clamped.
-- Layout values: options.toml [config.hud_layout] passives_*.

BasicQOL = BasicQOL or {}

local HPS_TILE = @crc:basicqol_hud_own_passive@
local HPS_FACE = @crc:basicqol_hud_controlled_face@
local HPS_SEPARATOR = @crc:basicqol_hud_side_separator@
local HPS_ANCHOR = @crc:soccer00_50_team_buff_icon_attach_locator@   -- The row anchor that the added layers hang on.
-- The added layers, each hung on the anchor by attach rows whose trace is its name (match_passive_strip.toml).
local HPS_PIECES = { HPS_TILE, HPS_FACE, HPS_SEPARATOR }
local HPS_CTRL_CHARA = 3714366395                  -- () -> ok, the controlled player's handle (the game's buff row asks it)
local HPS_CREATE_LAYER_NUM = VRFW.commands.GET_CREATE_LAYER_NUM   -- (layer) -> the instance count of a layer of this menu
local HPS_EFFECT_INFO = 551963711                  -- (effect, 2, 0) -> ok, the buff icon type of a passive effect
-- The tile's parts (layout soccer00_51): icon, target marker, percent base and numbers, timer, the count number, base.
local HPS_ICON_ATLAS = 2301895383                 -- #/menu/200_icon/08_icon_teambuff/<LG>/icon_teambuff.g4tx
local HPS_ICON_SLOT = @crc:icon_teambuff_dmy01@
local HPS_ICON_MESH = @crc:_icon_teambuff_dmy01@
local HPS_TARGET_MESH = @crc:_icon_teambuff_tgt_dmy01@
local HPS_PERCENT_BASE = @crc:_gtxt_teambuff_per_base01@
local HPS_PERCENT_NODE = @crc:_num_teambuff_per01@
local HPS_DECIMAL_NODE = @crc:_num_teambuff_per02@
local HPS_PERCENT_NUMBER = @crc:num_teambuff_per01@   -- the buff colour number of the percent (the game's buff row)
local HPS_PERCENT_DEBUFF = @crc:num_teambuff_per02@   -- the other colour number of the percent (the game hides it on a buff)
local HPS_TIME_NUMBER = @crc:num_teambuff_time01@
local HPS_LEVEL_NUMBER = @crc:num_combo01@            -- the count number of the combo tile: the level
local HPS_BASE_MATERIAL = @crc:teambuff_base01_mat_01@
-- The face of the round player icon (soccer00_53 layout): its mesh and texture slot.
local HPS_FACE_MESH = @crc:_icon_chr_aura_dmy01@
local HPS_FACE_SLOT = @crc:icon_chr_aura_dmy01@

-- The kinds of tile and the tint of their base (options.toml [config.hud_layout] passives_<kind>_tint_r/g/b).
local HPS_OWN, HPS_GRANTED, HPS_MOVE, HPS_BAR = "own", "granted", "move", "separator"
local HPS_TINT_KEYS = {
  [HPS_OWN] = { "passives_own_tint_r", "passives_own_tint_g", "passives_own_tint_b" },
  [HPS_GRANTED] = { "passives_granted_tint_r", "passives_granted_tint_g", "passives_granted_tint_b" },
  [HPS_MOVE] = { "passives_move_tint_r", "passives_move_tint_g", "passives_move_tint_b" },
  [HPS_BAR] = { "passives_separator_tint_r", "passives_separator_tint_g", "passives_separator_tint_b" },
}
-- The two sides of the row, in screen order (docs/mods/basicqol.md B15: his side first, as the owner's sketch v2).
local HPS_PLAYER, HPS_TEAM = "player", "team"
local HPS_SIDE_ORDER = { HPS_PLAYER, HPS_TEAM }

local M = BasicQOL.match_passives or {}
BasicQOL.match_passives = M
-- A tile's level is a counter of the passive's own (0 = none); its amount is a percent when `percent` is true.
M.tiles = M.tiles or {}          -- his tiles, in order: { kind, atlas, sprite, level, seconds, amount, percent, side }
M.shown = M.shown or {}          -- [instance] = the tile key drawn on it (redrawn only when it changes)
M.hdl = M.hdl or 0
M.frame = M.frame or 0
M.placed = M.placed or {}                   -- Each copy, keyed "<layer>:<instance>", maps to the row x (tile units) it was placed at.
M.effect_sprites = M.effect_sprites or {}   -- [game passive id] = { atlas, sprite } or false
M.image_icons = M.image_icons or {}         -- ["<mod>.<name>"] = { atlas, sprite } or false
M.sides = M.sides or {}                     -- [game passive id or "<mod>.<name>"] = HPS_PLAYER or HPS_TEAM
M.ready = M.ready or {}                     -- [layer] = true once the menu has set it up (OnSetupLayer)
M.layout = M.layout or { items = {}, last = 0, game = {} }

local function HPS_Cfg(name)
  return BasicQOL.hud_layout[name]
end

local function HPS_Value(key)
  return BasicQOL.hud_layout_value(key)
end

local function HPS_Menu(...)
  return VRFW.host.menu_command(...)
end

-- The side of a tile whose data names both sides ("mixed") or none (anything else).
local function HPS_FallbackSide(word)
  local key = word == "mixed" and "passives_mixed_on_team" or "passives_unscoped_on_team"
  return HPS_Value(key) ~= 0 and HPS_TEAM or HPS_PLAYER
end

--- BasicQOL.match_passives.side_of(word): the row side of a scope word of CMND_VRFW_PASSIVE_SCOPE /
--- CMND_VRFW_BUFF_ICON_SCOPE ("player", "team", "mixed", "").
function M.side_of(word)
  if word == HPS_PLAYER or word == HPS_TEAM then
    return word
  end
  return HPS_FallbackSide(word)
end

-- The side of a passive (a game passive id or a declared key), read once.
local function HPS_PassiveSide(passive)
  local known = M.sides[passive]
  if known == nil then
    known = M.side_of(VRFW.host.command(VRFW.commands.VRFW_PASSIVE_SCOPE, passive))
    M.sides[passive] = known
  end
  return known
end

-- The atlas and sprite of a game passive's buff icon: a mod's declared effect icon, else the game's; nil when none.
local function HPS_GamePassiveSprite(id)
  local known = M.effect_sprites[id]
  if known ~= nil then
    return known or nil
  end
  local found = false
  local ok, effect = VRFW.host.command(VRFW.commands.PASSIVE_EFFECT, id)
  if ok and type(effect) == "number" and effect ~= 0 then
    local declared = VRFW.host.command(VRFW.commands.VRFW_PASSIVE_CONFIG_EFFECT_ICON, effect)
    if type(declared) == "number" and declared ~= 0 then
      found = { HPS_ICON_ATLAS, declared }
    else
      local okt, icon_type = VRFW.host.command(HPS_EFFECT_INFO, effect, 2, 0)
      local sprite = okt and type(GeTeamBuffIconTextureName) == "function" and GeTeamBuffIconTextureName(icon_type or 0)
      if type(sprite) == "number" and sprite ~= 0 then
        found = { HPS_ICON_ATLAS, sprite }
      end
    end
  end
  M.effect_sprites[id] = found
  return found or nil
end

-- The atlas and sprite of a declared icon "<mod>.<name>"; nil when it names none.
local function HPS_ImageIcon(name)
  if type(name) ~= "string" or name == "" then
    return nil
  end
  local known = M.image_icons[name]
  if known ~= nil then
    return known or nil
  end
  local has, atlas, sprite = VRFW.host.command(VRFW.commands.VRFW_IMAGE_ICON, name)
  known = (has and type(atlas) == "number" and type(sprite) == "number") and { atlas, sprite } or false
  M.image_icons[name] = known
  return known or nil
end

-- The default icon of a granted passive that declares none (the game's first buff icon).
local function HPS_DefaultSprite()
  local sprite = type(GeTeamBuffIconTextureName) == "function" and GeTeamBuffIconTextureName(0) or 0
  return { HPS_ICON_ATLAS, sprite }
end

-- Reads the tiles of player `hdl`: his slot passives, his granted passives, his passive-category moves.
local function HPS_Read(hdl)
  local tiles = {}
  local r = table.pack(VRFW.host.command(VRFW.commands.VRFW_PLAYER_PASSIVES, hdl))
  for i = 0, (tonumber(r[1]) or 0) - 1 do
    local at = 2 + i * 4
    local icon = HPS_GamePassiveSprite(r[at])
    if icon then
      tiles[#tiles + 1] = { kind = HPS_OWN, atlas = icon[1], sprite = icon[2], level = tonumber(r[at + 1]) or 0,
        seconds = 0, amount = tonumber(r[at + 2]) or 0, percent = r[at + 3] == true, side = HPS_PassiveSide(r[at]) }
    end
  end
  r = table.pack(VRFW.host.command(VRFW.commands.VRFW_PASSIVE_GRANTED, hdl))
  for i = 0, (tonumber(r[1]) or 0) - 1 do
    local at = 2 + i * 6
    local icon = HPS_ImageIcon(r[at + 1]) or HPS_DefaultSprite()
    tiles[#tiles + 1] = { kind = HPS_GRANTED, atlas = icon[1], sprite = icon[2], level = tonumber(r[at + 2]) or 1,
      seconds = tonumber(r[at + 3]) or 0, amount = tonumber(r[at + 4]) or 0, percent = r[at + 5] == true,
      side = HPS_PassiveSide(r[at]) }
  end
  -- a move of the passive category has no passive effect data: passives_unscoped_on_team decides its side
  r = table.pack(VRFW.host.command(VRFW.commands.VRFW_PASSIVE_MOVES, hdl))
  for i = 0, (tonumber(r[1]) or 0) - 1 do
    local sprite = r[3 + i * 2]
    tiles[#tiles + 1] = { kind = HPS_MOVE, atlas = VRFW.crc32(VRFW.atlases.ICON_COMMON),
      sprite = (type(sprite) == "string" and sprite ~= "") and VRFW.crc32(sprite) or 0, level = 0, seconds = 0,
      side = HPS_FallbackSide("") }
  end
  return tiles
end

-- The key of what a tile shows (a tile is redrawn only when it changes).
local function HPS_Key(t)
  return table.concat({ t.kind, t.atlas, t.sprite, t.level, t.seconds, t.amount or 0, tostring(t.percent == true) }, ":")
end

-- The base tint of a kind of tile (1, 1, 1 = the game's grey tile).
local function HPS_Tint(kind)
  local keys = HPS_TINT_KEYS[kind]
  return HPS_Value(keys[1]), HPS_Value(keys[2]), HPS_Value(keys[3])
end

-- Shows number primitive `number` of tile `inst` of `layer` with `value`, or hides it (value nil).
local function HPS_Number(layer, inst, number, value)
  HPS_Menu(VRFW.commands.PRIM_VISIBLE, layer, inst, number, value ~= nil)
  if value ~= nil then
    local index = HPS_Menu(VRFW.commands.PRIM_INDEX, layer, inst, number)
    HPS_Menu(VRFW.commands.PRIM_VALUE, layer, inst, index, value)
  end
end

-- The percent under a tile, as the game's buff row draws it (whole number, at least 1), or none (`value` nil).
local function HPS_Percent(layer, inst, value)
  local show = value ~= nil
  HPS_Menu(VRFW.commands.SET_MESH_VISIBLE, layer, HPS_PERCENT_BASE, show, inst)
  HPS_Menu(VRFW.commands.NODE_VISIBLE, layer, HPS_PERCENT_NODE, show, inst)
  HPS_Menu(VRFW.commands.NODE_VISIBLE, layer, HPS_DECIMAL_NODE, false, inst)
  HPS_Menu(VRFW.commands.PRIM_VISIBLE, layer, inst, HPS_PERCENT_DEBUFF, false)
  HPS_Number(layer, inst, HPS_PERCENT_NUMBER, value)
end

-- Shows the value of tile `t` on instance `inst` (the rule of the file header): its percent amount in the bar, its
-- level in the counter while it fits there, else in the bar when the bar holds no amount. A flat amount has no place on
-- the game's tile (its bar is a percent row) and shows nothing.
local function HPS_DrawValue(inst, t)
  local bar = nil
  if t.percent and (t.amount or 0) ~= 0 then
    bar = math.max(1, math.floor(math.abs(t.amount) + 0.5))
  end
  local digit = nil
  if t.level > 0 and t.level <= HPS_Value("passives_level_digit_max") then
    digit = t.level
  elseif t.level > 0 and bar == nil then
    bar = t.level
  end
  HPS_Percent(HPS_TILE, inst, bar)
  HPS_Number(HPS_TILE, inst, HPS_LEVEL_NUMBER, digit)
end

-- Draws tile `t` on instance `inst`.
local function HPS_DrawTile(inst, t)
  HPS_Menu(VRFW.commands.SET_LAYER_VISIBLE, HPS_TILE, inst, true)
  HPS_Menu(VRFW.commands.SET_MESH_VISIBLE, HPS_TILE, HPS_ICON_MESH, t.sprite ~= 0, inst)
  HPS_Menu(VRFW.commands.SET_MESH_VISIBLE, HPS_TILE, HPS_TARGET_MESH, false, inst)
  if t.sprite ~= 0 then
    HPS_Menu(VRFW.commands.SET_SPRITE, HPS_TILE, t.atlas, t.sprite, HPS_ICON_SLOT, 0, inst)
  end
  local r, g, b = HPS_Tint(t.kind)
  HPS_Menu(VRFW.commands.MATERIAL_COLOR, HPS_TILE, inst, HPS_BASE_MATERIAL, r, g, b)
  HPS_DrawValue(inst, t)
  HPS_Number(HPS_TILE, inst, HPS_TIME_NUMBER, t.seconds > 0 and t.seconds or nil)
end

-- Draws the «|» bar: the tile's base alone, tinted.
local function HPS_DrawSeparator()
  HPS_Menu(VRFW.commands.SET_LAYER_VISIBLE, HPS_SEPARATOR, 0, true)
  HPS_Menu(VRFW.commands.SET_MESH_VISIBLE, HPS_SEPARATOR, HPS_ICON_MESH, false, 0)
  HPS_Menu(VRFW.commands.SET_MESH_VISIBLE, HPS_SEPARATOR, HPS_TARGET_MESH, false, 0)
  HPS_Percent(HPS_SEPARATOR, 0, nil)
  HPS_Number(HPS_SEPARATOR, 0, HPS_TIME_NUMBER, nil)
  HPS_Number(HPS_SEPARATOR, 0, HPS_LEVEL_NUMBER, nil)
  local r, g, b = HPS_Tint(HPS_BAR)
  HPS_Menu(VRFW.commands.MATERIAL_COLOR, HPS_SEPARATOR, 0, HPS_BASE_MATERIAL, r, g, b)
end

-- Shows the controlled player's face, or hides it when no player is controlled.
local function HPS_Face(hdl)
  HPS_Menu(VRFW.commands.SET_LAYER_VISIBLE, HPS_FACE, 0, hdl ~= 0)
  if hdl ~= 0 and type(SwapLayerFaceIconTexBySoccerCharaHdl) == "function" then
    SwapLayerFaceIconTexBySoccerCharaHdl(hdl, HPS_FACE, 0, HPS_FACE_MESH, HPS_FACE_SLOT, nil, 1, true, true, true, false, false)
  end
end

-- The half width of an item of the row, in tile units.
local function HPS_HalfWidth(item)
  if item.kind == "face" then
    return HPS_Value("passives_face_units") / 2
  elseif item.kind == HPS_BAR then
    return HPS_Value("passives_separator_gap_units")
  end
  return BasicQOL.match_buff.step / 2
end

-- Lays the row out: his side (face, then his tiles, then the game's tiles of his side), the bar when both sides have
-- tiles, then the team side. Each item gets `units`, the x of its centre from the row's first centre (tile units).
local function HPS_Layout()
  local sides = { [HPS_PLAYER] = {}, [HPS_TEAM] = {} }
  if M.hdl ~= 0 and M.ready[HPS_FACE] then
    table.insert(sides[HPS_PLAYER], { kind = "face", layer = HPS_FACE, inst = 0 })
  end
  if M.ready[HPS_TILE] then
    for inst, t in ipairs(M.tiles) do
      table.insert(sides[t.side], { kind = t.kind, layer = HPS_TILE, inst = inst - 1 })
    end
  end
  local buff = BasicQOL.match_buff
  for _, g in ipairs(buff ~= nil and buff.game_tiles() or {}) do
    table.insert(sides[g.side], { kind = "game", layer = g.layer, inst = g.inst })
  end
  local items, game = {}, {}
  for n, side in ipairs(HPS_SIDE_ORDER) do
    local list = sides[side]
    if n > 1 and #list > 0 and #items > 0 and M.ready[HPS_SEPARATOR] then
      items[#items + 1] = { kind = HPS_BAR, layer = HPS_SEPARATOR, inst = 0 }
    end
    for _, item in ipairs(list) do
      items[#items + 1] = item
    end
  end
  local x = 0
  for i, item in ipairs(items) do
    if i > 1 then
      x = x + HPS_HalfWidth(items[i - 1]) + HPS_HalfWidth(item)
    end
    item.units = x
    if item.kind == "game" then
      game[item.layer] = game[item.layer] or {}
      game[item.layer][item.inst] = x
    end
  end
  M.layout = { items = items, last = x, game = game }
end

--- BasicQOL.match_passives.game_units(layer, inst): the x (tile units from the row's first centre) of a game buff
--- tile in the row, nil when the row does not hold it.
function M.game_units(layer, inst)
  local t = M.layout.game[layer]
  return t and t[inst] or nil
end

--- BasicQOL.match_passives.last_units(): the x of the row's last centre (tile units; the row is centred on it).
function M.last_units()
  return M.layout.last
end

-- Places the added layers of the row: each at its row x with the game tiles' formula, in the anchor joint's pixels (the
-- anchor carries them, as it carries the game's tiles). A copy is moved only when its row x changes.
local function HPS_PlaceCopies()
  local place = BasicQOL.match_buff.place
  for _, item in ipairs(M.layout.items) do
    if item.kind ~= "game" then
      local key = item.layer .. ":" .. item.inst
      if M.placed[key] ~= item.units then
        M.placed[key] = item.units
        local x, y = place(item.units)
        HPS_Menu(VRFW.commands.SET_LAYER_LOCAL_POS, item.layer, x, y, 0, item.inst)
      end
    end
  end
end

-- One frame, right after the game's own Step drew its tiles for the same controlled player: reads his tiles every
-- passives_refresh_frames frames (or when he changes), redraws the changed tiles, shows or hides the face and the bar,
-- lays the row out and places the added layers.
local function HPS_Step()
  local face_ready = M.ready[HPS_FACE] == true
  local tile_ready = M.ready[HPS_TILE] == true
  local bar_ready = M.ready[HPS_SEPARATOR] == true
  local ok, hdl = VRFW.host.command(HPS_CTRL_CHARA)
  hdl = (ok and type(hdl) == "number") and hdl or 0
  M.frame = M.frame + 1
  local changed = hdl ~= M.hdl
  if changed then
    M.hdl = hdl
    M.face_drawn = false
  end
  if face_ready and not M.face_drawn then
    M.face_drawn = true
    HPS_Face(hdl)
  end
  if changed or M.frame % math.max(1, HPS_Value("passives_refresh_frames")) == 0 then
    M.tiles = hdl ~= 0 and HPS_Read(hdl) or {}
  end
  local slots = tile_ready and (M.slots or HPS_Menu(HPS_CREATE_LAYER_NUM, HPS_TILE) or 0) or 0
  M.slots = tile_ready and slots or M.slots
  while #M.tiles > slots do
    table.remove(M.tiles)
  end
  for inst = 0, slots - 1 do
    local t = M.tiles[inst + 1]
    local key = t and HPS_Key(t) or false
    if M.shown[inst] ~= key then
      M.shown[inst] = key
      if t then
        HPS_DrawTile(inst, t)
      else
        HPS_Menu(VRFW.commands.SET_LAYER_VISIBLE, HPS_TILE, inst, false)
      end
    end
  end
  HPS_Layout()
  local bar = false
  for _, item in ipairs(M.layout.items) do
    bar = bar or item.kind == HPS_BAR
  end
  if bar_ready and M.bar_shown ~= bar then
    M.bar_shown = bar
    if bar then
      HPS_DrawSeparator()
    else
      HPS_Menu(VRFW.commands.SET_LAYER_VISIBLE, HPS_SEPARATOR, 0, false)
    end
  end
  HPS_PlaceCopies()
end

-- Sets up instance `inst` of an added layer as the game sets up its tiles: hidden, at the game tiles' scale (the bar:
-- thin), redrawn and placed again when next shown.
local function HPS_SetupPiece(layer, inst)
  HPS_Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, inst, false)
  local s = HPS_Cfg("BUFF_ICON_SCALE")
  local sx = layer == HPS_SEPARATOR and s * HPS_Value("passives_separator_width") or s
  HPS_Menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, layer, sx, s, 1, inst)
  M.placed[layer .. ":" .. inst] = nil
  M.ready[layer] = true
  if layer == HPS_TILE then
    M.shown[inst] = nil
  elseif layer == HPS_FACE then
    M.face_drawn = false
  else
    M.bar_shown = nil
  end
end

-- Turns on the anchor's attach rows of the added layers (their trace is their layer's name).
local function HPS_HangPieces()
  for _, piece in ipairs(HPS_PIECES) do
    HPS_Menu(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, HPS_ANCHOR, 0, piece, true)
  end
end

--@lib vrfw_block_helpers.lua#WrapAfter

WrapAfter("BasicQOL.match_passives", "OnSetupLayer", function(layer, inst)
  if layer == HPS_ANCHOR then
    HPS_HangPieces()
  elseif layer == HPS_TILE or layer == HPS_FACE or layer == HPS_SEPARATOR then
    HPS_SetupPiece(layer, inst or 0)
  end
end)

-- frame-calls: asks the controlled player each frame (it changes with play, no engine event) and his passives every
-- passives_refresh_frames frames; only changed tiles, the bar and moved copies are written.
WrapAfter("BasicQOL.match_passives", "Step", function()
  HPS_Step()
end)
