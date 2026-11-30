-- Victory Road Deluxe move tags: the detail card of personal_plate_inc (the move rows are the VRFW move badges).
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.move_icons_plate = VictoryRoadDeluxe.move_icons_plate or {}
@EARLY_WRAP@

VictoryRoadDeluxe.move_icons_plate.card_hooks = VictoryRoadDeluxe.move_icons_plate.card_hooks or {}

function VictoryRoadDeluxe.move_icons_plate.run_hooks(L, inst, skill)
  for _, hook in ipairs(VictoryRoadDeluxe.move_icons_plate.card_hooks) do
    pcall(hook, L, inst, skill)
  end
end

-- Runs retail card setup `game_card`, catching the card's layer and instance from its long shot tag mesh call.
function VictoryRoadDeluxe.move_icons_plate.card(game_card, after, ...)
  local seen = nil
  local function watch(continue, c, L, m, v, inst, ...)
    if m == @crc:_gtxt_longshoot01@ then
      seen = {L, inst}
    end
    return continue(c, L, m, v, inst, ...)
  end
  local r = table.pack(VRFW.host.with_commands({menu = {[@crc:CMND_SET_MESH_VISIBLE@] = watch}},
    game_card, ...))
  if seen ~= nil then
    pcall(after, seen[1], seen[2], ...)
  end
  return table.unpack(r, 1, r.n)
end

wrap_when_hosted("SetupPersonalPlateSkillDetailInfo", function(game_detail_card)
  return function(...)
    return VictoryRoadDeluxe.move_icons_plate.card(game_detail_card, function(L, inst, skill)
      if VictoryRoadDeluxe.move_icons_detail ~= nil then
        pcall(VictoryRoadDeluxe.move_icons_detail, L, inst, skill)
      end
      VictoryRoadDeluxe.move_icons_plate.run_hooks(L, inst, skill)
    end, ...)
  end
end, { id = "VictoryRoadDeluxe.move_icons_plate.detail_card" })

wrap_when_hosted("SetupPersonalPlateSkillEnptyDetailInfo", function(game_empty_card)
  return function(...)
    return VictoryRoadDeluxe.move_icons_plate.card(game_empty_card, function(L, inst)
      VictoryRoadDeluxe.move_icons_plate.run_hooks(L, inst, nil)
    end, ...)
  end
end, { id = "VictoryRoadDeluxe.move_icons_plate.empty_card" })
