-- lua_patch.scope: every (wraps Step at load)

-- menu_scene (VRFW): MENU PICK.
if VRFW.menu_pick == nil then
  local P = {
    PICK_LAYER = VRFW.name_ids.vrfw_menu_scene_pick_layer,   -- param vrfw_menu_scene_pick_layer
    PICK_INDEX = VRFW.name_ids.vrfw_menu_scene_pick_index,   -- param vrfw_menu_scene_pick_index (entry + 1)
    PICK_OPTION = VRFW.name_ids.vrfw_menu_scene_pick_option,   -- param vrfw_menu_scene_pick_option (option + 1)
    PICK_RETURN = VRFW.name_ids.vrfw_menu_scene_pick_return,
    OPEN_MENU = VRFW.commands.OPEN_MENU_OBJECT,
    MENU_EXISTS = VRFW.commands.IS_EXIST_MENU_OBJECT,   -- CMND_IS_EXIST_MENU_OBJECT (menu) (menu command)
    BRIGHT_FADE = VRFW.commands.FADE,
    LAYER_NUM = VRFW.commands.GET_CREATE_LAYER_NUM,    -- CMND_GET_CREATE_LAYER_NUM (layer)
    FOCUS_ACTIVE = VRFW.commands.IS_CTRL_FOCUS_ACTIVE,  -- (layer) -> the layer holds the control focus
    FOCUS_INDEX = VRFW.commands.FOCUS_INDEX,  -- (layer) -> its focused instance
    FOCUS_MARK = VRFW.commands.SET_FOCUS,   -- (layer, instance, true): the focus moves there
    WHITE_FADE = VRFW.commands.WHITE_FADE,   -- (alpha, seconds): the full-screen white fade (the title's)
    READY_FRAMES = 15,
    RELEASE_FRAMES = 20,
    GIVE_UP_FRAMES = 600,
    ANSWER_FRAMES = 600,
  }
  local st = { layer = nil, row = nil, frames = 0, ready = 0, marked = false, co = nil, after = nil, option = -1,
    answering = false, hooked = false, back_to_title = false, opened = nil, opened_up = 0, back_co = nil }
  --- Internal: State of the menu pick: presses a list entry requested by another screen.
  VRFW.menu_pick = st

  local logger
  local function Log(...)
    logger = logger or VRFW.logger.new("menu_scene")
    logger("menu_pick", ...)
  end
  local function White(on)
    VRFW.host.command(P.WHITE_FADE, on and 1 or 0, on and 0 or 0.3)
  end

  -- The pick request is looked for when this script starts and again after each menu change anywhere (the title sets it,
  -- then the next menu opens: VRFW.menu.presence), not every frame (VRFW.param.has every frame in every menu with a Step
  -- was ~900 commands a second, audit 2026-11-29 item 10); while a request is there and its layer not made yet, every frame.
  local armed, listening = true, nil   -- listening: nil = not asked yet, false = no news reaches this script
  local function Take()
    if listening == nil then
      listening = VRFW.menu.presence.on_change("VRFW.menu_pick", function() armed = true end)
    end
    if not armed then return false end
    if not VRFW.param.has(P.PICK_LAYER) then
      armed = not listening          -- with no news, looked for every frame
      return false
    end
    local layer = tonumber(VRFW.param.get(P.PICK_LAYER)) or 0
    if layer < 0 then layer = layer + 4294967296 end
    local n = VRFW.host.menu_command(P.LAYER_NUM, layer)
    if type(n) ~= "number" or n <= 0 then return false end     -- not this menu
    local row = (tonumber(VRFW.param.get(P.PICK_INDEX)) or 0) - 1
    --- Internal: option index requested, or -1.
    st.option = -1
    if VRFW.param.has(P.PICK_OPTION) then st.option = (tonumber(VRFW.param.get(P.PICK_OPTION)) or 0) - 1 end
    --- Internal: True when the pick was asked to return to the title.
    st.back_to_title = VRFW.param.has(P.PICK_RETURN)
    VRFW.param.clear(P.PICK_LAYER)
    VRFW.param.clear(P.PICK_INDEX)
    VRFW.param.clear(P.PICK_OPTION)
    if st.back_to_title then VRFW.param.clear(P.PICK_RETURN) end
    if row < 0 or row >= n then
      Log(string.format("layer 0x%08X: entry %d of %d: not picked", layer, row, n))
      return false
    end
    st.layer, st.row, st.frames, st.ready, st.marked = layer, row, 0, 0, false
    Log(string.format("layer 0x%08X entry %d asked by the menu scene", layer, row))
    return true
  end

  -- the entry's own choice (its sub-window and its confirmation) is answered by VRFW.row_choice
  local function Pressed(nxt, h, ...)
    if h == P.OPEN_MENU and st.opened == nil then
      st.opened = ...
      Log(string.format("the press opens menu 0x%08X", (tonumber(st.opened) or 0) % 4294967296))
    end
    if h == P.BRIGHT_FADE and st.back_to_title and st.opened and (...) == 0 and VRFW.host.menu_command(P.MENU_EXISTS, st.opened) ~= true then
      Log("the fade back into this menu skipped: back to the title")
      return true
    end
    return nxt(h, ...)
  end

  local function Wrap(on)
    if on and not st.hooked then
      st.hooked = true
      VRFW.host.hook_command({ P.OPEN_MENU, P.BRIGHT_FADE }, Pressed,
        "VRFW.menu_pick")
    elseif not on and st.hooked then
      VRFW.host.unhook_command("VRFW.menu_pick")
      st.hooked = false
    end
  end

  local function Answer(on)
    if on and not st.answering then
      st.answering, st.answer_frames = true, 0
      VRFW.row_choice.start(st.option)
      Log("option", st.option, "answered for the entry's own choice")
    elseif not on and st.answering then
      st.answering = false
      VRFW.row_choice.stop()
    end
  end

  local function PickStep()
    if st.co ~= nil then
      if coroutine.status(st.co) ~= "dead" then
        local ok, err = coroutine.resume(st.co)
        if not ok then Log("press error:", tostring(err)) st.co = nil end
      else
        st.co = nil
      end
      -- the option's answers (and the white) end once the menu the press opened is up a moment, or the press ended
      if st.answering then
        st.answer_frames = (st.answer_frames or 0) + 1
        if st.opened and VRFW.host.menu_command(P.MENU_EXISTS, st.opened) == true then st.opened_up = st.opened_up + 1 end
        if st.co == nil or st.opened_up >= P.RELEASE_FRAMES or st.answer_frames > P.ANSWER_FRAMES then
          Answer(false)
          st.after = st.opened_up >= P.RELEASE_FRAMES and P.RELEASE_FRAMES or 0   -- the opened menu already waited
          Log("the option's answers off:", st.co == nil and "the press ended" or (st.opened_up > 0 and "the opened menu is up" or "time"))
        end
      end
      if st.co == nil then
        Wrap(false)
        -- Back from the opened menu came here: this menu's own Back to the title (return = "title")
        if st.back_to_title and st.opened and VRFW.host.menu_command(P.MENU_EXISTS, st.opened) ~= true then
          st.back_to_title = false
          if type(BackToTitle) == "function" then
            st.back_co = coroutine.create(BackToTitle)
            Log("back from the opened menu: this menu's BackToTitle")
          else
            Log("back from the opened menu: this menu has no BackToTitle (left to the player)")
          end
        end
      end
    end
    if st.back_co ~= nil then
      if coroutine.status(st.back_co) ~= "dead" then
        local ok, err = coroutine.resume(st.back_co)
        if not ok then Log("BackToTitle error:", tostring(err)) st.back_co = nil end
      else
        st.back_co = nil
      end
    end
    if st.after ~= nil and not st.answering then
      st.after = st.after + 1
      if st.after >= P.RELEASE_FRAMES then
        st.after = nil
        White(false)
        Log("white released")
      end
    end
    if st.layer == nil and not Take() then return end
    if st.layer == nil then return end
    White(true)
    --- Internal: frames waited for the pick.
    st.frames = st.frames + 1
    if st.frames > P.GIVE_UP_FRAMES then
      Log("entry", st.row, "not picked: the list never took the focus")
      st.layer = nil
      White(false)
      return
    end
    if VRFW.host.menu_command(P.FOCUS_ACTIVE, st.layer) ~= true then st.ready = 0 return end
    --- Internal: frames the list has held the focus.
    st.ready = st.ready + 1
    if st.ready < P.READY_FRAMES then return end
    if VRFW.host.menu_command(P.FOCUS_INDEX, st.layer) ~= st.row then
      if not st.marked then
        st.marked = true
        VRFW.host.menu_command(P.FOCUS_MARK, st.layer, st.row, true)
      end
      return
    end
    local layer, row = st.layer, st.row
    st.layer, st.after = nil, 0
    if type(OnDecideFocus) ~= "function" then
      Log("entry", row, "focused, no OnDecideFocus: left to the player")
      return
    end
    Log("entry", row, "pressed", st.option >= 0 and ("option " .. st.option) or "")
    st.opened, st.opened_up = nil, 0
    if st.option >= 0 or st.back_to_title then Wrap(true) end
    if st.option >= 0 then Answer(true) end
    --- Internal: coroutine pressing the entry.
    st.co = coroutine.create(function() OnDecideFocus(layer, row) end)
    local ok, err = coroutine.resume(st.co)
    if not ok then Log("press error:", tostring(err)) st.co = nil end
  end

  if type(Step) == "function" then
    local step_before = Step
    -- the step's results, once the pick ran (no table per frame)
    local function after_step(...)
      local ok, err = pcall(PickStep)
      if not ok then Log("error:", tostring(err)) end
      return ...
    end
    Step = function(...)
      return after_step(step_before(...))
    end
    -- the host sees its hook points still run under this wrapper
    VRFW.host.record_wrapper(Step, step_before)
  end
end
