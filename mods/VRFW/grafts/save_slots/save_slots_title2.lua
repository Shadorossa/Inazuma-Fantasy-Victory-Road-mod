-- EVT save_slots, title_menu_2 side.
if VRFW.host ~= nil then
  VRFW.host.on("title_menu_2", "OnInit", {
    id = "save_engine.slot_commit",
    phase = "before",
    priority = -1000,
    fn = function()
      if (VRFW.save_slots ~= nil and type(VRFW.save_slots.commit_pending) == "function") then
        VRFW.save_slots.commit_pending()
      end
    end,
  })
else
  local init = OnInit
  function OnInit(...)
    if (VRFW.save_slots ~= nil and type(VRFW.save_slots.commit_pending) == "function") then
      pcall(VRFW.save_slots.commit_pending)
    end
    return init(...)
  end
  if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(OnInit, init) end
end

do
  local TITLE_MENU, FADE, TRIES, RETRY_FRAMES = 3874253475 --[[title_menu_2]], 609722083, 3, 120
  local fwd = nil

  local function Log(...)
    pcall(funcLuaCommand, VRFW.commands.VRFW_LOG, "save_slots", ...)
  end

  local function Forward()
    for try = 1, TRIES do
      local how = VRFW.slots.forward(Log)
      if how == "straight" or how == "title" then
        while true do
          coroutine.yield()
        end
      end
      Log("root menu forward refused (try", try, "of", TRIES .. ")")
      for _ = 1, RETRY_FRAMES do
        coroutine.yield()
      end
    end
    Log("root menu forward: given up, the title stays")
    pcall(funcLuaCommand, FADE, 0, 0.3)
    pcall(funcLuaMenuCommand, 1558704558 --[[menu active]], TITLE_MENU, true)
  end

  local function Start()
    fwd = nil
    if type(VRFW.slots) ~= "table" or not VRFW.slots.available() then
      return
    end
    local ok, active = pcall(funcLuaCommand, VRFW.commands.VRFW_SLOT_ACTIVE)
    if not ok or type(active) ~= "number" then
      return
    end
    local owner, enterable, root = VRFW.slots.reserved(active)
    if owner == nil or root == nil or not enterable then
      return
    end
    Log("title of slot", active, "opens", root, "as its scene root: black, forwarding")
    pcall(funcLuaCommand, FADE, 1, 0)
    pcall(funcLuaMenuCommand, 1558704558 --[[menu active]], TITLE_MENU, false)
    fwd = { co = coroutine.create(Forward) }
  end

  local function Step()
    if fwd == nil or coroutine.status(fwd.co) == "dead" then
      return
    end
    local ok, err = coroutine.resume(fwd.co)
    if not ok then
      Log("root menu forward failed:", tostring(err))
      fwd = nil
    end
  end

  if VRFW.host ~= nil then
    VRFW.host.on("title_menu_2", "OnInit", { id = "save_engine.root_slot_title", phase = "after", fn = function() Start() end })
    VRFW.host.on("title_menu_2", "Step", { id = "save_engine.root_slot_step", phase = "after", fn = function() Step() end })
  end
end
