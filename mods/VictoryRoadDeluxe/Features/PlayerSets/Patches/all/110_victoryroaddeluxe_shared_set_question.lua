-- lua_patch.scope: used
-- A set two or more teams play (docs/plans/mods/victoryroaddeluxe-player-sets.md, owner 2026-12-09): when a screen
-- that edits the team in use's players closes and such a set changed, the screen it went back to asks «change in all
-- teams or make a copy?» (VRFW.team_loadout.edit_screen). SCREENS names the edit screens and the screens they open
-- from, so the loader runs this file in them.
local SCREENS = {
  edit = { "victoryroaddeluxe_skill_board_menu", "equip_menu", "victoryroaddeluxe_training_menu" },
  back = { "team_dock_formation_menu", "soccer_team_dock_menu" },
}

-- Hooks only (VRFW.host.on is safe at load): nothing runs before the screens' own callbacks.
local TL = VRFW.team_loadout
if type(TL) == "table" and type(TL.edit_screen) == "function" then
  for _, stem in ipairs(SCREENS.edit) do
    TL.edit_screen(stem, SCREENS.back)
  end
end
