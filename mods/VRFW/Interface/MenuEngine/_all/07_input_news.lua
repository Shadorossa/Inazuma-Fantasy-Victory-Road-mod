-- lua_patch.scope: lazy

-- VRFW.input_news: whether the player's input may have changed since a reader last looked, without asking the game.
-- The loader sends the menu event "VRFW.input" before a menu's per-frame entry when a controller's action bits, the
-- pointer or a mouse button changed (docs/framework/menu-event.md «VRFW.input»); a menu opening or closing anywhere and
-- this VM's input switch count as news too (a menu's input answers change with them). A reader keeps the version it
-- read its keys at and reads them again only when the version moved: no input command in a quiet frame.
if VRFW.input_news == nil then
  local N = {}
  local EVENT, OWNER = "VRFW.input", "VRFW.input_news"
  local news = 1                     -- news heard (the version)
  local started, deaf = false, false

  local function heard()
    news = news + 1
  end

  local function start()
    started = true
    local here = VRFW.host.script()
    -- the owner names this VM (a subscription replaces the one of the same owner in every VM, menu-event.md): two
    -- copies of one script each keep their own; bound to no menu (0), it lasts as long as this Lua state
    local owner = OWNER .. "@" .. tostring(here) .. "@" .. tostring(N):gsub("^table: ", "")
    if here == nil or VRFW.menu_event == nil or not VRFW.menu_event.on(EVENT, 0, owner, heard) then
      deaf = true                    -- no news reaches this VM: every look is news, the keys are read every frame
      return
    end
    local presence = VRFW.menu.presence
    if presence ~= nil and type(presence.on_change) == "function" then
      presence.on_change(OWNER, heard)
    end
    local menu_input = VRFW.menu_input
    if menu_input ~= nil and type(menu_input.on_change) == "function" then
      menu_input.on_change(OWNER, heard)
    end
  end

  --- VRFW.input_news.version(): a number that moves whenever the player's input may have changed; a reader reads its keys again only when it differs from the one it kept. Call only from OnInit, Step or another callback.
  function N.version()
    if not started then
      start()
    end
    if deaf then
      news = news + 1
    end
    return news
  end

  --- VRFW.input_news.touch(): counts as news for this VM (a reader that changed what it reads, or a screen shown again). Call only from OnInit, Step or another callback.
  function N.touch()
    news = news + 1
  end

  --- Input news: VRFW.input_news.version and VRFW.input_news.touch. Safe at load.
  VRFW.input_news = N
end
