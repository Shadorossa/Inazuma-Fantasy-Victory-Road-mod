-- lua_patch.scope: used
-- The opponents' list (opponent_team_menu) shows the fourth tactic of a team that carries one
-- (docs/framework/fourth-tactic.md): Features/Docks/Menus/tactic_rows.toml gives its tactics block a fourth plate, and
-- this file hides it for the others. With it the formation and kit blocks under the tactics stand one row lower.
if VRFW.host ~= nil then
  local FOURTH = 3
  local AXIS_Y = 1
  local K = {
    STATE = VRFW.commands.VRFW_FOURTH_TACTIC,         -- () -> plays, usable
    VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,        -- (layer, instance, on)
    POSITION = VRFW.commands.NODE_POSITION,           -- (layer, instance, node, axis, value)
    PLATE = VRFW.crc32("soccer08_12_tactics_cmd"),
    FRAME = VRFW.crc32("soccer11_02_formation_frame"),
    BLOCKS = { formation_y = VRFW.crc32("_atc_formation01"), uniform_y = VRFW.crc32("_atc_uniform01") },
  }

  VRFW.host.wrap_once("SetupTacticsLayer", "VRFW.tactic_rows", function(retail, slot, tactic, ...)
    retail(slot, tactic, ...)
    if slot ~= FOURTH then
      return
    end
    local _, usable = VRFW.host.command(K.STATE)
    local four = usable == true and type(tactic) == "number" and tactic ~= 0
    VRFW.host.menu_command(K.VISIBLE, K.PLATE, FOURTH, four)
    for key, node in pairs(K.BLOCKS) do
      -- options.toml [config.tactic_page]: { three rows, four rows }
      local y = select(four and 2 or 1, VRFW.host.config("VRFW", "tactic_page.opponent_" .. key, "number"))
      VRFW.host.menu_command(K.POSITION, K.FRAME, 0, node, AXIS_Y, y)
    end
  end)
end
