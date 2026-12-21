-- Victory Road Deluxe points HUD, aura buff row (soccer_team_buff_icon_list_menu): under the round player icon of each
-- aura entry, bars in the points HUD look, stacked: the PE bar while his miximax runs, then the PEG bar while his PEG
-- pool runs (the SP look for a totem). Each bar has on its left the icon of the resource it spends (PE, PEG or SP: the
-- points HUD's own resource sprites, the look the pool's data answers); icon and bar together are as wide as the face
-- plate, flush with its left edge. While an entry's PE, PEG or SP bar shows, its aura ring (the retail recast gauge with
-- the aura type icon on the icon's corner; a miximax's shows the Hiper mark) is hidden: the bar stands for the running
-- aura. The entries' players are the
-- menu's own aura list (the retail table UpdateAuraBuffCharaIcon fills, found through its upvalues). Icon instance i
-- carries bar and resource icon instance i (index attach rows of the icon object, as retail carries the aura ring) on
-- the joint _atc_points_bar01 at the bottom-left corner of the icon's face plate (Features/MatchResources/Menus/buff_bar.toml):
-- each part is sized and set on that joint in its pixels (y up), a gap under the plate, one stack slot under another.
-- A part's sprite, size and place are sent only when they change, and once more when the game sets its layer up or opens
-- it again (OnSetupLayer / OnOpenLayer). A mode change entry gets the change mode bar instead of its ring (owner
-- 2026-12-09, «Mitades fijas»): two halves side by side in its next stack slot, each as wide as half the plate, each
-- filling on its own: the blue left half is the wait before his change can run again (full = ready; the Mix swap's
-- wait from the `VRFW.xslot.change_wait` feed, full when he has none), the red right half the changed form's time left
-- as the game hands it to its own ring (UpdateAuraActiveTimeGauge: time left over the form's time, which holds full
-- for a form that does not drain, such as the Mix swap's permanent change). The parts live and die with their icon:
-- the game closing or hiding an icon hides its parts in the same call (OnCloseLayer through FollowCarrier,
-- SET_LAYER_VISIBLE), and a Step opens and draws them only while the game has the icon open (its open and close
-- callbacks: drawn from the icon's open answer alone, the parts were opened and drawn again after the match HUD's hide
-- for a cut-in, owner 2026-12-15) and shown, so a bar never stays on screen without its icon. Data: buff_bar.toml and the points HUD's looks.
@UPV@
--@lib vrfw_block_helpers.lua#WrapAfter,FollowCarrier

-- The drawing state of one layer (one instance per aura entry): what each instance was last sent.
local function new_part(layer)
  return { layer = layer, ready = {}, shown = {}, sprite = {}, rate = {}, slot = {}, loaded_at = {}, loaded = {} }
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
  time_left = {},    -- [aura handle] = the share the game last gave his ring (UpdateAuraActiveTimeGauge)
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
    half_width = (L.face_width - L.change_gap) / 2,
    half_scale_x = (L.face_width - L.change_gap) / 2 / frame.width,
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

-- The pools' and the PE's menu feeds (VRFW.menu_feed, docs/framework/menu-event.md «Menu feeds»): the scripts send the
-- shares that run when they move, so a Step asks nobody. Taken at the first Step; no feed: no pool or PE bar.
local FEED_POOLS, FEED_STAMINA = "VictoryRoadDeluxe.points_pools", "VictoryRoadDeluxe.points_stamina"
-- The Mix swap's waits (crates/vrfw/gameplay/matches/src/events/extra_slot/plates/swap.rs WAIT_FEED): handle, share.
local FEED_WAIT = "VRFW.xslot.change_wait"
local fed = { pools = {}, stamina = {} } -- { pools = { [handle] = { share, totem } }, stamina = { [handle] = share } }
local waits = {}                     -- [handle] = the share of the wait done (1 = ready), from FEED_WAIT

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

local function heard_waits(...)
  local list, heard = { ... }, {}
  for i = 1, #list - 1, 2 do heard[list[i]] = list[i + 1] end
  waits = heard
end

local function listen()
  if BuffBar.listened then return end
  BuffBar.listened = true
  local events, tag = VRFW.menu_event, "VictoryRoadDeluxe.points_buff_bar"
  local pools = events.listen(FEED_POOLS, tag .. ".pools", heard_pools)
  if not (events.listen(FEED_STAMINA, tag .. ".stamina", heard_stamina) and pools) then
    log("no menu feed reaches this menu: no pool or PE bar")
  end
  if not events.listen(FEED_WAIT, tag .. ".waits", heard_waits) then
    log("no change wait feed: the change mode bar's blue half shows full")
  end
end

-- The PEG (or SP) pool's share and its resource look while it runs on the player, from the pools' feed, or nil: the
-- pool says whether it is a totem's.
local function pool_of(handle)
  local v = fed.pools[handle]
  if v == nil then return nil end
  return v.share, v.totem and BuffBar.looks.sp or BuffBar.looks.peg
end

-- The PE share while his miximax runs, from the PE feed, or nil.
local function stamina_of(handle)
  return fed.stamina[handle]
end

-- The layer states come from the kept layer answers (VRFW.host.layers: asked once, again only after a layer command,
-- a layer callback or a menu change), not from IS_OPEN_LAYER / IS_LOADING_LAYER / GET_CREATE_LAYER_NUM /
-- IS_LAYER_VISIBLE every Step (owner rule 2026-11-29: no menu call loops).
local layers = nil                   -- VRFW.host.layers, taken at the first Step (the graft loads before the host)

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

-- Opens instance `instance` of a layer once; true once it is loaded. Each aura entry's instance is opened on its own:
-- CMND_OPEN_LAYER without an instance opens only the first, so before 2026-12-10 only the first face got its bars
-- (owner: two players with a summon, one PEG bar). A loaded instance is not asked again until a layer may have opened,
-- closed or loaded (VRFW.host.layers.open_version): a show or hide does not count, and the game's Step hides its
-- special tactics and technical combo tiles every frame, so keyed by VRFW.host.layers.version this asked
-- CMND_IS_LOADING_LAYER for every part of every entry on every frame (~1,200 a second, owner log 2026-12-11).
local function layer_open(part, instance)
  if not layers.open(part.layer, instance) then
    forget_drawn(part, instance)
    part.loaded_at[instance] = nil
    menu(VRFW.commands.OPEN_LAYER, part.layer, instance)
    return false
  end
  local version = layers.open_version()
  if version ~= nil and part.loaded_at[instance] == version then
    return true
  end
  if menu(VRFW.commands.IS_LOADING_LAYER, part.layer, instance) == true then
    return false
  end
  part.loaded_at[instance] = version
  return true
end

local function hide_meshes(part, instance, meshes)
  for _, mesh in ipairs(meshes) do
    menu(VRFW.commands.SET_MESH_VISIBLE, part.layer, mesh, false, instance)
  end
end

-- A bar instance set up: rates bound, the retail text and empty meshes hidden, the bar's size (`scale_x`: the full
-- bar's when nil).
local function setup_bar(part, instance, scale_x)
  local L, size = BuffBar.L, sizes()
  menu(VRFW.commands.GROUP_RESET, part.layer, L.rate_bar, 0, instance)
  menu(VRFW.commands.GROUP_RESET, part.layer, L.rate_trail, 0, instance)
  hide_meshes(part, instance, L.hidden_meshes)
  menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, part.layer, scale_x or size.bar_scale_x, size.bar_scale_y, 1, instance)
  part.ready[instance] = true
end

-- A resource icon instance set up: only the gauge's frame mesh stays, which shows the icon sprite.
local function setup_icon(part, instance)
  local L = BuffBar.L
  hide_meshes(part, instance, L.hidden_meshes)
  hide_meshes(part, instance, L.resource_hidden_meshes)
  part.ready[instance] = true
end

-- Shows or hides instance `instance` of `part` when its kept state differs. A forgotten state (nil, after the game set
-- the layer up or opened it again) is unknown, not hidden: the reopened instance keeps what it showed before, so a
-- hide is sent too. Counting nil as hidden left a bar of the entry's previous player on screen when the game's list
-- moved its entries along after a cut-in (owner 2026-12-15: a PEG bar over a miximax player's PE bar).
local function set_visible(part, instance, on)
  if part.shown[instance] ~= on then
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

-- Sets a bar on the joint (joint pixels, y up): the frame's left edge `at` right of the plate's left edge (the icon
-- column's end when nil) at horizontal scale `scale_x` (the full bar's when nil), the top of its visible rows on its
-- slot's top. Moved only when its slot changes.
local function place_bar(part, instance, slot, at, scale_x)
  if part.slot[instance] == slot then
    return
  end
  part.slot[instance] = slot
  local frame, size = BuffBar.frame, sizes()
  local left = frame.centre_x - frame.width / 2
  local top = frame.visible_centre_y + frame.visible_height / 2
  local x = (at or size.bar_x) - left * (scale_x or size.bar_scale_x)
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
    menu(VRFW.commands.SET_SPRITE, part.layer, look.icon_atlas, look.icon_sprite, L.slot_frame, 0, instance)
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

-- Draws the change mode bar of a mode change entry in stack slot `slot`, or hides it when `wait` is nil: the blue half
-- `wait` (the share of the wait done) on the left, the red half `time` (the share of the form's time left) on the
-- right; answers the next free slot.
local function draw_change(row, instance, slot, wait, time)
  if wait == nil then
    set_visible(row.bar, instance, false)
    set_visible(row.time, instance, false)
    return slot
  end
  local L, size = BuffBar.L, sizes()
  for _, part in ipairs({ row.bar, row.time }) do
    if not part.ready[instance] then
      setup_bar(part, instance, size.half_scale_x)
    end
  end
  draw_fill(row.bar, instance, wait, L.atlas, L.fill_change_wait)
  draw_fill(row.time, instance, time, L.atlas, L.fill_change_time)
  place_bar(row.bar, instance, slot, 0, size.half_scale_x)
  place_bar(row.time, instance, slot, size.half_width + L.change_gap, size.half_scale_x)
  set_visible(row.bar, instance, true)
  set_visible(row.time, instance, true)
  return slot + 1
end

-- The entry's aura ring hidden while `hide` (its PE, PEG or SP bar or its change mode bar shows: a miximax rides the
-- hyper slot, so its ring showed the retail Hiper mark next to its PE bar, owner 2026-12-15). The retail update shows
-- the ring again whenever it sets the entry up (a new aura, the menu's layers set up again), so a wanted hide is
-- checked against the layer; a ring this graft hid comes back when that bar goes and the same aura still runs.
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

-- The rows' layers and the looks' sprite and atlas ids, made at the first Step.
local function rows()
  if BuffBar.rows == nil then
    local L = BuffBar.L
    for _, look in pairs(BuffBar.looks) do
      look.icon_sprite = VRFW.crc32(look.tag)
      look.icon_atlas = VRFW.crc32(look.tag_atlas)
      look.fill_sprite = look.fill and VRFW.crc32(look.fill) or nil
    end
    BuffBar.rows = {
      pe = { bar = new_part(L.pe_layer), icon = new_part(L.pe_resource_layer) },
      peg = { bar = new_part(L.layer), icon = new_part(L.resource_layer) },
      -- the change mode bar: `bar` the blue half, `time` the red half
      change = { bar = new_part(L.change_wait_layer), time = new_part(L.change_time_layer) },
    }
  end
  return BuffBar.rows
end

-- True once instance `instance` of every row's layers is loaded. A row's other layers (its icon, the change bar's red
-- half) open and close with its bar (one layer group, the same flags), so only the bars are asked each Step; another
-- layer is asked again only after its bar was found not ready.
local function rows_open(all, instance)
  local open = true
  for _, row in pairs(all) do
    local bar_open = layer_open(row.bar, instance)
    open = open and bar_open
    for key, part in pairs(row) do
      if key ~= "bar" then
        if not bar_open then
          part.loaded[instance] = false
        end
        if not part.loaded[instance] then
          part.loaded[instance] = layer_open(part, instance)
          open = open and part.loaded[instance]
        end
      end
    end
  end
  return open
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

-- The icon that carries instance `instance` (every instance when `instance` is not a number) is closed or hidden: its
-- bars and resource icons go with it in the same call, and the next Step shows them only once the icon is open and
-- shown again.
local function carrier_gone(instance)
  if BuffBar.rows == nil then
    return
  end
  for _, row in pairs(BuffBar.rows) do
    for _, part in pairs(row) do
      if type(instance) == "number" then
        set_visible(part, instance, false)
      else
        for shown_instance in pairs(part.shown) do
          set_visible(part, shown_instance, false)
        end
      end
    end
  end
end

-- The game hands each running aura's ring its share (time left over the form's time) through
-- UpdateAuraActiveTimeGauge(handle, share): kept for the change mode bar's red half, nothing sent here.
local function keep_time_left(handle, share)
  if type(handle) == "number" and type(share) == "number" then
    BuffBar.time_left[handle] = math.max(0, math.min(share, 1))
  end
end

local function listen_layers()
  if BuffBar.layers_listened then return end
  BuffBar.layers_listened = true
  local ok_time, why_time = VRFW.host.wrap_once("UpdateAuraActiveTimeGauge", "VictoryRoadDeluxe.points_buff_bar", function(previous, handle, share, ...)
    keep_time_left(handle, share)
    return previous(handle, share, ...)
  end)
  if not ok_time then
    log("no UpdateAuraActiveTimeGauge wrap (" .. tostring(why_time) .. "): the change mode bar's red half shows full")
  end
  for _, point in ipairs({ "OnSetupLayer", "OnOpenLayer" }) do
    local ok, why = VRFW.host.wrap_once(point, "VictoryRoadDeluxe.points_buff_bar", function(previous, layer, instance, ...)
      relayer(layer, instance)
      return previous(layer, instance, ...)
    end, { create = true })
    if not ok then
      log("no " .. point .. " wrap (" .. tostring(why) .. "): bars are not drawn again after the game sets their layers up")
    end
  end
  local portrait = unsigned(BuffBar.L.portrait_layer)
  BuffBar.carrier = FollowCarrier("VictoryRoadDeluxe.points_buff_bar", portrait, { on_down = carrier_gone })
  VRFW.host.hook_command(VRFW.commands.SET_LAYER_VISIBLE, function(nxt, id, layer, instance, on, ...)
    local r = table.pack(nxt(id, layer, instance, on, ...))
    if on ~= true and unsigned(layer) == portrait then
      carrier_gone(instance)
    end
    return table.unpack(r, 1, r.n)
  end, "VictoryRoadDeluxe.points_buff_bar", { menu = true })
end

-- Draws the bars of aura entry `entry` on instance `instance` of the rows' layers.
local function step_entry(all, entry, instance)
  local L, looks = BuffBar.L, BuffBar.looks
  local handle = entry and entry.auraCharaHdl or 0
  local stamina, pool, pool_look, wait, time
  if handle ~= 0 and layers.open(L.portrait_layer, instance) and layers.shown(L.portrait_layer, instance) then
    stamina = stamina_of(handle)
    pool, pool_look = pool_of(handle)
    if entry.auraAttr == L.mode_change_attr then
      wait, time = waits[handle] or 1, BuffBar.time_left[handle] or 1
    end
  end
  local slot = draw_row(all.pe, instance, 0, stamina, looks.pe, L.pe_atlas, L.fill_pe)
  slot = draw_row(all.peg, instance, slot, pool, pool_look, L.atlas, pool_look and pool_look.fill_sprite)
  draw_change(all.change, instance, slot, wait, time)
  draw_ring(instance, handle, stamina ~= nil or pool ~= nil or wait ~= nil)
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
  local all = rows()
  -- one instance of every part per aura entry of the game's list (its icon instance carries it), opened and drawn only
  -- while the game has that icon open: a part the match HUD's hide closed stays closed until the icon opens again
  for instance = 0, #entries - 1 do
    if BuffBar.carrier.up(instance) and rows_open(all, instance) then
      step_entry(all, entries[instance + 1], instance)
    end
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
