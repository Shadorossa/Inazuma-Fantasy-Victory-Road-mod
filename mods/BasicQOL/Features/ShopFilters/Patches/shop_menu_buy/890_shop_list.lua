-- The buy list's parts shared by BasicQOL's keys on it (the shop filter key, X choosing several rows, the technique
-- search key): one busy answer and one tab rebuild.
-- Busy: each key asks VRFW.menu.busy() (docs/framework/menu-busy.md) after its press, never per frame. The source
-- «BasicQOL shop window» added here is busy while a BasicQOL window of the shop runs (the filter's, the search's or the
-- several rows' purchase coroutine), the screen brightness fades, or a window is up over the list (a sub window, a general window, the item
-- filter, a player plate); the framework adds its own (a message window, a fade, a save, a top-bar shortcut).
-- Rebuild: BasicQOL.shop_list.rebuild() lists the shown tab's rows anew and focuses the first row.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.shop_list == nil and VRFW.host ~= nil then
  local C = VRFW.commands
  local L = {
    TABS = VRFW.crc32("cmn06_20_list_tab_item"),
    LIST = VRFW.crc32("shop01_01_list_base"),
    ROW = VRFW.crc32("shop01_02_list_item"),
    WINDOWS = { VRFW.crc32("sub_window"), VRFW.crc32("general_window"), VRFW.crc32("item_filter_menu"),
      VRFW.crc32("personal_plate_menu") },
  }
  BasicQOL.shop_list = L

  local function running(t, field)
    return type(t) == "table" and t[field] ~= nil
  end

  VRFW.menu.add_busy_source("BasicQOL shop window", function()
    if running(BasicQOL.shop_filter, "CO") or running(BasicQOL.technique_search, "co")
      or running(BasicQOL.shop_multi_buy, "co") then return true end
    if VRFW.host.command(C.BRIGHT_IS_FADE) == true then return true end
    for _, menu in ipairs(L.WINDOWS) do
      if VRFW.host.menu_command(C.IS_EXIST_MENU_OBJECT, menu) == true then return true end
    end
    return false
  end)

  --- BasicQOL.shop_list.rebuild(): the shown tab lists its rows anew (the game's tab bind), the first row focused.
  function L.rebuild()
    if BasicQOL.shop_multi_buy ~= nil then BasicQOL.shop_multi_buy.clear() end
    VRFW.host.menu_command(C.LIST_BIND_TABS, L.TABS, L.LIST)
    VRFW.host.menu_command(C.LIST_FOCUS_ROW, L.LIST, 0)
    VRFW.host.menu_command(C.FOCUS_SET, L.ROW, 0, true)
  end
end
