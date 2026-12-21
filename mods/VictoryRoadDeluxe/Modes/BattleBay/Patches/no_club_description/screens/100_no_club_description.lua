-- Battle Bay team choice: the game's «X Descripción» footer entry goes (X opens no club description any more). Found by
-- its text, so the Campaign grid's «X Plantilla» (Graft victoryroaddeluxe_battle_bay_draft, roster.lua), which takes
-- the entry's place with the same X glyph, stays.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.no_club_description == nil then
  VictoryRoadDeluxe.no_club_description = {
    TEXT = 2781839533,   -- menu_text «Descripción», the retail UpdateButtonGuide's X entry
  }
  VRFW.footer_prompts.hide({
    name = "VictoryRoadDeluxe.battle_bay_no_description",
    text = VictoryRoadDeluxe.no_club_description.TEXT,
  })
end
