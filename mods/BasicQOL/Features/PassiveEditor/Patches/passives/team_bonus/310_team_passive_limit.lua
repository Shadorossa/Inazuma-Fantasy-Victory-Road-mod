-- «Bonificaciones de equipo»: left of the icon of each passive in percent, the most a team can have of it, small and
-- grey («50%»). The game gives its rows that limit (UpdateListItem's fifth parameter, 0 = none, from
-- passive_skill_effect_config) and only says it once it is reached. Written with the row: no call of its own per frame.
if VRFW.host ~= nil then
  local C = VRFW.commands
  local TEXT_NODE = VRFW.crc32("_text_passive01")
  local SIDE_NODE = VRFW.crc32("_text_side01") -- the row's text left of the icon (VRFW Archetypes/Menus/team_bonus_row.toml)
  local LIMIT = VRFW.crc32("BasicQOL.TeamPassiveLimitPercent")
  local GREY, PLAIN = "[CGRAYOUT04]", "[C]"
  local OWNER = "BasicQOL.team_passive_limit"

  local percent = nil                           -- while a row with a limit is written: whether its text is in percent

  -- The grey «limit%» of effect `effect`, with the game's decimals for it; "" when the limit cannot be written.
  local function side_text(effect, limit)
    local form = VRFW.host.command(C.TEXT_GET, LIMIT)
    local digits, shown = MENU_DEF.CalcPassiveEffectNeedDecimalDigitAndDisplayValue(effect, limit)
    if type(form) ~= "string" or type(digits) ~= "number" or type(shown) ~= "number" then
      return ""
    end
    return GREY .. string.gsub(form, "{1}", (string.format("%." .. math.floor(digits) .. "f", shown))) .. PLAIN
  end

  VRFW.host.wrap_once("UpdateListItem", OWNER, function(orig, layer, instance, effect, value, limit, ...)
    local limited = type(limit) == "number" and limit > 0
    if limited then percent = false end
    local r = table.pack(orig(layer, instance, effect, value, limit, ...))
    -- (the list reuses its rows: one without a limit is emptied)
    VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, layer, SIDE_NODE, percent and side_text(effect, limit) or "", instance)
    percent = nil
    return table.unpack(r, 1, r.n)
  end)

  VRFW.host.hook_command(C.SET_MENU_TEXT_STRING, function(nxt, id, layer, node, text, ...)
    if percent == false and node == TEXT_NODE and type(text) == "string" and string.find(text, "%", 1, true) ~= nil then
      percent = true
    end
    return nxt(id, layer, node, text, ...)
  end, OWNER, { menu = true })
end
