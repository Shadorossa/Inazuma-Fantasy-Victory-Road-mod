-- lua_patch.scope: lazy
-- VRFW.archetype: the archetypes of a team in the menus and the match HUD (docs/framework/archetype.md §6), the game's
-- six and the mods' alike: which ones a team or a match side plays with, what each one is, and the row of their icons.
-- A team with one archetype (or the option off) is drawn by the game's own code: the icons are then put away.
if VRFW.archetype == nil then
  local A = {}
  --- Advanced: The archetypes of a team in the menus: lists, declarations, names, icons.
  VRFW.archetype = A

  --- Internal: first archetype number that belongs to mods (the game's builds come before it).
  A.FIRST = 7
  --- Internal: the game's «Libertad» build (no archetype), the last number before the mods' ones.
  A.FREEDOM = A.FIRST - 1
  --- Internal: the places a screen has for the archetypes of one team (the match's own limit is A.most()).
  A.MOST = 3
  --- Internal: icon_common, the atlas of the archetype icons, without and with a language folder.
  A.ICONS, A.ICONS_LG = 2320109963, 502529699

  local C = VRFW.commands
  local FIELDS = 3                              -- number, points, rank of each place of a list command's answer

  --- Internal: the fields a mod's archetype declares for the menus: { name, desc, icon, large, gauge, rank_up,
  --- rank_down, effects, ranks, kickoff } (text ids, sprite ids, the number of ranks, the rank at kick-off), nil for
  --- the game's builds.
  function A.info(n)
    if type(n) ~= "number" or n < A.FIRST then return nil end
    local has, name, desc, icon, large, gauge, rank_up, rank_down, effects, ranks, kickoff =
      VRFW.host.command(C.VRFW_ARCHETYPE_INFO, n)
    if has ~= true then return nil end
    return { name = name, desc = desc, icon = icon, large = large, gauge = gauge, rank_up = rank_up,
      rank_down = rank_down, effects = effects, ranks = ranks, kickoff = kickoff }
  end

  --- Internal: the numbers of the listed archetypes, ascending (empty when no mod declares one); one its mode picks
  --- itself (`pick_state`) is not listed.
  function A.numbers()
    local out = {}
    while true do
      local n = VRFW.host.command(C.VRFW_ARCHETYPE_LIST, #out + 1)
      if type(n) ~= "number" or n < A.FIRST then return out end
      out[#out + 1] = n
    end
  end

  local function list_of(command, ...)
    local r = table.pack(VRFW.host.command(command, ...))
    local out = {}
    for i = 1, tonumber(r[1]) or 0 do
      local at = FIELDS * i
      if type(r[at]) ~= "number" or r[at] < 0 then break end
      out[i] = { number = r[at], points = r[at + 1], rank = r[at + 2] }
    end
    return out
  end

  --- Advanced: The archetypes of team `party` of team set `dock`, the main one first: { { number, points, rank }, ... }
  --- with the rank at kick-off; empty for «Libertad». Each gives 1 / #list of its team effect.
  function A.team_list(dock, party)
    return list_of(C.VRFW_ARCHETYPE_TEAM_LIST, dock or 0, party or 0)
  end

  --- Advanced: The points of team `party` of team set `dock`, where a team can play with several archetypes: { most = what a
  --- whole team can have, needed = what a second or a third one needs, waiting = { number, points } of the first one that
  --- is not in yet, nil without one }; nil where a team plays with one only.
  function A.team_points(dock, party)
    local most, needed, number, points = VRFW.host.command(C.VRFW_ARCHETYPE_TEAM_POINTS, dock or 0, party or 0)
    if type(most) ~= "number" or most <= 0 then return nil end
    return { most = most, needed = needed, waiting = number >= 0 and { number = number, points = points } or nil }
  end

  --- Advanced: The archetypes of match side `side` (0 / 1), the main one first, with their rank now.
  function A.match_list(side)
    if side ~= 0 and side ~= 1 then return {} end
    return list_of(C.VRFW_ARCHETYPE_MATCH_LIST, side)
  end

  --- Advanced: How many archetypes a team can play with now (1: a single one, as in the game).
  function A.most()
    return tonumber((VRFW.host.command(C.VRFW_ARCHETYPE_MOST))) or 1
  end

  --- Internal: the main archetype of a list when it is a mod's: its number and its rank, else nil.
  function A.declared(list)
    local x = list[1]
    if x ~= nil and x.number >= A.FIRST then return x.number, x.rank end
    return nil
  end

  --- Internal: the white icon (icon_common sprite) of any archetype.
  function A.icon(n)
    return MENU_DEF.GetBuildTypeLargeTextureIdFromTeamBuildType(n)
  end

  --- Internal: the name of any archetype in the player's language.
  function A.name(n)
    return VRFW.host.text(MENU_DEF.GetBuildTypeNameTextIdFromTeamBuildType(n))
  end

  --- Internal: the explanation of any archetype in the player's language.
  function A.explanation(n)
    return VRFW.host.text(MENU_DEF.GetBuildTypeExplanationTextIdFromTeamBuildType(n))
  end

  --- Internal: the text `key` of archetypes_keys.toml, filled.
  function A.text(key, ...)
    return VRFW.text_fold.fill_template(VRFW.host.text("VRFW." .. key), ...)
  end

  -- The game's text colour tags of a split amount: its highlight (the orange of a passive's values) and the greyed-out one.
  local SPLIT_ON, GREY_ON, COLOUR_OFF = "[CPASSIVE01]", "[CGRAYOUT04]", "[C]"

  -- `value` for the player: whole when it is, else one decimal, with the language's decimal separator (VRFW.archetype_decimal).
  local function part_text(value)
    local text = string.format("%.1f", value):gsub("%.0$", "")
    if text:find("%.") then text = text:gsub("%.", A.text("archetype_decimal")) end
    return text
  end

  --- Internal: `text` (an effects text of the game or a mod) for a team that plays with `n` archetypes: every amount (a
  --- number with a sign or a percent sign) shows its part, 1 / n of it, in the game's highlight colour, and the whole amount
  --- after it in grey brackets («DF +30 % (+60 %)»). `n` of 1 or less leaves the text as it is. The part is the one the
  --- match applies (Archetype.share = 1 / the places taken, Scripts/archetype.lua). Call it when a page is drawn.
  function A.split_effects(text, n)
    if type(text) ~= "string" or type(n) ~= "number" or n <= 1 then return text end
    local out, at = {}, 1
    while true do
      local from, to, sign, digits = text:find("([%+%-]?)(%d+)", at)
      if from == nil then break end
      local fraction = text:match("^[%.,]%d+", to + 1)    -- «7,5»: the decimals belong to the number
      if fraction ~= nil then
        digits, to = digits .. fraction, to + #fraction
      end
      local tail = text:match("^%s?%%", to + 1) or ""
      local whole = tonumber((digits:gsub(",", ".")))
      -- an amount carries a sign or a percent sign; a bare number (a count, a time) stays
      if whole ~= nil and (sign ~= "" or tail ~= "") then
        out[#out + 1] = text:sub(at, from - 1)
        local piece = sign .. part_text(whole / n) .. tail
        out[#out + 1] = SPLIT_ON .. piece .. COLOUR_OFF .. " " .. GREY_ON .. "(" .. sign .. digits .. tail .. ")" .. COLOUR_OFF
        at = to + #tail + 1
      else
        out[#out + 1] = text:sub(at, to)
        at = to + 1
      end
    end
    out[#out + 1] = text:sub(at)
    return table.concat(out)
  end

  --- Internal: draws sprite `sprite` of atlas `atlas` on texture slot `slot`.
  function A.sprite(layer, instance, atlas, sprite, slot)
    VRFW.host.menu_command(C.SET_SPRITE, layer, atlas, sprite, slot, 0, instance)
  end

  --- Internal: puts quad `node` at x, y (its top left corner, y up) with size w, h. A quad is put away with the empty
  --- picture (A.hide), never with a size of 0.
  function A.quad(layer, instance, node, x, y, w, h)
    VRFW.host.menu_command(C.NODE_POSITION, layer, instance, node, 0, x)
    VRFW.host.menu_command(C.NODE_POSITION, layer, instance, node, 1, y)
    VRFW.host.menu_command(C.NODE_SIZE, layer, instance, node, w, h)
  end

  -- ---------------------------------------------------------------------------------------- the icons of a build quad
  -- A screen's one icon is the quad _icon_build_dmy01. Menus/icon_row.toml adds three icons and two lines beside it;
  -- all numbers below but the quad's own place are parts of that quad's side.
  local MAIN_MESH = VRFW.crc32("_icon_build_dmy01")
  local MAIN_SLOT = VRFW.crc32("icon_build_dmy01")
  local BLANK = VRFW.crc32("vrfw_archetype_blank")
  local ICON_NODES, ICON_SLOTS, LINE_NODES, LINE_SLOTS = {}, {}, {}, {}
  for i = 1, 3 do
    ICON_NODES[i] = VRFW.crc32("_icon_build_dmy01_icon" .. i)
    ICON_SLOTS[i] = VRFW.crc32("icon_build_dmy01_icon" .. i)
  end
  for i = 1, 2 do
    LINE_NODES[i] = VRFW.crc32("_icon_build_dmy01_line" .. i)
    LINE_SLOTS[i] = VRFW.crc32("icon_build_dmy01_line" .. i)
  end

  -- per screen: the place of the quad in its layout (its top left corner, y up, and its side, px), the line's picture and
  -- size, and for two and three archetypes the icons' size and the centres from the
  -- quad's centre (icons) and of the lines between them
  local BROWN, BLUE = VRFW.crc32("vrfw_archetype_line_brown"), VRFW.crc32("vrfw_archetype_line_blue")
  --- Internal: the places of the icons on each screen: the team dock's box, the pitch plate, the header of the team bonuses.
  A.PLACES = {
    box = { x = -143, y = -37, side = 94, line = BROWN, line_w = 0.23, line_h = 0.70,
      [2] = { size = 0.95, icons = { -0.45, 0.45 }, lines = { 0 } },
      [3] = { size = 0.78, icons = { -0.60, 0, 0.60 }, lines = { -0.30, 0.30 } } },
    plate = { x = -24, y = 24, side = 48, line = BROWN, line_w = 0.22, line_h = 0.77,
      [2] = { size = 0.90, icons = { -0.45, 0.45 }, lines = { 0 } },
      [3] = { size = 0.82, icons = { -0.75, 0, 0.75 }, lines = { -0.37, 0.37 } } },
    header = { x = 0, y = 0, side = 48, line = BLUE, line_w = 0.25, line_h = 0.83,
      [2] = { size = 0.98, icons = { -0.125, 2.27 }, lines = { 1.07 } },
      [3] = { size = 0.98, icons = { -0.75, 1.125, 3.0 }, lines = { 0.19, 2.06 } } },
  }

  --- Internal: gives every quad of the icons' row on an instance the empty picture, before anything draws it. Their
  --- texture slots are this framework's, so no picture of the game's answers them: until one is set the game closes at
  --- the first frame that draws the instance (nie.exe 0x596B50), whatever the number of archetypes, a copy of the
  --- layout that shows none included (the page dots of the team bonuses, 2026-12-15). `more`: another slot to fill.
  function A.blank(layer, instance, more)
    for _, slot in ipairs(ICON_SLOTS) do A.sprite(layer, instance, A.ICONS, BLANK, slot) end
    for _, slot in ipairs(LINE_SLOTS) do A.sprite(layer, instance, A.ICONS, BLANK, slot) end
    if more ~= nil then A.sprite(layer, instance, A.ICONS, BLANK, more) end
  end

  --- Internal: puts the picture of texture slot `slot` away (the empty picture).
  function A.hide(layer, instance, slot)
    A.sprite(layer, instance, A.ICONS, BLANK, slot)
  end

  local moved = {}                              -- layer -> { x, y, side }: the quad's place where a mod moved it
  local drawn = {}                              -- layer -> instance -> the last drawing: { list, place, atlas }

  -- a piece of the row: its centre `x` from the quad's centre and its size, as parts of the quad's side
  local function centred(layer, instance, node, quad, x, w, h)
    A.quad(layer, instance, node, quad.x + quad.side * (0.5 + x - w / 2), quad.y + quad.side * (h - 1) / 2,
      quad.side * w, quad.side * h)
  end

  --- Internal: the icons of `list` in the place of the build icon of a layer, the main one first; true when drawn. One
  --- archetype or none: false, the game's icon stays and the row goes away. `place`: a row of A.PLACES; `atlas`: the
  --- atlas the screen's own code draws the icon from. Every quad of the row always has a picture (A.blank), the put away
  --- ones the empty one. Call it once the instance is set up (a setup event or a paint): asking a layer that still loads
  --- about a mesh closes the game (nie.exe 0x55AF78).
  function A.draw_icons(layer, instance, list, place, atlas)
    if VRFW.host.menu_command(C.IS_MESH_VISIBLE, layer, MAIN_MESH, instance) ~= true then list = {} end
    local at = place[#list]
    local quad = moved[layer] or place
    drawn[layer] = drawn[layer] or {}
    drawn[layer][instance] = { list, place, atlas }
    local function part(node, slot, x, sprite, w, h)
      if x == nil then return A.hide(layer, instance, slot) end
      A.sprite(layer, instance, atlas, sprite, slot)
      centred(layer, instance, node, quad, x, w, h)
    end
    for i, node in ipairs(ICON_NODES) do
      local x = at and at.icons[i]
      part(node, ICON_SLOTS[i], x, x ~= nil and A.icon(list[i].number), at and at.size, at and at.size)
    end
    for i, node in ipairs(LINE_NODES) do
      part(node, LINE_SLOTS[i], at and at.lines[i], place.line, place.line_w, place.line_h)
    end
    if at == nil then return false end
    -- the quad stays visible (the game asks whether it is, to open the balloon) with an empty picture
    A.hide(layer, instance, MAIN_SLOT)
    return true
  end

  --- Advanced: A mod that moves the build icon's quad (_icon_build_dmy01) of a layer gives its new place (top left
  --- corner, y up) and side in px, so the icons of a team with several archetypes go with it; what is drawn moves.
  function A.move_icons(layer, x, y, side)
    moved[layer] = { x = x, y = y, side = side }
    for instance, last in pairs(drawn[layer] or {}) do
      -- (one the game made anew and still loads is drawn at its setup)
      if VRFW.host.menu_command(C.IS_LOADING_LAYER, layer, instance) ~= true then
        A.draw_icons(layer, instance, last[1], last[2], last[3])
      end
    end
  end
end
