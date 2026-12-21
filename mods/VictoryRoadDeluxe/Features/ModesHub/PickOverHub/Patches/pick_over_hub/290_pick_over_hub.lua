-- A screen of the game opened over the «Game modes» stadium (docs/framework/modes-hub.md §66 and §67; the hub side:
-- ../victoryroaddeluxe_modes_hub_menu/300_pick_over_hub.lua), one piece for every such screen and the windows it opens
-- (the team pick of «Competir contra mis equipos», the free-match list and its class window):
-- * Over the stadium (menu parameter victoryroaddeluxe_pick_over_hub = 1, written by the hub): the yes reserves no
--   match (the hub over the clubroom is the title's top menu, where a reserved match never starts: match-start.md
--   §5c). The calls of the yes (the level sync flags of config modes_hub.pick_over_hub.noted_flags, the pre-match game,
--   the difficulty, the reservation) are noted in the script VM (CMND_VICTORYROADDELUXE_PICK_NOTE) and the screen
--   closes as after its own yes; the hub hands over. The yes's encounter fade goes to plain black instead: the hand-over
--   resets the game, so its loading picture would be cut by the reset's black and shown again after it.
--   A screen with a cover of its own (config <script>.cover) shows it.
-- * Opened straight by the Competition menu after that hand-over (a match noted): the encounter fade and its loading
--   picture cover the screen (the only loading picture of the match start) and it plays the noted calls as the game's yes does, the Competition menu's match flag
--   first, then closes.
-- Nothing runs per frame: the noted match runs on a Step hooked for it alone.
do
  local script = VRFW.host.script()
  local K = {
    MOD = "VictoryRoadDeluxe",
    CONFIG = "modes_hub.pick_over_hub.",
    OVER = "victoryroaddeluxe_pick_over_hub",              -- 1 while a screen is open over the hub (the hub writes it)
    NOTE = VRFW.crc32("CMND_VICTORYROADDELUXE_PICK_NOTE"),
    TAKE = VRFW.crc32("CMND_VICTORYROADDELUXE_PICK_TAKE"),
    TOP_MENU = VRFW.crc32("soccer_top_menu"),
    MATCH_FLAG = VRFW.menu_keys.TOP_MENU_MATCH,           -- the Competition menu closes for a match when it is set
    ENCOUNTER_FADE = VRFW.name_ids.fade_menu_encount,
    -- the calls of a yes before its reservation, each kept once (the last one wins) in the order first made
    SETUP = { VRFW.commands.SET_PRE_MATCH_SOCCER_GAME_ID, VRFW.commands.DIFFICULTY_HELPER },
    over = false, calls = {}, auto = nil, flags = nil,
  }

  local function log(...)
    K.logger = K.logger or VRFW.logger.new("VictoryRoadDeluxe pick over hub")
    K.logger(script, ...)
  end

  local function config(key, kind) return VRFW.host.config_or_warn(K.MOD, K.CONFIG .. key, kind) end

  -- the temp byte flags a yes sets for its match, as a set (config noted_flags)
  local function noted_flags()
    if K.flags == nil then
      K.flags = {}
      for _, flag in ipairs({ config("noted_flags") }) do K.flags[flag] = true end
    end
    return K.flags
  end

  -- Keeps call `call` (table.pack of command and values) for the noted match: a later call of the same command (and
  -- the same flag) replaces the earlier one in its place.
  local function keep(call, same)
    for i, c in ipairs(K.calls) do
      if c[1] == call[1] and same(c) then
        K.calls[i] = call
        return
      end
    end
    K.calls[#K.calls + 1] = call
  end

  -- The noted match, as the game's yes plays it: the Competition menu's match flag, the end of the encounter fade
  -- (started at OnInit), then every noted call in order (the reservation last), then the screen closes.
  local function play_noted(calls)
    for _ = 1, (config("start_frames", "number") or 0) do coroutine.yield() end
    if funcLuaMenuCommand(VRFW.commands.IS_EXIST_MENU_OBJECT, K.TOP_MENU) then
      VRFW.param.replace(K.MATCH_FLAG, 1)
    end
    while funcLuaCommand(VRFW.commands.MENU_FADE_RUNNING) do coroutine.yield() end
    local i = 1
    while i <= calls.n do
      local command, count = calls[i], calls[i + 1] or 0
      log("plays the noted call", VRFW.ids.hex_text(command), "with", count, "value(s)")
      funcLuaCommand(command, table.unpack(calls, i + 2, i + 1 + count))
      i = i + 2 + count
    end
    funcLuaCommand(VRFW.commands.CLOSE_MENU_OBJECT, VRFW.crc32(script))
  end

  VRFW.host.wrap_once("OnInit", "VictoryRoadDeluxe.pick_over_hub.init", function(nxt, ...)
    local r = table.pack(nxt(...))
    K.over = tonumber(VRFW.param.get(K.OVER)) == 1
    K.calls = {}
    local calls = not K.over and table.pack(VRFW.host.command(K.TAKE)) or nil
    if calls ~= nil and calls.n > 0 and calls[1] ~= nil then
      -- the noted match: the encounter fade and its loading picture cover the screen before the screen draws, as at
      -- the game's yes; the fade's own command, since BrightFadeAllMenu waits for it and OnInit is no coroutine
      funcLuaCommand(VRFW.commands.MENU_FADE, true, K.ENCOUNTER_FADE)
      K.auto = coroutine.create(function() play_noted(calls) end)
      VRFW.host.wrap_once("Step", "VictoryRoadDeluxe.pick_over_hub.noted_match", function(step, ...)
        if K.auto ~= nil and coroutine.status(K.auto) == "suspended" then
          local ok, err = coroutine.resume(K.auto)
          if not ok then
            log("the noted match failed:", tostring(err))
            K.auto = nil
          end
          return
        end
        return step(...)
      end)
    end
    return table.unpack(r, 1, r.n)
  end)

  -- The screen's own cover (config <script>.cover, optional: the free-match list's grey background, Menus/
  -- free_match_cover.toml) shows only over the stadium, fading in from the screen's open in <script>.cover_seconds
  -- while the camera still flies (one alpha write a frame during the fade, none after); in the Competition menu the
  -- menu under the screen has its own grey, so it stays hidden.
  local function cover_step()
    local f = K.fade
    local now = tonumber(VRFW.host.command(VRFW.commands.VRFW_CLOCK_MS)) or f.start
    local a = f.seconds > 0 and math.min(1, math.max(0, (now - f.start) / (f.seconds * 1000))) or 1
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_MODEL_ALPHA, f.layer, f.instance, 0, a)
    if a >= 1 then K.fade = nil end
  end

  VRFW.host.wrap_once("OnOpenLayer", "VictoryRoadDeluxe.pick_over_hub.cover", function(nxt, layer, instance, ...)
    local r = table.pack(nxt(layer, instance, ...))
    if K.cover == nil then
      local name = VRFW.host.config_optional(K.MOD, K.CONFIG .. script .. ".cover", "string")
      K.cover = name ~= nil and VRFW.crc32(name) or false
    end
    if K.cover and layer == K.cover then
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, layer, instance, K.over)
      if K.over then
        K.fade = { layer = layer, instance = instance, seconds = config(script .. ".cover_seconds", "number") or 0,
          start = tonumber(VRFW.host.command(VRFW.commands.VRFW_CLOCK_MS)) or 0 }
        cover_step()
      end
    end
    return table.unpack(r, 1, r.n)
  end)
  VRFW.host.wrap_once("Step", "VictoryRoadDeluxe.pick_over_hub.cover_fade", function(step, ...)
    if K.fade ~= nil then cover_step() end
    return step(...)
  end)

  -- Over the stadium the yes's encounter fade (BrightFadeAllMenu) is a fade to black: the match loads only after the
  -- hand-over's reset, where the noted match shows the loading picture once.
  VRFW.host.hook_command(VRFW.commands.MENU_FADE, function(nxt, id, on, fade, ...)
    local fade_id = type(fade) == "string" and VRFW.crc32(fade) or fade
    if K.over and on and fade_id == K.ENCOUNTER_FADE then
      VRFW.reset.fade(true)
      return true
    end
    return nxt(id, on, fade, ...)
  end, "VictoryRoadDeluxe.pick_over_hub.yes_fade")

  -- the calls of a yes over the hub before its reservation, kept to be played again by the noted match
  VRFW.host.hook_command(VRFW.commands.SET_TEMP_BYTE_FLAG, function(nxt, id, flag, ...)
    if K.over and noted_flags()[flag] then
      keep(table.pack(id, flag, ...), function(c) return c[2] == flag end)
    end
    return nxt(id, flag, ...)
  end, "VictoryRoadDeluxe.pick_over_hub.flag")
  VRFW.host.hook_command(K.SETUP, function(nxt, id, ...)
    if K.over then keep(table.pack(id, ...), function() return true end) end
    return nxt(id, ...)
  end, "VictoryRoadDeluxe.pick_over_hub.setup")
  -- Over the stadium the yes reserves nothing: its calls are noted for the hub's hand-over (BasicQOL's template pages
  -- already turned the rival into a real team set by their own hook, which runs first), and the flags it set go back
  -- to 0 (the noted match sets them again).
  VRFW.host.hook_command(VRFW.commands.RESERVE_SOCCER, function(nxt, id, ...)
    if not K.over then
      return nxt(id, ...)
    end
    local flat = {}
    local function add(call)
      flat[#flat + 1] = call[1]
      flat[#flat + 1] = call.n - 1
      for k = 2, call.n do flat[#flat + 1] = call[k] end
    end
    for _, call in ipairs(K.calls) do add(call) end
    add(table.pack(id, ...))
    VRFW.host.command(K.NOTE, table.unpack(flat))
    for _, call in ipairs(K.calls) do
      if call[1] == VRFW.commands.SET_TEMP_BYTE_FLAG then funcLuaCommand(call[1], call[2], 0) end
    end
    log("the match is noted for the hub:", #K.calls, "call(s) before the reservation")
    K.calls = {}
    return true
  end, "VictoryRoadDeluxe.pick_over_hub.reserve", { priority = 100 })
end
