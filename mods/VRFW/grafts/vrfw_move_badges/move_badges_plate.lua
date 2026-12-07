-- VRFW move badges: the badges' own slot layers show and hide with their move rows.
VRFW = VRFW or {}
@EARLY_WRAP@

-- The retail plate shows and hides its move rows by page; the badges' own slot layers follow their rows each time.
-- The three functions nest (SetVisiblePersonalPlateLayerAll -> SetVisibleStatusBaseChildLayerAll ->
-- SetVisibleSkillItemLayer), so the slots follow once, when the outermost call returns: one sweep per visibility pass
-- instead of one per level (owner census 2026-11-30, personal_plate_inc 290_01:26).
local visibility_depth = 0
for _, name in ipairs({"SetVisibleSkillItemLayer", "SetVisiblePersonalPlateLayerAll", "SetVisibleStatusBaseChildLayerAll"}) do
  wrap_when_hosted(name, function(game_visibility)
    return function(...)
      visibility_depth = visibility_depth + 1
      local r = table.pack(pcall(game_visibility, ...))
      visibility_depth = visibility_depth - 1
      if not r[1] then
        error(r[2], 0)
      end
      if visibility_depth == 0 and VRFW.move_badges ~= nil and VRFW.move_badges.follow_rows ~= nil then
        pcall(VRFW.move_badges.follow_rows)
      end
      return table.unpack(r, 2, r.n)
    end
  end, { id = "VRFW.move_badges.visibility." .. name })
end

-- The game picks a move row's focus frame by the row's cap at each fill; VRFW.move_frame keeps that pick and draws the
-- frame the row's parts ask for (graft move_badges_rows.lua).
wrap_when_hosted("SetupSkillItemFocusFrame", function(game_frame)
  return function(...)
    if VRFW.move_frame == nil or VRFW.host.with_commands == nil then
      return game_frame(...)
    end
    return VRFW.move_frame.through(game_frame, ...)
  end
end, { id = "VRFW.move_frame" })
