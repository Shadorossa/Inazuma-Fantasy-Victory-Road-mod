-- Victory Road Deluxe points HUD, aura buff row (soccer_team_buff_icon_list_menu): under the round player icon of each
-- aura entry, bars in the points HUD look, stacked: the PE bar while his miximax runs, then the PEG bar while his PEG
-- pool runs (the SP look for a totem). Each bar has on its left the icon of the resource it spends (PE, PEG or SP: the
-- points HUD's own resource sprites, the look the pool's data answers); icon and bar together are as wide as the face
-- plate, flush with its left edge. While an entry's PEG or SP bar shows, its aura ring (the retail recast gauge with the
-- aura type icon on the icon's corner) is hidden: the bar stands for the running aura. The entries' players are the
-- menu's own aura list (the retail table UpdateAuraBuffCharaIcon fills, found through its upvalues). Icon instance i
-- carries bar and resource icon instance i (index attach rows of the icon object, as retail carries the aura ring) on
-- the joint _atc_points_bar01 at the bottom-left corner of the icon's face plate (Features/MatchResources/Menus/buff_bar.toml):
-- each part is sized and set on that joint in its pixels (y up), a gap under the plate, one stack slot under another.
-- A part's sprite, size and place are sent only when they change, and once more when the game sets its layer up or opens
-- it again (OnSetupLayer / OnOpenLayer). Data: buff_bar.toml and the points HUD's looks.
@UPV@
--@lib vrfw_block_helpers.lua#WrapAfter

-- The drawing state of one layer (one instance per aura entry): what each instance was last sent.
local function new_part(layer)
  return { layer = layer, ready = {}, shown = {}, sprite = {}, rate = {}, slot = {} }
end

local BuffBar = {
  L = @BAR@,
  frame = @FRAME@,   -- the retail gauge frame _hp_base01 at scale 1
  thin = @THIN@,     -- the thin bar's size and stack pitch, shared with the bars under the face bubble
  looks = @LOOKS@,   -- per resource (pe, peg, sp): its fill and icon sprites and the icon's width over its height
  FUNCTIONS = { "UpdateAuraBuffCharaIcon", "UpdateAuraActiveTimeGauge" },
  entries = nil,     -- the retail aura list: { { auraCharaHdl, auraAttr }, ... } per icon instance
  searched = false,
  rows = nil,        -- { pe = { bar, icon }, peg = { bar, icon } }, made at the first Step
  sizes = nil,       -- the parts' sizes on the joint, worked out once (sizes())
  ring_hidden = {},  -- [instance] = the aura handle whose ring this graft hid
  failed = false,
}

local function menu(...)
  return VRFW.host.menu_command(...)
end

local log = VRFW.logger.new("VictoryRoadDeluxe buff bar:")

-- The sizes on the joint (joint pixels): every resource icon as tall as one stack slot and as wide as its sprite's
-- aspect gives; the bars start one icon column (the widest icon) plus `resource_gap` right of the plate's left edge and
-- fill the rest of the plate's width, so icon and bar together are as wide as the face.
local function sizes()
  if BuffBar.sizes then
    return BuffBar.sizes
  end
  local L, frame, thin = BuffBar.L, BuffBar.frame, BuffBar.thin
  local icon_height = thin.stack_pitch
  local column = 0
  for _, look in pairs(BuffBar.looks) do
    column = math.max(column, look.tag_aspect * icon_height)
  end
  local bar_x = column + L.resource_gap
  local bar_width = L.face_width - bar_x
  if bar_width <= 0 then
    error(string.format("no room for the bar: icon column %.1f + gap %.1f >= plate width %.1f", column, L.resource_gap, L.face_width))
  end
  BuffBar.sizes = {
    icon_height = icon_height,
    bar_x = bar_x,
    bar_scale_x = bar_width / frame.width,
    bar_scale_y = thin.height / frame.height,
  }
  return BuffBar.sizes
end

-- The retail aura list, found once.
local function aura_entries()
  if not BuffBar.searched then
    BuffBar.searched = true
    BuffBar.entries = upvalue_find(BuffBar.FUNCTIONS, function(list)
      return type(list[1]) == "table" and list[1].auraCharaHdl ~= nil
    end)
    if BuffBar.entries == nil then
      log("the aura list was not found: no bars")
    end
  end
  return BuffBar.entries
end

local function share_of(current, max)
  if type(current) ~= "number" or type(max) ~= "number" or max <= 0 then
    return nil
  end
  local share = current / max
  if share ~= share or share < 0 then
    share = 0
  end
  return math.min(share, 1)
end

-- The pools' and the PE's menu feeds (VRFW.menu_feed, docs/framework/menu-event.md «Menu feeds»): the scripts send the
-- shares that run when they move, so a Step asks nobody. Taken at the first Step; nil = no feed reaches this VM (the
-- commands are asked instead).
local FEED_POOLS, FEED_STAMINA = "VRFW.feed:VictoryRoadDeluxe.points_pools", "VRFW.feed:VictoryRoadDeluxe.points_stamina"
local fed = nil                      -- { pools = { [handle] = { share, totem } }, stamina = { [handle] = share } }

local function heard_pools(...)
  local pools, list = {}, { ... }
  for i = 1, #list - 2, 3 do pools[list[i]] = { share = list[i + 1], totem = list[i + 2] == 1 } end
  fed.pools = pools
end

local function heard_stamina(...)
  local stamina, list = {}, { ... }
  for i = 1, #list - 1, 2 do stamina[list[i]] = list[i + 1] end
  fed.stamina = stamina
end

local function listen()
  if BuffBar.listened then return end
  BuffBar.listened = true
  local events = VRFW.menu_event
  if events == nil then return end
  fed = { pools = {}, stamina = {} }
  local owner = "VictoryRoadDeluxe.points_buff_bar@" .. tostring(fed):gsub("^table: ", "")
  -- LATER: the subscription is kept and made once the loader's commands run (not a refusal)
  local ok_pools, why_pools = events.on(FEED_POOLS, 0, owner .. ".pools", heard_pools)
  local ok_stamina, why_stamina = events.on(FEED_STAMINA, 0, owner .. ".stamina", heard_stamina)
  if not ((ok_pools or why_pools == events.LATER) and (ok_stamina or why_stamina == events.LATER)) then
    fed = nil
    log("no menu feed reaches this menu: the pools are asked every Step")
  end
end

-- The PEG (or SP) pool's share and its resource look while it runs on the player, or nil: the pool answers whether it
-- is a totem's.
local function pool_of(handle)
  if fed ~= nil then
    local v = fed.pools[handle]
    if v == nil then return nil end
    return v.share, v.totem and BuffBar.looks.sp or BuffBar.looks.peg
  end
  local ok, current, max, active, _, _, _, totem = VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_POINTS_PEG, handle)
  if ok ~= true or active ~= 1 then
    return nil
  end
  local share = share_of(current, max)
  if share == nil then
    return nil
  end
  return share, totem == 1 and BuffBar.looks.sp or BuffBar.looks.peg
end

-- The PE share while his miximax runs, or nil.
local function stamina_of(handle)
  if fed ~= nil then
    return fed.stamina[handle]
  end
  local command = VRFW.commands.VICTORYROADDELUXE_POINTS_STAMINA
  local ok, current, max, _, on, _, _, _, _, _, miximax = VRFW.host.command(command, handle)
  if ok ~= true or on ~= 1 or miximax ~= 1 then
    return nil
  end
  return share_of(current, max)
end

-- The layer states come from the kept layer answers (VRFW.host.layers: asked once, again only after a layer command,
-- a layer callback or a menu change), not from IS_OPEN_LAYER / IS_LOADING_LAYER / GET_CREATE_LAYER_NUM /
-- IS_LAYER_VISIBLE every Step (owner rule 2026-11-29: no menu call loops).
local layers = nil                   -- VRFW.host.layers, taken at the first Step (the graft loads before the host)

-- Opens a layer once; true once it is loaded. A loaded layer is not asked again until the kept answers change.
local function layer_open(part)
  if not layers.open(part.layer) then
    part.ready, part.shown, part.sprite, part.rate, part.slot = {}, {}, {}, {}, {}
    part.loaded_at = nil
    menu(VRFW.commands.OPEN_LAYER, part.layer)
    return false
  end
  local version = layers.version()
  if version ~= nil and part.loaded_at == version then
    return true
  end
  if menu(VRFW.commands.IS_LOADING_LAYER, part.layer) == true then
    return false
  end
  part.loaded_at = version
  return true
end

local function hide_meshes(part, instance, meshes)
  for _, mesh in ipairs(meshes) do
    menu(VRFW.commands.SET_MESH_VISIBLE, part.layer, mesh, false, instance)
  end
end

-- A bar instance set up: rates bound, the retail text and empty meshes hidden, the bar's size.
local function setup_bar(part, instance)
  local L, size = BuffBar.L, sizes()
  menu(VRFW.commands.GROUP_RESET, part.layer, L.rate_bar, 0, instance)
  menu(VRFW.commands.GROUP_RESET, part.layer, L.rate_trail, 0, instance)
  hide_meshes(part, instance, L.hidden_meshes)
  menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, part.layer, size.bar_scale_x, size.bar_scale_y, 1, instance)
  part.ready[instance] = true
end

-- A resource icon instance set up: only the gauge's frame mesh stays, which shows the icon sprite.
local function setup_icon(part, instance)
  local L = BuffBar.L
  hide_meshes(part, instance, L.hidden_meshes)
  hide_meshes(part, instance, L.resource_hidden_meshes)
  part.ready[instance] = true
end

local function set_visible(part, instance, on)
  if (part.shown[instance] == true) ~= on then
    part.shown[instance] = on
    menu(VRFW.commands.SET_LAYER_VISIBLE, part.layer, instance, on)
  end
end

-- The fill: `sprite` of `atlas` on the gauge's fill slot.
local function draw_fill(part, instance, share, atlas, sprite)
  local L = BuffBar.L
  if part.sprite[instance] ~= sprite then
    part.sprite[instance] = sprite
    menu(VRFW.commands.SET_SPRITE, part.layer, atlas, sprite, L.slot_fill, 0, instance)
  end
  local last = part.rate[instance]
  if last == nil or math.abs(last - share) > L.rate_step then
    part.rate[instance] = share
    menu(VRFW.commands.GROUP_RATE, part.layer, L.rate_bar, 0, share, instance, true)
    menu(VRFW.commands.GROUP_RATE, part.layer, L.rate_trail, 0, share, instance, true)
  end
end

-- The top of stack slot `slot` on the joint: `gap` under the plate, one stack pitch per slot.
local function slot_top(slot)
  return -BuffBar.L.gap - slot * BuffBar.thin.stack_pitch
end

-- Sets a bar on the joint (joint pixels, y up): the frame's left edge right of the icon column, the top of its visible
-- rows on its slot's top. Moved only when its slot changes.
local function place_bar(part, instance, slot)
  if part.slot[instance] == slot then
    return
  end
  part.slot[instance] = slot
  local frame, size = BuffBar.frame, sizes()
  local left = frame.centre_x - frame.width / 2
  local top = frame.visible_centre_y + frame.visible_height / 2
  local x = size.bar_x - left * size.bar_scale_x
  local y = slot_top(slot) - top * size.bar_scale_y
  menu(VRFW.commands.SET_LAYER_LOCAL_POS, part.layer, x, y, 0, instance)
end

-- Draws the resource icon of `look` in stack slot `slot`: its sprite on the frame slot, sized to the icon's height and
-- aspect, its left edge on the plate's, centred on the bar's visible rows. Sent only when the look or the slot changes.
local function draw_icon(part, instance, slot, look)
  local L, frame, thin, size = BuffBar.L, BuffBar.frame, BuffBar.thin, sizes()
  if part.sprite[instance] == look.icon_sprite and part.slot[instance] == slot then
    return
  end
  if part.sprite[instance] ~= look.icon_sprite then
    menu(VRFW.commands.SET_SPRITE, part.layer, L.atlas, look.icon_sprite, L.slot_frame, 0, instance)
  end
  part.sprite[instance], part.slot[instance] = look.icon_sprite, slot
  local scale_x = look.tag_aspect * size.icon_height / frame.width
  local scale_y = size.icon_height / frame.height
  local bar_middle = slot_top(slot) - thin.height * frame.visible_height / frame.height / 2
  local x = -(frame.centre_x - frame.width / 2) * scale_x
  local y = bar_middle - frame.centre_y * scale_y
  menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, part.layer, scale_x, scale_y, 1, instance)
  menu(VRFW.commands.SET_LAYER_LOCAL_POS, part.layer, x, y, 0, instance)
end

-- Draws one row of an entry (its resource icon and bar) in stack slot `slot`, or hides it when `share` is nil;
-- answers the next free slot.
local function draw_row(row, instance, slot, share, look, atlas, fill)
  if share == nil then
    set_visible(row.bar, instance, false)
    set_visible(row.icon, instance, false)
    return slot
  end
  if not row.bar.ready[instance] then
    setup_bar(row.bar, instance)
  end
  if not row.icon.ready[instance] then
    setup_icon(row.icon, instance)
  end
  draw_fill(row.bar, instance, share, atlas, fill)
  place_bar(row.bar, instance, slot)
  draw_icon(row.icon, instance, slot, look)
  set_visible(row.bar, instance, true)
  set_visible(row.icon, instance, true)
  return slot + 1
end

-- The entry's aura ring hidden while `hide` (its PEG or SP bar shows). The retail update shows the ring again whenever it sets
-- the entry up (a new aura, the menu's layers set up again), so a wanted hide is checked against the layer; a ring this
-- graft hid comes back when that bar goes and the same aura still runs.
local function draw_ring(instance, handle, hide)
  local L = BuffBar.L
  local hidden = BuffBar.ring_hidden
  if hide then
    if layers.shown(L.ring_layer, instance) then
      menu(VRFW.commands.SET_LAYER_VISIBLE, L.ring_layer, instance, false)
    end
    hidden[instance] = handle
  elseif hidden[instance] ~= nil then
    if hidden[instance] == handle and layers.shown(L.portrait_layer, instance) then
      menu(VRFW.commands.SET_LAYER_VISIBLE, L.ring_layer, instance, true)
    end
    hidden[instance] = nil
  end
end

-- The rows' layers and the looks' sprite ids, made at the first Step.
local function rows()
  if BuffBar.rows == nil then
    local L = BuffBar.L
    for _, look in pairs(BuffBar.looks) do
      look.icon_sprite = VRFW.crc32(look.tag)
      look.fill_sprite = look.fill and VRFW.crc32(look.fill) or nil
    end
    BuffBar.rows = {
      pe = { bar = new_part(L.pe_layer), icon = new_part(L.pe_resource_layer) },
      peg = { bar = new_part(L.layer), icon = new_part(L.resource_layer) },
    }
  end
  return BuffBar.rows
end

-- True once every row's layers are loaded. The icon layers open and close with their bars (one layer group, the same
-- flags), so only the bars are asked each Step; an icon layer is asked again only after its bar was found not ready.
local function rows_open(all)
  local open = true
  for _, row in pairs(all) do
    if not layer_open(row.bar) then
      row.icon.loaded = false
      open = false
    end
    if not row.icon.loaded then
      row.icon.loaded = layer_open(row.icon)
      open = open and row.icon.loaded
    end
  end
  return open
end

-- What instance `instance` of `part` was last sent is forgotten (every instance when `instance` is not a number): the
-- next Step sets it up and draws it again, once.
local function forget_drawn(part, instance)
  local kept = { part.ready, part.shown, part.sprite, part.rate, part.slot }
  for _, list in ipairs(kept) do
    if type(instance) == "number" then
      list[instance] = nil
    else
      for k in pairs(list) do list[k] = nil end
    end
  end
end

-- A layer id as an unsigned CRC-32 (the callbacks and the graft tables may give either sign), or nil.
local function unsigned(id)
  if type(id) == "string" then id = VRFW.crc32(id) end
  if type(id) ~= "number" then return nil end
  return id < 0 and id + 4294967296 or id
end

-- The game sets up or opens a layer again (the HUD layer groups reopened after an aura's cut-in, the menu's layers set
-- up again): the instance comes back with the gauge's own sprite and rates (an empty fill under a full red trail), so
-- the parts on that layer, or every part when the portrait that carries them is set up again, are drawn again at the
-- next Step. One forget per engine callback, nothing per frame.
local function relayer(layer, instance)
  if BuffBar.rows == nil then
    return
  end
  local id = unsigned(layer)
  local carrier = id == unsigned(BuffBar.L.portrait_layer)
  for _, row in pairs(BuffBar.rows) do
    for _, part in pairs(row) do
      if carrier or unsigned(part.layer) == id then
        forget_drawn(part, instance)
      end
    end
  end
end

local function listen_layers()
  if BuffBar.layers_listened then return end
  BuffBar.layers_listened = true
  for _, point in ipairs({ "OnSetupLayer", "OnOpenLayer" }) do
    local ok, why = VRFW.host.wrap_once(point, "VictoryRoadDeluxe.points_buff_bar", function(previous, layer, instance, ...)
      relayer(layer, instance)
      return previous(layer, instance, ...)
    end, { create = true })
    if not ok then
      log("no " .. point .. " wrap (" .. tostring(why) .. "): bars are not drawn again after the game sets their layers up")
    end
  end
end

local function step()
  if BuffBar.failed then
    return
  end
  layers = layers or VRFW.host.layers
  listen()
  listen_layers()
  local entries = aura_entries()
  if entries == nil then
    return
  end
  local L, looks, all = BuffBar.L, BuffBar.looks, rows()
  if not rows_open(all) then
    return
  end
  local count = layers.count(all.peg.bar.layer)
  for instance = 0, count - 1 do
    local entry = entries[instance + 1]
    local handle = entry and entry.auraCharaHdl or 0
    local stamina, pool, pool_look
    if handle ~= 0 and layers.shown(L.portrait_layer, instance) then
      stamina = stamina_of(handle)
      pool, pool_look = pool_of(handle)
    end
    local slot = draw_row(all.pe, instance, 0, stamina, looks.pe, L.pe_atlas, L.fill_pe)
    draw_row(all.peg, instance, slot, pool, pool_look, L.atlas, pool_look and pool_look.fill_sprite)
    draw_ring(instance, handle, pool ~= nil)
  end
end

-- frame-calls: layer states from the kept answers, the pools and PE from the scripts' menu feeds: a Step sends a draw
-- command only when a share moved a step; without a feed (an old loader) it asks the pools of the shown aura entries
WrapAfter("VictoryRoadDeluxe.points_buff_bar", "Step", function()
  local ok, err = pcall(step)
  if not ok then
    BuffBar.failed = true
    log("step error", tostring(err))
  end
end)
