-- ability_list_menu: the players who can use the focused miximax or mode change (their plates on the card's «Usuarios»
-- page) and the one whose fused model stands in the middle; and those of an awakening for anyone with a miximax of his
-- own (Spirit Miximax), which awakening_panel.lua draws on the same plates, a page at a time (M.draw_page, M.follow).
-- The game's list on that page is one column of 5 plates, the first a hidden buffer, so a miximax shared by more than
-- four players never showed them all: the graft draws its own plates (layer [card.users] layer, the same retail object,
-- one instance per user) and parks the game's. Up to `one_column` users stand in one column at full size; more in two
-- columns at `small`. While L2 / R2 can change the model, the user shown keeps his colours and the others are dimmed.
-- Who they are and what each turns into: CMND_VICTORYROADDELUXE_AURA_USERS (Spirit/Scripts/aura_users.lua), once per
-- move and opening. card_place.lua asks for the plates on each card fill, keshin_skill_model.lua for the character.
-- Event-driven: a card fill, L2 / R2. No engine call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.skill_users = VictoryRoadDeluxe.skill_users or {}
do
  local M = VictoryRoadDeluxe.skill_users
  local G = @USERS@
  local INFO = VictoryRoadDeluxe.skill_info
  local LAYER = VRFW.crc32(G.layer)
  local C = {
    -- (move[, character]) -> own model, "user:form[:partner:count],…"[, the entry the character is]
    OF = @crc:CMND_VICTORYROADDELUXE_AURA_USERS@,
    SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,             -- (layer, x, y, z, instance)
    POS = @crc:CMND_SET_LAYER_LOCAL_POS@,                 -- (layer, x, y, z, instance)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,               -- (layer, text node, string, instance)
    NAME = @crc:_text_name01@,
    FACE = { mesh = G.face.mesh, slot = G.face.slot },
    LINE = VRFW.crc32(G.line.mesh),
    BASE = VRFW.crc32(G.face.base),
    BLANK = {},
  }
  --- L2 / R2: the functions of the «Familia» section's input rows (Keshin/Menus/family_box.toml), free on these tabs.
  M.PREV, M.NEXT = @crc:VictoryRoadDeluxe.SkillFamily.Prev@, @crc:VictoryRoadDeluxe.SkillFamily.Next@
  for i, mesh in ipairs(G.blank) do
    C.BLANK[i] = VRFW.crc32(mesh)
  end
  local PAINT = "VictoryRoadDeluxe.skill_users"
  local logger

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  --- The moves asked on this opening: [move] = { own, list = { { user, form, partner, count } } (partner = who his form
  --- is a miximax with, 0 = not told; count = how many forms he has), at = the entry shown (0 = the aura's own
  --- character) }.
  M.known = {}
  -- what follows the entry shown (M.follow)
  local followers = {}
  --- True while the plates show a page of M.draw_page instead.
  M.paged = false
  --- The plates drawn now: { entry, x, y, at } (screen px of the card's centre, y down), or nil.
  M.drawn = nil

  --- The users of move `move`, or nil for a move of another kind.
  function M.of(move)
    local id = type(move) == "number" and VRFW.ids.unsigned(move) or 0
    if id == 0 then
      return nil
    end
    local entry = M.known[id]
    if entry == nil then
      entry = false
      if INFO.first(G.kinds, move) ~= nil then
        local own, text = VRFW.host.command(C.OF, id)
        entry = { own = own == true, list = {}, at = 0 }
        for user, form, partner, count in string.gmatch(type(text) == "string" and text or "",
            "(%d+):(%d+):?(%d*):?(%d*)") do
          entry.list[#entry.list + 1] = { user = tonumber(user), form = tonumber(form), partner = tonumber(partner) or 0,
            count = tonumber(count) or 1 }
        end
      end
      M.known[id] = entry
    end
    return entry or nil
  end

  -- The entries with a model to show, in order: 0 (the aura's own character) and the users whose form is known.
  local function views_of(entry)
    local views = {}
    if entry.own then
      views[1] = 0
    end
    for i, u in ipairs(entry.list) do
      if u.form ~= 0 then
        views[#views + 1] = i
      end
    end
    return views
  end

  --- Calls function `follow(move)` each time another entry of a move is shown (the focus, L2 / R2, a click).
  function M.follow(follow)
    followers[#followers + 1] = follow
  end

  local function changed(move)
    for _, follow in ipairs(followers) do
      follow(move)
    end
  end

  --- Move `move` takes the focus: its first model shows, or user `chara`'s (the skill board's player, the awakening's
  --- carrier) when he is one.
  function M.focus(move, chara)
    local entry = M.of(move)
    if entry == nil then
      return
    end
    entry.at = views_of(entry)[1] or 0
    for i, u in ipairs(entry.list) do
      if chara ~= 0 and u.user == VRFW.ids.unsigned(chara) and u.form ~= 0 then
        entry.at = i
      end
    end
    -- the list names one version of each player: the command knows which entry another version of him is
    if chara ~= 0 and #entry.list > 0 and entry.list[1].partner ~= 0 then
      local _, _, at = VRFW.host.command(C.OF, VRFW.ids.unsigned(move), chara)
      if type(at) == "number" and entry.list[at] ~= nil then
        entry.at = at
      end
    end
    changed(move)
  end

  --- The character move `move` shows: the aura's own (`own`), or the form of the user shown; nil when none has a model.
  function M.shown(move, own)
    local entry = M.of(move)
    if entry == nil or #entry.list == 0 or entry.own and entry.at == 0 then
      return own
    end
    local u = entry.list[entry.at > 0 and entry.at or views_of(entry)[1] or 0]
    return u ~= nil and u.form or nil
  end

  --- The player whose mode change move `move` is (its shown user, else its first), 0 when not known.
  function M.user(move)
    local entry = M.of(move)
    local u = entry ~= nil and (entry.list[entry.at] or entry.list[1]) or nil
    return u ~= nil and u.user or 0
  end

  --- True when move `move` has more than one model to turn through.
  function M.turns(move)
    local entry = M.of(move)
    return entry ~= nil and #views_of(entry) > 1
  end

  -- How the plates of `entry` stand: columns, scale, pitch, rows.
  local function layout_of(entry)
    local n = math.min(#entry.list, G.count)
    local small = n > G.one_column
    local columns = small and #G.small.columns or 1
    return columns, small and G.small.scale or 1, small and G.small.pitch or G.pitch, math.ceil(n / columns)
  end

  --- The px the users of `move` need under the page's title, nil when they are not known (the game's list stays).
  function M.height(move)
    local entry = M.of(move)
    if entry == nil or #entry.list == 0 then
      return nil
    end
    local _, _, pitch, rows = layout_of(entry)
    return rows * pitch
  end

  -- Draws player `chara` on plate `i` at screen px `x`, `y` (y down): his face, his name and the line under them, `line`
  -- px wide, all at scale `scale`; dimmed unless `lit`. after(layer, instance), when given, runs on it last.
  local function plate(i, chara, x, y, scale, line, lit, after)
    VRFW.paint.on(LAYER, i - 1, PAINT, function(layer, inst)
      menu(C.SCALE, layer, scale, scale, 1, inst)
      menu(C.POS, layer, x, -y, 0, inst)
      for _, mesh in ipairs(C.BLANK) do
        menu(VRFW.commands.SET_MESH_VISIBLE, layer, mesh, false, inst)
      end
      menu(VRFW.commands.SET_MESH_VISIBLE, layer, C.LINE, true, inst)
      menu(VRFW.commands.SET_MESH_VISIBLE, layer, C.BASE, true, inst)
      menu(VRFW.commands.NODE_SIZE, layer, inst, C.LINE, line / scale, G.line.height)
      menu(VRFW.commands.FACE_ICON, layer, inst, false, C.FACE.mesh, C.FACE.slot, 0, 0, chara)
      menu(C.TEXT, layer, C.NAME, VRFW.host.command(VRFW.commands.CHARA_NAME, chara) or "", inst)
      VRFW.ui_palette.ink(layer, inst, C.NAME, not lit and G.dim.role or nil)
      menu(VRFW.commands.SET_LAYER_MODEL_ALPHA, layer, inst, 0, lit and 1 or G.dim.alpha)
      if after ~= nil then
        after(layer, inst)
      end
    end)
  end

  local function draw()
    local d = M.drawn
    local list = d ~= nil and d.entry.list or {}
    if #list > G.count then
      logger = logger or VRFW.logger.new("VictoryRoadDeluxe skill_users")
      logger("users without a plate:", #list - G.count)
    end
    local dims = d ~= nil and d.entry.at > 0 and #views_of(d.entry) > 1
    local columns, scale, pitch = 1, 1, G.pitch
    if d ~= nil then
      columns, scale, pitch = layout_of(d.entry)
    end
    for i = 1, G.count do
      local u = list[i]
      if u ~= nil then
        local lit = not dims or i == d.entry.at
        local column, row = (i - 1) % columns, math.floor((i - 1) / columns)
        local x = d.x + G.at[1] + (columns > 1 and G.small.columns[column + 1] or 0)
        local y = d.y - G.at[2] + G.pitch / 2 * (scale - 1) + row * pitch
        plate(i, u.user, x, y, scale, columns > 1 and G.small.line or G.line.width, lit)
      end
      VRFW.paint.show(LAYER, i - 1, u ~= nil)
    end
  end

  --- Draws the plates of move `move` on the card whose centre is at screen px `x`, `y`; nil hides them.
  function M.draw(move, x, y)
    local entry = move ~= nil and M.of(move) or nil
    local d = M.drawn
    if entry == nil and d == nil or entry ~= nil and d ~= nil and d.entry == entry and d.x == x and d.y == y
        and d.at == entry.at then
      return
    end
    M.drawn = entry ~= nil and { entry = entry, x = x, y = y, at = entry.at } or nil
    M.paged = false
    draw()
  end

  --- Draws the page `rows` ({ chara, x, y, lit } each, screen px of his face's centre, y down) on the plates, as the
  --- two columns of a miximax's users; after(layer, instance) runs on each. An empty page hides them (nothing when the
  --- plates show a move's users).
  function M.draw_page(rows, after)
    if #rows == 0 and not M.paged then
      return
    end
    M.drawn, M.paged = nil, #rows > 0
    for i = 1, G.count do
      local row = rows[i]
      if row ~= nil then
        plate(i, row.chara, row.x, row.y, G.small.scale, G.small.line, row.lit, after)
      end
      VRFW.paint.show(LAYER, i - 1, row ~= nil)
    end
  end

  --- L2 / R2 (`dir` -1 / 1): the model before or after the shown one, round the end; false when there is no other.
  function M.turn(move, dir)
    local entry = M.of(move)
    local views = entry ~= nil and views_of(entry) or {}
    if #views < 2 then
      return false
    end
    local now = 1
    for i, at in ipairs(views) do
      if at == entry.at then
        now = i
      end
    end
    return M.select(move, views[(now - 1 + dir) % #views + 1])
  end

  --- Entry `at` of move `move` shows (a click on his face); false when it is the one shown already or not known.
  function M.select(move, at)
    local entry = M.of(move)
    if entry == nil or at == entry.at or at ~= 0 and entry.list[at] == nil then
      return false
    end
    entry.at = at
    if M.drawn ~= nil and M.drawn.entry == entry then
      M.drawn.at = entry.at
      draw()
    end
    changed(move)
    return true
  end

  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      M.known, M.drawn, M.paged = {}, nil, false
      return game_init(...)
    end
  end)
end
