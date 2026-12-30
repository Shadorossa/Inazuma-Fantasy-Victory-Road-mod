-- lua_patch.scope: lazy
-- VRFW.match_challenge.of(game, diff)         -> challenge index (0-based) of a match game, nil = none.
if VRFW.match_challenge == nil then
  local MC = {
    CLEAR_FLAG = VRFW.commands.GET_SOCCER_GAME_CLEAR_FLAG,   -- CMND_GET_SOCCER_GAME_CLEAR_FLAG (game, difficulty) -> won
    OPTION_GET = VRFW.commands.VRFW_OPTION_GET,     -- CMND_VRFW_OPTION_GET (row key) -> the value in force
    CMD = {
      OF = VRFW.commands.VRFW_TEAM_CHALLENGE_OF,         -- CMND_VRFW_TEAM_CHALLENGE_OF (game) -> i / -1
      GET = VRFW.commands.VRFW_TEAM_CHALLENGE_GET,
                              -- difficulties ("4", "1,4"; "" = every row), required starters, short (0 = the title)
      REQ = VRFW.commands.VRFW_TEAM_CHALLENGE_REQ,
      CHECK = VRFW.commands.VRFW_TEAM_CHALLENGE_CHECK,
                              -- -> ok, failed, offenders
      REQUIRED = VRFW.commands.VRFW_TEAM_CHALLENGE_REQUIRED,
                              -- clear, own text id, label suffix text id, first character id
      AURAS = VRFW.commands.VRFW_TEAM_CHALLENGE_AURAS,
                              -- sides, label suffix text id
      MOVES = VRFW.commands.VRFW_TEAM_CHALLENGE_MOVES,
                              -- (i) -> ruled, banned categories ("shoot,keeper"), sides, label suffix text id, their category values ("1,4")
      TEXT_FILL = VRFW.commands.VRFW_TEXT_FILL,   -- CMND_VRFW_TEXT_FILL (text, tag, value, ...) -> the text with each <tag> filled
    },
    AURAS_ARM = VRFW.commands.VRFW_MATCH_AURAS_ARM,
    AURAS_DISARM = VRFW.commands.VRFW_MATCH_AURAS_DISARM, -- CMND_VRFW_MATCH_AURAS_DISARM (): the next match has none
    MOVES_ARM = VRFW.commands.VRFW_MATCH_MOVES_ARM, -- CMND_VRFW_MATCH_MOVES_ARM (banned categories, sides): the next match's move rule
    VS_SET = VRFW.commands.GET_VS_USE_TEAM_SET,      -- CMND_GET_VS_USE_TEAM_SET
    MEMBER = VRFW.commands.TEAM_SET_MEMBER,      -- (set, team, i, 0 hdl / 1 position)
    STATUS = VRFW.commands.CHARA_STATUS,      -- (hdl, 0 level / 4 chara_param / 12 rarity)
    IS_AVATAR = VRFW.commands.GET_IS_AVATAR_CHARA,
    CHARA_OF_CARD = VRFW.commands.PARAM_TO_CHARA,   -- (chara_param id) -> chara id
    PERSON_VERSIONS = VRFW.commands.VRFW_PERSON_VERSIONS,   -- CMND_VRFW_PERSON_VERSIONS (chara) -> { chara_base id, … }
    HAS_ATTRIBUTE = VRFW.commands.HAS_ATTRIBUTE,
    ATTRIBUTE_AVATAR = 4096,
    TEAM_SET_INFO = VRFW.commands.GET_TEAM_SET_INFO, -- CMND_GET_TEAM_SET_INFO (set, team, 4) -> ok, formation id
    FORMATION_INFO = VRFW.commands.GET_SOCCER_FORMATION_INFO,
    -- scPosType bit (16 GK, 32 DF, 64 MF, 128 FW) -> position code
    PLACE_BITS = {{16, 1}, {32, 4}, {64, 3}, {128, 2}},
    NAME = VRFW.commands.GET_CHARA_NAME_TEXT,        -- CMND_GET_CHARA_NAME_TEXT (hdl)
    GET_SKILL = VRFW.commands.CHARA_EQUIPPED_SKILL,    -- (charaStHdl, move slot) -> the move he has equipped there (the record the match installs)
    MOVE_SLOTS = nil,         -- the move slots a match unit installs from a character: VRFW [config.limits] equipped_moves (MC.move_slots)
    SKILL_INFO = VRFW.commands.GET_SOCCER_SKILL_INFO,   -- CMND_GET_SOCCER_SKILL_INFO (move, 9) -> known, category; (move, 4) -> known, name text id
    SKILL_NAME = VRFW.commands.SKILL_NAME,   -- (move name text id) -> the name
    SERIES = VRFW.commands.GET_CHARA_SERIES_INFO,
    TEXT_GET = VRFW.commands.TEXT_GET,    -- CMND_TEXT_GET
    SE = VRFW.commands.SND_PLAY_SE, SE_NG = 2086672038 --[[sy0003]],
    -- the framework's menu_text rows (crc32 of the row id)
    T = {
      HEAD = 2317620035, REFUSED = 1303940226, EVERY = 3039376359, NONE = 1380443408, AT_LEAST = 2356225541,
      AT_MOST = 4270555599, BETWEEN = 1647389433, ANY_OF = 3050005278, ALL_OF = 2831980499, OFFENDERS = 2311040840,
      MORE = 2793740195, STARTERS = 1000104873, ANYONE = 296937077,
      GENDER = {[1] = VRFW.name_ids.vrfw_mc_gender_1, [2] = VRFW.name_ids.vrfw_mc_gender_2},
      ELEMENT = {[0] = VRFW.name_ids.vrfw_mc_element_0, [1] = VRFW.name_ids.vrfw_mc_element_1, [2] = VRFW.name_ids.vrfw_mc_element_2, [3] = VRFW.name_ids.vrfw_mc_element_3, [4] = VRFW.name_ids.vrfw_mc_element_4},
      POSITION = {[1] = VRFW.name_ids.vrfw_mc_position_1, [2] = VRFW.name_ids.vrfw_mc_position_2, [3] = VRFW.name_ids.vrfw_mc_position_3, [4] = VRFW.name_ids.vrfw_mc_position_4},
      F_SQUAD = "vrfw_mc_f_squad",   -- the text row's name (its id: VRFW.crc32)
      HINT = "vrfw_mc_hint", HINT_LEVEL = "vrfw_mc_hint_level", HINT_TEAM = "vrfw_mc_hint_team",   -- the warning's last line (names, as F_SQUAD)
      F_ELEMENT = 3685919861, F_POSITION = 970726332, F_SERIES = 2001861548, F_TEAM = 3863514637, F_CHARA = 2064652193,
      F_LEVEL_MIN = 2369649544, F_LEVEL_MAX = 2972763345, F_LEVEL = 1769018739, F_RARITY_MIN = 266945921,
      F_RARITY_MAX = 870611672, F_RARITY = 4202775751, F_AVATAR = 1530300590, F_NOT = 2721797827, OR = 2007264933, AND = 3539978642,
      REQUIRED = 3122860320, REQUIRED_PLACES = 4094007390, WITH_REQUIRED = 206140731,
      MOVES_EQUIPPED = 2503286484,
      -- the team warning's rule card (names, as F_SQUAD): the rule big, who it is for
      RULE_LEVEL = "vrfw_mc_rule_level", RULE_LEVEL_MIN = "vrfw_mc_rule_level_min", RULE_LEVEL_MAX = "vrfw_mc_rule_level_max",
      SCOPE_SQUAD = "vrfw_mc_scope_squad", SCOPE_STARTERS = "vrfw_mc_scope_starters",
      SCOPE_NONE_SQUAD = "vrfw_mc_scope_none_squad", SCOPE_NONE_STARTERS = "vrfw_mc_scope_none_starters",
    },
    -- the dock's positions (team 0: 0-10 starters, 11-18 bench, 19 coach, 20-28 reserves; team 1: 0-4, 5-15)
    LAST = {[0] = {starters = 10, squad = 18}, [1] = {starters = 4, squad = 15}},
    MAX_NAMES = 4,
    SUPPLY_ROW = 1,           -- the difficulty row (retail: the fixed line-up row) a restricted chain match plays with a supplied squad
    info_cache = {},
    versions_cache = {},      -- card -> "id,id,…": every version of its character
  }
  --- Internal: State of the match challenge extension.
  VRFW.match_challenge = MC

  local function u32(v) return VRFW.ids.unsigned(v) end

  local logger
  --- Internal: Logs the arguments with the challenge tag.
  --- Internal: The move slots a match unit installs from a character (the engine's, VRFW [config.limits]
  --- equipped_moves), asked from the script host once, at the first use.
  function MC.move_slots()
    if MC.MOVE_SLOTS == nil then
      MC.MOVE_SLOTS = VRFW.host.config("VRFW", "limits.equipped_moves", "number")
    end
    return MC.MOVE_SLOTS
  end

  function MC.log(...)
    local parts = {}
    for i = 1, select("#", ...) do
      parts[#parts + 1] = tostring((select(i, ...)))
    end
    logger = logger or VRFW.logger.new("VRFW match_challenge")
    logger(table.concat(parts, " "))
  end

  --- Internal: Logs a warning with the challenge tag: a check that could not run.
  function MC.warn(...)
    logger = logger or VRFW.logger.new("VRFW match_challenge")
    logger.warn(...)
  end

  local function text(id)
    if type(id) ~= "number" or id == 0 then
      return ""
    end
    local s = VRFW.host.command(MC.TEXT_GET, id)
    if type(s) == "string" then
      return s
    end
    return ""
  end

  --- The <TAG> values of a GET / REQ answer ("<tag>\t<kind>\t<value>" lines) as a list.
  local function values_of(line)
    local out = {}
    for tag, kind, value in tostring(line or ""):gmatch("([^\t\n]+)\t([^\t\n]+)\t([^\n]*)\n") do
      out[#out + 1] = {tag = tag, kind = kind, value = value}
    end
    return out
  end

  --- An inline icon inside a label: ICON_MARK kind ":" value ICON_MARK (kinds "series" = series type, "face" = chara id).
  local ICON_MARK = "\1"
  local function icon_mark(kind, value)
    return ICON_MARK .. kind .. ":" .. tostring(value) .. ICON_MARK
  end

  --- Text id with its <TAG> placeholders filled from values (a series value is its name in the game's language).
  --- A series tag T also fills <T_ICON>: its icon mark when rich, else its name.
  local function filled(id, values, rich)
    local s = text(id)
    if s == "" or values == nil or #values == 0 then
      return s
    end
    local args = {}
    for _, v in ipairs(values) do
      local value = v.value
      if v.kind == "series" then
        local okc, name = VRFW.host.menu_command(MC.SERIES, 1, v.value)
        value = okc and type(name) == "string" and name or ""
        local icon = value
        if rich then
          local okt, series_type = VRFW.host.menu_command(MC.SERIES, 0, v.value)
          if okt and type(series_type) == "number" and series_type > 0 then
            icon = icon_mark("series", series_type)
          end
        end
        args[#args + 1] = v.tag .. "_ICON"
        args[#args + 1] = icon
      end
      args[#args + 1] = v.tag
      args[#args + 1] = value
    end
    local r = VRFW.host.command(MC.CMD.TEXT_FILL, s, table.unpack(args))
    return type(r) == "string" and r or s
  end

  --- A label with icon marks as parts: {text = s} and {series = type} / {face = chara}, in order.
  local function label_parts(s)
    local parts, at = {}, 1
    while true do
      local a, b, kind, value = string.find(s, ICON_MARK .. "(%a+):([^" .. ICON_MARK .. "]*)" .. ICON_MARK, at)
      if a == nil then
        break
      end
      if a > at then
        parts[#parts + 1] = {text = string.sub(s, at, a - 1)}
      end
      parts[#parts + 1] = {[kind] = tonumber(value) or value}
      at = b + 1
    end
    if at <= string.len(s) then
      parts[#parts + 1] = {text = string.sub(s, at)}
    end
    return parts
  end

  local function fmt(id, ...)
    return VRFW.text_fold.fill_template(text(id), ...)
  end

  --- Internal: Whether difficulty row diff is free of every challenge (its difficulty declares NoChallenges = true).
  function MC.free_row(diff)
    return type(diff) == "number" and VRFW.match_difficulty ~= nil and VRFW.match_difficulty.no_challenges(diff)
  end

  --- Internal: The challenge index of a match row; nil when it has none (a NoChallenges row has none).
  function MC.of(game, diff)
    if type(game) ~= "number" or game == 0 or MC.free_row(diff) then
      return nil
    end
    local i = VRFW.host.command(MC.CMD.OF, u32(game))
    if type(i) ~= "number" or i < 0 then
      return nil
    end
    local c = MC.details(i)
    if c ~= nil and next(c.diffs) ~= nil and not (type(diff) == "number" and c.diffs[diff]) then
      return nil
    end
    return i
  end

  --- Internal: Whether the match row was won: the game's clear bit of the row; beaten = the launcher's own record (a chain tile won with its supplied squad).
  function MC.won(game, diff, beaten)
    if beaten == true then
      return true
    end
    return type(game) == "number" and type(diff) == "number" and VRFW.host.command(MC.CLEAR_FLAG, game, diff) == true
  end

  --- Internal: The challenge in force on a match row, nil = none: one declared UntilFirstClear is off once the row was won.
  function MC.applies(game, diff, beaten)
    local i = MC.of(game, diff)
    local c = i ~= nil and MC.details(i) or nil
    if c ~= nil and c.until_first_clear and MC.won(game, diff, beaten) then
      return nil
    end
    return i
  end

  --- Internal: The challenge info table of index i (cached); nil when there is none.
  function MC.details(i)
    if MC.info_cache[i] ~= nil then
      return MC.info_cache[i] or nil
    end
    local name, mod, title, desc, scope, nreq, diffs, nrequired, short, until_first_clear, team_rules_option, text_values = VRFW.host.command(MC.CMD.GET, i)
    if type(name) ~= "string" or name == "" then
      MC.info_cache[i] = false
      return nil
    end
    local set = {}
    for x in string.gmatch(type(diffs) == "string" and diffs or "", "%d+") do
      set[tonumber(x)] = true
    end
    local required = {}
    for k = 1, (type(nrequired) == "number" and nrequired or 0) do
      local count, places, until_first_clear, own, label, chara = VRFW.host.command(MC.CMD.REQUIRED, i, k)
      local codes = {}
      for x in string.gmatch(type(places) == "string" and places or "", "%d+") do
        codes[#codes + 1] = tonumber(x)
      end
      required[k] = {count = count or 0, places = codes, until_first_clear = until_first_clear == true, text = own or 0,
                     label = type(label) == "number" and label or 0, chara = type(chara) == "number" and chara or 0}
    end
    local auras = nil
    local ruled, allowed, sides, alabel, always, always_allowed = VRFW.host.command(MC.CMD.AURAS, i)
    if ruled == true then
      auras = {allowed = type(allowed) == "string" and allowed or "", sides = type(sides) == "string" and sides or "both",
               label = type(alabel) == "number" and alabel or 0,
               always_allowed = always == true and type(always_allowed) == "string" and always_allowed or nil}
    end
    local moves = nil
    local mruled, banned, msides, mlabel, mcodes = VRFW.host.command(MC.CMD.MOVES, i)
    if mruled == true then
      local codes = {}
      for x in string.gmatch(type(mcodes) == "string" and mcodes or "", "%d+") do
        codes[tonumber(x)] = true
      end
      moves = {banned = type(banned) == "string" and banned or "", sides = type(msides) == "string" and msides or "both",
               label = type(mlabel) == "number" and mlabel or 0, codes = codes}
    end
    local c = {i = i, name = name, mod = mod, title = title or 0, description = desc or 0,
               short = type(short) == "number" and short or 0, scope = scope or "squad", nreq = nreq or 0,
               diffs = set, required = required, auras = auras, moves = moves, until_first_clear = until_first_clear == true,
               team_rules_option = type(team_rules_option) == "string" and team_rules_option or "", values = values_of(text_values)}
    MC.info_cache[i] = c
    return c
  end

  --- Internal: Whether the team conditions (Require and Required) of challenge info c apply: its TeamRulesOption row is not off.
  function MC.team_ruled(c)
    if c == nil or c.team_rules_option == "" then
      return true
    end
    return VRFW.host.command(MC.OPTION_GET, c.team_rules_option) ~= 0
  end

  --- Internal: The title text of the challenge on a match row, with its aura rule's label; once a challenge declared
  --- UntilFirstClear is won, the label of the auras it always refuses; nil when there is none.
  function MC.title_of(game, diff, beaten)
    local i = MC.applies(game, diff, beaten)
    local c = i and MC.details(i)
    local always = i == nil and MC.always_auras(game, diff) or nil
    if always ~= nil then
      local kept = text(always.auras.label)
      return kept ~= "" and kept or nil
    end
    if c == nil or not MC.team_ruled(c) then
      return nil
    end
    local t = filled(c.title, c.values)
    if t == "" then
      t = c.name
    end
    local label = c.auras ~= nil and text(c.auras.label) or ""
    if label ~= "" then
      t = fmt(MC.T.WITH_REQUIRED, t, label)
    end
    return t
  end

  --- Internal: The texts of the required starters of challenge i.
  function MC.required_texts(i, cleared)
    local c = MC.details(i)
    local out = {}
    for _, r in ipairs(c and MC.team_ruled(c) and c.required or {}) do
      if not (r.until_first_clear and cleared) and r.label == 0 and type(r.text) == "number" and r.text ~= 0 then
        out[#out + 1] = r.text
      end
    end
    return out
  end

  -- the position code of a scPosType bit set (0 = none of the four)
  local function place_of(bits)
    if type(bits) ~= "number" then
      return 0
    end
    for _, b in ipairs(MC.PLACE_BITS) do
      if math.floor(bits / b[1]) % 2 == 1 then
        return b[2]
      end
    end
    return 0
  end

  --- Every version of the character of `card` (VRFW.persons) as the dock's "id,id,…" field ("" = his card's character only).
  local function versions_of(card)
    local known = MC.versions_cache[card]
    if known ~= nil then
      return known
    end
    local chara = VRFW.host.command(MC.CHARA_OF_CARD, card)
    local list = type(chara) == "number" and chara ~= 0 and VRFW.host.command(MC.PERSON_VERSIONS, chara) or nil
    local parts = {}
    for _, v in ipairs(type(list) == "table" and list or {}) do
      if type(v) == "number" then
        parts[#parts + 1] = string.format("%.0f", u32(v))
      end
    end
    known = table.concat(parts, ",")
    MC.versions_cache[card] = known
    return known
  end

  --- Internal: The players of `scope` ("starters" or the squad) for team type tt.
  function MC.players(scope, tt)
    tt = tt or 0
    local limits = MC.LAST[tt] or MC.LAST[0]
    local last = limits[scope == "starters" and "starters" or "squad"]
    local set = VRFW.host.command(MC.VS_SET)
    local out = {}
    if type(set) ~= "number" then
      return out
    end
    local okF, formation = VRFW.host.command(MC.TEAM_SET_INFO, set, tt, 4)
    if not okF then
      formation = nil
    end
    for k = 0, 28 do
      local ok, hdl = VRFW.host.command(MC.MEMBER, set, tt, k, 0)
      if ok and type(hdl) == "number" and hdl ~= 0 then
        local okP, pos = VRFW.host.command(MC.MEMBER, set, tt, k, 1)
        if okP and type(pos) == "number" and pos >= 0 and pos <= last then
          local place = nil
          if pos <= limits.starters then
            place = 0
            if type(formation) == "number" then
              local okP2, bits = VRFW.host.command(MC.FORMATION_INFO, 6, formation, pos)
              if okP2 then
                place = place_of(bits)
              end
            end
          end
          local chara_param = VRFW.host.command(MC.STATUS, hdl, 4)
          out[#out + 1] = {hdl = hdl, card = u32(chara_param), level = tonumber((VRFW.host.command(MC.STATUS, hdl, 0))) or 0,
                           rarity = tonumber((VRFW.host.command(MC.STATUS, hdl, 12))) or -1, pos = pos, place = place,
                           avatar = VRFW.host.command(MC.IS_AVATAR, chara_param) == true}
        end
      end
    end
    return out
  end

  local function log_dock(c, tt, dock, ps, ok, failed)
    if MC.logged_dock ~= dock then
      MC.logged_dock = dock
      MC.logged = {}
    end
    if MC.logged[c.i] then
      return
    end
    MC.logged[c.i] = true
    local avatars, attributes = 0, 0
    for _, p in ipairs(ps) do
      if p.avatar then
        avatars = avatars + 1
      end
      if VRFW.host.command(MC.HAS_ATTRIBUTE, p.hdl, MC.ATTRIBUTE_AVATAR) == true then
        attributes = attributes + 1
      end
    end
    MC.log("dock team", tt or 0, c.name, "players", #ps, "avatars", avatars, "avatar_attribute", attributes,
           "ok", ok, "failed", failed ~= "" and failed or "-")
  end

  --- Internal: The squad members of team type tt with a move of a banned category equipped, { {p = player, move = id}, ... }.
  function MC.move_offenders(c, tt)
    local out = {}
    local m = c and c.moves
    if m == nil or m.codes == nil or next(m.codes) == nil or m.sides == "rival" then
      return out
    end
    local call = VRFW.host.real_command or funcLuaCommand
    -- every member counts whatever the challenge's scope: a bench player can come on
    for _, p in ipairs(MC.players("squad", tt)) do
      for slot = 0, MC.move_slots() - 1 do
        local okm, move = pcall(call, MC.GET_SKILL, p.hdl, slot)
        move = okm and type(move) == "number" and u32(move) or 0
        local known, cat = false, nil
        if move ~= 0 then
          known, cat = VRFW.host.command(MC.SKILL_INFO, move, 9)
        end
        if known and m.codes[cat] then
          out[#out + 1] = {p = p, move = move}
          break
        end
      end
    end
    if #out > 0 then
      MC.log("moves equipped", c.name, "banned", m.banned, "offenders", #out)
    end
    return out
  end

  -- the name of a move ("" = unknown)
  local function move_name(move)
    local known, id = VRFW.host.command(MC.SKILL_INFO, move, 4)
    if not known or type(id) ~= "number" then
      return ""
    end
    local a, b = VRFW.host.command(MC.SKILL_NAME, id)
    return type(a) == "string" and a or type(b) == "string" and b or ""
  end

  --- Internal: Checks challenge i against the squad; answers ok, failed, bad, players, move offenders.
  function MC.check(i, tt, cleared)
    local c = MC.details(i)
    if c == nil then
      return true, {}, {}, {}, {}
    end
    -- the move rule holds at entry too: no member may have a banned move equipped
    local moved = MC.move_offenders(c, tt)
    if not MC.team_ruled(c) then
      return #moved == 0, {}, {}, {}, moved
    end
    -- a team that cannot be read is never checked as empty: the check cannot run, so the challenge is not met
    if type(VRFW.host.command(MC.VS_SET)) ~= "number" then
      MC.warn("challenge", c.name, "not met: the active team set cannot be read (CMND_GET_VS_USE_TEAM_SET answered nothing)")
      return false, {}, {}, {}, moved
    end
    local ps = MC.players(c.scope, tt)
    local ok, failed, bad, dock = MC.judge(i, ps, cleared)
    log_dock(c, tt, tostring(tt or 0) .. "|" .. dock, ps, ok, table.concat(failed, ","))
    return ok and #moved == 0, failed, bad, ps, moved
  end

  -- the CHECK command's dock text of `players` ({ card, level, rarity, place (nil = off the starter places), avatar })
  local function dock_text(players)
    local parts = {}
    for _, p in ipairs(players) do
      -- not "%d": card ids >= 2^31 (32-bit `long`); the place only for starters
      parts[#parts + 1] = string.format("%.0f:%.0f:%.0f:%.0f:%d:%s", u32(p.card), p.level, p.rarity, p.place or -1,
        p.avatar and 1 or 0, versions_of(u32(p.card)))
    end
    return table.concat(parts, ";")
  end

  --- Internal: Judges challenge i's squad rules on the given players ({ card, level, rarity, place (nil = off the
  --- starter places), avatar }), not on a team: answers ok, the failed rules' numbers, the indices (1-based) of the
  --- players who break a rule, the dock text it checked. The one rule check of every caller (a team, the club, a
  --- screen's own pick); a broken check never lets them through.
  function MC.judge(i, players, cleared)
    local dock = dock_text(players)
    local ok, failed, bad, why = VRFW.host.command(MC.CMD.CHECK, i, dock, cleared and 1 or 0)
    if type(ok) ~= "boolean" then
      MC.warn("challenge", i, "not met: CMND_VRFW_TEAM_CHALLENGE_CHECK answered", tostring(ok), "for", #players, "players")
      return false, {}, {}, dock
    end
    if type(why) == "string" and why ~= "" then
      MC.warn("challenge", i, "not met:", why)
    end
    return ok == true, VRFW.ids.list(failed), VRFW.ids.list(bad), dock
  end

  --- Advanced: The squad rules of match row (game, diff) judged on the given players, as the gate judges a team
  --- (players: { card, level, rarity, place (nil = off the starter places), avatar }): answers ok (true when the row has
  --- no squad rule) and a set of the indices (1-based) of the players who break a rule. For a screen that picks
  --- players itself (Super Victory Road's «Preparar equipo»).
  function MC.judge_players(game, diff, players, beaten)
    local i = MC.applies(game, diff, beaten)
    local c = i and MC.details(i)
    if c == nil or not MC.team_ruled(c) then
      return true, {}
    end
    local ok, _, bad = MC.judge(i, players, MC.won(game, diff, beaten))
    local set = {}
    for _, k in ipairs(bad) do
      set[k] = true
    end
    return ok, set
  end

  --- Internal: The row a restricted match plays with its supplied squad: its challenge covers `diff` and leaves SUPPLY_ROW out (nil = none).
  function MC.supply_row(game, diff)
    local i = MC.of(game, diff)
    local c = i and MC.details(i)
    if c == nil or not MC.team_ruled(c) or next(c.diffs) == nil or not c.diffs[diff] or c.diffs[MC.SUPPLY_ROW] or diff == MC.SUPPLY_ROW then
      return nil
    end
    return MC.SUPPLY_ROW
  end

  -- the club's players as judge players (off the starter places)
  local function judged_club(list)
    local out = {}
    for k, p in ipairs(list) do
      out[k] = {card = p.param, level = p.level, rarity = p.rarity, avatar = VRFW.host.command(MC.IS_AVATAR, p.param) == true}
    end
    return out
  end

  --- Internal: Whether the whole club can field challenge i: the club minus every player the rules reject still fills the starters and passes.
  function MC.club_can_field(i, tt, cleared)
    if not MC.team_ruled(MC.details(i)) then
      return true
    end
    local roster = VRFW.recruit ~= nil and VRFW.recruit.roster() or nil
    if roster == nil then
      return true   -- the club cannot be read: the challenge's normal refusal stands
    end
    local need = (MC.LAST[tt or 0] or MC.LAST[0]).starters + 1
    local ok, _, bad = MC.judge(i, judged_club(roster), cleared)
    local rejected = {}
    for _, k in ipairs(bad) do
      rejected[k] = true
    end
    local eligible = {}
    for k, p in ipairs(roster) do
      if not rejected[k] then
        eligible[#eligible + 1] = p
      end
    end
    if #eligible < need then
      MC.log("club", i, "players", #roster, "eligible", #eligible, "cannot field")
      return false
    end
    if not ok then
      ok = MC.judge(i, judged_club(eligible), cleared)
    end
    MC.log("club", i, "players", #roster, "eligible", #eligible, ok and "can field" or "cannot field")
    return ok
  end

  -- split "a=1;b=(x;y);c=(p)|(q)" at top-level `;`
  local function parts_of(s)
    local out, depth, cur = {}, 0, {}
    for ch in string.gmatch(s or "", ".") do
      if ch == "(" then
        depth = depth + 1
      elseif ch == ")" then
        depth = depth - 1
      end
      if ch == ";" and depth == 0 then
        out[#out + 1] = table.concat(cur)
        cur = {}
      else
        cur[#cur + 1] = ch
      end
    end
    if #cur > 0 then
      out[#out + 1] = table.concat(cur)
    end
    return out
  end

  local function inner(s)
    return (s or ""):match("^%((.*)%)$") or s or ""
  end

  local function words(map, list)
    local t = {}
    for _, v in ipairs(VRFW.ids.list(list)) do
      t[#t + 1] = text(map[v])
    end
    return table.concat(t, text(MC.T.OR))
  end

  local function series_names(list)
    local t = {}
    for _, v in ipairs(VRFW.ids.list(list)) do
      local okc, name = VRFW.host.menu_command(MC.SERIES, 1, v)
      if okc and type(name) == "string" and name ~= "" then
        t[#t + 1] = name
      end
    end
    return table.concat(t, text(MC.T.OR))
  end

  local function bounds(v)
    local a, z = v:match("^(%-?%d*)%-(%-?%d*)$")
    return tonumber(a), tonumber(z)
  end

  --- Internal: The filter description (CMND_VRFW_TEAM_CHALLENGE_REQ's last value) in words.
  function MC.filter(desc)
    local out = {}
    for _, part in ipairs(parts_of(desc)) do
      local k, v = part:match("^(%a+)=(.*)$")
      if k == "gender" then
        out[#out + 1] = text(MC.T.GENDER[tonumber(v)])
      elseif k == "element" then
        out[#out + 1] = fmt(MC.T.F_ELEMENT, words(MC.T.ELEMENT, v))
      elseif k == "position" then
        out[#out + 1] = fmt(MC.T.F_POSITION, words(MC.T.POSITION, v))
      elseif k == "series" then
        local names = series_names(v)
        out[#out + 1] = fmt(MC.T.F_SERIES, names ~= "" and names or tostring(#VRFW.ids.list(v)))
      elseif k == "team" then
        out[#out + 1] = fmt(MC.T.F_TEAM, tonumber(v) or 0)
      elseif k == "chara" then
        out[#out + 1] = fmt(MC.T.F_CHARA, tonumber(v) or 0)
      elseif k == "squad" then
        out[#out + 1] = fmt(VRFW.crc32(MC.T.F_SQUAD), tonumber(v) or 0)
      elseif k == "level" or k == "rarity" then
        local a, z = bounds(v)
        local T = MC.T
        local min_id, max_id, both = T.F_LEVEL_MIN, T.F_LEVEL_MAX, T.F_LEVEL
        if k == "rarity" then
          min_id, max_id, both = T.F_RARITY_MIN, T.F_RARITY_MAX, T.F_RARITY
        end
        if a and z then
          out[#out + 1] = fmt(both, a, z)
        elseif a then
          out[#out + 1] = fmt(min_id, a)
        elseif z then
          out[#out + 1] = fmt(max_id, z)
        end
      elseif k == "avatar" then
        out[#out + 1] = v == "1" and text(MC.T.F_AVATAR) or fmt(MC.T.F_NOT, text(MC.T.F_AVATAR))
      elseif k == "not" then
        out[#out + 1] = fmt(MC.T.F_NOT, MC.filter(inner(v)))
      elseif k == "any" then
        local alts = {}
        for alt in string.gmatch(v, "%b()") do
          alts[#alts + 1] = MC.filter(inner(alt))
        end
        out[#out + 1] = table.concat(alts, text(MC.T.OR))
      end
    end
    if #out == 0 then
      return text(MC.T.ANYONE)
    end
    return table.concat(out, text(MC.T.AND))
  end

  --- Internal: Appends the requirement lines of challenge i at `path` to `lines`; answers `lines`.
  function MC.lines(i, path, depth, lines)
    lines = lines or {}
    local kind, lo, hi, own, nsub, desc, own_values = VRFW.host.command(MC.CMD.REQ, i, path)
    if type(kind) ~= "string" or kind == "" then
      return lines
    end
    local pad = string.rep("  ", depth or 0) .. "· "
    local own_text = type(own) == "number" and own ~= 0 and filled(own, values_of(own_values)) or ""
    if own_text ~= "" then
      lines[#lines + 1] = pad .. own_text
      return lines
    end
    local what = MC.filter(desc)
    if kind == "every" then
      lines[#lines + 1] = pad .. fmt(MC.T.EVERY, what)
    elseif kind == "none" then
      lines[#lines + 1] = pad .. fmt(MC.T.NONE, what)
    elseif kind == "count" then
      if lo >= 0 and hi >= 0 then
        lines[#lines + 1] = pad .. fmt(MC.T.BETWEEN, lo, hi, what)
      elseif hi >= 0 then
        lines[#lines + 1] = pad .. fmt(MC.T.AT_MOST, hi, what)
      else
        lines[#lines + 1] = pad .. fmt(MC.T.AT_LEAST, math.max(lo, 0), what)
      end
    elseif kind == "any" or kind == "all" then
      lines[#lines + 1] = pad .. text(kind == "any" and MC.T.ANY_OF or MC.T.ALL_OF)
      for k = 1, nsub or 0 do
        MC.lines(i, path .. "/" .. k, (depth or 0) + 1, lines)
      end
    end
    return lines
  end

  --- Internal: The line of required starter k (1-based) of challenge i.
  function MC.required_line(i, k)
    local c = MC.details(i)
    local r = c and c.required[k]
    if r == nil then
      return nil
    end
    local pad = "· "
    if type(r.text) == "number" and r.text ~= 0 and text(r.text) ~= "" then
      return pad .. text(r.text)
    end
    local who = fmt(MC.T.F_CHARA, r.count)
    if #r.places == 0 then
      return pad .. fmt(MC.T.REQUIRED, who)
    end
    return pad .. fmt(MC.T.REQUIRED_PLACES, who, words(MC.T.POSITION, table.concat(r.places, ",")))
  end

  -- True when failed condition `k` of challenge i (a top-level condition, 1-based) bounds the players' level.
  local function bounds_level(i, k)
    local _, _, _, _, _, desc = VRFW.host.command(MC.CMD.REQ, i, tostring(k))
    return type(desc) == "string" and desc:find("level=", 1, true) ~= nil
  end

  -- The text of a row named `name` (its id: VRFW.crc32), its {1}.. filled.
  local function named(name, ...)
    return fmt(VRFW.crc32(name), ...)
  end

  local function capital(s)
    return (s:gsub("^%l", string.upper))
  end

  -- The filter keys of a filter description ("level=-90;element=3" -> {level = "-90", element = "3"}).
  local function keys_of(desc)
    local out = {}
    for _, part in ipairs(parts_of(desc)) do
      local k, v = part:match("^(%a+)=(.*)$")
      if k ~= nil then
        out[k] = v
      end
    end
    return out
  end

  --- Internal: The headline of failed condition k (1-based, top level; past the conditions: required starter k - nreq)
  --- of challenge info c, for the team warning's rule card: rule (the big line), sub (the line under it: who it is for,
  --- or the whole condition).
  function MC.headline(c, k)
    local i = c.i
    if k > c.nreq then
      local line = MC.required_line(i, k - c.nreq) or ""
      return (line:gsub("^· ", "")), ""
    end
    local kind, lo, hi, own, _, desc, own_values = VRFW.host.command(MC.CMD.REQ, i, tostring(k))
    desc = type(desc) == "string" and desc or ""
    local only = keys_of(desc)
    local own_text = type(own) == "number" and own ~= 0 and filled(own, values_of(own_values)) or ""
    local starters = c.scope == "starters"
    local rule
    if next(only, next(only)) == nil and only.level ~= nil then
      local a, z = bounds(only.level)
      if a and z then
        rule = named(MC.T.RULE_LEVEL, a, z)
      elseif a then
        rule = named(MC.T.RULE_LEVEL_MIN, a)
      elseif z then
        rule = named(MC.T.RULE_LEVEL_MAX, z)
      end
    end
    rule = rule or capital(MC.filter(desc))
    if kind == "every" then
      return own_text ~= "" and own_text or rule, named(starters and MC.T.SCOPE_STARTERS or MC.T.SCOPE_SQUAD)
    elseif kind == "none" then
      return own_text ~= "" and own_text or rule,
        named(starters and MC.T.SCOPE_NONE_STARTERS or MC.T.SCOPE_NONE_SQUAD)
    end
    local lines = MC.lines(i, tostring(k), 0, {})
    local whole = (lines[1] or ""):gsub("^· ", "")
    if kind == "count" then
      return own_text ~= "" and own_text or rule, own_text ~= "" and "" or whole
    end
    return whole, ""
  end

  --- Internal: The refusal of a match row's challenge as a team warning window (VRFW.team_warning.show spec: the title,
  --- the refusal and the failed rule lines, the count of players that break them, a hint, the active VS dock to draw and
  --- the handles to mark, and the rule card's parts: VRFW.team_warning.show spec.card, docs/framework/team-warning.md);
  --- nil when the team is allowed. `route` = the line the window shows top left (the board's name; nil = none).
  function MC.warning(game, tt, diff, beaten, route)
    local i = MC.applies(game, diff, beaten)
    if i == nil then
      return nil
    end
    local ok, failed, bad, ps, moved = MC.check(i, tt, MC.won(game, diff, beaten))
    local c = MC.details(i)
    MC.log("check", c and c.name or i, "game", game, ok and "ok" or "refused", "failed", table.concat(failed, ","), "players", #ps, "offenders", #bad, "moves", #moved)
    if ok or c == nil then
      return nil
    end
    local t = filled(c.title, c.values)
    local lines = {text(MC.T.REFUSED) .. (c.scope == "starters" and (" " .. text(MC.T.STARTERS)) or "")}
    local d = filled(c.description, c.values)
    if d ~= "" then
      lines[#lines + 1] = d
    end
    local level = false
    for _, k in ipairs(failed) do
      if k > c.nreq then
        lines[#lines + 1] = MC.required_line(i, k - c.nreq)
      else
        MC.lines(i, tostring(k), 0, lines)
        level = level or bounds_level(i, k)
      end
    end
    local marks, seen = {}, {}
    local function mark(handle)
      if handle ~= nil and not seen[handle] then
        seen[handle] = true
        marks[#marks + 1] = handle
      end
    end
    if #moved > 0 then
      local names = {}
      for n, o in ipairs(moved) do
        mark(o.p.hdl)
        if n <= MC.MAX_NAMES then
          local nm = VRFW.host.command(MC.NAME, o.p.hdl)
          local mv = move_name(o.move)
          nm = type(nm) == "string" and nm or "?"
          names[#names + 1] = mv ~= "" and (nm .. " (" .. mv .. ")") or nm
        end
      end
      local s = table.concat(names, text(MC.T.AND))
      if #moved > MC.MAX_NAMES then
        s = fmt(MC.T.MORE, s, #moved - MC.MAX_NAMES)
      end
      lines[#lines + 1] = "· " .. fmt(MC.T.MOVES_EQUIPPED, s)
    end
    for _, k in ipairs(bad) do
      mark(ps[k] and ps[k].hdl)
    end
    -- the rule card: the first failed rule big, who it is for, how many players meet it, the other failed rules under it
    local rule, sub = "", ""
    local extra = {}
    for n, k in ipairs(failed) do
      if n == 1 then
        rule, sub = MC.headline(c, k)
      else
        local r2, s2 = MC.headline(c, k)
        extra[#extra + 1] = s2 ~= "" and (r2 .. " · " .. s2) or r2
      end
    end
    if rule == "" and #moved > 0 then
      rule = lines[#lines]:gsub("^· ", "")
    end
    local oks = {}
    for _, p in ipairs(#bad > 0 and ps or {}) do
      if not seen[p.hdl] then
        oks[#oks + 1] = p.hdl
      end
    end
    local card = {rule = rule, sub = sub, extra = extra, oks = oks,
      route = type(route) == "string" and route or "",
      total = #bad > 0 and #ps or 0, pass = #bad > 0 and (#ps - #bad) or 0,
      challenge = {game = game, diff = diff, beaten = beaten == true, tt = tt or 0}}
    return {title = fmt(MC.T.HEAD, t ~= "" and t or c.name), lines = lines,
      count = #marks > 0 and fmt(MC.T.OFFENDERS, #marks) or "",
      hint = text(VRFW.crc32(#marks == 0 and MC.T.HINT_TEAM or level and MC.T.HINT_LEVEL or MC.T.HINT)),
      set = VRFW.host.command(MC.VS_SET), team = tt or 0, marks = marks, card = card}
  end

  --- Internal: The challenge status of a match row as a table; nil when there is none.
  function MC.status(game, tt, diff, beaten)
    local i = MC.applies(game, diff, beaten)
    local c = i ~= nil and MC.details(i) or nil
    if c == nil then
      return nil
    end
    local cleared = MC.won(game, diff, beaten)
    local ok, _, bad, _, moved = MC.check(i, tt, cleared)
    local team_ruled = MC.team_ruled(c)
    local label = team_ruled and filled(c.short, c.values) or ""
    local rich = team_ruled and filled(c.short, c.values, true) or ""
    if team_ruled and label == "" then
      label = filled(c.title, c.values)
      rich = label
    end
    if team_ruled and label == "" then
      label, rich = c.name, c.name
    end
    -- `label` = plain text naming every suffix; `parts` = the same line with its series icons and the required starters' faces inline
    for _, r in ipairs(team_ruled and c.required or {}) do
      local suffix = r.label ~= 0 and not (r.until_first_clear and cleared) and text(r.label) or ""
      if suffix ~= "" then
        label = fmt(MC.T.WITH_REQUIRED, label, suffix)
        rich = fmt(MC.T.WITH_REQUIRED, rich, r.chara ~= 0 and icon_mark("face", r.chara) or suffix)
      end
    end
    for _, suffix in ipairs({c.auras ~= nil and text(c.auras.label) or "", c.moves ~= nil and text(c.moves.label) or ""}) do
      if suffix ~= "" and label == "" then
        label, rich = suffix, suffix
      elseif suffix ~= "" then
        label = fmt(MC.T.WITH_REQUIRED, label, suffix)
        rich = fmt(MC.T.WITH_REQUIRED, rich, suffix)
      end
    end
    if label == "" then
      return nil
    end
    return {i = i, ok = ok, offenders = #bad + #moved, label = label, parts = label_parts(rich)}
  end

  --- Internal: The aura rule a challenge keeps on its own rows after the first clear (AlwaysRefused), nil = none: only on
  --- the challenge's Difficulties, whatever the clear state; every other row of the game (free match included) is free of it.
  function MC.always_auras(game, diff)
    local i = MC.of(game, diff)
    local c = i ~= nil and MC.details(i) or nil
    if c == nil or c.auras == nil or c.auras.always_allowed == nil then
      return nil
    end
    return c
  end

  --- Internal: Arms the aura and move rules the challenge on a match row declares. `rule_row` = the challenge's own row when
  --- the match is played on another one (a supplied squad): the auras it always refuses are refused there too.
  function MC.arm_auras(game, diff, beaten, rule_row)
    local i = MC.applies(game, diff, beaten)
    local c = i ~= nil and MC.details(i) or nil
    pcall(funcLuaCommand, MC.AURAS_DISARM)
    if c ~= nil and c.auras ~= nil then
      MC.log("auras", c.name, "game", game, "allowed", c.auras.allowed == "" and "none" or c.auras.allowed, "sides", c.auras.sides)
      pcall(funcLuaCommand, MC.AURAS_ARM, c.auras.allowed, c.auras.sides)
    elseif c == nil then
      local a = MC.always_auras(game, rule_row or diff)
      if a ~= nil then
        MC.log("auras", a.name, "game", game, "row", diff, "after the clear", "allowed", a.auras.always_allowed, "sides", a.auras.sides)
        pcall(funcLuaCommand, MC.AURAS_ARM, a.auras.always_allowed, a.auras.sides)
      end
    end
    if c ~= nil and c.moves ~= nil then
      MC.log("moves", c.name, "game", game, "banned", c.moves.banned, "sides", c.moves.sides)
      pcall(funcLuaCommand, MC.MOVES_ARM, c.moves.banned, c.moves.sides)
    end
  end

  --- Internal: True when the match row's challenge lets the match start; a refusal opens the team warning window.
  function MC.gate(game, tt, diff, beaten)
    local warning = MC.warning(game, tt, diff, beaten)
    if warning == nil then
      MC.arm_auras(game, diff, beaten)
      return true
    end
    pcall(funcLuaCommand, MC.SE, MC.SE_NG)
    VRFW.team_warning.show(warning)
    return false
  end
end
