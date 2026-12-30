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
-- layers <instances>", or "gone" when no menu of that name is open: where the menu's update (0x532F20) stands, what holds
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

-- The records CMND_VRFW_MENU_POINTER_STATE reads besides LAYOUT_NAMES.
local POINTER_NAMES = {
  top_priority = "MenuController.InputPriority", pointer_layer = "MenuController.PointerLayer",
  mouse = "MenuObject.MouseInput", keys = "MenuObject.KeyInput", input_on = "MenuObject.InputOn",
  settling = "MenuObject.Settling", priority = "MenuObject.InputPriority", focus_layers = "MenuObject.FocusLayers",
  focus_count = "MenuObject.FocusCount", resources = "MenuObject.Resources", script = "MenuObject.Script",
  focus = "MenuFocusLayer", focus_name = "MenuFocusLayer.Name", focus_on = "MenuFocusLayer.On",
  focus_set = "MenuFocusLayer.Set",
  group_rows = "MenuResources.GroupRows", group = "MenuScript.Group", first_row = "MenuLayerGroup.FirstRow",
  row_count = "MenuLayerGroup.RowCount", row = "MenuLayerGroupRow", row_name = "MenuLayerGroupRow.Name",
  row_wait = "MenuLayerGroupRow.MouseWait",
  close_queued = "MenuLayer.CloseQueued", select = "MenuLayer.SelectAnimation", select_queued = "MenuLayer.SelectQueued",
  touch_box = "MenuLayer.TouchBox", touch_count = "MenuLayer.TouchCount", touch_on = "MenuLayer.TouchOn",
  list_layer = "MenuLayer.ListLayer", hover_focus = "MenuLayer.HoverFocus", hide_mask = "MenuLayer.HideMask",
}
local POINTER_LAYOUT = nil
local OPEN = 1   -- MenuLayer.Animation of an open layer that plays neither its opening nor its closing

-- the names of the layers of `menu` whose animation the game waits for before it takes the mouse: the open layer
-- group's rows with MouseWait (`waits`) and the focus layers that are on (`focus`)
local function mouse_layers(menu, P)
  local waits, focus = {}, {}
  local rows = rd("ptr", (rd("ptr", menu + P.resources) or 0) + P.group_rows) or 0
  local group = rd("ptr", (rd("ptr", menu + P.script) or 0) + P.group) or 0
  if rows ~= 0 and group ~= 0 then
    local first = rd("u16", group + P.first_row) or 0
    for i = first, first + (rd("u16", group + P.row_count) or 0) - 1 do
      local row = rows + i * P.row
      if (rd("u8", row + P.row_wait) or 0) ~= 0 then
        waits[rd("u32", row + P.row_name) or 0] = true
      end
    end
  end
  local list = rd("ptr", menu + P.focus_layers) or 0
  if list ~= 0 then
    for i = 0, (rd("u16", menu + P.focus_count) or 0) - 1 do
      local entry = list + i * P.focus
      if (rd("u8", entry + P.focus_on) or 0) ~= 0 and (rd("u8", entry + P.focus_set) or 0) ~= 0 then
        focus[rd("u32", entry + P.focus_name) or 0] = true
      end
    end
  end
  return waits, focus
end

-- CMND_VRFW_MENU_POINTER_STATE(menu crc32) -> one line, or "gone": the menu's input gate (0x533CC0), the layer
-- instances that keep the mouse off ("group" / "focus <name>:<instance> anim A/Q/C hide M"), the layer that took the pointer last
-- in any menu, and this menu's layers with a touch box under it (docs/framework/diagnostics.md «Menu pointer state»).
function MenuInput.PointerState(crc)
  crc = tonumber(crc)
  if crc == nil then
    return "no menu named"
  end
  local okf, menu = pcall(VRFW.call, "MenuFind", crc % 0x100000000)
  if not okf or type(menu) ~= "number" or menu == 0 then
    return "gone"
  end
  local okc, ctrl = pcall(VRFW.game.menu_controller)
  if not okc or type(ctrl) ~= "number" or ctrl == 0 then
    return "no menu controller"
  end
  local L, missing = layout(), nil
  if POINTER_LAYOUT == nil then
    POINTER_LAYOUT, missing = VRFW.game.fields(POINTER_NAMES)
  end
  local P = POINTER_LAYOUT
  if L == nil or P == nil then
    return "no layout in the game profile: " .. tostring(missing)
  end
  local waits, focus = mouse_layers(menu, P)
  local holds, under = {}, {}
  local ok = each_layer(menu, L, function(record)
    local name, instance = rd("u32", record + L.layer_name) or 0, rd("u32", record + L.layer_instance) or 0
    local anim, queued = rd("i8", record + L.layer_animation) or -1, rd("u8", record + L.layer_queued) or 0
    if anim ~= -1 or queued ~= 0 then
      local close = rd("u8", record + P.close_queued) or 0
      local by_group = waits[name] and instance == 0 and anim ~= OPEN
      local by_focus = focus[name] and (anim ~= OPEN or queued ~= 0 or close ~= 0)
      if by_group or by_focus then
        holds[#holds + 1] = string.format("%s %08X:%d anim %d/%d/%d hide %X", by_group and "group" or "focus", name, instance,
          anim, queued, close, rd("u32", record + P.hide_mask) or 0)
      end
    end
    if (rd("u32", record + P.touch_count) or 0) > 0 and (rd("i32", record + P.touch_box) or -1) ~= -1 then
      under[#under + 1] = string.format("%08X:%d box %d on %d select %d/%d list %08X hover %d", name, instance,
        rd("i32", record + P.touch_box) or -1, rd("u8", record + P.touch_on) or 0, rd("i8", record + P.select) or 0,
        rd("u8", record + P.select_queued) or 0, rd("u32", record + P.list_layer) or 0,
        rd("u8", record + P.hover_focus) or 0)
    end
  end)
  if not ok then return "unread" end
  return string.format("mouse %s keys %s input %s settling %s priority %s of %s; mouse held by: %s; pointer last on %08X; "
    .. "under the pointer here: %s", tostring(rd("u8", menu + P.mouse)), tostring(rd("u8", menu + P.keys)),
    tostring(rd("u8", menu + P.input_on)), tostring(rd("u8", menu + P.settling)), tostring(rd("u16", menu + P.priority)),
    tostring(rd("u16", ctrl + P.top_priority)), #holds > 0 and table.concat(holds, ", ") or "none",
    rd("u32", ctrl + P.pointer_layer) or 0, #under > 0 and table.concat(under, ", ") or "none")
end

-- The records CMND_VRFW_MENU_LOAD_STATE reads besides LAYOUT_NAMES.
local LOAD_NAMES = {
  entries = "ResourceList.Entries", head = "ResourceList.Head", free = "ResourceList.Free",
  nodes = "ResourceList.Nodes", capacity = "ResourceList.Capacity",
  pair = "MenuResourcePair", pair_resource = "MenuResourcePair.Resource", pair_menu = "MenuResourcePair.Menu",
  queued = "TextureLoadEntry", queued_texture = "TextureLoadEntry.Texture",
  res_name = "GameResource.Name", res_request = "GameResource.Request", res_finished = "GameResource.Finished",
  res_ready = "GameResourceVtable.Ready",
  request = "FileRequest", request_path = "FileRequest.Path", request_state = "FileRequest.State",
  components = "LayerObject.Components", model_link = "LayerObject.ModelLink",
  comp_name = "MenuComponent.Name", comp_next = "MenuComponent.Next",
  mc_next = "ModelComponent.Next", mc_enabled = "ModelComponent.Enabled", mc_build = "ModelComponent.BuildStep",
  mc_link = "ModelComponent.ObjectLink", mc_model = "ModelComponent.Model", mc_list = "ModelComponentVtable.List",
  ml_head = "ModelComponentList.Head", ml_phases = "ModelComponentList.Phases",
  ml_build = "ModelComponentList.BuildPhases", ml_skipped = "ModelComponentList.Skipped",
  pack = "Model.Pack", skeleton = "Model.Skeleton", meshes = "Model.Meshes", textures = "Model.Textures",
  bones = "Model.Bones", texture_count = "Model.TextureCount", mesh_count = "Model.MeshCount",
  meshes_pending = "Model.MeshesPending", pack_pending = "Model.PackPending",
  layer_mask = "MenuLayer.HideMask",
  motion_lists = "AnimationLists.Lists", motions = "AnimationLists.Motion", material_motions = "AnimationLists.Material",
  pattern_motions = "AnimationLists.TexturePattern", visibility_motions = "AnimationLists.Visibility",
  reference_motions = "AnimationLists.Reference",
}
local LOAD_LAYOUT = nil
-- the engine's registries, {shown name, profile global}
local REGISTRIES = {{"pack", "Resource.PackList"}, {"texture", "Resource.TextureList"},
  {"skeleton", "Resource.SkeletonList"}, {"mesh", "Resource.MeshList"}, {"anime", "Resource.AnimeList"},
  {"ref anime", "Resource.RefAnimeList"}, {"object", "Resource.ObjectList"}, {"menu", "Menu.RegistryPool"},
  {"animated objects", "Animation.Objects"}, {"played animations", "Animation.Played"}}
-- the engine's motion lists, {shown name, LOAD_NAMES key}
local MOTION_LISTS = {{"motion lists", "motion_lists"}, {"motions", "motions"}, {"material motions", "material_motions"},
  {"texture pattern motions", "pattern_motions"}, {"visibility motions", "visibility_motions"},
  {"reference motions", "reference_motions"}}
local ANIMATION = VRFW.crc32("CMenuAnimation")
local REQUEST_GROUP = 0x80000000   -- GameResource.Request: a request group's id, not a request's
local PATH_BYTES = 0x80
local LIST_GUARD = 20000           -- components walked at most
local SHOWN = 4                    -- resources named per kind
local POINTER_BYTES = 8

-- the value of type `kind` at the profile global `name`, or nil
local function global_value(kind, name)
  local at = VRFW.game.symbol(name)
  return at and rd(kind, at) or nil
end

-- "free/capacity" of the fixed list at `list`
local function list_room(list, R)
  if list == nil or list == 0 then return "none" end
  return string.format("%s/%s", tostring(rd("u16", list + R.free)), tostring(rd("u16", list + R.capacity)))
end

-- calls `visit(entry)` for each used entry (of `size` bytes) of the fixed list at `list`
local function each_entry(list, size, L, R, visit)
  if list == nil or list == 0 then return end
  local base, nodes, capacity = rd("ptr", list + R.entries), rd("u32", list + R.nodes), rd("u16", list + R.capacity)
  local index = rd("u16", list + R.head)
  if base == nil or base == 0 or nodes == nil or capacity == nil then return end
  local guard = 0
  while index ~= nil and index < capacity and guard < capacity do
    guard = guard + 1
    visit(base + index * size)
    index = rd("u16", base + nodes + index * L.node + L.node_next)
  end
end

local function is_ready(resource, R)
  local ok, ready = pcall(VRFW.call_vslot, resource, R.res_ready / POINTER_BYTES, "-> bool")
  return ok and ready == true
end

-- "<crc>" of a resource with what it waits for: its file request's state and path, "in queue" (a texture waiting for
-- its load) or "never asked for" (no request and not in the queue)
local function resource_text(resource, R, queue)
  local name, request = rd("u32", resource + R.res_name) or 0, rd("u32", resource + R.res_request) or 0
  local wait = queue[resource] and "in queue" or "no request"
  if request >= REQUEST_GROUP then
    wait = string.format("request group %d", request - REQUEST_GROUP)
  elseif request ~= 0 then
    local array = global_value("ptr", "File.RequestArray")
    local at = array and array + (request - 1) * R.request
    local path = at and Memory.read_bytes(at + R.request_path, PATH_BYTES)
    wait = string.format("request %d state %s %s", request, tostring(at and rd("i8", at + R.request_state)),
      path and path:match("^[^\0]*") or "?")
  end
  return string.format("%08X %s", name, wait)
end

-- "ok" | "none" | the resource's text when it is not ready
local function part_text(resource, R, queue)
  if resource == nil or resource == 0 then return "none" end
  return is_ready(resource, R) and "ok" or resource_text(resource, R, queue)
end

-- the unfinished textures of `model` (0x513030: loading, or no end noted and not ready), the failed ones and the empty
-- slots (a texture the game let go of), then how many of them draw nothing
local function texture_text(model, R, queue)
  local list, count = rd("ptr", model + R.textures) or 0, rd("u8", model + R.texture_count) or 0
  if list == 0 then count = 0 end
  local waits, failed, empty = {}, 0, 0
  for i = 0, count - 1 do
    local texture = rd("ptr", list + i * POINTER_BYTES) or 0
    if texture == 0 then
      empty = empty + 1
    elseif not is_ready(texture, R) then
      if (rd("u32", texture + R.res_request) or 0) == 0 and (rd("u8", texture + R.res_finished) or 0) ~= 0 then
        failed = failed + 1
      else
        waits[#waits + 1] = resource_text(texture, R, queue)
      end
    end
  end
  return string.format("textures %d pending %d failed %d empty %d%s", count, #waits, failed, empty,
    #waits > 0 and " [" .. table.concat(waits, ", ", 1, math.min(#waits, SHOWN)) .. "]" or ""), #waits + failed + empty
end

-- the set of components the list updates and "listed N skipped S phases P build phases B" of it
local function component_list(component, R, seen)
  local ok, list = pcall(VRFW.call_vslot, component, R.mc_list / POINTER_BYTES, "-> ptr")
  if not ok or type(list) ~= "number" or list == 0 then return {}, "no update list" end
  if seen[list] == nil then
    local members, count = {}, 0
    local at = rd("ptr", list + R.ml_head) or 0
    while at ~= 0 and count < LIST_GUARD and not members[at] do
      members[at], count = true, count + 1
      at = rd("ptr", at + R.mc_next) or 0
    end
    seen[list] = {members, string.format("model list: %d components, skipped %s, phases %s, build phases %s", count,
      tostring(rd("u8", list + R.ml_skipped)), tostring(rd("u8", list + R.ml_phases)),
      tostring(rd("u8", list + R.ml_build)))}
  end
  return seen[list][1], seen[list][2]
end

-- what keeps one layer instance's setup (0x555900) back
local function layer_wait(object, R, queue, seen)
  if object == 0 then return "no object yet" end
  local component, guard = rd("ptr", object + R.components) or 0, 0
  while component ~= 0 and rd("u32", component + R.comp_name) ~= ANIMATION and guard < PATH_BYTES do
    component, guard = rd("ptr", component + R.comp_next) or 0, guard + 1
  end
  local animation = component ~= 0 and "" or "no CMenuAnimation, "
  local link = rd("ptr", object + R.model_link) or 0
  if link == 0 then return animation .. "no model component" end
  local owner = link - R.mc_link
  local model = owner + R.mc_model
  local members, list = component_list(owner, R, seen)
  local textures, undrawn = texture_text(model, R, queue)
  local meshes = rd("ptr", model + R.meshes) or 0
  local first = meshes ~= 0 and rd("ptr", meshes) or 0
  return string.format("%spack %s (pending %s), skeleton %s (bones %s), %s, meshes %s pending %X first %s, enabled %s "
    .. "build step %s updated %s", animation, part_text(rd("ptr", model + R.pack), R, queue),
    tostring(rd("u8", model + R.pack_pending)), part_text(rd("ptr", model + R.skeleton), R, queue),
    tostring(rd("u16", model + R.bones)), textures, tostring(rd("u8", model + R.mesh_count)),
    rd("u8", model + R.meshes_pending) or 0, part_text(first, R, queue), tostring(rd("u8", owner + R.mc_enabled)),
    tostring(rd("u8", owner + R.mc_build)), tostring(members[owner] == true)), list, undrawn
end

-- CMND_VRFW_MENU_LOAD_STATE(menu crc32) -> one line, or "gone": why the layers of an open menu object are not set up:
-- its update's fields, the condition that holds it, the resources its load group still loads, what each layer still
-- loading waits for (equal ones counted), the free/capacity of the engine's registries and lists, and the file
-- requests. Walks the game's lists: once per finding, never per frame (docs/framework/diagnostics.md «Menu load state»).
function MenuInput.LoadState(crc)
  crc = tonumber(crc)
  if crc == nil then
    return "no menu named"
  end
  local okf, menu = pcall(VRFW.call, "MenuFind", crc % 0x100000000)
  if not okf or type(menu) ~= "number" or menu == 0 then
    return "gone"
  end
  local L, missing = layout(), nil
  if LOAD_LAYOUT == nil then
    LOAD_LAYOUT, missing = VRFW.game.fields(LOAD_NAMES)
  end
  local R = LOAD_LAYOUT
  if L == nil or R == nil then
    return "no layout in the game profile: " .. tostring(missing)
  end
  -- the textures waiting for their load
  local queue = {}
  local queue_list = global_value("ptr", "Image.TextureLoadQueue")
  each_entry(queue_list, R.queued, L, R, function(entry)
    local texture = rd("ptr", entry + R.queued_texture) or 0
    if texture ~= 0 then
      queue[texture] = true
    end
  end)
  -- the menu's load group (0x58BB50)
  local group, total, loading = rd("u32", menu + L.load_group), 0, {}
  local pairs_list = global_value("ptr", "Menu.ResourcePairs")
  each_entry(pairs_list, R.pair, L, R, function(entry)
    local resource = rd("ptr", entry + R.pair_resource) or 0
    if resource ~= 0 and rd("u32", entry + R.pair_menu) == group then
      total = total + 1
      if (rd("u32", resource + R.res_request) or 0) ~= 0 then
        loading[#loading + 1] = resource_text(resource, R, queue)
      end
    end
  end)
  -- the layers still loading, the set up ones with a texture that draws nothing and the hide masks; equal ones counted
  local order, counts, seen, lists, stuck, undrawn = {}, {}, {}, {}, 0, 0
  local function count(text)
    if counts[text] == nil then
      order[#order + 1], counts[text] = text, 0
    end
    counts[text] = counts[text] + 1
  end
  each_layer(menu, L, function(record)
    local loading_layer = (rd("u8", record + L.layer_opening) or 0) ~= 0
    local wait, list, missing_art = layer_wait(rd("ptr", record + L.layer_object) or 0, R, queue, seen)
    local name, mask = rd("u32", record + L.layer_name) or 0, rd("u32", record + R.layer_mask) or 0
    if mask ~= 0 then
      count(string.format("%08X hide mask %X", name, mask))
    end
    if loading_layer or (missing_art or 0) > 0 then
      stuck = stuck + (loading_layer and 1 or 0)
      undrawn = undrawn + (loading_layer and 0 or 1)
      count(string.format("%08X %s", name, wait))
      if list ~= nil and not lists[list] then
        lists[list] = true
        lists[#lists + 1] = list
      end
    end
  end)
  for i, text in ipairs(order) do
    order[i] = counts[text] .. "x " .. text
  end
  local state = rd("u8", menu + L.state)
  local holds = "nothing read here"
  if #loading > 0 then
    holds = "its load group"
  elseif stuck > 0 then
    holds = "layers still loading"
  elseif rd("u8", menu + L.build_only) ~= 0 then
    holds = "build_only"
  elseif rd("u8", menu + L.open_held) ~= 0 then
    holds = "open_held"
  end
  local room = {}
  for i, r in ipairs(REGISTRIES) do
    room[i] = r[1] .. " " .. list_room(VRFW.game.symbol(r[2]), R)
  end
  local motion_lists = VRFW.game.symbol("Animation.Lists")
  for _, m in ipairs(MOTION_LISTS) do
    room[#room + 1] = m[1] .. " " .. list_room(motion_lists and motion_lists + R[m[2]], R)
  end
  room[#room + 1] = "menu resource pairs " .. list_room(pairs_list, R)
  room[#room + 1] = "texture queue " .. list_room(queue_list, R)
  return string.format("state %s build_only %s open_held %s open_phase %s, held by %s; load group %08X: %d of %d loading"
    .. "%s; layers loading %d, set up without some texture %d: %s; %s; free/capacity: %s; "
    .. "file requests %s of %s, open files %s of "
    .. "%s, file cache %s of %s bytes", tostring(state), tostring(rd("u8", menu + L.build_only)),
    tostring(rd("u8", menu + L.open_held)), tostring(rd("i32", menu + L.open_phase)), holds, group or 0, #loading, total,
    #loading > 0 and " [" .. table.concat(loading, ", ", 1, math.min(#loading, SHOWN)) .. "]" or "", stuck, undrawn,
    #order > 0 and table.concat(order, " | ") or "none", #lists > 0 and table.concat(lists, " | ") or "no model list",
    table.concat(room, ", "), tostring(global_value("u16", "File.RequestPending")),
    tostring(global_value("u16", "File.RequestCapacity")), tostring(global_value("u32", "File.OpenCount")),
    tostring(global_value("u16", "File.OpenLimit")), tostring(global_value("u32", "File.CacheUsed")),
    tostring(global_value("u32", "File.CacheLimit")))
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
