-- The build explanation window (team dock «CONF. DE EQUIPO», team00_45): every declared archetype gets a page after the
-- game's seven, drawn by the game's own page code from its declaration: name, explanation, large icon, rank range,
-- rank at kick-off, rank-up / rank-down / effects texts, the active mark and its page dot (docs/framework/archetype.md
-- §6). The game keeps the pages in the chunk local t (build per page), the shown page in n and the team's build in n2.
-- No engine call at load time.
if VRFW.host ~= nil and VRFW.archetype ~= nil then
  local A = VRFW.archetype
  local C = VRFW.commands
  local STEM = "team_build_explanation_menu"
  local ID = "VRFW.archetype_pages"
  local WINDOW = VRFW.name_ids.team00_45_build_explanation_window
  local LEFT, RIGHT = VRFW.name_ids.left, VRFW.name_ids.right
  local PAGE_SOUND = VRFW.name_ids.sy0009              -- the game's page turn sound
  local RANK_MAX_PRIM = 1337948214                     -- the window's highest-rank number (retail node, name unknown)
  local DOT = "_page%02d_01"                           -- the lit dot of page n (the menu type grows the row past 7)
  local NO_BUILD = A.FIRST                             -- the game's «no team build» mark in n2 (one past «Libertad»)
  -- CMND_GET_TEAM_BUILD_TYPE_INFO(build, kind): 0 rank at kick-off, 1 rank-up text, 2 rank-down text, 3 effects text
  local TEXT_OF_KIND = { [1] = "rank_up", [2] = "rank_down", [3] = "effects" }

  local first_added = nil                              -- the first page this VM added (nil: none)

  local function locals()
    local h = VRFW.host.hosts[STEM]
    return h and h.L or nil
  end

  local function index_of(t, build)
    for i, b in ipairs(t) do
      if b == build then return i end
    end
    return nil
  end

  -- the declared archetypes become pages after the game's ones (once per VM)
  local function add_pages(t)
    for _, b in ipairs(A.numbers()) do
      if index_of(t, b) == nil then
        t[#t + 1] = b
        first_added = first_added or #t
      end
    end
  end

  -- the declared archetype the shown team won with (the engine answers «Libertad» for it), nil when none
  local function declared_build(L)
    if L.flag == true then return A.match(L.n3) end
    return A.team(L.n4, L.n5)
  end

  VRFW.host.on(STEM, "OnInit", { id = ID, phase = "after", fn = function()
    local L = locals()
    local t = L and L.t
    if type(t) ~= "table" then return end
    add_pages(t)
    local active = L.n2
    if active == A.FREEDOM then
      active = declared_build(L) or A.FREEDOM
      if active ~= A.FREEDOM and t[L.n + 1] == A.FREEDOM then L.n = index_of(t, active) - 1 end
    elseif active == NO_BUILD then
      active = -1   -- no team build: no page is the active one (the declared number NO_BUILD is a page now)
    end
    L.n2 = active
  end })

  -- left / right turn over every page (the game's code wraps at its seventh)
  VRFW.host.on(STEM, "OnFunction", { id = ID, fn = function(nxt, a1, a2, ...)
    local L = first_added and locals()
    local t = L and L.t
    if (a2 ~= LEFT and a2 ~= RIGHT) or type(t) ~= "table" then return nxt(a1, a2, ...) end
    local n = L.n + (a2 == RIGHT and 1 or -1)
    if n < 0 then n = #t - 1 elseif n >= #t then n = 0 end
    L.n = n
    VRFW.host.command(C.SND_PLAY_SE, PAGE_SOUND)
    UpdateBuildExplanationWindow(WINDOW, 0)
  end })

  -- the answers of CMND_GET_TEAM_BUILD_TYPE_INFO for a declared archetype's page
  local function answers(x)
    local out = { [0] = { true, x.kickoff } }
    for kind, field in pairs(TEXT_OF_KIND) do
      local s = x[field] ~= 0 and VRFW.host.command(C.TEXT_GET, x[field]) or nil
      out[kind] = type(s) == "string" and { true, s } or { false, 0 }
    end
    return out
  end

  local function draw_dots(t, shown, layer, instance)
    for i = first_added, #t do
      VRFW.host.menu_command(C.SET_MESH_VISIBLE, layer, VRFW.crc32(string.format(DOT, i)), i == shown, instance)
    end
  end

  VRFW.host.on(STEM, "UpdateBuildExplanationWindow", { id = ID, fn = function(nxt, a1, a2)
    local L = first_added and locals()
    local t = L and L.t
    if type(t) ~= "table" then return nxt(a1, a2) end
    local build = t[L.n + 1]
    local x = A.info(build)
    if x == nil then
      nxt(a1, a2)
    else
      local info = answers(x)
      local GET_INFO = C.GET_TEAM_BUILD_TYPE_INFO
      VRFW.host.with_function("funcLuaCommand", function(real)
        return function(...)
          local command, asked, kind = ...
          if command == GET_INFO and asked == build and info[kind] ~= nil then return table.unpack(info[kind]) end
          return real(...)
        end
      end, nxt, a1, a2)
      local prim = VRFW.host.menu_command(C.PRIM_INDEX, a1, a2, RANK_MAX_PRIM)
      VRFW.host.menu_command(C.PRIM_VALUE, a1, a2, prim, x.ranks)
    end
    draw_dots(t, L.n + 1, a1, a2)
  end })
end
