-- Free match (soccer_vs_cpu_list_menu): the list of «Plantilla de equipo» (the team that plays) is BasicQOL's template
-- bank, opened to pick only, while the save has templates (docs/mods/basicqol.md B4). Without templates the game's list
-- opens as before.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if VRFW.host ~= nil and BasicQOL.free_match_templates == nil then
  -- the menu, and the menu whose button guide the bank writes: the top menu, until the rival screen names its own
  -- (Features/FreeMatch, 470_free_match_screen.lua)
  local PICK = { menu = VRFW.crc32("soccer_vs_cpu_list_menu"), guide_owner = VRFW.crc32("soccer_top_menu"),
    owner = "free_match" }
  --- Free match team list as the template bank: what it asks of BasicQOL.template_bank.pick_own_team.
  BasicQOL.free_match_templates = PICK

  VRFW.host.on("soccer_vs_cpu_list_menu", "OpenSubWinTeamDock", {id = "BasicQOL.free_match_templates", phase = "around",
    fn = function(retail, ...)
      if BasicQOL.template_bank.count() == nil then
        return retail(...)
      end
      BasicQOL.template_bank.pick_own_team(PICK)
    end})
end
