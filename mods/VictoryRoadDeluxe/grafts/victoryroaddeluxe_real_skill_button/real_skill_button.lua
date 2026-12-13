-- VictoryRoadDeluxe real skill button, soccer_command_action_menu / soccer_battle_command_action_menu (docs/mods/victoryroaddeluxe-real-skill-draw.md).
-- In a focus duel a third action card stands in «Pase»'s row, right of it with a gap (owner 2026-12-08), at «Paso lateral»'s
-- size (owner 2026-12-07), in the look of «Pase» (owner sketch B, 2026-11-28; 2026-12-08: the same box and word style): the
-- retail action plate object (a layer of Features/RealSkill/real_skill_button.toml) with «Pase»'s own plate sprites and, in
-- its word slot, the word sprite «Skill» of the same kind as «Pase»'s (Features/RealSkill/real_skill_word). The chord of
-- the real skill draw (the extra slot VictoryRoadDeluxe.real_skill_draw, RB then B), as the game's button glyphs that
-- follow the active device, stands just left of the box, vertically centred on it, as the game sets a face button's glyph
-- beside its plate. Greyed while it cannot be used; while the team's cooldown runs the retail recast ring right of the plate
-- (owner 2026-12-05) fills. It is drawn only while the slot is offered (CMND_VRFW_XSLOT_BTN `has`: its option row on, an
-- offline match, a move for the controlled player's duel role) and while «Pase» and «Paso lateral» are shown, as they give
-- its place and size. Every place and size is options.toml [config.real_skill_button]. The engine is asked only inside the wrapped callbacks; CMND_VRFW_XSLOT_BTN only when the menu feed
-- VRFW.xslot.btn brings a change (docs/framework/menu-event.md «Menu feeds»). The card is placed again only after such a
-- change or a layer change of the menu (VRFW.host.layers.version), then follows the HUD for follow_frames frames (its
-- slide); between changes a frame costs no engine call.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.real_skill_button = VictoryRoadDeluxe.real_skill_button or {}
local RS = VictoryRoadDeluxe.real_skill_button

RS.SLOT = "VictoryRoadDeluxe.real_skill_draw"
RS.CMND_BTN = @crc:CMND_VRFW_XSLOT_BTN@
RS.CMND_TEXT_SIZE = @crc:CMND_GET_MENU_TEXT_RECT_SIZE@ -- (layer, instance, text node) -> width, height of the node's text
RS.CMND_TEXT_VISIBLE = @crc:CMND_SET_MENU_TEXT_VISIBLE@
-- The retail action plates (4 instances; SetupBaseCmdInfo gives each its action) and the actions of «Pase» (gtxt_cmd09) and
-- «Paso lateral» (gtxt_cmd08).
RS.BASE_CMD = @crc:soccer08_08_cmd_act_base_cmd@
RS.ACTION_PASS = 9
RS.ACTION_STEP = 8
-- The added layers: the card, its recast gauge, the chord's glyphs.
RS.PLATE = @crc:vrd_real_skill_cmd@
RS.GAUGE = @crc:vrd_real_skill_recast_gauge@
RS.CAPTION = @crc:vrd_real_skill_caption@
-- Nodes of the action plate object (soccer08_08): its label sprite (the retail word and icon), its grey cover, the rough
-- play warning (the blue «!» triangle at the plate's right end, shown by retail SetupBaseCmdInfo only for actions 23 and 24),
-- the blank plate (_pos_base02, _cmd_base_blank01: the light empty plate retail ResetBaseCmdInfo hides), the plate itself
-- (_pos_base01, the parent of the plate sprites, the word, the grey cover and the warning) and the two static nodes the scale
-- is measured on (the touch area's corner at (-74, 26) and the ring locator at the plate's centre: siblings under the
-- object's output, which the plate's animations do not move).
RS.NODE_LABEL = @crc:_gtxt_cmd01@
RS.NODE_GREY = @crc:_cmd_base_grayout01@
RS.NODE_ROUGH_PLAY = @crc:_icon_roughplay01@
RS.NODE_BLANK = @crc:_pos_base02@
RS.NODE_BASE = @crc:_pos_base01@
RS.NODE_RING = @crc:_pos_ring01@
RS.NODE_TOUCH = @crc:_touch_cmd_base01@
-- «Pase»'s plate sprites and the card's word in the plate's texture slots (retail SwapTextureBaseCmd for action 9; the word
-- is served from the mod's own atlas by the sprite redirect Features/RealSkill/real_skill_word).
RS.PLATE_ATLAS = VRFW.crc32("#/menu/00_soccer/soccer08/soccer08_08/<LG>/soccer08_08.g4tx")
RS.PLATE_SPRITES = {
  {@crc:cmd_base01@, @crc:cmd_base02@},
  {@crc:cmd_base_add01@, @crc:cmd_base_add02@},
  {@crc:gtxt_cmd01@, @crc:victoryroaddeluxe_gtxt_real_skill01@},
}
-- The text object of the glyphs (cr_transform_name, the Spirit plates' name: style fs_sp_name_cmd01, the retail
-- move-command font, gaiji 48, left-aligned): its text (box 640 x 40 hanging from (0, 20), so its left end and line centre
-- are the object's _pos_base01, by which the layer is placed), and the parts of its layout it does not show (the pill band
-- beside the text and its text; the power-guide icon and the plus, which its layout parks off screen).
RS.TEXT = @crc:_text_btn01@
RS.TEXT_UNUSED = @crc:_text_btn02@
RS.TEXT_MESHES_UNUSED = {@crc:_pw_guide01@, @crc:_icon_pw_guide01@, @crc:_btn_plus01@}
-- The retail grey-out animation of an action plate and the recast bar of the gauge object (SetupCommandActionBaseGrayout,
-- the recast gauges' OnSetupLayer in soccer_command_action_menu_inc).
RS.GREY_ANIME = VRFW.menu_keys.COMMAND_GREY_ANIME
RS.GAUGE_GROUP = @crc:bar@
RS.GAUGE_BAR = @crc:recast01@
RS.CMND_ANIME_INDEX = VRFW.commands.ANIME_INDEX
-- Local units of one probe move.
RS.PROBE_STEP = 100

RS.pass_index = RS.pass_index or nil   -- the instance of the action plates that shows «Pase» (nil = none shown)
RS.step_index = RS.step_index or nil   -- the instance that shows «Paso lateral» (nil = none shown)
RS.places = RS.places or {}            -- layer -> {kx, ky, x0, y0} once its local units are measured
RS.shown = RS.shown or false

local function Menu(...)
  return VRFW.host.menu_command(...)
end

local function Log(msg)
  RS.logger = RS.logger or VRFW.logger.new("VictoryRoadDeluxe real skill button:")
  RS.logger(msg)
end

-- A number of options.toml [config.real_skill_button], read once (no default: VRFW.host.config raises when missing).
local function Config(key)
  RS.config = RS.config or {}
  local v = RS.config[key]
  if v == nil then
    v = VRFW.host.config("VictoryRoadDeluxe", "real_skill_button." .. key, "number")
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

-- The global distance of an action plate's two static nodes (touch area corner, ring locator): 78.4 x its drawn scale.
local function Span(layer, inst)
  local tx, ty = Global(layer, inst, RS.NODE_TOUCH)
  local rx, ry = Global(layer, inst, RS.NODE_RING)
  if tx == nil or rx == nil then
    return nil
  end
  return math.sqrt((tx - rx) ^ 2 + (ty - ry) ^ 2)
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
    -- at scale 1: the plate's own span (the scale «Paso lateral» is drawn at is measured on it)
    p.span = Span(layer, 0)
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

-- The scale the retail action plate `index` is drawn at: its span over the card's own at scale 1 (nil while either cannot be
-- read).
local function PlateScale(index)
  local p = RS.places[RS.PLATE]
  local d = Span(RS.BASE_CMD, index)
  if d == nil or p == nil or p.span == nil or p.span < 1 then
    return nil
  end
  return d / p.span
end

local function SetVisible(on)
  for _, layer in ipairs({RS.PLATE, RS.GAUGE, RS.CAPTION}) do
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

-- The glyph row: the chord's glyph tags (CMND_VRFW_XSLOT_BTN, drawn by the text renderer as the active device's buttons,
-- the modifier first). Set again only when the glyphs change (another device) or the layer is set up again; answers the
-- row's width in its text units (0 while it cannot be read, logged once per row).
local function SetGlyphs(glyphs)
  if RS.glyphs == glyphs and RS.glyph_width ~= nil then
    return RS.glyph_width
  end
  RS.glyphs = glyphs
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, RS.CAPTION, RS.TEXT, glyphs, 0)
  local ok, width = VRFW.host.try_menu_command(RS.CMND_TEXT_SIZE, RS.CAPTION, 0, RS.TEXT)
  if glyphs == "" then
    width = 0
  elseif not ok or type(width) ~= "number" or width <= 0 then
    Log("glyph row «" .. glyphs .. "»: no text width, placed from the box's left end")
    width = 0
  end
  RS.glyph_width = width
  return width
end

-- The plate in «Pase»'s look, as retail SetupBaseCmdInfo / ResetBaseCmdInfo dress «Pase»: its plate sprites, the card's
-- word in the word slot (never the word the object ships with, gtxt_cmd01 «Chute»), the blank plate hidden, no rough play
-- warning. The plate node _pos_base01 is never shown by a node command (retail never does it for the action plates):
-- showing a node shows its whole subtree again, the warning too (owner 2026-11-30).
local function SetupPlate(layer, inst)
  for _, s in ipairs(RS.PLATE_SPRITES) do
    Menu(VRFW.commands.SET_SPRITE, layer, RS.PLATE_ATLAS, s[2], s[1], 0, inst)
  end
  Menu(VRFW.commands.NODE_VISIBLE, layer, RS.NODE_BLANK, false, inst)
  Menu(VRFW.commands.SET_MESH_VISIBLE, layer, RS.NODE_LABEL, true, inst)
  Menu(VRFW.commands.SET_MESH_VISIBLE, layer, RS.NODE_ROUGH_PLAY, false, inst)
end

-- A text layer showing its first text only.
local function SetupText(layer, inst)
  for _, mesh in ipairs(RS.TEXT_MESHES_UNUSED) do
    Menu(VRFW.commands.SET_MESH_VISIBLE, layer, mesh, false, inst)
  end
  Menu(RS.CMND_TEXT_VISIBLE, layer, RS.TEXT, true, inst)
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
    RS.places[layer], RS.glyph_width, RS.glyphs = nil, nil, nil
  end
end

-- The card's layers dressed again: called where retail dresses «Pase» (SetupBaseCmdInfo), so the card follows each set-up.
local function Dress()
  SetupPlate(RS.PLATE, 0)
  SetupText(RS.CAPTION, 0)
  RS.grey = nil
end

function RS.base_cmd(index, action, visible)
  if type(index) ~= "number" then
    return
  end
  RS.version = nil -- the action plates changed: the card follows them again
  if RS.pass_index == index then
    RS.pass_index = nil
  end
  if RS.step_index == index then
    RS.step_index = nil
  end
  if action == RS.ACTION_PASS and visible == true then
    RS.pass_index = index
    Dress()
  elseif action == RS.ACTION_STEP and visible == true then
    RS.step_index = index
  end
end

RS.FEED = "VRFW.xslot.btn"

-- The feed's delivery: some slot button changed; the command is asked again at the next frame.
function RS.heard()
  RS.due = true
end

-- Subscribes this VM to the button feed once (a refusal is logged: no feed, no card).
function RS.listen()
  RS.listened = true
  if not VRFW.menu_event.listen(RS.FEED, "VictoryRoadDeluxe.real_skill_button", RS.heard) then
    Log("no menu feed reaches this menu: no card")
  end
end

-- One frame: the card drawn after a button change or a layer change of the menu and while it follows the HUD, else nothing.
function RS.frame()
  if not RS.listened then
    RS.listen()
  end
  local version = VRFW.host.layers.version()
  if RS.due or version == nil or version ~= RS.version then
    RS.follow = Config("follow_frames")
  end
  if (RS.follow or 0) <= 0 then
    return
  end
  RS.follow = RS.follow - 1
  RS.draw()
  -- the card's own show and hide change the version: the follow does not restart for them
  RS.version = VRFW.host.layers.version()
end

-- Places the card, its glyphs and its recast ring from the button state and «Pase»'s place.
function RS.draw()
  if RS.due then
    RS.due = false
    RS.btn = { VRFW.host.command(RS.CMND_BTN, RS.SLOT) }
  end
  local b = RS.btn or {}
  local ok, ready, glyphs, share, has = b[1], b[4], b[8], b[9], b[10]
  local index, step = RS.pass_index, RS.step_index
  local gx, gy
  if index ~= nil and step ~= nil then
    -- the card's row: «Pase»'s centre
    gx, gy = Global(RS.BASE_CMD, index, RS.NODE_BASE)
  end
  if ok ~= true or has ~= true or gx == nil or gy == nil then
    if RS.shown then
      SetVisible(false)
    end
    return
  end
  -- the card: at «Paso lateral»'s scale, right of «Pase» (drawn at its own scale) past a gap and the glyphs (nil until the
  -- card's own probe has measured its span)
  local s, sp = PlateScale(step), PlateScale(index)
  local half, gs = Config("plate_half_width"), Config("glyph_scale")
  local gw = SetGlyphs(type(glyphs) == "string" and glyphs or "") * gs
  local dx = s ~= nil and sp ~= nil and (half * sp + (Config("pass_gap") + gw + Config("glyph_gap") + half) * s) or 0
  if not PlaceAt(RS.PLATE, RS.NODE_BASE, gx, gy, dx, 0, s or 1) or s == nil or sp == nil then
    return
  end
  local px, py = Global(RS.PLATE, 0, RS.NODE_BASE)
  if px == nil then
    return
  end
  -- the glyphs: their right end a gap left of the box, on its line centre
  PlaceAt(RS.CAPTION, RS.NODE_BASE, px, py, -(half + Config("glyph_gap") + gw) * s, Config("glyph_dy") * s, s * gs)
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
    RS.shown = true
    Log("shown right of «Pase» (action plates " .. tostring(index) .. " and " .. tostring(step) .. ", scale " .. string.format("%.2f", s) .. ", «Pase» " .. string.format("%.2f", sp) .. ", glyphs «" .. tostring(RS.glyphs) .. "» width " .. string.format("%.1f", RS.glyph_width or 0) .. ")")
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
  RS.pass_index, RS.step_index, RS.version = nil, nil, nil
end)
-- frame-calls: places the card only for follow_frames frames after a button feed change or a layer change (the HUD's slide); idle frames call nothing
RS_Wrap("PostStep", function()
  RS.frame()
end)
