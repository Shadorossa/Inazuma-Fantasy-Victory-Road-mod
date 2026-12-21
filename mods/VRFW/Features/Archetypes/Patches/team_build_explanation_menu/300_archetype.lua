-- The build explanation window (team dock «CONF. DE EQUIPO», team00_45): every declared archetype gets a page after the
-- game's seven, drawn by the game's own page code from its declaration: name, explanation, large icon, rank range,
-- rank at kick-off, rank-up / rank-down / effects texts, the active mark and its page dot (docs/framework/archetype.md
-- §6). The game keeps the pages in the chunk local t (build per page), the shown page in n and the team's build in n2.
-- Where a team can play with several archetypes, its own ones get a strip over the header (Menus/explanation_strip.toml):
-- a slot for each, L2 / R2 from one to the next, its part of the effect, and a green dot on each one's page. Each page
-- turn draws it once.
-- No engine call at load time.
if VRFW.host ~= nil and VRFW.archetype ~= nil then
  local A = VRFW.archetype
  local C = VRFW.commands
  local STEM = "team_build_explanation_menu"
  local ID = "VRFW.archetype_pages"
  local WINDOW = VRFW.name_ids.team00_45_build_explanation_window
  local LEFT, RIGHT = VRFW.name_ids.left, VRFW.name_ids.right
  local OWN = VRFW.name_ids.vrfw_archetype_own         -- L2 / R2 (left / right): the team's next archetype
  local BACK, BACK_BY_L2 = VRFW.name_ids.back, 2351192800   -- the game's L2: closes the window where L2 opened it
  local RETAIL_ACTIVE = VRFW.name_ids._pos_build_active01   -- the game's «CONF. DE EQUIPO» mark of the team's page
  local PAGE_SOUND = VRFW.name_ids.sy0009              -- the game's page turn sound
  local RANK_MAX_PRIM = 1337948214                     -- the window's highest-rank number (retail node, name unknown)
  local DOT = "_page%02d_01"                           -- the lit dot of page n (the menu type grows the row past 7)
  local NO_BUILD = A.FIRST                             -- the game's «no team build» mark in n2 (one past «Libertad»)
  -- CMND_GET_TEAM_BUILD_TYPE_INFO(build, kind): 0 rank at kick-off, 1 rank-up text, 2 rank-down text, 3 effects text
  local TEXT_OF_KIND = { [1] = "rank_up", [2] = "rank_down", [3] = "effects" }
  -- the window's texts (team00_45): the node, the width of its box and the lines it has room for
  local DETAIL = { node = VRFW.crc32("_text_detail01"), width = 837, lines = 3 }
  local BOX_OF_KIND = {
    [1] = { node = VRFW.crc32("_text_win01"), width = 858, lines = 2 },
    [2] = { node = VRFW.crc32("_text_win02"), width = 858, lines = 2 },
    [3] = { node = VRFW.crc32("_text_win03"), width = 858, lines = 3 },
  }
  local WIDER = 1.04                                   -- each try at a text longer than its box: lines so much longer

  -- the window's large icon (78 px) leaves room for the line under the name: its place from its joint (y up) and its side
  local LARGE_ICON, ICON_X, ICON_Y, ICON_SIDE = VRFW.name_ids._icon_build_l_dmy01, 20, 0, 54

  -- the strip: an instance per slot, its nodes and texture slots
  local STRIP = VRFW.name_ids.vrfw_archetype_strip
  local SLOT = VRFW.name_ids._pos_productid_success01
  local SLOT_PICTURE, ICON_PICTURE, DOT_PICTURE =
    VRFW.name_ids.icon_archetype_slot, VRFW.name_ids.icon_archetype_own, VRFW.name_ids.icon_archetype_dot
  local OWN_DOT = VRFW.name_ids._icon_archetype_dot
  local USE, KEY_L2, KEY_R2, SHARE, NUMBER = VRFW.name_ids._text_user_name_title01, VRFW.name_ids._text_productid_title01,
    VRFW.name_ids._text_productid_title02, VRFW.name_ids._text_guide01, VRFW.name_ids._text_user_name01
  local NO_TEXT = { VRFW.name_ids._text_productid01, VRFW.name_ids._text_productid02 }   -- the retail object's others
  local SLOT_ON, SLOT_USED, SLOT_EMPTY = VRFW.name_ids.vrfw_archetype_slot_on, VRFW.name_ids.vrfw_archetype_slot_used,
    VRFW.name_ids.vrfw_archetype_slot_empty
  local DOT_OWN, DOT_OWN_ON = VRFW.name_ids.vrfw_archetype_dot_own, VRFW.name_ids.vrfw_archetype_dot_own_on
  local SLOT_X, SLOT_STEP = 125, 90                    -- the first slot (its place in the layout) and from one to the next
  local EMPTY_COLOUR = 0xB9AB92                        -- the number of an empty slot
  local PLACES = { "archetype_first", "archetype_second", "archetype_third" }
  -- the window's dots: the game's step, and the most px from the first to the last one (both as in
  -- MenuEngine/Menus/archetype_pages.toml); the middle of the dot in its 32 px picture
  local DOT_STEP, DOTS_WIDTH, DOT_HALF = 28, 840, 16

  local first_added = nil                              -- the first page this VM added (nil: none)
  local mine = {}                                      -- the archetypes the shown team plays with, the main one first
  local slots = 0                                      -- the slots of the strip (0: no strip, the game's own look)

  local function locals()
    return VRFW.host.locals(STEM)
  end

  local function index_of(t, build)
    for i, b in ipairs(t) do
      if b == build then return i end
    end
    return nil
  end

  local own_pages = {}                                 -- the pages of mode archetypes the shown team plays (A.numbers has not them)

  local function add_page(t, b)
    if index_of(t, b) ~= nil then return false end
    t[#t + 1] = b
    first_added = first_added or #t
    return true
  end

  -- the listed archetypes become pages after the game's ones (once per VM); a mode's own one (pick_state, left out of
  -- the list) gets a page only while the shown team plays it, after all the others, taken away at the next opening
  local function add_pages(t)
    for i = #t, 1, -1 do
      if own_pages[t[i]] then table.remove(t, i) end
    end
    own_pages = {}
    for _, b in ipairs(A.numbers()) do add_page(t, b) end
    for _, x in ipairs(mine) do
      if x.number >= A.FIRST and add_page(t, x.number) then own_pages[x.number] = true end
    end
  end

  VRFW.host.on(STEM, "OnInit", { id = ID, phase = "after", fn = function()
    local L = locals()
    local t = L and L.t
    if type(t) ~= "table" then return end
    local active = L.n2
    if active == NO_BUILD then
      mine = {}
    elseif L.flag == true then
      mine = A.match_list(L.n3)
    else
      mine = A.team_list(L.n4, L.n5)
    end
    add_pages(t)
    local most = math.min(A.most(), A.MOST)
    slots = most > 1 and #mine > 0 and most or 0
    if active == A.FREEDOM then
      active = A.declared(mine) or A.FREEDOM
      if active ~= A.FREEDOM and t[L.n + 1] == A.FREEDOM then L.n = index_of(t, active) - 1 end
    elseif active == NO_BUILD then
      active = -1   -- no team build: no page is the active one (the declared number NO_BUILD is a page now)
    end
    L.n2 = active
  end })

  -- the locals when this file draws the pages (nil: the game does it alone)
  local function pages()
    local L = (first_added ~= nil or slots > 0) and locals()
    if L and type(L.t) == "table" then return L, L.t end
    return nil
  end

  -- the place of `build` among the team's archetypes, nil when it does not play with it
  local function place_of(build)
    for i, x in ipairs(mine) do
      if x.number == build then return i end
    end
    return nil
  end

  local function turn_to(L, page)
    L.n = page - 1
    VRFW.host.command(C.SND_PLAY_SE, PAGE_SOUND)
    UpdateBuildExplanationWindow(WINDOW, 0)
  end

  -- left / right turn over every page (the game's code wraps at its seventh), L2 / R2 over the team's own ones; with no
  -- other of its own, L2 does what it does in the game
  VRFW.host.on(STEM, "OnFunction", { id = ID, fn = function(nxt, a1, a2, ...)
    local L, t = pages()
    local by = a2 == RIGHT and 1 or -1
    if a1 == OWN then
      if L and slots > 0 and #mine > 1 then
        local place = place_of(t[L.n + 1]) or (by == 1 and 0 or 1)      -- from another page: the first one, or the last one
        local page = index_of(t, mine[(place - 1 + by) % #mine + 1].number)
        if page then turn_to(L, page) end
      elseif a2 == LEFT then
        return nxt(BACK, BACK_BY_L2, ...)
      end
      return
    end
    if L == nil or (a2 ~= LEFT and a2 ~= RIGHT) then return nxt(a1, a2, ...) end
    turn_to(L, (L.n + by) % #t + 1)
  end })

  -- the sentences `list` as one paragraph: one that ends without a mark gets a full stop before the next
  local function paragraph(list)
    local out = list[1] or ""
    for i = 2, #list do
      local wide = out:find("[\227-\239]") ~= nil      -- (Japanese and Chinese have no space between sentences)
      local ends = out:find("[%.,:;!%?]$") or out:find("。$") or out:find("：$") or out:find("！$") or out:find("？$")
      out = out .. (ends and "" or wide and "。" or ".") .. (wide and "" or " ") .. list[i]
    end
    return out
  end

  -- `text` in lines of `box`, each sentence on lines of its own while the box holds them. The game squeezes a line too long
  -- for the box: a text with no room even as one paragraph gets lines all a little longer, never one that holds the rest.
  local function in_lines(layer, instance, text, box)
    local known = {}
    local function width(piece)
      known[piece] = known[piece] or VRFW.text_fold.measure(layer, instance, box.node, piece) or VRFW.text_fold.width(piece, 14)
      return known[piece]
    end
    local how = { width = width, space = math.max(1, width("x x") - width("xx")) }
    local function add(lines, s, room)
      for _, line in ipairs(VRFW.text_fold.measured_lines(s, room, how)) do lines[#lines + 1] = VRFW.text_fold.line_text(line) end
      return lines
    end
    local sentences, lines = {}, {}
    for sentence in text:gsub("\\n", "\n"):gmatch("[^\n]+") do
      sentences[#sentences + 1] = sentence
      add(lines, sentence, box.width)
    end
    local whole, room = #lines > box.lines and paragraph(sentences), box.width
    while #lines > box.lines do
      lines, room = add({}, whole, room), room * WIDER
    end
    return table.concat(lines, "\n")
  end

  -- the answers of CMND_GET_TEAM_BUILD_TYPE_INFO for a declared archetype's page
  local function answers(x, layer, instance)
    local out = { [0] = { true, x.kickoff } }
    for kind, field in pairs(TEXT_OF_KIND) do
      local s = x[field] ~= 0 and VRFW.host.command(C.TEXT_GET, x[field]) or nil
      out[kind] = type(s) == "string" and { true, in_lines(layer, instance, s, BOX_OF_KIND[kind]) } or { false, 0 }
    end
    return out
  end

  local function draw_dots(t, shown, layer, instance)
    for i = first_added or #t + 1, #t do
      VRFW.host.menu_command(C.SET_MESH_VISIBLE, layer, VRFW.crc32(string.format(DOT, i)), i == shown, instance)
    end
  end

  -- no slot of the strip is drawn before it has a picture (the game closes at one without: VRFW.archetype.blank)
  VRFW.paint.hidden({ STRIP })
  VRFW.paint.before_setup(ID, function(layer, instance)
    if layer ~= STRIP then return end
    for _, slot in ipairs({ SLOT_PICTURE, ICON_PICTURE, DOT_PICTURE }) do A.hide(STRIP, instance, slot) end
  end)

  -- what the strip says of the page shown: the place of its archetype in the team (nil: the team plays without it)
  local function header_texts(place)
    if place == nil then return "", A.text("archetype_unused") end
    local use = "[CACTIVE01]" .. A.text("archetype_in_use") .. "[C]"
    if #mine == 1 then return use, A.text("archetype_only") end
    local of = A.text("archetype_place", string.format("%d", place), string.format("%d", #mine))
    return use .. "  " .. of, A.text(PLACES[place], A.text("archetype_share_split", string.format("%d", #mine)))
  end

  -- one slot of the strip, and the green dot of its archetype's page
  local function draw_slot(instance, t, shown)
    local function text(node, value)
      VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, STRIP, node, value, instance)
    end
    local i, place = instance + 1, place_of(t[shown])
    local x = mine[i]
    VRFW.host.menu_command(C.NODE_POSITION, STRIP, instance, SLOT, 0, SLOT_X + SLOT_STEP * instance)
    A.sprite(STRIP, instance, A.ICONS, x == nil and SLOT_EMPTY or i == place and SLOT_ON or SLOT_USED, SLOT_PICTURE)
    text(NUMBER, i .. (x == nil and " –" or ""))
    VRFW.host.menu_command(C.TEXT_COLOUR, STRIP, instance, NUMBER, x == nil, VRFW.text_colour(EMPTY_COLOUR))
    local page = x and index_of(t, x.number)
    if x == nil then A.hide(STRIP, instance, ICON_PICTURE)
    else A.sprite(STRIP, instance, A.ICONS, A.icon(x.number), ICON_PICTURE) end
    if page == nil then A.hide(STRIP, instance, DOT_PICTURE)
    else
      local step = math.min(DOT_STEP, DOTS_WIDTH / (#t - 1))
      VRFW.host.menu_command(C.NODE_POSITION, STRIP, instance, OWN_DOT, 0, step * (page - 1 - (#t - 1) / 2) - DOT_HALF)
      A.sprite(STRIP, instance, A.ICONS, page == shown and DOT_OWN_ON or DOT_OWN, DOT_PICTURE)
    end
    for _, node in ipairs(NO_TEXT) do text(node, "") end
    local use, share = "", ""
    if instance == 0 then use, share = header_texts(place) end
    text(USE, use)
    text(SHARE, share)
    local keys = instance == 0 and #mine > 1
    text(KEY_L2, keys and "<CMD_FUNCL2>" or "")
    text(KEY_R2, keys and "<CMD_FUNCR2>" or "")
  end

  local function draw_strip(t, shown, layer, instance)
    for i = 0, A.MOST - 1 do
      VRFW.paint.show(STRIP, i, i < slots)
      if i < slots then VRFW.paint.on(STRIP, i, ID, function() draw_slot(i, t, shown) end) end
    end
    if slots > 0 then
      VRFW.host.menu_command(C.NODE_VISIBLE, layer, RETAIL_ACTIVE, false, instance)
      A.quad(layer, instance, LARGE_ICON, ICON_X, ICON_Y, ICON_SIDE, ICON_SIDE)
    end
  end

  VRFW.host.on(STEM, "UpdateBuildExplanationWindow", { id = ID, fn = function(nxt, a1, a2)
    local L, t = pages()
    if L == nil then return nxt(a1, a2) end
    local build = t[L.n + 1]
    if slots > 0 then L.n2 = place_of(build) and build or -1 end   -- every one of its own is drawn as the active one
    local x = A.info(build)
    -- a page of one of the team's archetypes, in a team that plays with several: its effects show their part (1 / how
    -- many), the whole amount beside it; the page of another archetype, or a team with one, shows them as they are
    local parts = slots > 0 and #mine > 1 and place_of(build) ~= nil and #mine or nil
    local GET_INFO, EFFECTS_KIND = C.GET_TEAM_BUILD_TYPE_INFO, 3
    if x == nil then
      VRFW.host.with_function("funcLuaCommand", function(real)
        return function(...)
          local command, asked, kind = ...
          if parts == nil or command ~= GET_INFO or asked ~= build or kind ~= EFFECTS_KIND then return real(...) end
          local answer = table.pack(real(...))
          if type(answer[2]) == "string" then answer[2] = A.split_effects(answer[2], parts) end
          return table.unpack(answer, 1, answer.n)
        end
      end, nxt, a1, a2)
    else
      local info = answers(x, a1, a2)
      if parts ~= nil and info[EFFECTS_KIND][1] then
        info[EFFECTS_KIND] = { true, A.split_effects(info[EFFECTS_KIND][2], parts) }
      end
      VRFW.host.with_function("funcLuaCommand", function(real)
        return function(...)
          local command, asked, kind = ...
          if command == GET_INFO and asked == build and info[kind] ~= nil then return table.unpack(info[kind]) end
          return real(...)
        end
      end, nxt, a1, a2)
      VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, a1, DETAIL.node, in_lines(a1, a2, A.explanation(build), DETAIL), a2)
      local prim = VRFW.host.menu_command(C.PRIM_INDEX, a1, a2, RANK_MAX_PRIM)
      VRFW.host.menu_command(C.PRIM_VALUE, a1, a2, prim, x.ranks)
    end
    draw_dots(t, L.n + 1, a1, a2)
    draw_strip(t, L.n + 1, a1, a2)
  end })
end
