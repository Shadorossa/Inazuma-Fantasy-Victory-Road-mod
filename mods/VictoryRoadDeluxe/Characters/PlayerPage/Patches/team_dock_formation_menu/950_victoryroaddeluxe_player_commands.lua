-- Hides the «Ver apariencia» row (the 3D model view) of a player's «PERSONAJE» window on the team dock through the
-- framework's list rows: Victory Road Deluxe shows the player's look on its own player page.
local function hide_view_model_row(Rows)
  Rows.hide(Rows.PLAYER_COMMANDS, { id = "VictoryRoadDeluxe.view_model", row = Rows.PLAYER_COMMAND.VIEW_MODEL })
end

if VRFW.list_rows ~= nil and VRFW.list_rows.hide ~= nil then
  hide_view_model_row(VRFW.list_rows)
else
  VRFW.list_rows_queue = VRFW.list_rows_queue or {}
  table.insert(VRFW.list_rows_queue, hide_view_model_row)
end
