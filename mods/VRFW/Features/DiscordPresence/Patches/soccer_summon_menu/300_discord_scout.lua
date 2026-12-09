-- Discord Rich Presence (docs/framework/discord-presence.md): the scout screen adds each player it gives to the party
-- (CMND_ADD_PARTY in AddSummonChara); the presence shows the newest one's name for a few seconds (slot `scouted`).
VRFW.host.hook_command(VRFW.commands.ADD_PARTY, function(nxt, id, ...)
  local r = table.pack(nxt(id, ...))
  local handle = r[1]
  if type(handle) == "number" and handle ~= 0 then
    local ok, name = pcall(funcLuaCommand, VRFW.commands.GET_CHARA_NAME_TEXT, handle)
    if ok and type(name) == "string" and name ~= "" then
      VRFW.discord.status("scouted", "scouted", name)
    end
  end
  return table.unpack(r, 1, r.n)
end, "VRFW.discord_presence.scouted")
