-- The miximax scene of victoryroaddeluxe_skill_board_menu: after a miximax is made the board plays the Spirit part's
-- creation scene (CMND_VICTORYROADDELUXE_MIXIMAX_SCENE) through the framework's live event player, over the menus of the
-- team dock, with the partner's model kept loaded in the one-model view menu and the fused look on the board's model
-- for the final shot. The menus' own parts are the graft victoryroaddeluxe_spirit_scene.
-- One function of its own: a do block's locals still count toward the screen chunk's 200 active locals while it runs,
-- a function has its own limit and reaches the chunk's locals as upvalues.
;(function()
  -- The engine's commands; the framework's own (VRFW.commands) are read inside the functions, which run after the patch files fill them.
  local SCENE = {
    PLAY = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_SCENE@,              -- (base) -> ok, event, map, partner, final event, effects
    END = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_SCENE_END@,           -- (why)
    STATE = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_SCENE_STATE@,       -- () -> pending, base handle, seconds
    LIVE_RUN = @crc:CMND_VRFW_ANIM_LIVE_RUN@,                       -- (reservation, event) -> true, slot | false, why
    LIVE_TICK = @crc:CMND_VRFW_ANIM_LIVE_TICK@,                     -- () -> phase, frame, total
    LIVE_CTL = @crc:CMND_VRFW_ANIM_LIVE_CTL@,                       -- (op, n): "hold" 0 plays into the end
    LIVE_WINDOW = @crc:CMND_VRFW_ANIM_LIVE_WINDOW@,                 -- (x, y, w, h, muted): w 0 is the full screen
    LIVE_VIEW = @crc:CMND_VRFW_ANIM_LIVE_VIEW@,                     -- (zoom, pan x, pan y): 1, 0, 0 is the event's framing
    FORM_MODEL = @crc:CMND_VRFW_FORM_MODEL@,                        -- (handle, form) -> look model id (0 none)
    FORM_CLEAR = @crc:CMND_VRFW_FORM_CLEAR@,                        -- ()
    RESERVE_EVENT = @crc:CMND_RESERVE_EVENT@,
    BGM_PAUSE = @crc:CMND_BGM_PAUSE@, BGM_STOP = @crc:CMND_BGM_STOP@, BGM_RESUME = @crc:CMND_BGM_RESUME@,
    BRIGHT_IS_FADE = @crc:CMND_BRIGHT_IS_FADE@,
    CRAFT_OBJ = @crc:CMND_EXEC_CRAFT_OBJ_ID@,
    OPEN_MENU = @crc:CMND_OPEN_MENU_OBJECT@, CLOSE_MENU = @crc:CMND_CLOSE_MENU_OBJECT@,
    EXIST_MENU = @crc:CMND_IS_EXIST_MENU_OBJECT@,
    OPEN_LAYER = @crc:CMND_OPEN_LAYER@, CLOSE_LAYER = @crc:CMND_CLOSE_LAYER@,
    LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
    MODEL_SHADOW = @crc:CMND_SET_CHARA_MODEL_SHADOW@, MODEL_CHANGE = @crc:CMND_CHARA_MODEL_CHANGE@,
  }
  local SCENE_MENU = {
    DOCK = @crc:soccer_team_dock_menu@,
    TOP = @crc:soccer_top_menu@,
    DOCK_TOP = @crc:team_dock_common_top_menu@,
    MODEL_VIEW = @crc:chara_model_only_view_menu@,
  }
  -- Menus suspended and hidden while the scene plays (the board itself first).
  local SCENE_HIDE = {@crc:victoryroaddeluxe_skill_board_menu@, @crc:chara_bank_menu_for_search@, @crc:sub_window@,
    @crc:personal_plate_menu@, @crc:team_dock_formation_menu@, @crc:soccer_formation_menu@, SCENE_MENU.DOCK,
    SCENE_MENU.DOCK_TOP, SCENE_MENU.TOP}
  -- Menus only hidden: Chronicle's top menu, the board and its Start menu under the dock.
  local SCENE_HIDE_ONLY = {@crc:chronicle_mode_top_menu@, @crc:kizuna_town_mainmenu@, @crc:vs_route_town_menu@}
  -- The menus whose header bars the scene hides (VRFW.menu_bars), the board's parent added at the hide, and those bars:
  -- header, rank, doc item, tournament icon, guide lines, button guide and return arrow.
  local SCENE_BAR_MENUS = {SCENE_MENU.DOCK_TOP, SCENE_MENU.TOP, @crc:chronicle_mode_top_menu@,
    @crc:kizuna_town_mainmenu@, SCENE_MENU.DOCK}
  local SCENE_BARS = {@crc:mainmenu90_01_header@, @crc:mainmenu90_03_header_rank@, @crc:mainmenu90_31_doc_item@,
    @crc:vroad01_51_tournament_team_icon@, @crc:mainmenu90_05_content_guide_line01@,
    @crc:mainmenu90_06_content_guide_line03@, @crc:mainmenu01_06_base_button_guide@,
    @crc:mainmenu01_10_return_arrow_button_guide@}
  -- The name the scene hides the bars under (VRFW.menu_bars).
  local SCENE_BAR_OWNER = "VictoryRoadDeluxe.miximax_scene"
  local SCENE_GUIDE_LINE = @crc:mainmenu90_05_content_guide_line01@
  local SCENE_TEXT_ASSIGNED = @crc:VictoryRoadDeluxe.SkillBoardMixAssigned@
  -- Modes with a playable field under the dock: the scene is not played there.
  local SCENE_FIELD_MODES = {"story", "free_walk", "match"}
  -- The background object shown behind the scene when the dock is the root or the hub.
  local SCENE_BACKGROUND = @crc:bg10000@
  -- The commands of setup_chara_model the model-only view must not repeat.
  local SCENE_MODEL_SKIP = {[SCENE.MODEL_SHADOW] = true, [SCENE.OPEN_LAYER] = true}
  -- The motion the partner's model takes in the model-only view before its model change.
  -- (its command, VRFW.commands.MODEL_PLAY_MOTION, is read where it plays: VRFW.commands is built after the chunk loads)
  local SCENE_MOTION = {STANDING = 2263925137}
  local SCENE_FPS = 60
  local SCENE_MAX_FRAMES = SCENE_FPS * 180    -- the menus come back after 3 minutes whatever the player says
  local SCENE_PRELOAD_STEPS = 240             -- coroutine steps the partner's model may take to load
  local SCENE_MODEL_MIN_STEPS = 4             -- steps a loaded model is waited before it counts as built
  local SCENE_FADE_OUT, SCENE_FADE_IN = 0.5, 0.3
  local SCENE_BGM_STOP = 0.5
  local SCENE_END_BLACK, SCENE_END_FADE = 0.25, 0.15
  local SCENE_BACK_STEPS = 20                 -- steps the board's open animation takes before the notice
  local FADE_OUT, FADE_IN = 1, 0

  local scene_view_opened = false

  local function scene_log(...)
    Board.log("miximax scene", ...)
  end

  local function menu_exists(menu)
    return funcLuaMenuCommand(SCENE.EXIST_MENU, menu) == true
  end

  local function fading()
    return funcLuaCommand(SCENE.BRIGHT_IS_FADE) == true
  end

  -- The game gives a script no signal when a fade ends: one cheap engine read a frame while a fade of at most half a
  -- second runs.
  local function wait_fade()
    while fading() do
      coroutine.yield()
    end
  end

  -- Calls the function at path `name` in the script of menu `menu` (the retail cross-menu call).
  local function call_in(menu, name, ...)
    return VRFW.host.try_command(VRFW.commands.CROSS_CALL, menu, name, ...)
  end

  -- Runs the reserved event `event` full screen, played into its end: ok, run, info.
  local function live_run(reserved, event)
    VRFW.host.try_command(SCENE.LIVE_WINDOW, 0, 0, 0, 0, 0)
    VRFW.host.try_command(SCENE.LIVE_VIEW, 1, 0, 0)
    local ok, run, info = VRFW.host.try_command(SCENE.LIVE_RUN, reserved, event)
    if ok and run == true then
      VRFW.host.try_command(SCENE.LIVE_CTL, "hold", 0)
    end
    return ok, run, info
  end

  -- The live player's state: ok, phase, seconds played, seconds in all.
  local function live_tick()
    local ok, phase, frame, total = VRFW.host.try_command(SCENE.LIVE_TICK)
    return ok, phase, type(frame) == "number" and frame / SCENE_FPS or nil, type(total) == "number" and total / SCENE_FPS or nil
  end

  local function scene_running(phase)
    return phase == "starting" or phase == "running"
  end

  -- Where the board is open: "root", "hub" or "inside" (the dock under another menu with no field behind), or nil and why.
  local function scene_context()
    if not menu_exists(SCENE_MENU.DOCK) then
      return nil, "not the menu-scene team dock"
    end
    for _, mode in ipairs(SCENE_FIELD_MODES) do
      local ok, on = pcall(VRFW.mode.is, mode)    -- kept until a menu changes
      if ok and on == true then
        return nil, "a field behind the dock: mode " .. mode
      end
    end
    if menu_exists(SCENE_MENU.TOP) then
      return "hub"
    elseif menu_exists(SCENE_MENU.DOCK_TOP) then
      return "root"
    end
    return "inside"
  end

  -- Hides the header bars of the dock's menus and of the board's parent once (VRFW.menu_bars) and answers the menus
  -- covered; with `hide` false shows back what was hidden in `covered`.
  local function scene_bars(hide, covered)
    if not hide then
      local count = VRFW.menu_bars.show(SCENE_BAR_OWNER, covered)
      funcLuaMenuCommand(SCENE.LAYER_VISIBLE, SCENE_GUIDE_LINE, 0, true)
      scene_log("bars shown", count)
      return covered
    end
    funcLuaMenuCommand(SCENE.LAYER_VISIBLE, SCENE_GUIDE_LINE, 0, false)
    local menus = {table.unpack(SCENE_BAR_MENUS)}
    if parent_menu ~= nil and parent_menu ~= 0 then
      menus[#menus + 1] = parent_menu
    end
    local menus_covered, count = VRFW.menu_bars.hide(SCENE_BAR_OWNER, menus, SCENE_BARS)
    scene_log("bars hidden", count)
    return menus_covered
  end

  -- The board's 3D model shows player `handle` (setup_chara_model reads the board's player).
  local function show_model(handle)
    return pcall(VRFW.host.with_global, "chara", handle, setup_chara_model, L_STATUS, 0)
  end

  -- The model commands setup_chara_model sends for player `handle`, recorded and not run.
  local function model_commands(handle)
    local recorded = {}
    local function record()
      return function(...)
        recorded[#recorded + 1] = table.pack(...)
        return nil
      end
    end
    local ok, err = VRFW.host.with_function("funcLuaMenuCommand", record, show_model, handle)
    return ok, err, recorded
  end

  local function model_view(name, ...)
    return call_in(SCENE_MENU.MODEL_VIEW, name, ...)
  end

  -- Waits until `loaded()` answers true, at most `steps_max` steps (always ends): built, steps. A menu model gives no
  -- callback when it is built: one read a step, only while the screen is black before the scene.
  local function wait_loaded(loaded, steps_max)
    local steps = 0
    while steps < steps_max do
      coroutine.yield()
      steps = steps + 1
      if loaded() and steps >= SCENE_MODEL_MIN_STEPS then
        return true, steps
      end
    end
    return false, steps
  end

  local function board_model_loaded()
    local ok, loaded = VRFW.host.try_menu_command(VRFW.commands.MODEL_COMPLETE, L_STATUS, 0, 0)
    return ok and loaded == true
  end

  -- Waits until the board's model is built, at most `steps_max` steps: built, steps.
  local function model_wait(steps_max)
    return wait_loaded(board_model_loaded, steps_max)
  end

  -- The partner is in no team: his model is loaded in the one-model view menu before the scene needs it.
  local function preload_partner(handle)
    if type(handle) ~= "number" or handle == 0 then
      return false
    end
    local ok, err, recorded = model_commands(handle)
    if not ok or #recorded == 0 then
      scene_log("preload", "no model commands", tostring(err))
      return false
    end
    if not menu_exists(SCENE_MENU.MODEL_VIEW) then
      funcLuaCommand(SCENE.OPEN_MENU, SCENE_MENU.MODEL_VIEW)
      scene_view_opened = true
    end
    local steps = 0
    while steps < SCENE_PRELOAD_STEPS do
      coroutine.yield()
      steps = steps + 1
      local ok_loading, loading = VRFW.host.try_command(VRFW.commands.IS_OPENING_MENU_OBJECT, SCENE_MENU.MODEL_VIEW)
      if menu_exists(SCENE_MENU.MODEL_VIEW) and not (ok_loading and loading == true) then
        break
      end
    end
    coroutine.yield()
    model_view("VictoryRoadDeluxe.miximax_scene_model.begin_model")
    local sent = 0
    for _, command in ipairs(recorded) do
      local id = command[1]
      if command[2] == L_STATUS and not SCENE_MODEL_SKIP[id] then
        if id == SCENE.MODEL_CHANGE then
          model_view("VictoryRoadDeluxe.miximax_scene_model.run_command", VRFW.commands.MODEL_PLAY_MOTION, SCENE_MOTION.STANDING, 0, 0)
          model_view("VictoryRoadDeluxe.miximax_scene_model.run_command", id, 0, 9)
        else
          model_view("VictoryRoadDeluxe.miximax_scene_model.run_command", id, table.unpack(command, 4, command.n))
        end
        sent = sent + 1
      end
    end
    -- The board owns the wait and its one bound; the view only answers whether its model is built.
    local ready, wait = wait_loaded(function()
      local ok, loaded = model_view("VictoryRoadDeluxe.miximax_scene_model.loaded")
      return ok and loaded == true
    end, SCENE_PRELOAD_STEPS)
    scene_log("preload", VRFW.ids.hex_text(handle), "model view", tostring(scene_view_opened), "commands", sent,
      "ready", tostring(ready), "steps", steps, wait)
    return ready
  end

  -- Puts the fused look on the board's model: its look id (0 when he has none).
  local function fused_look()
    local ok, id = VRFW.host.try_command(SCENE.FORM_MODEL, chara, 1)
    id = (ok and type(id) == "number") and id or 0
    if id ~= 0 then
      show_model(chara)
      local ready, steps = model_wait(SCENE_PRELOAD_STEPS)
      scene_log("fused look", VRFW.ids.hex_text(id), "ready", tostring(ready), "steps", steps)
    end
    return id
  end

  -- Plays event `event` to its end (the screen goes black just before the end): the last phase. The live player
  -- sends menu scripts no end signal, so its tick (a framework read, no game call) is read once a frame.
  local function play_to_end(reserved, event)
    local ok, run, info = live_run(reserved, event)
    scene_log("run", event, tostring(ok), tostring(run), tostring(info))
    if not ok or run ~= true then
      return "run refused"
    end
    local frames, phase, black = 0, "starting", false
    while frames < SCENE_MAX_FRAMES do
      coroutine.yield()
      frames = frames + 1
      local ok_tick, now, seconds, total = live_tick()
      phase = ok_tick and now or "error"
      if not scene_running(phase) then
        break
      end
      if not black and phase == "running" and type(seconds) == "number" and type(total) == "number" and total > 0
          and seconds >= total - SCENE_END_BLACK then
        black = true
        funcLuaCommand(VRFW.commands.FADE, FADE_OUT, SCENE_END_FADE)
      end
    end
    if not black then
      funcLuaCommand(VRFW.commands.FADE, FADE_OUT, 0)
    end
    scene_log("back", event, phase, frames)
    return phase
  end

  -- The final shot: the board puts the fused look on its model under a white screen, then the final event plays.
  local function play_final(event)
    local r = {look = 0, phase = "not run", bars = {}}
    VRFW.host.try_command(VRFW.commands.WHITE_FADE, FADE_OUT, 0)
    VRFW.host.try_menu_command(VRFW.commands.MENU_RESUME, Board.MENU)
    local ok, id = pcall(fused_look)
    r.look = (ok and type(id) == "number") and id or 0
    VRFW.host.try_menu_command(SCENE.LAYER_VISIBLE, L_SHADOW, 0, false)
    VRFW.host.try_menu_command(VRFW.commands.MENU_SUSPEND, Board.MENU)
    -- The board drew its button guide again while it was resumed for the look.
    r.bars = scene_bars(true)
    local ok_reserve, reserved = VRFW.host.try_command(SCENE.RESERVE_EVENT, CALC_CRC(event))
    if not ok_reserve then
      r.phase = "reserve failed"
      return r
    end
    r.phase = play_to_end(reserved, event)
    return r
  end

  -- The board's model built again for its player in place (as a change of player does), without the fused look: the
  -- status base stays open, so the plate, the card and the buttons it holds stay as they were.
  local function restore_model(fused)
    if fused ~= 0 then
      VRFW.host.try_command(SCENE.FORM_CLEAR)
    end
    show_model(chara)
    local ready, steps = model_wait(SCENE_PRELOAD_STEPS)
    scene_log("model restored", "ready", tostring(ready), "steps", steps)
  end

  local function close_model_view()
    if scene_view_opened then
      VRFW.host.try_command(SCENE.CLOSE_MENU, SCENE_MENU.MODEL_VIEW)
      scene_view_opened = false
    end
  end

  -- Hides and suspends the menus under the scene: the suspended menus and the menus only hidden.
  local function hide_menus()
    local hidden, hidden_only = {}, {}
    for _, menu in ipairs(SCENE_HIDE) do
      if menu_exists(menu) then
        funcLuaMenuCommand(VRFW.commands.MENU_SUSPEND, menu)
        funcLuaMenuCommand(VRFW.commands.MENU_HIDE, 1, menu)
        hidden[#hidden + 1] = menu
      end
    end
    for _, menu in ipairs(SCENE_HIDE_ONLY) do
      if menu_exists(menu) then
        funcLuaMenuCommand(VRFW.commands.MENU_HIDE, 1, menu)
        hidden_only[#hidden_only + 1] = menu
      end
    end
    return hidden, hidden_only
  end

  local function show_menus(hidden, hidden_only)
    for i = #hidden_only, 1, -1 do
      funcLuaMenuCommand(VRFW.commands.MENU_SHOW, hidden_only[i])
    end
    for i = #hidden, 1, -1 do
      funcLuaMenuCommand(VRFW.commands.MENU_SHOW, hidden[i])
    end
    for i = #hidden, 1, -1 do
      funcLuaMenuCommand(VRFW.commands.MENU_RESUME, hidden[i])
    end
  end

  --- Plays the creation scene of the shown player's new miximax over the menus (inside the screen's action
  --- coroutine): answers true when the scene played to its end.
  function Board.miximax_scene_play()
    if chara == 0 then
      return false
    end
    local context, why = scene_context()
    if context == nil then
      scene_log("skipped", why)
      return false
    end
    local ok_tick, phase = live_tick()
    if not ok_tick or type(phase) ~= "string" then
      scene_log("skipped", "no live scene player")
      return false
    end
    local ok, go, event, map, partner, final_event, effects = VRFW.host.try_command(SCENE.PLAY, chara)
    scene_log("start", context, tostring(ok), tostring(go), tostring(event), tostring(map), tostring(partner),
      "final", tostring(final_event), "effects", tostring(effects))
    if not ok or go ~= true or type(event) ~= "string" then
      return false
    end
    local two = type(final_event) == "string" and final_event ~= ""
    VRFW.top_bar.hide(true)
    if context == "inside" then
      funcLuaCommand(SCENE.BGM_PAUSE)
    else
      funcLuaCommand(SCENE.BGM_STOP, SCENE_BGM_STOP)
    end
    funcLuaCommand(VRFW.commands.FADE, FADE_OUT, SCENE_FADE_OUT)
    wait_fade()
    -- Without a final event the fused look goes on the board's model under the black.
    local fused = two and 0 or fused_look()
    local preloaded = preload_partner(partner)
    local ok_reserve, reserved = VRFW.host.try_command(SCENE.RESERVE_EVENT, CALC_CRC(event))
    local played, main, final = false, "not run", "-"
    local hidden, hidden_only, bars = {}, {}, {}
    if ok_reserve then
      hidden, hidden_only = hide_menus()
      bars = scene_bars(true)
      if context ~= "inside" then
        funcLuaCommand(SCENE.CRAFT_OBJ, SCENE_BACKGROUND)
      end
      main = play_to_end(reserved, event)
      played = main == "done"
      if played and two then
        local r = play_final(final_event)
        fused, final = r.look, r.phase
        for _, bar in ipairs(r.bars) do
          bars[#bars + 1] = bar
        end
      end
    end
    scene_log("summary", "partner model ready", tostring(preloaded), "main", main, "final", final,
      "look", VRFW.ids.hex_text(fused))
    scene_bars(false, bars)
    show_menus(hidden, hidden_only)
    close_model_view()
    restore_model(fused)
    VRFW.host.try_command(SCENE.END, played and "played over the menus" or "not played")
    VRFW.top_bar.hide(false)
    funcLuaCommand(SCENE.BGM_RESUME)
    funcLuaCommand(VRFW.commands.FADE, FADE_IN, SCENE_FADE_IN)
    wait_fade()
    return played
  end

  -- The notice of a miximax made while the board was away (the scene took the player to another place).
  local function back_notice()
    for _ = 1, SCENE_BACK_STEPS do
      coroutine.yield()
    end
    wait_fade()
    local _, partner_chara = VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_MIXIMAX_GET@, chara)
    local name = VRFW.host.command(VRFW.commands.CHARA_NAME, VRFW.ids.unsigned(tonumber(partner_chara) or 0))
    VRFW.menu_input.set(Board.MENU, false)
    VRFW.question.notice(Board.text(SCENE_TEXT_ASSIGNED, type(name) == "string" and name or ""))
    VRFW.menu_input.set(Board.MENU, true)
  end

  -- The board opened again on the player of a pending scene shows its notice; the pending scene ends either way.
  local board_init = Board.init
  function Board.init()
    local ok, pending, base = VRFW.host.try_command(SCENE.STATE)
    VRFW.host.try_command(SCENE.END, "skill board opened")
    board_init()
    if ok and pending == true and type(base) == "number" and VRFW.ids.unsigned(base) == VRFW.ids.unsigned(chara) then
      scene_log("back on the card", VRFW.ids.hex_text(chara))
      Board.run(back_notice)
    end
  end
end)()
