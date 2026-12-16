-- ===== EVT pachanga field BEGIN =====
do
  -- armed: the next Step asks the friendly journal. Set at the menu's open and by every menu change somewhere
  -- (VRFW.menu.presence.on_change: a match's start and its way back both open and close menus); cleared when the
  -- journal holds no title-return pachanga or the game is in a match, so idle frames call nothing (owner rule: menus
  -- event-driven, no per-frame game calls). A pachanga waiting for its title stays armed for the two frames it checks.
  local G = {steps = 0, done = false, armed = true, listening = false, deaf = false}
  local function listen()
    if G.listening then
      return
    end
    G.listening = true
    local presence = VRFW.menu and VRFW.menu.presence
    if presence == nil or type(presence.on_change) ~= "function"
        or not presence.on_change("VRFW.friendly_match_field", function() G.armed = true end) then
      G.deaf = true                                  -- no news reaches this script: every Step asks (presence contract)
    end
  end
  local function tick(where, now)
    local P = VRFW.friendly_match
    if G.done or type(P) ~= "table" then
      return
    end
    listen()
    G.armed = G.deaf == true
    local st = P.state()
    if not (st.phase >= 2 and st.phase <= 3 and st.ret == 1 and st.field_net) then
      G.steps = 0
      return
    end
    local ok, soccer = pcall(funcLuaCommand, @crc:CMND_IS_SOCCER_MODE@)
    if ok and soccer == true then
      G.steps = 0
      return
    end
    G.steps = G.steps + 1
    if not now and G.steps < 2 then
      G.armed = true
      return
    end
    G.done = true
    P.log("field after the pachanga -> title", where, tostring(st.id))
    pcall(funcLuaCommand, VRFW.commands.FADE, 1, 0)          -- black at once: no frame of the field
    if type(funcLuaMenuCommand) == "function" then
      pcall(funcLuaMenuCommand, VRFW.commands.NEXT_ROOT_MENU, 0)      -- no next-state menu (retail BackToTitle)
    end
    pcall(funcLuaCommand, VRFW.commands.SKIP_PRESS_START, true)          -- no press-start screen
    pcall(funcLuaCommand, @crc:CMND_GAME_RESET@)
    pcall(funcLuaCommand, VRFW.commands.SCENE_END_WAIT, 0.5)
  end
  VRFW.friendly_match_field_tick = tick
  local init = OnInit
  function OnInit(...)
    local r = table.pack(init and init(...))
    pcall(tick, "menu open", false)
    return table.unpack(r, 1, r.n)
  end
  if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(OnInit, init) end
  local step = Step
  -- frame-calls: asks the journal only while armed (the menu's open, a menu change somewhere, a pachanga waiting for
  -- its second frame); idle frames call nothing
  function Step(...)
    local r = table.pack(step and step(...))
    if G.armed and not G.done then
      pcall(tick, "menu step", false)
    end
    return table.unpack(r, 1, r.n)
  end
  if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(Step, step) end
end
-- ===== EVT pachanga field END =====
