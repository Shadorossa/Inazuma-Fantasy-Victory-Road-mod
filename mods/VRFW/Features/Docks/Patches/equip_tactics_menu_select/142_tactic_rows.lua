-- lua_patch.scope: used
-- The tactic window of the team dock (docs/framework/fourth-tactic.md): Features/Docks/Menus/tactic_rows.toml gives it a
-- fourth plate and a fourth focus instance. The retail script walks and draws every instance the window has, so with the
-- fourth tactic slot on nothing else is needed; without it the focus walks the retail rows only and the rest stay hidden.
if VRFW.host ~= nil and VRFW.host.script() ~= nil then
  local STEM = VRFW.host.script()
  local ID = "VRFW.dock_tactic_rows"
  local K = {
    ROWS = VRFW.commands.VRFW_DOCK_TACTIC_ROWS,        -- () -> rows shown, rows that can be edited, retail rows
    FOCUS_COUNT = VRFW.commands.FOCUS_COUNT,           -- (layer, count): the instances the focus walks (pad, pointer)
    VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,         -- (layer, instance, on)
    PLATE = VRFW.crc32("soccer08_12_tactics_cmd"),     -- one tactic plate per instance
  }
  local RETAIL_ROWS = 3   -- when the command does not answer
  local editable = nil    -- the rows the dock edits, asked when the first plate is set up

  local function hide_unused(layer, index)
    if layer == K.PLATE and type(index) == "number" and index >= (editable or RETAIL_ROWS) then
      VRFW.host.menu_command(K.VISIBLE, layer, index, false)
    end
  end

  VRFW.host.on(STEM, "OnSetupLayer", { id = ID, phase = "after", fn = function(_, layer, index)
    if layer == K.PLATE and index == 0 then
      local _, rows = VRFW.host.command(K.ROWS)
      editable = type(rows) == "number" and rows or RETAIL_ROWS
      VRFW.host.menu_command(K.FOCUS_COUNT, layer, editable)
    end
    hide_unused(layer, index)
  end })

  VRFW.host.on(STEM, "OnOpenLayer", { id = ID, phase = "after", fn = function(_, layer, index)
    hide_unused(layer, index)
  end })
end
