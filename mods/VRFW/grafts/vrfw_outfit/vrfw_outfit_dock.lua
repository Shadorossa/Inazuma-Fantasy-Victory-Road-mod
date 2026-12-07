-- ===== VRFW outfit_dock BEGIN ===== (grafts/vrfw_outfit) Team dock (team_dock_formation_menu)
do
  VRFW.outfit = VRFW.outfit or {}
  VRFW.outfit.OF = @crc:CMND_VRFW_OUTFIT_OF@
  VRFW.outfit.LOOK = 3290636356                     -- 0xC4232044 (layer, idx, uniform, number, flags, entry, shoes)
  VRFW.outfit.LAYER = 189137238                     -- team02_01_attach_formation_frame

  function VRFW.outfit.of(h)
    if type(h) ~= "number" or h == 0 then
      return 0, 0
    end
    local item, u = VRFW.host.command(VRFW.outfit.OF, h)
    if type(item) ~= "number" or type(u) ~= "number" then
      return 0, 0
    end
    return item, u
  end

  -- run fn(...) with the dock model's look command dressed in uniform u (once)
  function VRFW.outfit.dressed(u, fn, ...)
    local done = false
    return VRFW.host.with_function("funcLuaMenuCommand", function(real)
      return function(id, ...)
        local layer, _, _, _, flags = ...
        if not done and id == VRFW.outfit.LOOK and layer == VRFW.outfit.LAYER then
          done = true
          if flags ~= 16 and flags ~= 32 then
            return VRFW.host.call_with_arg(real, 4, u, id, ...)
          end
        end
        return real(id, ...)
      end
    end, fn, ...)
  end

  if VRFW.outfit.prev_view == nil then
    VRFW.outfit.prev_view = UpdateViewChara3DModel
    VRFW.outfit.prev_init_no_window = InitChara3DModelByUniformNoWindow
  end

  function UpdateViewChara3DModel(a1, ...)
    local item, u = VRFW.outfit.of(a1)
    if item == 0 or u == 0 then
      return VRFW.outfit.prev_view(a1, ...)
    end
    return VRFW.outfit.dressed(u, VRFW.outfit.prev_view, a1, ...)
  end

  function InitChara3DModelByUniformNoWindow(a1, ...)
    local item, u = VRFW.outfit.of(a1)
    if item == 0 or u == 0 then
      return VRFW.outfit.prev_init_no_window(a1, ...)
    end
    return VRFW.outfit.dressed(u, VRFW.outfit.prev_init_no_window, a1, ...)
  end
end
-- ===== VRFW outfit_dock END =====
