-- ===== EVT inarogue field BEGIN =====
-- Other slots
do
@COMMON@
  VRFW.host.wrap("OnInit", function(init)
    return function(...)
      local r = table.pack(init and init(...))
      if RF.inRogue() then
        RF.back("story field menu (Start / Select / area map)")
      end
      return table.unpack(r, 1, r.n)
    end
  end)
  VRFW.host.wrap("Step", function(step)
    return function(...)
      local r = table.pack(step and step(...))
      RF.tick()
      return table.unpack(r, 1, r.n)
    end
  end)
end
-- ===== EVT inarogue field END =====
