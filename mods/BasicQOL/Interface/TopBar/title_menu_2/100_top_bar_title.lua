-- BasicQOL top bar, title side (Interface/TopBar/top_bar.toml [VRFW.MenuTopBarTitle]): when a shortcut could not skip the title,
-- the title presses the mode item the shortcut asked for, behind a black screen.
BasicQOL = BasicQOL or {}
if BasicQOL.top_bar_title == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local T = {
    GO_PARAM = crc32("basicqol_topbar_go"),
    READY_PARAM = crc32("basicqol_title_ready"),
    CURSOR = crc32("cmn05_01_coursor"),
    MENU = crc32("title_menu_2"),
    UPPER_ROW = crc32("title00_07_item_button_upper"),
    -- The title list index of the mode row the item is pressed on.
    MODE_ROW = 2,
    -- Frames the title waits before it looks at the mode row, and the most it waits for the row to be ready.
    ROW_SETTLE = 30,
    ROW_WAIT = 900,
    -- Frames the title waits for title_main to read requests before it presses anyway.
    READY_WAIT = 2400,
    -- Frames after the press: the title still here means the press was lost.
    ALIVE = 3600,
    -- Seconds of the fade back in when the hand-off gives up.
    FADE_IN = 0.3,
    pending = nil, frames = 0, fired = 0, force = nil, row_ok = false, unready = false,
  }
  BasicQOL.top_bar_title = T
  local log = VRFW.logger.new("BasicQOL top_bar title")

  -- Clears the hand-off and shows the title again.
  local function give_up(why)
    log("give up", tostring(T.pending), why)
    local fired = T.fired > 0
    T.pending, T.fired, T.force = nil, 0, nil
    VRFW.host.command(C.FADE, 0, T.FADE_IN)
    if fired then
      VRFW.host.menu_command(C.SET_LAYER_VISIBLE, T.CURSOR, 0, true)
      VRFW.menu_input.set(T.MENU, true)
    end
  end

  -- Presses the asked item once the mode row and title_main are ready.
  local function step()
    if T.pending == nil then
      return
    end
    T.frames = T.frames + 1
    if T.fired > 0 then
      T.fired = T.fired + 1
      if T.fired > T.ALIVE then
        give_up("the title did not leave after OnEnter")
      end
      return
    end
    VRFW.host.command(C.FADE, 1, 0)
    local pos = GetLayerIndexFromItemListIdx(T.MODE_ROW)
    if not T.row_ok then
      if T.frames > T.ROW_WAIT then
        give_up("the mode row never got ready")
        return
      end
      if T.frames < T.ROW_SETTLE or IsEnableMenuItemButton(pos, true) ~= true then
        return
      end
      T.row_ok = true
    end
    if not VRFW.param.has(T.READY_PARAM) then
      if T.frames < T.READY_WAIT then
        return
      end
      if not T.unready then
        T.unready = true
        log("title_main never reported reading requests: press anyway", T.frames)
      end
    end
    T.fired = 1
    log("press", tostring(T.pending), pos, T.frames)
    T.force = T.pending
    local ok, r = pcall(OnEnter, T.UPPER_ROW, pos)
    T.force = nil
    if not ok then
      T.fired = 0
      give_up("OnEnter error " .. tostring(r))
    elseif r == 1 then
      T.fired = 0
      give_up("OnEnter refused")
    end
  end

  VRFW.host.wrap("OnInit", function(init)
    return function(...)
      local go = VRFW.param.has(T.GO_PARAM) and VRFW.param.get(T.GO_PARAM) or nil
      VRFW.param.clear(T.GO_PARAM)
      VRFW.param.clear(T.READY_PARAM)
      if type(go) == "number" and go ~= 0 then
        T.pending, T.frames, T.fired, T.force, T.row_ok, T.unready = VRFW.ids.unsigned(go), 0, 0, nil, false, false
        log("hand-off", tostring(T.pending))
        VRFW.host.command(C.FADE, 1, 0)
      end
      return init(...)
    end
  end, { id = "BasicQOL.top_bar_title.OnInit" })

  VRFW.host.wrap("GetTitleMenuItemId", function(get)
    return function(...)
      if T.force ~= nil then
        return T.force
      end
      return get(...)
    end
  end, { id = "BasicQOL.top_bar_title.GetTitleMenuItemId" })

  VRFW.host.wrap("IsEnableMenuItemButton", function(enabled)
    return function(...)
      if T.force ~= nil then
        return true
      end
      return enabled(...)
    end
  end, { id = "BasicQOL.top_bar_title.IsEnableMenuItemButton" })

  -- frame-calls: works only while a top bar hand-off is pending (T.pending), bounded by its wait frames; idle frames
  -- call nothing
  VRFW.host.wrap("Step", function(original)
    return function(...)
      local r = table.pack(original(...))
      local ok, err = pcall(step)
      if not ok then
        log("error", tostring(err))
        T.pending, T.force = nil, nil
        VRFW.host.command(C.FADE, 0, T.FADE_IN)
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "BasicQOL.top_bar_title.Step" })
end
