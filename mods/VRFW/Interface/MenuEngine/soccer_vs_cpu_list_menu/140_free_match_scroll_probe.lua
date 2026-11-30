-- Diagnostics: the free match team list draws no scroll bar, on every tab, since a mod's menu rows declaration gave it
-- a ten-row layout. At the screen's start the list hook is applied, so the list object of the
-- next build is known; after the opening (OnOpenLayer: the menu has no OnOpenEndLayer, so a probe there never ran) and on
-- every focus change the script side logs, only when it changed
-- and bounded, the item count, view rows and lines the list gave its scroll bar object, the ratio, the joints the bar
-- found and the line / knob meshes' visibility (CMND_VRFW_FM_LIST_SCROLL, scripts\free_match_list_tools.lua).
-- The meshes are asked only of a list layer that is open and done loading: CMND_IS_MESH_VISIBLE (nie.exe 0xD07F50 ->
-- 0x55AF10) reads the layer's model with no check, and the menu's first OnOpenLayer runs while the list layer still
-- loads (owner crash 2026-11-25: read of 0x20 at nie.exe+0x55AF78 on entering Free match).
if VRFW.host ~= nil then
  local P = {
    SCROLL = VRFW.commands.VRFW_FM_LIST_SCROLL,
    IS_MESH_VISIBLE = VRFW.commands.IS_MESH_VISIBLE,
    IS_OPEN_LAYER = VRFW.commands.IS_OPEN_LAYER,
    IS_LOADING_LAYER = VRFW.commands.IS_LOADING_LAYER,
    LIST = VRFW.ids.crc32("team05_03_soccer_cpu_opponent_list"),
    LINE = VRFW.ids.crc32("_scr_line01"),
    KNOB = VRFW.ids.crc32("_scr_obj01"),
  }

  -- true once the list layer is open and its model loaded (both commands null-check the layer)
  local function ListReady()
    return VRFW.host.menu_command(P.IS_OPEN_LAYER, P.LIST, 0) == true
      and VRFW.host.menu_command(P.IS_LOADING_LAYER, P.LIST) ~= true
  end

  local function probe()
    local line, knob = "loading", "loading"
    if ListReady() then
      line = VRFW.host.menu_command(P.IS_MESH_VISIBLE, P.LIST, P.LINE, 0)
      knob = VRFW.host.menu_command(P.IS_MESH_VISIBLE, P.LIST, P.KNOB, 0)
    end
    VRFW.host.command(P.SCROLL, tostring(line) .. "/" .. tostring(knob))
  end

  for _, point in ipairs({ "OnInit", "OnOpenLayer", "OnChangeFocus" }) do
    VRFW.host.on("soccer_vs_cpu_list_menu", point, {
      id = "VRFW.free_match_scroll_probe." .. point, phase = "after",
      fn = function() pcall(probe) end,
    })
  end
end
