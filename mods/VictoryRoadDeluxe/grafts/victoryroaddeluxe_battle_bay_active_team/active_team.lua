-- The Battle Bay grids' part: the Personal Teams section's pages, a picked Personal Teams tile's template, and the team panel
-- of a tile drawn from its team (formation, tactics, crest and name) instead of its placeholder members.
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_active_team = VictoryRoadDeluxe.battle_bay_active_team or {}
do
  local B = VictoryRoadDeluxe.battle_bay_active_team
  B.LEFT = @crc:team00_01_chara_card_left@
  B.RIGHT = @crc:team00_01_chara_card_right@
  B.FORMATION_LEFT = @crc:vs01_46_enjoy_team_select_formation_frame_left@
  B.FORMATION_RIGHT = @crc:vs01_46_enjoy_team_select_formation_frame_right@
  B.TACTICS_LEFT = @crc:soccer08_12_tactics_cmd_left@
  B.TACTICS_RIGHT = @crc:soccer08_12_tactics_cmd_right@
  B.CREST_LEFT = @crc:vs01_44_enjoy_team_select_backbelt@
  B.CREST_RIGHT = @crc:vs01_45_enjoy_team_select_backbelt@
  B.NAME_LEFT, B.NAME_RIGHT = @crc:vs01_44_p1_enjoy_team_select_teamInfo@, @crc:vs01_45_p1_enjoy_team_select_teamInfo@
  B.NAME_TEXT_LEFT, B.NAME_TEXT_RIGHT = @crc:_text_team_name01@, @crc:_text_team_name02@
  B.CREST_MESH, B.CREST_PART = @crc:_enjoy_back_emblem01@, @crc:enjoy_back_emblem01@
  B.CARD_MARKS = { @crc:_icon_card02@, @crc:_icon_lock02@ }
  B.CARDS = 11
  B.PANEL_MEMBERS = 16          -- the team members the retail panel reads (GetTeamMemberInfo)
  B.TEAM_LEVEL = 4              -- CMND TEAM_INFO field: the team's level
  B.MEMBER_EXTRA = 12           -- CMND TEAM_MEMBER field the card setup takes
  B.FORMATION_BITS = 6          -- CMND_GET_SOCCER_FORMATION_INFO field: a place's card bits
  B.FORMATION_SCALE = 0.8
  B.FORMATION_INFO = @crc:CMND_GET_SOCCER_FORMATION_INFO@
  B.VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@
  B.MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@
  B.LAYER_NUM = @crc:CMND_GET_CREATE_LAYER_NUM@
  B.TEXT = @crc:CMND_SET_MENU_TEXT_STRING@
  B.PAGE_REPEAT = @crc:CMND_VRFW_BB_PAGE_REPEAT@
  B.PAGE_PEEK = @crc:CMND_VRFW_BB_PAGE_PEEK@
  -- the pager's category key is "<mod>.<layout Id>", as PAGE_PEEK answers it
  B.SECTION = "VictoryRoadDeluxe.personal"
  B.PAGE_SLOT = @crc:CMND_VRFW_BB_PAGE_SLOT@
  B.GRID = @crc:vs01_43_enjoy_team_select_emblem_icon@
end

-- Mirrors the templates of the page a turn lands on, before the turn builds it; a page with no template shown is passed over.
function VictoryRoadDeluxe.battle_bay_personal_before_turn(d, mode)
  local B = VictoryRoadDeluxe.battle_bay_active_team
  if (B.pages or 1) <= 1 or VRFW.battle_bay_pages.p1slot >= 0 then
    return d
  end
  local step = d
  for _ = 1, B.pages do
    local key, page, kept = VRFW.host.command(B.PAGE_PEEK, step, mode)
    if key ~= B.SECTION or kept == true or type(page) ~= "number" or page == B.page then
      return step
    end
    B.page = page
    if VictoryRoadDeluxe.battle_bay_personal_docks_sync("page turned", true) > 0 then
      return step
    end
    step = step + (d < 0 and -1 or 1)
  end
  return d
end

-- Opens the section on page 1 with as many pages as the offered templates need on the tiles no running run plays.
function VictoryRoadDeluxe.battle_bay_personal_pages_open()
  local B = VictoryRoadDeluxe.battle_bay_active_team
  VictoryRoadDeluxe.battle_bay_personal_runs_hold("grid opened")
  B.page = 0
  local tiles = VictoryRoadDeluxe.battle_bay_personal_docks_sync("grid opened")
  local count = B.offered ~= nil and #B.offered or nil
  local free = VictoryRoadDeluxe.battle_bay_personal_free_tiles()
  B.pages = (count ~= nil and free > 0) and math.max(1, math.ceil(count / free)) or 1
  if B.pages > 1 then
    VRFW.battle_bay_pages.set_before_turn(VictoryRoadDeluxe.battle_bay_personal_before_turn)
  end
  VRFW.host.command(B.PAGE_REPEAT, B.SECTION, B.pages)
  VictoryRoadDeluxe.battle_bay_active_team_log("personal section: " .. tostring(count) .. " templates offered, " .. B.pages .. " page(s), " ..
    tostring(tiles) .. " tiles on page 1")
end

Wrap("VictoryRoadDeluxe.battle_bay_active_team", "OnInit", { around = function(init, ...)
  local ok, err = pcall(VictoryRoadDeluxe.battle_bay_personal_pages_open)
  if not ok then
    VictoryRoadDeluxe.battle_bay_active_team_log("personal templates error", tostring(err))
  end
  return init(...)
end })

-- Puts the team of the picked tile `team` in play; false when it is refused. A Personal Teams tile plays its template, and
-- the players wear that team's sets on the player's side only (a player has one set of them, on both sides of a match).
function VictoryRoadDeluxe.battle_bay_tile_picked(team, rival)
  local B = VictoryRoadDeluxe.battle_bay_active_team
  local tile = B.dock_data ~= nil and B.dock_data[team] or nil
  if tile ~= nil then
    local ok, picked = pcall(VictoryRoadDeluxe.battle_bay_personal_pick, team, rival)
    if not ok then
      VictoryRoadDeluxe.battle_bay_active_team_log("pick error", tostring(picked))
    end
    if not ok or picked ~= true then
      return false
    end
  end
  if not rival and tile ~= nil then
    VictoryRoadDeluxe.battle_bay_play_sets(tile.set, "battle bay tile")
  elseif not rival and team == B.TEAM then
    VictoryRoadDeluxe.battle_bay_play_sets(nil, "battle bay active team tile")
  end
  return true
end

-- A picked tile's team is put in play first. The free match grid only asks here (TILE_SIDE): the tile is then decided by
-- TILE_DECIDE; the Campaign's grid goes on as the game does.
Wrap("VictoryRoadDeluxe.battle_bay_active_team", "OnDecideFocus", { around = function(decide, a1, a2, ...)
  local B = VictoryRoadDeluxe.battle_bay_active_team
  if a1 == B.GRID then
    local side = VRFW.host.command(B.TILE_SIDE)
    local team = VRFW.host.command(B.PAGE_SLOT, a2)
    if type(team) == "number" and not VictoryRoadDeluxe.battle_bay_tile_picked(team, side == B.SIDE_RIVAL) then
      return
    end
    if type(side) == "number" and side ~= B.SIDE_NONE then
      if VRFW.host.command(B.TILE_DECIDE) ~= true then
        VictoryRoadDeluxe.battle_bay_active_team_log("the picked tile was not decided")
      end
      return
    end
  end
  return decide(a1, a2, ...)
end })

-- Hides the cards on the panel side that shows the tile (true or nil means the left side, the player's).
function VictoryRoadDeluxe.battle_bay_active_team_hide_cards(left)
  local B = VictoryRoadDeluxe.battle_bay_active_team
  local layer = left and B.LEFT or B.RIGHT
  for i = 0, B.CARDS - 1 do
    VRFW.host.menu_command(B.VISIBLE, layer, i, false)
  end
end

-- Whether the Draft screen holds the panel (graft victoryroaddeluxe_battle_bay_draft).
function VictoryRoadDeluxe.battle_bay_active_team_draft_holds()
  return type(VictoryRoadDeluxe.battle_bay_draft) == "table" and VictoryRoadDeluxe.battle_bay_draft.mode ~= nil
end

-- Whether `team` is a tile this graft draws.
function VictoryRoadDeluxe.battle_bay_active_team_draws_tile(team)
  local B = VictoryRoadDeluxe.battle_bay_active_team
  if VictoryRoadDeluxe.battle_bay_tiles() == nil then
    return false
  end
  return (team == B.TEAM or (B.dock_data ~= nil and B.dock_data[team] ~= nil)) and not VictoryRoadDeluxe.battle_bay_active_team_draft_holds()
end

-- A tile's team data for the panel (the active team mirrored onto the tile first); nil when it cannot be read.
function VictoryRoadDeluxe.battle_bay_active_team_panel(team)
  local B = VictoryRoadDeluxe.battle_bay_active_team
  if team ~= B.TEAM and B.dock_data ~= nil and B.dock_data[team] ~= nil then
    return B.dock_data[team]
  end
  local ok, d = pcall(VictoryRoadDeluxe.battle_bay_active_team_sync, "panel")
  if ok then
    return d
  end
  VictoryRoadDeluxe.battle_bay_active_team_log("panel error", tostring(d))
  return nil
end

-- Draws the formation of a tile's team on the panel through the retail card setup.
function VictoryRoadDeluxe.battle_bay_active_team_draw_formation(team, left, d)
  local B = VictoryRoadDeluxe.battle_bay_active_team
  local l1 = left and B.LEFT or B.RIGHT
  local l2 = left and B.FORMATION_LEFT or B.FORMATION_RIGHT
  local _, level = VRFW.host.command(VRFW.commands.TEAM_INFO, team, B.TEAM_LEVEL)
  level = level or 0
  VRFW.host.menu_command(B.VISIBLE, l2, 0, true)
  for i = 0, B.CARDS - 1 do
    VRFW.host.menu_command(B.VISIBLE, l1, i, false)
  end
  local shown = 0
  for i = 0, B.PANEL_MEMBERS - 1 do
    local ok, chara, pos, n4, flag = GetTeamMemberInfo(team, i)
    if ok and type(pos) == "number" and type(chara) == "number" and pos < B.CARDS and d.lineup[pos] ~= nil
      and d.lineup[pos] == VRFW.ids.unsigned(chara) then
      local okb, bits = VRFW.host.command(B.FORMATION_INFO, B.FORMATION_BITS, d.formation, pos)
      bits = okb and bits or 0
      local _, extra = VRFW.host.command(VRFW.commands.TEAM_MEMBER, team, pos, B.MEMBER_EXTRA)
      local drawn = VRFW.host.menu_command(VRFW.commands.FILL_PLAYER_CARD, l1, pos, chara, false, false, bits, 0, n4, flag, false, extra, level)
      VRFW.host.menu_command(B.VISIBLE, l1, pos, drawn)
      if drawn then
        shown = shown + 1
        for _, mark in ipairs(B.CARD_MARKS) do
          VRFW.host.menu_command(B.MESH_VISIBLE, l1, mark, false, pos)
        end
        SetupFormationIconPosition(l1, pos, d.formation, l2, B.FORMATION_SCALE)
      end
    end
  end
  if B.logged_panel ~= d.text then
    B.logged_panel = d.text
    VictoryRoadDeluxe.battle_bay_active_team_log(string.format("panel: team set %d, formation %s, %d of 11 starters drawn, captain %s",
      d.set, VRFW.ids.hex_text(d.formation), shown, VRFW.ids.hex_text(d.captain)))
  end
end

-- The panel data of a tile the graft draws (the Active team tile's last read, or its first).
function VictoryRoadDeluxe.battle_bay_active_team_tile(team)
  local B = VictoryRoadDeluxe.battle_bay_active_team
  if team == B.TEAM and B.data ~= nil then
    return B.data
  end
  return VictoryRoadDeluxe.battle_bay_active_team_panel(team)
end

Wrap("VictoryRoadDeluxe.battle_bay_active_team", "UpdateFormation", { around = function(formation, a1, a2, ...)
  if not VictoryRoadDeluxe.battle_bay_active_team_draws_tile(a1) then
    return formation(a1, a2, ...)
  end
  local d = VictoryRoadDeluxe.battle_bay_active_team_panel(a1)
  if d ~= nil and d.formation ~= nil then
    local ok, err = pcall(VictoryRoadDeluxe.battle_bay_active_team_draw_formation, a1, a2, d)
    if ok then
      return
    end
    VictoryRoadDeluxe.battle_bay_active_team_log("panel error", tostring(err))
  end
  -- no team to show: the retail panel without the placeholder cards
  local r = table.pack(formation(a1, a2, ...))
  local ok, err = pcall(VictoryRoadDeluxe.battle_bay_active_team_hide_cards, a2 ~= false)
  if not ok then
    VictoryRoadDeluxe.battle_bay_active_team_log("panel error", tostring(err))
  end
  return table.unpack(r, 1, r.n)
end })

Wrap("VictoryRoadDeluxe.battle_bay_active_team", "UpdateTacticsLayer", { around = function(tactics, a1, a2, ...)
  local B = VictoryRoadDeluxe.battle_bay_active_team
  if not VictoryRoadDeluxe.battle_bay_active_team_draws_tile(a1) then
    return tactics(a1, a2, ...)
  end
  local d = VictoryRoadDeluxe.battle_bay_active_team_tile(a1)
  if d == nil then
    return tactics(a1, a2, ...)
  end
  local ok, err = pcall(function()
    local l1 = a2 and B.TACTICS_LEFT or B.TACTICS_RIGHT
    local n = VRFW.host.menu_command(B.LAYER_NUM, l1) or 0
    for i = 0, n - 1 do
      VRFW.host.menu_command(B.VISIBLE, l1, i, true)
      UpdateTacticsCmdLayerInfo(l1, i, d.tactics[i] or 0)
    end
  end)
  if not ok then
    VictoryRoadDeluxe.battle_bay_active_team_log("tactics error", tostring(err))
    return tactics(a1, a2, ...)
  end
end })

Wrap("VictoryRoadDeluxe.battle_bay_active_team", "UpdateBackgroundIcon", { around = function(crest, a1, a2, ...)
  local B = VictoryRoadDeluxe.battle_bay_active_team
  if not VictoryRoadDeluxe.battle_bay_active_team_draws_tile(a1) then
    return crest(a1, a2, ...)
  end
  local d = VictoryRoadDeluxe.battle_bay_active_team_tile(a1)
  if d == nil or d.emblem == nil then
    return crest(a1, a2, ...)
  end
  local l1 = a2 and B.CREST_LEFT or B.CREST_RIGHT
  local ok = VRFW.host.try_menu_command(VRFW.commands.SET_ICON_TEXTURE, l1, 0, B.CREST_MESH, B.CREST_PART, d.emblem, 1)
  if not ok then
    VictoryRoadDeluxe.battle_bay_active_team_log("crest error")
    return crest(a1, a2, ...)
  end
end })

Wrap("VictoryRoadDeluxe.battle_bay_active_team", "UpdateTeamNameText", { around = function(team_name, a1, a2, ...)
  local B = VictoryRoadDeluxe.battle_bay_active_team
  local r = table.pack(team_name(a1, a2, ...))
  if VictoryRoadDeluxe.battle_bay_active_team_draws_tile(a1) then
    local d = VictoryRoadDeluxe.battle_bay_active_team_tile(a1)
    if d ~= nil and d.name ~= "" then
      VRFW.host.menu_command(B.TEXT, a2 and B.NAME_LEFT or B.NAME_RIGHT, a2 and B.NAME_TEXT_LEFT or B.NAME_TEXT_RIGHT, d.name)
    end
  end
  return table.unpack(r, 1, r.n)
end })

Wrap("VictoryRoadDeluxe.battle_bay_active_team", "SetupEmblemIcon", { around = function(icon, a1, a2, ...)
  if VictoryRoadDeluxe.battle_bay_active_team_draws_tile(a2) and a2 == VictoryRoadDeluxe.battle_bay_active_team.TEAM then
    local ok, err = pcall(VictoryRoadDeluxe.battle_bay_active_team_sync, "crest")
    if not ok then
      VictoryRoadDeluxe.battle_bay_active_team_log("crest sync error", tostring(err))
    end
  end
  return icon(a1, a2, ...)
end })
