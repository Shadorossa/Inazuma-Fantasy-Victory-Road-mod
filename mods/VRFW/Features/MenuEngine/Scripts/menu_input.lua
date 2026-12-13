-- vrfw: order = 530
-- Menu diagnostics: menu object states, the menu controller's event lists and a list row's decide.

MenuInput = MenuInput or {}

local Memory = VRFW.memory

local rd = Memory.read

-- the layout of the menu controller's records, from the game profile (mods/VRFW/game/<build>/structs.toml)
local LAYOUT = nil
local LAYOUT_NAMES = {
  link = "MenuInputLink", link_next = "MenuInputLink.Next",
  layers = "MenuObject.Layers", layer_head = "MenuObject.LayerHead", layer_nodes = "MenuObject.LayerNodes",
  layer_count = "MenuObject.LayerCount", load_group = "MenuObject.LoadGroup", state = "MenuObject.State",
  build_only = "MenuObject.BuildOnly", open_held = "MenuObject.OpenHeld", open_phase = "MenuObject.OpenPhase",
  layer = "MenuLayer", layer_name = "MenuLayer.Name", layer_opening = "MenuLayer.Opening",
  layer_object = "MenuLayer.Object", layer_instance = "MenuLayer.Instance", layer_animation = "MenuLayer.Animation",
  layer_queued = "MenuLayer.AnimationQueued", layer_suspended = "MenuLayer.Suspended", layer_building = "MenuLayer.Building",
  node = "MenuLayerNode", node_next = "MenuLayerNode.Next",
  ev_pool = "MenuController.EventPool", ev_head = "MenuController.EventHead", ev_links = "MenuController.EventLinks",
  ev_end = "MenuController.EventEnd", df_pool = "MenuController.DeferredPool", df_head = "MenuController.DeferredHead",
  df_links = "MenuController.DeferredLinks", df_end = "MenuController.DeferredEnd", busy = "MenuController.BusyCount",
  decide_slot = "MenuObjectVtable.DecideFocus",
  event = "MenuEvent", event_menu = "MenuEvent.Menu", event_arg = "MenuEvent.Arg", event_id = "MenuEvent.Event",
}

local function layout()
  if LAYOUT == nil then
    LAYOUT = VRFW.game.fields(LAYOUT_NAMES)
  end
  return LAYOUT
end

-- calls `visit(record)` for each layer record of menu object `menu`, in the menu's layer order; false when unreadable
local function each_layer(menu, L, visit)
  local base, head = rd("ptr", menu + L.layers), rd("u16", menu + L.layer_head)
  local nodes, count = rd("u32", menu + L.layer_nodes), rd("u16", menu + L.layer_count)
  if base == nil or head == nil or nodes == nil or count == nil then
    return false
  end
  local idx, guard = head, 0
  while idx < count and guard < count do
    guard = guard + 1
    visit(base + idx * L.layer)
    local nx = rd("u16", base + nodes + idx * L.node + L.node_next)
    if nx == nil then break end
    idx = nx
  end
  return true
end

-- the layers of menu object `menu` whose open animation still runs (MenuLayer.Opening), as hex names
local function opening_layers(menu, L)
  local names = {}
  local ok = each_layer(menu, L, function(record)
    if (rd("u8", record + L.layer_opening) or 0) ~= 0 then
      names[#names + 1] = string.format("%08X", rd("u32", record + L.layer_name) or 0)
    end
  end)
  if not ok then return "unread" end
  return #names > 0 and table.concat(names, " ") or "none"
end

-- the live layer instances of menu object `menu` with the fields that gate its close (State 4):
-- "<name>:<instance> anim A/Q suspend S building B opening O" per instance; an idle one (anim -1/0, nothing set) gets the close
local function close_holders(menu, L)
  local rows = {}
  local ok = each_layer(menu, L, function(record)
    local object = rd("ptr", record + L.layer_object) or 0
    if object ~= 0 then
      rows[#rows + 1] = string.format("%08X:%d anim %d/%d suspend %X building %d opening %d",
        rd("u32", record + L.layer_name) or 0, rd("u32", record + L.layer_instance) or 0,
        rd("i8", record + L.layer_animation) or 0,
        rd("u8", record + L.layer_queued) or 0, rd("u32", record + L.layer_suspended) or 0,
        rd("u8", record + L.layer_building) or 0, rd("u8", record + L.layer_opening) or 0)
    end
  end)
  if not ok then return "unread" end
  return #rows > 0 and table.concat(rows, ", ") or "none"
end

-- one event list of the menu controller: "<count> [<event>/<arg> ...]" for the records of menu `crc` (all records counted)
local function event_list(ctrl, L, pool_at, head_at, links_at, end_at, crc)
  local pool, off = rd("ptr", ctrl + pool_at), rd("u32", ctrl + links_at)
  local idx, last = rd("u16", ctrl + head_at), rd("u16", ctrl + end_at)
  if pool == nil or off == nil or idx == nil or last == nil then
    return "unread"
  end
  local count, mine, guard = 0, {}, 0
  while idx < last and guard < last do
    guard = guard + 1
    count = count + 1
    local e = pool + idx * L.event
    if (rd("u32", e + L.event_menu) or 0) == crc then
      mine[#mine + 1] = string.format("%08X/%s", rd("u32", e + L.event_id) or 0, tostring(rd("u32", e + L.event_arg)))
    end
    local nx = rd("u16", pool + off + idx * L.link + L.link_next)
    if nx == nil then break end
    idx = nx
  end
  return string.format("%d [%s]", count, table.concat(mine, " "))
end

-- CMND_VRFW_MENU_EVENTS(menu crc32) -> "queue N [event/arg ...] deferred M [...] busy B": the menu controller's event
-- lists (a close without animation waits in the queue until the controller runs it) with the records of that menu
function MenuInput.Events(crc)
  crc = tonumber(crc)
  local ok, ctrl = pcall(VRFW.game.menu_controller)
  if crc == nil or not ok or type(ctrl) ~= "number" or ctrl == 0 then
    return "no menu controller"
  end
  local L = layout()
  if L == nil then
    return "no menu controller layout in the game profile"
  end
  crc = crc % 0x100000000
  return string.format("queue %s deferred %s busy %s",
    event_list(ctrl, L, L.ev_pool, L.ev_head, L.ev_links, L.ev_end, crc),
    event_list(ctrl, L, L.df_pool, L.df_head, L.df_links, L.df_end, crc), tostring(rd("u32", ctrl + L.busy)))
end

-- CMND_VRFW_MENU_DECIDE(menu crc32, layer crc32, row) -> true, or false and why: the game's own decide of a list row
-- (the menu object's DecideFocus slot, as the engine's Accept): the script's OnDecideFocus(layer, row) starts in the
-- menu's callback coroutine, which the game resumes every frame (docs/framework/modes-hub.md §56)
function MenuInput.Decide(menu_crc, layer, row)
  menu_crc, layer, row = tonumber(menu_crc), tonumber(layer), tonumber(row)
  if menu_crc == nil or layer == nil or row == nil then
    return false, "menu, layer and row expected"
  end
  local okf, menu = pcall(VRFW.call, "MenuFind", menu_crc % 0x100000000)
  if not okf or type(menu) ~= "number" or menu == 0 then
    return false, "the menu is not open"
  end
  local L = layout()
  if L == nil or L.decide_slot == nil then
    return false, "no menu object layout in the game profile"
  end
  local name = VRFW.memory.buffer("menu_decide_layer", 4)
  if name == nil or VRFW.memory.write("u32", name, layer % 0x100000000) ~= true then
    return false, "the layer name was not written"
  end
  local ok, why = pcall(VRFW.call_vslot, menu, math.floor(L.decide_slot / 8), "ptr, i32", name, math.floor(row))
  if not ok then
    return false, tostring(why)
  end
  return true
end

-- CMND_VRFW_MENU_OBJECT_STATE(menu crc32) -> "state S build_only B open_held H open_phase P load_group G opening <layers>
-- layers <instances>", or "gone" when no menu of that name is open: where the menu's update (0x532920) stands, what holds
-- its open (State 2) back and which layer instances hold its close (State 4) (docs/framework/diagnostics.md «Match load trail»)
function MenuInput.ObjectState(crc)
  crc = tonumber(crc)
  if crc == nil then
    return "no menu named"
  end
  local okf, menu = pcall(VRFW.call, "MenuFind", crc % 0x100000000)
  if not okf or type(menu) ~= "number" or menu == 0 then
    return "gone"
  end
  local L = layout()
  if L == nil then
    return "no menu object layout in the game profile"
  end
  return string.format("state %s build_only %s open_held %s open_phase %s load_group %08X opening %s layers %s",
    tostring(rd("u8", menu + L.state)), tostring(rd("u8", menu + L.build_only)), tostring(rd("u8", menu + L.open_held)),
    tostring(rd("i32", menu + L.open_phase)), rd("u32", menu + L.load_group) or 0, opening_layers(menu, L),
    close_holders(menu, L))
end

-- TEMP (careerteam, 2026-12-06): CMND_VRFW_TRACE_SUB_WINDOW() -> the sub_window object's state and the gates of its
-- Step (MenuSubWindow in structs.toml): "params_pending P resources R script S script+8 S8 | <ObjectState>", or
-- "gone". Read by the team page's sub window trace (Docks/Patches/all/139_sub_window_trace.lua).
local SUB_WINDOW = 968210065   -- sub_window
local SUB_LAYOUT = nil
function MenuInput.SubWindowTrace()
  local okf, menu = pcall(VRFW.call, "MenuFind", SUB_WINDOW)
  if not okf or type(menu) ~= "number" or menu == 0 then
    return "gone"
  end
  SUB_LAYOUT = SUB_LAYOUT or VRFW.game.fields({ pending = "MenuSubWindow.ParamsPending",
    resources = "MenuObject.Resources", script = "MenuObject.Script" })
  if SUB_LAYOUT == nil then
    return "no MenuSubWindow layout in the game profile"
  end
  local script = rd("ptr", menu + SUB_LAYOUT.script) or 0
  return string.format("params_pending %s resources %X script %X script+8 %X | %s",
    tostring(rd("u8", menu + SUB_LAYOUT.pending)), rd("ptr", menu + SUB_LAYOUT.resources) or 0, script,
    script ~= 0 and (rd("ptr", script + 8) or 0) or 0, MenuInput.ObjectState(SUB_WINDOW))
end
