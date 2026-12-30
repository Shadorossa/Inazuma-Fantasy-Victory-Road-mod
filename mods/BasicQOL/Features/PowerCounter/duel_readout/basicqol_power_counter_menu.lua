
-- SetupSoccereMenuCharaModel and GetMenuCharaCaptureCameraType for the busts
pcall(INCLUDE, "LUA_SOCCER_COMMON")

local LABEL_ATTACKS = { true, false, true, false }   -- per label: the side attacks

-- what only this screen does with the plates: `anime` is the plate's slide group (their layers and nodes: BasicQOL.power_counter.PLATES)
local PLATES = {
  { anime = "telop01", keep = "_pos_telop03_l", hide = "_pos_telop03_r",
    picture_label = "_gtxt_br_total_at01", portrait = "_icon_br_chr_dmy01", placeholder = "_num_br_total_at01_dmy01",
    label_end_key = "left_label_end_x", edge_key = "left_plate_edge", bust_slot = 0, bust_turn = 30, bust_key = "basicqol_duel_bust_left", side = "left" },
  { anime = "telop02", keep = "_pos_telop03_r", hide = "_pos_telop03_l",
    picture_label = "_gtxt_br_total_at02", portrait = "_icon_br_chr_dmy02", placeholder = "_num_br_total_at02_dmy01",
    label_end_key = "right_label_end_x", edge_key = "right_plate_edge", bust_slot = 1, bust_turn = -30, bust_key = "basicqol_duel_bust_right", side = "right" },
}

local ANIME_COMMON = "list"   -- the plates' common open group
local ANIME_FORWARD = 0
local ANIME_REVERSE = 2
local BRECHA_BLOCK = "_pos_telop02"
local PRIM_TOTAL = "num_br_total_at01"
-- every other number of the plates' objects (brecha / save percentages, the second total): by name, and the ones
-- whose names are not known
local PRIMS_HIDDEN = { 1219286211, 3517285753, 2795681263, 952508492, 1338052826, 3603448160, 1536362464,
  1502288020, 2571853099, 3862398564 }
local PRIMS_HIDDEN_NAMED = { "num_br_tech_at01", "num_br_bond_at01", "num_br_kp01" }

-- commands the retail plates use whose names are not known
local CMD_BUST_LOOK = 156084207
local CMD_BUST_SWAP = 3747175963

-- The framework command names are read in Names() from OnInit: VRFW exists only once the patch files ran, after this
-- chunk loaded (docs/framework/recipes.md, menu screen scripts).
local CMD_NODE_VISIBLE, CMD_PRIM_VISIBLE, CMD_PRIM_VALUE, CMD_NODE_POSITION
local CMD_SUSPEND, CMD_BUST_SET_KEY, CMD_BUST_COMPLETE
local function Names()
  CMD_NODE_VISIBLE = VRFW.commands.NODE_VISIBLE
  CMD_PRIM_VISIBLE = VRFW.commands.PRIM_VISIBLE
  CMD_PRIM_VALUE = VRFW.commands.PRIM_VALUE
  CMD_SUSPEND = VRFW.commands.SET_LAYER_SUSPEND_ENABLE
  CMD_NODE_POSITION = VRFW.commands.NODE_POSITION
  CMD_BUST_SET_KEY = VRFW.commands.MODEL_SLOT_RESET
  CMD_BUST_COMPLETE = VRFW.commands.MODEL_COMPLETE
end

-- the retail banner's values (soccer_zone_menu UpdateATKPTelopCharaIcon)
local BUST_CAMERA = 94068733
local BUST_POSE = "UIポーズ1L"
local BUST_MOTION = "怒1L"
local BUST_CHANGE_ARG = 9

local PC = nil                    -- BasicQOL.power_counter (assets/lua/_all/power_counter.lua)
local counters = nil              -- per plate: { value, chara, attacks, roll }
local layout = nil                -- options.toml [config.duel_counter]; nil = the retail number place
local busts = {}
local bust_states = {}            -- per plate: what its bust setup did, for the log
local plates_opened = 0
local open_logged = false
local tags = nil                  -- the «critical» and «fumble» tags of this opening

local logger
local function Log(...)
  logger = logger or VRFW.logger.new("BasicQOL power counter")
  logger(...)
end

-- The width plate `i`'s total takes, in layout px: the number fit draws a longer one in the width of its rule's digits.
local function TotalWidth(i)
  return VRFW.number_fit.shown_digits(VRFW.ids.crc32(PRIM_TOTAL), counters[i].value) * layout.digit_width
end

-- The layout x where plate `i`'s total ends on the right: its first digit starts `digits_gap` px after the label.
local function DigitsEnd(i)
  return layout[PLATES[i].label_end_key] + layout.digits_gap + TotalWidth(i)
end

-- The node x, in the plate's own units, that centres the total's digits between their start and DigitsEnd.
local function NumberNodeX(i)
  local centre = DigitsEnd(i) - TotalWidth(i) / 2
  return (centre - layout[PLATES[i].edge_key]) / layout.plate_scale
end

-- The layout x where plate `i`'s content ends on the right of its total: its tag's right edge, or the total.
local function TagEnd(i)
  if counters[i].roll then
    return DigitsEnd(i) + layout.tag_gap + layout.tag_width * layout.tag_scale
  end
  return DigitsEnd(i)
end

-- The layout x of plate `i`'s inner and outer content edges at the retail place. The left plate's inner edge is the
-- rightmost of the ribbon's visible end, the total and its tag; the right plate's is its label or the ribbon's visible
-- start. The outer edges are the busts' outer edges, or the right plate's tag when it reaches further. All x are
-- layout px of soccer10_25, which is anchored to the screen centre.
local function InnerEdge(i)
  if i == 1 then
    return math.max(layout.left_ribbon_inner_x, TagEnd(1))
  end
  return math.min(layout.right_ribbon_inner_x, layout.right_label_inner_x)
end

local function OuterEdge(i)
  if i == 1 then
    return layout.left_plate_outer_x
  end
  return math.max(layout.right_plate_outer_x, TagEnd(2))
end

-- The distance from the screen centre to both plates' inner edges: `half_distance`, raised to the retail plates' outer
-- edges plus `plate_gap`, then lowered so the wider plate still fits in `layout_width`. It never drops below the retail
-- plates' outer edges, so the plates never cover them.
local function HalfDistance()
  local retail = math.max(-layout.left_plate_outer_x, layout.right_plate_outer_x)
  local widest = math.max(InnerEdge(1) - OuterEdge(1), OuterEdge(2) - InnerEdge(2))
  local fit = layout.layout_width / 2 - widest
  return math.max(math.min(math.max(layout.half_distance, retail + layout.plate_gap), fit), retail)
end

-- The layer x that puts plate `i`'s inner edge at minus (left) or plus (right) HalfDistance, so both plates mirror each
-- other about the centre line and a longer total grows outward. A layer's local position is in layout px with y up,
-- and y 0 keeps both plates on the retail line.
local function PlateShift(i)
  local half = HalfDistance()
  return (i == 1 and -half or half) - InnerEdge(i)
end

-- asked once per opening
local function ReadCounters()
  if counters ~= nil then
    return
  end
  local left_power, left_label, right_power, right_label, left_move, right_move, left_chara, right_chara = VRFW.host.command(VRFW.commands.BASICQOL_DUEL_READOUT)
  local function counter(power, label, move, chara)
    chara = tonumber(chara) or 0
    return { value = tonumber(power) or 0, chara = chara, attacks = LABEL_ATTACKS[label] == true,
      roll = PC.Roll(chara, move) }
  end
  counters = { counter(left_power, left_label, left_move, left_chara), counter(right_power, right_label, right_move, right_chara) }
  local tunables = VRFW.host.command(VRFW.commands.BASICQOL_DUEL_PLATE_LAYOUT)
  layout = type(tunables) == "table" and tunables or nil
  local rolls = {}
  for i, counter_of in ipairs(counters) do
    rolls[i] = counter_of.value > 0 and counter_of.roll or nil
  end
  if rolls[1] or rolls[2] then
    local ends = layout ~= nil and { DigitsEnd(1) + PlateShift(1), DigitsEnd(2) + PlateShift(2) } or nil
    tags = PC.NewTags(rolls, layout, Log, ends)
    PC.ShowTags(tags)
  end
end

local function SetupBust(plate, plate_index, layer, index, chara)
  if chara == 0 then
    return "no handle"
  end
  if SetupSoccereMenuCharaModel == nil or GetMenuCharaCaptureCameraType == nil then
    return "no retail include"
  end
  local key = VRFW.ids.crc32(plate.bust_key)
  local ok, built = pcall(function()
    if IsInvalidSoccerCharaHdl ~= nil and IsInvalidSoccerCharaHdl(chara) then
      return "invalid handle"
    end
    funcLuaMenuCommand(CMD_BUST_SET_KEY, layer, index, key)
    funcLuaMenuCommand(VRFW.commands.SET_SCN_CHARA_REGIST_TYPE, layer, index, 1, plate.bust_slot)
    local camera = GetMenuCharaCaptureCameraType(chara, BUST_CAMERA)
    local look = funcLuaMenuCommand(CMD_BUST_LOOK, chara)
    if SetupSoccereMenuCharaModel(layer, index, plate.bust_slot, key, chara, 0, 0, 0, plate.bust_turn, VRFW.ids.crc32(BUST_POSE), VRFW.ids.crc32(BUST_MOTION),
        1, 0, camera, nil, nil, nil, nil, nil, look, BUST_CHANGE_ARG) == false then
      return "no chara info"
    end
    funcLuaMenuCommand(CMD_BUST_SWAP, layer, index, VRFW.ids.crc32(plate.portrait), key)
    return "set up"
  end)
  if not ok then
    return "failed: " .. tostring(built)
  end
  if built == "set up" then
    busts[plate_index] = { plate = plate, layer = layer, index = index, frames = 0,
      settle = layout ~= nil and layout.bust_settle_frames or 0 }
  end
  return built
end

local function UpdateBusts()
  for plate_index, bust in pairs(busts) do
    if bust.complete or VRFW.host.menu_command(CMD_BUST_COMPLETE, bust.layer, bust.index, bust.plate.bust_slot) == true then
      bust.complete = true
      if bust.settle > 0 then
        bust.settle = bust.settle - 1
      else
        VRFW.host.menu_command(VRFW.commands.SET_MESH_VISIBLE, bust.layer, VRFW.ids.crc32(bust.plate.portrait), true, bust.index)
        busts[plate_index] = nil
        Log(string.format("bust %s shown after %d frames", bust.plate.side, bust.frames))
      end
    end
    bust.frames = bust.frames + 1
  end
end

local function LogOpen()
  if open_logged or counters == nil then
    return
  end
  open_logged = true
  Log(string.format("opened: left chara 0x%08X bust %s, right chara 0x%08X bust %s", counters[1].chara,
    tostring(bust_states[1]), counters[2].chara, tostring(bust_states[2])))
end

-- the plate's own open animation (it slides in from its side)
local function SlideIn(i, layer, index)
  local anime = VRFW.commands.PLAY_ANIME_TYPE
  VRFW.host.menu_command(anime, layer, index, VRFW.ids.crc32("Open"), ANIME_FORWARD, VRFW.ids.crc32(ANIME_COMMON))
  VRFW.host.menu_command(anime, layer, index, VRFW.ids.crc32("Open"), ANIME_FORWARD, VRFW.ids.crc32(PLATES[i].anime))
end

local function ShowCounter(i, index, counter)
  local plate, value = PLATES[i], counter.value
  local layer = VRFW.ids.crc32(PC.PLATES[i].layer)
  if value <= 0 then
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, index, false)
    return
  end
  VRFW.host.menu_command(CMD_SUSPEND, layer, index, false)
  for _, prim in ipairs(PRIMS_HIDDEN) do
    VRFW.host.menu_command(CMD_PRIM_VISIBLE, layer, index, prim, false)
  end
  for _, name in ipairs(PRIMS_HIDDEN_NAMED) do
    VRFW.host.menu_command(CMD_PRIM_VISIBLE, layer, index, VRFW.ids.crc32(name), false)
  end
  local total = VRFW.ids.crc32(PRIM_TOTAL)
  VRFW.host.menu_command(CMD_PRIM_VISIBLE, layer, index, total, true)
  local prim_index = VRFW.host.menu_command(VRFW.commands.SEARCH_PRIM_INDEX, layer, index, total)
  if prim_index ~= nil then
    VRFW.host.menu_command(CMD_PRIM_VALUE, layer, index, prim_index, value)
  end
  VRFW.host.menu_command(CMD_NODE_VISIBLE, layer, VRFW.ids.crc32(BRECHA_BLOCK), false)
  VRFW.host.menu_command(CMD_NODE_VISIBLE, layer, VRFW.ids.crc32(plate.hide), false)
  VRFW.host.menu_command(CMD_NODE_VISIBLE, layer, VRFW.ids.crc32(plate.keep), true)
  VRFW.host.menu_command(VRFW.commands.SET_MESH_VISIBLE, layer, VRFW.ids.crc32(plate.picture_label), true, index)
  PC.ShowPicture(i, layer, index, counter.attacks and "attack" or "defense")
  VRFW.host.menu_command(VRFW.commands.SET_MESH_VISIBLE, layer, VRFW.ids.crc32(plate.portrait), false, index)
  VRFW.host.menu_command(VRFW.commands.SET_MESH_VISIBLE, layer, VRFW.ids.crc32(plate.placeholder), false, index)
  if layout ~= nil then
    VRFW.host.menu_command(CMD_NODE_POSITION, layer, index, VRFW.ids.crc32(PC.PLATES[i].number_node), 0, NumberNodeX(i))
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_LOCAL_POS, layer, PlateShift(i), 0, 0, index)
  end
  SlideIn(i, layer, index)
end

function OnInit()
  Names()
  PC = BasicQOL.power_counter
  counters, tags = nil, nil
  layout, busts, bust_states, plates_opened, open_logged = nil, {}, {}, 0, false
end

function OnSetupLayer(layer, index)
end

function OnOpenLayer(layer, index)
  local i = (layer == VRFW.ids.crc32(PC.PLATES[1].layer)) and 1 or (layer == VRFW.ids.crc32(PC.PLATES[2].layer)) and 2 or nil
  if i ~= nil then
    ReadCounters()
    ShowCounter(i, index or 0, counters[i])
    if counters[i].value > 0 then
      bust_states[i] = SetupBust(PLATES[i], i, layer, index or 0, counters[i].chara)
    else
      bust_states[i] = "no plate"
    end
    plates_opened = plates_opened + 1
    if plates_opened >= #PLATES then
      LogOpen()
    end
  elseif layer == VRFW.ids.crc32(PC.TAG_LAYER) then
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, index or 0, false)
  end
end

function OnCloseLayer(layer, index)
  if layer == VRFW.ids.crc32(PC.TAG_LAYER) then
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, index or 0, false)
    return
  end
  for i, plate in ipairs(PLATES) do
    if layer == VRFW.ids.crc32(PC.PLATES[i].layer) and counters ~= nil and counters[i].value > 0 then
      VRFW.host.menu_command(VRFW.commands.PLAY_ANIME_TYPE, layer, index or 0, VRFW.ids.crc32("Open"), ANIME_REVERSE, VRFW.ids.crc32(plate.anime))
    end
  end
end

-- the tag layer ended opening: the waiting tags are placed (no frame asks the layer meanwhile)
function OnOpenEndLayer(layer, index)
  PC.TagLayerOpened(tags, layer)
end

-- frame-calls: asks a bust's model only while one is still loading (busts empty once each is shown)
function Step()
  if next(busts) ~= nil then
    UpdateBusts()
  end
end

-- a screen where only one plate opened logs its opening when it closes
function FinalizeMenu()
  LogOpen()
end
