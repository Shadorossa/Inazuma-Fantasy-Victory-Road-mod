-- A piece of the player page block (player_page.lua): the page's one form state, its key and its badge.
  local G = VictoryRoadDeluxe.player_page   -- the page table of the block this piece joins
  -- The form data of this host (player_page_layout.toml [plate.forms]); nil on a host without pages.
  G.FORMS = G.H.forms

  -- The model graft's table (graft victoryroaddeluxe_player_model), nil when it is not built.
  local function Model()
    local M = VictoryRoadDeluxe.page_model
    return type(M) == "table" and type(M.forms) == "table" and M or nil
  end

  -- The shown player's chosen form, nil while his form list is not the shown player's.
  function G.shown_form()
    local M = Model()
    if M == nil or M.fhdl == nil or M.fhdl ~= M.want then
      return nil
    end
    return M.forms[M.fidx or 1] or 0
  end

  -- The shown player's form count, 0 while his list is not loaded.
  function G.form_count()
    local M = Model()
    if M == nil or M.fhdl == nil or M.fhdl ~= M.want then
      return 0
    end
    return #M.forms
  end

  -- The first form of `list` the shown player has, nil when none.
  function G.first_form(list)
    local M = Model()
    if type(list) ~= "table" or M == nil or M.fhdl == nil or M.fhdl ~= M.want then
      return nil
    end
    for _, f in ipairs(list) do
      for _, x in ipairs(M.forms) do
        if x == f then
          return f
        end
      end
    end
    return nil
  end

  -- True when form `f` wears the miximax (the model graft's fused forms).
  function G.fused(f)
    local M = Model()
    return M ~= nil and type(M.FUSED_FORMS) == "table" and M.FUSED_FORMS[f] == true
  end

  -- True when the page may not show slot `slot`'s form of card `c` (a learn level he has not reached).
  function G.slot_form_locked(c, slot)
    local M = Model()
    return c ~= 0 and M ~= nil and type(M.slot_need) == "function" and M.slot_need(c, slot) > 0
  end

  -- True on a page that carries the form key: PERFIL, ATRIBUTOS and [plate.forms] pages.
  function G.form_page(ptype)
    if ptype == VictoryRoadDeluxe.PLAYER_PAGE_DESCRIPTION_TYPE or ptype == VictoryRoadDeluxe.PLAYER_PAGE_STATS_TYPE then
      return true
    end
    for _, t in ipairs(G.FORMS ~= nil and G.FORMS.pages or {}) do
      if t == ptype then
        return true
      end
    end
    return false
  end

  -- The form key is live while the page is up (G.pageUp) on a form page; the model graft reads
  -- VictoryRoadDeluxe.PAGE_MODEL_FORM_KEY. loader.log "PlayerPage form key".
  function G.form_key_set(why)
    local on = On() and G.FORMS ~= nil and G.pageUp == true and G.ptype ~= nil and G.form_page(G.ptype)
      and not G.in_office()
    if (VictoryRoadDeluxe.PAGE_MODEL_FORM_KEY == true) ~= on then
      VictoryRoadDeluxe.PAGE_MODEL_FORM_KEY = on
      Log("PlayerPage form key", tostring(why), tostring(on), tostring(G.ptype))
    end
  end

  -- A press (the badge click): the next form of the model.
  function G.form_press(why)
    local M = Model()
    if VictoryRoadDeluxe.PAGE_MODEL_FORM_KEY ~= true or M == nil or type(M.form_press) ~= "function" then
      return false
    end
    return M.form_press(why)
  end

  -- Everything that shows the form follows the state: ATRIBUTOS' Miximax chart, the Spirit page, the badge.
  function G.form_follow(why)
    if not On() or G.FORMS == nil then
      return
    end
    G.try("stat_radar_follow", G.fused(G.shown_form() or 0), why)
    if type(G.spirit_form_follow) == "function" then
      G.try("spirit_form_follow", why)          -- a Spirit page piece reads the form again
    end
    G.fbKey = nil                               -- the badge is placed again with the new form
  end
  -- The model graft's form change (another form, back to Normal, a new player's list). One line when the shown form
  -- changes: a new player's list with the same form is in the model's own "PageModel form list" line.
  function VictoryRoadDeluxe.page_form_changed(f, why)
    if f ~= G.formSaid then
      G.formSaid = f
      Log("PlayerPage form", tostring(why), tostring(f))
    end
    G.layoutDue = true                       -- the badge is placed again
    G.form_follow(why)
  end

  -- The glyph of a slot's move by its aura type, lit or dim (keshin when the type has no glyph); for a Spirit page piece.
  function G.slot_glyph(aura_type, lit)
    local t = G.FORMS.slot_glyphs
    local g = (aura_type ~= nil and t[aura_type]) or t[0]
    return g[lit and 1 or 2]
  end

  -- The key's glyph: BasicQOL's «Cambiar forma» binding where it covers this menu, else R3.
  function G.form_glyph()
    local V = type(BasicQOL) == "table" and BasicQOL.view_forms or nil
    if type(V) == "table" and type(V.declared) == "function" and V.declared("personal_plate_menu") == true
        and type(V.GLYPH) == "string" then
      return V.GLYPH
    end
    return G.FORMS.fallback_glyph
  end

  -- Hides the badge once: G.fbHidden stays set until the badge is shown or one of its layers opens (G.fb_opened), so
  -- the layout passes off the form pages ask the game nothing about it (owner census 2026-11-30, 975_03:3782 bursts).
  function G.fb_hide()
    G.fbKey, G.fbBox, G.fbShown = nil, nil, nil
    if G.FORMS == nil or G.fbHidden then
      return
    end
    G.fbHidden = true
    local F = G.FORMS
    for i = 0, F.key_plate_instance do
      if Exists(F.badge) and Cmd(C.IS_OPEN, F.badge, i) == true then
        Cmd(C.VIS, F.badge, i, false)
      end
    end
    if Exists(F.key_glyph) and Cmd(C.IS_OPEN, F.key_glyph, 0) == true then
      Cmd(C.VIS, F.key_glyph, 0, false)
    end
  end

  -- A badge layer instance opened (OnOpenLayer): it may show, so the next G.fb_hide hides again.
  function G.fb_opened(layer)
    if G.FORMS ~= nil and (layer == G.FORMS.badge or layer == G.FORMS.key_glyph) then
      G.fbHidden = false
    end
  end

  -- Lays gauge copy instance i of the badge as a tile of side s at (left, top) showing `sprite`.
  function G.fb_place(i, sprite, left, top, s)
    local L = G.FORMS.badge
    local first = not G.ready[L * 16 + i]
    if first then
      G.ready[L * 16 + i] = true
      Cmd(C.TRACE, G.PAGE, 0, G.FORMS.badge_traces[i + 1], true)
    end
    G.gauge_tile(L, i, G.TX_OWN, sprite, left, top, s, s, first)
  end

  -- Writes the key glyph centred on the key plate whose centre is (cx, cy).
  function G.fb_key_glyph(cx, cy)
    local F, T = G.FORMS, G.FORMS.key_glyph
    local k = F.key_scale
    Cmd(C.SCALE, T, k, k, 1, 0)
    Cmd(C.POS, T, cx + F.key_offset[1] + F.key_text_x * k, -(cy + F.key_offset[2]), 0, 0)
    Cmd(C.SET_TEXT, T, F.key_nodes.glyph, "", 0)
    Cmd(C.SET_TEXT, T, F.key_nodes.text, G.form_glyph(), 0)
    Cmd(@crc:CMND_UPDATE_TEXT_PLATE@, T, 0, F.key_nodes.text)
    Cmd(C.MESH, T, F.key_nodes.plate, false, 0)
  end

  -- The badge on the form pages while the player has more than one form: the chosen form's glyphs and the key; a Spirit
  -- page piece may answer its own glyphs (G.spirit_form_badge() -> glyphs, key). Hidden while the page is down.
  function G.form_badge()
    if G.FORMS == nil then
      return
    end
    local F = G.FORMS
    local glyphs, f = nil, nil
    local up = On() and G.pageUp == true and G.ptype ~= nil and G.form_page(G.ptype) and not G.in_office()
    if up and type(G.spirit_form_badge) == "function" then
      glyphs, f = G.try("spirit_form_badge")
    end
    if up and glyphs == nil and G.form_count() > 1 then
      f = G.shown_form() or 0
      glyphs = F.glyphs[f]
    end
    local L, T = F.badge, F.key_glyph
    if glyphs == nil or not Exists(L) or not Exists(T) then
      G.fb_hide()
      return
    end
    G.gauge_copy_count(L)
    G.gaugeCopyCounts[L] = F.key_plate_instance + 1
    G.fbHidden = false                         -- the badge opens and shows from here on
    local n = #glyphs
    for i = 0, n - 1 do
      if not Ready(L, i) then
        return
      end
    end
    if not Ready(L, F.key_plate_instance) or not Ready(T, 0) then
      return
    end
    if not G.ready[T * 16] then
      G.ready[T * 16] = true
      G.fbKey = nil
      Cmd(C.TRACE, G.PAGE, 0, T, true)
    end
    for i = 0, n - 1 do
      if not G.ready[L * 16 + i] then
        G.fbKey = nil                          -- an instance (re)opened: placed again
      end
    end
    if not G.ready[L * 16 + F.key_plate_instance] then
      G.fbKey = nil
    end
    local key = tostring(f) .. "/" .. n
    if G.fbKey ~= key then
      G.fbKey, G.fbShown = key, nil
      local s, gap = F.tile, F.gap
      local w = (n + 1) * s + n * gap
      local left, top = F.at[1] - w / 2, F.at[2] - s / 2
      for i = 0, n - 1 do
        G.fb_place(i, glyphs[i + 1], left + i * (s + gap), top, s)
      end
      for i = n, F.key_plate_instance - 1 do  -- a tile the form does not use
        if Cmd(C.IS_OPEN, L, i) == true then
          Cmd(C.VIS, L, i, false)
        end
      end
      local kx = left + n * (s + gap)
      G.fb_place(F.key_plate_instance, F.key_plate, kx, top, s)
      G.fb_key_glyph(kx + s / 2, F.at[2])
      G.fbBox = {left, top, w, s}              -- the pointer zone (a click = the next form)
      Log("PlayerPage form badge", tostring(f), n, string.format("%.0f", left))
    end
    if G.fbShown ~= key then                   -- shown once per placement
      G.fbShown = key
      for i = 0, n - 1 do
        Cmd(C.VIS, L, i, true)
      end
      Cmd(C.VIS, L, F.key_plate_instance, true)
      Cmd(C.VIS, T, 0, true)
    end
  end

  -- The badge's pointer zone on the page's pointer (parts/pointer.lua).
  function G.form_pointer_rects(P)
    local b = G.fbBox
    if b ~= nil then
      P.rect(b[1], b[2], b[3], b[4], "form")
    end
  end
