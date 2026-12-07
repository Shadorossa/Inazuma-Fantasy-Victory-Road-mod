-- The field info window's PostStep (retail rpg_info_window PostStep -> UpdateMatColorOnPostStep) writes the same mesh
-- colours to two meshes of layer 0xF6EAB6B2 every frame: one colour pair while its first flag (upvalue 1) is set, another
-- while its second (upvalue 3) is, constants and nothing else (owner log 2026-12-03 18:26: 0x25E47B45 ~315 a second
-- under the header's PostStep wrapper, on the field). The write is needed only when a flag changed or a layer may have
-- been drawn again from its own data: the call goes through when either flag differs from the last call or the
-- layer answers changed (VRFW.host.layers.version: layer commands, animations, layer callbacks, menu changes).
-- Without the debug library or the layer version every call goes through, as in retail.
if type(rawget(_ENV, "UpdateMatColorOnPostStep")) == "function" and type(VRFW) == "table"
    and type(VRFW.host) == "table" and type(VRFW.host.wrap) == "function" then
  local FIRST_FLAG, SECOND_FLAG = 1, 3            -- the retail function's upvalues that pick the colours
  local kept = { first = nil, second = nil, layers = nil }

  VRFW.host.wrap("UpdateMatColorOnPostStep", function(game_colour)
    local debug_library = VRFW.debug
    local readable = type(debug_library) == "table" and type(debug_library.getupvalue) == "function"
    return function(...)
      local layers = VRFW.host.layers ~= nil and VRFW.host.layers.version() or nil
      if not readable or layers == nil then
        return game_colour(...)
      end
      local _, first = debug_library.getupvalue(game_colour, FIRST_FLAG)
      local _, second = debug_library.getupvalue(game_colour, SECOND_FLAG)
      if first == kept.first and second == kept.second and layers == kept.layers then
        return
      end
      kept.first, kept.second, kept.layers = first, second, layers
      return game_colour(...)
    end
  end, { id = "VRFW.info_window_colour" })
end
