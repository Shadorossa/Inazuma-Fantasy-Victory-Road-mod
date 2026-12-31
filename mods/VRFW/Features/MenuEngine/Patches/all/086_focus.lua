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
  local kinds = {}       -- owner -> the kind it shows for the focused row of this screen (VRFW.focus.show_kind)
  local declared = {}    -- input action id -> its declaration { focus ("" = none), pad, key } (false = not declared), asked once per VM
  local takers = {}      -- input action id -> what its press runs in this VM (VRFW.focus.take)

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

  --- VRFW.focus.show_kind(owner, kind): `owner` (a mod's name) shows the focused row of this screen as `kind` (one of the input actions' focus kinds: "model" = a 3D model of the row), or stops showing it (kind nil). Set it before the game fills the row's card, so the button guide the fill sets reads it. Safe at load.
  function Focus.show_kind(owner, kind)
    kinds[owner] = kind
  end

  --- VRFW.focus.kind(): what the player has in front for the focused row of this screen: the kind a mod shows for it (VRFW.focus.show_kind), else "row". An input action declared with `focus` acts only while this answers its focus, so two actions on one button and screen never take the same press. Safe at load.
  function Focus.kind()
    local _, kind = next(kinds)
    return kind or "row"
  end

  -- The declaration of input action `action`, or false (logged once) when no mod declares it.
  local function declaration(action)
    local kept = declared[action]
    if kept == nil then
      local decl = VRFW.host.command(VRFW.commands.VRFW_INPUT_ACTION, action)
      if type(decl) == "table" and decl.declared == 1 then
        kept = { focus = type(decl.focus) == "string" and decl.focus or "", pad = decl.pad or -1, key = decl.key or -1 }
      else
        kept = false
        VRFW.host.command(VRFW.commands.VRFW_LOG, "VRFW.focus", "no input action " .. tostring(action))
      end
      declared[action] = kept
    end
    return kept
  end

  --- VRFW.focus.acts(action): whether the input action `action` (its id, `[[VRFW.Menu.InputAction]]`) acts on what is focused now: true when it declares no `focus`, else when VRFW.focus.kind() answers its focus. Its handler and its guide entry ask it, so a press of a button two actions share on one screen reaches only the one of the focused thing. Call only from OnInit, Step or another callback.
  function Focus.acts(action)
    local decl = declaration(action)
    return decl ~= false and (decl.focus == "" or decl.focus == Focus.kind())
  end

  --- VRFW.focus.take(action, handler): `handler()` is what a press of input action `action` (its id, declared with `focus`) does on this screen; VRFW.focus.press runs it. The last handler of an action stays. Safe at load.
  function Focus.take(action, handler)
    takers[action] = handler
  end

  -- Whether two declarations have the same default pad button or keyboard key.
  local function share_button(a, b)
    return (a.pad >= 0 and a.pad == b.pad) or (a.key >= 0 and a.key == b.key)
  end

  --- VRFW.focus.press(action): the screen's input row of `action` sent its press: runs the handler (VRFW.focus.take) of the action that acts on what is focused now, `action` itself or the one that shares its default button. The game fires only the first input row a layer has for a button, so the row that hears the press may be the other action's. Answers whether a handler ran. Call only from OnFunction.
  function Focus.press(action)
    if Focus.acts(action) then
      if takers[action] == nil then
        return false
      end
      takers[action]()
      return true
    end
    local pressed = declaration(action)
    for other, handler in pairs(takers) do
      local decl = declaration(other)
      if pressed ~= false and decl ~= false and decl.focus ~= "" and share_button(pressed, decl) and Focus.acts(other) then
        handler()
        return true
      end
    end
    return false
  end

  --- Menu focus: VRFW.focus.get, set, count, enable, active, changed, forget, show_kind, kind, acts, take and press. Safe at load.
  VRFW.focus = Focus
end
