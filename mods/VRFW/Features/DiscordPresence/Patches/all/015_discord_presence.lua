-- lua_patch.scope: lazy
-- Discord Rich Presence (docs/framework/discord-presence.md): VRFW.discord.status(slot, text key, values...) sets a status
-- line of slot `slot` ([config.discord_presence.slots]) to the text key of [config.discord_presence.text] with its
-- {1}...{4}; VRFW.discord.clear(slot) takes it away. Call them when the value changes (a screen opens, a floor starts),
-- never per frame: the presence sends Discord at most one update every few seconds.
if VRFW.discord == nil then
  local STATUS = VRFW.commands.VRFW_DISCORD_STATUS

  VRFW.discord = {}

  --- VRFW.discord.status(slot, text, ...): show text key `text` with its values in slot `slot`.
  function VRFW.discord.status(slot, text, ...)
    pcall(funcLuaCommand, STATUS, slot, text or "", ...)
  end

  --- VRFW.discord.clear(slot): take slot `slot`'s line away.
  function VRFW.discord.clear(slot)
    pcall(funcLuaCommand, STATUS, slot, "")
  end

  -- The story's chapter override param (the retail chapter title / next chapter screens read it first).
  local CHAPTER_PARAM = 3205928487

  --- VRFW.discord.story_chapter(): the story chapter (the second answer of STORY_SAVE_INFO, or the chapter override
  --- param, as the game's chapter screens read it) as the slot `story` line.
  function VRFW.discord.story_chapter()
    local C = VRFW.commands
    local ok, _, chapter = pcall(funcLuaCommand, C.STORY_SAVE_INFO)
    chapter = ok and tonumber(chapter) or 0
    local has_ok, has = pcall(funcLuaCommand, C.PARAM_HAS, CHAPTER_PARAM)
    if has_ok and has then
      local got, override = pcall(funcLuaCommand, C.PARAM_GET, CHAPTER_PARAM)
      if got and tonumber(override) ~= nil and tonumber(override) ~= 0 then
        chapter = tonumber(override)
      end
    end
    if chapter > 0 then
      VRFW.discord.status("story", "chapter", chapter)
    end
  end
end
