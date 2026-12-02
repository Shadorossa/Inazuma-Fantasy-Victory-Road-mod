-- lua_patch.scope: every (makes the badge provider list and hooks the first menu command of every menu VM)

-- VRFW.player_badges' attachment (089_player_badges.lua is its library, loaded on first use). Mods add their providers
-- to VRFW.player_badge_providers at load; at load no command can be called and not every provider is in yet, so the
-- first menu command of the VM decides: with a provider the badges attach (VRFW.player_badges.attach), else the
-- library is never loaded.
VRFW.player_badge_providers = VRFW.player_badge_providers or {}
do
  local OWNER = "VRFW.player_badges_late"

  local function FirstMenuCommand(nxt, ...)
    VRFW.host.unhook_command(OWNER, {menu = true})
    if next(VRFW.player_badge_providers) ~= nil then
      VRFW.player_badges.attach()
    end
    return nxt(...)
  end

  VRFW.host.hook_command("*", FirstMenuCommand, OWNER, {menu = true, priority = VRFW.host.INNERMOST})
end
