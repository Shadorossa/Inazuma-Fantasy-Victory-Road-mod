-- The move card's data (graft victoryroaddeluxe_move_card): the technique families of a move and the sentences of the
-- technique passive rules that name it (docs/plans/mods/victoryroaddeluxe-hissatsu-rest-port.md).

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.MoveCard = VictoryRoadDeluxe.MoveCard or {}

local u32 = VRFW.ids.unsigned

-- the behaviour rule files, read by their type, and the records that hold the rules
local RULE_TYPE, RULE_RECORDS = "VRFW.Rule.Behaviour", "add"

-- a value or a list of values as a list
local function as_list(v)
  if type(v) == "table" then return v end
  if v ~= nil then return { v } end
  return {}
end

-- the moves a rule describes: `when.technique`, else the rival's move of a rule about the opponent (`when.rival.technique`)
local function described_moves(when)
  local refs = as_list(when.technique)
  if #refs == 0 and type(when.rival) == "table" then refs = as_list(when.rival.technique) end
  local ids = {}
  for _, ref in ipairs(refs) do
    local id = VRFW.technique(ref)
    if id and u32(id) ~= 0 then ids[#ids + 1] = u32(id) end
  end
  return ids
end

-- [move id] = the text keys of the rules that describe it at every level (a rule with `when.grade` belongs to a level)
local function rule_index()
  local index = {}
  for _, f in ipairs(VRFW.files.declarations(RULE_TYPE, RULE_RECORDS)) do
    for _, r in ipairs(as_list(type(f.data) == "table" and f.data[RULE_RECORDS] or nil)) do
      local when = type(r) == "table" and type(r.when) == "table" and r.when or {}
      local key = type(r) == "table" and type(r.text) == "string" and r.text or ""
      if key ~= "" and when.grade == nil then
        if not string.find(key, ".", 1, true) then key = tostring(f.mod) .. "." .. key end
        for _, id in ipairs(described_moves(when)) do
          local keys = index[id] or {}
          local seen = false
          for _, k in ipairs(keys) do seen = seen or k == key end
          if not seen then keys[#keys + 1] = key end
          index[id] = keys
        end
      end
    end
  end
  return index
end

-- built at load (the rule files of the parts read now), so the first move card reads no file
local RULES = rule_index()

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
  for _, key in ipairs(RULES[u32(move)] or {}) do
    local sentence = VRFW.text(key)
    if type(sentence) == "string" and sentence ~= "" then
      out.count = out.count + 1
      out[out.count] = sentence
    end
  end
  return out
end
