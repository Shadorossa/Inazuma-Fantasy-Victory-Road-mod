-- lua_patch.scope: lazy

-- The player page piece «pointer» (plate).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_pointer(E)
  local Log, On, Exists = E.Log, E.On, E.Exists
  local G = VictoryRoadDeluxe.player_page   -- the page table of the block this piece joins
  --@lib vrfw_menu_kit.lua#Pointer
  G.PTR_ANCHOR = {"right", 0.2}         -- the plate's align and scale in its menu
  G.PTR_DOT = {x0 = 1321, dx = 28, y = 895, h = 50}
  G.PTR_Q, G.PTR_E = {1258, 893, 62, 54}, {1551, 893, 56, 54}
  G.BANKS = {VRFW.name_ids.chara_bank_menu_for_search, VRFW.name_ids.chara_bank_menu}
  -- The screens that open the plate over their own page list: team_dock_formation_menu, soccer_formation_menu, soccer_team_dock_menu.
  G.PARENTS = {VRFW.name_ids.team_dock_formation_menu, VRFW.name_ids.soccer_formation_menu, VRFW.name_ids.soccer_team_dock_menu}
  function G.ptr_go(target, dir)
    local Lc = VRFW.host.command
    if type(target) == "number" then
      G.gotoT = 3                          -- the plate's own step too (a bank in its list view steps the plate)
      if VRFW.player_pages ~= nil then
        VRFW.player_pages.go_to(target)
      end
    end
    -- the first open bank steps the pages, else the first open parent menu (it listens: pointer_listen.lua)
    local handler = nil
    for pass = 1, 2 do
      for _, m in ipairs(pass == 1 and G.BANKS or G.PARENTS) do
        if handler == nil and VRFW.menu.presence.ask(VRFW.commands.IS_EXIST_MENU, m) then
          handler = m
        end
      end
    end
    if handler ~= nil and VRFW.menu_event.emit(VictoryRoadDeluxe.POINTER_PAGE_EVENT, target, dir, handler) > 0 then
      Log("PlayerPage pointer page", string.format("%08X", handler), tostring(target), dir)
      return
    end
    pcall(dir > 0 and SetPersonalPlateNextPage or SetPersonalPlatePrevPage)
  end
  function G.pointer()
    if G.gotoT ~= nil then
      G.gotoT = G.gotoT - 1
      if G.gotoT <= 0 then
        G.gotoT = nil
        if VRFW.player_pages ~= nil then
          VRFW.player_pages.go_to(nil)
        end
      end
    end
    -- kept answer (VRFW.host.layers): asked again only after a show, hide or layer callback, not every frame
    local up = On() and G.ptype ~= nil and Exists(G.STATUS) and VRFW.host.layers.shown(G.STATUS, 0)
    if not up then
      G.ptrUp = false
      return
    end
    G.ptr = G.ptr or VRFW.pointer.new()
    local P = G.ptr
    if not G.ptrUp then
      G.ptrUp = true
      G.ptrNews = nil
      P.reset()
    end
    -- frame-calls: a hover or a click is always input news (VRFW.input_news); a quiet frame lays no zones and reads
    -- nothing (the page dots' screen conditions asked the game every frame: owner log 2026-12-06)
    local news = VRFW.input_news ~= nil and VRFW.input_news.version() or nil
    if news ~= nil and news == G.ptrNews then
      return
    end
    G.ptrNews = news
    P.begin()
    P.anchor(G.PTR_ANCHOR[1], G.PTR_ANCHOR[2])
    local D = G.PTR_DOT
    -- the slot pages the dots were last drawn with (G.dots at every page change), kept until the next draw
    G.ptrPages = G.ptrPages or G.slot_pages()
    local pages = G.ptrPages
    for s = 1, G.DOTS_MAX do
      if pages[s] ~= nil then
        P.rect(D.x0 + D.dx * (s - 1) + 2, D.y, D.dx, D.h, s)
      end
    end
    P.rect(G.PTR_Q[1], G.PTR_Q[2], G.PTR_Q[3], G.PTR_Q[4], "q")
    P.rect(G.PTR_E[1], G.PTR_E[2], G.PTR_E[3], G.PTR_E[4], "e")
    G.try("passive_pointer_rects", P, D)
    G.try("form_pointer_rects", P)          -- the form badge (101_player_page_part_forms.lua)
    local ev = P.poll()
    local c = ev.click
    if c == nil then
      return
    end
    G.layoutDue = true                       -- a click changes the page, the form or a passive sub-page
    if type(c) == "number" then
      local cur = G.slot(G.ptype)
      local target = pages[c]
      if cur ~= nil and c ~= cur and target ~= nil then
        G.ptr_go(target, c > cur and 1 or -1)
      end
    elseif c == "q" or c == "e" then
      G.ptr_go(nil, c == "e" and 1 or -1)
    elseif c == "form" then
      G.try("form_press", "click")
    else
      G.try("passive_pointer_click", c)
    end
  end
end
