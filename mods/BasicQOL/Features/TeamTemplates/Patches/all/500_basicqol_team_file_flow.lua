-- lua_patch.scope: lazy
-- Team files (.vrtm, VRFW.share kind "team") from a menu: the windows of an export and of an import of one team, the
-- team dock's shown team ({ set = team set }) or a template of the template bank ({ template = number }, docked or not).
-- The team dock's «Export | Import» row and the template bank's «File» list run them inside their menu coroutine
-- (docs/mods/basicqol.md B4; the commands: Features/TeamTemplates/team_file.toml).
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.team_file_flow == nil then
  -- Lines of names under the skipped notice's first line: the game's general window holds 7.
  local SKIPPED_LINES = 6
  local Flow = {}
  --- The team file windows of an export and an import.
  BasicQOL.team_file_flow = Flow

  local function log(...)
    Flow.log = Flow.log or VRFW.logger.new("BasicQOL team file")
    Flow.log(...)
  end

  -- The id of command `name` of the team file script.
  local function command(name)
    return VRFW.crc32("CMND_BASICQOL_TEAM_FILE_" .. name)
  end

  --- The text of team file row `key` (basicqol_team_file_<key>) with its {1}, {2}... filled with the values.
  function Flow.text(key, ...)
    return VRFW.text_fold.fill_template(VRFW.host.text("basicqol_team_file_" .. key), ...)
  end
  local text = Flow.text

  --- True when the target's team has no member and no name.
  function Flow.empty(target)
    return VRFW.host.command(command("EMPTY"), target.set, target.template) == true
  end

  --- The target's team name, the area its files go to, the folder the player sees and the extension of team files.
  function Flow.name(target)
    return VRFW.host.command(command("NAME"), target.set, target.template)
  end

  --- What each member of the target's team carries in it (VRFW.team_loadout): { [charaStHdl] = record }. A docked team
  --- gives its current values; a stored template the records its stable key keeps.
  function Flow.records(target)
    local TL = VRFW.team_loadout
    if TL == nil then return {} end
    if target.template == nil then return TL.records_of(target.set) end
    local card = BasicQOL.template_cards.read(target.template)
    if card == nil then return {} end
    if card.set ~= nil then return TL.records_of(card.set) end
    local handles = {}
    for _, member in ipairs(card.members) do handles[#handles + 1] = member.handle end
    return TL.kept_records(VRFW.host.command(VRFW.crc32("CMND_BASICQOL_TEMPLATE_KEY"), target.template), handles)
  end

  --- Writes the target's team to a team file and tells the player where it went; true when written. With `pick` the
  --- player picks the place in the save dialog, else the file goes into the team area under the team's name (a new
  --- name each time: an existing file is never overwritten).
  function Flow.export(target, pick)
    if Flow.empty(target) then
      VRFW.question.notice(text("export_empty"))
      return false
    end
    local name, area, folder, ext = Flow.name(target)
    local ticket = nil
    if pick then
      local result, picked = VRFW.file_pick.save({ area = area, name = name, ext = ext, title = text("export_title") })
      if result == "cancelled" then return false end
      ticket = result == "picked" and picked or nil
    end
    local TL = VRFW.team_loadout
    local loadouts = TL ~= nil and TL.pack(Flow.records(target)) or nil
    local ok, file, written_area = VRFW.host.command(command("EXPORT"), target.set, ticket, loadouts, target.template)
    if ok ~= true then
      log("export refused:", tostring(file))
      VRFW.question.notice(text("export_fail"))
      return false
    end
    local shown = written_area ~= nil and (tostring(folder) .. "/" .. tostring(file)) or tostring(file)
    VRFW.question.notice(text("export_done", shown))
    return true
  end

  --- Imports team file `chosen` (a listed index, -1 with an open `ticket`) into the target's team, with the file's
  --- checks and notices; true when the team changed. Only the places are taken: each placed card keeps the importer's
  --- own build, moves and the rest.
  function Flow.import(target, chosen, ticket)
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
    if not Flow.empty(target) and not VRFW.question.ask(text("import_overwrite", tostring(team_name or ""))) then
      return false
    end
    local ok, placed, skipped, skipped_names, kept, not_applied, design_notice =
      VRFW.host.command(command("APPLY"), chosen, target.set, ticket, target.template)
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
        -- a member info notice names the members at its {1} (VRFW share_member_info schema, `not_applied`)
        local names = VRFW.question.list(notice.names, SKIPPED_LINES)
        VRFW.question.notice(VRFW.text_fold.fill_template(VRFW.host.text(notice.text), names))
      end
    end
    -- the file's kit design the team could not wear (a kit not in this game, or the designs list full)
    if type(design_notice) == "string" then
      VRFW.question.notice(VRFW.host.text(design_notice))
    end
    return true
  end

  --- The team files of the team area, newest first: { { index, label = «name · date» } } and the folder the player sees.
  function Flow.files()
    local count, folder = VRFW.host.command(command("LIST"))
    local out = {}
    for index = 0, (type(count) == "number" and count or 0) - 1 do
      local _, label = VRFW.host.command(command("ENTRY"), index)
      out[#out + 1] = { index = index, label = tostring(label or "") }
    end
    return out, tostring(folder or "")
  end
end
