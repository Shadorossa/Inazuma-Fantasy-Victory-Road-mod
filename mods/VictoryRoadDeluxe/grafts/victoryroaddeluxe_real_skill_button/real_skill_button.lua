-- VictoryRoadDeluxe real skill button, soccer_command_action_menu / soccer_battle_command_action_menu (docs/mods/victoryroaddeluxe-real-skill-draw.md).
-- In a focus duel a third action card stands under «Pase» in the look of «Pase» (owner sketch B, 2026-11-28): the retail
-- action plate object (a layer of Techniques/RealSkill/real_skill_button.toml) with «Pase»'s own plate sprites, the caption
-- «Técnica» where the retail card's word stands and, where its icon stands, the chord of the real skill draw (the extra slot
-- VictoryRoadDeluxe.real_skill_draw, RB over A) as the game's button glyphs, which follow the active device. Greyed while it
-- cannot be used; while the team's cooldown runs the retail recast gauge at the plate's top edge fills left to right. It is
-- drawn only while the slot is offered (CMND_VRFW_XSLOT_BTN `has`: its option row on, an offline match, a move for the
-- controlled player's duel role). Every place and size is options.toml [config.real_skill_button]; the card takes the scale
-- «Pase» is drawn at. The engine is asked only inside the wrapped callbacks.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.real_skill_button = VictoryRoadDeluxe.real_skill_button or {}
local RS = VictoryRoadDeluxe.real_skill_button

RS.SLOT = "VictoryRoadDeluxe.real_skill_draw"
RS.CMND_BTN = @crc:CMND_VRFW_XSLOT_BTN@
RS.CMND_CONFIG = @crc:CMND_VRFW_CONFIG_GET@
RS.CMND_TEXT_SIZE = @crc:CMND_GET_MENU_TEXT_RECT_SIZE@ -- (layer, instance, text node) -> width, height of the node's text
RS.CMND_TEXT_VISIBLE = @crc:CMND_SET_MENU_TEXT_VISIBLE@
RS.NAME_TEXT = @crc:VictoryRoadDeluxe.real_skill_button@
-- The retail action plates (4 instances; SetupBaseCmdInfo gives each its action) and the action of «Pase» (gtxt_cmd09).
RS.BASE_CMD = @crc:soccer08_08_cmd_act_base_cmd@
RS.ACTION_PASS = 9
-- The added layers: the card, its recast gauge, its caption, its chord column.
RS.PLATE = @crc:vrd_real_skill_cmd@
RS.GAUGE = @crc:vrd_real_skill_recast_gauge@
RS.CAPTION = @crc:vrd_real_skill_caption@
RS.GLYPHS = @crc:vrd_real_skill_glyphs@
-- Nodes of the action plate object (soccer08_08): its label sprite (the retail word and icon), its grey cover, the rough
-- play warning (the blue «!» triangle at the plate's right end, shown by retail SetupBaseCmdInfo only for actions 23 and 24),
-- the blank plate (_pos_base02, _cmd_base_blank01: the light empty plate retail ResetBaseCmdInfo hides), the plate itself
-- (_pos_base01, the parent of the plate sprites, the word, the grey cover and the warning) and the two locators the scale is
-- measured on.
RS.NODE_LABEL = @crc:_gtxt_cmd01@
RS.NODE_GREY = @crc:_cmd_base_grayout01@
RS.NODE_ROUGH_PLAY = @crc:_icon_roughplay01@
RS.NODE_BLANK = @crc:_pos_base02@
RS.NODE_BASE = @crc:_pos_base01@
RS.NODE_RING = @crc:_pos_ring01@
-- «Pase»'s plate sprites in the plate's texture slots (retail SwapTextureBaseCmd for action 9).
RS.PLATE_ATLAS = VRFW.crc32("#/menu/00_soccer/soccer08/soccer08_08/<LG>/soccer08_08.g4tx")
RS.PLATE_SPRITES = {
  {@crc:cmd_base01@, @crc:cmd_base02@},
  {@crc:cmd_base_add01@, @crc:cmd_base_add02@},
}
-- The text object of the caption and the chord column (cr_transform_name, the Spirit plates' name: the retail move-plate
-- font): its text, and the parts of its layout neither shows (the pill band beside the text and its text; the power-guide
-- icon and the plus, which its layout parks off screen).
RS.TEXT = @crc:_text_btn01@
RS.TEXT_UNUSED = @crc:_text_btn02@
RS.TEXT_MESHES_UNUSED = {@crc:_pw_guide01@, @crc:_icon_pw_guide01@, @crc:_btn_plus01@}
-- The retail grey-out animation of an action plate and the recast bar of the gauge object (SetupCommandActionBaseGrayout,
-- the recast gauges' OnSetupLayer in soccer_command_action_menu_inc).
RS.GREY_ANIME = 1633223871
RS.GAUGE_GROUP = 1996459178 --[[bar]]
RS.GAUGE_BAR = 3691114744 --[[recast01]]
RS.CMND_ANIME_INDEX = 1352645570
-- Local units of one probe move.
RS.PROBE_STEP = 100

RS.pass_index = RS.pass_index or nil   -- the instance of the action plates that shows «Pase» (nil = none shown)
RS.places = RS.places or {}            -- layer -> {kx, ky, x0, y0} once its local units are measured
RS.shown = RS.shown or false

local function Menu(...)
  return VRFW.host.menu_command(...)
end

local function Log(msg)
  RS.logger = RS.logger or VRFW.logger.new("VictoryRoadDeluxe real skill button:")
  RS.logger(msg)
end

-- A value of options.toml [config.real_skill_button] (0 with one line when missing).
local function Config(key)
  RS.config = RS.config or {}
  local v = RS.config[key]
  if v == nil then
    v = VRFW.host.command(RS.CMND_CONFIG, "VictoryRoadDeluxe", "real_skill_button." .. key)
    if type(v) ~= "number" then
      Log("options.toml [config.real_skill_button] " .. key .. " missing: 0 is used")
      v = 0
    end
    RS.config[key] = v
  end
  return v
end

local function Global(layer, inst, node)
  local x, y = Menu(VRFW.commands.GET_MESH_GLOBAL_POSITION, layer, inst, node)
  if type(x) ~= "number" or type(y) ~= "number" then
    return nil
  end
  return x, y
end

-- Measures instance 0 of `layer` (one step per frame until done): how a local step moves its node `node` on screen
-- (kx, ky) and the node's own local offset from the layer's origin (ox, oy; the scale moves it).
local function Probe(layer, node)
  local p = RS.places[layer]
  if p ~= nil and p.kx ~= nil then
    return p
  end
  if p == nil then
    RS.places[layer] = {stage = 1}
    Menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, layer, 1, 1, 1, 0)
    Menu(VRFW.commands.SET_LAYER_LOCAL_POS, layer, 0, 0, 0, 0)
    return nil
  end
  local x, y = Global(layer, 0, node)
  if x == nil then
    return nil
  end
  if p.stage == 1 then
    p.x0, p.y0, p.stage = x, y, 2
    -- at scale 1: the global distance of the plate object's two locators (the scale «Pase» is drawn at is measured on it)
    local rx, ry = Global(layer, 0, RS.NODE_RING)
    p.ring = rx ~= nil and math.sqrt((rx - x) ^ 2 + (ry - y) ^ 2) or nil
    Menu(VRFW.commands.SET_LAYER_LOCAL_POS, layer, RS.PROBE_STEP, RS.PROBE_STEP, 0, 0)
    return nil
  end
  if p.stage == 2 then
    p.ux, p.uy = (x - p.x0) / RS.PROBE_STEP, (y - p.y0) / RS.PROBE_STEP
    if math.abs(p.ux) < 0.05 or math.abs(p.uy) < 0.05 then
      RS.places[layer] = nil
      return nil
    end
    p.stage = 3
    Menu(VRFW.commands.SET_LAYER_LOCAL_POS, layer, 0, 0, 0, 0)
    Menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, layer, 2, 2, 1, 0)
    return nil
  end
  -- at scale 2 the node moved once more by its own offset
  p.ox, p.oy = (x - p.x0) / p.ux, (y - p.y0) / p.uy
  p.kx, p.ky = p.ux, p.uy
  Menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, layer, 1, 1, 1, 0)
  return p
end

-- Puts node `node` of `layer` at the global point (gx, gy) moved by (dx, dy) of its local units, at scale `s`.
local function PlaceAt(layer, node, gx, gy, dx, dy, s)
  local p = Probe(layer, node)
  if p == nil then
    return false
  end
  Menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, layer, s, s, 1, 0)
  Menu(VRFW.commands.SET_LAYER_LOCAL_POS, layer, (gx - p.x0) / p.kx + p.ox * (1 - s) + dx, (gy - p.y0) / p.ky + p.oy * (1 - s) + dy, 0, 0)
  return true
end

-- The scale «Pase» is drawn at: its two locators' distance over the plate's own at scale 1 (1 when they cannot be read).
local function PassScale(index)
  local bx, by = Global(RS.BASE_CMD, index, RS.NODE_BASE)
  local rx, ry = Global(RS.BASE_CMD, index, RS.NODE_RING)
  local p = RS.places[RS.PLATE]
  if bx == nil or rx == nil or p == nil or p.kx == nil or p.ring == nil then
    return 1
  end
  local d = math.sqrt((rx - bx) ^ 2 + (ry - by) ^ 2)
  return p.ring > 0.5 and d / p.ring or 1
end

local function SetVisible(on)
  for _, layer in ipairs({RS.PLATE, RS.GAUGE, RS.CAPTION, RS.GLYPHS}) do
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, on)
  end
  RS.shown = on
end

-- The plate's grey-out, as the retail action plates draw it.
local function SetGrey(grey)
  if RS.grey == grey then
    return
  end
  RS.grey = grey
  Menu(VRFW.commands.SET_MESH_VISIBLE, RS.PLATE, RS.NODE_GREY, grey, 0)
  local anime = Menu(RS.CMND_ANIME_INDEX, RS.PLATE, RS.GREY_ANIME, 0)
  Menu(@crc:CMND_STOP_ANIME@, RS.PLATE, anime, 0, 0)
  Menu(@crc:CMND_SKIP_ANIME@, RS.PLATE, anime, 0, grey and 0 or 2, 0)
end

-- The caption's scale: [config] caption_scale, smaller when the word is wider than caption_room (plate units).
local function CaptionScale()
  local s = Config("caption_scale")
  local ok, width = VRFW.host.try_menu_command(RS.CMND_TEXT_SIZE, RS.CAPTION, 0, RS.TEXT)
  if ok and type(width) == "number" and width > 0 and width * s > Config("caption_room") then
    s = Config("caption_room") / width
  end
  return s
end

-- The caption «Técnica» (set once per menu; its fitted scale is kept).
local function SetCaption()
  if RS.caption_scale ~= nil then
    return RS.caption_scale
  end
  local ok, name = VRFW.host.try_command(VRFW.commands.TEXT_GET, RS.NAME_TEXT)
  if not ok or type(name) ~= "string" or name == "" then
    Log("text VictoryRoadDeluxe.real_skill_button not found: the card has no caption")
    name = ""
  end
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, RS.CAPTION, RS.TEXT, name, 0)
  RS.caption_scale = CaptionScale()
  return RS.caption_scale
end

-- The chord as a column: one button glyph per line, the modifier on top (the glyph tags of CMND_VRFW_XSLOT_BTN, which the
-- text renderer draws as the active device's buttons).
local function SetGlyphs(glyphs)
  if RS.glyphs == glyphs then
    return
  end
  RS.glyphs = glyphs
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, RS.GLYPHS, RS.TEXT, (glyphs:gsub("><", ">\n<")), 0)
end

-- The plate in «Pase»'s look, as retail SetupBaseCmdInfo / ResetBaseCmdInfo dress «Pase»: its plate sprites, the blank
-- plate hidden, no retail word, no rough play warning. The plate node _pos_base01 is never shown by a node command (retail
-- never does it for the action plates): showing a node shows its whole subtree again, so it brought back the word the
-- object ships with (gtxt_cmd01, «Chute») and the warning just hidden (owner 2026-11-30).
local function SetupPlate(layer, inst)
  for _, s in ipairs(RS.PLATE_SPRITES) do
    Menu(VRFW.commands.SET_SPRITE, layer, RS.PLATE_ATLAS, s[2], s[1], 0, inst)
  end
  Menu(VRFW.commands.NODE_VISIBLE, layer, RS.NODE_BLANK, false, inst)
  Menu(VRFW.commands.SET_MESH_VISIBLE, layer, RS.NODE_LABEL, false, inst)
  Menu(VRFW.commands.SET_MESH_VISIBLE, layer, RS.NODE_ROUGH_PLAY, false, inst)
end

-- A text layer showing its first text only.
local function SetupText(layer, inst)
  for _, mesh in ipairs(RS.TEXT_MESHES_UNUSED) do
    Menu(VRFW.commands.SET_MESH_VISIBLE, layer, mesh, false, inst)
  end
  Menu(RS.CMND_TEXT_VISIBLE, layer, RS.TEXT_UNUSED, false, inst)
end

function RS.setup_layer(layer, inst)
  if layer == RS.PLATE then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, inst, false)
    SetupPlate(layer, inst)
    RS.places[layer], RS.grey = nil, nil
  elseif layer == RS.GAUGE then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, inst, false)
    local group = Menu(VRFW.commands.GET_GROUP_INDEX, layer, inst, RS.GAUGE_GROUP)
    Menu(VRFW.commands.GROUP_RESET, layer, RS.GAUGE_BAR, group, inst)
    Menu(VRFW.commands.GROUP_RATE, layer, RS.GAUGE_BAR, 0, 0, inst)
    RS.places[layer] = nil
  elseif layer == RS.CAPTION then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, inst, false)
    SetupText(layer, inst)
    RS.places[layer], RS.caption_scale = nil, nil
  elseif layer == RS.GLYPHS then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, inst, false)
    SetupText(layer, inst)
    RS.places[layer], RS.glyphs = nil, nil
  end
end

-- The card's layers dressed again: called where retail dresses «Pase» (SetupBaseCmdInfo), so the card follows each set-up.
local function Dress()
  SetupPlate(RS.PLATE, 0)
  SetupText(RS.CAPTION, 0)
  SetupText(RS.GLYPHS, 0)
  RS.grey = nil
end

function RS.base_cmd(index, action, visible)
  if type(index) ~= "number" then
    return
  end
  if action == RS.ACTION_PASS and visible == true then
    RS.pass_index = index
    Dress()
  elseif RS.pass_index == index then
    RS.pass_index = nil
  end
end

function RS.frame()
  local ok, _, _, ready, _, _, _, glyphs, share, has = VRFW.host.command(RS.CMND_BTN, RS.SLOT)
  local index = RS.pass_index
  local gx, gy
  if index ~= nil then
    gx, gy = Global(RS.BASE_CMD, index, RS.NODE_BASE)
  end
  if ok ~= true or has ~= true or gx == nil then
    if RS.shown then
      SetVisible(false)
    end
    return
  end
  -- the card: under «Pase», at its scale
  local s = PassScale(index)
  if not PlaceAt(RS.PLATE, RS.NODE_BASE, gx, gy, 0, -Config("below_pass") * s, s) then
    return
  end
  local px, py = Global(RS.PLATE, 0, RS.NODE_BASE)
  if px == nil then
    return
  end
  local cs = SetCaption()
  SetGlyphs(type(glyphs) == "string" and glyphs or "")
  PlaceAt(RS.CAPTION, RS.TEXT, px, py, Config("caption_dx") * s, Config("caption_dy") * s, s * cs)
  PlaceAt(RS.GLYPHS, RS.TEXT, px, py, Config("glyphs_dx") * s, Config("glyphs_dy") * s, s * Config("glyphs_scale"))
  PlaceAt(RS.GAUGE, RS.NODE_BASE, px, py, Config("gauge_dx") * s, Config("gauge_dy") * s, s * Config("gauge_scale"))
  SetGrey(ready ~= true)
  local cooling = type(share) == "number" and share < 1
  Menu(VRFW.commands.SET_LAYER_VISIBLE, RS.GAUGE, 0, cooling)
  if cooling then
    Menu(VRFW.commands.GROUP_RATE, RS.GAUGE, RS.GAUGE_BAR, 0, share, 0)
  end
  if not RS.shown then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, RS.PLATE, 0, true)
    Menu(VRFW.commands.SET_LAYER_VISIBLE, RS.CAPTION, 0, true)
    Menu(VRFW.commands.SET_LAYER_VISIBLE, RS.GLYPHS, 0, true)
    RS.shown = true
    Log("shown under «Pase» (action plate " .. tostring(index) .. ", scale " .. string.format("%.2f", s) .. ")")
  end
end

--@lib vrfw_block_helpers.lua#Wrap,WrapAfter
local function RS_Wrap(name, after)
  WrapAfter("VictoryRoadDeluxe.real_skill_button", name, after, function(err)
    Log(name .. " error " .. tostring(err))
  end)
end

RS_Wrap("OnSetupLayer", function(a1, a2)
  RS.setup_layer(a1, a2)
end)
RS_Wrap("SetupBaseCmdInfo", function(index, action, _, visible)
  RS.base_cmd(index, action, visible)
end)
RS_Wrap("ResetBaseCmdInfo", function()
  RS.pass_index = nil
end)
-- frame-calls: loop left: places the card under the pass button each frame from the button state and the plate's position (the HUD moves the plate with no layer event)
RS_Wrap("PostStep", function()
  RS.frame()
end)
