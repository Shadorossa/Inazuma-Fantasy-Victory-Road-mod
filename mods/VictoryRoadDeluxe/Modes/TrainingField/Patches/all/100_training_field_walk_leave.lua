-- lua_patch.scope: lazy

-- The way out of the walkable Training Field back to the Chronicle board, as the pixel-art field leaves
-- (Menus/training_field LeaveBody): the screen fades to black, the visit's kept spot is dropped, the walk session ends
-- (CMND_VRFW_MENU_SCENE_WALK_END: the next title is the main menu's own again), the Chronicle map is kept pending and
-- the game resets straight into the Chronicle top menu, which skips itself to the board (docs/framework/menu-scene.md,
-- `chronicle_map`). Run by the pause menu's leave row (kizuna_town_mainmenu) and by the field HUD after the room's match
-- (rpg_info_window: while the room still loads under the scene's black cover, so the room is never seen).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VictoryRoadDeluxe.TrainingWalkLeave == nil then
  -- The fade, its wait and the Chronicle top menu are VRFW.reset's (one source): the fade of a menu hand-off, then the
  -- reset into the Chronicle top menu, which the pending action skips to the board.
  local L = {
    PENDING_ACTION = "chronicle_map",
  }
  --- Namespace: the way out of the walkable Training Field.
  VictoryRoadDeluxe.TrainingWalkLeave = L

  --- The walkable Training Field's run state ("loading", "walking", …), or nil when another scene or none runs.
  --- Call: in a handler.
  function L.state()
    local state, key = VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_STATE)
    if key ~= VictoryRoadDeluxe.TrainingWalkIds.SCENE then return nil end
    return state
  end

  --- True while the walkable Training Field is walking (the walker in one of its rooms). Call: in a handler.
  function L.walking()
    return L.state() == "walking"
  end

  --- Leaves the walk for the Chronicle board; `why` goes to the log; `black` = the screen is black already (no fade).
  --- Call: in a coroutine resumed once per frame.
  function L.run(why, black)
    local log = VRFW.logger.new("VictoryRoadDeluxe training field walk")
    log("leave to the Chronicle board:", tostring(why))
    if black == true then
      VRFW.reset.cover()
    else
      VRFW.reset.fade(true)
      VRFW.reset.wait_fade()
    end
    VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_TRAINING_FIELD_LEAVE)
    local ended, not_ended = VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_WALK_END,
      VictoryRoadDeluxe.TrainingWalkIds.SCENE)
    if ended ~= 1 then log.warn("leave: the walk session did not end:", tostring(not_ended)) end
    VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_PENDING, L.PENDING_ACTION)
    local how = VRFW.reset.straight({ menu = VRFW.reset.CHRONICLE_TOP_MENU, bgm_stop = true, need_carry = true,
      log = function(text) log("leave:", text) end })
    log("leave: reset", tostring(how))
    if how == "refused" then
      log.warn("leave: the straight reset was refused (no carried game): back to the title")
      VRFW.reset.to_title()
    end
  end
end
