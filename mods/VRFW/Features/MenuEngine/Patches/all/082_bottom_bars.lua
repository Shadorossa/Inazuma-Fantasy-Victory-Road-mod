-- lua_patch.scope: lazy
-- VRFW.bottom_bars: the bottom bars (button guides, their prompt entries, the return arrow) of this menu hidden while a
-- window with its own footer is up over it and shown again once it has gone, so one row of prompts shows in one place
-- (docs/framework/footer-prompts.md §6.5). Used by the team warning window and the list panel. Defines functions only:
-- no engine call at load time.
if VRFW.bottom_bars == nil then
  local M = {}

  --- VRFW.bottom_bars.guides(): the layers a window hides by default: the base button guides (left and right), their
  --- prompt entries and the return arrow. A guide's prompts are instances of its entry layer
  --- (mainmenu01_07_button_guide), a layer of their own: hiding the guide layer alone leaves them drawn.
  function M.guides()
    local ids = VRFW.name_ids
    return {ids.mainmenu01_06_base_button_guide, ids.mainmenu01_06_base_button_guide_right,
      ids.mainmenu01_07_button_guide, ids.mainmenu01_10_return_arrow_button_guide}
  end

  --- VRFW.bottom_bars.hide(layers): hides every shown instance of `layers` this menu has; answers them
  --- ({{layer, instance}}) for VRFW.bottom_bars.show. The menu's own entries stay as they are: they cannot be read back,
  --- and some menus (the free match list) never write them from Lua. Call only from OnInit, Step or another callback.
  function M.hide(layers)
    local Cmd, bars = VRFW.commands, {}
    for _, layer in ipairs(layers) do
      if VRFW.host.menu_command(Cmd.IS_EXIST_LAYER, layer) == true then
        for idx = 0, (tonumber(VRFW.host.menu_command(Cmd.GET_CREATE_LAYER_NUM, layer)) or 0) - 1 do
          if VRFW.host.menu_command(Cmd.IS_LAYER_VISIBLE, layer, idx) == true then
            VRFW.host.menu_command(Cmd.SET_LAYER_VISIBLE, layer, idx, false)
            bars[#bars + 1] = {layer, idx}
          end
        end
      end
    end
    return bars
  end

  --- VRFW.bottom_bars.show(bars): shows again the instances VRFW.bottom_bars.hide hid. Call only from OnInit, Step or
  --- another callback.
  function M.show(bars)
    for _, b in ipairs(bars or {}) do
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, b[1], b[2], true)
    end
  end

  --- Advanced: A menu's bottom bars hidden under a window and shown again: guides, hide(layers), show(bars).
  VRFW.bottom_bars = M
end
