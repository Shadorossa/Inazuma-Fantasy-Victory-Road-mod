-- Team dock: the windows of the «Export | Import» row (BasicQOL.team_file.export / import, run by the row's decide) on
-- the shown team; the windows themselves are BasicQOL.team_file_flow's (Patches/all/500_basicqol_team_file_flow.lua).
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if VRFW.host ~= nil and BasicQOL.team_file == nil then
  local F = { screen = "soccer_team_dock_menu" }   -- the team dock
  --- The team file windows of the team dock.
  BasicQOL.team_file = F

  -- The shown team as a team file target (the game script's own local team set).
  local function shown_team()
    local host = VRFW.host.hosts ~= nil and VRFW.host.hosts[F.screen] or nil
    return { set = host ~= nil and host.L ~= nil and host.L.n5 or nil }
  end

  --- Writes the shown team to a file (where the player picks it in the save dialog) and tells the player where it went.
  function F.export()
    return BasicQOL.team_file_flow.export(shown_team(), true)
  end

  -- The listed team file the player takes, offered newest first with one question each; nil when none is taken.
  local function chosen_from_list()
    local Flow = BasicQOL.team_file_flow
    local files, folder = Flow.files()
    if #files == 0 then
      VRFW.question.notice(Flow.text("import_none", folder))
      return nil
    end
    for k, entry in ipairs(files) do
      if VRFW.question.ask(Flow.text("import_ask", k, #files, entry.label)) then
        return entry.index
      end
    end
    return nil
  end

  --- Writes a team file into the shown team (picked in the open dialog, or from the game's list without one); true when
  --- the team changed. Only the places are taken: each placed card keeps the importer's own build, moves and the rest.
  function F.import()
    local Flow = BasicQOL.team_file_flow
    local target = shown_team()
    local _, area, _, ext = Flow.name(target)
    local result, ticket = VRFW.file_pick.open({ area = area, ext = ext, title = Flow.text("import_title") })
    if result == "cancelled" then return false end
    local chosen = -1
    if result ~= "picked" then
      ticket = nil
      chosen = chosen_from_list()
      if chosen == nil then return false end
    end
    return Flow.import(target, chosen, ticket)
  end
end
