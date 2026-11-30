-- lua_patch.scope: lazy

-- The ids of the walkable Training Field: the scene's key (Menus/Scenes/training_field_walk.toml, asked by the board
-- node and by the way out) and its people, handed from the scene's people source (setting_top_menu) back to the talks
-- the field HUD runs (rpg_info_window): one definition every one of those menus reads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VictoryRoadDeluxe.TrainingWalkIds == nil then
  --- Namespace: the scene key and the people ids of the Training Field's walkable rooms.
  VictoryRoadDeluxe.TrainingWalkIds = {
    SCENE = "VictoryRoadDeluxe.training_field_walk",
    RECEPTION = "training_field_reception",
    RIVAL = "training_field_rival",
    DOOR = "training_field_door",
  }
end
