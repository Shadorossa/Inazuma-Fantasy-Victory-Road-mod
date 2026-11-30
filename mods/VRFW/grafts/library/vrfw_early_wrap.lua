-- Advanced: VRFW early wrap: graft text that can run before the menu library (an include's child chunk) wraps a retail
-- function through VRFW.host.wrap, now when the host exists, else through VRFW.host_queue when the host loads.

--- Advanced: Wraps retail global `name` with make(previous) through VRFW.host.wrap, or queues the wrap until VRFW.host loads.
local function wrap_when_hosted(name, make, spec)
  if type(VRFW) == "table" and type(VRFW.host) == "table" then
    return VRFW.host.wrap(name, make, spec)
  end
  VRFW = VRFW or {}
  VRFW.host_queue = VRFW.host_queue or {}
  table.insert(VRFW.host_queue, { "wrap", name, make, spec })
  return true
end
