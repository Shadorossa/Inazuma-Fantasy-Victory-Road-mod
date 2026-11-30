-- The retail move plate fill in general_window: the pick overlay's technique card (140_pick_overlay.lua) is filled by
-- VRFW.ui_plates.move_plate.row, which calls the retail SetupCharaSkillItem and SetSkillItemLayerName of
-- personal_plate_inc. The retail general_window script does not include that file, so without this the card fill
-- answers «no row» and the card never shows (owner bug 2026-11-24). INCLUDE runs at chunk time as in every retail script
-- that includes it; it loads script code only and calls no menu command.
if type(SetupCharaSkillItem) ~= "function" and type(INCLUDE) == "function" then
  INCLUDE("LUA_PERSONAL_PLATE_INC")
end
