-- vrfw: order = 360
-- CMND_VRFW_INPUT_ACTION: the input actions the mods declare, answered from the library VRFW.input_actions.

InputActions = InputActions or {}

-- An action by id or command name; nil = none declared.
function InputActions.Binding(name)
  return VRFW.input_actions.binding(name)
end

-- CMND_VRFW_INPUT_ACTION(command or id): the declaration (no controller: the build reads `ctrl`).
function InputActions.Get(name)
  local e = InputActions.Binding(name)
  if e == nil then
    return { declared = 0 }
  end
  return { declared = 1, id = e.id, command = e.command, category = e.category, pad = e.pad,
    key = e.key, pad_mask = e.pad_mask, vk = e.vk, focus = e.focus }
end
