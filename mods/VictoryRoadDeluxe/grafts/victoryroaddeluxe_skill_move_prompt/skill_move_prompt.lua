-- VictoryRoadDeluxe skill move prompt, soccer_command_action_menu (docs/mods/victoryroaddeluxe-skill-move-prompt.md).
-- The mirror of the game's «R1 + bolt» guide (layer soccer08_19_skill_open_guide) across the centre of «Pase» (owner
-- 2026-12-05): a copy of the guide's object (Features/SkillMoves/skill_move_prompt.toml) showing the right stick's glyph and
-- a player icon of the game, for the skill moves (row skill_moves). It looks like the guide: every look command any
-- script sends the guide (sprites, node places and sizes, scale) is kept and sent to the copy too, but for its icon and
-- glyph. It shows and hides with the game's attack dash guide, the mechanism of the L2 press prompt (VRFW.attach_guide,
-- owner 2026-12-06: the game sets the guide every frame; the copy changes only when that request changes), while the
-- row is on and the match is offline. Its place is measured when it shows or the guide, «Pase» or the cluster is placed
-- (a layer open or a place command), one frame later, never every frame; «Pase» (SetupBaseCmdInfo action 9) is only the
-- plate it mirrors across. The policy is options.toml [config.skill_move_prompt].
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.skill_move_prompt = VictoryRoadDeluxe.skill_move_prompt or {}
local SP = VictoryRoadDeluxe.skill_move_prompt

SP.CMND_OPTION = @crc:CMND_VRFW_OPTION_GET@
-- The game's guide, its copy, the action plates (SetupBaseCmdInfo gives each its action; «Pase» is action 9) and the
-- cluster the plates stand in.
SP.GUIDE = @crc:soccer08_19_skill_open_guide@
SP.COPY = @crc:vrd_skill_move_prompt@
SP.BASE_CMD = @crc:soccer08_08_cmd_act_base_cmd@
SP.CLUSTER = @crc:soccer08_07_cmd_act_btn_cmd_base@
SP.ACTION_PASS = 9
-- Nodes of the guide's object: its locator (measured on both layers), the icon quad and its sprite slot, the glyph text.
-- «Pase»'s plate is measured on its own locator, the plate's centre.
SP.NODE_BASE = @crc:_pos_base01@
SP.NODE_ICON = @crc:_icon_tech_guide01@
SP.ICON_SLOT = @crc:icon_tech_guide01@
SP.NODE_TEXT = @crc:_text_btn01@
-- Frames a pending measure may wait for a readable screen place before it gives up until the next ask.
SP.MEASURE_FRAMES = 10

local C = VRFW.commands

SP.look = SP.look or {}        -- key -> {id, args...}: the guide's last look commands, sent to the copy as well
SP.layer_pos = SP.layer_pos or nil -- {x, y, z}: the guide's last local place (nil = the layout's)
SP.copy_x = SP.copy_x or 0     -- the copy's local x
SP.unit = SP.unit or nil       -- screen units per local unit of the copy (measured once per layer set-up)
SP.probe = SP.probe or nil     -- the copy's unit probe (VRFW.unit_probe, x only) while it measures
SP.shown = SP.shown or false   -- the copy is shown (VRFW.attach_guide says)
SP.pending = SP.pending or false -- a place to measure at the next PostStep
SP.waited = SP.waited or 0     -- frames the pending measure found no screen place
SP.logged = SP.logged or {}    -- log lines written once per session
SP.pass_index = SP.pass_index or nil

local function Menu(...)
  return VRFW.host.menu_command(...)
end

local function Log(msg)
  SP.logger = SP.logger or VRFW.logger.new("VictoryRoadDeluxe skill move prompt:")
  SP.logger(msg)
end

local function LogOnce(msg)
  if not SP.logged[msg] then
    SP.logged[msg] = true
    Log(msg)
  end
end

-- A value of options.toml [config.skill_move_prompt], read once (nil, logged once by VRFW.host.config_or_warn, when missing).
local function Config(key)
  SP.config = SP.config or {}
  local v = SP.config[key]
  if v == nil then
    v = VRFW.host.config_or_warn("VictoryRoadDeluxe", "skill_move_prompt." .. key)
    if v == nil then
      return nil
    end
    SP.config[key] = v
  end
  return v
end

local function GlobalX(layer, inst, node)
  local x = Menu(C.GET_MESH_GLOBAL_POSITION, layer, inst, node)
  return type(x) == "number" and x or nil
end

-- The copy is offered: the row is on and the match is offline (asked when the followed guide's request changes).
local function Offered()
  local option = Config("option")
  local value = type(option) == "string" and VRFW.host.command(SP.CMND_OPTION, option) or nil
  return type(value) == "number" and value ~= 0 and not VRFW.online_play()
end

-- The copy's own parts: the icon of [config] icon ("<atlas>:<sprite>") at icon_width x icon_height, the glyph of
-- [config] glyph.
local function Dress()
  local icon = Config("icon")
  local atlas, sprite
  if type(icon) == "string" then
    atlas, sprite = icon:match("^(.+):([^:]+)$")
  end
  if atlas ~= nil then
    Menu(C.SET_SPRITE, SP.COPY, VRFW.crc32(atlas), VRFW.crc32(sprite), SP.ICON_SLOT, 0, 0)
  end
  local w, h = Config("icon_width"), Config("icon_height")
  if type(w) == "number" and type(h) == "number" then
    Menu(C.NODE_SIZE, SP.COPY, 0, SP.NODE_ICON, w, h)
  end
  local glyph = Config("glyph")
  if type(glyph) == "string" then
    Menu(C.SET_MENU_TEXT_STRING, SP.COPY, SP.NODE_TEXT, glyph, 0)
  end
end

-- The guide's look on the copy: every kept command, then the copy's own parts over them.
local function ApplyLook()
  for _, c in pairs(SP.look) do
    Menu(c[1], SP.COPY, table.unpack(c, 2, c.n))
  end
  Dress()
end

-- The key a look command of the guide is kept under (nil: not a look command, or one of the copy's own parts).
local LOOK_KEYS = {
  [C.SET_SPRITE] = function(_, _, slot) return slot ~= SP.ICON_SLOT and slot or nil end,   -- (atlas, sprite, slot, 0, inst)
  [C.NODE_POSITION] = function(_, node, axis) return node ~= SP.NODE_ICON and (node .. ":" .. tostring(axis)) or nil end, -- (inst, node, axis, v)
  [C.NODE_SIZE] = function(_, node) return node ~= SP.NODE_ICON and node or nil end,       -- (inst, node, w, h)
  [C.SET_MESH_VISIBLE] = function(node) return node ~= SP.NODE_ICON and node or nil end,   -- (node, on, inst)
  [C.NODE_VISIBLE] = function(node) return node ~= SP.NODE_ICON and node or nil end,       -- (node, on, inst)
  [C.SET_LAYER_LOCAL_SCALE] = function() return 0 end,                                     -- (sx, sy, sz, inst)
}

local function Remember(id, ...)
  local key_of = LOOK_KEYS[id]
  local key = key_of and key_of(...)
  if key == nil then
    return false
  end
  SP.look[id .. "|" .. tostring(key)] = table.pack(id, ...)
  return true
end

-- The copy's local place: the guide's height, its own x (the mirror, set by Measure).
local function PlaceCopy()
  local p = SP.layer_pos or {0, 0, 0}
  Menu(C.SET_LAYER_LOCAL_POS, SP.COPY, SP.copy_x, p[2], p[3], 0)
end

local function Ask()
  if SP.shown then
    SP.pending, SP.waited = true, 0
  end
end

-- One step of the measure (PostStep, only while a place is pending): first the copy's screen unit (VRFW.unit_probe on
-- x, once per set-up), then the mirror of the guide's locator across «Pase»'s: x' = 2 * pass - guide, the guide's height.
local function Measure()
  if not SP.shown or SP.pass_index == nil then
    SP.pending = false
    return
  end
  if SP.unit == nil then
    if SP.probe == nil then
      local base = SP.copy_x
      SP.probe = VRFW.unit_probe.new({
        axes = "x",
        read_frames = SP.MEASURE_FRAMES,
        place = function(dx) SP.copy_x = base + dx; PlaceCopy() end,
        read = function() return GlobalX(SP.COPY, 0, SP.NODE_BASE) end,
      })
    end
    local result, why = SP.probe:step()
    if result == nil then
      return
    end
    SP.probe = nil
    if result == false then
      LogOnce("the copy's screen unit cannot be measured (" .. why .. "): not placed")
      SP.pending = false
      return
    end
    SP.unit = result.unit_x
    return
  end
  local own = GlobalX(SP.COPY, 0, SP.NODE_BASE)
  if own == nil then
    SP.waited = SP.waited + 1
    if SP.waited >= SP.MEASURE_FRAMES then
      LogOnce("the copy's screen place cannot be read: not placed")
      SP.pending = false
    end
    return
  end
  local guide = GlobalX(SP.GUIDE, 0, SP.NODE_BASE)
  local pass = GlobalX(SP.BASE_CMD, SP.pass_index, SP.NODE_BASE)
  if guide == nil or pass == nil then
    SP.pending = false
    return
  end
  SP.copy_x = SP.copy_x + (2 * pass - guide - own) / SP.unit
  PlaceCopy()
  SP.pending = false
  LogOnce("placed: mirror of the guide across «Pase» (action plate " .. tostring(SP.pass_index) .. ")")
end

-- The copy shown or hidden by VRFW.attach_guide (it sent the layer command): a show asks for a place.
local function Shown(on)
  SP.shown = on
  if on then
    LogOnce("dash guide shown: copy shown")
    Ask()
  else
    LogOnce("dash guide gone (or row off, or online): copy hidden")
    SP.pending = false
  end
end

-- The copy follows the game's guide of [config] follow_guide / follow_instance (set up again: its state is sent again).
local function Follow()
  local guide, instance = Config("follow_guide"), Config("follow_instance")
  if type(guide) ~= "string" or type(instance) ~= "number" then
    return
  end
  if VRFW.attach_guide.follow(SP.COPY, 0, { guide = VRFW.crc32(guide), guide_instance = instance, gate = Offered,
                                            on_change = Shown }) then
    VRFW.attach_guide.refresh(SP.COPY, 0, true)
  end
end

-- The retail plate functions do nothing while the menu plays a coroutine (its own guard): neither does the copy.
local function Playing()
  local t = rawget(_ENV, "t")
  return type(t) == "table" and t.playCoroutine ~= nil
end

function SP.setup_layer(layer)
  if layer == SP.COPY then
    SP.unit, SP.probe, SP.copy_x = nil, nil, 0
    SP.shown = false
    Menu(C.SET_LAYER_VISIBLE, SP.COPY, 0, false)
    ApplyLook()
    PlaceCopy()
    Follow()
  end
end

-- A layer opens (and ends its open motion): the copy's own open keeps the copy's state (an open shows a layer); any of
-- the three measured layers asks for a place.
function SP.open_layer(layer)
  if layer == SP.COPY then
    Menu(C.SET_LAYER_VISIBLE, SP.COPY, 0, SP.shown)
    Ask()
  elseif layer == SP.GUIDE or layer == SP.BASE_CMD or layer == SP.CLUSTER then
    Ask()
  end
end

-- SetupBaseCmdInfo(index, action, usable, visible): «Pase» (action 9) shown on plate `index` (the plate the copy mirrors
-- across: a new plate asks for a place), or that plate changed.
function SP.base_cmd(index, action, visible)
  if type(index) ~= "number" or Playing() then
    return
  end
  if action == SP.ACTION_PASS and visible == true then
    if SP.pass_index ~= index then
      SP.pass_index = index
      Ask()
    end
  elseif SP.pass_index == index then
    SP.pass_index = nil
  end
end

function SP.reset_base_cmd()
  if Playing() then
    return
  end
  SP.pass_index = nil
end

-- The guide's look and place commands, sent by any script: kept and sent to the copy; a place asks for a measure.
VRFW.host.hook_command({C.SET_SPRITE, C.NODE_POSITION, C.NODE_SIZE, C.SET_MESH_VISIBLE, C.NODE_VISIBLE,
  C.SET_LAYER_LOCAL_SCALE, C.SET_LAYER_LOCAL_POS}, function(nxt, id, layer, ...)
  local r = table.pack(nxt(id, layer, ...))
  if layer == SP.GUIDE then
    if id == C.SET_LAYER_LOCAL_POS then
      local x, y, z = ...
      SP.layer_pos = {x, y, z}
      PlaceCopy()
      Ask()
    elseif Remember(id, ...) then
      Menu(id, SP.COPY, ...)
      if id == C.SET_LAYER_LOCAL_SCALE then
        Ask()
      end
    end
  elseif (layer == SP.BASE_CMD or layer == SP.CLUSTER) and (id == C.SET_LAYER_LOCAL_POS or id == C.SET_LAYER_LOCAL_SCALE) then
    Ask()
  end
  return table.unpack(r, 1, r.n)
end, "VictoryRoadDeluxe.skill_move_prompt", { menu = true })

--@lib vrfw_block_helpers.lua#Wrap,WrapAfter
local function SP_Wrap(name, after)
  WrapAfter("VictoryRoadDeluxe.skill_move_prompt", name, after, function(err)
    Log(name .. " error " .. tostring(err))
  end)
end

SP_Wrap("OnSetupLayer", function(a1)
  SP.setup_layer(a1)
end)
-- The menu's script defines no OnOpenLayer / OnOpenEndLayer: created, so the game calls them by name at each open.
for _, point in ipairs({ "OnOpenLayer", "OnOpenEndLayer" }) do
  VRFW.host.wrap_once(point, "VictoryRoadDeluxe.skill_move_prompt", function(previous, a1, ...)
    local r = table.pack(previous(a1, ...))
    local ok, err = pcall(SP.open_layer, a1)
    if not ok then
      Log(point .. " error " .. tostring(err))
    end
    return table.unpack(r, 1, r.n)
  end, { create = true })
end
SP_Wrap("SetupBaseCmdInfo", function(index, action, _, visible)
  SP.base_cmd(index, action, visible)
end)
SP_Wrap("ResetBaseCmdInfo", function()
  SP.reset_base_cmd()
end)
-- No game call unless a place is pending (asked by a layer open or a place command above).
SP_Wrap("PostStep", function()
  if SP.pending then
    Measure()
  end
end)
