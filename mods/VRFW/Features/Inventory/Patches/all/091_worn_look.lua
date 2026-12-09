-- lua_patch.scope: lazy
-- VRFW › the look a player's menu model wears (docs/framework/outfits.md §4.4): the [[VRFW.Outfit]] he wears, else his
-- card look when its switch is on, else the uniform the screen chose. Coaches and managers (look flags 16 / 32) keep
-- the screen's uniform, as in matches. A screen that builds its own player model asks it once per build (the player
-- shown, the page opened again), never per frame. No engine call at load time.
if VRFW.worn_look == nil then
  local OUTFIT_OF = VRFW.commands.VRFW_OUTFIT_OF   -- (charaStHdl) -> itemId, uniform (0, 0: none)
  local CARD_LOOK = VRFW.commands.VRFW_CARD_LOOK   -- (charaStHdl) -> uniform, state (1 = on), ...
  local STAFF_FLAGS = { [16] = true, [32] = true }

  --- The uniform the model of saved player `hdl` wears, given the screen's `uniform` and look `flags`, and where it
  --- comes from: "outfit", "card look" or "screen".
  function VRFW.worn_look(hdl, uniform, flags)
    if type(hdl) ~= "number" or hdl == 0 or STAFF_FLAGS[flags] then
      return uniform, "screen"
    end
    local item, worn = VRFW.host.command(OUTFIT_OF, hdl)
    if type(item) == "number" and item ~= 0 and type(worn) == "number" and worn ~= 0 then
      return worn, "outfit"
    end
    local look, state = VRFW.host.command(CARD_LOOK, hdl)
    if state == 1 and type(look) == "number" and look ~= 0 then
      return look, "card look"
    end
    return uniform, "screen"
  end
end
