-- The one-model view menu keeps the miximax partner's model loaded for the scene; the skill board sends it the model
-- commands of its own model set-up through the cross-menu call and asks it, once per step of its own wait, whether the
-- model is loaded (the board owns the wait and its bound: nothing here runs per frame).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.miximax_scene_model == nil then
  VictoryRoadDeluxe.miximax_scene_model = {
    LAYER = @crc:rpg99_99_chara_model_only_view@,
    LOADED = VRFW.commands.MODEL_COMPLETE,                     -- (layer, instance, slot) -> the model is loaded
    SET_CHARA = VRFW.commands.SET_MODEL_CHARA,                 -- (layer, instance, chara): the model's character
    REGIST = @crc:CMND_SET_SCN_CHARA_REGIST_TYPE@,             -- (layer, instance, kind): how the menu scene holds it
    REGIST_KIND = 4,                         -- the kind retail SetCharaModelInfo registers this view's model with
  }
  local Model = VictoryRoadDeluxe.miximax_scene_model

  local function hide_layer()
    VRFW.host.try_menu_command(@crc:CMND_SET_LAYER_VISIBLE@, Model.LAYER, 0, false)
  end

  --- Starts a new model: the layer hidden.
  function Model.begin_model()
    hide_layer()
    return true
  end

  --- Runs one model command of the skill board on the menu's model layer; the layer stays hidden.
  --- The character is registered in the menu scene right after it is set, as retail SetCharaModelInfo does: without
  --- it the view never builds the model.
  function Model.run_command(command, ...)
    local ok = VRFW.host.try_menu_command(command, Model.LAYER, 0, ...)
    if ok and command == Model.SET_CHARA then
      ok = VRFW.host.try_menu_command(Model.REGIST, Model.LAYER, 0, Model.REGIST_KIND)
    end
    hide_layer()
    return ok
  end

  --- Answers whether the view's model is built.
  function Model.loaded()
    local ok, loaded = VRFW.host.try_menu_command(Model.LOADED, Model.LAYER, 0, 0)
    return ok and loaded == true
  end
end
