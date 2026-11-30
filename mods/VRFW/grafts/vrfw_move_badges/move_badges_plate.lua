-- VRFW move badges: the badges' own slot layers show and hide with their move rows.
VRFW = VRFW or {}
@EARLY_WRAP@

-- The retail plate shows and hides its move rows by page; the badges' own slot layers follow their rows each time.
for _, name in ipairs({"SetVisibleSkillItemLayer", "SetVisiblePersonalPlateLayerAll", "SetVisibleStatusBaseChildLayerAll"}) do
  wrap_when_hosted(name, function(game_visibility)
    return function(...)
      local r = table.pack(game_visibility(...))
      if VRFW.move_badges ~= nil and VRFW.move_badges.follow_rows ~= nil then
        pcall(VRFW.move_badges.follow_rows)
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "VRFW.move_badges.visibility." .. name })
end
