-- lua_patch.scope: lazy

-- BasicQOL passive editor session: a menu asks the player plate to edit a player's passives, may suspend its own layer
-- group and waits until the plate ends the session (docs/mods/basicqol.md, B13).
BasicQOL = BasicQOL or {}
if BasicQOL.passive_session == nil then
  local C = VRFW.commands
  local S = {
    -- The menu parameters of a session: the player the plate takes, the menu that owns the button guide, and the
    -- plate's answer that the session ended.
    KEY_REQUEST = "basicqol_passive_edit_request",
    KEY_PARENT = "basicqol_passive_edit_parent",
    KEY_DONE = "basicqol_passive_edit_done",
    -- The menu event a request is sent with: the plate reads the request parameters when it hears it (and once when it
    -- comes up), not every frame.
    REQUEST_EVENT = "BasicQOL.passive_session.request",
    SOUND_REFUSED = VRFW.crc32("sy0003"),
    -- The game's passive slots of a card (CMND_GET_CHARA_TEAM_PASSIVE_INFO slots 0-4).
    SLOT_COUNT = 5,
    tunables = {},
  }
  BasicQOL.passive_session = S
  local log = VRFW.logger.new("BasicQOL passive session")

  --- BasicQOL.passive_session.tunable(key): a number of options.toml [config.passives], or nil (logged once) when missing.
  function S.tunable(key)
    local value = S.tunables[key]
    if value == nil then
      value = VRFW.host.command(C.VRFW_CONFIG_GET, "BasicQOL", "passives." .. key)
      if type(value) ~= "number" then
        log("options.toml [config.passives] " .. key .. " missing")
        value = false
      end
      S.tunables[key] = value
    end
    return value or nil
  end

  -- Waits until the plate ends the session; false when the plate never took the request.
  local function wait_for_plate(frames_to_take)
    local waited = 0
    while true do
      coroutine.yield()
      if VRFW.param.has(S.KEY_DONE) then
        VRFW.param.clear(S.KEY_DONE)
        return true
      end
      if VRFW.param.has(S.KEY_REQUEST) then
        waited = waited + 1
        if waited > frames_to_take then
          VRFW.param.clear(S.KEY_REQUEST)
          VRFW.param.clear(S.KEY_PARENT)
          VRFW.host.command(C.SND_PLAY_SE, S.SOUND_REFUSED)
          return false
        end
      end
    end
  end

  -- How a session takes the asking menu off the screen, once at the start and back once at the end: rules.hide_menu
  -- suspends that layer group (the bank popup); with no rules.hide_menu the session leaves the asking screen as it is
  -- (the team dock veils its lineup screen itself, BasicQOL.passive_dock.edit).
  local function screen_hider(rules)
    local menu = type(rules) == "table" and rules.hide_menu or nil
    if type(menu) ~= "number" then
      return 0, function() end, function() end
    end
    return menu, function()
      VRFW.host.menu_command(C.SUSPEND_LAYER_GROUP, menu, 1)
    end, function()
      VRFW.host.menu_command(C.RESUME_LAYER_GROUP, menu, 1)
    end
  end

  --- BasicQOL.passive_session.run(handle, parent, rules): runs an editor session for a player from a menu coroutine; the layer group of rules.hide_menu, when given, is suspended until the plate ends it (once, not per frame). Answers whether the plate took it.
  function S.run(handle, parent, rules)
    local menu, hide, show = screen_hider(rules)
    local frames_to_take = S.tunable("editor_take_frames")
    if frames_to_take == nil then
      return false
    end
    hide()
    log("open: suspended layer group (0 = none)", menu)
    VRFW.param.clear(S.KEY_DONE)
    VRFW.param.replace(S.KEY_PARENT, parent or 0)
    VRFW.param.replace(S.KEY_REQUEST, handle)
    VRFW.menu_event.emit(S.REQUEST_EVENT)
    local taken = wait_for_plate(frames_to_take)
    coroutine.yield()
    show()
    log("close: resumed layer group (0 = none)", menu, "taken", tostring(taken))
    return taken
  end
end
