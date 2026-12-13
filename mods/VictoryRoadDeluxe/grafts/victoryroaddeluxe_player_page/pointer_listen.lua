-- This menu steps its own pages when the plate's pointer names it (VRFW.menu_event VictoryRoadDeluxe.PointerPage), and
-- relays its R3 and L3 rows to the plate (VictoryRoadDeluxe.plate_key, Patches/all/101_player_page_part_common.lua).
VRFW.host.install_at_init(function()
  local menu = VRFW.crc32("@POINTER_MENU@")
  local bank = "@POINTER_BANK@" == "true"
  VRFW.menu_event.on(VictoryRoadDeluxe.POINTER_PAGE_EVENT, menu, "VictoryRoadDeluxe.pointer_page.@POINTER_MENU@", function(target, dir, handler)
    if handler == menu then
      VictoryRoadDeluxe.player_page_pointer_page(target, dir, bank)
    end
  end)
end)

-- The key rows reach OnFunctionCommon in the formation screens and OnFunction in the character banks (which handle R3
-- there themselves); a press the plate takes (a sub-page step, a form, a chart) does not open the move detail too.
VRFW.host.wrap("@POINTER_BANK@" == "true" and "OnFunction" or "OnFunctionCommon", function(orig)
  return function(a1, ...)
    if VictoryRoadDeluxe.PLATE_KEYS[a1] and VictoryRoadDeluxe.plate_key(a1) then
      return 1
    end
    return orig(a1, ...)
  end
end, {id = "VictoryRoadDeluxe.plate_key.@POINTER_MENU@"})
