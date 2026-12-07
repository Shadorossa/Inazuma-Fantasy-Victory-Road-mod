-- lua_patch.scope: lazy

-- The Recruitment part's shared questions: is the loaded save a mode's own slot, and is the «Universo del jugador»
-- gacha closed (closed while the save's spirit policy refuses every player spirit the gacha would give:
-- Content/Removed/duplicates.toml).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VictoryRoadDeluxe.players_universe_closed == nil then
  local SLOT_ACTIVE = VRFW.commands.VRFW_SLOT_ACTIVE       -- () -> the loaded save's slot (0 = none)
  local SLOT_RESERVED = VRFW.commands.VRFW_SLOT_RESERVED   -- (slot) -> true when a mode owns it
  local UNIVERSE_MENU = VRFW.crc32("players_universe_menu") -- the «Universo del jugador» gacha screen

  --- True while the loaded save is a mode's own slot: the mode keeps the game's recruitment there. Call: in a handler.
  function VictoryRoadDeluxe.in_mode_slot()
    local active = VRFW.host.command(SLOT_ACTIVE)
    return type(active) == "number" and active > 0 and VRFW.host.command(SLOT_RESERVED, active) == true
  end

  --- True while the loaded save obtains no player spirit (the gacha only gives spirits). Call: in a handler.
  function VictoryRoadDeluxe.players_universe_closed()
    if type(VRFW.spirit_policy) ~= "table" then
      return false
    end
    local ok, refused = pcall(VRFW.spirit_policy.refuses_every_spirit, UNIVERSE_MENU)
    return ok and refused == true
  end
end
