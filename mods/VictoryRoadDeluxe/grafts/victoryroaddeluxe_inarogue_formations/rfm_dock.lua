-- ===== EVT rogue formations BEGIN =====
do
@COMMON@
  VRFW.host.wrap("OnInit", function(orig)
    return function(...)
      RF.on, RF.idx, RF.tint, RF.focus = nil, {}, {}, nil
      if RF.check() then
        RF.fix()
      end
      return orig(...)
    end
  end)
end
-- ===== EVT rogue formations END =====
