-- The equipment screen's menu flow in loader.log (debug switch menu_flow, VRFW.menu_flow): where its Back goes.
VRFW.host.install_at_init(function()
  VRFW.menu_flow.trace("equip_menu_select", { names = {"equip_menu_select", "equip_menu_list"} })
end)
