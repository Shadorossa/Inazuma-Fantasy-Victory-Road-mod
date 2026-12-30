-- A game screen opened over the «Game modes» stadium (docs/framework/modes-hub.md §66 and §67): the card's start
-- (Modes/game_modes.toml, `lua = "VictoryRoadDeluxe_pick_over_hub"`) opens the screen config
-- modes_hub.pick_over_hub.modes.<card> names over this hub with no reset: «Competir contra mis equipos» the team pick
-- (soccer_vs_mydock_menu), «Partido libre» the rival screen (soccer_vs_cpu_list_menu). Each screen stands its own people
-- on the grass (../soccer_vs_mydock_menu/, ../soccer_vs_cpu_list_menu/); they leave as it closes. A match is never
-- reserved from here (the hub over the clubroom is the title's top menu, where a reserved match never starts:
-- match-start.md §5c): the screen notes it (../pick_over_hub/290_pick_over_hub.lua), and once the screen is closed and
-- the mode has ended this hub hands over to the Competition menu, which opens the same screen and plays the noted match
-- at once. Per frame only while a hand-over waits for the mode's end; idle frames call nothing.
do
  local K = {
    MOD = "VictoryRoadDeluxe",
    CONFIG = "modes_hub.pick_over_hub.",
    HUB = "victoryroaddeluxe_modes_hub_menu",
    -- menu parameter shared with the screen's patch (it outlives the game's reset)
    OVER = "victoryroaddeluxe_pick_over_hub",              -- 1 while a screen is open over this hub
    NOTED = VRFW.crc32("CMND_VICTORYROADDELUXE_PICK_NOTED"),
    CLEAR = VRFW.crc32("CMND_VICTORYROADDELUXE_PICK_CLEAR"),
    hand = nil,                                            -- the hand-over waiting for the mode's end
  }

  local function log(...)
    K.logger = K.logger or VRFW.logger.new("VictoryRoadDeluxe pick over hub")
    K.logger(...)
  end

  local function config(key, kind) return VRFW.host.config_or_warn(K.MOD, K.CONFIG .. key, kind) end

  -- The card's way to the match: the Competition menu, passed through unseen, opens the screen straight (modes-hub.md
  -- §49), and the screen plays the noted match.
  local function entry(key, stem)
    return { key = key, action = "direct", arg = "", direct_vs = true, direct_title_mode = 1, direct_screen = stem }
  end

  local function end_hand()
    VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_DUEL, "")
    VRFW.reset.fade(false)
    K.hand = nil
  end

  -- Runs the hand-over once the mode has ended (VRFW.mode.finish, then the engine's exit).
  local function hand_over()
    local h = K.hand
    if h.co == nil then
      h.co = coroutine.create(function()
        local how = VRFW.mode.open_direct(entry(h.key, h.stem), function(text) log("mode", h.key, text) end,
          { menu = K.HUB, focus = h.focus, root = true })
        log("the noted match of", h.stem, "goes through the Competition menu:", tostring(how))
        while how == "handed" or how == "straight" do
          coroutine.yield()   -- this hub closes (or the reset replaces this script VM)
        end
        VRFW.host.command(K.CLEAR)
        end_hand()
      end)
    end
    if coroutine.status(h.co) == "suspended" then
      local ok, err = coroutine.resume(h.co)
      if not ok then
        log("the hand-over failed:", tostring(err))
        VRFW.host.command(K.CLEAR)
        end_hand()
      end
    end
  end

  -- frame-calls: only while a hand-over waits for the mode's end and runs; idle frames call nothing
  local function hook_step()
    if K.hooked then return end
    K.hooked = true
    VRFW.host.on(K.HUB, "Step", { hosted_only = true, id = "VictoryRoadDeluxe.pick_over_hub.after", phase = "after",
      fn = function()
        if K.hand ~= nil and not VRFW.mode.busy() then hand_over() end
      end })
  end

  --- Advanced: a card's start (a `lua` mode, run inside the mode engine's coroutine on this hub): the screen its config
  --- names over the stadium, then the way back to the cards, or on to the match once the mode has ended.
  function VictoryRoadDeluxe_pick_over_hub(key, host)
    local card = tostring(key):match("[^.]+$")
    local stem = config("modes." .. card, "string")
    if stem == nil then return VRFW.mode.finish(key, false) end
    local run = VRFW.mode.run
    local focus = run and run.focus or -1
    VRFW.host.command(K.CLEAR)
    VRFW.param.replace(K.OVER, 1)
    local menu = VRFW.crc32(stem)
    VRFW.host.command(VRFW.commands.OPEN_MENU_OBJECT, menu)
    coroutine.yield()
    while funcLuaMenuCommand(VRFW.commands.IS_EXIST_MENU_OBJECT, menu) do
      coroutine.yield()
    end
    VRFW.param.clear(K.OVER)
    if VRFW.host.command(K.NOTED) == true then
      -- the scene stays as it is while the screen fades for the match
      K.hand = { key = key, stem = stem, focus = focus }
      hook_step()
      log(stem, "noted a match: it goes through the Competition menu once the mode ends")
    else
      VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_DUEL, "")
    end
    VRFW.mode.finish(key, false)
  end
end
