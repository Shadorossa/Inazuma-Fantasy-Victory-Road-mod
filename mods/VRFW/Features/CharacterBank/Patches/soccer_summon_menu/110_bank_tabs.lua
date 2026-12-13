-- The spirit list's series tabs while a mod's view is open (VRFW.spirit_list_view, 150_spirit_list_view.lua): the
-- bank's tabs (the retail series, then the declared bank tabs in their order) paged like the bank, a page as long as
-- the retail bar; the game's own spirit list keeps its retail tabs. VRFW.bank_tabs (lua\_all\021_bank_tabs.lua).
if VRFW.bank_tabs ~= nil and VRFW.spirit_list_view ~= nil then
  local TABS = VRFW.name_ids.cmn06_20_list_tab_item
  VRFW.bank_tabs.attach("soccer_summon_menu", {
    open_when = function()
      return VRFW.spirit_list_view.opening() ~= nil
    end,
    loose = true,
    page_retail = true,
    -- the retail OnChangeFocus of the tabs runs UpdateTabIcon over every tab instance of the bar, which reads the tab
    -- table at that instance: a page shorter than the bar has no row past its tabs
    tab_step = "UpdateTabIcon",
    -- the tab bar's series name (retail OnChangeFocus of the tabs writes it from the tab's series)
    title = { layer = VRFW.name_ids.cmn06_01_list_tab_attach, node = VRFW.name_ids._text_list_tab01 },
    -- the retail OnChangeFocus of the tabs rebuilds the list of the focused tab
    changed = function()
      local slot = VRFW.host.menu_command(VRFW.commands.FOCUS_INDEX, TABS)
      if type(OnChangeFocus) == "function" and type(slot) == "number" then
        OnChangeFocus(TABS, slot)
      end
    end,
  })
end
