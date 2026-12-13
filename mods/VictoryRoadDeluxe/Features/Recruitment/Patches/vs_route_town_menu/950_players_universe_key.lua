-- The Chronicle board: no Tab shortcut to the «Universo del jugador» screen, nor its button (VictoryRoadDeluxe uses no
-- Players Universe, owner 2026-12-10).
if VRFW.host ~= nil then
  local STEM = VRFW.host.stem()
  local BUTTONS_LAYER = 1423637364        -- the bottom-left Tab / Alt buttons
  local UNIVERSE_BUTTON = 0               -- the Tab button's instance (OpenUniverse)
  local SET_LAYER_VISIBLE = VRFW.commands.SET_LAYER_VISIBLE     -- (layer, instance, visible)

  VRFW.host.on(STEM, "OpenUniverse", {
    id = "VictoryRoadDeluxe.players_universe_key", phase = "around",
    fn = function()
    end,
  })

  for _, point in ipairs({"OnSetupLayer", "OnOpenLayer"}) do
    VRFW.host.on(STEM, point, {
      id = "VictoryRoadDeluxe.players_universe_button_" .. point, phase = "after",
      fn = function(_, layer, instance)
        if layer == BUTTONS_LAYER and instance == UNIVERSE_BUTTON then
          VRFW.host.menu_command(SET_LAYER_VISIBLE, layer, instance, false)
        end
      end,
    })
  end
end
