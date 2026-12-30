-- The Active team and Personal Teams tiles' shared part: a team set (or a saved team template) read as panel data, mirrored
-- onto its tile's member rows, row leader and team record by the part's script (CMND_VICTORYROADDELUXE_BATTLE_BAY_*).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_active_team = VictoryRoadDeluxe.battle_bay_active_team or {}
do
  local B = VictoryRoadDeluxe.battle_bay_active_team
  B.MIRROR = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_ACTIVE_TEAM_MIRROR@
  B.DOCK_LIST = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_PERSONAL_DOCKS@
  B.DOCK_READY = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_PERSONAL_DOCK_READY@
  B.RUN_SET = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_RUN_SET@
  B.TILE_RUNS = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TILE_RUNS@
  B.TILE_PLAYS = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TILE_PLAYS@
  B.TILE_SIDE = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TILE_SIDE@
  B.TILE_DECIDE = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TILE_DECIDE@
  B.SIDE_NONE, B.SIDE_RIVAL = 0, 2                      -- the answers of TILE_SIDE this file reads
  B.SYNC = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_ACTIVE_TEAM_SYNC@
  B.PAGE_HIDE = @crc:CMND_VRFW_BB_PAGE_HIDE@
  B.VS_SET = @crc:CMND_GET_VS_USE_TEAM_SET@
  B.MEMBER = @crc:CMND_REJECT_ALIGN_HUMAN@ --[[team set member (set, team type, i, 0 handle / 1 position)]]
  B.SET_INFO = @crc:CMND_GET_TEAM_SET_INFO@ --[[(set, team type, field, …)]]
  B.RUN_OWNER = "VictoryRoadDeluxe.battle_bay."         -- + mode: the owner of the template that mode's running run plays
  B.MATCH_OWNER = "VictoryRoadDeluxe.battle_bay_match"  -- the owner of a template picked on the grid, until a run keeps it
  B.RIVAL_OWNER = "VictoryRoadDeluxe.battle_bay_rival"  -- the owner of the template the rival's side of a free match plays
  B.runs = {}                   -- tile team -> the template a running run plays on it (battle_bay_personal_runs_hold)
  B.page = 0                    -- the shown page of the Personal Teams section (0-based)
  B.TEAM_TYPE = 0               -- the 11-a-side team of a team set
  B.MEMBERS = 29                -- member indexes of a team set (the team dock's 29 slots)
  B.TACTICS = 4                 -- tactics slots of a team set (the fourth: VRFW's fourth tactic slot)
  B.STATUS_CARD = 4             -- the character status field of a player's chara_param
  B.FIELD_FORMATION, B.FIELD_EMBLEM, B.FIELD_NAME, B.FIELD_UNIFORM, B.FIELD_CAPTAIN, B.FIELD_TACTIC = 4, 5, 6, 7, 8, 9

  -- The logger is created on the first call.
  function VictoryRoadDeluxe.battle_bay_active_team_log(...)
    B.logger = B.logger or VRFW.logger.new("VictoryRoadDeluxe.battle_bay_active_team")
    B.logger(...)
  end

  -- The Personal Teams tiles ({ team, set } in tile order) and the Active team tile's team id, asked once.
  function VictoryRoadDeluxe.battle_bay_tiles()
    if B.docks == nil then
      local list, active = VRFW.host.command(B.DOCK_LIST)
      if type(list) ~= "string" then
        VictoryRoadDeluxe.battle_bay_active_team_log("no tile list: the scripts were busy")
        return nil
      end
      B.docks = {}
      -- a tile with no team dock has set -1 and shows only saved team templates
      for team, set in list:gmatch("(%d+):(%-?%d+)") do
        B.docks[#B.docks + 1] = { team = tonumber(team), set = tonumber(set) }
      end
      B.TEAM = type(active) == "number" and active or 0
    end
    return B.docks
  end

  -- Reads a team set (none = the active one) as panel data.
  function VictoryRoadDeluxe.battle_bay_active_team_read(from)
    local slots = VRFW.team_slots()
    local set = from or VRFW.host.command(B.VS_SET)
    if type(set) ~= "number" or set < 0 then
      return nil, "no active team set (CMND_GET_VS_USE_TEAM_SET " .. tostring(set) .. ")"
    end
    local d = { set = set, lineup = {}, members = {}, captain = 0, tactics = {}, name = "" }
    local parts = {}
    for k = 0, B.MEMBERS - 1 do
      local has, hdl = VRFW.host.command(B.MEMBER, set, B.TEAM_TYPE, k, 0)
      if has and type(hdl) == "number" and hdl ~= 0 then
        local hasp, pos = VRFW.host.command(B.MEMBER, set, B.TEAM_TYPE, k, 1)
        if hasp and type(pos) == "number" and pos >= 0 and pos <= slots.COACH_SLOT and d.members[pos] == nil then
          d.members[pos] = VRFW.ids.unsigned(hdl)
        end
        if hasp and type(pos) == "number" and pos >= 0 and pos <= slots.LAST_MANAGER_SLOT and d.lineup[pos] == nil then
          local card = VRFW.ids.unsigned(VRFW.host.command(VRFW.commands.CHARA_STATUS, hdl, B.STATUS_CARD)) or 0
          if card ~= 0 then
            d.lineup[pos] = card
            parts[#parts + 1] = string.format("%d:%.0f", pos, card)
            local hask, captain = VRFW.host.command(B.SET_INFO, set, B.TEAM_TYPE, B.FIELD_CAPTAIN, hdl)
            if hask and captain == true then
              d.captain = card
            end
          end
        end
      end
    end
    if #parts == 0 then
      return nil, "the team set " .. set .. " has no players"
    end
    local hasf, formation = VRFW.host.command(B.SET_INFO, set, B.TEAM_TYPE, B.FIELD_FORMATION)
    if hasf and type(formation) == "number" and formation ~= 0 then
      d.formation = formation
    end
    local hase, emblem = VRFW.host.command(B.SET_INFO, set, B.TEAM_TYPE, B.FIELD_EMBLEM, 0)
    if hase and type(emblem) == "number" and emblem ~= 0 then
      d.emblem = emblem
    end
    local hasu, uniform = VRFW.host.command(B.SET_INFO, set, B.TEAM_TYPE, B.FIELD_UNIFORM)
    if hasu and type(uniform) == "number" and uniform ~= 0 then
      d.uniform = uniform
    end
    local hasn, name = VRFW.host.command(B.SET_INFO, set, B.TEAM_TYPE, B.FIELD_NAME)
    if hasn and type(name) == "string" then
      d.name = name
    end
    for i = 0, B.TACTICS - 1 do
      local hast, tactic = VRFW.host.command(B.SET_INFO, set, B.TEAM_TYPE, B.FIELD_TACTIC, i)
      d.tactics[i] = (hast and type(tactic) == "number") and tactic or 0
    end
    d.text = table.concat(parts, ",")
    return d
  end

  -- Mirrors the active team onto the Active team tile (and its kit and name onto the Draft team) when it changed.
  function VictoryRoadDeluxe.battle_bay_active_team_sync(why)
    local d, err = VictoryRoadDeluxe.battle_bay_active_team_read()
    if not d then
      if B.read_error ~= err then
        B.read_error = err
        VictoryRoadDeluxe.battle_bay_active_team_log("not read (" .. tostring(why) .. "): " .. tostring(err))
      end
      return nil
    end
    B.read_error = nil
    local key = string.format("%s|%.0f|%d|%.0f|%.0f|%s", d.text, d.captain, d.set, d.emblem or 0, d.uniform or 0, d.name)
    if B.sent ~= key then
      local ok, done, note = VRFW.host.try_command(B.MIRROR, d.captain, d.text, d.set, d.emblem or 0, d.uniform or 0, d.name)
      if ok and done == true then
        B.sent = key
      end
      VictoryRoadDeluxe.battle_bay_active_team_log("mirror (" .. tostring(why) .. "): team set " .. d.set .. ", " .. tostring(note or done) ..
        (ok and "" or " (the scripts were busy: again next time)"))
    end
    B.data = d
    return d
  end

  -- A saved team template as panel data (the shape of battle_bay_active_team_read); nil when it is empty or unread.
  function VictoryRoadDeluxe.battle_bay_template_read(t)
    local card = VRFW.team_templates.card(t)
    if type(card) ~= "table" or type(card.lineup) ~= "table" or next(card.lineup) == nil then
      return nil
    end
    local slots = VRFW.team_slots()
    local d = { set = card.set or -1, template = t, lineup = {}, members = {}, captain = VRFW.ids.unsigned(card.captain_card) or 0,
      tactics = {}, name = type(card.name) == "string" and card.name or "" }
    local parts = {}
    for pos, id in pairs(card.lineup) do
      d.lineup[pos] = id
      parts[#parts + 1] = string.format("%d:%.0f", pos, id)
    end
    table.sort(parts)
    d.text = table.concat(parts, ",")
    for i = 0, B.TACTICS - 1 do
      d.tactics[i] = type(card.tactics) == "table" and card.tactics[i + 1] or 0
    end
    -- every member's live character by position, the coach included (the line-up holds the players only)
    for _, member in ipairs(card.members or {}) do
      if member.position <= slots.COACH_SLOT and d.members[member.position] == nil then
        d.members[member.position] = member.handle
      end
    end
    d.formation = (type(card.formation) == "number" and card.formation ~= 0) and card.formation or nil
    d.emblem = (type(card.emblem) == "number" and card.emblem ~= 0) and card.emblem or nil
    d.uniform = (type(card.uniform) == "number" and card.uniform ~= 0) and card.uniform or nil
    B.card_logged = B.card_logged or {}
    if not B.card_logged[t] then
      B.card_logged[t] = true
      VictoryRoadDeluxe.battle_bay_active_team_log(string.format("template %d: set %s, formation %s, emblem %s, kit %s, captain %s, name %q, lineup %s",
        t, tostring(d.set), VRFW.ids.hex_text(d.formation or 0), VRFW.ids.hex_text(d.emblem or 0),
        VRFW.ids.hex_text(d.uniform or 0), VRFW.ids.hex_text(d.captain), d.name, d.text))
    end
    return d
  end

  -- Whether a team can be lined up: every starter place filled.
  function VictoryRoadDeluxe.battle_bay_template_fields(d)
    if d == nil then
      return false
    end
    for pos = 0, VRFW.team_slots().STARTER_COUNT - 1 do
      if d.lineup[pos] == nil then
        return false
      end
    end
    return true
  end

  -- The templates the Personal Teams section offers, in the template service's order: the ones with every starter place
  -- filled, except the `skip` ones, as { template, panel data }; nil when templates cannot be used now.
  function VictoryRoadDeluxe.battle_bay_personal_templates(skip)
    if VRFW.team_templates.info() ~= true then
      return nil
    end
    local offered = {}
    for _, t in ipairs(VRFW.team_templates.list()) do
      local d = not skip[t] and VictoryRoadDeluxe.battle_bay_template_read(t) or nil
      if VictoryRoadDeluxe.battle_bay_template_fields(d) then
        offered[#offered + 1] = { template = t, data = d }
      end
    end
    return offered
  end

  -- Keeps the template each running run plays (Campaign, Tournament, League) in a dock and points its tile at it; the
  -- templates no run plays are let go.
  function VictoryRoadDeluxe.battle_bay_personal_runs_hold(why)
    local list = VRFW.host.command(B.TILE_RUNS)
    if type(list) ~= "string" then
      VictoryRoadDeluxe.battle_bay_active_team_log("runs (" .. tostring(why) .. "): not read, the kept templates stay")
      return
    end
    B.runs = {}
    for mode, team, t in list:gmatch("(%a+):(%d+):(%d+)") do
      local owner = B.RUN_OWNER .. mode
      team, t = tonumber(team), tonumber(t)
      if team == 0 then
        VRFW.team_templates.let_go(owner)
      else
        -- the run's tile shows its template even when the dock is refused now (the next opening asks again)
        B.runs[team] = t
        local set, code = VRFW.team_templates.use(t, owner)
        local kept = type(set) == "number" and VRFW.host.command(B.TILE_PLAYS, team, set, t) == true
        VictoryRoadDeluxe.battle_bay_active_team_log(string.format("%s (%s): template %d %s", mode, tostring(why), t,
          kept and "kept in team set " .. set or "not kept (code " .. tostring(code) .. ")"))
      end
    end
    -- last, so a template the grid picked for a run that started since stays in its dock
    VRFW.team_templates.let_go(B.MATCH_OWNER)
    VRFW.team_templates.let_go(B.RIVAL_OWNER)
  end

  -- The Personal Teams tiles that turn with the pages: a tile a running run plays shows its team on every page.
  function VictoryRoadDeluxe.battle_bay_personal_free_tiles()
    local free = 0
    for _, e in ipairs(B.docks or {}) do
      free = free + (B.runs[e.team] == nil and 1 or 0)
    end
    return free
  end

  -- Mirrors the templates of the shown page onto the Personal Teams tiles; a tile whose team has no 11 starters and
  -- the active team's are hidden, the tile of a running run never for its starters.
  -- `keep` reuses the templates listed when the section opened (a page turn), else they are listed again.
  function VictoryRoadDeluxe.battle_bay_personal_docks_sync(why, keep)
    local docks = VictoryRoadDeluxe.battle_bay_tiles()
    if docks == nil then
      return 0
    end
    B.dock_data, B.dock_sent, B.tile_template = {}, B.dock_sent or {}, {}
    local active_set = VRFW.host.command(B.VS_SET)
    local usable = VRFW.team_templates.info() == true
    local active = usable and VRFW.team_templates.of_dock(active_set) or active_set
    if not keep then
      local skip = { [active or -1] = true }
      for _, t in pairs(B.runs) do
        skip[t] = true
      end
      B.offered = usable and VictoryRoadDeluxe.battle_bay_personal_templates(skip) or nil
    end
    local offered = B.offered
    local shown = 0
    local next_entry = B.page * VictoryRoadDeluxe.battle_bay_personal_free_tiles()
    for _, e in ipairs(docks) do
      local t, d
      if offered == nil then
        -- without usable templates (the first slot, the story) each tile shows the dock it plays and a tile with no dock is hidden
        if e.set >= 0 then
          t, d = e.set, VictoryRoadDeluxe.battle_bay_active_team_read(e.set)
        end
      elseif B.runs[e.team] ~= nil then
        t = B.runs[e.team]
        d = VictoryRoadDeluxe.battle_bay_template_read(t)
      else
        next_entry = next_entry + 1
        local entry = offered[next_entry]
        if entry ~= nil then
          t, d = entry.template, entry.data
        end
      end
      local ready = VictoryRoadDeluxe.battle_bay_template_fields(d)
      B.dock_data[e.team] = d
      B.tile_template[e.team] = (offered ~= nil and d ~= nil) and t or nil
      VRFW.host.command(B.DOCK_READY, e.team, ready and 1 or 0)
      if d ~= nil then
        local key = string.format("%d|%s|%.0f|%.0f|%.0f|%s", t, d.text, d.captain, d.emblem or 0, d.uniform or 0, d.name)
        if B.dock_sent[e.team] ~= key then
          local ok, done = VRFW.host.try_command(B.MIRROR, d.captain, d.text, d.set, d.emblem or 0, d.uniform or 0, d.name, e.team)
          if ok and done == true then
            B.dock_sent[e.team] = key
          end
        end
      end
      local show = d ~= nil and t ~= active and (ready or B.runs[e.team] ~= nil)
      VRFW.host.command(B.PAGE_HIDE, e.team, show and 0 or 1)
      shown = shown + (show and 1 or 0)
    end
    VRFW.host.command(B.PAGE_HIDE, B.TEAM, 0)
    VictoryRoadDeluxe.battle_bay_active_team_log("personal teams (" .. tostring(why) .. "): page " .. (B.page + 1) .. ", " .. shown ..
      " of " .. #docks .. " shown")
    return shown
  end

  -- The players wear the sets of team set `set` (nil = the active team's again): a Personal Teams tile plays one of the
  -- player's teams without making it the active team (VRFW.team_loadout.play; player sets phase 5).
  function VictoryRoadDeluxe.battle_bay_play_sets(set, why)
    local TL = VRFW.team_loadout
    if TL == nil then
      return
    end
    local ok, err = pcall(TL.play, set, why)
    if not ok then
      VictoryRoadDeluxe.battle_bay_active_team_log("sets of team set " .. tostring(set) .. " not worn: " .. tostring(err))
    end
  end

  -- The players wear the sets of the team the Campaign's fields name now (a Personal Teams tile's), else the active team's.
  function VictoryRoadDeluxe.battle_bay_play_run_sets(why)
    local set = VRFW.host.command(B.RUN_SET)
    VictoryRoadDeluxe.battle_bay_play_sets((type(set) == "number" and set >= 0) and set or nil, why)
  end

  -- Plays the template of a picked Personal Teams tile: it is put in a dock, kept there for the player's side or the
  -- `rival`'s, and the tile plays that team set. Answers false when the pick is refused (the template cannot be lined up
  -- or the template service refused it).
  function VictoryRoadDeluxe.battle_bay_personal_pick(team, rival)
    local t = B.tile_template ~= nil and B.tile_template[team] or nil
    if t == nil then
      return true
    end
    if not VictoryRoadDeluxe.battle_bay_template_fields(B.dock_data[team]) then
      VictoryRoadDeluxe.battle_bay_active_team_log("template " .. t .. " not selectable: it has no 11 starters")
      return false
    end
    local set, code = VRFW.team_templates.use(t, rival and B.RIVAL_OWNER or B.MATCH_OWNER)
    if type(set) ~= "number" then
      VictoryRoadDeluxe.battle_bay_active_team_log("template " .. t .. " refused by the template service (code " .. tostring(code) .. ")")
      return false
    end
    if VRFW.host.command(B.TILE_PLAYS, team, set, t) ~= true then
      VictoryRoadDeluxe.battle_bay_active_team_log("template " .. t .. ": its tile was not pointed at team set " .. set)
      return false
    end
    B.dock_data[team].set = set
    VictoryRoadDeluxe.battle_bay_active_team_log("template " .. t .. " picked: team set " .. set)
    return true
  end
end
