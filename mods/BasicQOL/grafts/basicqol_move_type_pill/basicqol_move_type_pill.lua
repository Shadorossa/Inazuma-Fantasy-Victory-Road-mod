-- BasicQOL move type pill: the single-move detail card of personal_plate_inc never shows its type pill; a pill VRFW
-- writes something else on (VRFW.technique_looks.pill) stays.
BasicQOL = BasicQOL or {}
BasicQOL.move_type_pill = BasicQOL.move_type_pill or {}
@EARLY_WRAP@

-- The pill's plate mesh and its word text node on the card (team02_02 `_area_base01` / `_text_area01`).
BasicQOL.move_type_pill.PLATE_MESH = @crc:_area_base01@
BasicQOL.move_type_pill.WORD_TEXT = @crc:_text_area01@

-- Runs the retail card setup `game_card` of `move` (nil = the empty slot's card), then hides the pill on the card layer and instance its word was written to.
function BasicQOL.move_type_pill.card(game_card, move, ...)
  local pill = BasicQOL.move_type_pill
  local card = nil
  local function watch(continue, command, layer, node, text, instance, ...)
    if node == pill.WORD_TEXT then
      card = { layer, instance }
    end
    return continue(command, layer, node, text, instance, ...)
  end
  local results = table.pack(VRFW.host.with_commands({ menu = { [@crc:CMND_SET_MENU_TEXT_STRING@] = watch } },
    game_card, move, ...))
  if card ~= nil and (move == nil or VRFW.technique_looks.pill(move) == nil) then
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, card[1], pill.PLATE_MESH, false, card[2])
    VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_VISIBLE@, card[1], pill.WORD_TEXT, false, card[2])
  end
  return table.unpack(results, 1, results.n)
end

-- The move card and the empty-slot card both write the pill's word, so both hide the pill after the retail pass.
wrap_when_hosted("SetupPersonalPlateSkillDetailInfo", function(game_card)
  return function(move, ...)
    return BasicQOL.move_type_pill.card(game_card, move, ...)
  end
end, { id = "BasicQOL.move_type_pill.card" })
wrap_when_hosted("SetupPersonalPlateSkillEnptyDetailInfo", function(game_card)
  return function(...)
    return BasicQOL.move_type_pill.card(function(_, ...)
      return game_card(...)
    end, nil, ...)
  end
end, { id = "BasicQOL.move_type_pill.empty_card" })
