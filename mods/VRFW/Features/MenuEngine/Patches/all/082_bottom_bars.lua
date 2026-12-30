-- lua_patch.scope: lazy
-- VRFW.bottom_bars: the bottom bars (button guides, their prompt entries, the return arrow) of this menu hidden while a
-- window with its own footer is up over it and shown again once it has gone, so one row of prompts shows in one place
-- (docs/framework/footer-prompts.md §6.5), and a menu's footer raised over the cover of a window. Defines functions only: no
-- engine call at load time.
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

  --- VRFW.bottom_bars.raise(layers, priority[, menu]): draws footer layers `layers` of menu `menu` (its id; this one without
  --- it) at draw priority `priority`, over a window's cover: every open menu shares one draw order. Answers what
  --- VRFW.bottom_bars.lower takes to give them their own back; a layer without a priority is left out. Call only from OnInit,
  --- Step or another callback.
  function M.raise(layers, priority, menu)
    local Cmd, raised = VRFW.commands, {menu = menu}
    for _, layer in ipairs(layers) do
      local own = VRFW.host.menu_command(Cmd.GET_DRAW_PRIORITY, layer, 0, menu)
      if type(own) == "number" then
        raised[#raised + 1] = {layer, own}
        VRFW.host.menu_command(Cmd.SET_DRAW_PRIORITY, layer, 0, priority, true, menu)
      end
    end
    return raised
  end
  --- VRFW.bottom_bars.lower(raised): gives the layers VRFW.bottom_bars.raise raised their own draw priority back. Call only
  --- from OnInit, Step or another callback.
  function M.lower(raised)
    for _, bar in ipairs(raised or {}) do
      VRFW.host.menu_command(VRFW.commands.SET_DRAW_PRIORITY, bar[1], 0, bar[2], true, raised.menu)
    end
  end
  --- Advanced: A menu's bottom bars under a window: guides, hide(layers), show(bars), raise(layers, priority, menu), lower(raised).
  VRFW.bottom_bars = M
end
