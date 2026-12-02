-- lua_patch.scope: every (wraps Step at load to show its notices in any menu)

-- Inazuma Fantasy: its banners of the «Información» screen are kept in step with the mod. The release banner (Interface/News/NewsEntries/release.toml) is on while the mod is active; the Song of Remembrance banner (Interface/News/NewsEntries/song_of_remembrance.toml) is on from its UTC start date (options.toml [config.update_news]).
InazumaFantasy = type(InazumaFantasy) == "table" and InazumaFantasy or {}
if InazumaFantasy.release_news == nil then
  local RELEASE_FLAG = "InazumaFantasy.ReleaseNews"                  -- the release banner flag (Interface/News/Flags/release_news.toml)
  local SONG_FLAG = "InazumaFantasy.SongOfRemembranceNews"          -- the update banner flag (Interface/News/Flags/song_of_remembrance_news.toml)
  local DATE_FORMAT = "%04d-%02d-%02d"                              -- the label VRFW.daily.period gives a day: year-month-day, ordered as text

  -- True once the UTC day has reached the configured start date (false when the date is missing or the day unknown).
  local function song_started()
    local year, month, day = VRFW.host.command(VRFW.commands.VRFW_CONFIG_GET, "InazumaFantasy", "update_news.song_of_remembrance_start")
    local _, _, today = VRFW.daily.period("day")
    if type(year) ~= "number" or type(month) ~= "number" or type(day) ~= "number" or type(today) ~= "string" then
      return false
    end
    return today >= string.format(DATE_FORMAT, year, month, day)
  end

  -- { [banner flag] = on }: the release banner always; the update banner from its start date.
  local function banner_flags()
    return { [RELEASE_FLAG] = true, [SONG_FLAG] = song_started() }
  end

  --- The banners of this menu VM.
  InazumaFantasy.release_news = { flags = banner_flags }
  VRFW.flag_watch.watch(banner_flags)
end
