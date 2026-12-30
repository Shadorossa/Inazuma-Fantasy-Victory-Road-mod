-- lua_patch.scope: wraps SetupSkillItemName

-- A miximax on the player's move rows (personal_plate_inc SetupSkillItemName) shows only who it is with («V Gene», not
-- «Mix 'n' Match: V Gene»; owner 2026-12-28): what stands before the first separator of its name is left out. Only the
-- drawn text changes; the move keeps its name everywhere else. Separators: options.toml [config.short_miximax_names].
do
  local MOD = "VictoryRoadDeluxe"
  local NAME_KEY = VRFW.commands.SET_MENU_TEXT_STRING
  local MOVE_INFO, TYPE_FIELD = VRFW.commands.GET_SOCCER_SKILL_INFO, 13   -- (move, field) -> known, value; the aura type
  local separators = nil   -- read at the first miximax drawn

  local function short(name)
    separators = separators or { VRFW.host.config_or_warn(MOD, "short_miximax_names.separators", "string") }
    local from, past = nil, nil
    for _, separator in ipairs(separators) do
      local a, b = string.find(name, separator, 1, true)
      if a ~= nil and (from == nil or a < from) then
        from, past = a, b
      end
    end
    local rest = past ~= nil and string.match(string.sub(name, past + 1), "^%s*(.-)%s*$") or ""
    return rest ~= "" and rest or name
  end

  local function is_miximax(move)
    if type(move) ~= "number" or move == 0 then
      return false
    end
    local known, kind = VRFW.host.command(MOVE_INFO, move, TYPE_FIELD)
    return known == true and IsAuraSkillMixiMax(kind) == true
  end

  VRFW.host.wrap("SetupSkillItemName", function(game_name)
    return function(inst, move, ...)
      if not is_miximax(move) then
        return game_name(inst, move, ...)
      end
      return VRFW.host.with_commands({ menu = { [NAME_KEY] = function(nxt, command, layer, node, text, ...)
        return nxt(command, layer, node, type(text) == "string" and short(text) or text, ...)
      end } }, game_name, inst, move, ...)
    end
  end, { id = MOD .. ".short_miximax_names" })
end
