-- lua_patch.scope: lazy
-- VRFW.chronicle_top: the Chronicle top menu's rows under its big rows (docs/framework/chronicle-top-menu.md): the
-- retail small list, or the layer a mod draws them on instead.
if VRFW.chronicle_top == nil then
  local T = {
    SMALL_LIST = VRFW.crc32("mainmenu90_12_list_item_small"),
    own_layer = nil,
  }
  VRFW.chronicle_top = T

  --- VRFW.chronicle_top.set_lower_rows(layer): a mod that draws the rows under the big rows on its own layer names it.
  function T.set_lower_rows(layer)
    T.own_layer = layer
  end

  --- VRFW.chronicle_top.lower_rows(): the layer of the rows under the big rows: a mod's own layer, else the retail small list.
  function T.lower_rows()
    return T.own_layer or T.SMALL_LIST
  end
end
