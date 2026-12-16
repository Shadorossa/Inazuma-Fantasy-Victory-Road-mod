-- vrfw: order = 191
-- Kit picker tabs (docs/framework/kit-tabs.md): the mods' declared VRFW.Menu.KitTab tabs and one tab per declared
-- series, the kits the item build resolved for each (VRFW.Menu.KitTabItems), the series name a tab gives its kits
-- (`series`, `series_name`) and the picker list's filter by them. The tabs are read by VRFW.picker_list.tabs (shared
-- with emblem_tabs.lua): this file keeps only the kit tabs' own set rule and the kit picker's lead tiles.
KitTabs = KitTabs or {}

local PickerList = VRFW.picker_list

local info, warn = VRFW.logger("kit_tabs")

-- The tabs: a kit tab lists the kits the item build resolved for it (a mod tab its mod's and parts' new kits, a series
-- tab the series' new kits).
local Tabs = PickerList.tabs({
  type_name = "VRFW.Menu.KitTab", items_type = "VRFW.Menu.KitTabItems", word = "kit", info = info, warn = warn,
  members = function(d, ctx)
    return ctx.items[d.key], "the kits the item build resolved"
  end,
})

--- CMND_VRFW_KIT_TABS() -> array of { key, mod, icon, icon_off, emblems } in bar order (`emblems` = the kit count).
function KitTabs.List()
  return Tabs:list()
end

--- CMND_VRFW_KIT_TAB_SELECT(key) -> the kit count of the tab; "" selects no tab (0).
function KitTabs.Select(key)
  return Tabs:select(key)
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

-- The handle of the first lead tile: the highest u32, which no inventory handle takes (the handles count up from 0); each
-- next tile has the one below.
local LEAD_HANDLE = 0xFFFFFFFF
local LEADS = {}       -- The handles of the lead tiles the picker's list starts with.

--- CMND_VRFW_KIT_LEAD_TILES(count) -> the handles of the `count` lead tiles, in their order; none with 0.
function KitTabs.LeadTiles(count)
  LEADS = {}
  for i = 1, math.floor(tonumber(count) or 0) do
    LEADS[i] = LEAD_HANDLE - (i - 1)
  end
  return table.unpack(LEADS)
end

-- The rebuilt list starts with the lead tiles a picker asks for (VRFW.picker_list.lead).
local function lead_tiles(list)
  if #LEADS == 0 then return end
  local count, why = PickerList.lead(list, LEADS, kit_items())
  if count == false then
    warn("lead tiles: " .. tostring(why))
  elseif count ~= nil then
    info(string.format("lead tiles: %d before a list of %d tile(s)", #LEADS, count))
  end
end

-- The rebuilt list keeps the active tab's kits, gets the missing kits (picker_missing.lua) and starts with the lead tiles.
local function on_built(ev)
  if Tabs.active ~= nil then
    Tabs:keep(ev.args[1], kit_items())
  end
  -- the missing rows are picker_missing.lua's: that script runs in its own VM, with the albums handed to it
  VRFW.call_script("PickerMissing.apply", "kit", ev.args[1], ev.args[2], Tabs.active and Tabs.active.set)
  lead_tiles(ev.args[1])
  return nil
end

VRFW.on("hook:VRFW.EquipPickerListBuilt:post", on_built)

-- The tabs and their kit sets are read once, when the script loads, so the picker's commands answer from them.
Tabs:preload()
