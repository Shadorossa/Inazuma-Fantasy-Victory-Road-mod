-- lua_patch.scope: lazy

-- BasicQOL hub cleanup: the corner buttons («Guía de controles», «Tutorial») of the mode hubs go away, and the controls
-- guide key opens its window straight from the list; a hub may also show that key as a footer prompt.
BasicQOL = BasicQOL or {}
if BasicQOL.hub_cleanup == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local H = {
    CORNERS = { [crc32("mainmenu90_24_02_play_guide_button")] = true, [crc32("mainmenu90_24_tutorial_button")] = true },
    -- Retail OnFunction ids of the corner buttons: list to corners, corners to list (two forms), corner up / down,
    -- the tutorial.
    CORNER_FUNCTIONS = { [1055436260] = true, [3860297742] = true, [1169567619] = true, [3517640427] = true,
                         [2666587639] = true },
    -- Retail OnFunction id of the lists' controls guide key (CMD_FUNC3): it opened the window from the corner button.
    CONTROLS_FUNCTION = 1643904886,
    -- The corner button's own label, shown on the footer prompt.
    CONTROLS_TEXT = 3488731598,
    CONTROLS_KEY = crc32("CMD_FUNC3"),
    DECIDE_SOUND = crc32("sy0000"),
    CURSOR = crc32("cursor"),
    -- The footer prompt's place after the retail entries.
    PROMPT_ORDER = 100,
  }
  BasicQOL.hub_cleanup = H

  -- Hides corner button instance `a2` of `a1` and takes it out of the focus and the mouse.
  local function hide_corner(a1, a2)
    local i = a2 or 0
    VRFW.host.menu_command(C.SET_LAYER_VISIBLE, a1, i, false)
    VRFW.host.menu_command(C.SET_ENABLE_CTRL_FOCUS, a1, false)
    VRFW.host.menu_command(C.SET_MENU_COLLISION_HIT_ALL, a1, i, false)
    VRFW.host.menu_command(C.SET_LAYER_ATTACH_LOCATOR_TRACE, a1, i, H.CURSOR, false)
  end

  -- Wraps callback `name` so a corner button is hidden after the retail set it up or opened it.
  local function hide_after(name)
    VRFW.host.wrap(name, function(original)
      return function(a1, a2, ...)
        local r = table.pack(original(a1, a2, ...))
        if H.CORNERS[a1] then
          hide_corner(a1, a2)
        end
        return table.unpack(r, 1, r.n)
      end
    end, { id = "BasicQOL.hub_cleanup." .. name })
  end

  -- Wraps callback `name` so a press on a corner button does nothing.
  local function ignore_corner(name)
    VRFW.host.wrap(name, function(original)
      return function(a1, ...)
        if H.CORNERS[a1] then
          return
        end
        return original(a1, ...)
      end
    end, { id = "BasicQOL.hub_cleanup." .. name })
  end

  --- BasicQOL.hub_cleanup.apply(menu, prompt): the cleanup on the hub script `menu`; `prompt` adds the controls guide
  --- key to its footer.
  function H.apply(menu, prompt)
    hide_after("OnSetupLayer")
    hide_after("OnOpenLayer")
    ignore_corner("OnDecideFocus")
    ignore_corner("OnEnter")
    VRFW.host.wrap("SwitchLayerVisible", function(switch)
      return function(layers, on, ...)
        local r = table.pack(switch(layers, on, ...))
        if on == true and type(layers) == "table" then
          for _, layer in ipairs(layers) do
            if H.CORNERS[layer] then
              VRFW.host.menu_command(C.SET_LAYER_VISIBLE, layer, 0, false)
            end
          end
        end
        return table.unpack(r, 1, r.n)
      end
    end, { id = "BasicQOL.hub_cleanup.SwitchLayerVisible" })
    VRFW.host.wrap("OnFunction", function(fn)
      return function(a1, ...)
        if H.CORNER_FUNCTIONS[a1] then
          return
        end
        if a1 == H.CONTROLS_FUNCTION and type(WaitExecHelpWindow) == "function" then
          VRFW.host.command(C.SND_PLAY_SE, H.DECIDE_SOUND)
          return WaitExecHelpWindow()
        end
        return fn(a1, ...)
      end
    end, { id = "BasicQOL.hub_cleanup.OnFunction" })
    if not prompt then
      return
    end
    local guide_on = false
    VRFW.footer_prompts.add({
      name = "BasicQOL.ControlsGuide",
      menu = menu,
      text = H.CONTROLS_TEXT,
      icon = BasicQOL.page.GLYPH.FUNC3,
      command = H.CONTROLS_KEY,
      order = H.PROMPT_ORDER,
      when = function()
        return guide_on
      end,
    })
    VRFW.footer_prompts.attach(menu, "UpdateButtonGuide")
    -- Wrapped after the prompts' attach, so the guide's state is known before the prompts are asked.
    VRFW.host.wrap("UpdateButtonGuide", function(guide)
      return function(on, ...)
        guide_on = on == true
        return guide(on, ...)
      end
    end, { id = "BasicQOL.hub_cleanup.UpdateButtonGuide" })
  end
end
