-- vrfw: read_order = "MoveCard"
-- The move card's data commands (docs/plans/mods/victoryroaddeluxe-hissatsu-rest-port.md): every top-level .lua is an entry script.
-- The move card's data (graft victoryroaddeluxe_move_card): the technique families of a move and the sentences of the
-- technique passive rules that describe it, read from the started rules (VRFW.rule_texts: a new move that takes its
-- base's rules gets their sentences; docs/plans/mods/victoryroaddeluxe-hissatsu-rest-port.md).

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.MoveCard = VictoryRoadDeluxe.MoveCard or {}

local u32 = VRFW.ids.unsigned

--- The technique families that hold `move`: { count, [i] = { key, text, icon, count, moves } }. `moves` leaves out
--- the override moves (VRFW.technique_is_override: the rows of the final override table, owner 2026-12-08): a family's
--- cards show its own moves, never the variant that replaces one of them when its conditions hold.
function VictoryRoadDeluxe.MoveCard.Families(move)
  local out = { count = 0 }
  for _, fam in ipairs(VRFW.move_families.of_move(move)) do
    local moves = {}
    for _, m in ipairs(fam.moves) do
      if not VRFW.technique_is_override(m) then moves[#moves + 1] = m end
    end
    out.count = out.count + 1
    out[out.count] = { key = fam.key, text = fam.text, icon = fam.icon, count = #moves, moves = moves }
  end
  return out
end

--- The sentences of the passives `move` has at grade `grade` (0, the default = its first): { count, [i] = sentence }.
function VictoryRoadDeluxe.MoveCard.RuleTexts(move, grade)
  local out = { count = 0 }
  for _, key in ipairs(VRFW.rule_texts(u32(move), tonumber(grade) or 0)) do
    local sentence = VRFW.text(key)
    if type(sentence) == "string" and sentence ~= "" then
      out.count = out.count + 1
      out[out.count] = sentence
    end
  end
  return out
end
