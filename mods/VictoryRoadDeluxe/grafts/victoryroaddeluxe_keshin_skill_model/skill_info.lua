-- ability_list_menu: the move facts every block of this graft reads (VictoryRoadDeluxe.skill_info): one field of a move
-- (CMND_GET_SOCCER_SKILL_INFO), the aura type of an aura move and the retail aura-type tests (globals of the screen's
-- script, IsAuraSkillKeshin...) by name. Fields and the aura category: keshin_skill_model.toml [skill_info]. Nothing
-- runs at chunk load but tables.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
do
  local G = @INFO@
  local I = {}
  VictoryRoadDeluxe.skill_info = I
  local SKILL_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@   -- (move, field) -> known, value

  --- The CMND_GET_SOCCER_SKILL_INFO field numbers by name ([skill_info.fields]: name, desc, power, element, kind, aura,
  --- growth, chara, effect).
  I.FIELD = G.fields

  --- Field `field` of move `move`, or nil when the game does not know it.
  function I.get(move, field)
    local ok, known, value = pcall(funcLuaCommand, SKILL_INFO, move, field)
    if ok and known == true then
      return value
    end
    return nil
  end

  --- The aura type of move `move` when it is an aura move ([skill_info] aura_category), else nil.
  function I.aura(move)
    if type(move) ~= "number" or move == 0 or I.get(move, I.FIELD.kind) ~= G.aura_category then
      return nil
    end
    local aura = I.get(move, I.FIELD.aura)
    return type(aura) == "number" and aura or nil
  end

  --- True when move `move` is an aura move ([skill_info] aura_category).
  function I.is_aura(move)
    return type(move) == "number" and move ~= 0 and I.get(move, I.FIELD.kind) == G.aura_category
  end

  --- True when the retail aura-type test named `test` (a global of the screen's script) holds for aura type `aura`.
  function I.passes(test, aura)
    local f = rawget(_ENV, test)
    return type(f) == "function" and f(aura) == true
  end

  --- The first entry of list `entries` whose `test` holds for aura move `move`, or nil (not an aura move, no test holds).
  function I.first(entries, move)
    local aura = I.aura(move)
    if aura == nil then
      return nil
    end
    for _, entry in ipairs(entries) do
      if I.passes(entry.test, aura) then
        return entry
      end
    end
    return nil
  end
end
