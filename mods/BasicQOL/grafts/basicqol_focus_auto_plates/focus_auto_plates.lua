-- BasicQOL: the AUTO plates of a focus battle stay hidden and are never selected (the auto-run is refused by a rule).
VRFW.host.wrap_once("SetAutoButtonVisible", "BasicQOL.focus_auto_plates", function(orig, _, ...)
  return orig(false, ...)
end)
VRFW.host.wrap_once("SelectAutoButton", "BasicQOL.focus_auto_plates", function()
end)
