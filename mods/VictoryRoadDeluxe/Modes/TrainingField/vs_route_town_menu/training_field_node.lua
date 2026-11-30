-- TrainingField's board node, game Lua of the board (vs_route_town_menu).
-- The node is the only way into the Training Field: it keeps the chosen level, then walks into the 3D Training Field
-- (the walkable scene Menus/Scenes/training_field_walk.toml, CMND_VRFW_MENU_SCENE_WALK: the game resets to the title,
-- which loads the save and walks in at the reception). Its way out goes back to this board (Modes/TrainingField/training_field_walk
-- _all/training_field_walk_leave.lua). A refused walk is a WARN with the reason, and the board fades back in.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.TrainingField = VictoryRoadDeluxe.TrainingField or {}
VictoryRoadDeluxe.TrainingField.FADE_FRAMES = 20   -- The frames of the fade to black before the walk's reset.

function VictoryRoadDeluxe.TrainingField.open_level(row, piece_index, node_name)
  local T = VictoryRoadDeluxe.TrainingField
  local log = function(...) VRFW.host.command(VRFW.ids.crc32("CMND_VRFW_LOG"), "TrainingField", ...) end
  log("node", tostring(node_name), "piece", tostring(piece_index), "level", tostring(row.index),
    "rival level", tostring(row.min), "-", tostring(row.max))
  local done = VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_TRAINING_FIELD_LEVEL, row.index, row.min or 1,
    row.max or 999)
  if done ~= true then
    log("node: the level was not kept")
    return false
  end
  VRFW.host.command(VRFW.commands.FADE --[[screen fade]], 1, 0.3)
  for _ = 1, T.FADE_FRAMES do coroutine.yield() end
  local scene = type(VictoryRoadDeluxe.TrainingWalkIds) == "table" and VictoryRoadDeluxe.TrainingWalkIds.SCENE or nil
  local ok, why = 0, "the walkable scene's ids are not loaded in this VM"
  if VRFW.commands.VRFW_MENU_SCENE_WALK == nil then
    why = "CMND_VRFW_MENU_SCENE_WALK does not resolve in this VM"
  elseif scene ~= nil then
    ok, why = VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_WALK, scene, 1)
  end
  log("node: walk into", tostring(scene), tostring(ok), tostring(why))
  if ok ~= 1 then
    VRFW.logger.new("TrainingField").warn("node: the walk into", tostring(scene), "was refused:", tostring(why))
    VRFW.host.command(VRFW.commands.FADE, 0, 0.3)
    return false
  end
  return true
end
