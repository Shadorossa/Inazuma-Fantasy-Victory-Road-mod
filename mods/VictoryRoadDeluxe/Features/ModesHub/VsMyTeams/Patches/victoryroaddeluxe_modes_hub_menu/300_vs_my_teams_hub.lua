-- «Play vs My Teams» inside the «Game modes» stadium (docs/framework/modes-hub.md §66). The card's start
-- (Modes/game_modes.toml, `lua = "VictoryRoadDeluxe_vs_my_teams"`) opens the game's own team pick,
-- soccer_vs_mydock_menu, over this hub with no reset: the camera goes down onto the grass and the two captains face each
-- other there (its patch, ../soccer_vs_mydock_menu/300_vs_my_teams_pick.lua, names them). A match is never reserved
-- from here (the hub over the clubroom is the title's top menu, where a reserved match never starts: match-start.md
-- §5c): the pick notes the rival, and once the pick is closed and the mode has ended this hub hands over to the
-- Competition menu as the card used to, whose pick plays that rival at once.
do
  local K = {
    HUB = "victoryroaddeluxe_modes_hub_menu",
    PICK = "soccer_vs_mydock_menu",
    -- menu parameters shared with the pick's patch (they outlive the game's reset)
    OVER = "victoryroaddeluxe_vs_my_teams_over",          -- 1 while the pick is open over this hub
    RIVAL = "victoryroaddeluxe_vs_my_teams_rival",        -- the rival team set the player said yes to (+ 1)
    DUEL = "my_teams",                                     -- the [[VRFW.Menu.SceneDuel]] of Menus/modes_hub_stadium.toml
    hand = nil,                                            -- the hand-over waiting for the mode's end
  }

  local function log(...)
    K.logger = K.logger or VRFW.logger.new("VictoryRoadDeluxe vs_my_teams")
    K.logger(...)
  end

  -- The card's own way into the pick before this change, now the way to the match: the Competition menu, passed
  -- through unseen, opens the pick straight (modes-hub.md §49), and the pick plays the noted rival.
  local function entry(key)
    return { key = key, action = "direct", arg = "", direct_vs = true, direct_title_mode = 1, direct_screen = K.PICK }
  end

  -- Runs the hand-over once the mode has ended (VRFW.mode.finish, then the engine's exit): on this hub's Step, hooked
  -- only when a rival was chosen.
  local function hand_over()
    local h = K.hand
    if h == nil or VRFW.mode.busy() then return end
    if h.co == nil then
      h.co = coroutine.create(function()
        local how = VRFW.mode.open_direct(entry(h.key), function(text) log("mode", h.key, text) end,
          { menu = K.HUB, focus = h.focus, root = true })
        log("the match against team set", h.rival, "goes through the Competition menu:", tostring(how))
        while how == "handed" or how == "straight" do
          coroutine.yield()   -- this hub closes (or the reset replaces this script VM)
        end
        VRFW.param.clear(K.RIVAL)
        VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_DUEL, "")
        VRFW.reset.fade(false)
        K.hand = nil
      end)
    end
    if coroutine.status(h.co) == "suspended" then
      local ok, err = coroutine.resume(h.co)
      if not ok then
        log("the hand-over failed:", tostring(err))
        VRFW.param.clear(K.RIVAL)
        VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_DUEL, "")
        VRFW.reset.fade(false)
        K.hand = nil
      end
    end
  end

  --- Advanced: the card's start (a `lua` mode, run inside the mode engine's coroutine on this hub): the pick over the
  --- stadium, then the face-off ends; a rival chosen there goes on to the match once the mode has ended.
  function VictoryRoadDeluxe_vs_my_teams(key, host)
    local run = VRFW.mode.run
    local focus = run and run.focus or -1
    VRFW.param.clear(K.RIVAL)
    VRFW.param.replace(K.OVER, 1)
    local menu = VRFW.crc32(K.PICK)
    VRFW.host.command(VRFW.commands.OPEN_MENU_OBJECT, menu)
    coroutine.yield()
    while funcLuaMenuCommand(VRFW.commands.IS_EXIST_MENU_OBJECT, menu) do
      coroutine.yield()
    end
    VRFW.param.clear(K.OVER)
    local rival = tonumber(VRFW.param.get(K.RIVAL))
    if rival == nil or rival <= 0 then
      -- the pick ends the face-off on Back; a pick closed any other way ends it here
      VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_DUEL, "")
    else
      -- the captains stay while the screen fades for the match
      K.hand = { key = key, focus = focus, rival = rival - 1 }
      if not K.hooked then
        K.hooked = true
        VRFW.host.on(K.HUB, "Step", { hosted_only = true, id = "VictoryRoadDeluxe.vs_my_teams.hand_over", phase = "after",
          fn = function() if K.hand ~= nil then hand_over() end end })
      end
      log("rival team set", rival - 1, "chosen: the match goes through the Competition menu once the mode ends")
    end
    VRFW.mode.finish(key, false)
  end
end
