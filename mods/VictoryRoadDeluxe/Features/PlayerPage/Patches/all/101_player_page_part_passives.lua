-- lua_patch.scope: lazy

-- The player page piece «passives» (plate).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_passives(E)
  local C, Log, On, Exists, Opened, Ready, Cmd = E.C, E.Log, E.On, E.Exists, E.Opened, E.Ready, E.Cmd
-- the plate's card shows count (VRFW.passive_rows: a slot the slot rules or his roster place keep empty is no strip),
-- and a sub-page left without rows is dropped: one sub-page shows no sub-page dots and no key glyph.
-- Event-driven: every row instance is painted (VRFW.paint) at its setup and painted again when the page, the sub-page,
-- an editor's focused row or the game's fill of the row (UpdatePassiveLayer) changes, only while the page that shows
-- the rows is up: on the other pages the rows are hidden, and their paints wait for the passives page (G.apply's
-- passive_refresh paints every row when it comes up). Until 2026-12-06 every player change repainted all five rows
-- twice on every page (the refresh and the game's fill of each row), each with every mod's setup paints of the row
-- (owner log 2026-12-06 17:09:49, team dock lineup: the rows' NODE_VISIBLE through VRFW.paint in each slow frame). The sub-page key is the R3 row of
-- the screen that shows the plate (retail CMD_FUNC6 -> CMD_FUNCTION, VictoryRoadDeluxe.PLATE_KEY_R3), relayed to this
-- script by VictoryRoadDeluxe.on_plate_key (pointer_listen.lua): no key is polled here. While an editor focuses a row it
-- owns the input: it asks VRFW.player_pages.next_row_page for the row of the next sub-page and focuses it.
  local G = VictoryRoadDeluxe.player_page   -- the page table of the block this piece joins
  G.PR = VRFW.name_ids.soccer11_20_formation_team_passive
  G.PR_PLATE, G.PR_OL = VRFW.name_ids._passive_base01, {VRFW.name_ids._passive_base01_ol01, VRFW.name_ids._passive_base01_ol02}   -- the strip plate and its outlines
  G.PR_TEXT = VRFW.name_ids._text_passive01                 -- the strip's text node
  G.PR_NODES = {VRFW.name_ids._pos_type01, VRFW.name_ids._pos_position01}  -- the white boxes of the retail row
  G.PR_BUILD, G.PR_ICONBASE = VRFW.name_ids._pos_build01, VRFW.name_ids._teambuff_base01
  G.PR_EF = VRFW.name_ids._build_ef01
  G.PR_INHERIT = VRFW.name_ids._icon_inheritance01
  -- the row's lock: its node, its state animation (type 0 = locked) and the number on it (the board's, none here)
  G.PR_LOCK, G.PR_LOCK_ANIME, G.PR_LOCKED = VRFW.name_ids._pos_icon02, VRFW.crc32("lock"), 0
  G.PR_LOCK_NUMBER = VRFW.crc32("num_passive_lock01")
  G.PR_FULL = {-414, 46, 828, 92}        -- the plate node's place and size in the row's layout
  G.PR_TEXT_BOX = {622, 72}              -- the text node's retail box (width, height)
  G.PR_TEX, G.PR_SLOT = "#/menu/00_soccer/soccer11/soccer11_20/soccer11_20.g4tx", VRFW.name_ids.passive_base01   -- the atlas by path (a path is no @crc name)
  G.SP_PR_TINT = VRFW.name_ids.victoryroaddeluxe_page_card_blue   -- the blue plate, asked of soccer11_20.g4tx (Features/PlayerPage/passive_plates/passive_plates.toml)
  G.N_GRADE = VRFW.name_ids._text_grade01         -- the plate's text node that shows the sub-page key on this page
  G.PASSIVES_TYPE = 2                    -- the game's team passives page
  G.PR_PAINT = "VictoryRoadDeluxe.player_page.passive_strip"        -- the paint of each row instance
  G.PR_HINT_PAINT = "VictoryRoadDeluxe.player_page.passive_key"     -- the paint of the key glyph on the plate
  G.PR_OWNER = "VictoryRoadDeluxe.player_page.passive_sub_page"     -- the menu event's and the row focus' owner
  G.psub = G.psub or 0
  G.prShown = G.prShown or false         -- the passives page shows (read again on every event below)

  -- The page's sub-page layout (player_page_layout.toml [plate.passives]).
  local function Spec()
    return G.H.passives
  end

  -- True while the passives page shows on the plate (and the game mode has passives).
  function G.passives_shown()
    return On() and Spec() ~= nil and G.ptype == G.PASSIVES_TYPE and not G.in_office()
      and VRFW.host.command(VRFW.commands.VRFW_PASSIVES_OFF) ~= true
  end

  -- The player whose passives the rows hold: the one the game's fill of a row reads. The plate's header (G.hdl) can still
  -- be the last player's then: the Player Bank fills the rows before it refreshes the header.
  function G.passive_card()
    return VRFW.player_pages.card() or G.hdl
  end

  -- The sub-pages of the plate's card: the layout's sub-pages with only his shown rows (cached until the card or his
  -- rows change); the shown sub-page is kept within them.
  function G.passive_pages()
    local card = G.passive_card()
    if G.prPages == nil or G.prPagesHdl ~= card then
      G.prPages, G.prPagesHdl = VRFW.passive_rows.pages(card, Spec().sub_pages), card
      G.prArchetype = {}                -- the rows of archetype slots (the blue plate), from the slot kinds
      for i = 0, G.passive_row_count() - 1 do
        G.prArchetype[i] = VRFW.passive_rows.archetype(card, i)
      end
    end
    if G.psub >= #G.prPages then
      G.psub = 0
    end
    return G.prPages
  end

  -- The card's rows may have changed (another fill of the rows, an editor): the kept sub-pages are dropped, the next
  -- read builds them again.
  function G.forget_passive_pages()
    G.prPages = nil
  end

  -- True when the card has more than one sub-page (the dots and the key glyph show).
  function G.passive_paged()
    return #G.passive_pages() > 1
  end

  -- The sub-page after the shown one.
  function G.next_passive_sub_page()
    return (G.psub + 1) % #G.passive_pages()
  end

  -- The number of the row layer's instances (every row of every sub-page).
  function G.passive_row_count()
    local n = 0
    for _, rows in ipairs(Spec().sub_pages) do
      n = n + #rows
    end
    return n
  end

  -- The sub-page that holds `row`, or nil.
  function G.passive_sub_page_of(row)
    for n, rows in ipairs(G.passive_pages()) do
      for _, r in ipairs(rows) do
        if r == row then
          return n - 1
        end
      end
    end
    return nil
  end

  -- Gives strip i its tinted plate while `on` and its slot is an archetype slot of the card, the game's plate otherwise.
  function G.passive_tint(i, on)
    local archetype = on and G.passive_pages() ~= nil and G.prArchetype[i] == true
    if archetype then
      Cmd(VRFW.commands.SET_SPRITE, G.PR, G.PR_TEX, G.SP_PR_TINT, G.PR_SLOT, 0, i)
    else
      Cmd(VRFW.commands.SET_SPRITE, G.PR, G.PR_TEX, G.PR_SLOT, G.PR_SLOT, 0, i)
    end
  end

  -- Shows the lock of strip i while its slot is closed. The game draws it only on a closed slot that holds a passive, and
  -- its fill of the row puts its own state back.
  function G.passive_lock(i)
    if not VRFW.passive_rows.locked(G.passive_card(), i) then
      return
    end
    Cmd(VRFW.commands.NODE_VISIBLE, G.PR, G.PR_LOCK, true, i)
    Cmd(VRFW.commands.PLAY_ANIME_TYPE, G.PR, i, G.PR_LOCK_ANIME, G.PR_LOCKED)
    Cmd(VRFW.commands.PRIM_VISIBLE, G.PR, i, G.PR_LOCK_NUMBER, false)
  end

  -- Row i as a whole strip of the shown sub-page, centred in the band one under the other; hidden on another one and
  -- when the card does not show it.
  function G.passive_strip(i)
    local S = Spec()
    local shown = G.passive_pages()[G.psub + 1]
    local at = nil
    for n, r in ipairs(shown) do
      if r == i then
        at = n
      end
    end
    G.passive_tint(i, true)
    if at == nil then
      Cmd(C.VIS, G.PR, i, false)
      return
    end
    local count = math.max(1, #shown)
    local y, scale, wide = S.rows_y[count][at], S.scale[count], S.wide[count]
    local focus = VRFW.player_pages.row_focus(G.PASSIVES_TYPE)
    local f = G.PR_FULL
    local width = wide > 0 and wide / scale or f[3]
    Cmd(C.NODE_POS, G.PR, i, G.PR_PLATE, 0, f[1])
    Cmd(C.NODE_POS, G.PR, i, G.PR_PLATE, 1, f[2])
    Cmd(C.NODE_SCALE, G.PR, i, G.PR_PLATE, width, f[4])
    Cmd(C.NODE_SCALE, G.PR, i, G.PR_TEXT, G.PR_TEXT_BOX[1] + width - f[3], G.PR_TEXT_BOX[2])
    Cmd(C.MESH, G.PR, G.PR_PLATE, true, i)
    Cmd(C.MESH, G.PR, G.PR_ICONBASE, true, i)
    Cmd(C.MESH, G.PR, G.PR_EF, false, i)
    Cmd(VRFW.commands.NODE_VISIBLE, G.PR, G.PR_BUILD, false, i)
    for _, m in ipairs(G.PR_OL) do
      Cmd(C.MESH, G.PR, m, i == focus and m == G.PR_OL[1], i)
    end
    Cmd(C.MESH, G.PR, G.PR_INHERIT, false, i)
    Cmd(VRFW.commands.NODE_VISIBLE, G.PR, G.PR_TEXT, true, i)
    Cmd(C.TEXT_VIS, G.PR, G.PR_TEXT, true, i)
    for _, n in ipairs(G.PR_NODES) do
      Cmd(VRFW.commands.NODE_VISIBLE, G.PR, n, false, i)
    end
    G.passive_lock(i)
    -- The row scales around its attach point (the strip's centre); a wider strip grows right, so it moves back.
    local ax = S.attach.x0 + S.attach.pitch * i
    Cmd(C.SCALE, G.PR, scale, scale, 1, i)
    Cmd(C.POS, G.PR, S.centre_x - ax - (width - f[3]) / 2 * scale, S.attach.y - y, 0, i)
    Cmd(C.VIS, G.PR, i, true)
  end

  -- Row i with the game's look and place (another page, the transfer office, a mode without passives).
  function G.passive_strip_off(i)
    G.passive_tint(i, false)
    local f = G.PR_FULL
    Cmd(C.NODE_POS, G.PR, i, G.PR_PLATE, 0, f[1])
    Cmd(C.NODE_POS, G.PR, i, G.PR_PLATE, 1, f[2])
    Cmd(C.NODE_SCALE, G.PR, i, G.PR_PLATE, f[3], f[4])
    Cmd(C.NODE_SCALE, G.PR, i, G.PR_TEXT, G.PR_TEXT_BOX[1], G.PR_TEXT_BOX[2])
    Cmd(C.MESH, G.PR, G.PR_PLATE, true, i)
    Cmd(C.SCALE, G.PR, 1, 1, 1, i)
    Cmd(C.POS, G.PR, 0, 0, 0, i)
    Cmd(VRFW.commands.NODE_VISIBLE, G.PR, G.PR_TEXT, true, i)
    Cmd(C.TEXT_VIS, G.PR, G.PR_TEXT, true, i)
    for _, n in ipairs(G.PR_NODES) do
      Cmd(VRFW.commands.NODE_VISIBLE, G.PR, n, true, i)
    end
  end

  -- True while the paged plate shows a page other than the passives page, or the screen hid the plate (no player): the
  -- rows are hidden there, so nothing paints them (the passives page's refresh paints them all when it comes up).
  function G.passive_rows_waiting()
    return G.H.pages and On() and ((G.ptype ~= nil and G.ptype ~= G.PASSIVES_TYPE) or G.hostHid)
  end

  -- The paint of row instance i (VRFW.paint): its strip on the passives page, the game's row where the passives page
  -- shows without strips (the transfer office, a mode without passives); nothing while another page shows.
  function G.passive_row_paint(_, i)
    if G.passive_rows_waiting() then
      return
    end
    if G.prShown then
      G.passive_strip(i)
    else
      G.passive_strip_off(i)
    end
  end

  -- Shows the sub-page key's glyph on the dots row while the passives page shows a card with sub-pages.
  function G.passive_key_hint(on)
    on = on and G.passive_paged()
    if on then
      Cmd(C.SET_TEXT, G.PLATE, G.N_GRADE, Spec().key_glyph, 0)
    end
    Cmd(C.TEXT_VIS, G.PLATE, G.N_GRADE, on, 0)
    G.prHint = on
  end

  -- loader.log names the passive each row reads (CMND_GET_CHARA_TEAM_PASSIVE_INFO field 0) once per player and row set:
  -- a row that shows another row's passive is then told apart from two slots that hold the same passive.
  function G.passive_rows_log()
    local hdl = G.passive_card()
    if not G.prShown or type(hdl) ~= "number" or hdl == 0 then
      return
    end
    local ids = {}
    for i = 0, G.passive_row_count() - 1 do
      local has, id = VRFW.host.command(VRFW.commands.GET_CHARA_TEAM_PASSIVE_INFO, hdl, i, 0, false, false)
      ids[#ids + 1] = string.format("%08X", (has == true and type(id) == "number") and VRFW.ids.unsigned(id) or 0)
    end
    local key = string.format("%08X ", VRFW.ids.unsigned(hdl)) .. table.concat(ids, " ")
    if key ~= G.prLogged then
      G.prLogged = key
      Log("PlayerPage passive rows", key, "sub-page", G.psub)
    end
  end

  -- What the page shows changed: read whether it shows, follow an editor's focused row to its sub-page and paint every
  -- row and the key glyph again.
  function G.passive_refresh()
    if Spec() == nil then
      return
    end
    G.prShown = G.passives_shown()
    G.forget_passive_pages()
    local focus = VRFW.player_pages.row_focus(G.PASSIVES_TYPE)
    if G.prShown and focus ~= nil then
      G.psub = G.passive_sub_page_of(focus) or G.psub
    end
    if not G.passive_rows_waiting() then
      for i = 0, G.passive_row_count() - 1 do
        VRFW.paint.again(G.PR, i)
      end
    end
    if VRFW.paint.ready(G.PLATE, 0) then
      G.passive_key_hint(G.prShown)
    end
    G.passive_rows_log()
  end

  -- Shows sub-page `n` with the game's page step sound.
  function G.show_passive_sub_page(n)
    G.psub = n
    Cmd(VRFW.commands.SND_PLAY_SE, Spec().sound)
    G.passive_refresh()
  end

  -- The relayed sub-page key (R3): the next sub-page while the passives page shows on the visible plate and no editor
  -- focuses a row; true = the key is taken.
  function G.passive_sub_page_key()
    if not G.prShown or not G.passive_paged() or VRFW.player_pages.row_focus(G.PASSIVES_TYPE) ~= nil
      or Cmd(C.IS_VIS, G.PLATE, 0) ~= true then
      return false
    end
    G.show_passive_sub_page(G.next_passive_sub_page())
    Log("PlayerPage passive sub-page", G.psub, "by the key")
    return true
  end

  -- For an editor that focuses a row (VRFW.player_pages.next_row_page): the first row of the sub-page after the one
  -- that holds `row`, nil for a card with one sub-page. The editor focuses it and the page follows the focus.
  function G.next_passive_page_row(row)
    if not G.prShown or not G.passive_paged() then
      return nil
    end
    local pages = G.passive_pages()
    local n = G.passive_sub_page_of(row) or G.psub
    return pages[(n + 1) % #pages + 1][1]
  end

  -- The sub-page dots: instances 2 and up of the page dots copy, one per sub-page of the card, the shown one lit; none
  -- for a card with one sub-page.
  function G.passive_dots(on)
    if not Exists(G.DOTS) then
      return
    end
    local count = #G.passive_pages()
    local up = on and count > 1 and Cmd(C.IS_VIS, G.STATUS, 0) == true
    for n, x in ipairs(Spec().dot_x) do
      local k = n + 1
      if not up or n > count then
        if Opened(G.DOTS, k) == true then
          Cmd(C.VIS, G.DOTS, k, false)
        end
      elseif Ready(G.DOTS, k) then
        if not G.ready[G.DOTS * 16 + k] then
          G.ready[G.DOTS * 16 + k] = true
          Cmd(C.TRACE, G.STATUS, 0, G.DOT_TRACE[k], true)
          for _, node in ipairs(G.DOTS_LOCS) do
            Cmd(VRFW.commands.NODE_VISIBLE, G.DOTS, node, false, k)
          end
          for _, m in ipairs(G.DOTS_HIDE) do
            Cmd(C.MESH, G.DOTS, m, false, k)
          end
          Cmd(C.TEXT_VIS, G.DOTS, VRFW.name_ids._text_btn_l01, false, k)
          Cmd(C.TEXT_VIS, G.DOTS, VRFW.name_ids._text_btn_r01, false, k)
          Cmd(C.POS, G.DOTS, x - 1362 - 1358, 540 + 34, 0, k)
        end
        Cmd(C.MESH, G.DOTS, G.M_DOT_OFF1, true, k)
        Cmd(C.MESH, G.DOTS, G.M_DOT_ON1, G.psub == n - 1, k)
        Cmd(C.VIS, G.DOTS, k, true)
      end
    end
  end

  -- The pointer's rects of the sub-page dots and the key glyph (none while an editor focuses a row); `P` is the page's pointer.
  function G.passive_pointer_rects(P, D)
    if not G.prShown or not G.passive_paged() or VRFW.player_pages.row_focus(G.PASSIVES_TYPE) ~= nil then
      return
    end
    local count = #G.passive_pages()
    for n, x in ipairs(Spec().dot_x) do
      if n <= count then
        P.rect(x + 2, D.y, D.dx, D.h, "p" .. (n - 1))
      end
    end
    local r = Spec().key_rect
    P.rect(r[1], r[2], r[3], r[4], "r3")
  end

  -- A pointer click on a sub-page dot or the key glyph; answers true when it was one of them.
  function G.passive_pointer_click(c)
    if c ~= "r3" and string.sub(c, 1, 1) ~= "p" then
      return false
    end
    local n = c == "r3" and G.next_passive_sub_page() or tonumber(string.sub(c, 2))
    if n ~= nil and n ~= G.psub then
      G.show_passive_sub_page(n)
    end
    return true
  end

  -- Per frame, with the page's other dots: the sub-page dots follow the status base (shown, hidden while zoomed).
  function G.passive_sub_page_dots()
    if Spec() ~= nil and Exists(G.PR) then
      G.passive_dots(G.prShown)
      -- The card's rows can come after the page's refresh (a manager's): the glyph follows the dots then.
      if G.prHint ~= (G.prShown and G.passive_paged()) and VRFW.paint.ready(G.PLATE, 0) then
        G.passive_key_hint(G.prShown)
      end
    end
  end

  -- The plate's own script only: the row paints, the key glyph's paint, the relayed key, the editor's focus and the
  -- game's fill of a row.
  if Spec() ~= nil then
    VRFW.host.install_at_init(function()
      for i = 0, G.passive_row_count() - 1 do
        VRFW.paint.on(G.PR, i, G.PR_PAINT, G.passive_row_paint)
      end
      VRFW.paint.on(G.PLATE, 0, G.PR_HINT_PAINT, function()
        G.passive_key_hint(G.prShown)
      end)
      VictoryRoadDeluxe.on_plate_key(G.PR_OWNER, VictoryRoadDeluxe.PLATE_KEY_R3, G.passive_sub_page_key)
      VRFW.player_pages.on_row_focus(G.PASSIVES_TYPE, G.PR_OWNER, G.passive_refresh)
      VRFW.player_pages.on_next_row_page(G.PASSIVES_TYPE, G.PR_OWNER, G.next_passive_page_row)
    end)
    -- The game's fill of a row puts its own boxes and build mark back: the row is painted again after it.
    VRFW.host.on(G.H.name, "UpdatePassiveLayer", { id = "VictoryRoadDeluxe.player_page_passive_rows", phase = "around",
      fn = function(update, layer, row, ...)
        local r = table.pack(update(layer, row, ...))
        if layer == G.PR and type(row) == "number" then
          if row == 0 then
            G.forget_passive_pages()       -- the first row of a fill: the card's shown rows are read again
          end
          if not G.passive_rows_waiting() then
            VRFW.paint.again(G.PR, row)   -- another page: the passives page's refresh paints the row when it comes up
          end
          if row == G.passive_row_count() - 1 then
            if VRFW.paint.ready(G.PLATE, 0) then
              G.passive_key_hint(G.prShown)   -- the fill may change how many sub-pages the card has
            end
            G.passive_rows_log()          -- the last row of a fill (another player, a changed passive)
          end
        end
        return table.unpack(r, 1, r.n)
      end })
  end
end
