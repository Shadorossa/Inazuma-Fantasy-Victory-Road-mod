-- ===== EVT pachanga field BEGIN =====
do
  local G = {steps = 0, done = false}
  local function tick(where, now)
    local P = VRFW.friendly_match
    if G.done or type(P) ~= "table" then
      return
    end
    local st = P.state()
    local ok, soccer = pcall(funcLuaCommand, @crc:CMND_IS_SOCCER_MODE@)
    if not (st.phase >= 2 and st.phase <= 3 and st.ret == 1 and st.field_net) or (ok and soccer == true) then
      G.steps = 0
      return
    end
    G.steps = G.steps + 1
    if not now and G.steps < 2 then
      return
    end
    G.done = true
    P.log("field after the pachanga -> title", where, tostring(st.id))
    pcall(funcLuaCommand, 609722083, 1, 0)          -- black at once: no frame of the field
    if type(funcLuaMenuCommand) == "function" then
      pcall(funcLuaMenuCommand, 3479138216, 0)      -- no next-state menu (retail BackToTitle)
    end
    pcall(funcLuaCommand, 937976662, true)          -- no press-start screen
    pcall(funcLuaCommand, @crc:CMND_GAME_RESET@)
    pcall(funcLuaCommand, 769636339, 0.5)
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
  function Step(...)
    local r = table.pack(step and step(...))
    pcall(tick, "menu step", false)
    return table.unpack(r, 1, r.n)
  end
  if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(Step, step) end
end
-- ===== EVT pachanga field END =====
