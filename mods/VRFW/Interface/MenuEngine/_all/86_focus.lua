-- lua_patch.scope: lazy

-- VRFW.focus: the control focus of a menu layer read and moved by name, so no graft sends the raw focus commands or polls them itself.
if VRFW.focus == nil then
  local C = VRFW.commands
  local Focus = {
    LOOK = VRFW.crc32("Focus"),   -- the animation type of a row's focus look
    LOOK_ON = 0,                  -- its clip when the row takes the focus
    LOOK_OFF = 2,                 -- its clip when the row loses the focus
  }
  local last_seen = {}   -- layer -> the instance VRFW.focus.changed answered last

  local function menu_command(id, ...)
    return VRFW.host.menu_command(id, ...)
  end

  --- VRFW.focus.get(layer): the instance of `layer` (the crc of its name) that holds the control focus, or nil when none does. Call only from OnInit, Step or another callback.
  function Focus.get(layer)
    local index = menu_command(C.FOCUS_INDEX, layer)
    if type(index) == "number" and index >= 0 then
      return index
    end
    return nil
  end

  --- VRFW.focus.count(layer): how many instances `layer` has. Call only from OnInit, Step or another callback.
  function Focus.count(layer)
    local count = menu_command(C.GET_CREATE_LAYER_NUM, layer)
    return type(count) == "number" and count or 0
  end

  local function play_look(layer, index, clip, part)
    if part ~= nil then
      menu_command(C.PLAY_ANIME_TYPE, layer, index, Focus.LOOK, clip, part)
    end
  end

  --- VRFW.focus.set(layer, index[, look]): moves the control focus of `layer` to instance `index`; look.part (a crc) plays the focus look of that part on both rows, look.cursor (a crc) moves that cursor attach there. Answers false when the layer has no such instance. Call only from OnInit, Step or another callback.
  function Focus.set(layer, index, look)
    local count = Focus.count(layer)
    if index < 0 or index >= count then
      return false
    end
    look = look or {}
    local from = Focus.get(layer)
    if from ~= nil and from ~= index then
      menu_command(C.FOCUS_SET, layer, from, false)
      play_look(layer, from, Focus.LOOK_OFF, look.part)
    end
    menu_command(C.FOCUS_SET, layer, index, true)
    play_look(layer, index, Focus.LOOK_ON, look.part)
    if look.cursor ~= nil then
      menu_command(C.SET_CURSOR_LOCATOR, layer, look.cursor, index, count)
    end
    return true
  end

  --- VRFW.focus.enable(layer, on): lets the control focus enter `layer` or keeps it out. Call only from OnInit, Step or another callback.
  function Focus.enable(layer, on)
    menu_command(C.SET_ENABLE_CTRL_FOCUS, layer, on == true)
  end

  --- VRFW.focus.active(layer): whether `layer` takes the control focus now. Call only from OnInit, Step or another callback.
  function Focus.active(layer)
    return menu_command(C.IS_CTRL_FOCUS_ACTIVE, layer) == true
  end

  --- VRFW.focus.changed(layer): the focused instance of `layer` when it is not the one this function answered last, else nil; the first call answers the current one. Call only from OnInit, Step or another callback.
  function Focus.changed(layer)
    local index = Focus.get(layer)
    if index == last_seen[layer] then
      return nil
    end
    last_seen[layer] = index
    return index
  end

  --- VRFW.focus.forget(layer): VRFW.focus.changed answers the current instance of `layer` again at its next call. Safe at load.
  function Focus.forget(layer)
    last_seen[layer] = nil
  end

  --- Menu focus: VRFW.focus.get, set, count, enable, active, changed and forget. Safe at load.
  VRFW.focus = Focus
end
