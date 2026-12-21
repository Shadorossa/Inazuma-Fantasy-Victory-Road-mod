-- A game screen opened over the «Game modes» stadium (docs/framework/modes-hub.md §66 and §67): the card's start
-- (Modes/game_modes.toml, `lua = "VictoryRoadDeluxe_pick_over_hub"`) opens the screen config
-- modes_hub.pick_over_hub.modes.<card> names over this hub with no reset: «Competir contra mis equipos» the team pick
-- (soccer_vs_mydock_menu: the captains face each other on the grass, ../soccer_vs_mydock_menu/), «Partido libre» the
-- free-match list (soccer_vs_cpu_list_menu: the camera flies over the team to the far goal and the list opens during
-- the flight, its grey background fading in with it; Back: the camera comes back while the hub's grey fades out). A match is never reserved from
-- here (the hub over the clubroom is the title's top menu, where a reserved match never starts: match-start.md §5c):
-- the screen notes it (../pick_over_hub/290_pick_over_hub.lua), and once the screen is closed and the mode has ended
-- this hub hands over to the Competition menu, which opens the same screen and plays the noted match at once.
-- Per frame only while an animation runs (the wait before the open, the cover's fade on the way back); idle frames
-- call nothing.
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
    back = nil,                                            -- the way back to the cards waiting for the mode's end
  }

  local function log(...)
    K.logger = K.logger or VRFW.logger.new("VictoryRoadDeluxe pick over hub")
    K.logger(...)
  end

  local function config(key, kind) return VRFW.host.config_or_warn(K.MOD, K.CONFIG .. key, kind) end
  local function optional(key, kind) return VRFW.host.config_optional(K.MOD, K.CONFIG .. key, kind) end

  -- The cover of screen `stem` on this hub for the way back (config <stem>.hub_cover, a layer this scene hides: the
  -- game's grey background, faded out in <stem>.cover_seconds while the camera comes back); nil when the screen has none.
  local function cover_of(stem)
    local name = optional(stem .. ".hub_cover", "string")
    local seconds = optional(stem .. ".cover_seconds", "number") or 0
    if name == nil or seconds <= 0 then return nil end
    return { layer = VRFW.crc32(name), seconds = seconds }
  end

  -- The cover's alpha (shown from 0 up, hidden again once it reaches 0).
  local function cover_alpha(cover, a)
    if a > 0 then funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, cover.layer, 0, true) end
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_MODEL_ALPHA, cover.layer, 0, 0, a)
    if a <= 0 then
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, cover.layer, 0, false)
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_MODEL_ALPHA, cover.layer, 0, 0, 1)
    end
  end

  -- The share of a fade of `seconds` done since `start` (ms of VRFW_CLOCK_MS), 0 .. 1.
  local function done_since(start, seconds)
    local now = tonumber(VRFW.host.command(VRFW.commands.VRFW_CLOCK_MS)) or start
    return math.min(1, math.max(0, (now - start) / (seconds * 1000)))
  end

  -- The card's way to the match: the Competition menu, passed through unseen, opens the screen straight (modes-hub.md
  -- §49), and the screen plays the noted match.
  local function entry(key, stem)
    return { key = key, action = "direct", arg = "", direct_vs = true, direct_title_mode = 1, direct_screen = stem }
  end

  local function end_hand()
    VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_DUEL, "")
    if K.hand.cover ~= nil then cover_alpha(K.hand.cover, 0) end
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

  -- The way back to the cards once the mode has ended (the hub is on screen again): the face-off ends (the camera goes
  -- back by its entry move reversed) while the cover fades out.
  local function come_back()
    local b = K.back
    if b.start == nil then
      VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_DUEL, "")
      if b.cover == nil then K.back = nil return end
      b.start = tonumber(VRFW.host.command(VRFW.commands.VRFW_CLOCK_MS)) or 0
    end
    local t = done_since(b.start, b.cover.seconds)
    cover_alpha(b.cover, 1 - t)
    if t >= 1 then K.back = nil end
  end

  -- frame-calls: only while a hand-over or a way back waits for the mode's end and runs; idle frames call nothing
  local function hook_step()
    if K.hooked then return end
    K.hooked = true
    VRFW.host.on(K.HUB, "Step", { hosted_only = true, id = "VictoryRoadDeluxe.pick_over_hub.after", phase = "after",
      fn = function()
        if (K.hand == nil and K.back == nil) or VRFW.mode.busy() then return end
        if K.hand ~= nil then hand_over() else come_back() end
      end })
  end

  --- Advanced: a card's start (a `lua` mode, run inside the mode engine's coroutine on this hub): the screen its config
  --- names over the stadium (with the camera's move and the cover first when it has them), then the way back to the
  --- cards, or on to the match once the mode has ended.
  function VictoryRoadDeluxe_pick_over_hub(key, host)
    local card = tostring(key):match("[^.]+$")
    local stem = config("modes." .. card, "string")
    if stem == nil then return VRFW.mode.finish(key, false) end
    local run = VRFW.mode.run
    local focus = run and run.focus or -1
    local duel, cover = optional(stem .. ".duel", "string") or "", cover_of(stem)
    VRFW.host.command(K.CLEAR)
    -- the way in: the camera's move (a face-off of the scene with nobody in it), and the screen opens open_seconds
    -- into it (its own grey cover fades in with it: ../pick_over_hub/290_pick_over_hub.lua)
    local start = tonumber(VRFW.host.command(VRFW.commands.VRFW_CLOCK_MS)) or 0
    if duel ~= "" then VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_DUEL, duel, "") end
    local open_seconds = optional(stem .. ".open_seconds", "number") or 0
    if open_seconds > 0 then
      while done_since(start, open_seconds) < 1 do coroutine.yield() end
    end
    VRFW.param.replace(K.OVER, 1)
    local menu = VRFW.crc32(stem)
    VRFW.host.command(VRFW.commands.OPEN_MENU_OBJECT, menu)
    local opened = tonumber(VRFW.host.command(VRFW.commands.VRFW_CLOCK_MS)) or 0
    coroutine.yield()
    while funcLuaMenuCommand(VRFW.commands.IS_EXIST_MENU_OBJECT, menu) do
      -- once the screen's own cover is full, the hub's (hidden under the screen) is too: the way back starts grey
      if cover ~= nil and opened ~= nil and done_since(opened, cover.seconds) >= 1 then
        cover_alpha(cover, 1)
        opened = nil
      end
      coroutine.yield()
    end
    VRFW.param.clear(K.OVER)
    hook_step()
    if VRFW.host.command(K.NOTED) == true then
      -- the scene stays as it is while the screen fades for the match
      K.hand = { key = key, stem = stem, focus = focus, cover = cover }
      log(stem, "noted a match: it goes through the Competition menu once the mode ends")
    else
      K.back = { cover = cover }
    end
    VRFW.mode.finish(key, false)
  end
end
