-- lua_patch.scope: every (hooks menu commands and wraps the menu callbacks and Step at load in the list menus)

-- VRFW › direct row's hooks (every menu VM): the command hooks and callback wraps of the direct row, set while the menu's
-- patches load so they are in place from its first command. Each one calls its handler in 093_direct_row.lua (the
-- library, VRFW.direct_row), which loads at the first hooked call (docs/framework/modes-hub.md §4).
do
  local C = VRFW.commands
  -- the command the Competition menu calls right before CMND_SYSTEM_AUTO_SAVE when its list opens (soccer_top_menu, v7.1.2)
  local SAVE_PREPARE = 1310263841
  -- the game script of this VM, read while its patches load (nil outside a menu script)
  local here = VRFW.host.script()
  -- the library, told this VM's script
  local function Row()
    local row = VRFW.direct_row
    row.attach(here)
    return row
  end

  VRFW.host.hook_command(C.CLOSE_MENU_OBJECT, function(next_call, id, menu, ...)
    return Row().on_close(next_call, id, menu, ...)
  end, "VRFW.direct_row.close")
  VRFW.host.hook_command(C.OPEN_MENU_OBJECT, function(next_call, id, ...)
    return Row().on_parts(next_call, id, ...)
  end, "VRFW.direct_row.parts")
  VRFW.host.wrap("OnOpenLayer", function(original)
    return function(...)
      return Row().on_open_layer(original, ...)
    end
  end, {id = "VRFW.direct_row.OnOpenLayer"})

  -- the list menus: the row is pressed, the menu passed through
  if type(OnDecideFocus) == "function" then
    -- (layer, atlas, sprite, node, 0, row): the game draws a sprite on a row of a list layer
    VRFW.host.hook_command(C.SET_SPRITE, function(next_call, id, ...)
      return Row().on_drawn(next_call, id, ...)
    end, "VRFW.direct_row.drawn", {menu = true})
    VRFW.host.hook_command(C.OPEN_MENU_OBJECT, function(next_call, id, ...)
      return Row().on_opened(next_call, id, ...)
    end, "VRFW.direct_row.opened")
    VRFW.host.hook_command({C.FADE, C.WHITE_FADE}, function(next_call, id, cover, ...)
      return Row().on_fade(next_call, id, cover, ...)
    end, "VRFW.direct_row.fade")
    VRFW.host.hook_command(C.MESSAGE_OPEN, function(next_call, id, ...)
      return Row().on_message(next_call, id, ...)
    end, "VRFW.direct_row.message")
    VRFW.host.hook_command({C.MENU_RESUME}, function(next_call, id, menu, on, ...)
      return Row().on_resumed(next_call, id, menu, on, ...)
    end, "VRFW.direct_row.resumed", {menu = true})
    VRFW.host.hook_command({C.OPEN_LAYER, C.FOCUS_SET}, function(next_call, id, layer, ...)
      return Row().on_layers(next_call, id, layer, ...)
    end, "VRFW.direct_row.layers", {menu = true})
    VRFW.host.hook_command({C.SET_LAYER_VISIBLE, C.SET_CURSOR_LOCATOR}, function(next_call, id, layer, instance, on, ...)
      return Row().on_cursor(next_call, id, layer, instance, on, ...)
    end, "VRFW.direct_row.cursor", {menu = true})
    -- each layer instance's setup, before the engine draws it: a passed-through menu's own layers start hidden
    VRFW.paint.every("VRFW.direct_row.layers", function(layer, inst)
      Row().on_setup(layer, inst)
    end)
    VRFW.host.hook_command({C.SYSTEM_AUTO_SAVE, SAVE_PREPARE}, function(next_call, id, ...)
      return Row().on_save(next_call, id, ...)
    end, "VRFW.direct_row.save")
    for _, name in ipairs({"OnDecideFocus", "OnBack", "OnFunction"}) do
      VRFW.host.wrap(name, function(original)
        return function(...)
          return Row().on_input(original, name, ...)
        end
      end, {id = "VRFW.direct_row.input_" .. name})
    end
    -- the root of a `direct` start: its own Back to the title leads back to the host (modes-hub.md §50)
    VRFW.host.hook_command(C.GAME_RESET, function(next_call, id, ...)
      return Row().on_reset(next_call, id, ...)
    end, "VRFW.direct_row.reset")
    VRFW.host.wrap("OnInit", function(original)
      return function(...)
        return Row().on_init(original, ...)
      end
    end, {id = "VRFW.direct_row.OnInit"})
    VRFW.host.wrap("Step", function(original)
      return function(...)
        return Row().on_step(original, ...)
      end
    end, {id = "VRFW.direct_row.Step"})
  end
end
