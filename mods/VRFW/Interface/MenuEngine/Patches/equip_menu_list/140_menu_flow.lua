-- The equipment item list's menu flow in loader.log (debug switch menu_flow, VRFW.menu_flow).
VRFW.host.install_at_init(function()
  VRFW.menu_flow.trace("equip_menu_list", { names = {"equip_menu_select", "equip_menu_list"} })
end)
