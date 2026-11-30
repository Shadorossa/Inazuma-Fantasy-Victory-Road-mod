-- lua_patch.scope: every (hides the upgrade row at load)
-- Rarity upgrades are closed (no rarities, owner 2026-11-28); the graft victoryroaddeluxe_no_rarities_menus closes them
-- in the spirit and summon menus.

-- Hides the «Upgrade» row of a player's command window on the team dock through the framework's list rows.
local function hide_upgrade_row(Rows)
  Rows.hide(Rows.PLAYER_COMMANDS, { id = "VictoryRoadDeluxe.rarity_upgrade", row = Rows.PLAYER_COMMAND.RARITY_UP })
end

if VRFW.list_rows ~= nil and VRFW.list_rows.hide ~= nil then
  hide_upgrade_row(VRFW.list_rows)
else
  VRFW.list_rows_queue = VRFW.list_rows_queue or {}
  table.insert(VRFW.list_rows_queue, hide_upgrade_row)
end
