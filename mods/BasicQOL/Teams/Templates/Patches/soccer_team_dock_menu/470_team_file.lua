-- Team dock: the windows of the «Export | Import» row (BasicQOL.team_file.export / import, run by the row's decide).
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if VRFW.host ~= nil and BasicQOL.team_file == nil then
  -- Lines of names under the skipped notice's first line: the game's general window holds 7.
  local SKIPPED_LINES = 6
  local F = { screen = "soccer_team_dock_menu" }   -- the team dock
  --- The team file windows of the team dock.
  BasicQOL.team_file = F

  local function log(...)
    F.log = F.log or VRFW.logger.new("BasicQOL team file")
    F.log(...)
  end

  -- The id of command `name` of the team file script.
  local function command(name)
    return VRFW.crc32("CMND_BASICQOL_TEAM_FILE_" .. name)
  end

  -- The text of row id `id` with each %s replaced by the next of the given values.
  local function text_of(id, ...)
    local values, used = { ... }, 0
    local row = VRFW.host.command(VRFW.commands.TEXT_GET, VRFW.crc32(id))
    if type(row) ~= "string" then return id end
    row = row:gsub("%%s", function()
      used = used + 1
      return tostring(values[used] or "")
    end)
    return row
  end

  -- The text of this file's row `key` (basicqol_team_file_<key>) with each %s replaced by the next of the given values.
  local function text(key, ...)
    return text_of("basicqol_team_file_" .. key, ...)
  end

  -- The team set the dock shows (the game script's own local).
  local function shown_team_set()
    local host = VRFW.host.hosts ~= nil and VRFW.host.hosts[F.screen] or nil
    return host ~= nil and host.L ~= nil and host.L.n5 or nil
  end

  --- Writes the shown team to a file (where the player picks it in the save dialog) and tells the player where it went.
  function F.export()
    local set = shown_team_set()
    if VRFW.host.command(command("EMPTY"), set) == true then
      VRFW.question.notice(text("export_empty"))
      return false
    end
    local name, area, folder, ext = VRFW.host.command(command("NAME"), set)
    local result, ticket = VRFW.file_pick.save({ area = area, name = name, ext = ext, title = text("export_title") })
    if result == "cancelled" then return false end
    local TL = VRFW.team_loadout
    -- what each member carries in this team
    local loadouts = TL ~= nil and TL.pack(TL.records_of(set)) or nil
    local ok, file, written_area = VRFW.host.command(command("EXPORT"), set, result == "picked" and ticket or nil, loadouts)
    if ok ~= true then
      log("export refused:", tostring(file))
      VRFW.question.notice(text("export_fail"))
      return false
    end
    local shown = written_area ~= nil and (tostring(folder) .. "/" .. tostring(file)) or tostring(file)
    VRFW.question.notice(text("export_done", shown))
    return true
  end

  -- The listed team file the player takes, offered newest first with one question each; nil when none is taken.
  local function chosen_from_list()
    local count, folder = VRFW.host.command(command("LIST"))
    if type(count) ~= "number" or count < 1 then
      VRFW.question.notice(text("import_none", tostring(folder or "")))
      return nil
    end
    for index = 0, count - 1 do
      local _, label = VRFW.host.command(command("ENTRY"), index)
      if VRFW.question.ask(text("import_ask", index + 1, count, tostring(label or ""))) then
        return index
      end
    end
    return nil
  end

  --- Writes a team file into the shown team (picked in the open dialog, or from the game's list without one); true when
  --- the team changed. Only the places are taken: each placed card keeps the importer's own build, moves and the rest.
  function F.import()
    local set = shown_team_set()
    local _, area, _, ext = VRFW.host.command(command("NAME"), set)
    local result, ticket = VRFW.file_pick.open({ area = area, ext = ext, title = text("import_title") })
    if result == "cancelled" then return false end
    local chosen = -1
    if result ~= "picked" then
      ticket = nil
      chosen = chosen_from_list()
      if chosen == nil then return false end
    end
    local readable, checksum_ok, missing_mods, team_name, migrated = VRFW.host.command(command("CHECK"), chosen, ticket)
    if readable ~= true then
      log("import refused:", tostring(checksum_ok))
      VRFW.question.notice(text("import_fail"))
      return false
    end
    if migrated == true then
      VRFW.question.notice(text("import_migrated"))
      local sealed, why = VRFW.host.command(command("SEAL"), chosen, ticket)
      if sealed ~= true then log("seal failed:", tostring(why)) end
    elseif checksum_ok ~= true and not VRFW.question.ask(text("import_checksum")) then
      return false
    end
    if type(missing_mods) == "string" and missing_mods ~= "" then
      VRFW.question.notice(text("import_missing_mods", missing_mods))
    end
    if VRFW.host.command(command("EMPTY"), set) ~= true and not VRFW.question.ask(text("import_overwrite", tostring(team_name or ""))) then
      return false
    end
    local ok, placed, skipped, skipped_names, kept, not_applied = VRFW.host.command(command("APPLY"), chosen, set, ticket)
    if ok ~= true then
      log("import failed:", tostring(placed))
      VRFW.question.notice(text("import_fail"))
      return false
    end
    VRFW.question.notice(text("import_done", placed))
    if type(skipped) == "number" and skipped > 0 then
      local names = type(skipped_names) == "table" and skipped_names or { tostring(skipped_names) }
      VRFW.question.notice(text("import_skipped", VRFW.question.list(names, SKIPPED_LINES)))
    end
    if type(kept) == "number" and kept > 0 then
      VRFW.question.notice(text("import_kept", kept))
    end
    -- member information the importer's cards could not take (a card look his card has not unlocked), one notice per kind
    for _, notice in ipairs(type(not_applied) == "table" and not_applied or {}) do
      if type(notice) == "table" and type(notice.text) == "string" and type(notice.names) == "table" then
        VRFW.question.notice(text_of(notice.text, VRFW.question.list(notice.names, SKIPPED_LINES)))
      end
    end
    return true
  end
end
