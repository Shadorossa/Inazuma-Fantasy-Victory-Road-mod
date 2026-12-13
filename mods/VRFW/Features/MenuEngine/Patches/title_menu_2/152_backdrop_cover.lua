-- VRFW: the main menu hides its own layers while a screen above draws its background in the background pass (a 3D
-- player of VRFW.model_card shows there, docs/framework/model-card.md "Screens over a menu scene"); the actors of its
-- scene hide on the same event (072_menu_scene_actors.lua). Event-driven: nothing runs per frame.
do
  local COVER = {
    ID = "VRFW.backdrop_cover",
    STEM = "title_menu_2",
    EVENT = "VRFW.backdrop_cover",      -- menu event (payload: on), sent by the screen above when it opens and closes
  }
  -- every layer instance the menu sets up is recorded, so the cover hides exactly the ones that show
  VRFW.host.on(COVER.STEM, "OnSetupLayer", {
    id = COVER.ID .. ".record", phase = "after",
    fn = function(_, layer, idx)
      if type(layer) == "number" then
        VRFW.layer_cover.record(layer, type(idx) == "number" and idx or 0)
      end
    end,
  })
  VRFW.host.on(COVER.STEM, "OnInit", {
    id = COVER.ID .. ".listen", phase = "after",
    fn = function()
      VRFW.layer_cover.listen(COVER.EVENT, VRFW.crc32(COVER.STEM), COVER.ID .. "@" .. COVER.STEM)
    end,
  })
end
