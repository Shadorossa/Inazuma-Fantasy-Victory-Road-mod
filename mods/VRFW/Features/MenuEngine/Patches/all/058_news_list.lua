-- lua_patch.scope: lazy

-- Side lists of «Información» (docs/framework/news-entry.md §1.4): a news entry with `list = "<flag>"` shows only while
-- that global bit flag is on, every other notice only while it is off (the build gates them, news_entry.rs). The opener
-- turns the flag on right before the game builds the screen's list; the screen turns it off when it closes
-- (Patches/information_top_menu/100_news_list.lua). The open list is kept in the menu parameter store, so both scripts
-- see it. Defines functions only: no engine call at load time.
if VRFW.news_list == nil then
  local N = {
    FLAG = "VRFW.news_list.flag",    -- parameter: the crc of the open list's flag
    TITLE = "VRFW.news_list.title",  -- parameter: the text id of the open list's title
  }
  --- Advanced: Namespace: the side list of «Información» shown now.
  VRFW.news_list = N
  local log = VRFW.logger.new("VRFW news_list")

  --- VRFW.news_list.open(flag, title): the next «Información» screen shows the side list of global bit flag `flag` (its
  --- name) under title text key `title`; the caller then opens the screen as the game does. Call only from OnInit, Step
  --- or another callback.
  function N.open(flag, title)
    local id = VRFW.crc32(flag)
    VRFW.host.command(VRFW.commands.SET_GLOBAL_BIT_FLAG, id, true)
    VRFW.param.replace(N.FLAG, id)
    VRFW.param.replace(N.TITLE, VRFW.crc32(title))
    log("side list", flag, "open")
  end

  --- VRFW.news_list.title(): the text id of the open side list's title, or nil while the screen shows the game's list.
  --- Call only from OnInit, Step or another callback.
  function N.title()
    return VRFW.param.get(N.TITLE)
  end

  --- VRFW.news_list.close(): the open side list's flag goes off and the next screen shows the game's list again (nothing
  --- when none is open). Call only from OnInit, Step or another callback.
  function N.close()
    local id = VRFW.param.take(N.FLAG)
    VRFW.param.clear(N.TITLE)
    if type(id) == "number" then
      VRFW.host.command(VRFW.commands.SET_GLOBAL_BIT_FLAG, id, false)
      log("side list closed")
    end
  end
end
