-- lua_patch.scope: lazy

-- VRFW.movie: plays a movie of the game's movie table (movie_playing_info, a mod's own rows too) full screen from a
-- menu, with the commands of the game's scene archive (docs/framework/movie.md). Its first user: the `movie` step of a
-- story sequence (Features/Story). Nothing runs at chunk load: it only defines functions.
if VRFW.movie == nil then
  local M = {
    SKIP_KEYS = { VRFW.name_ids.CMD_ENTER, VRFW.name_ids.CMD_CANCEL },   -- Accept or Back ends the movie
    LOAD_WAIT = 15,    -- real seconds the movie may take to load
    START_WAIT = 2,    -- real seconds a loaded movie may take to report that it plays
    GUARD = 900,       -- real seconds (15 min) after which a movie that never ends is stopped
  }
  --- Advanced: Namespace: movies played full screen from a menu.
  VRFW.movie = M

  local logger
  local function log()
    logger = logger or VRFW.logger.new("movie")
    return logger
  end

  local function clock(seconds)
    local wait = VRFW.key_repeat.wait_seconds(seconds)
    wait:start()
    return wait
  end

  --- Advanced: Plays movie `name` (the name of its movie_playing_info row) full screen; answers ran (true when it
  --- played) and skipped (true when the player ended it). Call it from a coroutine: it yields every frame until the end.
  --- The movie is drawn under the menus: the caller hides its own first (VRFW.menu_veil). The screen is black when it
  --- answers, played or not: the caller uncovers it. `menu` (a menu hash, optional) is the caller's menu: its input is on
  --- while the movie plays, so Accept or Back skips it, and off again after; the caller ignores its presses meanwhile.
  function M.play(name, menu)
    local cmd, C = VRFW.host.command, VRFW.commands
    VRFW.reset.fade(true, 0)
    local path = cmd(C.GET_MOVIE_INFO, VRFW.crc32(name))
    if type(path) ~= "string" or path == "" then
      log().warn("movie " .. tostring(name) .. " skipped: the movie table has no such row")
      return false, false
    end
    cmd(C.BGM_PAUSE)
    local movie = cmd(C.MOVIE_LOAD, path, false)
    local load = clock(M.LOAD_WAIT)
    while cmd(C.MOVIE_LOADING, movie) and not load:over() do coroutine.yield() end
    if cmd(C.MOVIE_LOADING, movie) then
      log().warn("movie " .. name .. " skipped: " .. path .. " not loaded after " .. M.LOAD_WAIT .. " s")
      cmd(C.MOVIE_STOP, movie)
      cmd(C.BGM_RESUME)
      return false, false
    end
    if menu ~= nil then VRFW.host.menu_command(C.SET_INPUT_ENABLE_MENU_OBJECT, menu, true) end
    cmd(C.MOVIE_PLAY, movie, false, -1)
    VRFW.reset.fade(false, 0)
    local press = VRFW.input_news.new_press()
    press.reset()   -- the press that led here is still down: no skip
    local start, guard = clock(M.START_WAIT), clock(M.GUARD)
    local ran, skipped = false, false
    while not skipped and not guard:over() do
      coroutine.yield()
      local playing = cmd(C.MOVIE_PLAYING, movie)
      ran = ran or playing == true
      if not playing and (ran or start:over()) then break end
      for _, key in ipairs(M.SKIP_KEYS) do skipped = press.pressed(key) or skipped end
    end
    if menu ~= nil then VRFW.host.menu_command(C.SET_INPUT_ENABLE_MENU_OBJECT, menu, false) end
    if skipped then
      VRFW.reset.fade(true, VRFW.reset.FADE_SECONDS)
      VRFW.reset.wait_fade()
    else
      VRFW.reset.fade(true, 0)
    end
    cmd(C.MOVIE_STOP, movie)
    cmd(C.BGM_RESUME)
    if not ran then log().warn("movie " .. name .. " (" .. path .. ") did not start") end
    log()("movie " .. name .. (skipped and " skipped" or " ended"))
    return ran, skipped
  end
end
