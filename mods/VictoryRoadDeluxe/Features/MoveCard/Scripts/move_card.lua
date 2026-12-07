-- The move card's data (graft victoryroaddeluxe_move_card): the technique families of a move and the sentences of the
-- technique passive rules that describe it, read from the started rules (VRFW.rule_texts: a new move that takes its
-- base's rules gets their sentences; docs/plans/mods/victoryroaddeluxe-hissatsu-rest-port.md).

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.MoveCard = VictoryRoadDeluxe.MoveCard or {}

local u32 = VRFW.ids.unsigned

--- The technique families that hold `move`: { count, [i] = { key, text, icon, count, moves } }.
function VictoryRoadDeluxe.MoveCard.Families(move)
  local out = { count = 0 }
  for _, fam in ipairs(VRFW.move_families.of_move(move)) do
    out.count = out.count + 1
    out[out.count] = { key = fam.key, text = fam.text, icon = fam.icon, count = #fam.moves, moves = fam.moves }
  end
  return out
end

--- The sentences of the technique passive rules that name `move`: { count, [i] = sentence }.
function VictoryRoadDeluxe.MoveCard.RuleTexts(move)
  local out = { count = 0 }
  for _, key in ipairs(VRFW.rule_texts(u32(move))) do
    local sentence = VRFW.text(key)
    if type(sentence) == "string" and sentence ~= "" then
      out.count = out.count + 1
      out[out.count] = sentence
    end
  end
  return out
end
