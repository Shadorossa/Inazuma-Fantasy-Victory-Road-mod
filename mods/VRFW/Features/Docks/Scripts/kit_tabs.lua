-- Kit picker tabs of the mods (docs/framework/kit-tabs.md): the declared VRFW.Menu.KitTab tabs, the kits the item build
-- resolved for each (VRFW.Menu.KitTabItems) and the picker list's filter by them.
KitTabs = KitTabs or {}

local D = VRFW.declarations
local PickerList = VRFW.picker_list
local u32 = VRFW.ids.unsigned

local info, warn = VRFW.logger("kit_tabs")

-- The tab type and the type of the kits the item build resolves for its tabs (build_picker_tabs.rs).
local TAB_TYPE, ITEMS_TYPE = "VRFW.Menu.KitTab", "VRFW.Menu.KitTabItems"

local TABS = nil       -- the tabs in bar order: { key, mod, order, icon, icon_off, set = { [kit item] = true }, count }
local BY_KEY = {}
local ACTIVE = nil     -- The picker's list is kept to this tab.

local function load()
  if TABS then return TABS end
  TABS = {}
  local schema, why = D.schema(TAB_TYPE)
  if not schema then
    warn(why .. ": the kit picker has no mod tabs")
    return TABS
  end
  local decls = D.load(schema, warn)
  if #decls == 0 then
    info("no mod declares a kit tab")
    return TABS
  end
  local items, modules_off = PickerList.tab_items(ITEMS_TYPE)
  for _, d in ipairs(decls) do
    local set, count = items[d.key] or {}, 0
    for _ in pairs(set) do count = count + 1 end
    if count == 0 and modules_off[d.key] then
      info(string.format("%s: tab %s: the module mods of %s are switched off: left out", d.where, d.key, d.mod))
    elseif count == 0 then
      warn(string.format("%s: tab %s: its mod and parts add no kit: left out", d.where, d.key))
    elseif BY_KEY[d.key] then
      warn(string.format("%s: tab %s is declared twice: left out", d.where, d.key))
    else
      local v = d.v
      local tab = { key = d.key, mod = d.mod, order = v.order or 0, icon = u32(D.id_of(v.icon)),
        icon_off = u32(D.id_of(v.icon_off or v.icon)), set = set, count = count }
      TABS[#TABS + 1] = tab
      BY_KEY[d.key] = tab
      info(string.format("tab %s: %d kit(s)", d.key, count))
    end
  end
  table.sort(TABS, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.key < b.key
  end)
  return TABS
end

--- CMND_VRFW_KIT_TABS() -> array of { key, mod, icon, icon_off, emblems } in bar order (`emblems` = the kit count).
function KitTabs.List()
  local out = {}
  for i, tab in ipairs(load()) do
    out[i] = { key = tab.key, mod = tab.mod, icon = tab.icon, icon_off = tab.icon_off, emblems = tab.count }
  end
  return out
end

--- CMND_VRFW_KIT_TAB_SELECT(key) -> the kit count of the tab; "" selects no tab (0).
function KitTabs.Select(key)
  load()
  ACTIVE = type(key) == "string" and BY_KEY[key] or nil
  if type(key) == "string" and key ~= "" and ACTIVE == nil then
    warn("select: no tab " .. key)
  end
  return ACTIVE and ACTIVE.count or 0
end

-- The kit item ids of the game (mod items included), read once: a list without them is not the kit picker's.
local KIT_ITEMS = nil
local function kit_items()
  if KIT_ITEMS then return KIT_ITEMS end
  KIT_ITEMS = {}
  for _, kit in ipairs(VRFW.kits.items()) do
    KIT_ITEMS[kit.item] = true
  end
  return KIT_ITEMS
end

-- The handle of the lead tile: the highest u32, which no inventory handle takes (the handles count up from 0).
local LEAD_HANDLE = 0xFFFFFFFF
local LEAD = false     -- The picker's list starts with the lead tile.

--- CMND_VRFW_KIT_LEAD_TILE(on) -> the lead tile's handle while on, 0 when off.
function KitTabs.LeadTile(on)
  LEAD = on == true
  return LEAD and LEAD_HANDLE or 0
end

-- The rebuilt list keeps the rows of the active tab's kits, in the built order (VRFW.picker_list).
local function keep_tab(list)
  local tab = ACTIVE
  if tab == nil then return end
  local kept, rows = PickerList.keep(list, tab.set, kit_items())
  if kept == nil then
    if rows then info(string.format("filter: tab %s: %s: list left as built", tab.key, rows)) end
  elseif kept == false then
    warn(string.format("filter: tab %s: %s", tab.key, rows))
  else
    info(string.format("filter: tab %s (mod %s): %d of %d kit(s) kept", tab.key, tab.mod, kept, rows))
  end
end

-- The rebuilt list starts with the lead tile while a picker asks for it (VRFW.picker_list.lead).
local function lead_tile(list)
  if not LEAD then return end
  local count, why = PickerList.lead(list, LEAD_HANDLE, kit_items())
  if count == false then
    warn("lead tile: " .. tostring(why))
  elseif count ~= nil then
    info(string.format("lead tile: first of %d tile(s)", count))
  end
end

local function on_built(ev)
  keep_tab(ev.args[1])
  lead_tile(ev.args[1])
  return nil
end

VRFW.on("hook:VRFW.EquipPickerListBuilt:post", on_built)

-- The tabs and their kit sets are read once, when the script loads, so the picker's commands answer from them.
local loaded, why = pcall(load)
if not loaded then
  TABS = nil
  warn("tabs not read at load (" .. tostring(why) .. "): read again at the first use")
end
