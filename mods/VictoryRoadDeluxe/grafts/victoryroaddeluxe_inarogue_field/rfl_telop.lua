-- ===== EVT inarogue field BEGIN =====
do
@COMMON@
  local steps = 0
  local function hideTelop()
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, @crc:act02_01_telop@, 0, false)
  end
  for _, name in ipairs({"SetupLog", "PlayStampAnime"}) do
    local orig = _ENV[name]
    if type(orig) == "function" then
      _ENV[name] = function(...)
        if RF.inRogue() then
          hideTelop()
          return
        end
        return orig(...)
      end
      if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(_ENV[name], orig) end
    end
  end
  VRFW.host.wrap("OnOpenLayer", function(open)
    return function(a1, a2, ...)
      local r = table.pack(open and open(a1, a2, ...))
      if RF.inRogue() and a1 == @crc:act02_01_telop@ then
        hideTelop()
      end
      return table.unpack(r, 1, r.n)
    end
  end)
  VRFW.host.wrap("Step", function(step)
    return function(...)
      local r = table.pack(step and step(...))
      if RF.tick() then
        return table.unpack(r, 1, r.n)
      end
      if RF.inRogue() and not RF.done then
        if RF.busy() then
          steps = 0
        else
          steps = steps + 1
          if steps >= 20 then
            RF.back("field (activity_telop)")
          end
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end)
end
-- ===== EVT inarogue field END =====
