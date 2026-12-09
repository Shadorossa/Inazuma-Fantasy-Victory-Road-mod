-- Discord Rich Presence (docs/framework/discord-presence.md): the story's chapter screen shows a chapter; the presence's
-- story line names it (VRFW.discord.story_chapter, read when the screen opens).
VRFW.host.wrap_once("OnInit", "VRFW.discord_presence_chapter", function(game_init, ...)
  local r = table.pack(game_init(...))
  VRFW.discord.story_chapter()
  return table.unpack(r, 1, r.n)
end)
