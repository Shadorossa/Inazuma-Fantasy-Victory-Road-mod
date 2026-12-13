-- vrfw: order = 160
-- VRFW's scripts of Framework Debug: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).

DebugSwitch = DebugSwitch or {}

local logged = {}

function DebugSwitch.Get(name)
  if type(name) ~= "string" or not name:find("^[%w_]+$") then
    return false
  end
  local on = VRFW.files.config("debug." .. name) == true
  if on and not logged[name] then
    logged[name] = true
    VRFW.log("debug: [debug] " .. name .. " is on")
  end
  return on
end
