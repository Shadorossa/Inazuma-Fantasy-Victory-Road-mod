-- Advanced: VRFW early paint: graft text that can run before the paint library (an include's child chunk, a block appended
-- to a menu script) registers an every-setup paint through VRFW.paint.every, now when the library is loaded, else
-- through VRFW.host_queue once the menu's host settles (after every patch file ran, before any instance setup).

--- Advanced: Registers fn(layer, inst) under `id` to run at the setup of every layer instance of this script (VRFW.paint.every), now or once the host settles.
local function paint_every_when_loaded(id, fn)
  if type(VRFW) == "table" and type(VRFW.paint) == "table" then
    return VRFW.paint.every(id, fn)
  end
  VRFW = VRFW or {}
  VRFW.host_queue = VRFW.host_queue or {}
  table.insert(VRFW.host_queue, { "call", function() VRFW.paint.every(id, fn) end })
end
