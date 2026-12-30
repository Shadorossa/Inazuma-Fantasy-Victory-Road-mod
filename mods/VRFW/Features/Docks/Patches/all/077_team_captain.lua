-- lua_patch.scope: lazy
-- VRFW team, game Lua side (every menu VM; docs/framework/team-captain.md).
if VRFW.team == nil then
  local T = {
    VS_SET = VRFW.commands.GET_VS_USE_TEAM_SET,        -- CMND_GET_VS_USE_TEAM_SET
    TEAM_SET_INFO = VRFW.commands.GET_TEAM_SET_INFO, -- CMND_GET_TEAM_SET_INFO (set, team, kind[, handle])
    MEMBER = VRFW.commands.TEAM_SET_MEMBER,
    STATUS = VRFW.commands.CHARA_STATUS,        -- (handle, 4) -> chara_param
    CAPTAIN = 11,               -- kind: the team's captain handle
    EMBLEM = 5,                 -- kind: (0) -> the team's crest (an emblem id)
    NAME = 6,                   -- kind: the team's name
    UNIFORM = 7,                -- kind: the kit the team wears (a uniform id)
    IS_CAPTAIN = 8,             -- kind: (handle) -> is the captain
    MEMBER_SLOTS = 29,          -- the entries a team of the set holds
    SHIRT_FIELD = 2,            -- CMND_TEAM_SET_MEMBER field: the shirt number (retail GetCharaUniformNo)
    SHIRT_TEN = 10,             -- the shirt number that stands in for a team without a captain
    TEAM_INFO = 2151743654,     -- (team, 2) -> has, name; (team, 6, 0) -> has, crest icon
    ICON_RESET = VRFW.commands.MODEL_SLOT_RESET,
    EMBLEM_MESH = 3281704751,   -- _icon_emblem_dmy01: the crest quad of the list plates
    EMBLEM_TEXTURE = 255812047, -- icon_emblem_dmy01
  }
  --- Advanced: Namespace of the team helpers (captain and team member lookups).
  VRFW.team = T

  local function card_of(h)
    if type(h) ~= "number" or h == 0 then return nil end
    local p = VRFW.host.command(T.STATUS, h, 4)
    if type(p) == "number" and p ~= 0 then return p end
    return nil
  end

  --- Advanced: The captain of `team` (0 = 11-a-side, 1 = 5-a-side) of team set `set` (nil = the active VS set): the
  --- team's captain, else the member the game marks as captain, else the player with shirt number `SHIRT_TEN`, else
  --- the first of the line-up (lowest position, never the coach or a manager). Answers card, handle; nil when the team
  --- has no player.
  function T.captain(team, set)
    team = math.floor(tonumber(team) or 0)
    set = set or VRFW.host.command(T.VS_SET)
    if type(set) ~= "number" or set < 0 then return nil end
    local ok, h = VRFW.host.command(T.TEAM_SET_INFO, set, team, T.CAPTAIN)
    if ok == true and card_of(h) ~= nil then return card_of(h), h end
    local slots = VRFW.team_slots()
    local ten, first, first_position = nil, nil, nil
    for i = 0, T.MEMBER_SLOTS - 1 do
      local okh, hm = VRFW.host.command(T.MEMBER, set, team, i, 0)
      local okp, pos = VRFW.host.command(T.MEMBER, set, team, i, 1)
      if okh == true and card_of(hm) ~= nil and okp == true and type(pos) == "number" and pos <= slots.LAST_BENCH_SLOT then
        local okc, is = VRFW.host.command(T.TEAM_SET_INFO, set, team, T.IS_CAPTAIN, hm)
        if okc == true and is == true then return card_of(hm), hm end
        local okn, shirt = VRFW.host.command(T.MEMBER, set, team, i, T.SHIRT_FIELD)
        if okn == true and shirt == T.SHIRT_TEN then ten = ten or hm end
        if first_position == nil or pos < first_position then first, first_position = hm, pos end
      end
    end
    local pick = ten or first
    if pick ~= nil then return card_of(pick), pick end
    return nil
  end

  --- Internal: The manager of `team` in the active set; nil when there is none.
  function T.manager(team)
    team = math.floor(tonumber(team) or 0)
    local set = VRFW.host.command(T.VS_SET)
    if type(set) ~= "number" then return nil end
    local best, best_position = nil, nil
    local slots = VRFW.team_slots()
    for i = 0, T.MEMBER_SLOTS - 1 do
      local okp, pos = VRFW.host.command(T.MEMBER, set, team, i, 1)
      if okp == true and type(pos) == "number" and pos >= slots.FIRST_MANAGER_SLOT and pos <= slots.LAST_MANAGER_SLOT
        and (best_position == nil or pos < best_position) then
        local okh, h = VRFW.host.command(T.MEMBER, set, team, i, 0)
        if okh == true and card_of(h) ~= nil then
          best, best_position = h, pos
        end
      end
    end
    if best ~= nil then return card_of(best), best end
    return nil
  end

  local function expand_tags(text)
    if not text:find("<", 1, true) then return text end
    local okl, code = pcall(funcLuaCommand, VRFW.commands.GET_LANGUAGE_CODE)
    local ok, out = pcall(funcLuaCommand, VRFW.commands.VRFW_TEXT_EXPAND_TAGS, text, okl and tonumber(code) or -1)
    if ok and type(out) == "string" and out ~= "" then return out end
    return (text:gsub("%s*<%u%u%u:[^>]*>%s*", " "):gsub("^%s+", ""):gsub("%s+$", ""))
  end

  -- One field of team `team` of team set `set`; nil when the game does not answer it.
  local function set_field(set, team, kind, ...)
    local ok, value = VRFW.host.command(T.TEAM_SET_INFO, set, team, kind, ...)
    if ok == true then return value end
    return nil
  end

  -- team id -> its { team id, team set, name } entry, and the looks read since the last T.plays_sets
  local played_sets, looks = {}, {}

  --- Advanced: Names the game teams that show another look than their team row's, as { { team id, team set[, name] }, ... }
  --- (nil = none): in this menu `VRFW.team.name`, `.emblem` and `.look` then answer the name and crest of that team set of
  --- the player (-1 = no set), `name` in place of its name. Call it at each drawing: a set is read again after it.
  function T.plays_sets(list)
    played_sets, looks = {}, {}
    for _, entry in ipairs(type(list) == "table" and list or {}) do
      played_sets[VRFW.ids.unsigned(entry[1])] = entry
    end
  end

  --- Advanced: The look of a team named in `VRFW.team.plays_sets`: { name, emblem = id } (a field nothing
  --- answers is nil); nil for any other team.
  function T.look(team)
    local id = VRFW.ids.unsigned(team or 0)
    local entry = played_sets[id]
    if entry == nil then return nil end
    if looks[id] == nil then
      local set, name, emblem = entry[2], entry[3], 0
      if set >= 0 then
        name = name or set_field(set, 0, T.NAME)
        emblem = tonumber(set_field(set, 0, T.EMBLEM, 0)) or 0
      end
      looks[id] = { name = type(name) == "string" and name ~= "" and expand_tags(name) or nil,
        emblem = emblem ~= 0 and emblem or nil }
    end
    return looks[id]
  end

  --- Advanced: The name of `team`; "" when unknown.
  function T.name(team)
    if team == nil or team == 0 then return "" end
    local look = T.look(team)
    if look ~= nil and look.name ~= nil then return look.name end
    local _, name = VRFW.host.command(T.TEAM_INFO, team, 2)
    if type(name) == "string" then return expand_tags(name) end
    return ""
  end

  --- Advanced: Team `team` (0 = 11-a-side, 1 = 5-a-side) of the active VS team set: { set, captain = card,
  --- captain_handle, name, emblem = id, uniform = id } (a field the game does not answer is nil); nil when no set is active.
  function T.active(team)
    team = math.floor(tonumber(team) or 0)
    local set = VRFW.host.command(T.VS_SET)
    if type(set) ~= "number" or set < 0 then return nil end
    local name = set_field(set, team, T.NAME)
    local captain, captain_handle = T.captain(team)
    return { set = set, captain = captain, captain_handle = captain_handle,
      name = type(name) == "string" and expand_tags(name) or nil,
      emblem = tonumber(set_field(set, team, T.EMBLEM, 0)), uniform = tonumber(set_field(set, team, T.UNIFORM)) }
  end

  local function emblem_key(layer, idx)
    return tostring(layer) .. ":" .. tostring(idx)
  end

  --- Advanced: Shows the emblem of `team` on (layer, idx), once while it stays in `shown`.
  function T.emblem(layer, idx, team, shown)
    local look = T.look(team)
    if look ~= nil and look.emblem ~= nil then return T.crest(layer, idx, look.emblem, shown) end
    local key = emblem_key(layer, idx)
    if shown ~= nil then
      if shown[key] == team then return end
      if shown[key] ~= nil then pcall(funcLuaMenuCommand, T.ICON_RESET, layer, idx, T.EMBLEM_TEXTURE) end
      shown[key] = team
    end
    local ok, has, icon = pcall(funcLuaCommand, T.TEAM_INFO, team, 6, 0)
    if ok and has then pcall(funcLuaMenuCommand, VRFW.commands.SET_ICON_TEXTURE, layer, idx, T.EMBLEM_MESH, T.EMBLEM_TEXTURE, icon) end
  end

  --- Advanced: Shows crest `emblem` on (layer, idx), once while it stays in `shown`.
  function T.crest(layer, idx, emblem, shown, mesh, texture)
    local key = emblem_key(layer, idx)
    texture = texture or T.EMBLEM_TEXTURE
    if shown ~= nil then
      if shown[key] == emblem then return end
      if shown[key] ~= nil then pcall(funcLuaMenuCommand, T.ICON_RESET, layer, idx, texture) end
      shown[key] = emblem
    end
    if (emblem or 0) ~= 0 then pcall(funcLuaMenuCommand, VRFW.commands.SET_ICON_TEXTURE, layer, idx, mesh or T.EMBLEM_MESH, texture, emblem, 0) end
  end

  --- Advanced: Resets the emblem of (layer, idx) and clears it from `shown`.
  function T.emblem_reset(layer, idx, shown)
    local key = emblem_key(layer, idx)
    if shown ~= nil and shown[key] ~= nil then
      pcall(funcLuaMenuCommand, T.ICON_RESET, layer, idx, T.EMBLEM_TEXTURE)
      shown[key] = nil
    end
  end

  --- Advanced: Clears (layer, idx) from `shown`.
  function T.emblem_forget(layer, idx, shown)
    if shown ~= nil then shown[emblem_key(layer, idx)] = nil end
  end
end
