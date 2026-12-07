-- lua_patch.scope: used
-- The pre-match formation screen's fourth tactic plate (docs/framework/fourth-tactic.md). Retail SetupTacticsLayer draws
-- plate 3 as the super tactic. While the match plays four special tactics (CMND_VRFW_FOURTH_TACTIC) plate 3 is drawn as
-- plates 0..2 are: the match team's special tactic of slot 3, its name, the special base, its icon.
if VRFW.host ~= nil and VRFW.host.script() ~= nil then
  local STEM = VRFW.host.script()
  local ID = "VRFW.fourth_tactic"
  local SLOT = 3
  local K = {
    STATE = VRFW.commands.VRFW_FOURTH_TACTIC,                  -- () -> plays, usable
    SLOT_TACTIC = VRFW.commands.MATCH_SPECIAL_TACTIC,          -- (match team, slot, 0) -> has, the special tactic id
    INFO = VRFW.commands.GET_SPECIAL_TACTICS_INFO,             -- (tactic, 1 name text id / 5 icon sprite) -> ok, value
    TEXT_OF_ID = VRFW.commands.TEXT_OF_ID,                     -- (text id, 0) -> text
    TEXT = VRFW.commands.SET_MENU_TEXT_STRING,                 -- (layer, text node, string, instance)
    NODE = VRFW.commands.NODE_VISIBLE,                         -- (layer, node, visible, instance)
    MESH = VRFW.commands.SET_MESH_VISIBLE,                     -- (layer, mesh, visible, instance)
    SPRITE = VRFW.commands.SET_SPRITE,                         -- (layer, atlas, sprite, mesh, 0, instance)
    NAME = VRFW.crc32("_text_cmd01"),
    BASES = { VRFW.crc32("_pos_base01"), VRFW.crc32("_pos_base02"), VRFW.crc32("_pos_base03") },
    RECAST = VRFW.crc32("_pos_recast01"),
    GREY = VRFW.crc32("_cmd_base_t_grayout01"),
    ICON_NODE = VRFW.crc32("_icon_tactics_dmy01"),
    ICON_MESH = VRFW.crc32("icon_tactics_dmy01"),
    ICON_ATLAS = VRFW.crc32("#/menu/200_icon/13_icon_tactics/icon_tactics.g4tx"),
  }

  -- The match team's special tactic of slot 3 (0 = none).
  local function slot_tactic(team)
    local has, tactic = VRFW.host.command(K.SLOT_TACTIC, team, SLOT, 0)
    if has ~= true or type(tactic) ~= "number" then
      return 0
    end
    return tactic
  end

  -- Retail SetupTacticsLayer's special tactic branch for plate 3.
  local function draw(layer, tactic)
    local name = ""
    if tactic ~= 0 then
      local ok, text_id = VRFW.host.command(K.INFO, tactic, 1)
      if ok == true then
        name = VRFW.host.command(K.TEXT_OF_ID, text_id, 0) or ""
      end
    end
    VRFW.host.menu_command(K.TEXT, layer, K.NAME, name, SLOT)
    for _, base in ipairs(K.BASES) do
      VRFW.host.menu_command(K.NODE, layer, base, false, SLOT)
    end
    if tactic ~= 0 then
      VRFW.host.menu_command(K.NODE, layer, K.BASES[1], true, SLOT)
    end
    VRFW.host.menu_command(K.NODE, layer, K.RECAST, false, SLOT)
    VRFW.host.menu_command(K.MESH, layer, K.GREY, false, SLOT)
    local ok, icon = false, nil
    if tactic ~= 0 then
      ok, icon = VRFW.host.command(K.INFO, tactic, 5)
    end
    if ok ~= true or not icon then
      VRFW.host.menu_command(K.MESH, layer, K.ICON_NODE, false, SLOT)
    else
      VRFW.host.menu_command(K.MESH, layer, K.ICON_NODE, true, SLOT)
      VRFW.host.menu_command(K.SPRITE, layer, K.ICON_ATLAS, icon, K.ICON_MESH, 0, SLOT)
    end
  end

  VRFW.host.on(STEM, "SetupTacticsLayer", { id = ID, phase = "around", fn = function(nxt, layer, index, side, ...)
    if index ~= SLOT or VRFW.host.command(K.STATE) ~= true then
      return nxt(layer, index, side, ...)
    end
    local host = VRFW.host.hosts[STEM]
    local teams = host ~= nil and host.L.t or nil
    local table_id = type(GetTeamTableId) == "function" and GetTeamTableId(side) or nil
    local row = type(teams) == "table" and table_id ~= nil and teams[table_id] or nil
    if type(row) ~= "table" or type(row.teamNo) ~= "number" then
      return nxt(layer, index, side, ...)
    end
    draw(layer, slot_tactic(row.teamNo))
  end })
end
